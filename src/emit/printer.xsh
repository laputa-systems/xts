##! Erase identity signatures and emit statement-level source mappings.
use src.core.locations
use src.core.model

## JavaScript and a source map v3 mappings field for one input.
export type Output = {code: Str, mappings: Str}

type Lines = {lines: List[Str], segments: List[Str]}

enum Hoist { Whole, Member, Entry }

## What a bundle gives one of its modules: the name its default export expression is bound to, and the specifier each import of a file outside the bundle is written with.
export type Slots = {default_name: Str, outside: Map[Str], rewrite: Bool}

## Input errors never return a partial script or map.
export enum Failure { ParseErrors, InvalidSpan, Unsupported }

pure vlq(delta: Int) -> Str {
  let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  var n = delta * 2
  if n < 0 { n = 1 - n }
  var encoded = ""
  loop {
    var digit = n % 32
    n = n / 32
    if n > 0 { digit += 32 }
    encoded += alphabet[digit..digit + 1]
    break when n == 0
  }

  encoded
}

pure procedure_body(statements: List[model.BodyStatement]) -> Str {
  var code = "{ "
  for statement in statements {
    if let .MethodCall(receiver, method) = statement {
      code += f"{receiver}.{method}(); "
    } else if let .ForOf(iteration, body) = statement {
      let keyword = variable_keyword(iteration.binding)
      code += f"for ({keyword} {iteration.name} of {iteration.iterable}) " + procedure_body(body) + " "
    }
  }
  code + "}"
}

pure expression_names(value: model.ValueExpression) -> List[Str] {
  if let .ReadName(name) = value { return [name] }
  if let .AsExpression(inner, _) = value { return expression_names(inner) }
  if let .Negate(input) = value { return expression_names(input) }
  if let .TypeOfValue(input) = value { return expression_names(input) }
  if let .AwaitValue(input) = value { return expression_names(input) }
  if let .Binary(left, _, right) = value { return expression_names(left) + expression_names(right) }
  if let .PropertyAccess(receiver, _) = value { return expression_names(receiver) }
  if let .ParenthesizedValue(inner) = value { return expression_names(inner) }
  if let .Indexed(receiver, index) = value { return expression_names(receiver) + expression_names(index) }
  if let .NonNull(inner) = value { return expression_names(inner) }
  if let .DeleteValue(inner) = value { return expression_names(inner) }
  if let .Update(inner, _) = value { return expression_names(inner) }
  if let .PrefixUpdate(_, inner) = value { return expression_names(inner) }
  if let .Unary(_, inner) = value { return expression_names(inner) }
  if let .Sequence(left, right) = value { return expression_names(left) + expression_names(right) }
  if let .Assignment(target, _, right) = value { return expression_names(target) + expression_names(right) }
  if let .Ternary(test, consequent, alternate) = value {
    return [@expression_names(test), @expression_names(consequent), @expression_names(alternate)]
  }
  if let .TemplateValue(_, spans) = value { return collect { for span in spans { yield @expression_names(span.value) } } }
  if let .FunctionExpression(function) = value { return function_names(function) }
  return ["import.meta"] when value == .ImportMeta
  return [] when value is .PrivateName(_)
  if let .YieldValue(operand, _) = value { return if operand == null { [] } else { expression_names(operand) } }
  if let .ClassExpression(name, declaration) = value { return [used for used in class_names(declaration) if used != name] }
  collect {
    if let .ArrayLiteral(items, _) = value {
      for item in items { yield @expression_names(item) }
    } else if let .ObjectLiteral(elements, _) = value {
      for element in elements {
        let nested = element.initializer
        if let key = element.computed { yield @expression_names(key) }
        if nested == null { yield element.name } else { yield @expression_names(nested) }
        if let fallback = element.fallback { yield @expression_names(fallback) }
      }
    } else if let .Construct(callee, arguments) = value {
      yield @expression_names(callee)
      for arg in arguments ?? [] { yield @expression_names(arg) }
    } else if let .Apply(callee, arguments) = value {
      yield @expression_names(callee)
      for arg in arguments { yield @expression_names(arg) }
    } else if let .OptionalCall(callee, arguments) = value {
      yield @expression_names(callee)
      for arg in arguments { yield @expression_names(arg) }
    } else if let .OptionalAccess(receiver, _) = value {
      yield @expression_names(receiver)
    } else if let .OptionalIndex(receiver, index) = value {
      yield @expression_names(receiver)
      yield @expression_names(index)
    } else if let .SpreadValue(inner) = value {
      yield @expression_names(inner)
    } else if let .TaggedTemplate(tag, _, spans) = value {
      yield @expression_names(tag)
      for span in spans { yield @expression_names(span.value) }
    } else if let .ImportCall(arguments) = value {
      yield "import()"
      for arg in arguments { yield @expression_names(arg) }
    }
  }
}

pure pattern_references(pattern: model.Pattern) -> List[Str] {
  collect {
    if let .ObjectPattern(properties, rest, _) = pattern {
      for property in properties {
        if let key = property.computed { yield @expression_names(key) }
        yield @pattern_references(property.target)
        if let fallback = property.fallback { yield @expression_names(fallback) }
      }
      if let tail = rest { yield @pattern_references(tail) }
    } else if let .ArrayPattern(elements, rest, _) = pattern {
      for element in elements {
        if let target = element.target { yield @pattern_references(target) }
        if let fallback = element.fallback { yield @expression_names(fallback) }
      }
      if let tail = rest { yield @pattern_references(tail) }
    }
  }
}

pure function_names(function: model.FunctionValue) -> List[Str] {
  let bound = collect {
    yield function.name when function.form == .ExpressionForm and function.name != ""
    yield "this" when function.form != .ArrowForm
    for parameter in function.parameters { yield @model.pattern_names(parameter.target) }
    if let .ArrowBlock(suite) = function.body { yield @model.hoisted_vars(suite.statements) }
  }
  let referenced = collect {
    for parameter in function.parameters {
      yield @pattern_references(parameter.target)
      if let fallback = parameter.fallback { yield @expression_names(fallback) }
    }
    yield @match function.body {
      model.Concise(value) => expression_names(value)
      model.ArrowBlock(suite) => block_names(suite.statements)
    }
  }
  [name for name in referenced if name not in bound]
}

pure class_names(declaration: model.ClassImplementation) -> List[Str] {
  collect {
    if let base = declaration.base { yield @expression_names(base) }
    for decorator in declaration.decorators { yield @expression_names(decorator) }
    for element in declaration.elements {
      for decorator in element.decorators { yield @expression_names(decorator) }
      if let .ComputedName(key) = element.name { yield @expression_names(key) }
      if let .InitializedField(initial) = element.kind {
        if let value = initial { yield @[name for name in expression_names(value) if name != "this"] }
      } else if let .AccessorField(initial) = element.kind {
        if let value = initial { yield @[name for name in expression_names(value) if name != "this"] }
      } else if let .StaticBlock(suite) = element.kind {
        let hoisted = model.hoisted_vars(suite.statements)
        yield @[name for name in block_names(suite.statements) if name != "this" and name not in hoisted]
      } else if let .InstanceMethod(function) = element.kind {
        yield @function_names(function)
      } else if let .GetAccessor(function) = element.kind {
        yield @function_names(function)
      } else if let .SetAccessor(function) = element.kind {
        yield @function_names(function)
      } else if let .ConstructorBody(function) = element.kind {
        yield @function_names(function)
      }
    }
  }
}

pure block_names(body: List[model.FunctionStatement]) -> List[Str] {
  let declared = collect {
    for statement in body {
      if let .Declaration(_, declarators) = statement {
        for declarator in declarators { yield @model.pattern_names(declarator.target) }
      } else if let .LocalFunction(function) = statement {
        yield function.name
      } else if let .LocalClass(name, _) = statement {
        yield name
      } else if let .EnumDeclaration(name, _, _) = statement {
        yield name
      }
    }
  }
  let referenced = collect {
    for statement in body {
      if let .Reassign(target, right) = statement {
        yield target
        yield @expression_names(right)
        continue
      }
      if let .Conditional(condition, nested) = statement {
        yield @expression_names(condition)
        yield @block_names(nested.statements)
      } else if let .IfElse(condition, consequent, alternative) = statement {
        yield @expression_names(condition)
        yield @block_names(consequent.statements)
        yield @block_names(alternative.statements)
      } else if let .Declaration(_, declarators) = statement {
        for declarator in declarators {
          yield @pattern_references(declarator.target)
          if let initializer = declarator.initializer { yield @expression_names(initializer) }
        }
      } else if let .LocalFunction(function) = statement {
        yield @function_names(function)
      } else if let .LocalClass(_, declaration) = statement {
        yield @class_names(declaration)
      } else if let .While(condition, contents) = statement {
        yield @expression_names(condition)
        yield @block_names(contents.statements)
      } else if let .DoWhile(contents, condition) = statement {
        yield @block_names(contents.statements)
        yield @expression_names(condition)
      } else if let .ForLoop(init, test, step, contents) = statement {
        let scoped = collect {
          if let clause = init {
            if let .InitDeclaration(binding, declarators) = clause {
              for declarator in declarators { yield @model.pattern_names(declarator.target) when binding != .Var }
            }
          }
        }
        let inner = collect {
          if let clause = init {
            if let .InitDeclaration(_, declarators) = clause {
              for declarator in declarators {
                yield @pattern_references(declarator.target)
                if let initializer = declarator.initializer { yield @expression_names(initializer) }
              }
            } else if let .InitExpression(value) = clause {
              yield @expression_names(value)
            }
          }
          if let check = test { yield @expression_names(check) }
          if let advance = step { yield @expression_names(advance) }
          yield @block_names(contents.statements)
        }
        yield @[name for name in inner if name not in scoped]
      } else if let .ForEach(_, target, source, contents) = statement {
        let scoped = collect {
          if let .Declared(binding, pattern) = target {
            yield @model.pattern_names(pattern) when binding != .Var
          }
        }
        let inner = collect {
          if let .Declared(_, pattern) = target {
            yield @pattern_references(pattern)
          } else if let .Existing(value) = target {
            yield @expression_names(value)
          }
          yield @block_names(contents.statements)
        }
        yield @expression_names(source)
        yield @[name for name in inner if name not in scoped]
      } else if let .Try(attempt, handler, cleanup) = statement {
        yield @block_names(attempt.statements)
        if let clause = handler {
          var bound = []
          if let binding = clause.binding {
            bound = model.pattern_names(binding)
            yield @pattern_references(binding)
          }
          yield @[name for name in block_names(clause.body.statements) if name not in bound]
        }
        if let final = cleanup { yield @block_names(final.statements) }
      } else if let .ReturnValue(value) = statement {
        yield @expression_names(value)
      } else if let .ThrowValue(value) = statement {
        yield @expression_names(value)
      } else if let .Evaluate(value) = statement {
        yield @expression_names(value)
      } else if let .Switch(subject, contents) = statement {
        yield @expression_names(subject)
        yield @block_names(contents)
      } else if let .Case(test) = statement {
        yield @expression_names(test)
      } else if let .NestedBlock(contents) = statement {
        yield @block_names(contents.statements)
      } else if let .Labeled(_, labeled) = statement {
        yield @block_names(labeled)
      }
    }
  }
  [name for name in referenced if name not in declared]
}

pure optional_chain(value: model.ValueExpression) -> Bool {
  return true when value is .OptionalAccess(_, _) or value is .OptionalIndex(_, _) or value is .OptionalCall(_, _)
  if let .PropertyAccess(receiver, _) = value { return optional_chain(receiver) }
  if let .Indexed(receiver, _) = value { return optional_chain(receiver) }
  if let .Apply(callee, _) = value { return optional_chain(callee) }
  if let .NonNull(inner) = value { return optional_chain(inner) }
  false
}

pure decimal_integer(code: Str) -> Bool {
  return false when code == ""
  for index in range(code.byte_len()) {
    let byte = code.byte_at(index) ?? 0
    return false unless (byte >= 48 and byte <= 57) or (byte == 95 and index > 0)
  }
  true
}

pure call_leads(value: model.ValueExpression) -> Bool {
  if let core = assertion_inner(value) { return false when core is .Construct(_, _) or optional_chain(core) }
  new_needs_parentheses(value)
}

pure new_needs_parentheses(value: model.ValueExpression) -> Bool {
  if let core = assertion_inner(value) { return new_needs_parentheses(core) }
  return true when value is .Apply(_, _)
  if let .Construct(_, arguments) = value { return arguments == null }
  if let .PropertyAccess(receiver, _) = value { return call_leads(receiver) }
  if let .Indexed(receiver, _) = value { return call_leads(receiver) }
  if let .NonNull(receiver) = value { return new_needs_parentheses(receiver) }
  if let .TaggedTemplate(tag, _, _) = value { return new_needs_parentheses(tag) }
  value is .ImportCall(_)
}

pure tsx_specifier(spec: Str) -> Bool {
  local_specifier(spec) and spec.ends_with(".tsx")
}

pure source_extension_rewritten(spec: Str) -> Str {
  return spec when !local_specifier(spec) or model.declaration_file(spec)
  for pair in [[".mts", ".mjs"], [".cts", ".cjs"], [".ts", ".js"]] {
    return spec.byte_slice(0, spec.byte_len() - pair[0].byte_len()) + pair[1] when spec.ends_with(pair[0])
  }
  spec
}

pure emitted_specifier(spec: Str, attributes: Str, rewrite: Bool) -> Str {
  let rewritten = if rewrite { source_extension_rewritten(spec) } else { spec }
  return rewritten when rewritten != spec or attributes != "" or !spec.starts_with("./")
  let name = spec.split("/")[-1]
  if "." in name { spec } else { spec + ".js" }
}

pure module_syntax(kind: model.Kind) -> Bool {
  if kind is .Import(_) or kind == .DefaultImport or kind == .NamespaceImport or kind == .SideEffectImport or kind == .ModuleMarker { return true }
  if kind == .Reexport or kind == .ExportAll or kind == .LocalExport or kind is .ExportDefault(_) or kind is .TypeOnly(_) { return true }
  if kind is .ExportInteger(_) or kind is .ExportString(_) or kind is .ExportLet(_) or kind is .ExportConstruction(_, _) or kind is .ExportMemberCall(_, _) { return true }
  if kind is .ExportSetter(_) or kind is .ExportProcedure(_) or kind is .ExportFunction(_, _) or kind is .Implementation(_) or kind is .DefaultFunction(_) or kind == .Identity { return true }
  if let .ModuleStatement(exported, _) = kind { return exported }
  if let .AmbientVariable(_, exported) = kind { return exported }
  if let .ArrowLet(arrow) = kind { return arrow.exported }
  if let .ClassDeclared(declaration) = kind { return declaration.exported }
  if let .AmbientNamespace(space) = kind { return space.exported }
  false
}

pure value_names(statements: List[model.Statement]) -> List[Str] {
  collect {
    for stmt in statements {
      if let .ModuleStatement(_, statement) = stmt.kind {
        yield @model.lexical_names(statement)
        yield @model.declared_functions(statement)
        yield @model.hoisted_vars([statement])
      } else if stmt.kind is .Constant(_) or stmt.kind is .ExportInteger(_) or stmt.kind is .ExportString(_) or stmt.kind is .ExportMemberCall(_, _) or stmt.kind is .ExportConstruction(_, _) {
        yield stmt.name
      } else if stmt.kind is .ExportLet(_) or stmt.kind is .ArrowLet(_) or stmt.kind is .ClassDeclared(_) or stmt.kind is .Implementation(_) or stmt.kind is .ExportFunction(_, _) {
        yield stmt.name
      } else if stmt.kind is .DefaultFunction(_) and stmt.name != "" {
        yield stmt.name
      }
    }
  }
}

type Uses = {names: Set[Str], decided: Bool, complete: Bool}

pure procedure_names(statements: List[model.BodyStatement], bound: List[Str]) -> List[Str] {
  collect {
    for statement in statements {
      if let .MethodCall(receiver, _) = statement {
        yield receiver unless receiver in bound
      } else if let .ForOf(iteration, body) = statement {
        yield iteration.iterable unless iteration.iterable in bound
        yield @procedure_names(body, [@bound, iteration.name])
      }
    }
  }
}

pure function_references(statements: List[model.Statement], linked: Bool) -> Result[Uses, Failure] {
  var references: Set[Str] = set.empty()
  var found = false
  var mixed = false
  var plain = false
  var inert = false
  for stmt in statements {
    if let .ExportFunction(signature, body) = stmt.kind {
      found = true
      var locals = [p.name for p in signature.parameters if p.kind != .ThisParameter]
      for action in body.actions {
        if let name = action.binding { locals += [name] }
      }
      for action in body.actions {
        for ref in expression_names(action.call) {
          if ref not in locals { references = references.add(ref) }
        }
      }
      if body.returned not in locals { references = references.add(body.returned) }
    } else if let .Implementation(implementation) = stmt.kind {
      found = true
      let locals = [p.name for p in implementation.parameters if p.kind != .ThisParameter] + model.hoisted_vars(implementation.body.statements)
      for ref in block_names(implementation.body.statements) {
        if ref not in locals { references = references.add(ref) }
      }
    } else if let .ClassDeclared(declaration) = stmt.kind {
      found = true
      for ref in class_names(declaration) { references = references.add(ref) }
    } else if let .ArrowLet(arrow) = stmt.kind {
      found = true
      let locals = [p.name for p in arrow.parameters]
      let names = match arrow.body {
        model.Concise(value) => expression_names(value)
        model.ArrowBlock(suite) => block_names(suite.statements)
      }
      let hoisted = match arrow.body {
        model.Concise(_) => []
        model.ArrowBlock(suite) => model.hoisted_vars(suite.statements)
      }
      for ref in names {
        if ref not in locals and ref not in hoisted { references = references.add(ref) }
      }
    } else if let .ExportProcedure(procedure) = stmt.kind {
      found = true
      for ref in procedure_names(procedure, []) { references = references.add(ref) }
    } else if let .ExportConstruction(path, _) = stmt.kind {
      guard let root = path.get(0) else { return Err(Unsupported) }
      references = references.add(root)
    } else if stmt.kind is .TypeAlias(_) or stmt.kind is .TypeOnly(_) or stmt.kind is .TemplateInterface(_) {
      inert = true
    } else if stmt.kind is .Import(_) {
      continue
    } else if let .ModuleStatement(exported, statement) = stmt.kind {
      found = true
      plain = plain or !exported
      for ref in block_names([statement]) { references = references.add(ref) }
    } else if let .ExportDefault(value) = stmt.kind {
      found = true
      for ref in expression_names(value) { references = references.add(ref) }
    } else if let .DefaultFunction(function) = stmt.kind {
      found = true
      for ref in function_names(function) { references = references.add(ref) unless ref == stmt.name }
    } else if stmt.kind == .LocalExport {
      found = true
      references = references.add(stmt.value)
    } else if let .Constant(call) = stmt.kind {
      if stmt.specifier != "" { references = references.add(stmt.specifier) }
      if let .Access(root, _) = call.argument { references = references.add(root) }
    } else if let .ExportMemberCall(path, _) = stmt.kind {
      guard let root = path.get(0) else { return Err(Unsupported) }
      references = references.add(root)
    } else if stmt.kind == .Print or stmt.kind is .Invoke(_) or stmt.kind == .IdentifierExpression {
      references = references.add(stmt.name)
    } else if stmt.kind is .AmbientInterface(_) or stmt.kind is .Interface(_) or stmt.kind is .Generic(_) or stmt.kind is .AmbientVariable(_, _) or stmt.kind is .AmbientNamespace(_) or stmt.kind == .AmbientGlobal {
      inert = true
    } else if ! (stmt.kind is .TypeAlias(_) or stmt.kind is .Overload(_) or stmt.kind is .TemplateInterface(_) or stmt.kind is .Import(_) or stmt.kind is .TypeOnly(_) or stmt.kind == .SideEffectImport) {
      if !(stmt.kind is .ExportInteger(_) or stmt.kind is .ExportString(_) or stmt.kind is .ExportLet(_) or stmt.kind is .ExportSetter(_) or stmt.kind is .PrintInteger(_) or stmt.kind is .Declare(_) or stmt.kind is .Ambient(_)) {
        if stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport {
          found = true
        } else if !(stmt.kind == .Reexport or stmt.kind == .ExportAll or stmt.kind == .ModuleMarker) {
          mixed = true
        }
      } else if !(stmt.kind is .ExportSetter(_)) {
        inert = true
      }
    }
  }
  let decided = found or (inert and !linked)
  if decided {
    return Err(Unsupported) when mixed
    return Err(Unsupported) when linked and plain and [stmt for stmt in statements if module_syntax(stmt.kind)].is_empty()
  }
  Ok(Uses(names: references, decided:, complete: !mixed))
}

## The value names a module declares at its top level.
export pure declared_names(file: model.Parsed) -> List[Str] {
  value_names(file.statements) + [stmt.name for stmt in file.statements if stmt.kind is .ExportProcedure(_) or stmt.kind is .ExportSetter(_) or stmt.kind == .Identity]
}

## The names a module's statements read that no function or block inside it binds, or Unsupported when the references are not decided.
export pure free_names(file: model.Parsed) -> Result[Set[Str], Failure] {
  let uses = function_references(file.statements, false)?
  return Err(Unsupported) unless uses.complete
  Ok(uses.names)
}

pure concise_code(value: model.ValueExpression) -> Result[Str, Failure] {
  let code = expression_code(value)?
  Ok(if code.starts_with("{") { "(" + code + ")" } else { code })
}

pure arrow_code(name: Str, arrow: model.ArrowDeclaration) -> Result[Str, Failure] {
  let inputs = [p.name for p in arrow.parameters]
  let prefix = if arrow.exported { "export " } else { "" }
  let code = prefix + f"let {name} = (" + inputs.join(", ") + ") => "
  let body = match arrow.body {
    model.Concise(value) => concise_code(value)
    model.ArrowBlock(suite) => block_code(suite)
  }
  Ok(code + body? + ";")
}

pure variable_keyword(binding: model.VariableKind) -> Str {
  match binding {
    model.Var => "var"
    model.Let => "let"
    model.Const => "const"
    model.Using => "using"
    model.AwaitUsing => "await using"
  }
}

pure declaration_code(binding: model.VariableKind, declarators: List[model.Declarator]) -> Result[Str, Failure] {
  let parts = collect {
    for declarator in declarators {
      var text = pattern_code(declarator.target)?
      if let initializer = declarator.initializer { text += " = " + expression_code(initializer)? }
      yield text
    }
  }
  Ok(variable_keyword(binding) + " " + parts.join(", "))
}

pure binary_token(operator: model.BinaryOperator) -> Str {
  match operator {
    model.LogicalOr => "||"
    model.LogicalAnd => "&&"
    model.NullishCoalescing => "??"
    model.StrictEqual => "==="
    model.NotEqual => "!="
    model.StrictNotEqual => "!=="
    model.LooseEqual => "=="
    model.InstanceOf => "instanceof"
    model.InOperator => "in"
    model.UnsignedShiftRight => ">>>"
    model.ShiftLeft => "<<"
    model.ShiftRight => ">>"
    model.Add => "+"
    model.Subtract => "-"
    model.Multiply => "*"
    model.Divide => "/"
    model.Remainder => "%"
    model.Exponent => "**"
    model.Less => "<"
    model.Greater => ">"
    model.LessEqual => "<="
    model.GreaterEqual => ">="
    model.BitwiseAnd => "&"
    model.BitwiseOr => "|"
    model.BitwiseXor => "^"
  }
}

pure assignment_token(operator: model.AssignmentOperator) -> Str {
  match operator {
    model.Assign => "="
    model.AddAssign => "+="
    model.SubtractAssign => "-="
    model.MultiplyAssign => "*="
    model.DivideAssign => "/="
    model.RemainderAssign => "%="
    model.ExponentAssign => "**="
    model.ShiftLeftAssign => "<<="
    model.ShiftRightAssign => ">>="
    model.UnsignedShiftRightAssign => ">>>="
    model.BitwiseAndAssign => "&="
    model.BitwiseOrAssign => "|="
    model.BitwiseXorAssign => "^="
    model.LogicalAndAssign => "&&="
    model.LogicalOrAssign => "||="
    model.NullishAssign => "??="
  }
}

pure number_text(raw: Str) -> Result[Str, Failure] {
  let bigint = raw.ends_with("n")
  let prefixed = raw.byte_len() > 1 and raw.byte_at(0) == 48 and (raw.byte_at(1) ?? -1) in [66, 79, 88, 98, 111, 120]
  if bigint and prefixed { return if "_" in raw or (raw.byte_at(1) ?? -1) not in [88, 120] { Err(Unsupported) } else { Ok(raw.lower()) } }
  return Ok(raw) unless bigint and "_" in raw
  let digits = raw.byte_slice(0, raw.byte_len() - 1)
  return Err(Unsupported) unless rx"^[0-9_]+$".matches(digits)
  Ok(digits.replace("_", with: "") + "n")
}

pure binary_level(operator: model.BinaryOperator) -> Int {
  match operator {
    model.NullishCoalescing => 4
    model.LogicalOr => 4
    model.LogicalAnd => 5
    model.BitwiseOr => 6
    model.BitwiseXor => 7
    model.BitwiseAnd => 8
    model.LooseEqual => 9
    model.NotEqual => 9
    model.StrictEqual => 9
    model.StrictNotEqual => 9
    model.Less => 10
    model.Greater => 10
    model.LessEqual => 10
    model.GreaterEqual => 10
    model.InstanceOf => 10
    model.InOperator => 10
    model.ShiftLeft => 11
    model.ShiftRight => 11
    model.UnsignedShiftRight => 11
    model.Add => 12
    model.Subtract => 12
    model.Multiply => 13
    model.Divide => 13
    model.Remainder => 13
    model.Exponent => 14
  }
}

pure value_level(value: model.ValueExpression) -> Int {
  if let .Binary(_, operator, _) = value { return binary_level(operator) }
  if let .AsExpression(inner, _) = value { return value_level(inner) }
  if let .NonNull(inner) = value { return value_level(inner) }
  return 0 when value is .Sequence(_, _)
  return 1 when value is .Assignment(_, _, _) or value is .YieldValue(_, _)
  if let .FunctionExpression(function) = value { return if function.form == .ArrowForm { 1 } else { 20 } }
  return 2 when value is .Ternary(_, _, _)
  return 15 when value is .Negate(_) or value is .TypeOfValue(_) or value is .AwaitValue(_) or value is .Unary(_, _) or value is .PrefixUpdate(_, _) or value is .DeleteValue(_)
  return 16 when value is .Update(_, _)
  if let .Construct(_, arguments) = value { return if arguments == null { 17 } else { 18 } }
  return 18 when value is .Apply(_, _) or value is .Indexed(_, _) or value is .PropertyAccess(_, _) or value is .OptionalAccess(_, _) or value is .OptionalIndex(_, _) or value is .OptionalCall(_, _) or value is .TaggedTemplate(_, _, _) or value is .ImportCall(_)
  20
}

pure peeled(value: model.ValueExpression) -> model.ValueExpression {
  if let .ParenthesizedValue(inner) = value { return peeled(inner) }
  value
}

pure erased(value: model.ValueExpression) -> model.ValueExpression {
  if let .AsExpression(inner, _) = value {
    let core = peeled(inner)
    return erased(if core is .AsExpression(_, _) { core } else { inner })
  }
  value
}

pure assertion_inner(value: model.ValueExpression) -> model.ValueExpression? {
  if let .ParenthesizedValue(inner) = value {
    let core = peeled(inner)
    return erased(core) when core is .AsExpression(_, _)
  }
  null
}

pure kept_parentheses(core: model.ValueExpression) -> Bool {
  return true when value_level(core) <= 2 or core is .FunctionExpression(_)
  if let .Binary(_, operator, _) = core { return operator == .LogicalOr or operator == .LogicalAnd or operator == .NullishCoalescing }
  false
}

pure child_code(value: model.ValueExpression, need: Int, chain: Bool = false) -> Result[Str, Failure] {
  if let .NonNull(inner) = value { return child_code(inner, need, chain) }
  if let core = assertion_inner(value) {
    return Err(Unsupported) when core is .FunctionExpression(_) or core is .ClassExpression(_, _)
    let code = expression_code(core)?
    return Ok(if kept_parentheses(core) or value_level(core) < need or (need >= 18 and !chain and optional_chain(core)) { "(" + code + ")" } else { code })
  }
  expression_code(value)
}

pure operand_code(value: model.ValueExpression, operator: model.BinaryOperator, left_side: Bool) -> Result[Str, Failure] {
  if let .NonNull(inner) = value { return operand_code(inner, operator, left_side) }
  if let core = assertion_inner(value) {
    return Err(Unsupported) when core is .FunctionExpression(_) or core is .ClassExpression(_, _)
    let code = expression_code(core)?
    return Ok("(" + code + ")") when kept_parentheses(core)
    let own = binary_level(operator)
    let inner = value_level(core)
    return Ok("(" + code + ")") when inner < own
    return Ok("(" + code + ")") when left_side and operator == .Exponent and inner <= 15
    return Ok(code) when inner > own
    return Ok(code) when left_side
    if let .Binary(_, inner_operator, _) = core {
      return Ok(code) when operator == inner_operator and (operator == .Multiply or operator == .Exponent)
    }
    return Ok(if operator == .Exponent { code } else { "(" + code + ")" })
  }
  if left_side and operator == .Exponent and erased(value) is .PrefixUpdate(_, _) { return Ok("(" + expression_code(value)? + ")") }
  expression_code(value)
}

pure template_code(head: model.TemplateText, spans: List[model.TemplateValueSpan]) -> Result[Str, Failure] {
  let parts = collect {
    for span in spans { yield expression_code(span.value)? + line_feeds(span.literal.raw) }
  }
  Ok(line_feeds(head.raw) + parts.join(""))
}

pure method_prefix(function: model.FunctionValue) -> Str {
  (if function.asynchronous { "async " } else { "" }) + (if function.generator { "*" } else { "" })
}

pure expression_code(value: model.ValueExpression) -> Result[Str, Failure] {
  if let .ReadName(name) = value { return Ok(name) }
  if let .AsExpression(inner, _) = value { return expression_code(inner) }
  if let .Negate(input) = value { return Ok("!" + child_code(input, 15)?) }
  if let .TypeOfValue(input) = value { return Ok("typeof " + child_code(input, 15)?) }
  if let .AwaitValue(input) = value { return Ok("await " + child_code(input, 15)?) }
  if let .RegularExpression(text) = value { return Ok(text) }
  if let .Unary(operator, input) = value {
    let token = match operator {
      model.Plus => "+"
      model.Minus => "-"
      model.BitwiseNot => "~"
      model.VoidOperator => "void "
    }
    let operand = child_code(input, 15)?
    return Err(Unsupported) when operand.starts_with(token) and token in ["+", "-"] and assertion_inner(input) != null
    return Ok(token + (if operand.starts_with(token) and token in ["+", "-"] { " " } else { "" }) + operand)
  }
  if let .Sequence(left, right) = value { return Ok(expression_code(left)? + ", " + expression_code(right)?) }
  if let .PrefixUpdate(operator, input) = value {
    let token = if operator == .Increment { "++" } else { "--" }
    return Ok(token + child_code(input, 18)?)
  }
  if let .Scalar(literal) = value {
    let code = match literal {
      model.StringLiteral(raw) => raw
      model.NumberLiteral(raw) => number_text(raw)?
      model.BooleanLiteral(flag) => f"{flag}"
      model.NullLiteral => "null"
    }
    return Ok(code)
  }
  if let .PropertyAccess(receiver, member) = value {
    let target = child_code(receiver, 18)?
    return Ok((if decimal_integer(target) { target + "." } else { target }) + "." + member)
  }
  if let .ParenthesizedValue(inner) = value {
    return child_code(value, 0) when assertion_inner(value) != null
    return Ok("(" + expression_code(inner)? + ")")
  }
  if let .Binary(left, operator, right) = value {
    return Ok(operand_code(left, operator, true)? + f" {binary_token(operator)} " + operand_code(right, operator, false)?)
  }
  if let .NonNull(inner) = value { return expression_code(inner) }
  if let .DeleteValue(inner) = value { return Ok("delete " + child_code(inner, 15)?) }
  if let .Update(inner, operator) = value { return Ok(child_code(inner, 18)? + (if operator == .Increment { "++" } else { "--" })) }
  return Ok("new.target") when value == .NewTarget
  if let .Assignment(target, operator, right) = value {
    return Ok(child_code(target, 18)? + f" {assignment_token(operator)} " + expression_code(right)?)
  }
  if let .Ternary(test, consequent, alternate) = value {
    return Ok(expression_code(test)? + " ? " + expression_code(consequent)? + " : " + expression_code(alternate)?)
  }
  if let .TemplateValue(head, spans) = value { return template_code(head, spans) }
  if let .TaggedTemplate(tag, head, spans) = value { return Ok(child_code(tag, 18)? + " " + template_code(head, spans)?) }
  return Ok("") when value == .Omitted
  return Ok("import.meta") when value == .ImportMeta
  if let .PrivateName(name) = value { return Ok(name) }
  if let .ImportCall(arguments) = value { return Ok("import(" + [expression_code(arg)? for arg in arguments].join(", ") + ")") }
  if let .YieldValue(operand, delegated) = value {
    guard let inner = operand else { return Ok("yield") }
    return Ok((if delegated { "yield* " } else { "yield " }) + expression_code(inner)?)
  }
  if let .ArrayLiteral(items, layout) = value { return Ok("[" + [expression_code(item)? for item in items].join(", ") + (if layout.trailing { "," } else { "" }) + "]") }
  if let .FunctionExpression(function) = value { return function_code_value(function) }
  if let .ClassExpression(name, declaration) = value { return class_code(name, declaration) }
  if let .ObjectLiteral(elements, layout) = value {
    return Ok("{}") when elements.is_empty()
    let properties = collect {
      for element in elements {
        let nested = element.initializer
        if nested == null {
          yield if let fallback = element.fallback { element.name + " = " + expression_code(fallback)? } else { element.name }
        } else if element.name == "" and element.computed == null {
          yield expression_code(nested)?
        } else {
          var label = element.name
          if let key = element.computed { label = "[" + expression_code(key)? + "]" }
          if let .FunctionExpression(function) = nested {
            if function.form == .MethodForm {
              yield method_prefix(function) + label + method_tail(function)?
              continue
            }
            if function.form == .GetterForm or function.form == .SetterForm {
              yield (if function.form == .GetterForm { "get " } else { "set " }) + label + method_tail(function)?
              continue
            }
          }
          yield label + ": " + expression_code(nested)?
        }
      }
    }
    return Ok("{ " + properties.join(", ") + (if layout.trailing { "," } else { "" }) + " }")
  }
  if let .Construct(callee, arguments) = value {
    var target = expression_code(callee)?
    if let core = assertion_inner(callee) {
      return Err(Unsupported) when core is .Scalar(_)
      target = expression_code(core)?
      if new_needs_parentheses(core) or kept_parentheses(core) or optional_chain(core) or value_level(core) < 18 { target = "(" + target + ")" }
    } else if new_needs_parentheses(callee) { target = "(" + target + ")" }
    guard let list = arguments else { return Ok("new " + target) }
    return Ok("new " + target + "(" + [expression_code(arg)? for arg in list].join(", ") + ")")
  }
  if let .Indexed(receiver, index) = value { return Ok(child_code(receiver, 18)? + "[" + expression_code(index)? + "]") }
  if let .Apply(callee, arguments) = value {
    return Ok(child_code(callee, 18)? + "(" + [expression_code(arg)? for arg in arguments].join(", ") + ")")
  }
  if let .OptionalAccess(receiver, member) = value { return Ok(child_code(receiver, 18, chain: true)? + "?." + member) }
  if let .OptionalIndex(receiver, index) = value { return Ok(child_code(receiver, 18, chain: true)? + "?.[" + expression_code(index)? + "]") }
  if let .OptionalCall(callee, arguments) = value {
    return Ok(child_code(callee, 18, chain: true)? + "?.(" + [expression_code(arg)? for arg in arguments].join(", ") + ")")
  }
  if let .SpreadValue(inner) = value { return Ok("..." + expression_code(inner)?) }
  Err(Unsupported)
}

pure pattern_code(pattern: model.Pattern) -> Result[Str, Failure] {
  if let .NamePattern(name) = pattern { return Ok(name) }
  if let .ObjectPattern(properties, rest, trailing) = pattern {
    let parts = collect {
      for property in properties {
        var text = property.key
        if let key = property.computed { text = "[" + expression_code(key)? + "]" }
        if property.renamed or property.target != .NamePattern(text) { text += ": " + pattern_code(property.target)? }
        if let fallback = property.fallback { text += " = " + expression_code(fallback)? }
        yield text
      }
      if let tail = rest { yield "..." + pattern_code(tail)? }
    }
    return Ok("{}") when parts.is_empty()
    return Ok("{ " + parts.join(", ") + (if trailing { "," } else { "" }) + " }")
  }
  if let .ArrayPattern(elements, rest, trailing) = pattern {
    let parts = collect {
      for element in elements {
        var text = ""
        if let target = element.target { text = pattern_code(target)? }
        if let fallback = element.fallback { text += " = " + expression_code(fallback)? }
        yield text
      }
      if let tail = rest { yield "..." + pattern_code(tail)? }
    }
    return Ok("[" + parts.join(", ") + (if trailing { "," } else { "" }) + "]")
  }
  Err(Unsupported)
}

pure binding_parameter_code(inputs: List[model.ParameterBinding]) -> Result[Str, Failure] {
  let parameters = collect {
    for input in inputs {
      continue when input.kind == .ThisParameter
      var text = pattern_code(input.target)?
      if input.kind == .RestParameter { text = "..." + text }
      if let fallback = input.fallback { text += " = " + expression_code(fallback)? }
      yield text
    }
  }
  Ok(parameters.join(", "))
}

pure function_code_value(function: model.FunctionValue) -> Result[Str, Failure] {
  return Err(Unsupported) when function.form == .GetterForm or function.form == .SetterForm
  let parameters = binding_parameter_code(function.parameters)?
  let prefix = if function.asynchronous { "async " } else { "" }
  if function.form == .ArrowForm {
    let body = match function.body {
      model.Concise(value) => concise_code(value)?
      model.ArrowBlock(suite) => block_code(suite)?
    }
    return Ok(prefix + (if function.bare_parameter { parameters } else { f"({parameters})" }) + " => " + body)
  }
  if let .ArrowBlock(suite) = function.body {
    let block = block_code(suite)?
    return Ok(prefix + f"{function.name}({parameters}) " + block) when function.form == .MethodForm
    let keyword = if function.generator { "function*" } else { "function" }
    let head = if function.name == "" { keyword } else { f"{keyword} {function.name}" }
    return Ok(prefix + head + f"({parameters}) " + block)
  }
  Err(Unsupported)
}

pure method_tail(function: model.FunctionValue) -> Result[Str, Failure] {
  let parameters = binding_parameter_code(function.parameters)?
  if let .ArrowBlock(suite) = function.body { return Ok(f"({parameters}) " + block_code(suite)?) }
  Err(Unsupported)
}

pure decorator_code(decorators: List[model.ValueExpression]) -> Result[Str, Failure] {
  var code = ""
  for decorator in decorators { code += "@" + expression_code(decorator)? + " " }
  Ok(code)
}

pure element_code(element: model.ClassElement) -> Result[Str, Failure] {
  var label = ""
  if let .WrittenName(text) = element.name {
    label = text
  } else if let .ComputedName(key) = element.name {
    label = "[" + expression_code(key)? + "]"
  }
  let prefix = decorator_code(element.decorators)? + (if element.static { "static " } else { "" })
  return Ok("; ") when element.kind == .EmptyMember
  if let .StaticBlock(suite) = element.kind { return Ok("static " + block_code(suite)? + " ") }
  if let .AccessorField(initial) = element.kind {
    let head = prefix + "accessor " + label
    if let value = initial { return Ok(head + " = " + expression_code(value)? + "; ") }
    return Ok(head + "; ")
  }
  if let .InitializedField(initial) = element.kind {
    if let value = initial { return Ok(prefix + label + " = " + expression_code(value)? + "; ") }
    return Ok(prefix + label + "; ")
  }
  if let .InstanceMethod(function) = element.kind { return Ok(prefix + method_prefix(function) + label + method_tail(function)? + " ") }
  if let .GetAccessor(function) = element.kind { return Ok(prefix + "get " + label + method_tail(function)? + " ") }
  if let .SetAccessor(function) = element.kind { return Ok(prefix + "set " + label + method_tail(function)? + " ") }
  if let .ConstructorBody(function) = element.kind { return Ok("constructor" + method_tail(function)? + " ") }
  Err(Unsupported)
}

pure class_code(name: Str, declaration: model.ClassImplementation) -> Result[Str, Failure] {
  var code = decorator_code(declaration.decorators)? + (if declaration.default_export { "export default class" } else if declaration.exported { "export class" } else { "class" })
  let members_decorated = ![element for element in declaration.elements if !element.decorators.is_empty()].is_empty()
  if name != "" {
    code += " " + name
  } else if declaration.default_export and declaration.decorators.is_empty() and members_decorated {
    code += " default_1"
  }
  if let base = declaration.base { code += " extends " + expression_code(base)? }
  code += " { "
  for element in declaration.elements { code += element_code(element)? }
  Ok(code + "}")
}

pure block_code(suite: model.Suite) -> Result[Str, Failure] {
  let code = statements_code(suite.statements)?
  return Ok(if code == "" { ";" } else if code.ends_with(" ") { code.byte_slice(0, code.byte_len() - 1) } else { code }) when suite.bare
  Ok("{ " + code + "}")
}

pure enum_code(name: Str, members: List[model.EnumMember]) -> Str {
  var code = f"(function ({name}) " + "{ "
  for member in members {
    code += if member.numeric { f"{name}[{name}[{member.key}] = {member.value}] = {member.key}; " } else { f"{name}[{member.key}] = {member.value}; " }
  }
  code + "})" + f"({name} || ({name} = " + "{}));"
}

pure statements_code(body: List[model.FunctionStatement]) -> Result[Str, Failure] {
  var code = ""
  for statement in body {
    continue when statement is .LocalType(_, _) or statement is .LocalInterface(_, _) or statement is .OverloadSignature(_)
    if let .EnumDeclaration(name, members, constant) = statement {
      return Err(Unsupported) when constant
      code += f"let {name}; " + enum_code(name, members) + " "
      continue
    }
    if statement == .Debugger {
      code += "debugger; "
      continue
    }
    if let .Declaration(binding, declarators) = statement {
      code += declaration_code(binding, declarators)? + "; "
      continue
    }
    if let .While(condition, contents) = statement {
      code += "while (" + expression_code(condition)? + ") " + block_code(contents)? + " "
      continue
    }
    if let .DoWhile(contents, condition) = statement {
      code += "do " + block_code(contents)? + " while (" + expression_code(condition)? + "); "
      continue
    }
    if let .ForLoop(init, condition, update, contents) = statement {
      var head = ""
      if let clause = init {
        if let .InitDeclaration(binding, declarators) = clause {
          head = declaration_code(binding, declarators)?
        } else if let .InitExpression(value) = clause {
          head = expression_code(value)?
        }
      }
      head += "; "
      if let test = condition { head += expression_code(test)? }
      head += "; "
      if let step = update { head += expression_code(step)? }
      code += f"for ({head}) " + block_code(contents)? + " "
      continue
    }
    if let .ForEach(kind, target, source, contents) = statement {
      var head = ""
      if let .Declared(binding, pattern) = target {
        head = variable_keyword(binding) + " " + pattern_code(pattern)?
      } else if let .Existing(value) = target {
        head = expression_code(value)?
      }
      let word = if kind == .IterateKeys { "in" } else { "of" }
      let awaiting = if kind == .AwaitValues { "await " } else { "" }
      code += f"for {awaiting}({head} {word} " + expression_code(source)? + ") " + block_code(contents)? + " "
      continue
    }
    if statement == .Break {
      code += "break; "
      continue
    }
    if statement == .Continue {
      code += "continue; "
      continue
    }
    if let .LocalFunction(function) = statement {
      code += function_code_value(function)? + " "
      continue
    }
    if let .LocalClass(name, declaration) = statement {
      code += class_code(name, declaration)? + " "
      continue
    }
    if let .IfElse(condition, consequent, alternative) = statement {
      code += "if (" + expression_code(condition)? + ") " + block_code(consequent)? + " else " + block_code(alternative)? + " "
      continue
    }
    if let .Try(attempt, handler, cleanup) = statement {
      code += "try " + block_code(attempt)? + " "
      if let clause = handler {
        if let binding = clause.binding { code += "catch (" + pattern_code(binding)? + ") " } else { code += "catch " }
        code += block_code(clause.body)? + " "
      }
      if let final = cleanup { code += "finally " + block_code(final)? + " " }
      continue
    }
    if statement == .ReturnVoid {
      code += "return; "
      continue
    }
    if statement == .EmptyStatement {
      code += "; "
      continue
    }
    if let .Reassign(target, right) = statement {
      code += f"{target} = " + expression_code(right)? + "; "
      continue
    }
    if let .Conditional(condition, nested) = statement {
      code += "if (" + expression_code(condition)? + ") " + block_code(nested)? + " "
    } else if let .ReturnValue(value) = statement {
      code += "return " + expression_code(value)? + "; "
    } else if let .ThrowValue(value) = statement {
      code += "throw " + expression_code(value)? + "; "
    } else if let .Evaluate(value) = statement {
      let text = expression_code(value)?
      code += (if text.starts_with("{") or text.starts_with("function(") or text.starts_with("function*") or text.starts_with("function ") or text.starts_with("class ") { "(" + text + ")" } else { text }) + "; "
    } else if let .Switch(subject, contents) = statement {
      code += "switch (" + expression_code(subject)? + ") " + block_code(model.inline(contents))? + " "
    } else if let .Case(test) = statement {
      code += "case " + expression_code(test)? + ": "
    } else if statement == .DefaultCase {
      code += "default: "
    } else if let .NestedBlock(contents) = statement {
      code += block_code(contents)? + " "
    } else if let .BreakTo(label) = statement {
      code += f"break {label}; "
    } else if let .ContinueTo(label) = statement {
      code += f"continue {label}; "
    } else if let .Labeled(label, labeled) = statement {
      code += f"{label}: " + (if statements_code(labeled)? == "" { "; " } else { statements_code(labeled)? })
    } else {
      return Err(Unsupported)
    }
  }
  Ok(code)
}

pure parameter_code(inputs: List[model.Parameter]) -> Str {
  let parameters = collect {
    for parameter in inputs {
      continue when parameter.kind == .ThisParameter
      yield if parameter.kind == .RestParameter { "..." + parameter.name } else { parameter.name }
    }
  }
  parameters.join(", ")
}

pure function_code(name: Str, signature: model.Signature, body: model.FunctionBody) -> Result[Str, Failure] {
  var code = f"export function {name}(" + parameter_code(signature.parameters) + ") { "
  for action in body.actions {
    if let local = action.binding { code += f"const {local} = " }
    code += expression_code(action.call)? + "; "
  }
  Ok(code + f"return {body.returned}; " + "}")
}

## Emit a setter after the caller has resolved its target and parameter names.
export pure setter_code(name: Str, setter: model.Setter) -> Str {
  let parameter = setter.parameter?.name ?? ""
  f"function {name}({parameter}) " + "{ " + f"{setter.target} {assignment_token(setter.operation)} {setter.value};" + " }"
}

## Emit a direct call with zero or one integer argument.
export pure invocation(name: Str, argument: Int?) -> Str {
  return f"{name}();" when argument == null
  f"{name}({argument});"
}

pure line_feeds(raw: Str) -> Str {
  raw.replace("\r\n", with: "\n").replace("\r", with: "\n")
}

pure line_breaks(code: Str) -> Int {
  code.split("\n").len() + code.split("\u{2028}").len() + code.split("\u{2029}").len() - 3
}

## A file is a module when it has an import or an export statement or is an .mts file, and otherwise a script.
export pure has_module_syntax(file: model.Parsed) -> Bool {
  file.source.name.ends_with(".mts") or model.has_module_syntax(file.source.text, file.statements)
}

pure leads_with_strict(statements: List[model.Statement]) -> Result[Bool, Failure] {
  guard let first = statements.get(0) else { return Ok(false) }
  if let .ModuleStatement(_, inner) = first.kind {
    if let .Evaluate(value) = inner {
      if let .Scalar(literal) = value {
        if let .StringLiteral(text) = literal {
          return Err(Unsupported) when "\\" in text
          return Ok(text in ["\"use strict\"", "'use strict'"])
        }
      }
    }
  }
  Ok(false)
}

pure type_names(statements: List[model.Statement]) -> List[Str] {
  collect {
    for stmt in statements {
      let kind = stmt.kind
      if kind is .Interface(_) or kind is .Generic(_) or kind is .TemplateInterface(_) or kind is .GenericInterface(_) or kind is .AmbientInterface(_) or kind is .TypeAlias(_) or kind == .TypeOnly(.NamedImport) {
        yield stmt.name
      }
    }
  }
}

pure erased_export(stmt: model.Statement, locals: List[Str], types: List[Str], imports: Map[Bool]) -> Bool {
  return !(imports.get("export " + stmt.name) ?? true) when stmt.kind == .Reexport
  var local = ""
  if let .ExportDefault(expression) = stmt.kind {
    if let .ReadName(name) = expression { local = name }
  } else if stmt.kind == .LocalExport {
    local = stmt.value
  }
  return false when local == "" or local in locals
  local in types or !(imports.get(local) ?? true)
}

pure clause_kind(kind: model.Kind) -> Bool {
  kind is .Import(_) or kind == .DefaultImport or kind == .NamespaceImport or kind == .Reexport or kind == .LocalExport or kind == .ExportAll or kind is .TypeOnly(_)
}

pure binding_text(stmt: model.Statement) -> Str {
  if stmt.value != "" and (stmt.value != stmt.name or stmt.kind is .Import(_)) { f"{stmt.value} as {stmt.name}" } else { stmt.name }
}

pure named_list(names: List[Str], trailing: Bool) -> Str {
  "{ " + names.join(", ") + (if trailing { "," } else { "" }) + " }"
}

pure group_end(statements: List[model.Statement], start: Int) -> Int {
  var next = start
  while next < statements.len() and statements[next].span == statements[start].span and clause_kind(statements[next].kind) { next += 1 }
  next
}

pure local_specifier(specifier: Str) -> Bool {
  specifier.starts_with("./") or specifier.starts_with("../")
}

pure clause_code(members: List[model.Statement], linked: Bool, uses: Uses, locals: List[Str], types: List[Str], imports: Map[Bool], hoist: Hoist, slots: Slots) -> Result[Str, Failure] {
  let real = [stmt for stmt in members if !(stmt.kind is .TypeOnly(_))]
  return Ok("") when real.is_empty()
  let head = real[0]
  let quote = if head.single_quoted { "'" } else { "\"" }
  let outer = head.specifier in slots.outside
  return Err(Unsupported) when slots.rewrite and !outer and tsx_specifier(head.specifier)
  let written = if outer { slots.outside[head.specifier] } else { emitted_specifier(head.specifier, head.attributes, slots.rewrite) }
  let target = " from " + quote + written + quote + head.attributes + ";"
  if hoist != .Whole {
    return Ok("") when head.kind == .LocalExport
    if local_specifier(head.specifier) and !outer {
      return Err(Unsupported) when head.attributes != ""
      return Ok("")
    }
    return Err(Unsupported) when (hoist == .Member or outer) and (head.kind == .ExportAll or head.kind == .Reexport)
  }
  if head.kind == .ExportAll {
    return Err(Unsupported) when linked
    return Ok("export " + (if head.name == "" { "*" } else { f"* as {head.name}" }) + target)
  }
  if head.kind == .Reexport or head.kind == .LocalExport {
    let live = [stmt for stmt in real if !erased_export(stmt, locals, types, imports)]
    return Err(Unsupported) when linked and !live.is_empty()
    for stmt in live {
      return Err(Unsupported) when stmt.kind == .Reexport and "export " + stmt.name not in imports
      return Err(Unsupported) when stmt.kind == .LocalExport and stmt.value not in locals and !(imports.get(stmt.value) ?? false)
    }
    return Ok("") when live.is_empty()
    return Ok("export " + named_list([binding_text(stmt) for stmt in live], head.trailing) + (if head.kind == .Reexport { target } else { ";" }))
  }
  if linked {
    return Err(Unsupported) when [stmt for stmt in real if !(stmt.kind is .Import(_))] != []
    return Ok("")
  }
  let live = [stmt for stmt in real if (!uses.complete or stmt.name in uses.names) and (imports.get(stmt.name) ?? true)]
  return Err(Unsupported) when [stmt for stmt in live if stmt.name in locals or f"inlined {stmt.name}" in imports] != []
  let names = [binding_text(stmt) for stmt in live if stmt.kind is .Import(_)]
  let namespaces = [stmt.name for stmt in live if stmt.kind == .NamespaceImport]
  let parts = collect {
    for stmt in live {
      yield stmt.name when stmt.kind == .DefaultImport
    }
    for name in namespaces { yield f"* as {name}" }
    yield named_list(names, head.trailing) when namespaces.is_empty() and !names.is_empty()
  }
  return Ok("") when parts.is_empty()
  Ok("import " + parts.join(", ") + target)
}

## Emit one mapping segment per generated line: a statement starts at its source position and each line break inside it, as in a template, maps to the start of the next source line. Linked modules omit their import/export syntax. The imports map holds what the project proves about an imported name or, as "export " and the exported name, a re-export from another module: a value (true) is kept and a type (false) is dropped with its import. A name without a proof still fails a re-export of an import closed. A key of "inlined " and a name marks an imported const enum, whose uses tsc replaces with values.
export pure emit(file: model.Parsed, linked: Bool, imports: Map[Bool] = {}, rewrite: Bool = false) -> Result[Output, Failure] {
  let emitted = emit_lines(file, linked, imports, .Whole, Slots("", {}, rewrite))?
  Ok(Output(code: emitted.lines.join("\n"), mappings: emitted.segments.join(";")))
}

## Whether a default export expression is an anonymous function, arrow or class, which takes the name default and would take another from a binding.
export pure anonymous_definition(expression: model.ValueExpression) -> Bool {
  return true when expression is .FunctionExpression(_) or expression is .ClassExpression(_, _)
  if let .ParenthesizedValue(inner) = expression { return anonymous_definition(inner) }
  if let .AsExpression(inner, _) = expression { return anonymous_definition(inner) }
  if let .NonNull(inner) = expression { return anonymous_definition(inner) }
  false
}

## The statements of a module for a bundle, in source order: an import of a package or of a file in slots.outside stays a line of its own, and an export of the entry stays as written. In another module a default export is named, or its expression is bound to slots.default_name, and an import of a name that the bundle binds is dropped.
export pure emit_hoisted(file: model.Parsed, imports: Map[Bool], entry: Bool, slots: Slots) -> Result[List[Str], Failure] {
  Ok(emit_lines(file, false, imports, if entry { .Entry } else { .Member }, slots)?.lines)
}

pure emit_lines(file: model.Parsed, linked: Bool, imports: Map[Bool], hoist: Hoist, slots: Slots) -> Result[Lines, Failure] {
  var lines = []
  var segments = []
  var previous = locations.origin
  var mapped_line = 0
  var mapped_column = 0
  return Err(ParseErrors) when ! file.diagnostics.is_empty()
  return Err(Unsupported) when file.escaped_names and !model.declaration_file(file.source.name)
  return Err(Unsupported) when [stmt for stmt in file.statements if stmt.kind == .AmbientGlobal] != [] and !has_module_syntax(file)
  var overload = null
  var module_seen = false
  let locals = value_names(file.statements)
  let shadowed = [stmt.name for stmt in file.statements if model.ambient_declaration(stmt.kind)]
  let imported = [stmt.name for stmt in file.statements if stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport]
  let types = [name for name in type_names(file.statements) if name not in shadowed and name not in imported]
  let live = [stmt for stmt in file.statements if !erased_export(stmt, locals, types, imports)]
  let uses = function_references(live, linked)?
  return Err(Unsupported) when linked and uses.decided
  return Err(Unsupported) when "import.meta" in uses.names and !has_module_syntax(file)
  return Err(Unsupported) when hoist != .Whole and file.source.text.starts_with("#!")
  if !linked and !model.declaration_file(file.source.name) {
    if file.source.text.starts_with("#!") {
      lines += [file.source.text.split("\n")[0].replace("\r", with: "")]
      segments += ["AAAA"]
    }
    let script = !has_module_syntax(file)
    return Err(Unsupported) when !script and file.source.name.ends_with(".cts")
    return Err(Unsupported) when script and "await" in file.source.text
    let leads = leads_with_strict(file.statements)?
    if script and !leads and hoist == .Whole {
      lines += ["\"use strict\";"]
      segments += ["AAAA"]
    }
  }
  var consumed = 0
  for position in range(file.statements.len()) {
    continue when position < consumed
    let stmt = file.statements[position]
    if overload != null {
      if let .ModuleStatement(_, inner) = stmt.kind {
        return Err(Unsupported) when stmt.name != overload or !(inner is .LocalFunction(_))
        overload = null
      } else {
        return Err(Unsupported) when stmt.name != overload or !(stmt.kind is .Overload(_) or stmt.kind is .Implementation(_))
      }
    }
    if stmt.kind is .Overload(_) {
      overload = stmt.name
      continue
    }
    if let .Implementation(implementation) = stmt.kind {
      return Err(Unsupported) when overload != null and implementation.default_export
      overload = null
    }
    let members = if clause_kind(stmt.kind) { file.statements[position..group_end(file.statements, position)] } else { [] }
    consumed = position + members.len()
    if !clause_kind(stmt.kind) {
      continue when stmt.kind is .TemplateInterface(_) or erased_export(stmt, locals, types, imports)
    }
    continue when stmt.kind is .Declare(_)
    continue when stmt.kind is .Generic(_) or stmt.kind is .Interface(_)
    continue when stmt.kind is .AmbientInterface(_) and !model.declaration_file(file.source.name)
    continue when stmt.kind is .Ambient(_) or stmt.kind is .AmbientVariable(_, _) or stmt.kind == .AmbientGlobal or (stmt.kind is .AmbientNamespace(_) and !model.declaration_file(file.source.name))
    continue when stmt.kind is .TypeAlias(_) and !model.declaration_file(file.source.name)
    let {name, value, specifier: spec, ..} = stmt
    var code = ""
    if clause_kind(stmt.kind) {
      code = clause_code(members, linked, uses, locals, types, imports, hoist, slots)?
      continue when code == ""
    } else if stmt.kind == .Identity {
      var prefix = "export "
      if linked { prefix = "" }
      code = f"{prefix}function {name}({value}) " + "{ return " + value + "; }"
    } else if let .ArrowLet(arrow) = stmt.kind {
      code = arrow_code(name, arrow)?
    } else if let .Implementation(implementation) = stmt.kind {
      let prefix = if implementation.default_export { "export default " } else { "export " }
      code = prefix + f"function {name}(" + parameter_code(implementation.parameters) + ") " + block_code(implementation.body)?
    } else if let .ClassDeclared(declaration) = stmt.kind {
      code = class_code(name, declaration)?
    } else if let .ModuleStatement(exported, statement) = stmt.kind {
      return Err(Unsupported) when linked
      continue when statement is .OverloadSignature(_)
      let prefix = if exported { "export " } else { "" }
      if let .EnumDeclaration(_, enumerated, constant) = statement {
        if constant {
          return Err(Unsupported) when !uses.complete or name in uses.names or !has_module_syntax(file)
          continue
        }
        code = prefix + f"var {name}; " + enum_code(name, enumerated)
      } else {
        let body = statements_code([statement])?
        code = prefix + (if body.ends_with(" ") { body.byte_slice(0, body.byte_len() - 1) } else { body })
      }
    } else if let .DefaultFunction(function) = stmt.kind {
      return Err(Unsupported) when linked
      code = "export default " + function_code_value(function)?
    } else if let .ExportDefault(expression) = stmt.kind {
      return Err(Unsupported) when linked
      if let .ReadName(local) = expression { return Err(Unsupported) when local not in locals and !(imports.get(local) ?? false) }
      if hoist == .Member {
        continue when expression is .ReadName(_) and slots.default_name == ""
        return Err(Unsupported) when slots.default_name == "" or anonymous_definition(expression)
        code = f"const {slots.default_name} = " + expression_code(expression)? + ";"
      } else {
        code = "export default " + expression_code(expression)? + ";"
      }
    } else if let .ExportFunction(signature, body) = stmt.kind {
      code = function_code(name, signature, body)?
    } else if let .ExportLet(number) = stmt.kind {
      return Err(Unsupported) when linked or name in ["eval", "arguments"]
      code = f"export let {name} = {number};"
    } else if let .ExportSetter(setter) = stmt.kind {
      return Err(Unsupported) when linked
      code = "export " + setter_code(name, setter)
    } else if let .Invoke(argument) = stmt.kind {
      return Err(Unsupported) when linked or model.declaration_file(file.source.name)
      code = invocation(name, argument)
    } else if let .ExportProcedure(statements) = stmt.kind {
      return Err(Unsupported) when linked
      code = f"export function {name}() " + procedure_body(statements)
    } else if stmt.kind is .ExportInteger(_) or stmt.kind is .ExportString(_) {
      return Err(Unsupported) when linked
      code = f"export const {name} = {value};"
    } else if let .ExportConstruction(path, _) = stmt.kind {
      return Err(Unsupported) when linked
      code = f"export let {name} = new " + path.join(".") + "();"
    } else if let .ExportMemberCall(path, literals) = stmt.kind {
      return Err(Unsupported) when linked
      code = f"export const {name} = " + path.join(".") + "(" + literals.join(", ") + ");"
    } else if stmt.kind == .ModuleMarker {
      return Err(Unsupported) when linked
      continue
    } else if stmt.kind == .SideEffectImport {
      return Err(Unsupported) when linked
      if hoist != .Whole and local_specifier(spec) and spec not in slots.outside {
        return Err(Unsupported) when stmt.attributes != ""
        continue
      }
      return Err(Unsupported) when slots.rewrite and spec not in slots.outside and tsx_specifier(spec)
      let quote = if stmt.single_quoted { "'" } else { "\"" }
      code = "import " + quote + (if spec in slots.outside { slots.outside[spec] } else if slots.rewrite { source_extension_rewritten(spec) } else { spec }) + quote + stmt.attributes + ";"
    } else if stmt.kind is .Constant(_) {
      let expression = if spec == "" { value } else { f"{spec}({value})" }
      code = f"const {name} = {expression};"
    } else if let .PrintInteger(number) = stmt.kind {
      code = f"print({number});"
    } else if stmt.kind == .Print {
      code = f"print({name});"
    } else {
      return Err(Unsupported)
    }

    if let .ClassDeclared(declaration) = stmt.kind {
      return Err(Unsupported) when hoist != .Whole and !declaration.decorators.is_empty()
    }
    if hoist == .Member and !clause_kind(stmt.kind) {
      if code.starts_with("export default ") {
        return Err(Unsupported) when stmt.name == ""
        code = code.byte_slice(15, code.byte_len() - 15)
      } else if code.starts_with("export ") {
        code = code.byte_slice(7, code.byte_len() - 7)
      }
    }
    guard let point = locations.locate(file.source.text, stmt.span, previous) else { return Err(InvalidSpan) }
    lines += [code]
    if code.starts_with("import ") or code.starts_with("export ") { module_seen = true }
    if let .ClassDeclared(declaration) = stmt.kind {
      if declaration.exported { module_seen = true }
    }
    segments += ["AA" + vlq(point.line - mapped_line) + vlq(point.column - mapped_column)]
    previous = point
    mapped_line = point.line
    mapped_column = point.column
    let starts = [offset for offset in file.template_breaks if offset > stmt.span.start and offset < stmt.span.end]
    for index in range(line_breaks(code)) {
      var next_line = mapped_line + 1
      if index < starts.len() {
        guard let inside = locations.locate(file.source.text, model.Span(start: starts[index], end: starts[index]), previous) else { return Err(InvalidSpan) }
        previous = inside
        next_line = inside.line
      }
      segments += ["AA" + vlq(next_line - mapped_line) + vlq(-mapped_column)]
      mapped_line = next_line
      mapped_column = 0
    }
  }

  return Err(Unsupported) when overload != null
  if hoist == .Whole and !linked and !model.declaration_file(file.source.name) and !module_seen and has_module_syntax(file) {
    let text = file.source.text
    guard let point = locations.locate(text, model.Span(start: text.byte_len(), end: text.byte_len()), previous) else { return Err(InvalidSpan) }
    lines += ["export {};"]
    segments += ["AA" + vlq(point.line - mapped_line) + vlq(point.column - mapped_column)]
  }
  Ok(Lines(lines:, segments:))
}
