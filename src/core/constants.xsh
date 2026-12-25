##! The values of constant expressions in enum members, as tsc folds them.
use src.core.model

## Not a constant expression.
export const unfolded = model.Folded(number: null, text: null)

## A constant expression whose value is not computed.
export const beyond = model.Folded(number: null, text: null, beyond: true)

const radixes: Map[Int] = {"0x": 16, "0o": 8, "0b": 2}

## An integer that a double holds exactly.
export pure whole(number: Int) -> model.Folded {
  if number > 9007199254740991 or number < -9007199254740991 { beyond } else { model.Folded(number:, text: null) }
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

pure fold_binary(operator: model.BinaryOperator, left: Int, right: Int) -> model.Folded {
  let small = left < 94906265 and left > -94906265 and right < 94906265 and right > -94906265
  return whole(left + right) when operator == .Add
  return whole(left - right) when operator == .Subtract
  return if small and left != 0 and right != 0 { whole(left * right) } else { beyond } when operator == .Multiply
  return if right > 0 and left >= 0 and left % right == 0 { whole(left / right) } else { beyond } when operator == .Divide
  return if right > 0 and left >= 0 { whole(left % right) } else { beyond } when operator == .Remainder
  if operator in [model.ShiftLeft, model.ShiftRight, model.UnsignedShiftRight] {
    return beyond unless right >= 0 and right < 32
    return whole(signed_word(word_bits(left) * power_of_two(right))) when operator == .ShiftLeft and word_bits(left) < 2147483648
    return beyond when left < 0 or left >= 2147483648 or operator == .ShiftLeft
    return whole(left / power_of_two(right))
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
  let written = raw.lower()
  return beyond when "_" in written or written.ends_with("n")
  if written.byte_slice(0, 2) in radixes {
    let radix = radixes[written.byte_slice(0, 2)]
    return if written.byte_len() <= 15 { whole(radix_value(written, radix)) } else { beyond }
  }
  guard let number = raw.parse_int() else { return beyond }
  if raw == f"{number}" { whole(number) } else { beyond }
}

pure folded_string(text: Str) -> model.Folded {
  if rx"^[ !#-\[\]-~]*$".matches(text) { model.Folded(number: null, text:) } else { beyond }
}

pure folded_text(value: model.Folded) -> Str {
  if let number = value.number { return f"{number}" }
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

pure decoded_string(raw: Str) -> Str? {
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

## The dotted path of a name and its members, where a member may be written as a quoted index, or an empty string for any other expression.
export pure dotted(value: model.ValueExpression) -> Str {
  if let .ReadName(name) = value { return name }
  if let .PropertyAccess(receiver, member) = value {
    let path = dotted(receiver)
    return if path == "" { "" } else { f"{path}.{member}" }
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
    if let .StringLiteral(raw) = literal { return folded_string(raw.byte_slice(1, raw.byte_len() - 2)) }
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
    return beyond when path in ["NaN", "Infinity"]
    let root = known.get(path.split(".")[0]) ?? unfolded
    return if root.beyond { beyond } else { unfolded }
  }
  if let .Unary(operator, operand) = value {
    let inner = fold(operand, known)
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
    guard let left = head.number else { return unfolded }
    guard let right = tail.number else { return unfolded }
    return fold_binary(operator, left, right)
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
