##! Contextual UTF-8 scanner for the declaration and call subset.
use src.core.model

## Punctuation is distinguished by token text.
export enum Kind { Word, Integer, Quoted, Punctuation, End }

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

pure problem(state: Cursor, code: Str, message: Str, category: model.Category = .Syntax) -> Cursor {
  var s = state
  s.diagnostics += [model.Diagnostic(
    category:, code:, message:, file: s.source.id, span: model.Span(start: s.start, end: s.end),
  )]
  s
}

pure trivia(state: Cursor) -> Cursor {
  var s = state
  let text = s.source.text
  while s.end < text.byte_len() {
    let c = scalar(text, s.end)
    if line_break(c) {
      s.newline = true
      s.end += c.byte_len()
    } else if c in [" ", "\t", "\u{b}", "\u{c}", "\u{feff}"] or space_separator(c) {
      s.end += c.byte_len()
    } else if c == "/" and (text.byte_at(s.end + 1) ?? -1) in [42, 47] {
      let block = text.byte_at(s.end + 1) == 42
      s.start = s.end
      s.end += 2
      var last = s.end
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
      if rx"^[/\s*]*@ts-(ignore|expect-error)".matches(tail) {
        s.directives += [model.Span(start: s.start, end: s.end)]
      }
    } else {
      break
    }
  }
  s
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
          s = problem(s, "unsupported", "Extended Unicode escape", category: .Unsupported)
        } else {
          for _ in range(digits) {
            guard rx"^[a-fA-F0-9]$".matches(scalar(text, s.end)) else {
              s = problem(s, "TS1125", "Hexadecimal digit expected.")
              break
            }
            s.end += 1
          }
        }
      }
    }
  }
  s.text = text.byte_slice(s.start, s.end - s.start)
  problem(s, "TS1002", "Unterminated string literal.")
}

pure identifier_escape(text: Str, i: Int) -> Str {
  return "" when i + 6 > text.byte_len()
  for j in range(6) {
    return "" when (text.byte_at(i + j) ?? -1) >= 128
  }
  let raw = text.byte_slice(i, 6)
  return "" when ! rx"^\\u[0-9a-fA-F]{4}$".matches(raw)
  guard let decoded = json.decode("\"" + raw + "\"") else { return "" }
  decoded.require(Str) ?? ""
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
  let c = scalar(text, s.end)
  return scan_string(s, c) when c in ["'", "\""]
  if rx"^[0-9]$".matches(c) {
    s.kind = .Integer
    while (text.byte_at(s.end) ?? -1) >= 48 and (text.byte_at(s.end) ?? -1) <= 57 { s.end += 1 }
  } else {
    var part = s.start
    while s.end < text.byte_len() {
      var ch = scalar(text, s.end)
      let escaped = ch == "\\"
      if escaped { ch = identifier_escape(text, s.end) }
      break when ! identifier_part(ch, s.end == s.start)
      if escaped {
        s.text += text.byte_slice(part, s.end - part) + ch
        s.end += 6
        part = s.end
      } else {
        s.end += ch.byte_len()
      }
    }
    if s.end > s.start {
      s.kind = .Word
      s.text += text.byte_slice(part, s.end - part)
      return s
    }
    s.kind = .Punctuation
    s.end += c.byte_len()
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
