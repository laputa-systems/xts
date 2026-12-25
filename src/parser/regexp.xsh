##! Validation of regular expression literals as Microsoft 7.1.2 reports it for a target of ESNext.
use src.parser.unicodeproperties
use src.scanner.scanner
use src.scanner.unicode

## A diagnostic the checker reports for a regular expression literal, at a byte offset of the source.
export type Problem = {code: Str, message: Str, start: Int, length: Int}

## The first problem in source order, or unknown when the pattern uses a form this validator does not decide.
export type Verdict = {problem: Problem?, unknown: Bool}

type Reference = {name: Str, start: Int, end: Int}

type Backreference = {value: Int, start: Int, end: Int}

type IdentifierEscape = {ok: Bool, point: Int, next: Int}

type EscapePoint = {point: Int, next: Int, extended: Bool}

type Pattern = {
  text: Str,
  pos: Int,
  end: Int,
  unicode: Bool,
  sets: Bool,
  named: Bool,
  groups: Int,
  specifiers: Str,
  scopes: List[Str],
  references: List[Reference],
  backreferences: List[Backreference],
  problems: List[Problem],
  digits: Str,
  value: Int,
  matched: Bool,
  modifiers: Str,
  may_contain_strings: Bool,
  pending_low: Int,
}

const no_value = -1

const wide_value = -2

const invalid_value = -3

const flag_letters = ["d", "g", "i", "m", "s", "u", "v", "y"]

const modifier_letters = ["i", "m", "s"]

const messages: Map[Str] = {
  TS1005: "'{0}' expected.",
  TS1125: "Hexadecimal digit expected.",
  TS1126: "Unexpected end of text.",
  TS1198: "An extended Unicode escape value must be between 0x0 and 0x10FFFF inclusive.",
  TS1199: "Unterminated Unicode escape sequence.",
  TS1487: "Octal escape sequences are not allowed. Use the syntax '{0}'.",
  TS1488: "Escape sequence '{0}' is not allowed.",
  TS1499: "Unknown regular expression flag.",
  TS1500: "Duplicate regular expression flag.",
  TS1502: "The Unicode (u) flag and the Unicode Sets (v) flag cannot be set simultaneously.",
  TS1504: "Subpattern flags must be present when there is a minus sign.",
  TS1505: "Incomplete quantifier. Digit expected.",
  TS1506: "Numbers out of order in quantifier.",
  TS1507: "There is nothing available for repetition.",
  TS1508: "Unexpected '{0}'. Did you mean to escape it with backslash?",
  TS1509: "This regular expression flag cannot be toggled within a subpattern.",
  TS1510: "'\\k' must be followed by a capturing group name enclosed in angle brackets.",
  TS1511: "'\\q' is only available inside character class.",
  TS1512: "'\\c' must be followed by an ASCII letter.",
  TS1513: "Undetermined character escape.",
  TS1514: "Expected a capturing group name.",
  TS1515: "Named capturing groups with the same name must be mutually exclusive to each other.",
  TS1516: "A character class range must not be bounded by another character class.",
  TS1517: "Range out of order in character class.",
  TS1518: "Anything that would possibly match more than a single character is invalid inside a negated character class.",
  TS1519: "Operators must not be mixed within a character class. Wrap it in a nested class instead.",
  TS1520: "Expected a class set operand.",
  TS1521: "'\\q' must be followed by string alternatives enclosed in braces.",
  TS1522: "A character class must not contain a reserved double punctuator. Did you mean to escape it with backslash?",
  TS1523: "Expected a Unicode property name.",
  TS1524: "Unknown Unicode property name.",
  TS1525: "Expected a Unicode property value.",
  TS1526: "Unknown Unicode property value.",
  TS1527: "Expected a Unicode property name or value.",
  TS1528: "Any Unicode property that would possibly match more than a single character is only available when the Unicode Sets (v) flag is set.",
  TS1529: "Unknown Unicode property name or value.",
  TS1530: "Unicode property value expressions are only available when the Unicode (u) flag or the Unicode Sets (v) flag is set.",
  TS1531: "'\\{0}' must be followed by a Unicode property value expression enclosed in braces.",
  TS1532: "There is no capturing group named '{0}' in this regular expression.",
  TS1533: "This backreference refers to a group that does not exist. There are only {0} capturing groups in this regular expression.",
  TS1534: "This backreference refers to a group that does not exist. There are no capturing groups in this regular expression.",
  TS1535: "This character cannot be escaped in a regular expression.",
  TS1536: "Octal escape sequences and backreferences are not allowed in a character class. If this was intended as an escape sequence, use the syntax '{0}' instead.",
  TS1537: "Decimal escape sequences and backreferences are not allowed in a character class.",
  TS1538: "Unicode escape sequences are only available when the Unicode (u) flag or the Unicode Sets (v) flag is set.",
}

pure at(r: Pattern, index: Int) -> Int {
  r.text.byte_at(index) ?? -1
}

pure cur(r: Pattern) -> Int {
  r.text.byte_at(r.pos) ?? -1
}

pure ascii_letter(b: Int) -> Bool {
  (b >= 65 and b <= 90) or (b >= 97 and b <= 122)
}

pure digit(b: Int) -> Bool {
  b >= 48 and b <= 57
}

pure octal_digit(b: Int) -> Bool {
  b >= 48 and b <= 55
}

pure hex_digit(b: Int) -> Bool {
  digit(b) or (b >= 65 and b <= 70) or (b >= 97 and b <= 102)
}

pure word_character(b: Int) -> Bool {
  ascii_letter(b) or digit(b) or b == 95
}

pure high_surrogate(point: Int) -> Bool {
  point >= 55296 and point <= 56319
}

pure low_surrogate(point: Int) -> Bool {
  point >= 56320 and point <= 57343
}

pure hex_value(digits: Str) -> Int {
  var total = 0
  for i in range(digits.byte_len()) {
    let b = digits.byte_at(i) ?? 48
    let nibble = if digit(b) { b - 48 } else if b >= 97 { b - 87 } else { b - 55 }
    total = total * 16 + nibble
    return 1114112 when total > 1114111
  }
  total
}

pure has_name(names: Str, name: Str) -> Bool {
  f",{name}," in names
}

pure two_hex(number: Int) -> Str {
  let alphabet = "0123456789abcdef"
  alphabet.byte_slice(number / 16 % 16, 1) + alphabet.byte_slice(number % 16, 1)
}

pure fail(state: Pattern, code: Str, start: Int, length: Int, argument = "") -> Pattern {
  var r = state
  let template = messages.get(code) ?? ""
  r.problems += [Problem(code:, message: template.replace("{0}", with: argument), start:, length:)]
  r
}

pure expect_byte(state: Pattern, byte: Int, label: Str) -> Pattern {
  var r = state
  if cur(r) == byte {
    r.pos += 1
    return r
  }
  fail(r, "TS1005", r.pos, 0, label)
}

pure digits_run(state: Pattern) -> Pattern {
  var r = state
  let start = r.pos
  while r.pos < r.end and digit(cur(r)) { r.pos += 1 }
  r.digits = r.text.byte_slice(start, r.pos - start)
  r
}

pure word_run(state: Pattern) -> Pattern {
  var r = state
  let start = r.pos
  while r.pos < r.end and word_character(cur(r)) { r.pos += 1 }
  r.digits = r.text.byte_slice(start, r.pos - start)
  r
}

pure compare_decimals(left: Str, right: Str) -> Int {
  var a = left
  var b = right
  while a.starts_with("0") { a = a.byte_slice(1, a.byte_len() - 1) }
  while b.starts_with("0") { b = b.byte_slice(1, b.byte_len() - 1) }
  return a.byte_len() - b.byte_len() when a.byte_len() != b.byte_len()
  return 0 when a == b
  if a < b { -1 } else { 1 }
}

pure source_character(state: Pattern) -> Pattern {
  var r = state
  if r.pos >= r.end {
    r.value = no_value
    return r
  }
  let c = scanner.scalar(r.text, r.pos)
  let point = c.ord() ?? 65533
  if !r.unicode {
    guard r.pending_low == 0 else {
      r.pos += c.byte_len()
      r.value = r.pending_low
      r.pending_low = 0
      return r
    }
    if point >= 65536 {
      r.pending_low = 56320 + (point - 65536) % 1024
      r.value = 55296 + (point - 65536) / 1024
      return r
    }
  }
  r.pos += c.byte_len()
  r.value = point
  r
}

pure unicode_escape(state: Pattern, report: Bool) -> Pattern {
  var r = state
  r.pos += 2
  let start = r.pos
  let extended = cur(r) == 123
  var count = 0
  var minimum = 4
  var many = false
  if extended {
    r.pos += 1
    minimum = 1
    many = true
  }
  let digits_start = r.pos
  while count < minimum or many {
    break unless hex_digit(cur(r))
    count += 1
    r.pos += 1
  }
  if count < minimum {
    if report { r = fail(r, "TS1125", r.pos, 0) }
    r.value = invalid_value
    return r
  }
  let point = hex_value(r.text.byte_slice(digits_start, r.pos - digits_start))
  r.value = point
  return r unless extended
  var invalid = false
  if point > 1114111 {
    if report { r = fail(r, "TS1198", start + 1, r.pos - start - 1) }
    invalid = true
  }
  if r.pos >= r.end {
    if report { r = fail(r, "TS1126", r.pos, 0) }
    invalid = true
  } else if cur(r) == 125 {
    r.pos += 1
  } else {
    if report { r = fail(r, "TS1199", r.pos, 0) }
    invalid = true
  }
  if invalid { r.value = invalid_value }
  r
}

pure escape_sequence(state: Pattern, atom: Bool) -> Pattern {
  var r = state
  let start = r.pos
  r.pos += 1
  let ch = cur(r)
  if ch < 0 {
    r = fail(r, "TS1126", r.pos, 0)
    r.value = no_value
    return r
  }
  r.pos += 1
  if ch >= 48 and ch <= 55 {
    if ch == 48 and !digit(cur(r)) {
      r.value = 0
      return r
    }
    if ch <= 51 and octal_digit(cur(r)) { r.pos += 1 }
    if octal_digit(cur(r)) { r.pos += 1 }
    var code = 0
    for i in range(start + 1, r.pos) { code = code * 8 + ((r.text.byte_at(i) ?? 48) - 48) }
    let escape = "\\x" + two_hex(code)
    if !atom and ch != 48 {
      r = fail(r, "TS1536", start, r.pos - start, escape)
    } else {
      r = fail(r, "TS1487", start, r.pos - start, escape)
    }
    r.value = code
    return r
  }
  if ch == 56 or ch == 57 {
    if !atom {
      r = fail(r, "TS1537", start, r.pos - start)
    } else {
      r = fail(r, "TS1488", start, r.pos - start, r.text.byte_slice(start, r.pos - start))
    }
    r.value = ch
    return r
  }
  if ch == 98 {
    r.value = 8
  } else if ch == 116 {
    r.value = 9
  } else if ch == 110 {
    r.value = 10
  } else if ch == 118 {
    r.value = 11
  } else if ch == 102 {
    r.value = 12
  } else if ch == 114 {
    r.value = 13
  } else if ch == 39 or ch == 34 {
    r.value = ch
  } else if ch == 117 {
    let extended = cur(r) == 123
    r.pos -= 2
    r = unicode_escape(r, true)
    let point = r.value
    if extended {
      if !r.unicode { r = fail(r, "TS1538", start, r.pos - start) }
      r.value = if point == invalid_value { wide_value } else { point }
      return r
    }
    if point == invalid_value {
      r.value = wide_value
      return r
    }
    if high_surrogate(point) and r.unicode and cur(r) == 92 and at(r, r.pos + 1) == 117 and at(r, r.pos + 2) != 123 {
      let saved = r.pos
      r = unicode_escape(r, true)
      if low_surrogate(r.value) {
        r.value = 65536 + (point - 55296) * 1024 + (r.value - 56320)
        return r
      }
      r.pos = saved
    }
    r.value = point
  } else if ch == 120 {
    while r.pos < start + 4 {
      guard hex_digit(cur(r)) else {
        r = fail(r, "TS1125", r.pos, 0)
        r.value = wide_value
        return r
      }
      r.pos += 1
    }
    r.value = hex_value(r.text.byte_slice(start + 2, 2))
  } else if ch == 13 {
    if cur(r) == 10 { r.pos += 1 }
    r.value = no_value
  } else if ch == 10 {
    r.value = no_value
  } else {
    var point = ch
    if ch >= 128 {
      r.pos -= 1
      let c = scanner.scalar(r.text, r.pos)
      point = c.ord() ?? 65533
      r.pos += c.byte_len()
    }
    if point == 8232 or point == 8233 {
      r.value = no_value
      return r
    }
    if r.unicode { r = fail(r, "TS1535", start, r.pos - start) }
    r.value = point
  }
  r
}

pure character_escape(state: Pattern, atom: Bool) -> Pattern {
  var r = state
  let ch = cur(r)
  if ch < 0 {
    r = fail(r, "TS1513", r.pos - 1, 1)
    r.value = 92
    return r
  }
  if ch == 99 {
    r.pos += 1
    let letter = cur(r)
    if ascii_letter(letter) {
      r.pos += 1
      r.value = letter % 32
      return r
    }
    if r.unicode {
      r = fail(r, "TS1512", r.pos - 2, 2)
    } else if atom {
      r.pos -= 1
      r.value = 92
      return r
    }
    r.value = if letter < 0 { 65533 } else { letter }
    return r
  }
  if ch in [94, 36, 47, 92, 46, 42, 43, 63, 40, 41, 91, 93, 123, 125, 124] {
    r.pos += 1
    r.value = ch
    return r
  }
  r.pos -= 1
  escape_sequence(r, atom)
}

pure non_binary_name(name: Str) -> Str {
  return "General_Category" when name in ["General_Category", "gc"]
  return "Script" when name in ["Script", "sc"]
  return "Script_Extensions" when name in ["Script_Extensions", "scx"]
  ""
}

pure property_values(name: Str) -> List[Str] {
  return unicodeproperties.category_values when name == "General_Category"
  unicodeproperties.script_values
}

pure class_escape(state: Pattern) -> Pattern {
  var r = state
  r.matched = false
  let start = r.pos - 1
  let ch = cur(r)
  if ch in [100, 68, 115, 83, 119, 87] {
    r.pos += 1
    r.matched = true
    return r
  }
  return r unless ch == 80 or ch == 112
  let complement = ch == 80
  r.pos += 1
  if cur(r) != 123 {
    if r.unicode {
      r = fail(r, "TS1531", r.pos - 2, 2, r.text.byte_slice(r.pos - 1, 1))
      r.matched = true
      return r
    }
    r.pos -= 1
    return r
  }
  r.pos += 1
  let name_start = r.pos
  r = word_run(r)
  let word = r.digits
  if cur(r) == 61 {
    let property = non_binary_name(word)
    if r.pos == name_start {
      r = fail(r, "TS1523", r.pos, 0)
    } else if property == "" {
      r = fail(r, "TS1524", name_start, r.pos - name_start)
    }
    r.pos += 1
    let value_start = r.pos
    r = word_run(r)
    let value = r.digits
    if r.pos == value_start {
      r = fail(r, "TS1525", r.pos, 0)
    } else if property != "" and value not in property_values(property) {
      r = fail(r, "TS1526", value_start, r.pos - value_start)
    }
  } else if r.pos == name_start {
    r = fail(r, "TS1527", r.pos, 0)
  } else if word in unicodeproperties.string_properties {
    if !r.sets {
      r = fail(r, "TS1528", name_start, r.pos - name_start)
    } else if complement {
      r = fail(r, "TS1518", name_start, r.pos - name_start)
    } else {
      r.may_contain_strings = true
    }
  } else if word not in unicodeproperties.category_values and word not in unicodeproperties.binary_properties {
    r = fail(r, "TS1529", name_start, r.pos - name_start)
  }
  r = expect_byte(r, 125, "}")
  if !r.unicode and !r.sets { r = fail(r, "TS1530", start, r.pos - start) }
  r.matched = true
  r
}

pure identifier_point(point: Int, initial: Bool) -> Bool {
  return true when !initial and point >= 48 and point <= 57
  return point in [36, 95] or (point >= 65 and point <= 90) or (point >= 97 and point <= 122) when point < 128
  point >= 128 and unicode.identifier(point, initial)
}

pure point_unit(n: Int) -> Str {
  let alphabet = "0123456789abcdef"
  "\\u" + alphabet.byte_slice(n / 4096 % 16, 1) + alphabet.byte_slice(n / 256 % 16, 1) + alphabet.byte_slice(n / 16 % 16, 1) + alphabet.byte_slice(n % 16, 1)
}

pure point_text(point: Int) -> Str {
  var encoded = point_unit(point)
  if point > 65535 {
    let n = point - 65536
    encoded = point_unit(55296 + n / 1024) + point_unit(56320 + n % 1024)
  }
  guard let decoded = json.decode("\"" + encoded + "\"") else { return "" }
  decoded.require(Str) ?? ""
}

pure unicode_escape_at(text: Str, pos: Int, limit: Int) -> EscapePoint? {
  return null when pos + 1 >= limit or (text.byte_at(pos) ?? -1) != 92 or (text.byte_at(pos + 1) ?? -1) != 117
  if pos + 2 < limit and (text.byte_at(pos + 2) ?? -1) == 123 {
    var cursor = pos + 3
    while cursor < limit and hex_digit(text.byte_at(cursor) ?? -1) { cursor += 1 }
    return null when cursor == pos + 3 or cursor >= limit or (text.byte_at(cursor) ?? -1) != 125
    let value = hex_value(text.byte_slice(pos + 3, cursor - pos - 3))
    return null when value > 1114111
    return EscapePoint(point: value, next: cursor + 1, extended: true)
  }
  return null when pos + 6 > limit
  for i in range(pos + 2, pos + 6) {
    guard hex_digit(text.byte_at(i) ?? -1) else { return null }
  }
  EscapePoint(point: hex_value(text.byte_slice(pos + 2, 4)), next: pos + 6, extended: false)
}

pure identifier_escape(text: Str, pos: Int, limit: Int, initial: Bool) -> IdentifierEscape {
  let invalid = IdentifierEscape(ok: false, point: 0, next: pos)
  if let first = unicode_escape_at(text, pos, limit) {
    if identifier_point(first.point, initial) {
      return IdentifierEscape(ok: true, point: first.point, next: first.next)
    }
    if !first.extended and high_surrogate(first.point) {
      let second_pos = first.next
      if second_pos + 2 < limit and (text.byte_at(second_pos) ?? -1) == 92 and (text.byte_at(second_pos + 1) ?? -1) == 117 and (text.byte_at(second_pos + 2) ?? -1) != 123 {
        if let second = unicode_escape_at(text, second_pos, limit) {
          if !second.extended and low_surrogate(second.point) {
            let combined = 65536 + (first.point - 55296) * 1024 + (second.point - 56320)
            if identifier_point(combined, initial) {
              return IdentifierEscape(ok: true, point: combined, next: second.next)
            }
          }
        }
      }
    }
  }
  invalid
}

pure group_name(state: Pattern, reference: Bool) -> Pattern {
  var r = state
  let start = r.pos
  var name = ""
  var ok = false
  if r.pos < r.end {
    let c = scanner.scalar(r.text, r.pos)
    if c == "\\" {
      let escape = identifier_escape(r.text, r.pos, r.end, true)
      if escape.ok {
        name += point_text(escape.point)
        r.pos = escape.next
        ok = true
      }
    } else if c != "" and scanner.identifier_part(c, true) {
      name += c
      r.pos += c.byte_len()
      ok = true
    }
  }
  if ok {
    loop {
      break when r.pos >= r.end
      let c = scanner.scalar(r.text, r.pos)
      break when c == ""
      if c == "\\" {
        let escape = identifier_escape(r.text, r.pos, r.end, false)
        break unless escape.ok
        name += point_text(escape.point)
        r.pos = escape.next
      } else if scanner.identifier_part(c, false) {
        name += c
        r.pos += c.byte_len()
      } else {
        break
      }
    }
  }
  if !ok {
    r.pos = start
    return fail(r, "TS1514", start, 0)
  }
  if reference {
    if !has_name(r.specifiers, name) { r.references += [Reference(name:, start:, end: r.pos)] }
    return r
  }
  var taken = false
  for scope in r.scopes {
    if has_name(scope, name) { taken = true }
  }
  return fail(r, "TS1515", start, r.pos - start) when taken
  if !r.scopes.is_empty() {
    let last = r.scopes.len() - 1
    r.scopes[last] += f"{name},"
  }
  if !has_name(r.specifiers, name) { r.specifiers += f"{name}," }
  r
}

pure class_atom(state: Pattern) -> Pattern {
  var r = state
  return source_character(r) when cur(r) != 92
  r.pos += 1
  let ch = cur(r)
  if ch == 98 {
    r.pos += 1
    r.value = 8
    return r
  }
  if ch == 45 {
    r.pos += 1
    r.value = 45
    return r
  }
  r = class_escape(r)
  if r.matched {
    r.value = no_value
    return r
  }
  character_escape(r, false)
}

pure class_ranges(state: Pattern) -> Pattern {
  var r = state
  r.pending_low = 0
  if cur(r) == 94 { r.pos += 1 }
  while r.pos < r.end {
    return r when cur(r) == 93
    let min_start = r.pos
    r = class_atom(r)
    let low = r.value
    if cur(r) == 45 {
      r.pos += 1
      return r when cur(r) == 93 or r.pos >= r.end
      if low == no_value and r.unicode {
        r = fail(r, "TS1516", min_start, r.pos - 1 - min_start)
      }
      let max_start = r.pos
      r = class_atom(r)
      let high = r.value
      if high == no_value and r.unicode {
        r = fail(r, "TS1516", max_start, r.pos - max_start)
        continue
      }
      continue when low == no_value
      if low >= 0 and high >= 0 and low > high { r = fail(r, "TS1517", min_start, r.pos - min_start) }
    }
  }
  r
}

pure class_exit(r: Pattern) -> Bool {
  return true when r.pos >= r.end
  cur(r) == 93
}

pure two_operator(r: Pattern) -> Bool {
  return false unless r.pos + 1 < r.end
  (at(r, r.pos) == 45 and at(r, r.pos + 1) == 45) or (at(r, r.pos) == 38 and at(r, r.pos + 1) == 38)
}

pure class_set_character(state: Pattern) -> Pattern {
  var r = state
  let ch = cur(r)
  if ch == 92 {
    r.pos += 1
    let inner = cur(r)
    if inner == 98 {
      r.pos += 1
      r.value = 8
      return r
    }
    if inner in [38, 45, 33, 35, 37, 44, 58, 59, 60, 61, 62, 64, 96, 126] {
      r.pos += 1
      r.value = inner
      return r
    }
    return character_escape(r, false)
  }
  if r.pos + 1 < r.end and ch == at(r, r.pos + 1) {
    if ch in [38, 33, 35, 37, 42, 43, 44, 46, 58, 59, 60, 61, 62, 63, 64, 96, 126] {
      r = fail(r, "TS1522", r.pos, 2)
      r.pos += 2
      r.value = wide_value
      return r
    }
  }
  if ch in [47, 40, 41, 91, 93, 123, 125, 45, 124] {
    r = fail(r, "TS1508", r.pos, 1, r.text.byte_slice(r.pos, 1))
    r.pos += 1
    r.value = wide_value
    return r
  }
  source_character(r)
}

pure class_string_contents(state: Pattern) -> Pattern {
  var r = state
  var count = 0
  while r.pos < r.end {
    let ch = cur(r)
    if ch == 125 {
      if count != 1 { r.may_contain_strings = true }
      return r
    }
    if ch == 124 {
      if count != 1 { r.may_contain_strings = true }
      r.pos += 1
      count = 0
    } else {
      r = class_set_character(r)
      count += 1
    }
  }
  r
}

pure class_set_operand(state: Pattern) -> Pattern {
  var r = state
  r.may_contain_strings = false
  let ch = cur(r)
  if ch == 91 {
    r.pos += 1
    r = class_set_expression(r)
    r = expect_byte(r, 93, "]")
    r.value = no_value
    return r
  }
  if ch == 92 {
    r.pos += 1
    r = class_escape(r)
    if r.matched {
      r.value = no_value
      return r
    }
    if cur(r) == 113 {
      r.pos += 1
      if cur(r) == 123 {
        r.pos += 1
        r = class_string_contents(r)
        r = expect_byte(r, 125, "}")
        r.value = no_value
        return r
      }
      r = fail(r, "TS1521", r.pos - 2, 2)
      r.value = no_value
      return r
    }
    r.pos -= 1
  }
  class_set_character(r)
}

pure class_sub_expression(state: Pattern, intersection: Bool) -> Pattern {
  var r = state
  var expression_may = r.may_contain_strings
  while r.pos < r.end {
    let ch = cur(r)
    break when class_exit(r)
    if ch == 45 {
      r.pos += 1
      if cur(r) == 45 {
        r.pos += 1
        if intersection { r = fail(r, "TS1519", r.pos - 2, 2) }
      } else {
        r = fail(r, "TS1519", r.pos - 1, 1)
      }
    } else if ch == 38 {
      r.pos += 1
      if cur(r) == 38 {
        r.pos += 1
        if !intersection { r = fail(r, "TS1519", r.pos - 2, 2) }
        if cur(r) == 38 {
          r = fail(r, "TS1508", r.pos, 1, "&")
          r.pos += 1
        }
      } else {
        r = fail(r, "TS1508", r.pos - 1, 1, "&")
      }
    } else {
      if intersection {
        r = fail(r, "TS1005", r.pos, 0, "&&")
      } else {
        r = fail(r, "TS1005", r.pos, 0, "--")
      }
    }
    if class_exit(r) {
      r = fail(r, "TS1520", r.pos, 0)
      break
    }
    r = class_set_operand(r)
    if intersection { expression_may = expression_may and r.may_contain_strings }
  }
  r.may_contain_strings = expression_may
  r
}

pure class_set_expression(state: Pattern) -> Pattern {
  var r = state
  var complement = false
  if cur(r) == 94 {
    r.pos += 1
    complement = true
  }
  return r when class_exit(r)
  var start = r.pos
  var operand = no_value
  if two_operator(r) {
    r = fail(r, "TS1520", r.pos, 0)
    r.may_contain_strings = false
  } else {
    r = class_set_operand(r)
    operand = r.value
  }
  var expression_may = false
  let ch = cur(r)
  if ch == 45 {
    if r.pos + 1 < r.end and at(r, r.pos + 1) == 45 {
      if complement and r.may_contain_strings { r = fail(r, "TS1518", start, r.pos - start) }
      expression_may = r.may_contain_strings
      r = class_sub_expression(r, false)
      r.may_contain_strings = !complement and expression_may
      return r
    }
  } else if ch == 38 {
    if r.pos + 1 < r.end and at(r, r.pos + 1) == 38 {
      r = class_sub_expression(r, true)
      if complement and r.may_contain_strings { r = fail(r, "TS1518", start, r.pos - start) }
      expression_may = r.may_contain_strings
      r.may_contain_strings = !complement and expression_may
      return r
    }
  } else {
    if complement and r.may_contain_strings { r = fail(r, "TS1518", start, r.pos - start) }
    expression_may = r.may_contain_strings
  }
  while r.pos < r.end {
    let c = cur(r)
    if c == 45 {
      r.pos += 1
      if class_exit(r) {
        r.may_contain_strings = !complement and expression_may
        return r
      }
      if cur(r) == 45 {
        r.pos += 1
        r = fail(r, "TS1519", r.pos - 2, 2)
        start = r.pos - 2
        operand = wide_value
        continue
      }
      if operand == no_value { r = fail(r, "TS1516", start, r.pos - 1 - start) }
      let second_start = r.pos
      r = class_set_operand(r)
      let second = r.value
      if complement and r.may_contain_strings { r = fail(r, "TS1518", second_start, r.pos - second_start) }
      expression_may = expression_may or r.may_contain_strings
      if second == no_value {
        r = fail(r, "TS1516", second_start, r.pos - second_start)
      } else if operand >= 0 and second >= 0 and operand > second {
        r = fail(r, "TS1517", start, r.pos - start)
      }
    } else if c == 38 and r.pos + 1 < r.end and at(r, r.pos + 1) == 38 {
      start = r.pos
      r.pos += 2
      r = fail(r, "TS1519", r.pos - 2, 2)
      if cur(r) == 38 {
        r = fail(r, "TS1508", r.pos, 1, "&")
        r.pos += 1
      }
      operand = wide_value
      continue
    }
    break when class_exit(r)
    start = r.pos
    if two_operator(r) {
      r = fail(r, "TS1519", r.pos, 2)
      r.pos += 2
      operand = wide_value
    } else {
      r = class_set_operand(r)
      operand = r.value
      if complement and r.may_contain_strings { r = fail(r, "TS1518", start, r.pos - start) }
      expression_may = expression_may or r.may_contain_strings
    }
  }
  r.may_contain_strings = !complement and expression_may
  r
}

pure alternative(state: Pattern, in_group: Bool) -> Pattern {
  var r = state
  var quantifiable = false
  while r.pos < r.end {
    let start = r.pos
    let ch = cur(r)
    if ch == 94 or ch == 36 {
      r.pos += 1
      quantifiable = false
    } else if ch == 92 {
      r.pos += 1
      if cur(r) == 98 or cur(r) == 66 {
        r.pos += 1
        quantifiable = false
      } else {
        r = atom_escape(r)
        quantifiable = true
      }
    } else if ch == 40 {
      r.pos += 1
      if cur(r) == 63 {
        r.pos += 1
        let next = cur(r)
        if next == 61 or next == 33 {
          r.pos += 1
          quantifiable = !r.unicode
        } else if next == 60 {
          r.pos += 1
          if cur(r) == 61 or cur(r) == 33 {
            r.pos += 1
            quantifiable = false
          } else {
            r = group_name(r, false)
            r = expect_byte(r, 62, ">")
            r.groups += 1
            quantifiable = true
          }
        } else {
          let flags_start = r.pos
          r = pattern_modifiers(r, "")
          if cur(r) == 45 {
            r.pos += 1
            r = pattern_modifiers(r, r.modifiers)
            if r.pos == flags_start + 1 { r = fail(r, "TS1504", flags_start, r.pos - flags_start) }
          }
          r = expect_byte(r, 58, ":")
          quantifiable = true
        }
      } else {
        r.groups += 1
        quantifiable = true
      }
      r = disjunction(r, true)
      r = expect_byte(r, 41, ")")
    } else if ch == 123 or ch == 42 or ch == 43 or ch == 63 {
      if ch == 123 {
        r.pos += 1
        let digits_start = r.pos
        r = digits_run(r)
        let low = r.digits
        if !r.unicode and low == "" {
          quantifiable = true
          continue
        }
        if cur(r) == 44 {
          r.pos += 1
          r = digits_run(r)
          let high = r.digits
          if low == "" {
            if high != "" or cur(r) == 125 {
              r = fail(r, "TS1505", digits_start, 0)
            } else {
              r = fail(r, "TS1508", start, 1, "{")
              quantifiable = true
              continue
            }
          } else if high != "" and compare_decimals(low, high) > 0 and (r.unicode or cur(r) == 125) {
            r = fail(r, "TS1506", digits_start, r.pos - digits_start)
          }
        } else if low == "" {
          if r.unicode { r = fail(r, "TS1508", start, 1, "{") }
          quantifiable = true
          continue
        }
        if cur(r) != 125 {
          if r.unicode {
            r = fail(r, "TS1005", r.pos, 0, "}")
            r.pos -= 1
          } else {
            quantifiable = true
            continue
          }
        }
      }
      r.pos += 1
      if cur(r) == 63 { r.pos += 1 }
      if !quantifiable { r = fail(r, "TS1507", start, r.pos - start) }
      quantifiable = false
    } else if ch == 46 {
      r.pos += 1
      quantifiable = true
    } else if ch == 91 {
      r.pos += 1
      if r.sets {
        r = class_set_expression(r)
      } else {
        r = class_ranges(r)
        r.pending_low = 0
      }
      r = expect_byte(r, 93, "]")
      quantifiable = true
    } else if ch == 41 or ch == 93 or ch == 125 {
      return r when ch == 41 and in_group
      if r.unicode or ch == 41 {
        r = fail(r, "TS1508", r.pos, 1, r.text.byte_slice(r.pos, 1))
      }
      r.pos += 1
      quantifiable = true
    } else if ch == 47 or ch == 124 {
      return r
    } else {
      r = source_character(r)
      quantifiable = true
    }
  }
  r
}

pure pattern_modifiers(state: Pattern, current: Str) -> Pattern {
  var r = state
  var seen = current
  while r.pos < r.end {
    let c = scanner.scalar(r.text, r.pos)
    break unless scanner.identifier_part(c, false)
    let size = c.byte_len()
    if c not in flag_letters {
      r = fail(r, "TS1499", r.pos, size)
    } else if c in seen {
      r = fail(r, "TS1500", r.pos, size)
    } else if c not in modifier_letters {
      r = fail(r, "TS1509", r.pos, size)
    } else {
      seen += c
    }
    r.pos += size
  }
  r.modifiers = seen
  r
}

pure atom_escape(state: Pattern) -> Pattern {
  var r = state
  let ch = cur(r)
  if ch == 107 {
    r.pos += 1
    if cur(r) == 60 {
      r.pos += 1
      r = group_name(r, true)
      r = expect_byte(r, 62, ">")
    } else if r.unicode or r.named {
      r = fail(r, "TS1510", r.pos - 2, 2)
    }
    return r
  }
  if ch == 113 and r.sets {
    r.pos += 1
    return fail(r, "TS1511", r.pos - 2, 2)
  }
  r = class_escape(r)
  return r when r.matched
  if ch >= 49 and ch <= 57 {
    let start = r.pos
    r = digits_run(r)
    let value = r.digits.parse_int() ?? 1000000000
    if value > r.groups { r.backreferences += [Backreference(value:, start:, end: r.pos)] }
    return r
  }
  character_escape(r, true)
}

pure disjunction(state: Pattern, in_group: Bool) -> Pattern {
  var r = state
  var collected = ","
  loop {
    r.scopes += [","]
    r = alternative(r, in_group)
    let last = r.scopes.len() - 1
    for name in r.scopes[last].split(",") {
      if name != "" and !has_name(collected, name) { collected += f"{name}," }
    }
    r.scopes = r.scopes[0..last]
    break when cur(r) != 124
    r.pos += 1
  }
  if in_group and !r.scopes.is_empty() {
    let last = r.scopes.len() - 1
    var parent = r.scopes[last]
    for name in collected.split(",") {
      if name != "" and !has_name(parent, name) { parent += f"{name}," }
    }
    r.scopes[last] = parent
  }
  r
}

pure body_problems(state: Pattern) -> Pattern {
  var r = disjunction(state, false)
  for reference in r.references {
    if !has_name(r.specifiers, reference.name) {
      r = fail(r, "TS1532", reference.start, reference.end - reference.start, reference.name)
    }
  }
  for escape in r.backreferences {
    if escape.value > r.groups {
      if r.groups > 0 {
        r = fail(r, "TS1533", escape.start, escape.end - escape.start, f"{r.groups}")
      } else {
        r = fail(r, "TS1534", escape.start, escape.end - escape.start)
      }
    }
  }
  r
}

pure names_groups(text: Str, start: Int, end: Int) -> Bool {
  var escaped = false
  var in_class = false
  for p in range(start, end) {
    let b = text.byte_at(p) ?? -1
    if escaped {
      escaped = false
    } else if b == 91 {
      in_class = true
    } else if b == 92 {
      escaped = true
    } else if b == 93 {
      in_class = false
    } else if !in_class and b == 40 and (text.byte_at(p + 1) ?? -1) == 63 and (text.byte_at(p + 2) ?? -1) == 60 {
      let after = text.byte_at(p + 3) ?? -1
      return true when p + 3 >= end or (after != 61 and after != 33)
    }
  }
  false
}

## Checks the literal that starts at the slash and ends after its flags the way Microsoft 7.1.2 does for a target of ESNext.
export pure validate(source: Str, start: Int, end: Int) -> Verdict {
  var body_end = end
  while body_end > start + 1 and (source.byte_at(body_end - 1) ?? -1) != 47 { body_end -= 1 }
  body_end -= 1
  var r = Pattern(
    text: source, pos: start + 1, end: body_end, unicode: false, sets: false, named: names_groups(source, start + 1, body_end),
    groups: 0, specifiers: ",", scopes: [], references: [], backreferences: [], problems: [],
    digits: "", value: 0, matched: false, modifiers: "", may_contain_strings: false, pending_low: 0,
  )
  var seen = ""
  var p = body_end + 1
  while p < end {
    let c = scanner.scalar(source, p)
    let size = c.byte_len()
    if c not in flag_letters {
      r = fail(r, "TS1499", p, size)
    } else if c in seen {
      r = fail(r, "TS1500", p, size)
    } else if (c == "u" and "v" in seen) or (c == "v" and "u" in seen) {
      r = fail(r, "TS1502", p, size)
    } else {
      seen += c
    }
    p += size
  }
  r.unicode = "u" in seen or "v" in seen
  r.sets = "v" in seen
  r = body_problems(r)
  var first: Problem? = null
  for item in r.problems {
    if let best = first {
      if item.start < best.start { first = item }
    } else {
      first = item
    }
  }
  Verdict(first, false)
}
