##! Erase identity signatures and emit statement-level source mappings.
use src.core.locations
use src.core.model
use src.emit.lowering
use src.emit.names

## JavaScript and a source map v3 mappings field for one input.
export type Output = {code: Str, mappings: Str}

type Lines = {lines: List[Str], segments: List[Str]}

enum Hoist { Whole, Member, Entry }

## What a bundle gives one of its modules: the name its default export expression is bound to, and the specifier each import of a file outside the bundle is written with.
export type Slots = {default_name: Str, outside: Map[Str], rewrite: Bool, preserve: Bool = false}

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
  value is .ImportCall(_, _)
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

pure emitted_specifier(spec: Str, attributes: Str, rewrite: Bool, preserve: Bool) -> Str {
  let rewritten = if rewrite { source_extension_rewritten(spec) } else { spec }
  return rewritten when rewritten != spec or attributes != "" or !spec.starts_with("./") or preserve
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

type JsxFactory = {element: Str, fragment: Str}

pure jsx_entity_root(value: Str) -> Str {
  let parts = value.split(".")
  return "" when parts.is_empty()
  for part in parts {
    return "" when part == ""
    let first = part.byte_at(0) ?? -1
    if !((first >= 65 and first <= 90) or (first >= 97 and first <= 122) or first == 36 or first == 95 or first >= 128) { return "" }
    var i = 1
    while i < part.byte_len() {
      let b = part.byte_at(i) ?? -1
      if (b >= 48 and b <= 57) or (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b == 36 or b == 95 or b >= 128 { i += 1; continue }
      return ""
    }
  }
  parts[0]
}

pure jsx_leading_comments(text: Str) -> List[Str] {
  var at = 0
  let len = text.byte_len()
  if len >= 3 and (text.byte_at(0) ?? 0) == 239 and (text.byte_at(1) ?? 0) == 187 and (text.byte_at(2) ?? 0) == 191 { at = 3 }
  collect {
    while at < len {
      let b = text.byte_at(at) ?? -1
      if b == 32 or (b >= 9 and b <= 13) { at += 1; continue }
      if b == 47 and (text.byte_at(at + 1) ?? -1) == 47 {
        at += 2
        while at < len and (text.byte_at(at) ?? -1) not in [10, 13] { at += 1 }
        continue
      }
      if b == 47 and (text.byte_at(at + 1) ?? -1) == 42 {
        var end = at + 2
        while end < len {
          if (text.byte_at(end) ?? -1) == 42 and (text.byte_at(end + 1) ?? -1) == 47 { end += 2; break }
          end += 1
        }
        yield text.byte_slice(at, end - at)
        at = end
        continue
      }
      break
    }
  }
}

type JsxPragma = {name: Str, value: Str}

pure pragma_space(byte: Int) -> Bool {
  byte == 32 or (byte >= 9 and byte <= 13)
}

pure jsx_line_pragma(line: Str) -> JsxPragma? {
  var at = 0
  while at < line.byte_len() and (line.byte_at(at) ?? -1) != 64 { at += 1 }
  return null when at >= line.byte_len()
  var start = at + 1
  var end = start
  while end < line.byte_len() and !pragma_space(line.byte_at(end) ?? -1) { end += 1 }
  return null when end == start
  let name = line.byte_slice(start, end - start).lower()
  var value_start = end
  while value_start < line.byte_len() and pragma_space(line.byte_at(value_start) ?? -1) { value_start += 1 }
  var value_end = value_start
  while value_end < line.byte_len() and !pragma_space(line.byte_at(value_end) ?? -1) { value_end += 1 }
  JsxPragma(name:, value: if value_end == value_start { "" } else { line.byte_slice(value_start, value_end - value_start) })
}

pure jsx_factory_config(text: Str) -> JsxFactory {
  var element_arg = ""
  var fragment_arg = ""
  var has_fragment = false
  for comment in jsx_leading_comments(text) {
    var body = comment
    if body.ends_with("*/") { body = body.byte_slice(0, body.byte_len() - 2) }
    for line in body.split("\n") {
      let pragma = jsx_line_pragma(line)
      if let found = pragma {
        if found.name == "jsx" and found.value != "" { element_arg = found.value }
        if found.name == "jsxfrag" and found.value != "" { fragment_arg = found.value; has_fragment = true }
      }
    }
  }
  var element = "React"
  let element_root = jsx_entity_root(element_arg)
  if element_root != "" { element = element_root }
  var fragment = "React"
  if has_fragment {
    if fragment_arg == "null" { fragment = "" } else {
      let fragment_root = jsx_entity_root(fragment_arg)
      if fragment_root != "" { fragment = fragment_root }
    }
  }
  JsxFactory(element:, fragment:)
}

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

pure function_references(statements: List[model.Statement], linked: Bool, jsx: JsxFactory) -> Result[Uses, Failure] {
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
        for ref in names.expression_names(action.call) {
          if ref not in locals { references = references.add(ref) }
        }
      }
      if body.returned not in locals { references = references.add(body.returned) }
    } else if let .Implementation(implementation) = stmt.kind {
      found = true
      let locals = [p.name for p in implementation.parameters if p.kind != .ThisParameter] + model.hoisted_vars(implementation.body.statements)
      for ref in names.block_names(implementation.body.statements) {
        if ref not in locals { references = references.add(ref) }
      }
    } else if let .ClassDeclared(declaration) = stmt.kind {
      found = true
      for ref in names.class_names(declaration) { references = references.add(ref) }
    } else if let .ArrowLet(arrow) = stmt.kind {
      found = true
      let locals = [p.name for p in arrow.parameters]
      let names = match arrow.body {
        model.Concise(value) => names.expression_names(value)
        model.ArrowBlock(suite) => names.block_names(suite.statements)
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
    } else if stmt.kind == .ExportEquals {
      found = true
      if stmt.name != "" { references = references.add(stmt.name.split(".")[0]) }
    } else if let .ExportConstruction(path, _) = stmt.kind {
      guard let root = path.get(0) else { return Err(Unsupported) }
      references = references.add(root)
    } else if stmt.kind is .TypeAlias(_) or stmt.kind is .TypeOnly(_) or stmt.kind is .TemplateInterface(_) {
      inert = true
    } else if stmt.kind is .Import(_) {
      continue
    } else if let .ModuleStatement(exported, statement) = stmt.kind {
      continue when statement is .AmbientGlobal(_) or statement is .AmbientModule(_, _)
      found = true
      plain = plain or !exported
      for ref in names.collision_references(statement) { references = references.add(ref) }
    } else if let .ExportDefault(value) = stmt.kind {
      found = true
      for ref in names.expression_names(value) { references = references.add(ref) }
    } else if let .DefaultFunction(function) = stmt.kind {
      found = true
      for ref in names.function_names(function) { references = references.add(ref) unless ref == stmt.name }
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
    } else if stmt.kind is .AmbientInterface(_) or stmt.kind is .Interface(_) or stmt.kind is .Generic(_) or stmt.kind == .NamespaceExport or (model.ambient_declaration(stmt.kind) and !(stmt.kind is .ImportEquals(_))) {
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
  var expanded: Set[Str] = set.empty()
  for reference in references {
    if reference == "@jsx" {
      if jsx.element != "" { expanded = expanded.add(jsx.element) }
    } else if reference == "@jsxFragment" {
      if jsx.fragment != "" { expanded = expanded.add(jsx.fragment) }
    } else {
      expanded = expanded.add(reference)
    }
  }
  references = expanded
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
  let uses = function_references(file.statements, false, jsx_factory_config(file.source.text))?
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
  return 18 when value is .Apply(_, _) or value is .Indexed(_, _) or value is .PropertyAccess(_, _) or value is .OptionalAccess(_, _) or value is .OptionalIndex(_, _) or value is .OptionalCall(_, _) or value is .TaggedTemplate(_, _, _) or value is .ImportCall(_, _)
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
  return true when value_level(core) <= 2
  if let .Binary(_, operator, _) = core { return operator == .LogicalOr or operator == .LogicalAnd or operator == .NullishCoalescing }
  false
}

pure child_code(value: model.ValueExpression, need: Int, chain: Bool = false) -> Result[Str, Failure] {
  if let .NonNull(inner) = value { return child_code(inner, need, chain) }
  if let core = assertion_inner(value) {
    let code = expression_code(core)?
    return Ok(if kept_parentheses(core) or value_level(core) < need or (need >= 18 and !chain and optional_chain(core)) { "(" + code + ")" } else { code })
  }
  expression_code(value)
}

pure operand_code(value: model.ValueExpression, operator: model.BinaryOperator, left_side: Bool) -> Result[Str, Failure] {
  if let .NonNull(inner) = value { return operand_code(inner, operator, left_side) }
  if let core = assertion_inner(value) {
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

pure computed_code(key: model.ValueExpression) -> Result[Str, Failure] {
  let code = expression_code(key)?
  Ok(if key is .Sequence(_, _) { "(" + code + ")" } else { code })
}

pure jsx_expression_code(expression: model.ValueExpression?) -> Result[Str, Failure] {
  guard let inner = expression else { return Ok("") }
  let code = expression_code(inner)?
  Ok(if inner is .Sequence(_, _) { "(" + code + ")" } else { code })
}

pure jsx_attribute_value_code(value: model.JsxAttributeValue) -> Result[Str, Failure] {
  match value {
    model.JsxString(raw) => Ok(raw)
    model.JsxAttributeExpression(expression) => if expression == null { Ok("") } else { Ok("{" + jsx_expression_code(expression)? + "}") }
    model.JsxAttributeElement(node) => expression_code(node)
  }
}

pure jsx_attribute_code(attribute: model.JsxAttribute) -> Result[Str, Failure] {
  if let .JsxSpread(expression) = attribute { return Ok("{..." + expression_code(expression)? + "}") }
  if let .JsxNamed(name, value) = attribute {
    return Ok(name) when value == null
    return Ok(name + "=" + jsx_attribute_value_code(value)?)
  }
  Err(Unsupported)
}

pure jsx_attributes_code(attributes: List[model.JsxAttribute]) -> Result[Str, Failure] {
  Ok([jsx_attribute_code(attribute)? for attribute in attributes].join(" "))
}

pure jsx_children_code(children: List[model.JsxChild]) -> Result[Str, Failure] {
  var code = ""
  for child in children {
    let part = match child {
      model.JsxText(text) => text
      model.JsxChildExpression(expression) => if expression == null { "" } else { "{" + jsx_expression_code(expression)? + "}" }
      model.JsxChildElement(node) => expression_code(node)?
    }
    code += part
  }
  Ok(code)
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
  if let .InvalidNewMeta(name) = value { return Ok("new." + name) }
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
  if let .InvalidImportMeta(name) = value { return Ok("import." + name) }
  if let .PrivateName(name) = value { return Ok(name) }
  if let .ImportCall(phase, arguments) = value { return Ok((if phase == "" { "import(" } else { f"import.{phase}(" }) + [expression_code(arg)? for arg in arguments].join(", ") + ")") }
  if let .YieldValue(operand, delegated) = value {
    guard let inner = operand else { return Ok("yield") }
    return Ok((if delegated { "yield* " } else { "yield " }) + expression_code(inner)?)
  }
  if let .ArrayLiteral(items, layout) = value {
    let body = [expression_code(item)? for item in items].join(", ") + (if layout.trailing { "," } else { "" })
    return Ok(if layout.multiline { "[ " + body + " ]" } else { "[" + body + "]" })
  }
  if let .FunctionExpression(function) = value { return function_code_value(function) }
  if let .ClassExpression(name, declaration) = value { return class_code(name, declaration) }
  if let .ObjectLiteral(elements, layout) = value {
    return Ok("{}") when elements.is_empty()
    let properties = collect {
      for element in elements {
        let nested = element.initializer
        let written = if element.written != "" { element.written } else { element.name }
        if nested == null {
          yield if let fallback = element.fallback { written + " = " + expression_code(fallback)? } else { written }
        } else if element.name == "" and element.computed == null {
          yield expression_code(nested)?
        } else {
          var label = written
          if let key = element.computed { label = "[" + computed_code(key)? + "]" }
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
  if let .JsxElement(tag, attributes, children) = value {
    let attrs = jsx_attributes_code(attributes)?
    return Ok("<" + tag + (if attrs == "" { "" } else { " " + attrs }) + ">" + jsx_children_code(children)? + "</" + tag + ">")
  }
  if let .JsxSelfClosing(tag, attributes) = value {
    return Ok("<" + tag + " " + jsx_attributes_code(attributes)? + "/>")
  }
  if let .JsxFragment(children) = value { return Ok("<>" + jsx_children_code(children)? + "</>") }
  Err(Unsupported)
}

pure pattern_code(pattern: model.Pattern) -> Result[Str, Failure] {
  if let .NamePattern(name) = pattern { return Ok(name) }
  if let .ObjectPattern(properties, trailing) = pattern {
    let parts = collect {
      for property in properties {
        if property.rest {
          let key = if property.written != "" { property.written } else { property.key }
          var text = "..." + (if key == "" { "" } else { key + ": " }) + pattern_code(property.target)?
          if let fallback = property.fallback { text += " = " + expression_code(fallback)? }
          yield text
          continue
        }
        var text = if property.written != "" { property.written } else { property.key }
        if let key = property.computed { text = "[" + computed_code(key)? + "]" }
        if property.renamed or property.target != .NamePattern(property.key) { text += ": " + pattern_code(property.target)? }
        if let fallback = property.fallback { text += " = " + expression_code(fallback)? }
        yield text
      }
    }
    return Ok("{}") when parts.is_empty()
    return Ok("{ " + parts.join(", ") + (if trailing { "," } else { "" }) + " }")
  }
  if let .ArrayPattern(elements, trailing) = pattern {
    let parts = collect {
      for element in elements {
        var text = ""
        if element.rest { text = "..." }
        if let target = element.target { text += pattern_code(target)? }
        if let fallback = element.fallback { text += " = " + expression_code(fallback)? }
        yield text
      }
    }
    return Ok("[" + parts.join(", ") + (if trailing { "," } else { "" }) + "]")
  }
  Err(Unsupported)
}

pure binding_parameter_code(inputs: List[model.ParameterBinding]) -> Result[Str, Failure] {
  let parameters = collect {
    for input in inputs {
      continue when input.kind == .ThisParameter
      var text = ""
      for decorator in input.decorators { text += "@" + expression_code(decorator)? + " " }
      if input.kind == .RestParameter { text += "..." }
      text += pattern_code(input.target)?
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
    let head = if function.name == "" { keyword + " " } else { f"{keyword} {function.name}" }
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
    label = "[" + computed_code(key)? + "]"
  }
  let words = if element.modifiers.is_empty() { "" } else { element.modifiers.join(" ") + " " }
  let prefix = decorator_code(element.decorators)? + words
  return Ok("; ") when element.kind == .EmptyMember
  if let .StaticBlock(suite) = element.kind { return Ok("static " + block_code(suite)? + " ") }
  if let .AccessorField(initial) = element.kind {
    if let value = initial { return Ok(prefix + label + " = " + expression_code(value)? + "; ") }
    return Ok(prefix + label + "; ")
  }
  if let .InitializedField(initial) = element.kind {
    if let value = initial { return Ok(prefix + label + " = " + expression_code(value)? + "; ") }
    return Ok(prefix + label + "; ")
  }
  if let .InstanceMethod(function) = element.kind { return Ok(prefix + (if function.generator { "*" } else { "" }) + label + method_tail(function)? + " ") }
  if let .GetAccessor(function) = element.kind { return Ok(prefix + "get " + label + method_tail(function)? + " ") }
  if let .SetAccessor(function) = element.kind { return Ok(prefix + "set " + label + method_tail(function)? + " ") }
  if let .ConstructorBody(function) = element.kind { return Ok(prefix + (if function.generator { "*" } else { "" }) + "constructor" + method_tail(function)? + " ") }
  Err(Unsupported)
}

pure class_code(name: Str, declaration: model.ClassImplementation) -> Result[Str, Failure] {
  let leading = decorator_code(declaration.decorators)?
  let posted = decorator_code(declaration.export_decorators)?
  let head = if declaration.default_after_decorators {
    leading + "export " + posted + "default "
  } else if declaration.default_export and declaration.exported {
    leading + "export default " + posted
  } else if declaration.default_export {
    leading + "default " + posted
  } else if declaration.exported {
    leading + "export " + posted
  } else {
    leading
  }
  let words = if declaration.modifiers.is_empty() { "" } else { declaration.modifiers.join(" ") + " " }
  var code = head + words + "class"
  if name != "" {
    code += " " + name
  }
  if let base = declaration.base {
    let text = expression_code(base)?
    code += " extends " + (if optional_chain(base) { "(" + text + ")" } else { text })
  }
  for part in declaration.heritage {
    let text = expression_code(part.value)?
    code += (if part.kind == .Comma { ", " } else { " extends " }) + (if optional_chain(part.value) { "(" + text + ")" } else { text })
  }
  code += " { "
  for element in declaration.elements { code += element_code(element)? }
  Ok(code + "}")
}

pure block_code(suite: model.Suite) -> Result[Str, Failure] {
  let code = statements_code(suite.statements)?
  return Ok(if code == "" { ";" } else if code.ends_with(" ") { code.byte_slice(0, code.byte_len() - 1) } else { code }) when suite.bare
  Ok("{ " + code + "}")
}

pure called_function(value: model.ValueExpression) -> model.ValueExpression {
  if let .AsExpression(inner, _) = value { return called_function(inner) }
  if let .NonNull(inner) = value { return called_function(inner) }
  if let .Apply(.FunctionExpression(function), arguments) = value { return .Apply(.ParenthesizedValue(.FunctionExpression(function)), arguments) }
  if let .Apply(callee, arguments) = value {
    if let core = assertion_inner(callee) {
      if let .FunctionExpression(function) = core { return .Apply(.ParenthesizedValue(.FunctionExpression(function)), arguments) }
    }
  }
  value
}

pure statements_code(body: List[model.FunctionStatement]) -> Result[Str, Failure] {
  var code = ""
  for item in body {
    if let .Exported(inner) = item {
      code += "export " + statements_code([inner])?
      continue
    }
    if let .Prefixed(prefix, inner) = item {
      code += prefix + " " + statements_code([inner])?
      continue
    }
    if let .MisplacedImport(clause) = item {
      let quote = if clause.single_quoted { "'" } else { "\"" }
      let source = quote + clause.specifier + quote + clause.attributes
      if clause.side_effect {
        code += "import " + source + "; "
      } else {
        code += "import " + (if clause.phase == "" { "" } else { clause.phase + " " }) + clause.parts.join(", ") + " from " + source + "; "
      }
      continue
    }
    if let .MisplacedExport(clause) = item {
      let quote = if clause.single_quoted { "'" } else { "\"" }
      let listed = if clause.star { "*" + (if clause.star_name == "" { "" } else { " as " + clause.star_name }) } else { "{ " + clause.names.join(", ") + (if clause.trailing { "," } else { "" }) + " }" }
      code += "export " + listed + (if clause.specifier == "" { "" } else { " from " + quote + clause.specifier + quote + clause.attributes }) + "; "
      continue
    }
    if let .MisplacedImportEquals(own, module) = item {
      code += f"import {own} = require(" + module + "); "
      continue
    }
    let statement = item
    continue when statement is .Erased(_, _) or statement is .LocalType(_, _) or statement is .LocalInterface(_, _) or statement is .OverloadSignature(_) or statement is .ExportClause(_) or statement is .AmbientGlobal(_) or statement is .AmbientModule(_, _)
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
    if let .With(condition, contents) = statement {
      code += "with (" + expression_code(condition)? + ") " + block_code(contents)? + " "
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
      if let .Declared(binding, declarators) = target {
        head = declaration_code(binding, declarators)?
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
    if let .ExportAssignment(assigned) = statement {
      code += "export = " + expression_code(assigned)? + "; "
      continue
    }
    if let .ExportDefaultValue(assigned) = statement {
      code += "export default " + expression_code(assigned)? + "; "
      continue
    }
    if let .ExportDefaultFunction(function) = statement {
      code += "default " + function_code_value(function)? + " "
      continue
    }
    if let .IfElse(condition, consequent, alternative) = statement {
      code += "if (" + expression_code(condition)? + ") " + block_code(consequent)? + " else " + block_code(alternative)? + " "
      continue
    }
    if let .Try(attempt, handler, cleanup) = statement {
      code += "try " + block_code(attempt)? + " "
      if let clause = handler {
        var caught = ""
        if let binding = clause.binding {
          caught = pattern_code(binding)?
          if let fallback = clause.fallback { caught += " = " + expression_code(fallback)? }
        }
        code += if caught == "" { "catch " } else { "catch (" + caught + ") " }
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
    } else if let .Evaluate(written) = statement {
      let value = called_function(written)
      let text = expression_code(value)?
      code += (if text.starts_with("{") or text.starts_with("function ") or text.starts_with("function(") or text.starts_with("function*") or text.starts_with("async function") { "(" + text + ")" } else { text }) + "; "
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

## A file is a module when it has an import or an export statement, uses import.meta, or is an .mts file, and otherwise a script.
export pure has_module_syntax(file: model.Parsed) -> Bool {
  file.source.name.ends_with(".mts") or "import.meta" in file.source.text or model.has_module_syntax(file.source.text, file.statements)
}

pure strict_directive(raw: Str) -> Bool {
  let quote = raw.byte_at(0) ?? -1
  return false when quote != 34 and quote != 39
  let target = "use strict"
  let limit = raw.byte_len() - 1
  var index = 1
  var at = 0
  while index < limit {
    var candidate = raw.byte_at(index) ?? -1
    index += 1
    if candidate == 92 {
      guard index < limit else { return false }
      let escape = raw.byte_at(index) ?? -1
      index += 1
      candidate = -1
      if escape in [10, 13] {
        if escape == 13 and (raw.byte_at(index) ?? -1) == 10 { index += 1 }
        continue
      }
      if escape == 226 and (raw.byte_at(index) ?? -1) == 128 and ((raw.byte_at(index + 1) ?? -1) == 168 or (raw.byte_at(index + 1) ?? -1) == 169) {
        index += 2
        continue
      }
      if escape == 120 or escape == 117 {
        var digits = ""
        if escape == 117 and (raw.byte_at(index) ?? -1) == 123 {
          index += 1
          while index < limit and (raw.byte_at(index) ?? -1) != 125 {
            digits += raw.byte_slice(index, 1)
            index += 1
          }
          return false when index >= limit or digits == ""
          index += 1
        } else {
          let width = if escape == 120 { 2 } else { 4 }
          guard index + width <= limit else { return false }
          digits = raw.byte_slice(index, width)
          index += width
        }
        candidate = ("0x" + digits).parse_int() ?? -1
      } else if escape == 98 {
        candidate = 8
      } else if escape == 116 {
        candidate = 9
      } else if escape == 110 {
        candidate = 10
      } else if escape == 118 {
        candidate = 11
      } else if escape == 102 {
        candidate = 12
      } else if escape == 114 {
        candidate = 13
      } else if escape == 48 {
        candidate = 0
      } else {
        candidate = escape
      }
    }
    return false when candidate != (target.byte_at(at) ?? -1)
    at += 1
  }
  at == 10
}

pure leads_with_strict(statements: List[model.Statement]) -> Result[Bool, Failure] {
  guard let first = statements.get(0) else { return Ok(false) }
  if let .ModuleStatement(_, inner) = first.kind {
    if let .Evaluate(value) = inner {
      if let .Scalar(literal) = value {
        if let .StringLiteral(text) = literal {
          return Ok(strict_directive(text))
        }
      }
    }
  }
  Ok(false)
}

pure entity_proven(path: List[Str], bindings: lowering.Bindings, scope: lowering.Members) -> Bool? {
  if let Ok(proven) = bindings.values.get("entity " + path.join(".")) { return proven }
  lowering.entity_value(path, [scope])
}

pure type_names(statements: List[model.Statement]) -> List[Str] {
  collect {
    for stmt in statements {
      let kind = stmt.kind
      if kind is .Interface(_) or kind is .Generic(_) or kind is .TemplateInterface(_) or kind is .GenericInterface(_) or kind is .AmbientInterface(_) or kind is .TypeAlias(_) or kind == .TypeOnly(.NamedImport) or kind is .ModuleStatement(_, .Erased(_, _)) {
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
  return false when stmt.kind == .LocalExport and (imports.get("kept specifier " + local) ?? false)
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

pure clause_code(members: List[model.Statement], linked: Bool, uses: Uses, locals: List[Str], types: List[Str], imports: Map[Bool], hoist: Hoist, slots: Slots, kept: List[Str] = []) -> Result[Str, Failure] {
  let real = [stmt for stmt in members if !(stmt.kind is .TypeOnly(_))]
  return Ok("") when real.is_empty()
  let head = real[0]
  let quote = if head.single_quoted { "'" } else { "\"" }
  let outer = head.specifier in slots.outside
  return Err(Unsupported) when slots.rewrite and !outer and tsx_specifier(head.specifier)
  let written = if outer { slots.outside[head.specifier] } else { emitted_specifier(head.specifier, head.attributes, slots.rewrite, slots.preserve) }
  let target = " from " + quote + written + quote + head.attributes + ";"
  if hoist != .Whole {
    return Err(Unsupported) when head.phase != ""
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
    }
    return Ok("") when live.is_empty()
    return Ok("export " + named_list([binding_text(stmt) for stmt in live], head.trailing) + (if head.kind == .Reexport { target } else { ";" }))
  }
  if linked {
    return Err(Unsupported) when [stmt for stmt in real if !(stmt.kind is .Import(_))] != []
    return Ok("")
  }
  let live = [stmt for stmt in real if (!uses.complete or stmt.name in uses.names) and (imports.get(stmt.name) ?? true) and (stmt.name not in locals or stmt.name in kept)]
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
  let modifier = if head.exported { "export " } else { "" }
  Ok(modifier + "import " + (if head.phase == "" { "" } else { head.phase + " " }) + parts.join(", ") + target)
}

## Emit one mapping segment per generated line: a statement starts at its source position and each line break inside it, as in a template, maps to the start of the next source line. Linked modules omit their import/export syntax.
export pure emit(file: model.Parsed, linked: Bool, bindings: lowering.Bindings = lowering.Bindings(), rewrite: Bool = false) -> Result[Output, Failure] {
  let emitted = emit_lines(file, linked, bindings, .Whole, Slots("", {}, rewrite))?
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
export pure emit_hoisted(file: model.Parsed, bindings: lowering.Bindings, entry: Bool, slots: Slots) -> Result[List[Str], Failure] {
  Ok(emit_lines(file, false, bindings, if entry { .Entry } else { .Member }, slots)?.lines)
}

pure enum_reads(statements: List[model.Statement]) -> List[Str] {
  collect {
    for stmt in statements {
      if let .ModuleStatement(_, .EnumDeclaration(_, members, .Plain)) = stmt.kind {
        let own = [member.key for member in members]
        for member in members {
          if let initial = member.initializer {
            continue when initial is .PropertyAccess(.ReadName(_), _)
            yield @[name for name in names.expression_names(initial) if name not in own]
          }
        }
      }
    }
  }
}

pure tsx_breaks(code: Str) -> Str {
  code.replace("; ", with: ";\n")
}

pure emit_lines(source: model.Parsed, linked: Bool, bindings: lowering.Bindings, hoist: Hoist, input: Slots) -> Result[Lines, Failure] {
  var slots = input
  if source.source.name.ends_with(".tsx") { slots.preserve = true }
  var lines = []
  var segments = []
  var previous = locations.origin
  var mapped_line = 0
  var mapped_column = 0
  return Err(ParseErrors) when ! source.diagnostics.is_empty()
  let scope = lowering.module_scope(source.statements)
  let jsx = jsx_factory_config(source.source.text)
  let imports = bindings.values
  guard let lowered = lowering.lower(source.statements, source.source.text, bindings) else { return Err(Unsupported) }
  var file = source
  file.statements = lowered
  return Err(Unsupported) when file.escaped_keywords and !model.declaration_file(file.source.name)
  var overload = null
  var module_seen = false
  let entity_types = collect {
    for stmt in file.statements {
      if let .ModuleStatement(_, .EntityImport(_, path)) = stmt.kind {
        continue when imports.get("kept alias " + stmt.name) ?? false
        if let real = entity_proven(path, bindings, scope) {
          yield stmt.name unless real
        }
      }
    }
  }
  let imported = [stmt.name for stmt in file.statements if stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport]
  let exported_values = collect {
    for stmt in file.statements {
      if let .ModuleStatement(exported, _) = stmt.kind {
        yield stmt.name when exported and stmt.name != ""
      } else if stmt.kind is .Constant(_) {
        yield stmt.name when stmt.exported and stmt.name != ""
      } else if let .ArrowLet(arrow) = stmt.kind {
        yield stmt.name when arrow.exported and stmt.name != ""
      } else if let .ClassDeclared(declaration) = stmt.kind {
        yield stmt.name when declaration.exported and stmt.name != ""
      } else if stmt.kind is .ExportInteger(_) or stmt.kind is .ExportString(_) or stmt.kind is .ExportMemberCall(_, _) or stmt.kind is .ExportConstruction(_, _) or stmt.kind is .ExportLet(_) or stmt.kind is .Implementation(_) or stmt.kind is .ExportFunction(_, _) or stmt.kind is .ExportProcedure(_) or stmt.kind is .ExportSetter(_) or stmt.kind is .DefaultFunction(_) or stmt.kind == .Identity {
        yield stmt.name when stmt.name != ""
      }
    }
  }
  let collided = [name for name in exported_values if name in imported]
  let locals = [name for name in value_names(file.statements) if name not in entity_types] + [stmt.name for stmt in file.statements if model.ambient_value(stmt.kind)]
  let shadowed = [stmt.name for stmt in file.statements if model.ambient_declaration(stmt.kind)]
  let types = [name for name in type_names(file.statements) if name not in shadowed and name not in imported] + entity_types
  let text_module = has_module_syntax(file)
  var elided: List[Str] = [name for name in entity_types]
  var settled = false
  while !settled {
    settled = true
    let live = [stmt for stmt in file.statements if !erased_export(stmt, locals, types, imports) and !(stmt.kind is .ModuleStatement(_, .EntityImport(_, _)) and stmt.name in elided)]
    let trial = function_references(live, linked, jsx)?
    for stmt in file.statements {
      if let .ModuleStatement(exported, .EntityImport(own, path)) = stmt.kind {
        continue when own in elided or (imports.get("kept alias " + own) ?? false)
        let used = !trial.complete or own in trial.names
        let aimed = entity_proven(path, bindings, scope) ?? true
        if !aimed or !(used or exported or !text_module) {
          elided += [own]
          settled = false
        }
      }
    }
  }
  let live = [stmt for stmt in file.statements if !erased_export(stmt, locals, types, imports) and !(stmt.kind is .ModuleStatement(_, .EntityImport(_, _)) and stmt.name in elided)]
  var uses = function_references(live, linked, jsx)?
  if imports.get("elided export equals") ?? false {
    for stmt in file.statements {
      if stmt.kind == .ExportEquals and stmt.name != "" { uses.names = uses.names.remove(stmt.name.split(".")[0]) }
    }
  }
  var kept = []
  if !collided.is_empty() {
    let candidates = [stmt for stmt in source.statements if stmt.kind != .LocalExport and stmt.kind != .Reexport]
    if let Ok(references) = function_references(candidates, linked, jsx) {
      for name in collided {
        if name in references.names { kept += [name] }
      }
    }
    for stmt in source.statements {
      if let .ModuleStatement(exported, .Declaration(_, declarators)) = stmt.kind {
        if exported and stmt.name in collided and stmt.name not in kept {
          for declarator in declarators {
            if let initializer = declarator.initializer {
              if stmt.name in names.expression_names(initializer) { kept += [stmt.name] }
            }
          }
        }
      }
    }
  }
  for name in kept { uses.names = uses.names.add(name) }
  for name in enum_reads(source.statements) { uses.names = uses.names.add(name) when name in imported and name not in bindings.erased }
  if let Ok(written) = function_references(source.statements, linked, jsx) {
    for name in written.names {
      if name in imported and name not in uses.names and (imports.get("inline alias " + name) ?? false) {
        uses.names = uses.names.add(name)
      }
    }
  }
  return Err(Unsupported) when linked and uses.decided
  return Err(Unsupported) when hoist != .Whole and file.source.text.starts_with("#!")
  if !linked and !model.declaration_file(file.source.name) {
    if file.source.text.starts_with("#!") {
      lines += [file.source.text.split("\n")[0].replace("\r", with: "")]
      segments += ["AAAA"]
    }
    let script = !has_module_syntax(file)
    return Err(Unsupported) when !script and file.source.name.ends_with(".cts")
    let leads = leads_with_strict(file.statements)?
    if script and !leads and hoist == .Whole {
      lines += ["\"use strict\";"]
      segments += ["AAAA"]
    }
  }
  var duplicate_imports: Set[Int] = set.empty()
  var seen_imports: Set[Str] = set.empty()
  for position in range(file.statements.len()) {
    let stmt = file.statements[position]
    continue unless stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport
    if stmt.name in seen_imports { duplicate_imports = duplicate_imports.add(position) } else { seen_imports = seen_imports.add(stmt.name) }
  }
  var consumed = 0
  var overload_default = false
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
    if let .Overload(signature) = stmt.kind {
      overload = stmt.name
      overload_default = signature.default_export
      continue
    }
    if let .Implementation(implementation) = stmt.kind {
      return Err(Unsupported) when overload != null and implementation.default_export != overload_default
      overload = null
    }
    let grouped = if clause_kind(stmt.kind) { file.statements[position..group_end(file.statements, position)] } else { [] }
    consumed = position + grouped.len()
    let members = [grouped[index] for index in range(grouped.len()) if position + index not in duplicate_imports]
    if !clause_kind(stmt.kind) {
      continue when stmt.kind is .TemplateInterface(_) or erased_export(stmt, locals, types, imports)
    }
    continue when stmt.kind is .Declare(_)
    continue when stmt.kind is .Generic(_) or stmt.kind is .Interface(_)
    continue when stmt.kind is .AmbientInterface(_) and !model.declaration_file(file.source.name)
    continue when stmt.kind is .Ambient(_) or stmt.kind is .AmbientVariable(_, _) or stmt.kind is .AmbientTyped(_, _, _) or (stmt.kind is .AmbientNamespace(_) and !model.declaration_file(file.source.name))
    continue when stmt.kind is .TypeAlias(_) and !model.declaration_file(file.source.name)
    continue when stmt.kind == .NamespaceExport
    return Err(Unsupported) when stmt.kind == .ExportEquals and model.declaration_file(file.source.name)
    continue when stmt.kind == .ExportEquals
    let {name, value, specifier: spec, ..} = stmt
    var code = ""
    if clause_kind(stmt.kind) {
      code = clause_code(members, linked, uses, locals, types, imports, hoist, slots, kept)?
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
      continue when statement is .OverloadSignature(_) or statement is .Erased(_, _) or statement is .AmbientGlobal(_) or statement is .AmbientModule(_, _)
      let prefix = if exported { "export " } else { "" }
      if let .EntityImport(own, path) = statement {
        continue when own in elided
        code = prefix + f"var {own} = " + path.join(".") + ";"
      } else {
        let body = statements_code([statement])?
        code = prefix + (if body.ends_with(" ") { body.byte_slice(0, body.byte_len() - 1) } else { body })
      }
    } else if let .DefaultFunction(function) = stmt.kind {
      return Err(Unsupported) when linked
      code = "export default " + function_code_value(function)?
    } else if let .ExportDefault(expression) = stmt.kind {
      return Err(Unsupported) when linked
      if hoist == .Member {
        continue when expression is .ReadName(_) and slots.default_name == ""
        return Err(Unsupported) when slots.default_name == "" or anonymous_definition(expression)
        code = f"const {slots.default_name} = " + expression_code(expression)? + ";"
      } else {
        let printed = expression_code(expression)?
        code = "export default " + (if printed.starts_with("class ") or printed.starts_with("function ") or printed.starts_with("function(") or printed.starts_with("function*") or printed.starts_with("async function") { "(" + printed + ")" } else { printed }) + ";"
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
      continue when stmt.phase != ""
      return Err(Unsupported) when linked
      if hoist != .Whole and local_specifier(spec) and spec not in slots.outside {
        return Err(Unsupported) when stmt.attributes != ""
        continue
      }
      return Err(Unsupported) when slots.rewrite and spec not in slots.outside and tsx_specifier(spec)
      let quote = if stmt.single_quoted { "'" } else { "\"" }
      let modifier = if stmt.exported { "export " } else { "" }
      code = (if stmt.prefix == "" { "" } else { stmt.prefix + " " }) + modifier + "import " + quote + (if spec in slots.outside { slots.outside[spec] } else if slots.rewrite { source_extension_rewritten(spec) } else { spec }) + quote + stmt.attributes + ";"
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
    var repeated = stmt.extra_exports
    while repeated > 0 {
      code = "export " + code
      repeated -= 1
    }
    guard let point = locations.locate(file.source.text, stmt.span, previous) else { return Err(InvalidSpan) }
    if file.source.name.ends_with(".tsx") { code = tsx_breaks(code) }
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
