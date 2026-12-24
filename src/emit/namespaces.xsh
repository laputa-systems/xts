##! Lower namespaces to the function calls and qualified names that tsc writes for them.
use src.core.model
use src.emit.names

type Qualifiers = Map[Str]

## The members of one namespace or module scope.
export type Members = List[model.NamespaceMember]

enum Failure { Undecided }

pure hidden(qualifiers: Qualifiers, bound: List[Str]) -> Qualifiers {
  return qualifiers when [name for name in bound if name in qualifiers].is_empty()
  var kept: Qualifiers = {}
  for name in qualifiers.keys() {
    if name not in bound { kept[name] = qualifiers[name] }
  }
  kept
}

pure member_of(space: Str, name: Str) -> model.ValueExpression {
  .PropertyAccess(.ReadName(space), name)
}

pure assign(target: model.ValueExpression, value: model.ValueExpression) -> model.ValueExpression {
  .Assignment(target, .Assign, value)
}

pure values(items: List[model.ValueExpression], qualifiers: Qualifiers) -> List[model.ValueExpression] {
  [value(item, qualifiers) for item in items]
}

pure optional_value(item: model.ValueExpression?, qualifiers: Qualifiers) -> model.ValueExpression? {
  if let written = item { value(written, qualifiers) } else { null }
}

pure template_spans(spans: List[model.TemplateValueSpan], qualifiers: Qualifiers) -> List[model.TemplateValueSpan] {
  [model.TemplateValueSpan(value: value(span.value, qualifiers), literal: span.literal) for span in spans]
}

pure object_element(element: model.ObjectElement, qualifiers: Qualifiers) -> model.ObjectElement {
  var next = element
  next.computed = optional_value(element.computed, qualifiers)
  next.initializer = optional_value(element.initializer, qualifiers)
  next.fallback = optional_value(element.fallback, qualifiers)
  if element.initializer == null and element.name in qualifiers {
    let target = member_of(qualifiers[element.name], element.name)
    next.initializer = if let fallback = next.fallback { assign(target, fallback) } else { target }
    next.fallback = null
  }
  next
}

pure value(source: model.ValueExpression, qualifiers: Qualifiers) -> model.ValueExpression {
  if let .ReadName(name) = source { return if name in qualifiers { member_of(qualifiers[name], name) } else { source } }
  if let .AsExpression(inner, target) = source { return .AsExpression(value(inner, qualifiers), target) }
  if let .Negate(inner) = source { return .Negate(value(inner, qualifiers)) }
  if let .TypeOfValue(inner) = source { return .TypeOfValue(value(inner, qualifiers)) }
  if let .AwaitValue(inner) = source { return .AwaitValue(value(inner, qualifiers)) }
  if let .Binary(left, operator, right) = source { return .Binary(value(left, qualifiers), operator, value(right, qualifiers)) }
  if let .PropertyAccess(receiver, member) = source { return .PropertyAccess(value(receiver, qualifiers), member) }
  if let .ParenthesizedValue(inner) = source { return .ParenthesizedValue(value(inner, qualifiers)) }
  if let .Indexed(receiver, index) = source { return .Indexed(value(receiver, qualifiers), value(index, qualifiers)) }
  if let .NonNull(inner) = source { return .NonNull(value(inner, qualifiers)) }
  if let .DeleteValue(inner) = source { return .DeleteValue(value(inner, qualifiers)) }
  if let .Update(inner, operator) = source { return .Update(value(inner, qualifiers), operator) }
  if let .PrefixUpdate(operator, inner) = source { return .PrefixUpdate(operator, value(inner, qualifiers)) }
  if let .Unary(operator, inner) = source { return .Unary(operator, value(inner, qualifiers)) }
  if let .Sequence(left, right) = source { return .Sequence(value(left, qualifiers), value(right, qualifiers)) }
  if let .Assignment(target, operator, right) = source { return .Assignment(value(target, qualifiers), operator, value(right, qualifiers)) }
  if let .Ternary(test, consequent, alternate) = source { return .Ternary(value(test, qualifiers), value(consequent, qualifiers), value(alternate, qualifiers)) }
  if let .TemplateValue(head, spans) = source { return .TemplateValue(head, template_spans(spans, qualifiers)) }
  if let .TaggedTemplate(tag, head, spans) = source { return .TaggedTemplate(value(tag, qualifiers), head, template_spans(spans, qualifiers)) }
  if let .FunctionExpression(function) = source { return .FunctionExpression(function_body(function, qualifiers)) }
  if let .YieldValue(operand, delegating) = source { return .YieldValue(optional_value(operand, qualifiers), delegating) }
  if let .ClassExpression(name, declaration) = source { return .ClassExpression(name, class_body(declaration, hidden(qualifiers, [name]))) }
  if let .ArrayLiteral(items, layout) = source { return .ArrayLiteral(values(items, qualifiers), layout) }
  if let .ObjectLiteral(elements, layout) = source { return .ObjectLiteral([object_element(element, qualifiers) for element in elements], layout) }
  if let .Construct(callee, arguments) = source { return .Construct(value(callee, qualifiers), if let list = arguments { values(list, qualifiers) } else { null }) }
  if let .Apply(callee, arguments) = source { return .Apply(value(callee, qualifiers), values(arguments, qualifiers)) }
  if let .OptionalCall(callee, arguments) = source { return .OptionalCall(value(callee, qualifiers), values(arguments, qualifiers)) }
  if let .OptionalAccess(receiver, member) = source { return .OptionalAccess(value(receiver, qualifiers), member) }
  if let .OptionalIndex(receiver, index) = source { return .OptionalIndex(value(receiver, qualifiers), value(index, qualifiers)) }
  if let .SpreadValue(inner) = source { return .SpreadValue(value(inner, qualifiers)) }
  if let .ImportCall(arguments) = source { return .ImportCall(values(arguments, qualifiers)) }
  source
}

pure pattern(source: model.Pattern, qualifiers: Qualifiers) -> model.Pattern {
  if let .ObjectPattern(properties, rest, trailing) = source {
    let next = collect {
      for property in properties {
        var changed = property
        changed.computed = optional_value(property.computed, qualifiers)
        changed.fallback = optional_value(property.fallback, qualifiers)
        changed.target = pattern(property.target, qualifiers)
        yield changed
      }
    }
    return .ObjectPattern(next, rest, trailing)
  }
  if let .ArrayPattern(elements, rest, trailing) = source {
    let next = collect {
      for element in elements {
        var changed = element
        if let target = element.target { changed.target = pattern(target, qualifiers) }
        changed.fallback = optional_value(element.fallback, qualifiers)
        yield changed
      }
    }
    return .ArrayPattern(next, if let tail = rest { pattern(tail, qualifiers) } else { null }, trailing)
  }
  source
}

pure function_body(function: model.FunctionValue, qualifiers: Qualifiers) -> model.FunctionValue {
  var bound = collect {
    yield function.name when function.form == .ExpressionForm and function.name != ""
    for parameter in function.parameters { yield @model.pattern_names(parameter.target) }
  }
  let outer = hidden(qualifiers, bound)
  var next = function
  next.parameters = collect {
    for parameter in function.parameters {
      var changed = parameter
      changed.target = pattern(parameter.target, outer)
      changed.fallback = optional_value(parameter.fallback, outer)
      yield changed
    }
  }
  if let .ArrowBlock(contents) = function.body {
    next.body = .ArrowBlock(suite(contents, hidden(outer, model.hoisted_vars(contents.statements))))
  } else if let .Concise(result) = function.body {
    next.body = .Concise(value(result, outer))
  }
  next
}

pure class_body(declaration: model.ClassImplementation, qualifiers: Qualifiers) -> model.ClassImplementation {
  var next = declaration
  next.base = optional_value(declaration.base, qualifiers)
  next.decorators = values(declaration.decorators, qualifiers)
  next.elements = collect {
    for element in declaration.elements {
      var changed = element
      changed.decorators = values(element.decorators, qualifiers)
      if let .ComputedName(key) = element.name { changed.name = .ComputedName(value(key, qualifiers)) }
      if let .InitializedField(initial) = element.kind {
        changed.kind = .InitializedField(optional_value(initial, qualifiers))
      } else if let .AccessorField(initial) = element.kind {
        changed.kind = .AccessorField(optional_value(initial, qualifiers))
      } else if let .InstanceMethod(function) = element.kind {
        changed.kind = .InstanceMethod(function_body(function, qualifiers))
      } else if let .GetAccessor(function) = element.kind {
        changed.kind = .GetAccessor(function_body(function, qualifiers))
      } else if let .SetAccessor(function) = element.kind {
        changed.kind = .SetAccessor(function_body(function, qualifiers))
      } else if let .ConstructorBody(function) = element.kind {
        changed.kind = .ConstructorBody(function_body(function, qualifiers))
      } else if let .StaticBlock(contents) = element.kind {
        changed.kind = .StaticBlock(suite(contents, hidden(qualifiers, model.hoisted_vars(contents.statements))))
      }
      yield changed
    }
  }
  next
}

pure declarators(items: List[model.Declarator], qualifiers: Qualifiers) -> List[model.Declarator] {
  [model.Declarator(target: pattern(item.target, qualifiers), annotation: item.annotation, initializer: optional_value(item.initializer, qualifiers)) for item in items]
}

pure suite(source: model.Suite, qualifiers: Qualifiers) -> model.Suite {
  model.Suite(statements: block(source.statements, qualifiers), bare: source.bare, multiline: source.multiline)
}

pure block(statements: List[model.FunctionStatement], qualifiers: Qualifiers) -> List[model.FunctionStatement] {
  let bound = collect {
    for item in statements {
      yield @model.lexical_names(item)
      yield @model.declared_functions(item)
    }
  }
  let inner = hidden(qualifiers, bound)
  return statements when inner.is_empty()
  [statement(item, inner) for item in statements]
}

pure statement(source: model.FunctionStatement, qualifiers: Qualifiers) -> model.FunctionStatement {
  return source when qualifiers.is_empty()
  if let .Reassign(target, right) = source {
    return if target in qualifiers { .Evaluate(assign(member_of(qualifiers[target], target), value(right, qualifiers))) } else { .Reassign(target, value(right, qualifiers)) }
  }
  if let .Evaluate(result) = source { return .Evaluate(value(result, qualifiers)) }
  if let .ReturnValue(result) = source { return .ReturnValue(value(result, qualifiers)) }
  if let .ThrowValue(result) = source { return .ThrowValue(value(result, qualifiers)) }
  if let .Case(test) = source { return .Case(value(test, qualifiers)) }
  if let .Conditional(condition, body) = source { return .Conditional(value(condition, qualifiers), suite(body, qualifiers)) }
  if let .IfElse(condition, consequent, alternative) = source { return .IfElse(value(condition, qualifiers), suite(consequent, qualifiers), suite(alternative, qualifiers)) }
  if let .Declaration(binding, items) = source { return .Declaration(binding, declarators(items, qualifiers)) }
  if let .LocalFunction(function) = source { return .LocalFunction(function_body(function, qualifiers)) }
  if let .LocalClass(name, declaration) = source { return .LocalClass(name, class_body(declaration, qualifiers)) }
  if let .While(condition, body) = source { return .While(value(condition, qualifiers), suite(body, qualifiers)) }
  if let .DoWhile(body, condition) = source { return .DoWhile(suite(body, qualifiers), value(condition, qualifiers)) }
  if let .Switch(subject, body) = source { return .Switch(value(subject, qualifiers), block(body, qualifiers)) }
  if let .NestedBlock(body) = source { return .NestedBlock(suite(body, qualifiers)) }
  if let .Labeled(name, body) = source { return .Labeled(name, block(body, qualifiers)) }
  if let .ForLoop(init, test, step, body) = source {
    var inner = qualifiers
    var first = init
    if let clause = init {
      if let .InitDeclaration(binding, items) = clause {
        if binding != .Var { inner = hidden(qualifiers, collect { for item in items { yield @model.pattern_names(item.target) } }) }
        first = .InitDeclaration(binding, declarators(items, inner))
      } else if let .InitExpression(result) = clause {
        first = .InitExpression(value(result, qualifiers))
      }
    }
    return .ForLoop(first, optional_value(test, inner), optional_value(step, inner), suite(body, inner))
  }
  if let .ForEach(kind, target, items, body) = source {
    if let .Existing(reference) = target { return .ForEach(kind, .Existing(value(reference, qualifiers)), value(items, qualifiers), suite(body, qualifiers)) }
    if let .Declared(binding, bound) = target {
      let inner = if binding == .Var { qualifiers } else { hidden(qualifiers, model.pattern_names(bound)) }
      return .ForEach(kind, .Declared(binding, pattern(bound, inner)), value(items, qualifiers), suite(body, inner))
    }
  }
  if let .Try(attempt, handler, cleanup) = source {
    var clause = handler
    if let written = handler {
      var inner = qualifiers
      var binding = written.binding
      if let bound = written.binding {
        inner = hidden(qualifiers, model.pattern_names(bound))
        binding = pattern(bound, inner)
      }
      clause = model.CatchClause(binding:, body: suite(written.body, inner))
    }
    return .Try(suite(attempt, qualifiers), clause, if let final = cleanup { suite(final, qualifiers) } else { null })
  }
  source
}

pure immediate(parameter: Str, body: List[model.FunctionStatement], argument: model.ValueExpression) -> model.FunctionStatement {
  let input = model.ParameterBinding(target: .NamePattern(parameter), kind: .RequiredParameter, annotation: null, fallback: null)
  let function = model.FunctionValue(form: .ExpressionForm, asynchronous: false, name: "", type_parameters: [], parameters: [input], result: null, body: .ArrowBlock(model.inline(body)))
  model.Evaluate(.Apply(.ParenthesizedValue(.FunctionExpression(function)), [argument]))
}

pure object_argument(name: Str, container: Str) -> model.ValueExpression {
  let object = if container == "" { model.ReadName(name) } else { member_of(container, name) }
  let created = model.Binary(object, .LogicalOr, .ParenthesizedValue(assign(object, .ObjectLiteral([], model.flat))))
  if container == "" { created } else { assign(.ReadName(name), created) }
}

pure enum_call(name: Str, members: List[model.EnumMember], container: Str) -> model.FunctionStatement {
  let body = collect {
    for member in members {
      let key = model.Scalar(.StringLiteral(member.key))
      if member.numeric {
        yield model.Evaluate(assign(.Indexed(.ReadName(name), assign(.Indexed(.ReadName(name), key), .Scalar(.NumberLiteral(member.value)))), key))
      } else {
        yield model.Evaluate(assign(.Indexed(.ReadName(name), key), .Scalar(.StringLiteral(member.value))))
      }
    }
  }
  immediate(name, body, object_argument(name, container))
}

pure binding_of(kind: model.VariableKind, name: Str) -> model.FunctionStatement {
  .Declaration(kind, [model.Declarator(target: .NamePattern(name), annotation: null, initializer: null)])
}

pure object_names(item: model.FunctionStatement) -> List[Str] {
  if let .Declaration(_, items) = item { return collect { for written in items { yield @model.pattern_names(written.target) } } }
  if let .Erased(bound) = item { return bound }
  if let .EntityImport(name, _) = item { return [name] }
  []
}

pure local_names(item: model.FunctionStatement) -> List[Str] {
  return [] when item is .Declaration(_, _) or item is .EntityImport(_, _)
  model.lexical_names(item) + model.declared_functions(item)
}

pure merged(name: Str, members: Members) -> Members {
  collect {
    for member in members {
      if let .NamespaceDeclaration(other, body, _) = member.statement {
        yield @body when other == name
      } else if let .EnumDeclaration(other, body, _) = member.statement {
        if other == name {
          for entry in body { yield model.NamespaceMember(exported: true, statement: .Erased([entry.key.byte_slice(1, entry.key.byte_len() - 2)])) }
        }
      }
    }
  }
}

## Whether an entity name is a value (true) or only a type (false), from the members of the scopes around it, innermost first, or null when they do not decide.
export pure entity_value(path: List[Str], scopes: List[Members]) -> Bool? {
  for scope in scopes {
    var found: Bool? = null
    for member in scope {
      let item = member.statement
      let values = object_names(item) + local_names(item)
      if path[0] in values {
        if item is .NamespaceDeclaration(_, _, _) and path.len() > 1 { continue }
        return null when item is .EntityImport(_, _)
        return if path.len() == 1 or item is .EnumDeclaration(_, _, _) { true } else { null }
      }
      if let .NamespaceDeclaration(name, _, _) = item { if name == path[0] and path.len() == 1 { found = false } }
      if let .LocalInterface(name, _) = item { if name == path[0] { found = false } }
      if let .LocalType(name, _) = item { if name == path[0] { found = false } }
    }
    let inside = merged(path[0], scope)
    if path.len() > 1 and !inside.is_empty() { return entity_value(path[1..], [[member for member in inside if member.exported]]) }
    return found when found != null
  }
  null
}

type Lowered = {statements: List[model.FunctionStatement], taken: List[Str]}

pure fresh_name(name: Str, text: Str, taken: List[Str]) -> Str {
  var number = 1
  while f"{name}_{number}" in text or f"{name}_{number}" in taken { number += 1 }
  f"{name}_{number}"
}

pure namespace_call(name: Str, members: Members, bound: List[Str], container: Str, qualifiers: Qualifiers, scopes: List[Members], text: Str, used: List[Str], outermost: Bool) -> Result[Lowered, Failure] {
  var taken = used
  var parameter = name
  if name in bound {
    parameter = fresh_name(name, text, taken)
    taken += [parameter]
  }
  let locals = collect {
    for member in members {
      yield @local_names(member.statement)
      yield @object_names(member.statement) when !member.exported
      yield @model.hoisted_vars([member.statement]) when !member.exported or !(member.statement is .Declaration(_, _))
    }
  }
  var inner = hidden(qualifiers, locals)
  for member in scopes[0] {
    continue unless member.exported
    for shared in object_names(member.statement) + local_names(member.statement) {
      if shared not in locals { inner[shared] = parameter }
    }
  }
  var needed: List[Str] = []
  for member in members {
    if !(member.statement is .EntityImport(_, _)) { needed += names.block_names([member.statement]) + model.declared_functions(member.statement) }
  }
  var seen: List[Str] = []
  var body: List[model.FunctionStatement] = []
  for member in members {
    let {exported, statement: item} = member
    if let .Declaration(binding, items) = item {
      if !exported {
        body += [statement(item, inner)]
        continue
      }
      var written: model.ValueExpression? = null
      for declarator in declarators(items, inner) {
        guard let initial = declarator.initializer else { continue }
        if let .NamePattern(target) = declarator.target {
          let next = assign(member_of(parameter, target), initial)
          written = if let earlier = written { .Sequence(earlier, next) } else { next }
        } else {
          return Err(Undecided)
        }
      }
      if let result = written { body += [.Evaluate(result)] }
    } else if let .OverloadSignature(own) = item {
      seen += [own]
    } else if let .LocalFunction(function) = item {
      seen += [function.name]
      body += [statement(item, inner)]
      if exported { body += [.Evaluate(assign(member_of(parameter, function.name), .ReadName(function.name)))] }
    } else if let .LocalClass(own, _) = item {
      seen += [own]
      body += [statement(item, inner)]
      if exported { body += [.Evaluate(assign(member_of(parameter, own), .ReadName(own)))] }
    } else if let .EnumDeclaration(own, entries, _) = item {
      if own not in seen { body += [binding_of(.Let, own)] }
      seen += [own]
      body += [enum_call(own, entries, if exported { parameter } else { "" })]
    } else if let .NamespaceDeclaration(own, nested, nested_bound) = item {
      continue unless model.instantiated(item)
      if own not in seen { body += [binding_of(if member.dotted and outermost { .Var } else { .Let }, own)] }
      seen += [own]
      let peers = merged(own, if exported { [peer for peer in scopes[0] if peer.exported] } else { members })
      let lowered = namespace_call(own, nested, nested_bound, if exported { parameter } else { "" }, inner, [peers, @scopes], text, taken, member.dotted and outermost)?
      taken = lowered.taken
      body += lowered.statements
    } else if let .EntityImport(own, path) = item {
      let live = own in needed
      continue when !exported and !live
      if exported {
        guard let real = entity_value(path, scopes) else { return Err(Undecided) }
        continue unless real
      }
      var target = value(model.ReadName(path[0]), inner)
      for step in path[1..] { target = .PropertyAccess(target, step) }
      body += [if exported { .Evaluate(assign(member_of(parameter, own), target)) } else { .Declaration(.Var, [model.Declarator(target: .NamePattern(own), annotation: null, initializer: target)]) }]
    } else if !(item is .Erased(_) or item is .LocalInterface(_, _) or item is .LocalType(_, _)) {
      body += [statement(item, inner)]
    }
  }
  Ok(Lowered(statements: [immediate(parameter, body, object_argument(name, container))], taken:))
}

## The namespace, enum, variable, function and class declarations at the top level of a file.
export pure module_scope(statements: List[model.Statement]) -> Members {
  collect {
    for stmt in statements {
      if let .ModuleStatement(exported, inner) = stmt.kind { yield model.NamespaceMember(exported:, statement: inner) }
    }
  }
}

## The statements with every namespace replaced by what runs for it, and with no variable for a namespace or an enum whose name an earlier declaration binds. Null when what tsc writes depends on more than this file.
export pure lower(statements: List[model.Statement], text: Str) -> List[model.Statement]? {
  let merging = [stmt for stmt in statements if stmt.kind is .ModuleStatement(_, .NamespaceDeclaration(_, _, _)) or stmt.kind is .ModuleStatement(_, .EnumDeclaration(_, _, false))]
  return statements when merging.is_empty()
  let scope = module_scope(statements)
  var taken: List[Str] = []
  var seen: List[Str] = []
  var lowered: List[model.Statement] = []
  for stmt in statements {
    if let .ClassDeclared(_) = stmt.kind { seen += [stmt.name] }
    if stmt.kind is .Implementation(_) or stmt.kind is .ExportFunction(_, _) or stmt.kind is .Overload(_) or stmt.kind == .Identity or stmt.kind is .DefaultFunction(_) { seen += [stmt.name] }
    var calls: List[model.FunctionStatement]? = null
    var erased = false
    if let .ModuleStatement(_, inner) = stmt.kind {
      if let .NamespaceDeclaration(name, members, bound) = inner {
        if model.instantiated(inner) {
          if let Ok(result) = namespace_call(name, members, bound, "", {}, [merged(name, scope), scope], text, taken, true) {
            taken = result.taken
            calls = result.statements
          } else {
            return null
          }
        } else {
          erased = true
        }
      } else if let .EnumDeclaration(name, members, false) = inner {
        if name in seen { calls = [enum_call(name, members, "")] }
      } else if let .OverloadSignature(name) = inner {
        seen += [name]
      } else {
        seen += model.lexical_names(inner) + model.declared_functions(inner) + model.hoisted_vars([inner])
      }
    }
    if erased {
      var empty = stmt
      empty.kind = .ModuleStatement(false, .Erased([]))
      lowered += [empty]
    } else if let written = calls {
      if stmt.name not in seen {
        var declared = stmt
        if let .ModuleStatement(exported, _) = stmt.kind { declared.kind = .ModuleStatement(exported, binding_of(.Var, stmt.name)) }
        lowered += [declared]
      }
      seen += [stmt.name]
      for call in written {
        var ran = stmt
        ran.kind = .ModuleStatement(false, call)
        lowered += [ran]
      }
    } else {
      if let .ModuleStatement(_, inner) = stmt.kind {
        if inner is .EnumDeclaration(_, _, false) { seen += [stmt.name] }
      }
      lowered += [stmt]
    }
  }
  lowered
}
