##! Rename the module bindings a general statement reads and writes to its bundle symbols.
use src.core.model
use src.emit.names

pure read_name(name: Str, symbols: Map[Str], locals: List[Str]) -> Str {
  return name when name in locals
  guard let found = symbols.get(name) else { return name }
  found
}

pure write_name(name: Str, symbols: Map[Str], locals: List[Str]) -> Str? {
  return name when name in locals
  guard let found = symbols.get(name) else { return null }
  found
}

pure renamed_target(inner: model.ValueExpression, symbols: Map[Str], locals: List[Str]) -> model.ValueExpression? {
  if let .ReadName(name) = inner {
    guard let target = write_name(name, symbols, locals) else { return null }
    return .ReadName(target)
  }
  if let .PropertyAccess(receiver, member) = inner {
    guard let mapped = expression(receiver, symbols, locals) else { return null }
    return .PropertyAccess(mapped, member)
  }
  if let .Indexed(receiver, index) = inner {
    guard let mapped = expression(receiver, symbols, locals) else { return null }
    guard let at = expression(index, symbols, locals) else { return null }
    return .Indexed(mapped, at)
  }
  null
}

pure argument_values(items: List[model.ValueExpression], symbols: Map[Str], locals: List[Str]) -> List[model.ValueExpression]? {
  collect {
    for item in items {
      guard let mapped = expression(item, symbols, locals) else { return null }
      yield mapped
    }
  }
}

pure callee(value: model.ValueExpression, symbols: Map[Str], locals: List[Str]) -> model.ValueExpression? {
  if let .ReadName(name) = value { return .ReadName(read_name(name, symbols, locals)) }
  expression(value, symbols, locals)
}

pure object_elements(elements: List[model.ObjectElement], symbols: Map[Str], locals: List[Str]) -> List[model.ObjectElement]? {
  collect {
    for element in elements {
      return null when element.computed != null or element.fallback != null or element.name == ""
      let nested = element.initializer
      if nested == null {
        return null when element.name in symbols and element.name not in locals
        yield element
      } else {
        guard let mapped = expression(nested, symbols, locals) else { return null }
        yield model.ObjectElement(name: element.name, initializer: mapped, written: element.written)
      }
    }
  }
}

## Rename the module bindings of one expression. Null for a form the linker does not follow.
export pure expression(value: model.ValueExpression, symbols: Map[Str], locals: List[Str] = []) -> model.ValueExpression? {
  if let .ReadName(name) = value { return .ReadName(read_name(name, symbols, locals)) }
  if let .Scalar(_) = value { return value }
  if let .AsExpression(inner, annotation) = value {
    guard let mapped = expression(inner, symbols, locals) else { return null }
    return .AsExpression(mapped, annotation)
  }
  if let .ParenthesizedValue(inner) = value {
    guard let mapped = expression(inner, symbols, locals) else { return null }
    return .ParenthesizedValue(mapped)
  }
  if let .NonNull(inner) = value {
    guard let mapped = expression(inner, symbols, locals) else { return null }
    return .NonNull(mapped)
  }
  if let .Negate(inner) = value {
    guard let mapped = expression(inner, symbols, locals) else { return null }
    return .Negate(mapped)
  }
  if let .Unary(operator, inner) = value {
    guard let mapped = expression(inner, symbols, locals) else { return null }
    return .Unary(operator, mapped)
  }
  if let .Binary(left, operator, right) = value {
    guard let mapped_left = expression(left, symbols, locals) else { return null }
    guard let mapped_right = expression(right, symbols, locals) else { return null }
    return .Binary(mapped_left, operator, mapped_right)
  }
  if let .Update(inner, operator) = value {
    guard let target = renamed_target(inner, symbols, locals) else { return null }
    return .Update(target, operator)
  }
  if let .PrefixUpdate(operator, inner) = value {
    guard let target = renamed_target(inner, symbols, locals) else { return null }
    return .PrefixUpdate(operator, target)
  }
  if let .Assignment(target, operator, right) = value {
    guard let mapped_target = renamed_target(target, symbols, locals) else { return null }
    guard let mapped_right = expression(right, symbols, locals) else { return null }
    return .Assignment(mapped_target, operator, mapped_right)
  }
  if let .PropertyAccess(receiver, member) = value {
    guard let mapped = expression(receiver, symbols, locals) else { return null }
    return .PropertyAccess(mapped, member)
  }
  if let .Indexed(receiver, index) = value {
    guard let mapped = expression(receiver, symbols, locals) else { return null }
    guard let at = expression(index, symbols, locals) else { return null }
    return .Indexed(mapped, at)
  }
  if let .Apply(receiver, arguments) = value {
    guard let mapped_callee = callee(receiver, symbols, locals) else { return null }
    guard let mapped_arguments = argument_values(arguments, symbols, locals) else { return null }
    return .Apply(mapped_callee, mapped_arguments)
  }
  if let .Construct(receiver, arguments) = value {
    guard let mapped_callee = callee(receiver, symbols, locals) else { return null }
    guard let list = arguments else { return .Construct(mapped_callee, null) }
    guard let mapped_arguments = argument_values(list, symbols, locals) else { return null }
    return .Construct(mapped_callee, mapped_arguments)
  }
  if let .SpreadValue(inner) = value {
    guard let mapped = expression(inner, symbols, locals) else { return null }
    return .SpreadValue(mapped)
  }
  if let .ArrayLiteral(items, layout) = value {
    guard let parts = argument_values(items, symbols, locals) else { return null }
    return .ArrayLiteral(parts, layout)
  }
  if let .ObjectLiteral(elements, layout) = value {
    guard let parts = object_elements(elements, symbols, locals) else { return null }
    return .ObjectLiteral(parts, layout)
  }
  null
}

## Whether an initializer only computes a value from the names it reads.
export pure pure_value(value: model.ValueExpression) -> Bool {
  return true when value is .Scalar(_) or value is .ReadName(_) or value == .Omitted
  if let .AsExpression(inner, _) = value { return pure_value(inner) }
  if let .ParenthesizedValue(inner) = value { return pure_value(inner) }
  if let .NonNull(inner) = value { return pure_value(inner) }
  if let .Negate(inner) = value { return pure_value(inner) }
  if let .Unary(_, inner) = value { return pure_value(inner) }
  if let .PropertyAccess(receiver, _) = value { return pure_value(receiver) }
  if let .Indexed(receiver, index) = value { return pure_value(receiver) and pure_value(index) }
  if let .Binary(left, _, right) = value { return pure_value(left) and pure_value(right) }
  if let .ArrayLiteral(items, _) = value {
    for item in items {
      return false unless pure_value(item)
    }
    return true
  }
  if let .ObjectLiteral(elements, _) = value {
    for element in elements {
      return false when element.computed != null or element.fallback != null
      guard let nested = element.initializer else { return false }
      return false unless pure_value(nested)
    }
    return true
  }
  false
}

## The name an identifier pattern binds, or none for a destructuring pattern.
export pure pattern_name(pattern: model.Pattern) -> Str? {
  if let .NamePattern(name) = pattern { return name }
  null
}

pure block_suite(body: model.ArrowBody) -> model.Suite? {
  if let .ArrowBlock(suite) = body { return suite }
  null
}

pure local_names(statements: List[model.FunctionStatement]) -> List[Str] {
  collect {
    for item in statements {
      yield @model.lexical_names(item)
      yield @model.declared_functions(item)
      yield @model.hoisted_vars([item])
    }
  }
}

pure declarations(items: List[model.Declarator], symbols: Map[Str], locals: List[Str]) -> List[model.Declarator]? {
  collect {
    for item in items {
      guard let name = pattern_name(item.target) else { return null }
      let initializer = item.initializer
      if initializer == null {
        yield model.Declarator(target: .NamePattern(name), annotation: null, initializer: null)
      } else {
        guard let mapped = expression(initializer, symbols, locals) else { return null }
        yield model.Declarator(target: .NamePattern(name), annotation: null, initializer: mapped)
      }
    }
  }
}

## Rename the module bindings of a function value and its parameters.
export pure function_value(function: model.FunctionValue, symbols: Map[Str], enclosing: List[Str] = []) -> model.FunctionValue? {
  return null when function.asynchronous or function.generator or function.form == .GetterForm or function.form == .SetterForm
  var parameters: List[model.ParameterBinding] = []
  var bound = [@enclosing]
  for parameter in function.parameters {
    return null when parameter.kind == .ThisParameter or !parameter.decorators.is_empty()
    guard let name = pattern_name(parameter.target) else { return null }
    var input = parameter
    let fallback = parameter.fallback
    if fallback != null {
      guard let mapped = expression(fallback, symbols, bound) else { return null }
      input.fallback = mapped
    }
    input.annotation = null
    parameters += [input]
    bound += [name]
  }
  guard let suite = block_suite(function.body) else { return null }
  let locals = bound + local_names(suite.statements)
  var statements: List[model.FunctionStatement] = []
  for item in suite.statements {
    guard let mapped = statement(item, symbols, locals) else { return null }
    statements += [mapped]
  }
  var out = function
  out.parameters = parameters
  out.body = .ArrowBlock(model.Suite(statements:, bare: suite.bare, multiline: suite.multiline))
  out
}

## Rename the module bindings of one statement the linker follows. Null for any other statement.
export pure statement(item: model.FunctionStatement, symbols: Map[Str], locals: List[Str] = []) -> model.FunctionStatement? {
  if let .Evaluate(value) = item {
    guard let mapped = expression(value, symbols, locals) else { return null }
    return .Evaluate(mapped)
  }
  if let .Reassign(name, right) = item {
    guard let target = write_name(name, symbols, locals) else { return null }
    guard let mapped = expression(right, symbols, locals) else { return null }
    return .Reassign(target, mapped)
  }
  if let .ReturnValue(value) = item {
    guard let mapped = expression(value, symbols, locals) else { return null }
    return .ReturnValue(mapped)
  }
  if let .ThrowValue(value) = item {
    guard let mapped = expression(value, symbols, locals) else { return null }
    return .ThrowValue(mapped)
  }
  return item when item == .ReturnVoid or item == .EmptyStatement
  if let .Declaration(binding, declarators) = item {
    guard let mapped = declarations(declarators, symbols, locals) else { return null }
    return .Declaration(binding, mapped)
  }
  if let .LocalFunction(function) = item {
    guard let mapped = function_value(function, symbols, locals) else { return null }
    return .LocalFunction(mapped)
  }
  null
}

pure expression_writes(value: model.ValueExpression) -> List[Str] {
  if let .Assignment(target, _, right) = value { return target_writes(target) + expression_writes(right) }
  if let .Update(inner, _) = value { return target_writes(inner) + expression_writes(inner) }
  if let .PrefixUpdate(_, inner) = value { return target_writes(inner) + expression_writes(inner) }
  if let .Binary(left, _, right) = value { return expression_writes(left) + expression_writes(right) }
  if let .Unary(_, inner) = value { return expression_writes(inner) }
  if let .Negate(inner) = value { return expression_writes(inner) }
  if let .AsExpression(inner, _) = value { return expression_writes(inner) }
  if let .ParenthesizedValue(inner) = value { return expression_writes(inner) }
  if let .NonNull(inner) = value { return expression_writes(inner) }
  if let .PropertyAccess(receiver, _) = value { return expression_writes(receiver) }
  if let .Indexed(receiver, index) = value { return expression_writes(receiver) + expression_writes(index) }
  if let .Apply(receiver, inputs) = value {
    return collect {
      yield @expression_writes(receiver)
      for item in inputs { yield @expression_writes(item) }
    }
  }
  if let .Construct(receiver, inputs) = value {
    return collect {
      yield @expression_writes(receiver)
      if let given = inputs { for item in given { yield @expression_writes(item) } }
    }
  }
  if let .SpreadValue(inner) = value { return expression_writes(inner) }
  if let .ArrayLiteral(entries, _) = value {
    return collect {
      for item in entries { yield @expression_writes(item) }
    }
  }
  if let .ObjectLiteral(elements, _) = value {
    return collect {
      for element in elements {
        if let nested = element.initializer { yield @expression_writes(nested) }
        if let fallback = element.fallback { yield @expression_writes(fallback) }
      }
    }
  }
  []
}

pure target_writes(value: model.ValueExpression) -> List[Str] {
  if let .ReadName(name) = value { return [name] }
  []
}

pure statement_writes(item: model.FunctionStatement) -> List[Str] {
  if let .Evaluate(value) = item { return expression_writes(value) }
  if let .Reassign(name, right) = item { return [name, @expression_writes(right)] }
  if let .ReturnValue(value) = item { return expression_writes(value) }
  if let .ThrowValue(value) = item { return expression_writes(value) }
  if let .Declaration(_, declarators) = item {
    return collect {
      for declarator in declarators {
        if let initializer = declarator.initializer { yield @expression_writes(initializer) }
      }
    }
  }
  if let .LocalFunction(function) = item {
    if let .ArrowBlock(suite) = function.body { return statements_writes(suite.statements) }
  }
  []
}

pure statements_writes(statements: List[model.FunctionStatement]) -> List[Str] {
  collect {
    for item in statements { yield @statement_writes(item) }
  }
}

pure symbol_list(items: List[Str], symbols_set: Set[Str]) -> List[Str] {
  var out = []
  for item in items {
    if item in symbols_set and item not in out { out += [item] }
  }
  out
}

## The write targets of a renamed statement list that are module symbols.
export pure writes(statements: List[model.FunctionStatement], symbols_set: Set[Str]) -> List[Str] {
  statements_writes(statements) |> symbol_list(_, symbols_set)
}

## The free names a renamed function reads or writes that are module symbols.
export pure function_references(function: model.FunctionValue, symbols_set: Set[Str]) -> List[Str] {
  symbol_list(names.function_names(function), symbols_set)
}

## The free names a renamed statement list reads or writes that are module symbols.
export pure references(statements: List[model.FunctionStatement], symbols_set: Set[Str]) -> List[Str] {
  symbol_list(names.block_names(statements), symbols_set)
}
