##! Lower namespaces and enums to the function calls, qualified names and constants that tsc writes for them.
use src.core.constants
use src.core.model
use src.emit.names

## What the names in scope stand for. Spaces maps an exported name to the object that holds it. Known maps the dotted path of a constant to its value, and inlined lists the paths of const enums, whose members are written as their values. Enums is set when a nested block may declare one. Toplevel is set for the module scope, where a labeled enum declares with var.
export type Scope = {spaces: Map[Str] = {}, known: Map[model.Folded] = {}, inlined: List[Str] = [], enums: Bool = false, toplevel: Bool = false}

## What other files decide about the names in one file. The values map holds what the project proves about an imported name or, as "export " and the exported name, a re-export from another module: a value (true) is kept and a type (false) is dropped with its import. A name without a proof fails a re-export of an import closed. Erased lists the imported const enums, which leave no name to read. The scope holds the constants of imported names, and outside the declarations that other scripts add to the global scope.
export type Bindings = {values: Map[Bool] = {}, erased: List[Str] = [], scope: Scope? = null, outside: Members = []}

## The members of one namespace or module scope.
export type Members = List[model.NamespaceMember]

enum Failure { Undecided }

pure hidden(scope: Scope, bound: List[Str]) -> Scope {
  return scope when bound.is_empty() or idle(scope)
  var kept = scope
  kept.spaces = {}
  kept.known = {}
  for name in scope.spaces.keys() {
    if name not in bound { kept.spaces[name] = scope.spaces[name] }
  }
  for path in scope.known.keys() {
    if path.split(".")[0] not in bound { kept.known[path] = scope.known[path] }
  }
  kept.inlined = [path for path in scope.inlined if path.split(".")[0] not in bound]
  kept
}

pure idle(scope: Scope) -> Bool {
  !scope.enums and scope.spaces.is_empty() and scope.known.is_empty()
}

pure folded_value(found: model.Folded) -> model.ValueExpression {
  if let number = found.number {
    return if number < 0 { .Unary(.Minus, .Scalar(.NumberLiteral(f"{-number}"))) } else { .Scalar(.NumberLiteral(f"{number}")) }
  }
  if let decimal = found.float {
    let text = constants.number_text(decimal)
    if text.starts_with("-") { return .Unary(.Minus, .Scalar(.NumberLiteral(text.byte_slice(1, text.byte_len() - 1)))) }
    return .Scalar(.NumberLiteral(text))
  }
  .Scalar(.StringLiteral("\"" + constants.escaped_text(found.text ?? "") + "\""))
}

pure literal_text(found: model.Folded) -> Str {
  if let number = found.number { return f"{number}" }
  if let decimal = found.float { return constants.number_text(decimal) }
  "\"" + (found.text ?? "") + "\""
}

pure enum_member_paths(item: model.FunctionStatement, prefix: Str) -> List[Str] {
  if let .EnumDeclaration(name, members, _) = item {
    return [f"{prefix}{name}.{member.key}" for member in members]
  }
  if let .NamespaceDeclaration(name, members, _) = item {
    return collect {
      for member in members {
        continue unless member.exported
        yield @enum_member_paths(member.statement, prefix + name + ".")
      }
    }
  }
  []
}

pure later_enum_paths(items: List[model.FunctionStatement], start: Int) -> List[Str] {
  collect {
    for index in range(start, items.len()) {
      yield @enum_member_paths(items[index], "")
    }
  }
}

pure later_statement_paths(statements: List[model.Statement], start: Int) -> List[Str] {
  collect {
    for index in range(start, statements.len()) {
      if let .ModuleStatement(_, inner) = statements[index].kind { yield @enum_member_paths(base_statement(inner), "") }
    }
  }
}

pure settled_members(name: Str, members: List[model.EnumMember], scope: Scope, later: List[Str] = [], prefix = "") -> List[model.EnumMember]? {
  let full = if prefix == "" { name } else { prefix + name }
  var inner = hidden(scope, [name, @[member.key for member in members]])
  for path in scope.known.keys() {
    if constants.roots(path, name) or (full != name and constants.roots(path, full)) { inner.known[path] = scope.known[path] }
  }
  for member in members { inner.spaces[member.key] = name }
  for path in inner.known.keys() {
    if path.starts_with(name + ".") {
      let own = path.byte_slice(name.byte_len() + 1, path.byte_len() - name.byte_len() - 1)
      inner.known[own] = inner.known[path]
      inner.spaces[own] = name
    }
  }
  var fold: Map[model.Folded] = {path: inner.known[path] for path in inner.known.keys()}
  let zero = constants.whole(0)
  for path in later {
    if path not in fold { fold[path] = zero }
    if path.starts_with(name + ".") {
      let own = path.byte_slice(name.byte_len() + 1, path.byte_len() - name.byte_len() - 1)
      if own not in fold { fold[own] = zero }
    }
  }
  var placeholders: Map[Bool] = {}
  for member in members {
    if member.key not in fold { fold[member.key] = zero; placeholders[member.key] = true }
    let relative = f"{name}.{member.key}"
    if relative not in fold { fold[relative] = zero; placeholders[relative] = true }
    if full != name {
      let qualified = f"{full}.{member.key}"
      if qualified not in fold { fold[qualified] = zero; placeholders[qualified] = true }
    }
  }
  var settled: List[model.EnumMember] = []
  var strings = []
  var next = null
  var next_float = null
  for member in members {
    var found = member.value
    var initializer = member.initializer
    if let written = initializer {
      if placeholders.get(member.key) ?? false { fold[member.key] = constants.unfolded; placeholders[member.key] = false }
      let relative = f"{name}.{member.key}"
      if placeholders.get(relative) ?? false { fold[relative] = constants.unfolded; placeholders[relative] = false }
      if full != name {
        let qualified = f"{full}.{member.key}"
        if placeholders.get(qualified) ?? false { fold[qualified] = constants.unfolded; placeholders[qualified] = false }
      }
      found = constants.fold(written, fold)
      initializer = if found == constants.unfolded { value(written, inner) } else { null }
    } else if found == constants.unfolded {
      if let number = next { found = constants.whole(number) }
      if let decimal = next_float { found = constants.float_value(decimal) }
    }
    return null when found.beyond
    let textual = if let written = member.initializer { constants.string_form(written, strings) } else { false }
    if textual { strings += [member.key, f"{name}.{member.key}"] }
    inner.known[member.key] = found
    inner.known[f"{name}.{member.key}"] = found
    fold[member.key] = found
    fold[f"{name}.{member.key}"] = found
    if full != name {
      let qualified = f"{full}.{member.key}"
      inner.known[qualified] = found
      fold[qualified] = found
      if textual { strings += [qualified] }
    }
    next = if let number = found.number { number + 1 } else { null }
    next_float = if let decimal = found.float { decimal + 1.0 } else { null }
    settled += [model.EnumMember(key: member.key, value: found, initializer:, textual:, computed: optional_value(member.computed, inner))]
  }
  settled
}

pure prefixed(path: Str, from: Str, to: Str) -> Str {
  to + path.byte_slice(from.byte_len(), path.byte_len() - from.byte_len())
}

## The scope with another path for everything the known and inlined paths of a source scope say about one of its names.
export pure aliased(scope: Scope, source: Scope, from: Str, to: Str) -> Scope {
  var next = scope
  for path in source.known.keys() {
    if constants.roots(path, from) { next.known[prefixed(path, from, to)] = source.known[path] }
  }
  next.inlined += [prefixed(path, from, to) for path in source.inlined if constants.roots(path, from) and prefixed(path, from, to) not in next.inlined]
  next
}

type Declarations = {scope: Scope, before: List[Scope]}

pure declare_item(scope: Scope, item: model.FunctionStatement, later: List[Str], prefix = "") -> Scope {
  var next = scope
  if let .Exported(inner) = item { return declare_item(scope, inner, later, prefix) }
  if let .Prefixed(_, inner) = item { return declare_item(scope, inner, later, prefix) }
  if let .EnumDeclaration(name, members, form) = item {
    guard let settled = settled_members(name, members, next, later, prefix) else { return next }
    for member in settled { next.known[f"{name}.{member.key}"] = member.value when member.initializer == null and member.value != constants.unfolded }
    if form == .ConstEnum and name not in next.inlined { next.inlined += [name] }
  } else if let .Declaration(.Const, constants_of) = item {
    for declarator in constants_of {
      if let .NamePattern(name) = declarator.target {
        guard let initial = declarator.initializer else { continue }
        let found = constants.fold(initial, next.known)
        if declarator.annotation == null and found != constants.unfolded { next.known[name] = found }
      }
    }
  } else if let .NamespaceDeclaration(name, members, _) = item {
    let inside = declared(hidden(next, collect { for member in members { yield @alias_names(member.statement) } }), [member.statement for member in members], prefix + name + ".")
    for member in members {
      continue unless member.exported
      for own in alias_names(member.statement) { next = aliased(next, inside, own, f"{name}.{own}") }
    }
  } else if let .EntityImport(name, path) = item {
    next = aliased(next, next, path.join("."), name)
  }
  next
}

pure declarations(outer: Scope, items: List[model.FunctionStatement], prefix = "") -> Declarations {
  var scope = outer
  let before: List[Scope] = collect {
    for index in range(items.len()) {
      yield scope
      let later = if items[index] is .EnumDeclaration(_, _, _) { later_enum_paths(items, index + 1) } else { [] }
      scope = declare_item(scope, items[index], later, prefix)
    }
  }
  Declarations(scope:, before:)
}

## The scope inside a list of declarations, with the constants that they declare. A declaration reads only the constants declared before it, and a member declared later reads as 0.
export pure declared(outer: Scope, items: List[model.FunctionStatement], prefix = "") -> Scope {
  declarations(outer, items, prefix).scope
}

pure member_of(space: Str, name: Str) -> model.ValueExpression {
  .PropertyAccess(.ReadName(space), name)
}

pure assign(target: model.ValueExpression, right: model.ValueExpression) -> model.ValueExpression {
  .Assignment(target, .Assign, right)
}

pure values(items: List[model.ValueExpression], scope: Scope) -> List[model.ValueExpression] {
  [value(item, scope) for item in items]
}

pure optional_value(item: model.ValueExpression?, scope: Scope) -> model.ValueExpression? {
  if let written = item { value(written, scope) } else { null }
}

pure template_spans(spans: List[model.TemplateValueSpan], scope: Scope) -> List[model.TemplateValueSpan] {
  [model.TemplateValueSpan(value(span.value, scope), span.literal) for span in spans]
}

pure object_element(element: model.ObjectElement, scope: Scope) -> model.ObjectElement {
  var next = element
  next.computed = optional_value(element.computed, scope)
  next.initializer = optional_value(element.initializer, scope)
  next.fallback = optional_value(element.fallback, scope)
  if element.initializer == null and element.name in scope.spaces {
    let target = member_of(scope.spaces[element.name], element.name)
    next.initializer = if let fallback = next.fallback { assign(target, fallback) } else { target }
    next.fallback = null
  }
  next
}

pure operand(source: model.ValueExpression, scope: Scope) -> model.ValueExpression {
  let result = value(source, scope)
  return result when result == source
  return .ParenthesizedValue(result) when result is .Unary(_, _)
  if let .Scalar(.NumberLiteral(digits)) = result { return .Scalar(.NumberLiteral(digits + ".")) when rx"^[0-9]+$".matches(digits) }
  result
}

pure value(source: model.ValueExpression, scope: Scope) -> model.ValueExpression {
  if let .ReadName(name) = source { return if name in scope.spaces { member_of(scope.spaces[name], name) } else { source } }
  if !scope.inlined.is_empty() {
    let path = constants.dotted(source)
    if path in scope.known and [owner for owner in scope.inlined if path.starts_with(owner + ".")] != [] {
      let found = scope.known[path]
      return folded_value(found) when found != constants.unfolded and !found.beyond
    }
  }
  if let .AsExpression(inner, target) = source { return .AsExpression(value(inner, scope), target) }
  if let .Negate(inner) = source { return .Negate(value(inner, scope)) }
  if let .TypeOfValue(inner) = source { return .TypeOfValue(value(inner, scope)) }
  if let .AwaitValue(inner) = source { return .AwaitValue(value(inner, scope)) }
  if let .Binary(left, operator, right) = source { return .Binary(if operator == .Exponent { operand(left, scope) } else { value(left, scope) }, operator, value(right, scope)) }
  if let .PropertyAccess(receiver, member) = source { return .PropertyAccess(operand(receiver, scope), member) }
  if let .ParenthesizedValue(inner) = source { return .ParenthesizedValue(value(inner, scope)) }
  if let .Indexed(receiver, index) = source { return .Indexed(value(receiver, scope), value(index, scope)) }
  if let .NonNull(inner) = source { return .NonNull(value(inner, scope)) }
  if let .DeleteValue(inner) = source { return .DeleteValue(value(inner, scope)) }
  if let .Update(inner, operator) = source { return .Update(value(inner, scope), operator) }
  if let .PrefixUpdate(operator, inner) = source { return .PrefixUpdate(operator, value(inner, scope)) }
  if let .Unary(operator, inner) = source { return .Unary(operator, value(inner, scope)) }
  if let .Sequence(left, right) = source { return .Sequence(value(left, scope), value(right, scope)) }
  if let .Assignment(target, operator, right) = source { return .Assignment(value(target, scope), operator, value(right, scope)) }
  if let .Ternary(test, consequent, alternate) = source { return .Ternary(value(test, scope), value(consequent, scope), value(alternate, scope)) }
  if let .TemplateValue(head, spans) = source { return .TemplateValue(head, template_spans(spans, scope)) }
  if let .TaggedTemplate(tag, head, spans) = source { return .TaggedTemplate(value(tag, scope), head, template_spans(spans, scope)) }
  if let .FunctionExpression(function) = source { return .FunctionExpression(function_body(function, scope)) }
  if let .YieldValue(result, delegating) = source { return .YieldValue(optional_value(result, scope), delegating) }
  if let .ClassExpression(name, declaration) = source { return .ClassExpression(name, class_body(declaration, hidden(scope, [name]))) }
  if let .ArrayLiteral(items, layout) = source { return .ArrayLiteral(values(items, scope), layout) }
  if let .ObjectLiteral(elements, layout) = source { return .ObjectLiteral([object_element(element, scope) for element in elements], layout) }
  if let .Construct(callee, arguments) = source { return .Construct(value(callee, scope), if let list = arguments { values(list, scope) } else { null }) }
  if let .Apply(callee, arguments) = source { return .Apply(value(callee, scope), values(arguments, scope)) }
  if let .OptionalCall(callee, arguments) = source { return .OptionalCall(value(callee, scope), values(arguments, scope)) }
  if let .OptionalAccess(receiver, member) = source { return .OptionalAccess(value(receiver, scope), member) }
  if let .OptionalIndex(receiver, index) = source { return .OptionalIndex(value(receiver, scope), value(index, scope)) }
  if let .SpreadValue(inner) = source { return .SpreadValue(value(inner, scope)) }
  if let .ImportCall(phase, arguments) = source { return .ImportCall(phase, values(arguments, scope)) }
  if let .JsxElement(tag, attributes, children) = source { return .JsxElement(jsx_tag(tag, scope), jsx_attributes(attributes, scope), jsx_children(children, scope)) }
  if let .JsxSelfClosing(tag, attributes) = source { return .JsxSelfClosing(jsx_tag(tag, scope), jsx_attributes(attributes, scope)) }
  if let .JsxFragment(children) = source { return .JsxFragment(jsx_children(children, scope)) }
  source
}

pure jsx_tag(tag: Str, scope: Scope) -> Str {
  return tag when ":" in tag
  let parts = tag.split(".")
  return tag when parts.is_empty() or parts[0] == "this"
  var target: model.ValueExpression = .ReadName(parts[0])
  for part in parts[1..] { target = .PropertyAccess(target, part) }
  let written = constants.dotted(value(target, scope))
  return tag when written == ""
  written
}

pure jsx_attribute_value(item: model.JsxAttributeValue, scope: Scope) -> model.JsxAttributeValue {
  match item {
    model.JsxString(raw) => .JsxString(raw)
    model.JsxAttributeExpression(expression) => .JsxAttributeExpression(if let inner = expression { value(inner, scope) } else { null })
    model.JsxAttributeElement(node) => .JsxAttributeElement(value(node, scope))
  }
}

pure jsx_attributes(attributes: List[model.JsxAttribute], scope: Scope) -> List[model.JsxAttribute] {
  collect {
    for attribute in attributes {
      if let .JsxSpread(inner) = attribute {
        yield .JsxSpread(value(inner, scope))
      } else if let .JsxNamed(name, item) = attribute {
        if item == null { yield .JsxNamed(name, null) } else { yield .JsxNamed(name, jsx_attribute_value(item, scope)) }
      }
    }
  }
}

pure jsx_children(children: List[model.JsxChild], scope: Scope) -> List[model.JsxChild] {
  collect {
    for child in children {
      yield match child {
        model.JsxText(text) => .JsxText(text)
        model.JsxChildExpression(expression) => .JsxChildExpression(if let inner = expression { value(inner, scope) } else { null })
        model.JsxChildElement(node) => .JsxChildElement(value(node, scope))
      }
    }
  }
}

pure pattern(source: model.Pattern, scope: Scope) -> model.Pattern {
  if let .ObjectPattern(properties, trailing) = source {
    let next = collect {
      for property in properties {
        var changed = property
        changed.computed = optional_value(property.computed, scope)
        changed.fallback = optional_value(property.fallback, scope)
        changed.target = pattern(property.target, scope)
        yield changed
      }
    }
    return .ObjectPattern(next, trailing)
  }
  if let .ArrayPattern(elements, trailing) = source {
    let next = collect {
      for element in elements {
        var changed = element
        if let target = element.target { changed.target = pattern(target, scope) }
        changed.fallback = optional_value(element.fallback, scope)
        yield changed
      }
    }
    return .ArrayPattern(next, trailing)
  }
  source
}

pure function_body(function: model.FunctionValue, scope: Scope) -> model.FunctionValue {
  var bound = collect {
    yield function.name when function.form == .ExpressionForm and function.name != ""
    for parameter in function.parameters { yield @model.pattern_names(parameter.target) }
  }
  let outer = hidden(scope, bound)
  var next = function
  next.parameters = collect {
    for parameter in function.parameters {
      var changed = parameter
      changed.target = pattern(parameter.target, outer)
      changed.fallback = optional_value(parameter.fallback, outer)
      changed.decorators = values(parameter.decorators, outer)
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

pure class_body(declaration: model.ClassImplementation, scope: Scope) -> model.ClassImplementation {
  var next = declaration
  next.base = optional_value(declaration.base, scope)
  next.heritage = [model.HeritagePart(part.kind, value(part.value, scope)) for part in declaration.heritage]
  next.decorators = values(declaration.decorators, scope)
  next.elements = collect {
    for element in declaration.elements {
      var changed = element
      changed.decorators = values(element.decorators, scope)
      if let .ComputedName(key) = element.name { changed.name = .ComputedName(value(key, scope)) }
      if let .InitializedField(initial) = element.kind {
        changed.kind = .InitializedField(optional_value(initial, scope))
      } else if let .AccessorField(initial) = element.kind {
        changed.kind = .AccessorField(optional_value(initial, scope))
      } else if let .InstanceMethod(function) = element.kind {
        changed.kind = .InstanceMethod(function_body(function, scope))
      } else if let .GetAccessor(function) = element.kind {
        changed.kind = .GetAccessor(function_body(function, scope))
      } else if let .SetAccessor(function) = element.kind {
        changed.kind = .SetAccessor(function_body(function, scope))
      } else if let .ConstructorBody(function) = element.kind {
        changed.kind = .ConstructorBody(function_body(function, scope))
      } else if let .StaticBlock(contents) = element.kind {
        changed.kind = .StaticBlock(suite(contents, hidden(scope, model.hoisted_vars(contents.statements))))
      }
      yield changed
    }
  }
  next
}

pure declarators(items: List[model.Declarator], scope: Scope) -> List[model.Declarator] {
  [model.Declarator(target: pattern(item.target, scope), annotation: item.annotation, initializer: optional_value(item.initializer, scope)) for item in items]
}

pure suite(source: model.Suite, scope: Scope) -> model.Suite {
  model.Suite(statements: block(source.statements, scope), bare: source.bare, multiline: source.multiline)
}

pure block(statements: List[model.FunctionStatement], scope: Scope, binding: model.VariableKind = .Let) -> List[model.FunctionStatement] {
  let has_namespace = [item for item in statements if item is .NamespaceDeclaration(_, _, _)] != []
  return statements when idle(scope) and !has_namespace
  let bound = collect {
    for item in statements {
      yield @model.lexical_names(item)
      yield @model.declared_functions(item)
    }
  }
  var inner = hidden(scope, bound)
  inner.toplevel = false
  var before: List[Scope] = []
  if scope.enums {
    let made = declarations(inner, statements)
    inner = made.scope
    before = made.before
  }
  return statements when idle(inner) and !has_namespace
  var taken: List[Str] = bound
  var seen = []
  var lowered: List[model.FunctionStatement] = []
  for position in range(statements.len()) {
    let item = statements[position]
    let initial = if position < before.len() { before[position] } else { inner }
    let later = if item is .EnumDeclaration(_, _, _) { later_enum_paths(statements, position + 1) } else { [] }
    if let .EnumDeclaration(name, members, form) = item {
      if form == .AmbientEnum {
        lowered += [.Erased([], .Named)]
      } else if form == .ConstEnum and name in inner.inlined {
        lowered += [.Erased([], .Named)]
      } else if form == .ConstEnum {
        lowered += [item]
      } else if let settled = settled_members(name, members, initial, later) {
        if name not in seen {
          lowered += [binding_of(binding, name)]
          seen += [name]
        }
        lowered += [enum_call(name, settled, "")]
      } else {
        lowered += [item]
      }
    } else if let .NamespaceDeclaration(name, members, names) = item {
      guard model.instantiated(item) else {
        lowered += [.Erased([], .Named)]
        continue
      }
      if name not in seen {
        lowered += [binding_of(binding, name)]
        seen += [name]
      }
      guard let result = namespace_call(name, members, names, "", inner, [members, members], "", taken, true) else { return statements }
      taken = result.taken
      lowered += result.statements
    } else {
      lowered += [statement(item, inner)]
    }
  }
  let unresolved = [name for name in inlined_names(statements, inner) if name in names.block_names([item for item in lowered if !(item is .Erased(_, _))])]
  if unresolved.is_empty() { lowered } else { statements }
}

pure inlined_names(statements: List[model.FunctionStatement], scope: Scope) -> List[Str] {
  collect {
    for item in statements {
      if let .EnumDeclaration(name, _, form) = item { yield name when form == .ConstEnum and name in scope.inlined }
    }
  }
}

pure statement(source: model.FunctionStatement, scope: Scope) -> model.FunctionStatement {
  return source when idle(scope)
  if let .Reassign(target, right) = source {
    return if target in scope.spaces { .Evaluate(assign(member_of(scope.spaces[target], target), value(right, scope))) } else { .Reassign(target, value(right, scope)) }
  }
  if let .Evaluate(result) = source { return .Evaluate(value(result, scope)) }
  if let .ReturnValue(result) = source { return .ReturnValue(value(result, scope)) }
  if let .ThrowValue(result) = source { return .ThrowValue(value(result, scope)) }
  if let .Case(test) = source { return .Case(value(test, scope)) }
  if let .Conditional(condition, body) = source { return .Conditional(value(condition, scope), suite(body, scope)) }
  if let .IfElse(condition, consequent, alternative) = source { return .IfElse(value(condition, scope), suite(consequent, scope), suite(alternative, scope)) }
  if let .Exported(inner) = source { return .Exported(statement(inner, scope)) }
  if let .Prefixed(prefix, inner) = source { return .Prefixed(prefix, statement(inner, scope)) }
  if let .Declaration(binding, items) = source { return .Declaration(binding, declarators(items, scope)) }
  if let .LocalFunction(function) = source { return .LocalFunction(function_body(function, scope)) }
  if let .LocalClass(name, declaration) = source { return .LocalClass(name, class_body(declaration, scope)) }
  if let .ExportAssignment(assigned) = source { return .ExportAssignment(value(assigned, scope)) }
  if let .ExportDefaultValue(assigned) = source { return .ExportDefaultValue(value(assigned, scope)) }
  if let .ExportDefaultFunction(function) = source { return .ExportDefaultFunction(function_body(function, scope)) }
  if let .While(condition, body) = source { return .While(value(condition, scope), suite(body, scope)) }
  if let .DoWhile(body, condition) = source { return .DoWhile(suite(body, scope), value(condition, scope)) }
  if let .With(condition, body) = source { return .With(value(condition, scope), suite(body, scope)) }
  if let .NamespaceDeclaration(name, members, bound) = source {
    let inner = hidden(scope, bound)
    return .NamespaceDeclaration(name, [model.NamespaceMember(exported: member.exported, statement: statement(member.statement, inner), dotted: member.dotted) for member in members], bound)
  }
  if let .Switch(subject, body) = source { return .Switch(value(subject, scope), block(body, scope)) }
  if let .NestedBlock(body) = source { return .NestedBlock(suite(body, scope)) }
  if let .Labeled(name, body) = source {
    let kind = if scope.toplevel { model.Var } else { model.Let }
    let lowered = block(body, scope, kind)
    return .Labeled(name, if lowered.len() > 1 { [.NestedBlock(model.Suite(statements: lowered, bare: false, multiline: true))] } else { lowered })
  }
  if let .ForLoop(init, test, step, body) = source {
    var inner = scope
    var first = init
    if let clause = init {
      if let .InitDeclaration(binding, items) = clause {
        if binding != .Var { inner = hidden(scope, collect { for item in items { yield @model.pattern_names(item.target) } }) }
        first = .InitDeclaration(binding, declarators(items, inner))
      } else if let .InitExpression(result) = clause {
        first = .InitExpression(value(result, scope))
      }
    }
    return .ForLoop(first, optional_value(test, inner), optional_value(step, inner), suite(body, inner))
  }
  if let .ForEach(kind, target, items, body) = source {
    if let .Existing(reference) = target { return .ForEach(kind, .Existing(value(reference, scope)), value(items, scope), suite(body, scope)) }
    if let .Declared(declared_kind, head_items) = target {
      let bound = collect { for item in head_items { yield @model.pattern_names(item.target) } }
      let inner = if declared_kind == .Var { scope } else { hidden(scope, bound) }
      let mapped = collect {
        for item in head_items {
          var changed = item
          changed.target = pattern(item.target, inner)
          changed.initializer = optional_value(item.initializer, inner)
          yield changed
        }
      }
      return .ForEach(kind, .Declared(declared_kind, mapped), value(items, scope), suite(body, inner))
    }
  }
  if let .Try(attempt, handler, cleanup) = source {
    var clause = handler
    if let written = handler {
      var inner = scope
      var binding = written.binding
      if let bound = written.binding {
        inner = hidden(scope, model.pattern_names(bound))
        binding = pattern(bound, inner)
      }
      clause = model.CatchClause(binding:, body: suite(written.body, inner), fallback: optional_value(written.fallback, inner))
    }
    return .Try(suite(attempt, scope), clause, if let final = cleanup { suite(final, scope) } else { null })
  }
  source
}

pure called_once(parameter: Str, body: List[model.FunctionStatement]) -> model.FunctionValue {
  let input = model.ParameterBinding(target: .NamePattern(parameter), kind: .RequiredParameter, annotation: null, fallback: null)
  model.FunctionValue(form: .ExpressionForm, asynchronous: false, name: "", type_parameters: [], parameters: [input], result: null, body: .ArrowBlock(model.inline(body)))
}

pure immediate(parameter: Str, body: List[model.FunctionStatement], argument: model.ValueExpression) -> model.FunctionStatement {
  .Evaluate(.Apply(.ParenthesizedValue(.FunctionExpression(called_once(parameter, body))), [argument]))
}

pure object_argument(name: Str, container: Str) -> model.ValueExpression {
  let object = if container == "" { model.ReadName(name) } else { member_of(container, name) }
  let created = model.Binary(object, .LogicalOr, .ParenthesizedValue(assign(object, .ObjectLiteral([], model.flat))))
  if container == "" { created } else { assign(.ReadName(name), created) }
}

pure enum_call(name: Str, members: List[model.EnumMember], container: Str) -> model.FunctionStatement {
  let body = collect {
    for member in members {
      let key = if let computed = member.computed { computed } else { folded_value(model.Folded(number: null, text: member.key)) }
      let result = if let written = member.initializer {
        written
      } else if member.value == constants.unfolded {
        .Unary(.VoidOperator, .Scalar(.NumberLiteral("0")))
      } else {
        folded_value(member.value)
      }
      let stored = assign(.Indexed(.ReadName(name), key), result)
      yield model.Evaluate(if member.textual or member.value.text != null { stored } else { assign(.Indexed(.ReadName(name), stored), key) })
    }
  }
  immediate(name, body, object_argument(name, container))
}

pure binding_of(kind: model.VariableKind, name: Str) -> model.FunctionStatement {
  .Declaration(kind, [model.Declarator(target: .NamePattern(name), annotation: null, initializer: null)])
}

pure base_statement(item: model.FunctionStatement) -> model.FunctionStatement {
  if let .Prefixed(_, inner) = item { return inner }
  item
}

pure prefix_word(item: model.FunctionStatement) -> Str {
  if let .Prefixed(word, _) = item { return word }
  ""
}

pure preserving(prefix: Str, item: model.FunctionStatement) -> model.FunctionStatement {
  return .Prefixed(prefix, item) when prefix != ""
  item
}

pure alias_names(item: model.FunctionStatement) -> List[Str] {
  if let .Exported(inner) = item { return alias_names(inner) }
  if let .Prefixed(_, inner) = item { return alias_names(inner) }
  let base = local_names(item) + object_names(item)
  if let .NamespaceDeclaration(name, _, _) = item {
    return base when name in base
    return [@base, name]
  }
  base
}

pure object_names(item: model.FunctionStatement) -> List[Str] {
  if let .Exported(inner) = item { return object_names(inner) }
  if let .Prefixed(_, inner) = item { return object_names(inner) }
  if let .Declaration(_, items) = item { return collect { for written in items { yield @model.pattern_names(written.target) } } }
  if let .Erased(bound, .Variables) = item { return bound }
  if let .EntityImport(name, _) = item { return [name] }
  []
}

pure local_names(item: model.FunctionStatement) -> List[Str] {
  if let .Exported(inner) = item { return local_names(inner) }
  if let .Prefixed(_, inner) = item { return local_names(inner) }
  return [] when item is .Declaration(_, _) or item is .EntityImport(_, _) or item is .Erased(_, .Variables)
  model.lexical_names(item) + model.declared_functions(item)
}

pure merged(name: Str, members: Members) -> Members {
  collect {
    for member in members {
      if let .NamespaceDeclaration(other, body, _) = member.statement {
        yield @body when other == name
      }
    }
  }
}

## Whether an entity name is a value (true) or only a type (false), from the members of the scopes around it, innermost first, or null when they do not decide.
export pure entity_value(path: List[Str], scopes: List[Members], depth = 0) -> Bool? {
  return null when depth > 16
  var type_only = false
  for scope in scopes {
    var found = null
    for member in scope {
      let item = member.statement
      if path[0] in object_names(item) + local_names(item) {
        continue when item is .NamespaceDeclaration(_, _, _) and path.len() > 1
        if let .EntityImport(_, target) = item { return entity_value([@target, @path[1..]], scopes, depth + 1) }
        return !(item is .EnumDeclaration(_, _, .ConstEnum)) when path.len() == 1 or item is .EnumDeclaration(_, _, _)
        return null
      }
      if let .NamespaceDeclaration(name, _, _) = item { if name == path[0] and path.len() == 1 { found = false } }
      if let .LocalInterface(name, _) = item {
        if name == path[0] { if path.len() == 1 { found = false } else { type_only = true } }
      }
      if let .LocalType(name, _) = item {
        if name == path[0] { if path.len() == 1 { found = false } else { type_only = true } }
      }
    }
    let inside = merged(path[0], scope)
    if path.len() > 1 and !inside.is_empty() { return entity_value(path[1..], [[member for member in inside if member.exported]]) }
    return found when found != null
  }
  return false when type_only
  null
}

type Flattened = {writes: List[model.ValueExpression], temporaries: List[Str]}

pure temporary(taken: List[Str], text: Str) -> Str {
  let letters = "abcdefghjklmopqrstuvwxyz"
  for at in range(letters.byte_len()) {
    let name = "_" + letters.byte_slice(at, 1)
    return name when name not in taken and name not in text
  }
  fresh_name("_temporary", text, taken)
}

type Held = {flat: Flattened, value: model.ValueExpression}

pure held(flat: Flattened, source: model.ValueExpression, text: Str) -> Held {
  let name = temporary(flat.temporaries, text)
  Held(Flattened(writes: [@flat.writes, assign(.ReadName(name), source)], temporaries: [@flat.temporaries, name]), .ReadName(name))
}

pure reused(flat: Flattened, source: model.ValueExpression, text: Str) -> Held {
  if source is .ReadName(_) { Held(flat, source) } else { held(flat, source, text) }
}

pure defaulted(flat: Flattened, source: model.ValueExpression, fallback: model.ValueExpression?, nested: Bool, text: Str) -> Held {
  guard let other = fallback else { return Held(flat, source) }
  let known = reused(flat, source, text)
  let missing = model.Binary(known.value, .StrictEqual, .Unary(.VoidOperator, .Scalar(.NumberLiteral("0"))))
  let chosen = model.Ternary(missing, other, known.value)
  if nested and !(other is .ReadName(_) or other is .Scalar(_)) { held(known.flat, chosen, text) } else { Held(known.flat, chosen) }
}

pure flattened(flat: Flattened, target: model.Pattern, source: model.ValueExpression, space: Str, text: Str) -> Flattened? {
  var next = flat
  var from = source
  if let .NamePattern(name) = target {
    next.writes += [assign(member_of(space, name), source)]
  } else if let .ObjectPattern(properties, _) = target {
    return null when [property for property in properties if property.rest] != []
    if properties.len() != 1 {
      let known = reused(next, from, text)
      next = known.flat
      from = known.value
    }
    for property in properties {
      var member: model.ValueExpression = .PropertyAccess(from, property.key)
      if let key = property.computed {
        let known = held(next, key, text)
        next = known.flat
        member = .Indexed(from, known.value)
      } else if (property.key.byte_at(0) ?? 0) in [34, 39] {
        member = .Indexed(from, .Scalar(.StringLiteral(property.key)))
      } else if rx"^[0-9.]".matches(property.key) {
        member = .Indexed(from, .Scalar(.NumberLiteral(property.key)))
      }
      let chosen = defaulted(next, member, property.fallback, !(property.target is .NamePattern(_)), text)
      guard let inner = flattened(chosen.flat, property.target, chosen.value, space, text) else { return null }
      next = inner
    }
  } else if let .ArrayPattern(elements, _) = target {
    let rest_index = [index for index in range(elements.len()) if elements[index].rest].get(0) ?? -1
    let rest = if rest_index >= 0 { elements[rest_index].target } else { null }
    let count = elements.len()
    if count != 1 or (rest == null and [element for element in elements if element.target != null].is_empty()) {
      let known = reused(next, from, text)
      next = known.flat
      from = known.value
    }
    for index in range(elements.len()) {
      continue when elements[index].rest
      guard let own = elements[index].target else { continue }
      let chosen = defaulted(next, .Indexed(from, .Scalar(.NumberLiteral(f"{index}"))), elements[index].fallback, !(own is .NamePattern(_)), text)
      guard let inner = flattened(chosen.flat, own, chosen.value, space, text) else { return null }
      next = inner
    }
    if let tail = rest {
      let sliced: model.ValueExpression = if rest_index == 0 {
        .Apply(.PropertyAccess(from, "slice"), [])
      } else {
        .Apply(.PropertyAccess(from, "slice"), [.Scalar(.NumberLiteral(f"{rest_index}"))])
      }
      let chosen = defaulted(next, sliced, elements[rest_index].fallback, !(tail is .NamePattern(_)), text)
      return flattened(chosen.flat, tail, chosen.value, space, text)
    }
  }
  next
}

type Lowered = {statements: List[model.FunctionStatement], taken: List[Str]}

pure fresh_name(name: Str, text: Str, taken: List[Str]) -> Str {
  var number = 1
  while f"{name}_{number}" in text or f"{name}_{number}" in taken { number += 1 }
  f"{name}_{number}"
}

pure unique_name(name: Str, reserved: List[Str]) -> Str {
  var number = 1
  while f"{name}_{number}" in reserved { number += 1 }
  f"{name}_{number}"
}

pure namespace_call(name: Str, members: Members, bound: List[Str], container: Str, scope: Scope, scopes: List[Members], text: Str, used: List[Str], outermost: Bool, path_prefix = "") -> Result[Lowered, Failure] {
  var taken = used
  var parameter = name
  if name in bound {
    parameter = unique_name(name, bound + taken)
    taken += [parameter]
  }
  let locals = collect {
    for member in members {
      yield @local_names(member.statement)
      yield @object_names(member.statement) when !member.exported
      yield @model.hoisted_vars([member.statement]) when !member.exported or !(member.statement is .Declaration(_, _))
    }
  }
  var inner = hidden(scope, locals)
  inner.toplevel = false
  for member in scopes[0] {
    continue unless member.exported
    for shared in object_names(member.statement) + local_names(member.statement) {
      if shared not in locals { inner.spaces[shared] = parameter }
    }
  }
  let current_statements = [member.statement for member in members]
  let declared_items = [member.statement for member in scopes[0] if member.exported or member.statement in current_statements]
  let made = declarations(inner, declared_items, path_prefix + name + ".")
  inner = made.scope
  var needed: List[Str] = collect {
    for member in members {
      if ! (member.statement is .EntityImport(_, _)) {
        yield @names.block_names([statement(member.statement, inner)]) + model.declared_functions(member.statement)
      }
    }
  }
  var growing = true
  while growing {
    growing = false
    for member in members {
      if let .EntityImport(own, path) = member.statement {
        if (member.exported or own in needed) and path[0] not in needed {
          needed += [path[0]]
          growing = true
        }
      }
    }
  }
  var seen = []
  var seen_aliases: Set[Str] = set.empty()
  var local_bindings: Set[Str] = set.empty()
  for member in members {
    continue when member.exported
    let item = base_statement(member.statement)
    continue when item is .EntityImport(_, _)
    for own in object_names(item) { local_bindings = local_bindings.add(own) }
    for own in local_names(item) { local_bindings = local_bindings.add(own) }
  }
  var temporaries = []
  var body: List[model.FunctionStatement] = []
  for position in range(members.len()) {
    let member = members[position]
    let {exported, statement: item} = member
    let base = base_statement(item)
    let word = prefix_word(item)
    var at = -1
    for scan in range(declared_items.len()) {
      if at < 0 and declared_items[scan] == item { at = scan }
    }
    let prefix = if at >= 0 and at < made.before.len() { made.before[at] } else { inner }
    let later = if at >= 0 and base is .EnumDeclaration(_, _, _) { later_enum_paths(declared_items, at + 1) } else { [] }
    if let .Declaration(_, items) = base {
      guard exported else {
        body += [statement(item, inner)]
        for declared_name in object_names(item) { if declared_name not in seen { seen += [declared_name] } }
        continue
      }
      var flat = Flattened(writes: [], temporaries:)
      for declarator in declarators(items, inner) {
        guard let initial = declarator.initializer else { continue }
        guard let next = flattened(flat, declarator.target, initial, parameter, text) else { return Err(Undecided) }
        flat = next
      }
      temporaries = flat.temporaries
      var written: model.ValueExpression? = null
      for next in flat.writes { written = if let earlier = written { .Sequence(earlier, next) } else { next } }
      if let result = written { body += [.Evaluate(result)] }
    } else if let .OverloadSignature(own) = base {
      seen += [own]
    } else if let .LocalFunction(function) = base {
      seen += [function.name]
      body += [statement(item, inner)]
      if exported { body += [.Evaluate(assign(member_of(parameter, function.name), .ReadName(function.name)))] }
    } else if let .LocalClass(own, _) = base {
      seen += [own]
      body += [statement(item, inner)]
      if exported { body += [.Evaluate(assign(member_of(parameter, own), .ReadName(own)))] }
    } else if let .ExportDefaultFunction(function) = base {
      let own = if function.name == "" { fresh_name("default", text, taken) } else { function.name }
      if function.name == "" { taken += [own] }
      body += [statement(item, inner)]
      body += [.Evaluate(assign(member_of(parameter, own), .ReadName(own)))]
    } else if let .AnonymousDefaultClass(declaration) = base {
      let own = fresh_name("default", text, taken)
      taken += [own]
      body += [statement(.LocalClass(own, declaration), inner)]
      body += [.Evaluate(assign(member_of(parameter, own), .ReadName(own)))]
    } else if let .EnumDeclaration(own, entries, form) = base {
      if form == .ConstEnum {
        return Err(Undecided) unless own in inner.inlined and own not in needed
        continue
      }
      continue when form == .AmbientEnum
      guard let settled = settled_members(own, entries, prefix, later, path_prefix + name + ".") else { return Err(Undecided) }
      if own not in seen { body += [preserving(word, binding_of(.Let, own))] }
      seen += [own]
      body += [enum_call(own, settled, if exported { parameter } else { "" })]
    } else if let .NamespaceDeclaration(own, nested, nested_bound) = base {
      continue unless model.instantiated(item)
      if own not in seen { body += [preserving(word, binding_of(if member.dotted and outermost { .Var } else { .Let }, own))] }
      seen += [own]
      let peers = merged(own, if exported { [peer for peer in scopes[0] if peer.exported] } else { members })
      let lowered = namespace_call(own, nested, nested_bound, if exported { parameter } else { "" }, inner, [peers, @scopes], text, taken, member.dotted and outermost, path_prefix + name + ".")?
      taken = lowered.taken
      body += lowered.statements
    } else if let .EntityImport(own, path) = base {
      continue when own in inner.inlined
      let live = own in needed
      continue when !exported and !live
      continue when own in seen_aliases or own in local_bindings
      seen_aliases = seen_aliases.add(own)
      if let real = entity_value(path, scopes) { continue unless real }
      var target = value(.ReadName(path[0]), inner)
      for step in path[1..] { target = .PropertyAccess(target, step) }
      body += [if exported { .Evaluate(assign(member_of(parameter, own), target)) } else { .Declaration(.Var, [model.Declarator(target: .NamePattern(own), annotation: null, initializer: target)]) }]
    } else if !(base is .Erased(_, _) or base is .LocalInterface(_, _) or base is .LocalType(_, _)) {
      body += [statement(item, inner)]
    }
  }
  if !temporaries.is_empty() { body = [.Declaration(.Var, [model.Declarator(target: .NamePattern(held_name), annotation: null, initializer: null) for held_name in temporaries]), @body] }
  Ok(Lowered(statements: [immediate(parameter, body, object_argument(name, container))], taken:))
}

## The namespace, enum, variable, function and class declarations at the top level of a file.
export pure module_scope(statements: List[model.Statement]) -> Members {
  collect {
    for stmt in statements {
      if let .ModuleStatement(exported, inner) = stmt.kind {
        if let .Erased(names, .Space) = inner {
          if names.is_empty() and stmt.name != "" {
            yield model.NamespaceMember(exported:, statement: .LocalInterface(stmt.name, model.InterfaceTemplate(exported:, parameters: [], bases: [], members: [])))
            continue
          }
        }
        yield model.NamespaceMember(exported:, statement: inner)
      }
      let constant = if let .Constant(call) = stmt.kind { stmt.specifier == "" and call.targets.is_empty() } else { stmt.kind is .ExportInteger(_) or stmt.kind is .ExportString(_) }
      if constant {
        let literal = if stmt.value.starts_with("\"") or stmt.value.starts_with("'") { model.StringLiteral(stmt.value) } else { .NumberLiteral(stmt.value) }
        yield model.NamespaceMember(!(stmt.kind is .Constant(_)), .Declaration(.Const, [model.Declarator(target: .NamePattern(stmt.name), annotation: null, initializer: .Scalar(literal))]))
      }
    }
  }
}

pure settled_body(body: model.ArrowBody, bound: List[Str], scope: Scope) -> model.ArrowBody {
  let inner = hidden(scope, bound)
  match body {
    model.Concise(result) => .Concise(value(result, inner))
    model.ArrowBlock(contents) => .ArrowBlock(suite(contents, hidden(inner, model.hoisted_vars(contents.statements))))
  }
}

pure folded_constant(stmt: model.Statement, scope: Scope) -> model.Statement? {
  if let .Constant(call) = stmt.kind {
    if let .Access(root, segments) = call.argument {
      let path = [root, @[segment.name for segment in segments]].join(".")
      if path in scope.known and [owner for owner in scope.inlined if path.starts_with(owner + ".")] != [] {
        let found = scope.known[path]
        if found != constants.unfolded and !found.beyond {
          var next = stmt
          next.value = literal_text(found)
          var changed = call
          changed.argument = if found.number != null or found.float != null { model.NumericArgument } else { model.QuotedArgument }
          next.kind = .Constant(changed)
          return next
        }
      }
    }
  }
  null
}

pure module_statement(stmt: model.Statement, scope: Scope, text: Str) -> model.Statement? {
  return stmt when idle(scope)
  var next = stmt
  if let .ModuleStatement(exported, inner) = stmt.kind {
    next.kind = .ModuleStatement(exported, statement(inner, scope))
  } else if let .ClassDeclared(declaration) = stmt.kind {
    next.kind = .ClassDeclared(class_body(declaration, scope))
  } else if let .DefaultFunction(function) = stmt.kind {
    next.kind = .DefaultFunction(function_body(function, scope))
  } else if let .ExportDefault(result) = stmt.kind {
    next.kind = .ExportDefault(value(result, scope))
  } else if let .ArrowLet(arrow) = stmt.kind {
    var changed = arrow
    changed.body = settled_body(arrow.body, [parameter.name for parameter in arrow.parameters], scope)
    next.kind = .ArrowLet(changed)
  } else if let .Implementation(implementation) = stmt.kind {
    var changed = implementation
    let bound = [parameter.name for parameter in implementation.parameters] + model.hoisted_vars(implementation.body.statements)
    changed.body = suite(implementation.body, hidden(scope, bound))
    next.kind = .Implementation(changed)
  } else if let folded = folded_constant(stmt, scope) {
    next = folded
  } else if !(model.ambient_declaration(stmt.kind) or stmt.kind is .TypeAlias(_) or stmt.kind is .Interface(_) or stmt.kind is .Generic(_) or stmt.kind is .TypeOnly(_) or stmt.kind is .TemplateInterface(_) or stmt.kind is .AmbientInterface(_) or stmt.kind is .GenericInterface(_) or stmt.kind == .NamespaceExport) or stmt.kind is .ImportEquals(_) {
    let written = text.byte_slice(stmt.span.start, stmt.span.end - stmt.span.start)
    return null when [path for path in scope.inlined if path + "." in written or path + "[" in written] != []
  }
  next
}

## The statements with namespaces and enums replaced by what runs for them, const enum members by their values, and no variable for a namespace or an enum whose name an earlier declaration binds. Outside holds what other files declare in the same scope. Null when what tsc writes is not decided.
export pure lower(statements: List[model.Statement], text: Str, bindings: Bindings) -> List[model.Statement]? {
  let imported = bindings.scope ?? Scope()
  let outside = bindings.outside
  return statements unless "enum" in text or "namespace" in text or "module" in text or !imported.inlined.is_empty() or !outside.is_empty()
  let local = module_scope(statements)
  let peers = local + outside
  var scope = imported
  scope.enums = "enum" in text or "namespace" in text
  scope.toplevel = true
  for stmt in statements {
    if stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport {
      if [path for path in scope.known.keys() if constants.roots(path, stmt.name)].is_empty() { scope.known[stmt.name] = constants.beyond }
    }
  }
  let bound = collect {
    for member in local { yield @object_names(member.statement) + local_names(member.statement) }
  }
  let base = declared(scope, [member.statement for member in outside if !shadowed_by(member.statement, bound)])
  scope = declared(base, [member.statement for member in local])
  return statements when idle(scope) and [member for member in local if base_statement(member.statement) is .NamespaceDeclaration(_, _, _)].is_empty()
  var taken = []
  var seen = []
  var before = base
  var lowered: List[model.Statement] = []
  for position in range(statements.len()) {
    let stmt = statements[position]
    let is_enum = if let .ModuleStatement(_, inner) = stmt.kind { base_statement(inner) is .EnumDeclaration(_, _, _) } else { false }
    let later = if is_enum { later_statement_paths(statements, position + 1) } else { [] }
    if stmt.kind is .ClassDeclared(_) or stmt.kind is .Implementation(_) or stmt.kind is .ExportFunction(_, _) or stmt.kind is .ExportProcedure(_) or stmt.kind is .ExportSetter(_) or stmt.kind is .Overload(_) or stmt.kind == .Identity or stmt.kind is .DefaultFunction(_) { seen += [stmt.name] }
    var calls: List[model.FunctionStatement]? = null
    var erased = false
    var erased_names = []
    if let .ModuleStatement(_, wrapped) = stmt.kind {
      let inner = base_statement(wrapped)
      if let .NamespaceDeclaration(name, members, names) = inner {
        if model.instantiated(inner) {
          if let Ok(result) = namespace_call(name, members, names, "", scope, [merged(name, peers), peers], text, taken, true) {
            taken = result.taken
            calls = result.statements
          } else {
            return null
          }
        } else {
          erased = true
        }
      } else if let .EnumDeclaration(name, members, form) = inner {
        if form == .ConstEnum {
          return null unless name in scope.inlined
          erased = true
        } else if form == .AmbientEnum {
          erased = true
          erased_names = [name]
        } else {
          guard let settled = settled_members(name, members, before, later) else { return null }
          calls = [enum_call(name, settled, "")]
        }
      } else if let .EntityImport(name, _) = inner {
        erased = name in scope.inlined
      } else if let .OverloadSignature(name) = inner {
        seen += [name]
      } else if !(inner is .Erased(_, _)) {
        seen += [@model.lexical_names(inner), @model.declared_functions(inner), @model.hoisted_vars([inner])]
      }
    }
    if erased {
      var empty = stmt
      empty.kind = .ModuleStatement(false, .Erased(erased_names, .Named))
      lowered += [empty]
    } else if let written = calls {
      if stmt.name not in seen {
        var variable = stmt
        if let .ModuleStatement(exported, wrapped) = stmt.kind {
          variable.kind = .ModuleStatement(exported, preserving(prefix_word(wrapped), binding_of(.Var, stmt.name)))
        }
        lowered += [variable]
      }
      seen += [stmt.name]
      for call in written {
        var ran = stmt
        ran.kind = .ModuleStatement(false, call)
        lowered += [ran]
      }
    } else {
      guard let changed = module_statement(stmt, scope, text) else { return null }
      lowered += [changed]
    }
    for member in module_scope([stmt]) {
      before = declare_item(before, member.statement, later)
    }
  }
  lowered
}

pure shadowed_by(item: model.FunctionStatement, bound: List[Str]) -> Bool {
  [name for name in object_names(item) + local_names(item) if name in bound and !(item is .NamespaceDeclaration(_, _, _)) and !(item is .EnumDeclaration(_, _, _))] != []
}
