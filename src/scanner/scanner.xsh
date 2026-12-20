##! Contextual UTF-8 scanner for the declaration and call subset.
use src.core.model

## Integer is the parser's plain decimal subset. Numeric preserves all other raw spellings.
export enum Kind { Word, Integer, Numeric, Quoted, TemplateHead, TemplateMiddle, TemplateTail, NoSubstitutionTemplate, Punctuation, End }

## Saving this value marks the cursor. Restoring it rewinds diagnostics and directives too.
export type Cursor = {
  source: model.Source,
  start: Int,
  end: Int,
  kind: Kind,
  text: Str,
  newline: Bool,
  diagnostics: List[model.Diagnostic],
  directives: List[model.Span],
}

pure scalar(text: Str, i: Int) -> Str {
  let b = text.byte_at(i) ?? -1
  return "" when b < 0
  return text.byte_slice(i, 1) when b < 128
  return text.byte_slice(i, 2) when b < 224
  return text.byte_slice(i, 3) when b < 240
  text.byte_slice(i, 4)
}

pure space_separator(c: Str) -> Bool {
  let n = c.ord() ?? -1
  n in [160, 5760, 8239, 8287, 12288] or (n >= 8192 and n <= 8202)
}

pure identifier_part(c: Str, initial: Bool) -> Bool {
  let n = c.ord() ?? -1
  if ! initial and ((n >= 48 and n <= 57) or (n >= 768 and n <= 879) or n in [8204, 8205]) { return true }
  return n in [36, 95] or (n >= 65 and n <= 90) or (n >= 97 and n <= 122) when n < 128
  (n >= 192 and n <= 687 and n not in [215, 247]) or
    (n >= 913 and n <= 1013 and n != 930) or
    (n >= 1040 and n <= 1103) or (n >= 19968 and n <= 40959)
}

pure line_break(c: Str) -> Bool {
  c in ["\n", "\r", "\u{2028}", "\u{2029}"]
}

pure problem_at(state: Cursor, start: Int, code: Str, message: Str, category: model.Category = .Syntax) -> Cursor {
  var s = state
  s.diagnostics += [model.Diagnostic(
    category:, code:, message:, file: s.source.id, span: model.Span(start:, end: s.end),
  )]
  s
}

pure problem(state: Cursor, code: Str, message: Str, category: model.Category = .Syntax) -> Cursor {
  problem_at(state, state.start, code, message, category:)
}

pure trivia(state: Cursor) -> Cursor {
  var s = state
  let text = s.source.text
  while s.end < text.byte_len() {
    let byte = text.byte_at(s.end) ?? -1
    if byte == 32 or (byte >= 9 and byte <= 13) {
      if byte == 10 or byte == 13 { s.newline = true }
      s.end += 1
      continue
    }
    break when byte < 128 and byte != 47
    let c = scalar(text, s.end)
    if line_break(c) {
      s.newline = true
      s.end += c.byte_len()
    } else if c == "\u{feff}" or space_separator(c) {
      s.end += c.byte_len()
    } else if c == "/" and (text.byte_at(s.end + 1) ?? -1) in [42, 47] {
      let block = text.byte_at(s.end + 1) == 42
      s.start = s.end
      s.end += 2
      var last = s.start
      var closed = ! block
      while s.end < text.byte_len() {
        let ch = scalar(text, s.end)
        if line_break(ch) {
          break when ! block
          s.newline = true
          last = s.end + ch.byte_len()
        }
        s.end += ch.byte_len()
        if block and ch == "*" and text.byte_at(s.end) == 47 {
          s.end += 1
          closed = true
          break
        }
      }
      return problem(s, "TS1010", "'*/' expected.") unless closed
      let tail = text.byte_slice(last, s.end - last)
      var directive = rx"^///*[ \t]*@ts-(ignore|expect-error)".matches(tail)
      if block { directive = rx"^[ \t]*[/*]*[ \t]*@ts-(ignore|expect-error)".matches(tail) }
      if directive {
        s.directives += [model.Span(start: last, end: s.end)]
      }
    } else {
      break
    }
  }
  s
}

type HexEscape = { digits: Str, end: Int }

pure scan_hex_digits(text: Str, start: Int, width: Int) -> HexEscape {
  var end = start
  var significant = start
  while end < text.byte_len() and (width == 0 or end - start < width) {
    let c = scalar(text, end)
    break unless rx"^[0-9A-Fa-f]$".matches(c)
    if c == "0" and significant == end { significant += 1 }
    end += 1
  }
  if significant == end and end > start { significant -= 1 }
  HexEscape(digits: text.byte_slice(significant, end - significant), end:)
}

pure scan_string(state: Cursor, quote: Str) -> Cursor {
  var s = state
  let text = s.source.text
  s.kind = .Quoted
  s.end += 1
  while s.end < text.byte_len() {
    let ch = scalar(text, s.end)
    break when ch in ["\n", "\r"]
    s.end += ch.byte_len()
    if ch == quote {
      s.text = text.byte_slice(s.start, s.end - s.start)
      return s
    }
    if ch == "\\" {
      let escape = scalar(text, s.end)
      s.end += escape.byte_len()
      if escape == "\r" and text.byte_at(s.end) == 10 { s.end += 1 }
      if rx"^[0-9]$".matches(escape) and (escape != "0" or rx"^[0-9]$".matches(scalar(text, s.end))) {
        s = problem(s, "unsupported", "Legacy numeric escape", category: .Unsupported)
      }
      if escape in ["x", "u"] {
        var digits = 2
        if escape == "u" { digits = 4 }
        if escape == "u" and text.byte_at(s.end) == 123 {
          s.end += 1
          digits = 0
        }
        let hex = scan_hex_digits(text, s.end, digits)
        let consumed = hex.end - s.end
        s.end = hex.end
        if consumed == 0 or consumed < digits {
          s = problem_at(s, s.end, "TS1125", "Hexadecimal digit expected.")
        } else if digits == 0 {
          if hex.digits.byte_len() > 6 or (hex.digits.byte_len() == 6 and ! hex.digits.starts_with("10")) {
            s = problem_at(s, s.end - consumed, "TS1198", "An extended Unicode escape value must be between 0x0 and 0x10FFFF inclusive.")
          }
          if s.end == text.byte_len() {
            s = problem_at(s, s.end, "TS1126", "Unexpected end of text.")
          } else if text.byte_at(s.end) != 125 {
            s = problem_at(s, s.end, "TS1199", "Unterminated Unicode escape sequence.")
          } else {
            s.end += 1
          }
        }
      }
    }
  }
  s.text = text.byte_slice(s.start, s.end - s.start)
  problem(s, "TS1002", "Unterminated string literal.")
}

pure scan_template(state: Cursor) -> Cursor {
  var s = state
  let text = s.source.text
  let head = text.byte_at(s.start) == 96
  s.end = s.start + 1
  while s.end < text.byte_len() {
    let ch = scalar(text, s.end)
    s.end += ch.byte_len()
    if ch == "`" {
      s.kind = .TemplateTail
      if head { s.kind = .NoSubstitutionTemplate }
      s.text = text.byte_slice(s.start, s.end - s.start)
      return s
    }
    if ch == "$" and text.byte_at(s.end) == 123 {
      s.end += 1
      s.kind = .TemplateMiddle
      if head { s.kind = .TemplateHead }
      s.text = text.byte_slice(s.start, s.end - s.start)
      return s
    }
    if ch == "\\" and s.end < text.byte_len() {
      let escaped = scalar(text, s.end)
      s.end += escaped.byte_len()
      if escaped == "\r" and text.byte_at(s.end) == 10 { s.end += 1 }
    }
  }
  s.kind = .TemplateTail
  if head { s.kind = .NoSubstitutionTemplate }
  s.text = text.byte_slice(s.start, s.end - s.start)
  problem_at(s, s.end, "TS1160", "Unterminated template literal.")
}

## Rescan a closing brace as a raw template middle or tail.
export pure re_scan_template_token(state: Cursor) -> Cursor {
  return state when state.kind != .Punctuation or state.text != "}"
  scan_template(state)
}

type IdentifierEscape = { value: Str, end: Int }

pure identifier_escape(text: Str, i: Int) -> IdentifierEscape {
  let invalid = IdentifierEscape("", i)
  return invalid when text.byte_at(i + 1) != 117
  let braced = text.byte_at(i + 2) == 123
  var width = 4
  var start = i + 2
  if braced {
    width = 0
    start += 1
  }
  var hex = scan_hex_digits(text, start, width)
  if braced {
    return invalid when text.byte_at(hex.end) != 125 or hex.digits == "" or hex.digits.byte_len() > 4
    hex.end += 1
  } else if hex.end != i + 6 {
    return invalid
  }
  let padded = "0000".byte_slice(0, 4 - hex.digits.byte_len()) + hex.digits
  guard let decoded = json.decode("\"\\u" + padded + "\"") else { return invalid }
  IdentifierEscape(decoded.require(Str) ?? "", hex.end)
}

pure scan_word(state: Cursor) -> Cursor {
  var s = state
  let text = s.source.text
  var part = s.start
  var end = s.end
  while end < text.byte_len() {
    let b = text.byte_at(end) ?? -1
    if b < 128 and b != 92 {
      break unless (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b == 36 or b == 95 or
        (end != s.start and b >= 48 and b <= 57)
      end += 1
      continue
    }
    let ch = scalar(text, end)
    if ch == "\\" {
      let escaped = identifier_escape(text, end)
      break when ! identifier_part(escaped.value, end == s.start)
      s.text += text.byte_slice(part, end - part) + escaped.value
      end = escaped.end
      part = end
    } else {
      break when ! identifier_part(ch, end == s.start)
      end += ch.byte_len()
    }
  }
  s.end = end
  if s.end > s.start {
    s.kind = .Word
    s.text += text.byte_slice(part, s.end - part)
  }
  s
}

pure digit(b: Int, base: Int) -> Bool {
  return true when base == 16 and ((b >= 65 and b <= 70) or (b >= 97 and b <= 102))
  b >= 48 and b <= 57 and b - 48 < base
}

pure invalid_separator(state: Cursor) -> Cursor {
  problem_at(state, state.end - 1, "TS6188", "Numeric separators are not allowed here.")
}

pure scan_number_fragment(state: Cursor, base: Int, exponent = false) -> Cursor {
  var s = state
  let text = s.source.text
  var has_digits = false
  var separator = false
  while s.end < text.byte_len() {
    let b = text.byte_at(s.end) ?? -1
    if digit(b, base) {
      s.end += 1
      has_digits = true
      separator = false
    } else if b == 95 {
      s.end += 1
      if ! has_digits {
        s = invalid_separator(s)
      } else if separator {
        s = problem_at(s, s.end - 1, "TS6189", "Multiple consecutive numeric separators are not permitted.")
      } else {
        separator = true
      }
    } else {
      break
    }
  }
  if separator { s = invalid_separator(s) }
  if ! has_digits {
    return problem_at(s, s.end, "TS1124", "Digit expected.") when exponent
    return problem_at(s, s.end, "TS1177", "Binary digit expected.") when base == 2
    return problem_at(s, s.end, "TS1178", "Octal digit expected.") when base == 8
    return problem_at(s, s.end, "TS1125", "Hexadecimal digit expected.") when base == 16
  }
  s
}

pure scan_number(state: Cursor) -> Cursor {
  var s = state
  let text = s.source.text
  s.kind = .Numeric
  var leading_zero = false
  if text.byte_at(s.start) == 48 {
    let next = text.byte_at(s.start + 1) ?? -1
    var base = 10
    if next in [88, 120] { base = 16 }
    if next in [66, 98] { base = 2 }
    if next in [79, 111] { base = 8 }
    if base != 10 {
      s.end += 2
      s = scan_number_fragment(s, base)
      if text.byte_at(s.end) == 110 { s.end += 1 }
      return s
    }
    if next == 95 {
      s.end += 2
      s = invalid_separator(s)
      s.end = s.start
    }
    if digit(next, 10) {
      while digit(text.byte_at(s.end) ?? -1, 10) { s.end += 1 }
      let raw = text.byte_slice(s.start, s.end - s.start)
      if rx"^0[0-7]+$".matches(raw) {
        var first_digit = 1
        while first_digit < raw.byte_len() - 1 and raw.byte_at(first_digit) == 48 { first_digit += 1 }
        let digits = raw.byte_slice(first_digit, raw.byte_len() - first_digit)
        return problem(s, "TS1121", f"Octal literals are not allowed. Use the syntax '0o{digits}'.")
      }
      leading_zero = true
    }
  }
  if ! leading_zero { s = scan_number_fragment(s, 10) }
  let fixed_end = s.end
  if text.byte_at(s.end) == 46 {
    s.end += 1
    s = scan_number_fragment(s, 10)
  }
  let scientific = (text.byte_at(s.end) ?? -1) in [69, 101]
  if scientific {
    s.end += 1
    if (text.byte_at(s.end) ?? -1) in [43, 45] { s.end += 1 }
    s = scan_number_fragment(s, 10, exponent: true)
  }
  return problem(s, "TS1489", "Decimals with leading zeros are not allowed.") when leading_zero
  let bigint = fixed_end == s.end and text.byte_at(s.end) == 110
  if bigint { s.end += 1 }
  if identifier_part(scalar(text, s.end), true) {
    let end = s.end
    var lookahead = s
    lookahead.start = end
    lookahead = scan_word(lookahead)
    s.end = lookahead.end
    if ! bigint and end > fixed_end and s.end == end + 1 and lookahead.text == "n" {
      return problem(s, "TS1352", "A bigint literal cannot use exponential notation.") when scientific
      return problem(s, "TS1353", "A bigint literal must be an integer.")
    }
    s = problem_at(s, end, "TS1351", "An identifier or keyword cannot immediately follow a numeric literal.")
    s.end = end
  } else if fixed_end == s.end and rx"^[0-9]+$".matches(text.byte_slice(s.start, s.end - s.start)) {
    s.kind = .Integer
  }
  s
}

## Scan one token, accumulating diagnostics until drained by the consumer.
export pure scan(state: Cursor) -> Cursor {
  var s = state
  s.newline = false
  s = trivia(s)
  s.start = s.end
  s.text = ""
  let text = s.source.text
  if s.end == text.byte_len() {
    s.kind = .End
    return s
  }
  let b = text.byte_at(s.end) ?? -1
  return scan_string(s, text.byte_slice(s.end, 1)) when b == 39 or b == 34
  return scan_template(s) when b == 96
  if (b >= 48 and b <= 57) or (b == 46 and digit(text.byte_at(s.end + 1) ?? -1, 10)) {
    s = scan_number(s)
  } else {
    if b >= 128 or b == 92 or b == 36 or b == 95 or (b >= 65 and b <= 90) or (b >= 97 and b <= 122) {
      s = scan_word(s)
      return s when s.end > s.start
    }
    s.kind = .Punctuation
    s.end += if b < 128 { 1 } else { scalar(text, s.end).byte_len() }
  }
  s.text = text.byte_slice(s.start, s.end - s.start)
  s
}

## Clear the diagnostic buffer after the caller consumes state.diagnostics.
export pure drain(state: Cursor) -> Cursor {
  var s = state
  s.diagnostics = []
  s
}

## Return the first significant token or EOF.
export pure first(source: model.Source) -> Cursor {
  scan(Cursor(source:, start: 0, end: 0, kind: .End, text: "", newline: false, diagnostics: [], directives: []))
}

## In expression context a single type closer may begin a shift or comparison.
export pure re_scan_greater_than_token(state: Cursor) -> Cursor {
  return state when state.text != ">"
  var s = state
  let text = s.source.text
  while s.end - s.start < 3 and text.byte_at(s.end) == 62 { s.end += 1 }
  if text.byte_at(s.end) == 61 { s.end += 1 }
  s.text = text.byte_slice(s.start, s.end - s.start)
  s
}

## In expression context consume the literal as one punctuation token.
## The caller validates the regular expression body and flags separately.
export pure re_scan_slash_token(state: Cursor) -> Cursor {
  return state when state.text != "/"
  var s = state
  let text = s.source.text
  var escaped = false
  var in_class = false
  while s.end < text.byte_len() {
    let ch = scalar(text, s.end)
    break when line_break(ch)
    s.end += ch.byte_len()
    if escaped {
      escaped = false
    } else if ch == "\\" {
      escaped = true
    } else if ch == "[" {
      in_class = true
    } else if ch == "]" {
      in_class = false
    } else if ch == "/" and ! in_class {
      while s.end < text.byte_len() {
        let flag = scalar(text, s.end)
        break unless identifier_part(flag, false)
        s.end += flag.byte_len()
      }
      s.text = text.byte_slice(s.start, s.end - s.start)
      return s
    }
  }
  s.text = text.byte_slice(s.start, s.end - s.start)
  problem(s, "TS1161", "Unterminated regular expression literal.")
}
