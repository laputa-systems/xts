##! The values of constant expressions in enum members, as tsc folds them.
use src.core.model

## Not a constant expression.
export const unfolded = model.Folded(number: null, text: null)

## A constant expression whose value is not computed.
export const beyond = model.Folded(number: null, text: null, beyond: true)

const radixes: Map[Int] = {"0x": 16, "0o": 8, "0b": 2}

## An integer that a double holds exactly, or the double nearest an integer outside that range.
export pure whole(number: Int) -> model.Folded {
  if number > 9007199254740991 or number < -9007199254740991 { float_value(number.float()) } else { model.Folded(number:, text: null) }
}

## A double as a constant value.
export pure float_value(value: Float) -> model.Folded {
  model.Folded(number: null, text: null, float: value)
}

## The double a numeric constant holds.
export pure double_of(value: model.Folded) -> Float? {
  if let number = value.number { return number.float() }
  if let decimal = value.float { return decimal }
  null
}

## Whether a constant holds a known value.
export pure valued(value: model.Folded) -> Bool {
  value.number != null or value.text != null or value.float != null
}

## The text JavaScript writes for a double: its shortest round-trip digits, positional between 1e-6 and 1e21 and exponential outside.
export pure number_text(value: Float) -> Str {
  return "NaN" when value != value
  let infinity = 1.0 / 0.0
  return "Infinity" when value == infinity
  return "-Infinity" when value == -infinity
  let raw = f"{value}"
  return "0" when raw == "-0"
  var sign = ""
  var written = raw
  if raw.starts_with("-") { sign = "-"; written = raw.byte_slice(1, raw.byte_len() - 1) }
  let point = written.find(".") ?? -1
  let head = if point >= 0 { written.byte_slice(0, point) } else { written }
  let tail = if point >= 0 { written.byte_slice(point + 1, written.byte_len() - point - 1) } else { "" }
  let digits_all = head + tail
  var first = 0
  while first < digits_all.byte_len() and digits_all.byte_at(first) == 48 { first += 1 }
  return "0" when first == digits_all.byte_len()
  var last = digits_all.byte_len()
  while last > first + 1 and digits_all.byte_at(last - 1) == 48 { last -= 1 }
  let digits = digits_all.byte_slice(first, last - first)
  let exponent = head.byte_len() - first - 1
  let count = digits.byte_len()
  if exponent >= 0 and exponent < 21 {
    return sign + digits + zeros(exponent + 1 - count) when count <= exponent + 1
    return sign + digits.byte_slice(0, exponent + 1) + "." + digits.byte_slice(exponent + 1, count - exponent - 1)
  }
  return sign + "0." + zeros(-exponent - 1) + digits when exponent < 0 and exponent >= -6
  let mantissa = if count == 1 { digits } else { digits.byte_slice(0, 1) + "." + digits.byte_slice(1, count - 1) }
  let mark = if exponent >= 0 { "+" } else { "-" }
  let magnitude = if exponent >= 0 { exponent } else { -exponent }
  sign + mantissa + "e" + mark + f"{magnitude}"
}

pure fold_double(operator: model.BinaryOperator, left: Float, right: Float) -> model.Folded {
  return float_value(left + right) when operator == .Add
  return float_value(left - right) when operator == .Subtract
  return float_value(left * right) when operator == .Multiply
  return float_value(left / right) when operator == .Divide
  if operator == .Exponent {
    let infinity = 1.0 / 0.0
    let absleft = if left < 0.0 { -left } else { left }
    return float_value(0.0 / 0.0) when right != right or (absleft == 1.0 and (right == infinity or right == -infinity))
    return float_value(left.pow(right))
  }
  beyond
}

pure word_bits(number: Int) -> Int {
  let size = 4294967296
  (number % size + size) % size
}

pure signed_word(number: Int) -> Int {
  let word = word_bits(number)
  if word >= 2147483648 { word - 4294967296 } else { word }
}

pure power_of_two(exponent: Int) -> Int {
  var power = 1
  for _ in range(exponent) { power *= 2 }
  power
}

pure combine_bits(operator: model.BinaryOperator, left: Int, right: Int) -> Int {
  var first = word_bits(left)
  var second = word_bits(right)
  var place = 1
  var total = 0
  for _ in range(32) {
    let a = first % 2
    let b = second % 2
    let on = match operator {
      model.BitwiseAnd => a + b == 2
      model.BitwiseOr => a + b > 0
      else => a + b == 1
    }
    if on { total += place }
    place *= 2
    first = first / 2
    second = second / 2
  }
  signed_word(total)
}

pure shift_count(right: Int) -> Int {
  var count = right % 32
  if count < 0 { count += 32 }
  count
}

pure fold_binary(operator: model.BinaryOperator, left: Int, right: Int) -> model.Folded {
  let small = left < 94906265 and left > -94906265 and right < 94906265 and right > -94906265
  return whole(left + right) when operator == .Add
  return whole(left - right) when operator == .Subtract
  return if small and left != 0 and right != 0 { whole(left * right) } else { beyond } when operator == .Multiply
  return if right > 0 and left >= 0 and left % right == 0 { whole(left / right) } else { beyond } when operator == .Divide
  return if right > 0 and left >= 0 { whole(left % right) } else { beyond } when operator == .Remainder
  if operator in [model.ShiftLeft, model.ShiftRight, model.UnsignedShiftRight] {
    let count = shift_count(right)
    return whole(signed_word(word_bits(word_bits(left) * power_of_two(count)))) when operator == .ShiftLeft
    return whole(word_bits(left) / power_of_two(count)) when operator == .UnsignedShiftRight
    let signed = signed_word(left)
    return whole(signed / power_of_two(count)) when signed >= 0 or count == 0
    let shifted = word_bits(left) / power_of_two(count)
    return whole(signed_word(shifted + 4294967296 - power_of_two(32 - count)))
  }
  return whole(combine_bits(operator, left, right)) when operator in [model.BitwiseAnd, model.BitwiseOr, model.BitwiseXor]
  beyond
}

pure radix_value(raw: Str, radix: Int) -> Int {
  var total = 0
  for index in range(2, raw.byte_len()) {
    let digit = raw.byte_at(index) ?? 48
    total = total * radix + (if digit >= 97 { digit - 87 } else { digit - 48 })
  }
  total
}

pure folded_number(raw: Str) -> model.Folded {
  let written = raw.lower().replace("_", with: "")
  return beyond when written.ends_with("n")
  if written.byte_slice(0, 2) in radixes {
    let radix = radixes[written.byte_slice(0, 2)]
    return if written.byte_len() <= 15 { whole(radix_value(written, radix)) } else { beyond }
  }
  guard let number = written.parse_int() else {
    guard let value = written.parse_float() else { return beyond }
    return float_value(value)
  }
  return whole(number) when written == f"{number}"
  beyond
}

pure plain_digits(text: Str) -> Bool {
  for index in range(text.byte_len()) {
    let byte = text.byte_at(index) ?? 0
    return false when byte < 48 or byte > 57
  }
  true
}

pure strip_leading(text: Str) -> Str {
  var start = 0
  while start < text.byte_len() and text.byte_at(start) == 48 { start += 1 }
  text.byte_slice(start, text.byte_len() - start)
}

pure strip_trailing(text: Str) -> Str {
  var end = text.byte_len()
  while end > 0 and text.byte_at(end - 1) == 48 { end -= 1 }
  text.byte_slice(0, end)
}

pure zeros(count: Int) -> Str {
  var text = ""
  for _ in range(count) { text += "0" }
  text
}

## The text tsc writes inside a string literal for a folded string: non-ASCII characters become uppercase \u escapes.
export pure escaped_text(text: Str) -> Str {
  let upper = "0123456789ABCDEF"
  var out = ""
  var index = 0
  while index < text.byte_len() {
    let byte = text.byte_at(index) ?? 0
    if byte < 128 {
      if byte == 34 { out += "\\\"" } else if byte == 92 { out += "\\\\" } else if byte == 8 { out += "\\b" } else if byte == 9 { out += "\\t" } else if byte == 10 { out += "\\n" } else if byte == 11 { out += "\\v" } else if byte == 12 { out += "\\f" } else if byte == 13 { out += "\\r" } else if byte < 32 or byte == 127 { out += "\\u00" + upper.byte_slice(byte / 16, 1) + upper.byte_slice(byte % 16, 1) } else { out += text.byte_slice(index, 1) }
      index += 1
      continue
    }
    let width = if byte < 224 { 2 } else if byte < 240 { 3 } else { 4 }
    var point = if width == 2 { byte - 192 } else if width == 3 { byte - 224 } else { byte - 240 }
    for step in range(1, width) {
      point = point * 64 + ((text.byte_at(index + step) ?? 128) - 128)
    }
    index += width
    let points = if point > 65535 { [55296 + (point - 65536) / 1024, 56320 + (point - 65536) % 1024] } else { [point] }
    for unit in points {
      out += "\\u" + upper.byte_slice(unit / 4096 % 16, 1) + upper.byte_slice(unit / 256 % 16, 1) + upper.byte_slice(unit / 16 % 16, 1) + upper.byte_slice(unit % 16, 1)
    }
  }
  out
}

## The number text tsc writes for a numeric literal name, normalized as its scanner does. A bigint keeps its suffix.
export pure number_name(raw: Str) -> Str {
  let written = raw.lower().replace("_", with: "")
  return written when written.ends_with("n")
  if written.byte_len() > 2 and written.byte_slice(0, 2) in radixes {
    let radix = radixes[written.byte_slice(0, 2)]
    let digits = written.byte_slice(2, written.byte_len() - 2)
    return raw when digits == "" or digits.byte_len() > 13
    var total = 0
    for index in range(digits.byte_len()) {
      let byte = digits.byte_at(index) ?? 48
      let digit = if byte >= 48 and byte <= 57 { byte - 48 } else if byte >= 97 and byte <= 102 { byte - 87 } else { 99 }
      return raw when digit >= radix
      total = total * radix + digit
    }
    return f"{total}"
  }
  return "0" when written == "0"
  if written.starts_with("0") and written.byte_len() > 1 and !("." in written) and !("e" in written) and plain_digits(written) {
    var octal = true
    for index in range(written.byte_len()) { octal = octal and (written.byte_at(index) ?? 48) < 56 }
    return raw unless octal
    var total = 0
    for index in range(written.byte_len()) { total = total * 8 + (written.byte_at(index) ?? 48) - 48 }
    return f"{total}"
  }
  var mantissa = written
  var exponent = 0
  if "e" in written {
    let parts = written.split("e")
    return raw unless parts.len() == 2
    mantissa = parts[0]
    guard let parsed = parts[1].parse_int() else { return raw }
    exponent = parsed
  }
  let halves = mantissa.split(".")
  return raw when halves.len() > 2
  let before = halves[0]
  let after = if halves.len() == 2 { halves[1] } else { "" }
  return raw when (before == "" and after == "") or !plain_digits(before + after)
  let joined = before + after
  let leading = joined.byte_len() - strip_leading(joined).byte_len()
  let text = strip_leading(joined) |> strip_trailing(_)
  return "0" when text == ""
  let point = before.byte_len() - leading + exponent
  return "0." + zeros(-point) + text when point <= 0 and point > -6
  return text + zeros(point - text.byte_len()) when point >= text.byte_len() and point <= 21
  return text.byte_slice(0, point) + "." + text.byte_slice(point, text.byte_len() - point) when point > 0 and point < text.byte_len() and point <= 21
  let tail = if text.byte_len() > 1 { "." + text.byte_slice(1, text.byte_len() - 1) } else { "" }
  let sign = if point - 1 >= 0 { "+" } else { "" }
  text.byte_slice(0, 1) + tail + "e" + sign + f"{point - 1}"
}

pure folded_string(text: Str) -> model.Folded {
  for index in range(text.byte_len()) {
    let byte = text.byte_at(index) ?? 0
    return beyond when byte < 32 or byte == 34 or byte == 92 or byte == 127
  }
  model.Folded(number: null, text:)
}

pure folded_text(value: model.Folded) -> Str {
  if let number = value.number { return f"{number}" }
  if let decimal = value.float { return number_text(decimal) }
  value.text ?? ""
}

pure hex_value(raw: Str, at: Int) -> Int? {
  let byte = raw.byte_at(at) ?? -1
  return byte - 48 when byte >= 48 and byte <= 57
  return byte - 55 when byte >= 65 and byte <= 70
  return byte - 87 when byte >= 97 and byte <= 102
  null
}

pure hex_digits(number: Int, width: Int) -> Str {
  let alphabet = "0123456789abcdef"
  var text = ""
  var left = number
  for _ in range(width) {
    text = alphabet.byte_slice(left % 16, 1) + text
    left /= 16
  }
  text
}

pure code_point_text(point: Int) -> Str? {
  return null when point < 0 or point > 1114111
  let encoded = if point > 65535 {
    let rest = point - 65536
    "\\u" + hex_digits(55296 + rest / 1024, 4) + "\\u" + hex_digits(56320 + rest % 1024, 4)
  } else {
    "\\u" + hex_digits(point, 4)
  }
  guard let decoded = json.decode("\"" + encoded + "\"") else { return null }
  guard let value = decoded.require(Str) else { return null }
  value
}

pure scalar_text(text: Str, at: Int) -> Str {
  let byte = text.byte_at(at) ?? -1
  return "" when byte < 0
  return text.byte_slice(at, 1) when byte < 128
  return text.byte_slice(at, 2) when byte < 224
  return text.byte_slice(at, 3) when byte < 240
  text.byte_slice(at, 4)
}

## The cooked contents of a quoted string literal's raw source, or null when an escape is malformed.
export pure decoded_string(raw: Str) -> Str? {
  let stop = raw.byte_len() - 1
  var index = 1
  var part = 1
  var text = ""
  while index < stop {
    let byte = raw.byte_at(index) ?? -1
    if byte != 92 { index += 1; continue }
    text += raw.byte_slice(part, index - part)
    index += 1
    guard index < stop else { return null }
    let escape = raw.byte_at(index) ?? -1
    index += 1
    if escape == 10 or escape == 13 {
      if escape == 13 and index < stop and raw.byte_at(index) == 10 { index += 1 }
    } else if escape == 98 {
      text += "\u{8}"
    } else if escape == 102 {
      text += "\u{c}"
    } else if escape == 110 {
      text += "\n"
    } else if escape == 114 {
      text += "\r"
    } else if escape == 116 {
      text += "\t"
    } else if escape == 118 {
      text += "\u{b}"
    } else if escape == 48 {
      if index < stop {
        let next = raw.byte_at(index) ?? 48
        return null when next >= 48 and next <= 57
      }
      text += "\u{0}"
    } else if escape in [120, 117] {
      var point = 0
      if escape == 120 {
        return null when index + 2 > stop
        for step in range(2) {
          guard let digit = hex_value(raw, index + step) else { return null }
          point = point * 16 + digit
        }
        index += 2
      } else if index < stop and raw.byte_at(index) == 123 {
        index += 1
        var digits = 0
        while index < stop and raw.byte_at(index) != 125 {
          guard let digit = hex_value(raw, index) else { return null }
          point = point * 16 + digit
          digits += 1
          return null when digits > 6 or point > 1114111
          index += 1
        }
        return null when digits == 0 or index >= stop
        index += 1
      } else {
        return null when index + 4 > stop
        for step in range(4) {
          guard let digit = hex_value(raw, index + step) else { return null }
          point = point * 16 + digit
        }
        index += 4
      }
      guard let decoded = code_point_text(point) else { return null }
      text += decoded
    } else {
      return null when escape >= 49 and escape <= 57
      index -= 1
      let single = scalar_text(raw, index)
      index += single.byte_len()
      text += single
    }
    part = index
  }
  text + raw.byte_slice(part, stop - part)
}

## An identifier written with Unicode escapes keeps the written spelling; plain_name decodes it to the name the program uses.
export pure plain_name(written: Str) -> Str {
  return written unless "\\" in written
  if let decoded = decoded_string("\"" + written + "\"") { return decoded }
  written
}

## The dotted path of a name and its members, where a member may be written as a quoted index, or an empty string for any other expression.
export pure dotted(value: model.ValueExpression) -> Str {
  if let .ReadName(name) = value { return plain_name(name) }
  if let .PropertyAccess(receiver, member) = value {
    let path = dotted(receiver)
    return if path == "" { "" } else { f"{path}.{plain_name(member)}" }
  }
  if let .Indexed(receiver, .Scalar(.StringLiteral(raw))) = value {
    let path = dotted(receiver)
    return "" when path == ""
    guard let key = decoded_string(raw) else { return "" }
    return f"{path}.{key}"
  }
  if let .Indexed(receiver, .TemplateValue(head, spans)) = value {
    let path = dotted(receiver)
    return if path == "" or !spans.is_empty() { "" } else { f"{path}.{head.cooked}" }
  }
  ""
}

## Whether a name or a dotted path starts with a name.
export pure roots(path: Str, name: Str) -> Bool {
  path == name or path.starts_with(name + ".")
}

## The value of a constant expression, where known maps names and dotted paths to theirs.
export pure fold(value: model.ValueExpression, known: Map[model.Folded]) -> model.Folded {
  if let .Scalar(literal) = value {
    if let .NumberLiteral(raw) = literal { return folded_number(raw) }
    if let .StringLiteral(raw) = literal {
      guard let decoded = decoded_string(raw) else { return beyond }
      return folded_string(decoded)
    }
    return unfolded
  }
  if let .ParenthesizedValue(inner) = value { return fold(inner, known) }
  if let .TemplateValue(head, spans) = value {
    var text = head.cooked
    for span in spans {
      let part = fold(span.value, known)
      return part when part == unfolded or part.beyond
      text += folded_text(part) + span.literal.cooked
    }
    return folded_string(text)
  }
  let path = dotted(value)
  if path != "" {
    return known[path] when path in known
    return float_value(1.0 / 0.0) when path == "Infinity"
    return float_value(0.0 / 0.0) when path == "NaN"
    let root = known.get(path.split(".")[0]) ?? unfolded
    return if root.beyond { beyond } else { unfolded }
  }
  if let .Unary(operator, operand) = value {
    let inner = fold(operand, known)
    if let decimal = inner.float {
      return inner when operator == .Plus
      return float_value(-decimal) when operator == .Minus
      return unfolded
    }
    guard let number = inner.number else { return if inner.beyond { beyond } else { unfolded } }
    return whole(number) when operator == .Plus
    return if number == 0 { beyond } else { whole(-number) } when operator == .Minus
    return whole(-signed_word(number) - 1) when operator == .BitwiseNot
    return unfolded
  }
  if let .Binary(first, operator, second) = value {
    let head = fold(first, known)
    let tail = fold(second, known)
    return unfolded when head == unfolded or tail == unfolded
    return beyond when head.beyond or tail.beyond
    if operator == .Add and (head.text != null or tail.text != null) { return folded_string(folded_text(head) + folded_text(tail)) }
    if let left = head.number {
      if let right = tail.number {
        let exact = fold_binary(operator, left, right)
        return exact unless exact == beyond
      }
    }
    if let left = double_of(head) {
      if let right = double_of(tail) { return fold_double(operator, left, right) }
    }
    return unfolded
  }
  unfolded
}

## Whether an expression reads nothing but literals, names and members, so that it may be a constant once its names are known.
export pure constant_form(value: model.ValueExpression) -> Bool {
  if let .Scalar(literal) = value { return literal is .NumberLiteral(_) or literal is .StringLiteral(_) }
  if let .ParenthesizedValue(inner) = value { return constant_form(inner) }
  if let .Unary(operator, inner) = value { return operator != .VoidOperator and constant_form(inner) }
  if let .Binary(left, _, right) = value { return constant_form(left) and constant_form(right) }
  if let .TemplateValue(_, spans) = value { return [span for span in spans if !constant_form(span.value)].is_empty() }
  dotted(value) != ""
}

## Whether an expression is written as a string, so that an enum member with it as the value has no reverse mapping. Strings lists the paths of earlier members that are.
export pure string_form(value: model.ValueExpression, strings: List[Str]) -> Bool {
  if let .Scalar(literal) = value { return literal is .StringLiteral(_) }
  if let .ParenthesizedValue(inner) = value { return string_form(inner, strings) }
  if let .Binary(left, operator, right) = value { return operator == .Add and (string_form(left, strings) or string_form(right, strings)) }
  value is .TemplateValue(_, _) or dotted(value) in strings
}
