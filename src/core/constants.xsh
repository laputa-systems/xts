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

## The dotted path of a name and its members, where a member may be written as a quoted index, or an empty string for any other expression.
export pure dotted(value: model.ValueExpression) -> Str {
  if let .ReadName(name) = value { return name }
  if let .PropertyAccess(receiver, member) = value {
    let path = dotted(receiver)
    return if path == "" { "" } else { f"{path}.{member}" }
  }
  if let .Indexed(receiver, .Scalar(.StringLiteral(raw))) = value {
    let path = dotted(receiver)
    return if path == "" { "" } else { f"{path}." + raw.byte_slice(1, raw.byte_len() - 2) }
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
