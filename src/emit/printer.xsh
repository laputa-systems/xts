##! Erase identity signatures and emit statement-level source mappings.
use src.core.locations
use src.core.model
use src.emit.lowering
use src.emit.names

## JavaScript and a source map v3 mappings field for one input.
export type Output = {code: Str, mappings: Str}

type Lines = {lines: List[Str], segments: List[Str]}

# One character per base64 VLQ digit, so a digit is a table read rather than a slice of the alphabet.
const vlq_chars = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z", "a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "y", "z", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "+", "/"]
# The empty list a statement without template breaks reads instead of building one.
const no_offsets: List[Int] = []

enum Hoist { Whole, Member, Entry }

## What a bundle gives one of its modules: the name its default export expression is bound to, and the specifier each import of a file outside the bundle is written with.
export type Slots = {default_name: Str, outside: Map[Str], rewrite: Bool, preserve: Bool = false}

## Input errors never return a partial script or map.
export enum Failure { ParseErrors, InvalidSpan, Unsupported }

pure vlq(delta: Int) -> Str {
  var n = delta * 2
  if n < 0 { n = 1 - n }
  return vlq_chars[n] when n < 32
  let low = vlq_chars[n % 32 + 32]
  n = n / 32
  return low + vlq_chars[n] when n < 32
  let mid = vlq_chars[n % 32 + 32]
  n = n / 32
  var encoded = low + mid
  while n > 0 {
    var digit = n % 32
    n = n / 32
    if n > 0 { digit += 32 }
    encoded += vlq_chars[digit]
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
  match kind {
    model.Import(_) | .DefaultImport | .NamespaceImport | .SideEffectImport | .ModuleMarker => true
    model.Reexport | .ExportAll | .LocalExport | .ExportDefault(_) | .TypeOnly(_) => true
    model.ExportInteger(_) | .ExportString(_) | .ExportLet(_) | .ExportConstruction(_, _) | .ExportMemberCall(_, _) => true
    model.ExportSetter(_) | .ExportProcedure(_) | .ExportFunction(_, _) | .Implementation(_) | .DefaultFunction(_) | .Identity => true
    model.ModuleStatement(exported, _) => exported
    model.AmbientVariable(_, exported, _) => exported
    model.ArrowLet(arrow) => arrow.exported
    model.ClassDeclared(declaration) => declaration.exported
    model.AmbientNamespace(space) => space.exported
    else => false
  }
}

pure value_names(statements: List[model.Statement]) -> List[Str] {
  collect {
    for stmt in statements {
      match stmt.kind {
        model.ModuleStatement(_, statement) => {
          yield @model.lexical_names(statement)
          yield @model.declared_functions(statement)
          yield @model.hoisted_vars([statement])
        }
        model.Constant(_) | .ExportInteger(_) | .ExportString(_) | .ExportMemberCall(_, _) | .ExportConstruction(_, _) => yield stmt.name
        model.ExportLet(_) | .ArrowLet(_) | .ClassDeclared(_) | .Implementation(_) | .ExportFunction(_, _) => yield stmt.name
        model.DefaultFunction(_) => { yield stmt.name when stmt.name != "" }
        else => {}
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
    match stmt.kind {
      model.ExportFunction(signature, body) => {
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
      }
      model.Implementation(implementation) => {
        found = true
        let locals = [p.name for p in implementation.parameters if p.kind != .ThisParameter] + model.hoisted_vars(implementation.body.statements)
        for ref in names.block_names(implementation.body.statements) {
          if ref not in locals { references = references.add(ref) }
        }
      }
      model.ClassDeclared(declaration) => {
        found = true
        for ref in names.class_names(declaration) { references = references.add(ref) }
      }
      model.ArrowLet(arrow) => {
        found = true
        let locals = [p.name for p in arrow.parameters]
        match arrow.body {
          model.Concise(value) => {
            for ref in names.expression_names(value) {
              if ref not in locals { references = references.add(ref) }
            }
          }
          model.ArrowBlock(suite) => {
            let hoisted = model.hoisted_vars(suite.statements)
            for ref in names.block_names(suite.statements) {
              if ref not in locals and ref not in hoisted { references = references.add(ref) }
            }
          }
        }
      }
      model.ExportProcedure(procedure) => {
        found = true
        for ref in procedure_names(procedure, []) { references = references.add(ref) }
      }
      model.ExportEquals => {
        found = true
        if stmt.name != "" { references = references.add(stmt.name.split(".")[0]) }
      }
      model.ExportConstruction(path, _) => {
        guard let root = path.get(0) else { return Err(Unsupported) }
        references = references.add(root)
      }
      model.TypeAlias(_) => inert = true
      model.TypeOnly(_) => inert = true
      model.TemplateInterface(_) => inert = true
      model.Import(_) => {}
      model.ModuleStatement(exported, statement) => {
        if !(statement is .AmbientGlobal(_) or statement is .AmbientModule(_, _)) {
          found = true
          plain = plain or !exported
          for ref in names.collision_references(statement) { references = references.add(ref) }
        }
      }
      model.ExportDefault(value) => {
        found = true
        for ref in names.expression_names(value) { references = references.add(ref) }
      }
      model.DefaultFunction(function) => {
        found = true
        for ref in names.function_names(function) { references = references.add(ref) unless ref == stmt.name }
      }
      model.LocalExport => {
        found = true
        references = references.add(stmt.value)
      }
      model.Constant(call) => {
        if stmt.specifier != "" { references = references.add(stmt.specifier) }
        if let .Access(root, _) = call.argument { references = references.add(root) }
      }
      model.ExportMemberCall(path, _) => {
        guard let root = path.get(0) else { return Err(Unsupported) }
        references = references.add(root)
      }
      model.Print => references = references.add(stmt.name)
      model.Invoke(_) => references = references.add(stmt.name)
      model.IdentifierExpression => references = references.add(stmt.name)
      model.AmbientInterface(_) => inert = true
      model.Interface(_) => inert = true
      model.Generic(_) => inert = true
      model.NamespaceExport => inert = true
      model.AmbientVariable(_, _, _) => inert = true
      model.Ambient(_) => inert = true
      model.AmbientTyped(_, _, _) => inert = true
      model.AmbientLiteral(_, _, _) => inert = true
      model.AmbientInitializer(_, _) => inert = true
      model.AmbientClass(_) => inert = true
      model.AmbientNamespace(_) => inert = true
      model.Declare(_) => inert = true
      model.ExportInteger(_) => inert = true
      model.ExportString(_) => inert = true
      model.ExportLet(_) => inert = true
      model.PrintInteger(_) => inert = true
      model.DefaultImport => found = true
      model.NamespaceImport => found = true
      model.ImportEquals(_) => mixed = true
      model.GenericInterface(_) => mixed = true
      model.Identity => mixed = true
      model.ExportSetter(_) => {}
      model.Overload(_) => {}
      model.SideEffectImport => {}
      model.Reexport => {}
      model.ExportAll => {}
      model.ModuleMarker => {}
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

pure concise_code(value: model.ValueExpression) -> Str? {
  let code = expression_code(value)
  return null when code == null
  if code.starts_with("{") { "(" + code + ")" } else { code }
}

pure arrow_code(name: Str, arrow: model.ArrowDeclaration) -> Str? {
  let inputs = [p.name for p in arrow.parameters]
  let prefix = if arrow.exported { "export " } else { "" }
  let code = prefix + f"let {name} = (" + inputs.join(", ") + ") => "
  let body = match arrow.body {
    model.Concise(value) => concise_code(value)
    model.ArrowBlock(suite) => block_code(suite)
  }
  return null when body == null
  code + body + ";"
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

pure declaration_code(binding: model.VariableKind, declarators: List[model.Declarator]) -> Str? {
  let parts = collect {
    for declarator in declarators {
      let target = pattern_code(declarator.target)
      return null when target == null
      var text = target
      if let initializer = declarator.initializer {
        let value = expression_code(initializer)
        return null when value == null
        text += " = " + value
      }
      yield text
    }
  }
  variable_keyword(binding) + " " + parts.join(", ")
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

pure number_text(raw: Str) -> Str? {
  let bigint = raw.ends_with("n")
  let prefixed = raw.byte_len() > 1 and raw.byte_at(0) == 48 and (raw.byte_at(1) ?? -1) in [66, 79, 88, 98, 111, 120]
  if bigint and prefixed { return if "_" in raw or (raw.byte_at(1) ?? -1) not in [88, 120] { null } else { raw.lower() } }
  return raw unless bigint and "_" in raw
  let digits = raw.byte_slice(0, raw.byte_len() - 1)
  return null unless rx"^[0-9_]+$".matches(digits)
  digits.replace("_", with: "") + "n"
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
  match value {
    model.Binary(_, operator, _) => binary_level(operator)
    model.AsExpression(inner, _) => value_level(inner)
    model.NonNull(inner) => value_level(inner)
    model.Sequence(_, _) => 0
    model.Assignment(_, _, _) | .YieldValue(_, _) => 1
    model.FunctionExpression(function) => if function.form == .ArrowForm { 1 } else { 20 }
    model.Ternary(_, _, _) => 2
    model.Negate(_) | .TypeOfValue(_) | .AwaitValue(_) | .Unary(_, _) | .PrefixUpdate(_, _) | .DeleteValue(_) => 15
    model.Update(_, _) => 16
    model.Construct(_, arguments) => if arguments == null { 17 } else { 18 }
    model.Apply(_, _) | .Indexed(_, _) | .PropertyAccess(_, _) | .OptionalAccess(_, _) | .OptionalIndex(_, _) | .OptionalCall(_, _) | .TaggedTemplate(_, _, _) | .ImportCall(_, _) => 18
    else => 20
  }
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

pure child_code(value: model.ValueExpression, need: Int, chain = false) -> Str? {
  if let .NonNull(inner) = value { return child_code(inner, need, chain) }
  if let .ParenthesizedValue(inner) = value {
    let core = peeled(inner)
    if core is .AsExpression(_, _) {
      let asserted = erased(core)
      let code = expression_code(asserted)
      return null when code == null
      return if kept_parentheses(asserted) or value_level(asserted) < need or (need >= 18 and !chain and optional_chain(asserted)) { "(" + code + ")" } else { code }
    }
  }
  expression_code(value)
}

pure operand_code(value: model.ValueExpression, operator: model.BinaryOperator, left_side: Bool) -> Str? {
  if let .NonNull(inner) = value { return operand_code(inner, operator, left_side) }
  if let .ParenthesizedValue(inner) = value {
    let core = peeled(inner)
    if core is .AsExpression(_, _) {
      let asserted = erased(core)
      let code = expression_code(asserted)
      return null when code == null
      return "(" + code + ")" when kept_parentheses(asserted)
      let own = binary_level(operator)
      let level = value_level(asserted)
      return "(" + code + ")" when level < own
      return "(" + code + ")" when left_side and operator == .Exponent and level <= 15
      return code when level > own
      return code when left_side
      if let .Binary(_, inner_operator, _) = asserted {
        return code when operator == inner_operator and (operator == .Multiply or operator == .Exponent)
      }
      return if operator == .Exponent { code } else { "(" + code + ")" }
    }
  }
  if left_side and operator == .Exponent and erased(value) is .PrefixUpdate(_, _) {
    let inner = expression_code(value)
    return null when inner == null
    return "(" + inner + ")"
  }
  expression_code(value)
}

pure template_code(head: model.TemplateText, spans: List[model.TemplateValueSpan]) -> Str? {
  let parts = collect {
    for span in spans {
      let value = expression_code(span.value)
      return null when value == null
      yield value + line_feeds(span.literal.raw)
    }
  }
  line_feeds(head.raw) + parts.join("")
}

pure method_prefix(function: model.FunctionValue) -> Str {
  (if function.asynchronous { "async " } else { "" }) + (if function.generator { "*" } else { "" })
}

pure computed_code(key: model.ValueExpression) -> Str? {
  let code = expression_code(key)
  return null when code == null
  if key is .Sequence(_, _) { "(" + code + ")" } else { code }
}

pure jsx_expression_code(expression: model.ValueExpression?) -> Str? {
  guard let inner = expression else { return "" }
  let code = expression_code(inner)
  return null when code == null
  if inner is .Sequence(_, _) { "(" + code + ")" } else { code }
}

pure jsx_attribute_value_code(value: model.JsxAttributeValue) -> Str? {
  match value {
    model.JsxString(raw) => raw
    model.JsxAttributeExpression(expression) => {
      guard expression != null else { return "" }
      let code = jsx_expression_code(expression)
      return null when code == null
      "{" + code + "}"
    }
    model.JsxAttributeElement(node) => expression_code(node)
  }
}

pure jsx_attribute_code(attribute: model.JsxAttribute) -> Str? {
  if let .JsxSpread(expression) = attribute {
    let code = expression_code(expression)
    return null when code == null
    return "{..." + code + "}"
  }
  if let .JsxNamed(name, value) = attribute {
    return name when value == null
    let code = jsx_attribute_value_code(value)
    return null when code == null
    return name + "=" + code
  }
  null
}

pure jsx_attributes_code(attributes: List[model.JsxAttribute]) -> Str? {
  let parts = collect {
    for attribute in attributes {
      let code = jsx_attribute_code(attribute)
      return null when code == null
      yield code
    }
  }
  parts.join(" ")
}

pure jsx_children_code(children: List[model.JsxChild]) -> Str? {
  var code = ""
  for child in children {
    match child {
      model.JsxText(text) => { code += text }
      model.JsxChildExpression(expression) => {
        guard expression != null else { continue }
        let part = jsx_expression_code(expression)
        return null when part == null
        code += "{" + part + "}"
      }
      model.JsxChildElement(node) => {
        let part = expression_code(node)
        return null when part == null
        code += part
      }
    }
  }
  code
}

pure expression_code(value: model.ValueExpression) -> Str? {
  match value {
    model.ReadName(name) => name
    model.AsExpression(inner, _) => expression_code(inner)
    model.Negate(input) => {
      let operand = child_code(input, 15)
      return null when operand == null
      "!" + operand
    }
    model.TypeOfValue(input) => {
      let operand = child_code(input, 15)
      return null when operand == null
      "typeof " + operand
    }
    model.AwaitValue(input) => {
      let operand = child_code(input, 15)
      return null when operand == null
      "await " + operand
    }
    model.RegularExpression(text) => text
    model.Unary(operator, input) => {
      let token = match operator {
        model.Plus => "+"
        model.Minus => "-"
        model.BitwiseNot => "~"
        model.VoidOperator => "void "
      }
      let operand = child_code(input, 15)
      return null when operand == null
      return null when operand.starts_with(token) and token in ["+", "-"] and assertion_inner(input) != null
      token + (if operand.starts_with(token) and token in ["+", "-"] { " " } else { "" }) + operand
    }
    model.Sequence(left, right) => {
      let first = expression_code(left)
      return null when first == null
      let second = expression_code(right)
      return null when second == null
      first + ", " + second
    }
    model.PrefixUpdate(operator, input) => {
      let token = if operator == .Increment { "++" } else { "--" }
      let operand = child_code(input, 18)
      return null when operand == null
      token + operand
    }
    model.Scalar(literal) => {
      match literal {
        model.StringLiteral(raw) => raw
        model.NumberLiteral(raw) => number_text(raw)
        model.BooleanLiteral(flag) => f"{flag}"
        model.NullLiteral => "null"
      }
    }
    model.PropertyAccess(receiver, member) => {
      let target = child_code(receiver, 18)
      return null when target == null
      (if decimal_integer(target) { target + "." } else { target }) + "." + member
    }
    model.ParenthesizedValue(inner) => {
      let core = peeled(inner)
      if core is .AsExpression(_, _) {
        let asserted = erased(core)
        let code = expression_code(asserted)
        return null when code == null
        return if kept_parentheses(asserted) { "(" + code + ")" } else { code }
      }
      let code = expression_code(inner)
      return null when code == null
      "(" + code + ")"
    }
    model.Binary(left, operator, right) => {
      let first = operand_code(left, operator, true)
      return null when first == null
      let second = operand_code(right, operator, false)
      return null when second == null
      first + f" {binary_token(operator)} " + second
    }
    model.NonNull(inner) => expression_code(inner)
    model.DeleteValue(inner) => {
      let operand = child_code(inner, 15)
      return null when operand == null
      "delete " + operand
    }
    model.Update(inner, operator) => {
      let operand = child_code(inner, 18)
      return null when operand == null
      operand + (if operator == .Increment { "++" } else { "--" })
    }
    model.NewTarget => "new.target"
    model.InvalidNewMeta(name) => "new." + name
    model.Assignment(target, operator, right) => {
      let first = child_code(target, 18)
      return null when first == null
      let second = expression_code(right)
      return null when second == null
      first + f" {assignment_token(operator)} " + second
    }
    model.Ternary(test, consequent, alternate) => {
      let first = expression_code(test)
      return null when first == null
      let second = expression_code(consequent)
      return null when second == null
      let third = expression_code(alternate)
      return null when third == null
      first + " ? " + second + " : " + third
    }
    model.TemplateValue(head, spans) => template_code(head, spans)
    model.TaggedTemplate(tag, head, spans) => {
      let first = child_code(tag, 18)
      return null when first == null
      let second = template_code(head, spans)
      return null when second == null
      first + " " + second
    }
    model.Omitted => ""
    model.ImportMeta => "import.meta"
    model.InvalidImportMeta(name) => "import." + name
    model.PrivateName(name) => name
    model.ImportCall(phase, arguments) => {
      let parts = collect {
        for arg in arguments {
          let text = expression_code(arg)
          return null when text == null
          yield text
        }
      }
      (if phase == "" { "import(" } else { f"import.{phase}(" }) + parts.join(", ") + ")"
    }
    model.YieldValue(operand, delegated) => {
      guard let inner = operand else { return "yield" }
      let code = expression_code(inner)
      return null when code == null
      (if delegated { "yield* " } else { "yield " }) + code
    }
    model.ArrayLiteral(items, layout) => {
      let parts = collect {
        for item in items {
          let text = expression_code(item)
          return null when text == null
          yield text
        }
      }
      let body = parts.join(", ") + (if layout.trailing { "," } else { "" })
      if layout.multiline { "[ " + body + " ]" } else { "[" + body + "]" }
    }
    model.FunctionExpression(function) => function_code_value(function)
    model.ClassExpression(name, declaration) => class_code(name, declaration)
    model.ObjectLiteral(elements, layout) => {
      return "{}" when elements.is_empty()
      let properties = collect {
        for element in elements {
          let nested = element.initializer
          let written = if element.written != "" { element.written } else { element.name }
          if nested == null {
            let fallback = element.fallback
            if fallback != null {
              let text = expression_code(fallback)
              return null when text == null
              yield written + " = " + text
            } else {
              yield written
            }
            continue
          }
          if element.name == "" and element.computed == null {
            let text = expression_code(nested)
            return null when text == null
            yield text
            continue
          }
          var label = written
          let key = element.computed
          if key != null {
            let text = computed_code(key)
            return null when text == null
            label = "[" + text + "]"
          }
          if let .FunctionExpression(function) = nested {
            if function.form == .MethodForm {
              let tail = method_tail(function)
              return null when tail == null
              yield method_prefix(function) + label + tail
              continue
            }
            if function.form == .GetterForm or function.form == .SetterForm {
              let tail = method_tail(function)
              return null when tail == null
              yield (if function.form == .GetterForm { "get " } else { "set " }) + label + tail
              continue
            }
          }
          let text = expression_code(nested)
          return null when text == null
          yield label + ": " + text
        }
      }
      "{ " + properties.join(", ") + (if layout.trailing { "," } else { "" }) + " }"
    }
    model.Construct(callee, arguments) => {
      var target = ""
      let core = assertion_inner(callee)
      if core != null {
        return null when core is .Scalar(_)
        let text = expression_code(core)
        return null when text == null
        target = text
        if new_needs_parentheses(core) or kept_parentheses(core) or optional_chain(core) or value_level(core) < 18 { target = "(" + target + ")" }
      } else {
        let text = expression_code(callee)
        return null when text == null
        target = text
        if new_needs_parentheses(callee) { target = "(" + target + ")" }
      }
      let list = arguments
      return "new " + target when list == null
      let parts = collect {
        for arg in list {
          let text = expression_code(arg)
          return null when text == null
          yield text
        }
      }
      "new " + target + "(" + parts.join(", ") + ")"
    }
    model.Indexed(receiver, index) => {
      let first = child_code(receiver, 18)
      return null when first == null
      let second = expression_code(index)
      return null when second == null
      first + "[" + second + "]"
    }
    model.Apply(callee, arguments) => {
      let first = child_code(callee, 18)
      return null when first == null
      let parts = collect {
        for arg in arguments {
          let text = expression_code(arg)
          return null when text == null
          yield text
        }
      }
      first + "(" + parts.join(", ") + ")"
    }
    model.OptionalAccess(receiver, member) => {
      let first = child_code(receiver, 18, chain: true)
      return null when first == null
      first + "?." + member
    }
    model.OptionalIndex(receiver, index) => {
      let first = child_code(receiver, 18, chain: true)
      return null when first == null
      let second = expression_code(index)
      return null when second == null
      first + "?.[" + second + "]"
    }
    model.OptionalCall(callee, arguments) => {
      let first = child_code(callee, 18, chain: true)
      return null when first == null
      let parts = collect {
        for arg in arguments {
          let text = expression_code(arg)
          return null when text == null
          yield text
        }
      }
      first + "?.(" + parts.join(", ") + ")"
    }
    model.SpreadValue(inner) => {
      let operand = expression_code(inner)
      return null when operand == null
      "..." + operand
    }
    model.JsxElement(tag, attributes, children) => {
      let attrs = jsx_attributes_code(attributes)
      return null when attrs == null
      let kids = jsx_children_code(children)
      return null when kids == null
      "<" + tag + (if attrs == "" { "" } else { " " + attrs }) + ">" + kids + "</" + tag + ">"
    }
    model.JsxSelfClosing(tag, attributes) => {
      let attrs = jsx_attributes_code(attributes)
      return null when attrs == null
      "<" + tag + " " + attrs + "/>"
    }
    model.JsxFragment(children) => {
      let kids = jsx_children_code(children)
      return null when kids == null
      "<>" + kids + "</>"
    }
  }
}

pure pattern_code(pattern: model.Pattern) -> Str? {
  if let .NamePattern(name) = pattern { return name }
  if let .ObjectPattern(properties, trailing) = pattern {
    let parts = collect {
      for property in properties {
        if property.rest {
          let key = if property.written != "" { property.written } else { property.key }
          let target = pattern_code(property.target)
          return null when target == null
          var text = "..." + (if key == "" { "" } else { key + ": " }) + target
          let fallback = property.fallback
          if fallback != null {
            let value = expression_code(fallback)
            return null when value == null
            text += " = " + value
          }
          yield text
          continue
        }
        var text = if property.written != "" { property.written } else { property.key }
        let key = property.computed
        if key != null {
          let computed = computed_code(key)
          return null when computed == null
          text = "[" + computed + "]"
        }
        if property.renamed or property.target != .NamePattern(property.key) {
          let target = pattern_code(property.target)
          return null when target == null
          text += ": " + target
        }
        let fallback = property.fallback
        if fallback != null {
          let value = expression_code(fallback)
          return null when value == null
          text += " = " + value
        }
        yield text
      }
    }
    return "{}" when parts.is_empty()
    return "{ " + parts.join(", ") + (if trailing { "," } else { "" }) + " }"
  }
  if let .ArrayPattern(elements, trailing) = pattern {
    let parts = collect {
      for element in elements {
        var text = ""
        if element.rest { text = "..." }
        let target = element.target
        if target != null {
          let code = pattern_code(target)
          return null when code == null
          text += code
        }
        let fallback = element.fallback
        if fallback != null {
          let value = expression_code(fallback)
          return null when value == null
          text += " = " + value
        }
        yield text
      }
    }
    return "[" + parts.join(", ") + (if trailing { "," } else { "" }) + "]"
  }
  null
}

pure binding_parameter_code(inputs: List[model.ParameterBinding]) -> Str? {
  let parameters = collect {
    for input in inputs {
      continue when input.kind == .ThisParameter
      var text = ""
      for decorator in input.decorators {
        let code = expression_code(decorator)
        return null when code == null
        text += "@" + code + " "
      }
      if input.kind == .RestParameter { text += "..." }
      let target = pattern_code(input.target)
      return null when target == null
      text += target
      let fallback = input.fallback
      if fallback != null {
        let value = expression_code(fallback)
        return null when value == null
        text += " = " + value
      }
      yield text
    }
  }
  parameters.join(", ")
}

pure function_code_value(function: model.FunctionValue) -> Str? {
  return null when function.form == .GetterForm or function.form == .SetterForm
  let parameters = binding_parameter_code(function.parameters)
  return null when parameters == null
  let prefix = if function.asynchronous { "async " } else { "" }
  if function.form == .ArrowForm {
    let body = match function.body {
      model.Concise(value) => concise_code(value)
      model.ArrowBlock(suite) => block_code(suite)
    }
    return null when body == null
    return prefix + (if function.bare_parameter { parameters } else { f"({parameters})" }) + " => " + body
  }
  if let .ArrowBlock(suite) = function.body {
    let block = block_code(suite)
    return null when block == null
    return prefix + f"{function.name}({parameters}) " + block when function.form == .MethodForm
    let keyword = if function.generator { "function*" } else { "function" }
    let head = if function.name == "" { keyword + " " } else { f"{keyword} {function.name}" }
    return prefix + head + f"({parameters}) " + block
  }
  null
}

pure method_tail(function: model.FunctionValue) -> Str? {
  let parameters = binding_parameter_code(function.parameters)
  return null when parameters == null
  if let .ArrowBlock(suite) = function.body {
    let block = block_code(suite)
    return null when block == null
    return f"({parameters}) " + block
  }
  null
}

pure decorator_code(decorators: List[model.ValueExpression]) -> Str? {
  var code = ""
  for decorator in decorators {
    let text = expression_code(decorator)
    return null when text == null
    code += "@" + text + " "
  }
  code
}

pure element_code(element: model.ClassElement) -> Str? {
  var label = ""
  if let .WrittenName(text) = element.name {
    label = text
  } else if let .ComputedName(key) = element.name {
    let computed = computed_code(key)
    return null when computed == null
    label = "[" + computed + "]"
  }
  let words = if element.modifiers.is_empty() { "" } else { element.modifiers.join(" ") + " " }
  let decorators = decorator_code(element.decorators)
  return null when decorators == null
  let prefix = decorators + words
  return "; " when element.kind == .EmptyMember
  if let .StaticBlock(suite) = element.kind {
    let block = block_code(suite)
    return null when block == null
    return "static " + block + " "
  }
  if let .AccessorField(initial) = element.kind {
    let value = initial
    if value != null {
      let text = expression_code(value)
      return null when text == null
      return prefix + label + " = " + text + "; "
    }
    return prefix + label + "; "
  }
  if let .InitializedField(initial) = element.kind {
    let value = initial
    if value != null {
      let text = expression_code(value)
      return null when text == null
      return prefix + label + " = " + text + "; "
    }
    return prefix + label + "; "
  }
  if let .InstanceMethod(function) = element.kind {
    let tail = method_tail(function)
    return null when tail == null
    return prefix + (if function.generator { "*" } else { "" }) + label + tail + " "
  }
  if let .GetAccessor(function) = element.kind {
    let tail = method_tail(function)
    return null when tail == null
    return prefix + "get " + label + tail + " "
  }
  if let .SetAccessor(function) = element.kind {
    let tail = method_tail(function)
    return null when tail == null
    return prefix + "set " + label + tail + " "
  }
  if let .ConstructorBody(function) = element.kind {
    let tail = method_tail(function)
    return null when tail == null
    return prefix + (if function.generator { "*" } else { "" }) + "constructor" + tail + " "
  }
  null
}

pure class_code(name: Str, declaration: model.ClassImplementation) -> Str? {
  let leading = decorator_code(declaration.decorators)
  return null when leading == null
  let posted = decorator_code(declaration.export_decorators)
  return null when posted == null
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
    let text = expression_code(base)
    return null when text == null
    code += " extends " + (if optional_chain(base) { "(" + text + ")" } else { text })
  }
  for part in declaration.heritage {
    let text = expression_code(part.value)
    return null when text == null
    code += (if part.kind == .Comma { ", " } else { " extends " }) + (if optional_chain(part.value) { "(" + text + ")" } else { text })
  }
  code += " { "
  for element in declaration.elements {
    let text = element_code(element)
    return null when text == null
    code += text
  }
  code + "}"
}

pure block_code(suite: model.Suite) -> Str? {
  let code = statements_code(suite.statements)
  return null when code == null
  return if code == "" { ";" } else if code.ends_with(" ") { code.byte_slice(0, code.byte_len() - 1) } else { code } when suite.bare
  "{ " + code + "}"
}

pure called_function(value: model.ValueExpression) -> model.ValueExpression {
  match value {
    model.AsExpression(inner, _) => called_function(inner)
    model.NonNull(inner) => called_function(inner)
    model.Apply(.FunctionExpression(function), arguments) => .Apply(.ParenthesizedValue(.FunctionExpression(function)), arguments)
    model.Apply(callee, arguments) => {
      if let core = assertion_inner(callee) {
        if let .FunctionExpression(function) = core { return .Apply(.ParenthesizedValue(.FunctionExpression(function)), arguments) }
      }
      value
    }
    else => value
  }
}

pure statements_code(body: List[model.FunctionStatement]) -> Str? {
  var code = ""
  for index in range(body.len()) {
    match body[index] {
      model.Exported(inner) => {
        let text = statements_code([inner])
        return null when text == null
        code += "export " + text
      }
      model.Prefixed(prefix, inner) => {
        let text = statements_code([inner])
        return null when text == null
        code += prefix + " " + text
      }
      model.MisplacedImport(clause) => {
        let quote = if clause.single_quoted { "'" } else { "\"" }
        let source = quote + clause.specifier + quote + clause.attributes
        if clause.side_effect {
          code += "import " + source + "; "
        } else {
          code += "import " + (if clause.phase == "" { "" } else { clause.phase + " " }) + clause.parts.join(", ") + " from " + source + "; "
        }
      }
      model.MisplacedExport(clause) => {
        let quote = if clause.single_quoted { "'" } else { "\"" }
        let listed = if clause.star { "*" + (if clause.star_name == "" { "" } else { " as " + clause.star_name }) } else { "{ " + clause.names.join(", ") + (if clause.trailing { "," } else { "" }) + " }" }
        code += "export " + listed + (if clause.specifier == "" { "" } else { " from " + quote + clause.specifier + quote + clause.attributes }) + "; "
      }
      model.MisplacedImportEquals(own, module) => { code += f"import {own} = require(" + module + "); " }
      model.Erased(_, _) => {}
      model.LocalType(_, _) => {}
      model.LocalInterface(_, _) => {}
      model.OverloadSignature(_) => {}
      model.ExportClause(_) => {}
      model.AmbientGlobal(_) => {}
      model.AmbientModule(_, _) => {}
      model.Debugger => { code += "debugger; " }
      model.Declaration(binding, declarators) => {
        let text = declaration_code(binding, declarators)
        return null when text == null
        code += text + "; "
      }
      model.While(condition, contents) => {
        let cond = expression_code(condition)
        return null when cond == null
        let body_text = block_code(contents)
        return null when body_text == null
        code += "while (" + cond + ") " + body_text + " "
      }
      model.With(condition, contents) => {
        let cond = expression_code(condition)
        return null when cond == null
        let body_text = block_code(contents)
        return null when body_text == null
        code += "with (" + cond + ") " + body_text + " "
      }
      model.DoWhile(contents, condition) => {
        let body_text = block_code(contents)
        return null when body_text == null
        let cond = expression_code(condition)
        return null when cond == null
        code += "do " + body_text + " while (" + cond + "); "
      }
      model.ForLoop(init, condition, update, contents) => {
        var head = ""
        let clause = init
        if clause != null {
          if let .InitDeclaration(binding, declarators) = clause {
            let text = declaration_code(binding, declarators)
            return null when text == null
            head = text
          } else if let .InitExpression(value) = clause {
            let text = expression_code(value)
            return null when text == null
            head = text
          }
        }
        head += "; "
        let test = condition
        if test != null {
          let text = expression_code(test)
          return null when text == null
          head += text
        }
        head += "; "
        let step = update
        if step != null {
          let text = expression_code(step)
          return null when text == null
          head += text
        }
        let body_text = block_code(contents)
        return null when body_text == null
        code += f"for ({head}) " + body_text + " "
      }
      model.ForEach(kind, target, source, contents) => {
        var head = ""
        if let .Declared(binding, declarators) = target {
          let text = declaration_code(binding, declarators)
          return null when text == null
          head = text
        } else if let .Existing(value) = target {
          let text = expression_code(value)
          return null when text == null
          head = text
        }
        let word = if kind == .IterateKeys { "in" } else { "of" }
        let awaiting = if kind == .AwaitValues { "await " } else { "" }
        let src = expression_code(source)
        return null when src == null
        let body_text = block_code(contents)
        return null when body_text == null
        code += f"for {awaiting}({head} {word} " + src + ") " + body_text + " "
      }
      model.Break => { code += "break; " }
      model.Continue => { code += "continue; " }
      model.LocalFunction(function) => {
        let text = function_code_value(function)
        return null when text == null
        code += text + " "
      }
      model.LocalClass(name, declaration) => {
        let text = class_code(name, declaration)
        return null when text == null
        code += text + " "
      }
      model.ExportAssignment(assigned) => {
        let text = expression_code(assigned)
        return null when text == null
        code += "export = " + text + "; "
      }
      model.ExportDefaultValue(assigned) => {
        let text = expression_code(assigned)
        return null when text == null
        code += "export default " + text + "; "
      }
      model.ExportDefaultFunction(function) => {
        let text = function_code_value(function)
        return null when text == null
        code += "default " + text + " "
      }
      model.IfElse(condition, consequent, alternative) => {
        let cond = expression_code(condition)
        return null when cond == null
        let then_text = block_code(consequent)
        return null when then_text == null
        let else_text = block_code(alternative)
        return null when else_text == null
        code += "if (" + cond + ") " + then_text + " else " + else_text + " "
      }
      model.Try(attempt, handler, cleanup) => {
        let attempt_text = block_code(attempt)
        return null when attempt_text == null
        code += "try " + attempt_text + " "
        let clause = handler
        if clause != null {
          var caught = ""
          let binding = clause.binding
          if binding != null {
            let text = pattern_code(binding)
            return null when text == null
            caught = text
            let fallback = clause.fallback
            if fallback != null {
              let value = expression_code(fallback)
              return null when value == null
              caught += " = " + value
            }
          }
          code += if caught == "" { "catch " } else { "catch (" + caught + ") " }
          let caught_body = block_code(clause.body)
          return null when caught_body == null
          code += caught_body + " "
        }
        let final = cleanup
        if final != null {
          let final_text = block_code(final)
          return null when final_text == null
          code += "finally " + final_text + " "
        }
      }
      model.ReturnVoid => { code += "return; " }
      model.EmptyStatement => { code += "; " }
      model.Reassign(target, right) => {
        let text = expression_code(right)
        return null when text == null
        code += f"{target} = " + text + "; "
      }
      model.Conditional(condition, nested) => {
        let cond = expression_code(condition)
        return null when cond == null
        let body_text = block_code(nested)
        return null when body_text == null
        code += "if (" + cond + ") " + body_text + " "
      }
      model.ReturnValue(value) => {
        let text = expression_code(value)
        return null when text == null
        code += "return " + text + "; "
      }
      model.ThrowValue(value) => {
        let text = expression_code(value)
        return null when text == null
        code += "throw " + text + "; "
      }
      model.Evaluate(written) => {
        let value = called_function(written)
        let text = expression_code(value)
        return null when text == null
        code += (if text.starts_with("{") or text.starts_with("function ") or text.starts_with("function(") or text.starts_with("function*") or text.starts_with("async function") { "(" + text + ")" } else { text }) + "; "
      }
      model.Switch(subject, contents) => {
        let subj = expression_code(subject)
        return null when subj == null
        let body_text = block_code(model.inline(contents))
        return null when body_text == null
        code += "switch (" + subj + ") " + body_text + " "
      }
      model.Case(test) => {
        let text = expression_code(test)
        return null when text == null
        code += "case " + text + ": "
      }
      model.DefaultCase => { code += "default: " }
      model.NestedBlock(contents) => {
        let text = block_code(contents)
        return null when text == null
        code += text + " "
      }
      model.BreakTo(label) => { code += f"break {label}; " }
      model.ContinueTo(label) => { code += f"continue {label}; " }
      model.Labeled(label, labeled) => {
        let inner = statements_code(labeled)
        return null when inner == null
        code += f"{label}: " + (if inner == "" { "; " } else { inner })
      }
      else => { return null }
    }
  }
  code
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

pure function_code(name: Str, signature: model.Signature, body: model.FunctionBody) -> Str? {
  var code = f"export function {name}(" + parameter_code(signature.parameters) + ") { "
  for action in body.actions {
    if let local = action.binding { code += f"const {local} = " }
    let text = expression_code(action.call)
    return null when text == null
    code += text + "; "
  }
  code + f"return {body.returned}; " + "}"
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
  return code.split("\n").len() - 1 when "\u{2028}" not in code and "\u{2029}" not in code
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
      match stmt.kind {
        model.Interface(_) | .Generic(_) | .TemplateInterface(_) | .GenericInterface(_) | .AmbientInterface(_) | .TypeAlias(_) | .TypeOnly(.NamedImport) | .ModuleStatement(_, .Erased(_, _)) => yield stmt.name
        else => {}
      }
    }
  }
}

pure erased_export(stmt: model.Statement, locals: List[Str], types: List[Str], imports: Map[Bool]) -> Bool {
  match stmt.kind {
    model.Reexport => !(imports.get("export " + stmt.name) ?? true)
    model.ExportDefault(expression) => {
      if let .ReadName(local_raw) = expression {
        let local = model.plain_name(local_raw)
        return false when local == "" or local in locals
        return local in types or !(imports.get(local) ?? true)
      }
      false
    }
    model.LocalExport => {
      let local = stmt.value
      return false when local == "" or local in locals
      return false when imports.get("kept specifier " + local) ?? false
      local in types or !(imports.get(local) ?? true)
    }
    else => false
  }
}

pure clause_kind(kind: model.Kind) -> Bool {
  match kind {
    model.Import(_) | .DefaultImport | .NamespaceImport | .Reexport | .LocalExport | .ExportAll | .TypeOnly(_) => true
    else => false
  }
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
export pure emit(file: model.Parsed, linked: Bool, bindings: lowering.Bindings = lowering.Bindings(), rewrite = false) -> Result[Output, Failure] {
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
  let source_lines = locations.line_starts(file.source.text)
  if !linked and hoist == .Whole and file.source.name.ends_with(".cts") {
    return commonjs_lines(file)
  }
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
  var uses = Uses(names: set.empty(), decided: false, complete: false)
  while !settled {
    settled = true
    let live = [stmt for stmt in file.statements if !erased_export(stmt, locals, types, imports) and !(stmt.kind is .ModuleStatement(_, .EntityImport(_, _)) and stmt.name in elided)]
    uses = function_references(live, linked, jsx)?
    for stmt in file.statements {
      if let .ModuleStatement(exported, .EntityImport(own, path)) = stmt.kind {
        continue when own in elided or (imports.get("kept alias " + own) ?? false)
        let used = !uses.complete or own in uses.names
        let aimed = entity_proven(path, bindings, scope) ?? true
        if !aimed or !(used or exported or !text_module) {
          elided += [own]
          settled = false
        }
      }
    }
  }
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
  let inline_names = [name for name in imported if name not in uses.names and (imports.get("inline alias " + name) ?? false)]
  if !inline_names.is_empty() {
    if let Ok(written) = function_references(source.statements, linked, jsx) {
      for name in written.names {
        if name in inline_names { uses.names = uses.names.add(name) }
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
    match stmt.kind {
      model.Import(_) | .DefaultImport | .NamespaceImport => {
        if stmt.name in seen_imports { duplicate_imports = duplicate_imports.add(position) } else { seen_imports = seen_imports.add(stmt.name) }
      }
      else => {}
    }
  }
  var consumed = 0
  var overload_default = false
  for position in range(file.statements.len()) {
    continue when position < consumed
    let stmt = file.statements[position]
    match stmt.kind {
      model.Overload(signature) => {
        return Err(Unsupported) when overload != null and stmt.name != overload
        overload = stmt.name
        overload_default = signature.default_export
        continue
      }
      model.Implementation(implementation) => {
        return Err(Unsupported) when overload != null and (stmt.name != overload or implementation.default_export != overload_default)
        overload = null
      }
      model.ModuleStatement(_, inner) => {
        if overload != null {
          return Err(Unsupported) when stmt.name != overload or !(inner is .LocalFunction(_))
          overload = null
        }
      }
      else => { return Err(Unsupported) when overload != null }
    }
    let clause = clause_kind(stmt.kind)
    var code = ""
    var class_decl: model.ClassImplementation? = null
    if clause {
      let grouped = file.statements[position..group_end(file.statements, position)]
      consumed = position + grouped.len()
      let members = [grouped[index] for index in range(grouped.len()) if position + index not in duplicate_imports]
      code = clause_code(members, linked, uses, locals, types, imports, hoist, slots, kept)?
      continue when code == ""
    } else {
      let {name, value, specifier: spec, ..} = stmt
      match stmt.kind {
        model.TemplateInterface(_) | .Declare(_) | .Generic(_) | .Interface(_) | .NamespaceExport => { continue }
        model.AmbientInterface(_) => {
          continue when !model.declaration_file(file.source.name)
          return Err(Unsupported)
        }
        model.Ambient(_) | .AmbientVariable(_, _, _) | .AmbientTyped(_, _, _) => { continue }
        model.AmbientNamespace(_) => {
          continue when !model.declaration_file(file.source.name)
          return Err(Unsupported)
        }
        model.TypeAlias(_) => {
          continue when !model.declaration_file(file.source.name)
          return Err(Unsupported)
        }
        model.ExportEquals => {
          return Err(Unsupported) when model.declaration_file(file.source.name)
          continue
        }
        model.Identity => {
          var prefix = "export "
          if linked { prefix = "" }
          code = f"{prefix}function {name}({value}) " + "{ return " + value + "; }"
        }
        model.ArrowLet(arrow) => {
          let text = arrow_code(name, arrow)
          return Err(Unsupported) when text == null
          code = text
        }
        model.Implementation(implementation) => {
          let prefix = if implementation.default_export { "export default " } else { "export " }
          let body_text = block_code(implementation.body)
          return Err(Unsupported) when body_text == null
          code = prefix + f"function {name}(" + parameter_code(implementation.parameters) + ") " + body_text
        }
        model.ClassDeclared(declaration) => {
          let text = class_code(name, declaration)
          return Err(Unsupported) when text == null
          code = text
          class_decl = declaration
        }
        model.ModuleStatement(exported, statement) => {
          return Err(Unsupported) when linked
          let prefix = if exported { "export " } else { "" }
          match statement {
            model.OverloadSignature(_) | .Erased(_, _) | .AmbientGlobal(_) | .AmbientModule(_, _) => { continue }
            model.EntityImport(own, path) => {
              continue when own in elided
              code = prefix + f"var {own} = " + path.join(".") + ";"
            }
            else => {
              let body = statements_code([statement])
              return Err(Unsupported) when body == null
              code = prefix + (if body.ends_with(" ") { body.byte_slice(0, body.byte_len() - 1) } else { body })
            }
          }
        }
        model.DefaultFunction(function) => {
          return Err(Unsupported) when linked
          let text = function_code_value(function)
          return Err(Unsupported) when text == null
          code = "export default " + text
        }
        model.ExportDefault(expression) => {
          if let .ReadName(local_raw) = expression {
            let local = model.plain_name(local_raw)
            continue when local != "" and !(local in locals) and (local in types or !(imports.get(local) ?? true))
          }
          return Err(Unsupported) when linked
          if hoist == .Member {
            continue when expression is .ReadName(_) and slots.default_name == ""
            return Err(Unsupported) when slots.default_name == "" or anonymous_definition(expression)
            let text = expression_code(expression)
            return Err(Unsupported) when text == null
            code = f"const {slots.default_name} = " + text + ";"
          } else {
            let printed = expression_code(expression)
            return Err(Unsupported) when printed == null
            code = "export default " + (if printed.starts_with("class ") or printed.starts_with("function ") or printed.starts_with("function(") or printed.starts_with("function*") or printed.starts_with("async function") { "(" + printed + ")" } else { printed }) + ";"
          }
        }
        model.ExportFunction(signature, body) => {
          let text = function_code(name, signature, body)
          return Err(Unsupported) when text == null
          code = text
        }
        model.ExportLet(number) => {
          return Err(Unsupported) when linked or name in ["eval", "arguments"]
          code = f"export let {name} = {number};"
        }
        model.ExportSetter(setter) => {
          return Err(Unsupported) when linked
          code = "export " + setter_code(name, setter)
        }
        model.Invoke(argument) => {
          return Err(Unsupported) when linked or model.declaration_file(file.source.name)
          code = invocation(name, argument)
        }
        model.ExportProcedure(statements) => {
          return Err(Unsupported) when linked
          code = f"export function {name}() " + procedure_body(statements)
        }
        model.ExportInteger(_) | .ExportString(_) => {
          return Err(Unsupported) when linked
          code = f"export const {name} = {value};"
        }
        model.ExportConstruction(path, _) => {
          return Err(Unsupported) when linked
          code = f"export let {name} = new " + path.join(".") + "();"
        }
        model.ExportMemberCall(path, literals) => {
          return Err(Unsupported) when linked
          code = f"export const {name} = " + path.join(".") + "(" + literals.join(", ") + ");"
        }
        model.ModuleMarker => {
          return Err(Unsupported) when linked
          continue
        }
        model.SideEffectImport => {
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
        }
        model.Constant(_) => {
          let expression = if spec == "" { value } else { f"{spec}({value})" }
          code = f"const {name} = {expression};"
        }
        model.PrintInteger(number) => { code = f"print({number});" }
        model.Print => { code = f"print({name});" }
        else => { return Err(Unsupported) }
      }
    }

    if let declaration = class_decl {
      return Err(Unsupported) when hoist != .Whole and !declaration.decorators.is_empty()
    }
    if hoist == .Member and !clause {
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
    guard let point = locations.locate_lines(file.source.text, source_lines, stmt.span, previous) else { return Err(InvalidSpan) }
    if file.source.name.ends_with(".tsx") { code = tsx_breaks(code) }
    lines += [code]
    if code.starts_with("import ") or code.starts_with("export ") { module_seen = true }
    if let declaration = class_decl {
      if declaration.exported { module_seen = true }
    }
    segments += ["AA" + vlq(point.line - mapped_line) + vlq(point.column - mapped_column)]
    previous = point
    mapped_line = point.line
    mapped_column = point.column
    let starts = if file.template_breaks.is_empty() { no_offsets } else { [offset for offset in file.template_breaks if offset > stmt.span.start and offset < stmt.span.end] }
    for index in range(line_breaks(code)) {
      var next_line = mapped_line + 1
      if index < starts.len() {
        guard let inside = locations.locate_lines(file.source.text, source_lines, model.Span(start: starts[index], end: starts[index]), previous) else { return Err(InvalidSpan) }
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
    guard let point = locations.locate_lines(text, source_lines, model.Span(start: text.byte_len(), end: text.byte_len()), previous) else { return Err(InvalidSpan) }
    lines += ["export {};"]
    segments += ["AA" + vlq(point.line - mapped_line) + vlq(point.column - mapped_column)]
  }
  Ok(Lines(lines:, segments:))
}

type CjsRef = {base: Str, member: Str}

pure cjs_without(rename: Map[CjsRef], names: List[Str]) -> Map[CjsRef] {
  {name: rename[name] for name in rename.keys() if name not in names}
}

pure cjs_declared(statements: List[model.FunctionStatement]) -> List[Str] {
  collect {
    for item in statements {
      yield @model.lexical_names(item)
      yield @model.declared_functions(item)
      yield @model.hoisted_vars([item])
    }
  }
}

pure cjs_values(items: List[model.ValueExpression], rename: Map[CjsRef]) -> List[model.ValueExpression]? {
  return [] when items.is_empty()
  guard let first = cjs_value(items[0], rename) else { return null }
  guard let rest = cjs_values(items[1..], rename) else { return null }
  [first] + rest
}

pure cjs_suite(suite: model.Suite, rename: Map[CjsRef]) -> model.Suite? {
  guard let statements = cjs_block(suite.statements, rename) else { return null }
  model.Suite(statements:, bare: suite.bare, multiline: suite.multiline)
}

pure cjs_block(statements: List[model.FunctionStatement], rename: Map[CjsRef]) -> List[model.FunctionStatement]? {
  return [] when statements.is_empty()
  let inner = cjs_without(rename, cjs_declared(statements))
  guard let first = cjs_statement(statements[0], inner) else { return null }
  guard let rest = cjs_block(statements[1..], inner) else { return null }
  [first] + rest
}

pure cjs_property(property: model.PatternProperty, rename: Map[CjsRef]) -> model.PatternProperty? {
  var next = property
  if let key = property.computed {
    guard let mapped = cjs_value(key, rename) else { return null }
    next.computed = mapped
  }
  guard let target = cjs_pattern(property.target, rename) else { return null }
  next.target = target
  if let fallback = property.fallback {
    guard let mapped = cjs_value(fallback, rename) else { return null }
    next.fallback = mapped
  }
  next
}

pure cjs_properties(properties: List[model.PatternProperty], rename: Map[CjsRef]) -> List[model.PatternProperty]? {
  return [] when properties.is_empty()
  guard let first = cjs_property(properties[0], rename) else { return null }
  guard let rest = cjs_properties(properties[1..], rename) else { return null }
  [first] + rest
}

pure cjs_pattern_element(element: model.PatternElement, rename: Map[CjsRef]) -> model.PatternElement? {
  var next = element
  if let target = element.target {
    guard let mapped = cjs_pattern(target, rename) else { return null }
    next.target = mapped
  }
  if let fallback = element.fallback {
    guard let mapped = cjs_value(fallback, rename) else { return null }
    next.fallback = mapped
  }
  next
}

pure cjs_pattern_elements(elements: List[model.PatternElement], rename: Map[CjsRef]) -> List[model.PatternElement]? {
  return [] when elements.is_empty()
  guard let first = cjs_pattern_element(elements[0], rename) else { return null }
  guard let rest = cjs_pattern_elements(elements[1..], rename) else { return null }
  [first] + rest
}

pure cjs_pattern(pattern: model.Pattern, rename: Map[CjsRef]) -> model.Pattern? {
  if let .NamePattern(_) = pattern { return pattern }
  if let .ObjectPattern(properties, trailing) = pattern {
    guard let mapped = cjs_properties(properties, rename) else { return null }
    return .ObjectPattern(mapped, trailing)
  }
  if let .ArrayPattern(elements, trailing) = pattern {
    guard let mapped = cjs_pattern_elements(elements, rename) else { return null }
    return .ArrayPattern(mapped, trailing)
  }
  null
}

pure cjs_declarator(declarator: model.Declarator, rename: Map[CjsRef]) -> model.Declarator? {
  var next = declarator
  guard let target = cjs_pattern(declarator.target, rename) else { return null }
  next.target = target
  if let initializer = declarator.initializer {
    guard let mapped = cjs_value(initializer, rename) else { return null }
    next.initializer = mapped
  }
  next
}

pure cjs_declarators(declarators: List[model.Declarator], rename: Map[CjsRef]) -> List[model.Declarator]? {
  return [] when declarators.is_empty()
  guard let first = cjs_declarator(declarators[0], rename) else { return null }
  guard let rest = cjs_declarators(declarators[1..], rename) else { return null }
  [first] + rest
}

pure cjs_parameter(parameter: model.ParameterBinding, rename: Map[CjsRef]) -> model.ParameterBinding? {
  var next = parameter
  guard let target = cjs_pattern(parameter.target, rename) else { return null }
  next.target = target
  if let fallback = parameter.fallback {
    guard let mapped = cjs_value(fallback, rename) else { return null }
    next.fallback = mapped
  }
  guard let decorators = cjs_values(parameter.decorators, rename) else { return null }
  next.decorators = decorators
  next
}

pure cjs_parameters(parameters: List[model.ParameterBinding], rename: Map[CjsRef]) -> List[model.ParameterBinding]? {
  return [] when parameters.is_empty()
  guard let first = cjs_parameter(parameters[0], rename) else { return null }
  guard let rest = cjs_parameters(parameters[1..], rename) else { return null }
  [first] + rest
}

pure cjs_function(function: model.FunctionValue, rename: Map[CjsRef]) -> model.FunctionValue? {
  let bound = collect {
    for parameter in function.parameters { yield @model.pattern_names(parameter.target) }
    yield function.name when function.form == .ExpressionForm and function.name != ""
  }
  guard let mapped_parameters = cjs_parameters(function.parameters, rename) else { return null }
  let inner = cjs_without(rename, bound)
  var mapped_body: model.ArrowBody? = null
  if let .Concise(value) = function.body {
    guard let mapped = cjs_value(value, inner) else { return null }
    mapped_body = .Concise(mapped)
  } else if let .ArrowBlock(suite) = function.body {
    guard let mapped = cjs_suite(suite, inner) else { return null }
    mapped_body = .ArrowBlock(mapped)
  }
  guard let body = mapped_body else { return null }
  var next = function
  next.parameters = mapped_parameters
  next.body = body
  next
}

pure cjs_element(element: model.ClassElement, rename: Map[CjsRef]) -> model.ClassElement? {
  var next = element
  if let .ComputedName(key) = element.name {
    guard let mapped = cjs_value(key, rename) else { return null }
    next.name = .ComputedName(mapped)
  }
  guard let decorators = cjs_values(element.decorators, rename) else { return null }
  next.decorators = decorators
  if let .InitializedField(initial) = element.kind {
    if let value = initial {
      guard let mapped = cjs_value(value, rename) else { return null }
      next.kind = .InitializedField(mapped)
    }
    return next
  }
  if let .AccessorField(initial) = element.kind {
    if let value = initial {
      guard let mapped = cjs_value(value, rename) else { return null }
      next.kind = .AccessorField(mapped)
    }
    return next
  }
  if let .StaticBlock(suite) = element.kind {
    guard let mapped = cjs_suite(suite, rename) else { return null }
    next.kind = .StaticBlock(mapped)
    return next
  }
  if let .InstanceMethod(function) = element.kind {
    guard let mapped = cjs_function(function, rename) else { return null }
    next.kind = .InstanceMethod(mapped)
    return next
  }
  if let .GetAccessor(function) = element.kind {
    guard let mapped = cjs_function(function, rename) else { return null }
    next.kind = .GetAccessor(mapped)
    return next
  }
  if let .SetAccessor(function) = element.kind {
    guard let mapped = cjs_function(function, rename) else { return null }
    next.kind = .SetAccessor(mapped)
    return next
  }
  if let .ConstructorBody(function) = element.kind {
    guard let mapped = cjs_function(function, rename) else { return null }
    next.kind = .ConstructorBody(mapped)
    return next
  }
  return next when element.kind == .EmptyMember
  null
}

pure cjs_heritage(parts: List[model.HeritagePart], rename: Map[CjsRef]) -> List[model.HeritagePart]? {
  return [] when parts.is_empty()
  guard let first = cjs_value(parts[0].value, rename) else { return null }
  guard let rest = cjs_heritage(parts[1..], rename) else { return null }
  [model.HeritagePart(parts[0].kind, first)] + rest
}

pure cjs_elements(elements: List[model.ClassElement], rename: Map[CjsRef]) -> List[model.ClassElement]? {
  return [] when elements.is_empty()
  guard let first = cjs_element(elements[0], rename) else { return null }
  guard let rest = cjs_elements(elements[1..], rename) else { return null }
  [first] + rest
}

pure cjs_class(declaration: model.ClassImplementation, rename: Map[CjsRef]) -> model.ClassImplementation? {
  guard let decorators = cjs_values(declaration.decorators, rename) else { return null }
  guard let export_decorators = cjs_values(declaration.export_decorators, rename) else { return null }
  var base: model.ValueExpression? = null
  if let written = declaration.base {
    guard let mapped = cjs_value(written, rename) else { return null }
    base = mapped
  }
  guard let heritage = cjs_heritage(declaration.heritage, rename) else { return null }
  guard let elements = cjs_elements(declaration.elements, rename) else { return null }
  var next = declaration
  next.exported = false
  next.default_export = false
  next.default_after_decorators = false
  next.decorators = decorators
  next.export_decorators = export_decorators
  next.base = base
  next.heritage = heritage
  next.elements = elements
  next
}

pure cjs_spans(spans: List[model.TemplateValueSpan], rename: Map[CjsRef]) -> List[model.TemplateValueSpan]? {
  return [] when spans.is_empty()
  guard let first = cjs_value(spans[0].value, rename) else { return null }
  guard let rest = cjs_spans(spans[1..], rename) else { return null }
  [model.TemplateValueSpan(first, spans[0].literal)] + rest
}

pure cjs_object_element(element: model.ObjectElement, rename: Map[CjsRef]) -> model.ObjectElement? {
  var next = element
  if let key = element.computed {
    guard let mapped = cjs_value(key, rename) else { return null }
    next.computed = mapped
  }
  if let initial = element.initializer {
    guard let mapped = cjs_value(initial, rename) else { return null }
    next.initializer = mapped
  } else if let branch = element.fallback {
    guard let mapped = cjs_value(branch, rename) else { return null }
    next.fallback = mapped
  } else if element.name != "" and element.computed == null {
    if let Ok(ref) = rename.get(element.name) {
      next.initializer = .PropertyAccess(.ReadName(ref.base), ref.member)
    }
  }
  next
}

pure cjs_object_elements(elements: List[model.ObjectElement], rename: Map[CjsRef]) -> List[model.ObjectElement]? {
  return [] when elements.is_empty()
  guard let first = cjs_object_element(elements[0], rename) else { return null }
  guard let rest = cjs_object_elements(elements[1..], rename) else { return null }
  [first] + rest
}

pure cjs_template_spans(value: model.ValueExpression) -> List[model.TemplateValueSpan] {
  if let .TemplateValue(_, spans) = value { return spans }
  []
}

pure cjs_inlineable(value: model.ValueExpression) -> Bool {
  return true when value is .Scalar(.StringLiteral(_))
  return cjs_template_spans(value).is_empty() when value is .TemplateValue(_, _)
  false
}

pure cjs_value(value: model.ValueExpression, rename: Map[CjsRef]) -> model.ValueExpression? {
  if let .ReadName(name) = value {
    if let Ok(ref) = rename.get(model.plain_name(name)) { return .PropertyAccess(.ReadName(ref.base), ref.member) }
    return value
  }
  if let .Scalar(_) = value { return value }
  if let .RegularExpression(_) = value { return value }
  return value when value == .ImportMeta or value == .NewTarget or value == .Omitted
  if let .PrivateName(_) = value { return value }
  if let .InvalidNewMeta(_) = value { return value }
  if let .InvalidImportMeta(_) = value { return value }
  if let .AsExpression(inner, annotation) = value {
    guard let mapped = cjs_value(inner, rename) else { return null }
    return .AsExpression(mapped, annotation)
  }
  if let .Negate(inner) = value {
    guard let mapped = cjs_value(inner, rename) else { return null }
    return .Negate(mapped)
  }
  if let .TypeOfValue(inner) = value {
    guard let mapped = cjs_value(inner, rename) else { return null }
    return .TypeOfValue(mapped)
  }
  if let .AwaitValue(inner) = value {
    guard let mapped = cjs_value(inner, rename) else { return null }
    return .AwaitValue(mapped)
  }
  if let .DeleteValue(inner) = value {
    guard let mapped = cjs_value(inner, rename) else { return null }
    return .DeleteValue(mapped)
  }
  if let .NonNull(inner) = value {
    guard let mapped = cjs_value(inner, rename) else { return null }
    return .NonNull(mapped)
  }
  if let .ParenthesizedValue(inner) = value {
    guard let mapped = cjs_value(inner, rename) else { return null }
    return .ParenthesizedValue(mapped)
  }
  if let .SpreadValue(inner) = value {
    guard let mapped = cjs_value(inner, rename) else { return null }
    return .SpreadValue(mapped)
  }
  if let .Unary(operator, inner) = value {
    guard let mapped = cjs_value(inner, rename) else { return null }
    return .Unary(operator, mapped)
  }
  if let .Update(inner, operator) = value {
    guard let mapped = cjs_value(inner, rename) else { return null }
    return .Update(mapped, operator)
  }
  if let .PrefixUpdate(operator, inner) = value {
    guard let mapped = cjs_value(inner, rename) else { return null }
    return .PrefixUpdate(operator, mapped)
  }
  if let .YieldValue(operand, delegated) = value {
    guard let inner = operand else { return value }
    guard let mapped = cjs_value(inner, rename) else { return null }
    return .YieldValue(mapped, delegated)
  }
  if let .PropertyAccess(receiver, member) = value {
    guard let mapped = cjs_value(receiver, rename) else { return null }
    return .PropertyAccess(mapped, member)
  }
  if let .OptionalAccess(receiver, member) = value {
    guard let mapped = cjs_value(receiver, rename) else { return null }
    return .OptionalAccess(mapped, member)
  }
  if let .Indexed(receiver, index) = value {
    guard let mapped = cjs_value(receiver, rename) else { return null }
    guard let at = cjs_value(index, rename) else { return null }
    return .Indexed(mapped, at)
  }
  if let .OptionalIndex(receiver, index) = value {
    guard let mapped = cjs_value(receiver, rename) else { return null }
    guard let at = cjs_value(index, rename) else { return null }
    return .OptionalIndex(mapped, at)
  }
  if let .Binary(left, operator, right) = value {
    guard let mapped_left = cjs_value(left, rename) else { return null }
    guard let mapped_right = cjs_value(right, rename) else { return null }
    return .Binary(mapped_left, operator, mapped_right)
  }
  if let .Sequence(left, right) = value {
    guard let mapped_left = cjs_value(left, rename) else { return null }
    guard let mapped_right = cjs_value(right, rename) else { return null }
    return .Sequence(mapped_left, mapped_right)
  }
  if let .Assignment(target, operator, right) = value {
    guard let mapped_target = cjs_value(target, rename) else { return null }
    guard let mapped_right = cjs_value(right, rename) else { return null }
    return .Assignment(mapped_target, operator, mapped_right)
  }
  if let .Ternary(test, consequent, alternate) = value {
    guard let mapped_test = cjs_value(test, rename) else { return null }
    guard let mapped_consequent = cjs_value(consequent, rename) else { return null }
    guard let mapped_alternate = cjs_value(alternate, rename) else { return null }
    return .Ternary(mapped_test, mapped_consequent, mapped_alternate)
  }
  if let .Apply(callee, arguments) = value {
    var target: model.ValueExpression? = null
    if let .ReadName(name) = callee {
      if let Ok(ref) = rename.get(model.plain_name(name)) {
        target = .ParenthesizedValue(.Sequence(.Scalar(.NumberLiteral("0")), .PropertyAccess(.ReadName(ref.base), ref.member)))
      }
    }
    if target == null { target = cjs_value(callee, rename) }
    guard let resolved = target else { return null }
    guard let mapped = cjs_values(arguments, rename) else { return null }
    return .Apply(resolved, mapped)
  }
  if let .OptionalCall(callee, arguments) = value {
    guard let resolved = cjs_value(callee, rename) else { return null }
    guard let mapped = cjs_values(arguments, rename) else { return null }
    return .OptionalCall(resolved, mapped)
  }
  if let .Construct(callee, arguments) = value {
    guard let resolved = cjs_value(callee, rename) else { return null }
    guard let list = arguments else { return .Construct(resolved, null) }
    guard let mapped = cjs_values(list, rename) else { return null }
    return .Construct(resolved, mapped)
  }
  if let .TemplateValue(head, spans) = value {
    guard let out = cjs_spans(spans, rename) else { return null }
    return .TemplateValue(head, out)
  }
  if let .TaggedTemplate(tag, head, spans) = value {
    guard let mapped_tag = cjs_value(tag, rename) else { return null }
    guard let out = cjs_spans(spans, rename) else { return null }
    return .TaggedTemplate(mapped_tag, head, out)
  }
  if let .ArrayLiteral(items, layout) = value {
    guard let mapped = cjs_values(items, rename) else { return null }
    return .ArrayLiteral(mapped, layout)
  }
  if let .ObjectLiteral(elements, layout) = value {
    guard let out = cjs_object_elements(elements, rename) else { return null }
    return .ObjectLiteral(out, layout)
  }
  if let .FunctionExpression(function) = value {
    guard let mapped = cjs_function(function, rename) else { return null }
    return .FunctionExpression(mapped)
  }
  if let .ClassExpression(name, declaration) = value {
    guard let mapped = cjs_class(declaration, rename) else { return null }
    return .ClassExpression(name, mapped)
  }
  if let .ImportCall(phase, arguments) = value {
    return null when arguments.is_empty()
    guard let mapped_all = cjs_values(arguments, rename) else { return null }
    return .ImportCall(phase, mapped_all) when phase != ""
    let mapped = mapped_all[0]
    if cjs_inlineable(mapped) {
      let required = model.Apply(.ReadName("require"), [mapped])
      let arrow = model.FunctionValue(form: .ArrowForm, asynchronous: false, name: "", type_parameters: [], parameters: [], result: null, body: .Concise(.Apply(.ReadName("__importStar"), [required])))
      let empty = model.Apply(.PropertyAccess(.ReadName("Promise"), "resolve"), [])
      return .Apply(.PropertyAccess(empty, "then"), [.FunctionExpression(arrow)])
    }
    let template = model.TemplateValue(model.TemplateText(raw: r"""`${""", cooked: ""), [model.TemplateValueSpan(mapped, model.TemplateText(raw: r"""}`""", cooked: ""))])
    let resolved = model.Apply(.PropertyAccess(.ReadName("Promise"), "resolve"), [template])
    let parameter = model.ParameterBinding(.NamePattern("s"), .RequiredParameter, annotation: null, fallback: null)
    let required = model.Apply(.ReadName("require"), [.ReadName("s")])
    let arrow = model.FunctionValue(form: .ArrowForm, asynchronous: false, name: "", type_parameters: [], parameters: [parameter], result: null, body: .Concise(.Apply(.ReadName("__importStar"), [required])), bare_parameter: true)
    return .Apply(.PropertyAccess(resolved, "then"), [.FunctionExpression(arrow)])
  }
  null
}

pure cjs_statement(item: model.FunctionStatement, rename: Map[CjsRef]) -> model.FunctionStatement? {
  if let .Declaration(binding, declarators) = item {
    guard let mapped = cjs_declarators(declarators, rename) else { return null }
    return .Declaration(binding, mapped)
  }
  if let .Evaluate(value) = item {
    guard let mapped = cjs_value(value, rename) else { return null }
    return .Evaluate(mapped)
  }
  if let .Reassign(target, right) = item {
    guard let mapped = cjs_value(right, rename) else { return null }
    if let Ok(ref) = rename.get(model.plain_name(target)) { return .Evaluate(.Assignment(.PropertyAccess(.ReadName(ref.base), ref.member), .Assign, mapped)) }
    return .Reassign(target, mapped)
  }
  if let .ReturnValue(value) = item {
    guard let mapped = cjs_value(value, rename) else { return null }
    return .ReturnValue(mapped)
  }
  if let .ThrowValue(value) = item {
    guard let mapped = cjs_value(value, rename) else { return null }
    return .ThrowValue(mapped)
  }
  if let .Conditional(condition, body) = item {
    guard let mapped = cjs_value(condition, rename) else { return null }
    guard let nested = cjs_suite(body, rename) else { return null }
    return .Conditional(mapped, nested)
  }
  if let .IfElse(condition, consequent, alternative) = item {
    guard let mapped = cjs_value(condition, rename) else { return null }
    guard let mapped_consequent = cjs_suite(consequent, rename) else { return null }
    guard let mapped_alternative = cjs_suite(alternative, rename) else { return null }
    return .IfElse(mapped, mapped_consequent, mapped_alternative)
  }
  if let .While(condition, body) = item {
    guard let mapped = cjs_value(condition, rename) else { return null }
    guard let contents = cjs_suite(body, rename) else { return null }
    return .While(mapped, contents)
  }
  if let .DoWhile(body, condition) = item {
    guard let contents = cjs_suite(body, rename) else { return null }
    guard let mapped = cjs_value(condition, rename) else { return null }
    return .DoWhile(contents, mapped)
  }
  if let .With(condition, body) = item {
    guard let mapped = cjs_value(condition, rename) else { return null }
    guard let contents = cjs_suite(body, rename) else { return null }
    return .With(mapped, contents)
  }
  if let .ForLoop(init, test, step, body) = item {
    var mapped_init: model.ForInit? = null
    if let clause = init {
      if let .InitDeclaration(binding, declarators) = clause {
        guard let list = cjs_declarators(declarators, rename) else { return null }
        mapped_init = .InitDeclaration(binding, list)
      } else if let .InitExpression(value) = clause {
        guard let mapped = cjs_value(value, rename) else { return null }
        mapped_init = .InitExpression(mapped)
      }
    }
    var mapped_test: model.ValueExpression? = null
    if let written = test {
      guard let mapped = cjs_value(written, rename) else { return null }
      mapped_test = mapped
    }
    var mapped_step: model.ValueExpression? = null
    if let written = step {
      guard let mapped = cjs_value(written, rename) else { return null }
      mapped_step = mapped
    }
    guard let contents = cjs_suite(body, rename) else { return null }
    return .ForLoop(mapped_init, mapped_test, mapped_step, contents)
  }
  if let .ForEach(kind, target, source, body) = item {
    var mapped_target: model.ForEachTarget? = null
    if let .Declared(binding, declarators) = target {
      guard let list = cjs_declarators(declarators, rename) else { return null }
      mapped_target = .Declared(binding, list)
    } else if let .Existing(value) = target {
      guard let mapped = cjs_value(value, rename) else { return null }
      mapped_target = .Existing(mapped)
    }
    guard let resolved_target = mapped_target else { return null }
    guard let mapped_source = cjs_value(source, rename) else { return null }
    guard let contents = cjs_suite(body, rename) else { return null }
    return .ForEach(kind, resolved_target, mapped_source, contents)
  }
  if let .Try(attempt, handler, cleanup) = item {
    guard let mapped_attempt = cjs_suite(attempt, rename) else { return null }
    var mapped_handler: model.CatchClause? = null
    if let clause = handler {
      var bound = []
      var binding: model.Pattern? = null
      if let written = clause.binding {
        bound = model.pattern_names(written)
        guard let mapped = cjs_pattern(written, rename) else { return null }
        binding = mapped
      }
      var fallback: model.ValueExpression? = null
      if let written = clause.fallback {
        guard let mapped = cjs_value(written, rename) else { return null }
        fallback = mapped
      }
      guard let contents = cjs_suite(clause.body, cjs_without(rename, bound)) else { return null }
      mapped_handler = model.CatchClause(binding:, body: contents, fallback:)
    }
    var mapped_cleanup: model.Suite? = null
    if let written = cleanup {
      guard let mapped = cjs_suite(written, rename) else { return null }
      mapped_cleanup = mapped
    }
    return .Try(mapped_attempt, mapped_handler, mapped_cleanup)
  }
  if let .Switch(subject, contents) = item {
    guard let mapped = cjs_value(subject, rename) else { return null }
    guard let mapped_contents = cjs_block(contents, rename) else { return null }
    return .Switch(mapped, mapped_contents)
  }
  if let .Case(value) = item {
    guard let mapped = cjs_value(value, rename) else { return null }
    return .Case(mapped)
  }
  if let .Labeled(label, body) = item {
    guard let statements = cjs_block(body, rename) else { return null }
    return .Labeled(label, statements)
  }
  if let .NestedBlock(suite) = item {
    guard let mapped = cjs_suite(suite, rename) else { return null }
    return .NestedBlock(mapped)
  }
  if let .LocalFunction(function) = item {
    guard let mapped = cjs_function(function, rename) else { return null }
    return .LocalFunction(mapped)
  }
  if let .LocalClass(name, declaration) = item {
    guard let mapped = cjs_class(declaration, rename) else { return null }
    return .LocalClass(name, mapped)
  }
  if item is .LocalType(_, _) or item is .LocalInterface(_, _) or item is .OverloadSignature(_) or item is .Erased(_, _) { return item }
  if item is .Break or item is .Continue or item is .BreakTo(_) or item is .ContinueTo(_) or item is .EmptyStatement or item is .Debugger or item is .ReturnVoid or item is .DefaultCase { return item }
  null
}

pure cjs_references(statements: List[model.Statement]) -> List[Str] {
  collect {
    for stmt in statements {
      if let .ModuleStatement(_, inner) = stmt.kind {
        yield @names.collision_references(inner)
      } else if stmt.kind == .LocalExport {
        yield stmt.value
      } else if let .ExportDefault(value) = stmt.kind {
        yield @names.expression_names(value)
      } else if let .DefaultFunction(function) = stmt.kind {
        yield @[used for used in names.function_names(function) if used != stmt.name]
      } else if stmt.kind == .ExportEquals {
        yield stmt.name.split(".")[0] when stmt.name != ""
      } else if let .ClassDeclared(declaration) = stmt.kind {
        yield @names.class_names(declaration)
      } else if let .Implementation(implementation) = stmt.kind {
        yield @names.block_names(implementation.body.statements)
      } else if let .ExportFunction(signature, body) = stmt.kind {
        let parameters = [parameter.name for parameter in signature.parameters if parameter.kind != .ThisParameter]
        let bindings = collect {
          for action in body.actions {
            if let binding = action.binding { yield binding }
          }
        }
        let locals = parameters + bindings
        for action in body.actions {
          yield @[name for name in names.expression_names(action.call) if name not in locals]
        }
        yield body.returned when body.returned not in locals
      } else if let .ArrowLet(arrow) = stmt.kind {
        let bound = [parameter.name for parameter in arrow.parameters]
        let used = if let .Concise(value) = arrow.body { names.expression_names(value) } else if let .ArrowBlock(suite) = arrow.body { names.block_names(suite.statements) } else { [] }
        yield @[name for name in used if name not in bound]
      } else if let .ExportConstruction(path, _) = stmt.kind {
        yield path[0] unless path.is_empty()
      } else if let .ExportMemberCall(path, _) = stmt.kind {
        yield path[0] unless path.is_empty()
      } else if stmt.kind == .Print or stmt.kind is .Invoke(_) or stmt.kind == .IdentifierExpression {
        yield stmt.name
      } else if let .Constant(call) = stmt.kind {
        yield stmt.specifier when stmt.specifier != ""
        if let .Access(root, _) = call.argument { yield root }
      }
    }
  }
}

pure cjs_ident(specifier: Str) -> Str {
  let parts = specifier.split("/")
  let base = if parts.is_empty() { "module" } else { parts[-1] }
  var out = ""
  var at = 0
  while at < base.byte_len() {
    let b = base.byte_at(at) ?? 0
    let digit = b >= 48 and b <= 57
    let word = digit or (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b == 36 or b == 95
    if at == 0 and digit { out += "_" }
    out += if word { base.byte_slice(at, 1) } else { "_" }
    at += 1
  }
  return "module" when out == ""
  out
}

pure cjs_unique(base: Str, taken: List[Str]) -> Str {
  var stem = base
  if !stem.is_empty() and (stem.byte_at(stem.byte_len() - 1) ?? 0) != 95 { stem += "_" }
  var number = 1
  while f"{stem}{number}" in taken { number += 1 }
  f"{stem}{number}"
}

pure cjs_line(item: model.FunctionStatement) -> Str? {
  let code = statements_code([item])
  return null when code == null
  if code.ends_with(" ") { code.byte_slice(0, code.byte_len() - 1) } else { code }
}

pure cjs_import_equals(stmt: model.Statement) -> Bool {
  stmt.kind is .TypeOnly(.NamedImport) and stmt.name != "" and stmt.specifier != "" and stmt.name_span == null and stmt.value == ""
}

pure cjs_iife_name(value: model.ValueExpression) -> Str? {
  if let .Apply(callee, arguments) = value {
    return null unless arguments.len() == 1
    if let .ParenthesizedValue(.FunctionExpression(function)) = callee {
      return null unless function.parameters.len() == 1
      if let .NamePattern(parameter) = function.parameters[0].target {
        if let .Binary(.ReadName(name), .LogicalOr, .ParenthesizedValue(.Assignment(.ReadName(target), .Assign, .ObjectLiteral([], _)))) = arguments[0] {
          return model.plain_name(name) when model.plain_name(name) == model.plain_name(parameter) and model.plain_name(target) == model.plain_name(name)
        }
      }
    }
  }
  null
}

pure cjs_exported_object(name: Str, exported: List[Str]) -> model.ValueExpression {
  var assignment: model.ValueExpression = .Assignment(.ReadName(name), .Assign, .ObjectLiteral([], model.flat))
  for target in exported {
    assignment = .Assignment(.PropertyAccess(.ReadName("exports"), target), .Assign, assignment)
  }
  .Binary(.ReadName(name), .LogicalOr, .ParenthesizedValue(assignment))
}

pure cjs_binding_kind(kind: model.Kind) -> Bool {
  kind is .ClassDeclared(_) or kind is .Implementation(_) or kind is .DefaultFunction(_) or kind is .ExportProcedure(_)
  or kind == .Identity or kind is .Constant(_) or kind is .ExportInteger(_) or kind is .ExportString(_)
  or kind is .ExportLet(_) or kind is .ArrowLet(_) or kind is .ExportFunction(_, _) or kind is .ExportSetter(_)
  or kind is .ExportConstruction(_, _) or kind is .ExportMemberCall(_, _)
}

pure cjs_erased_kind(kind: model.Kind) -> Bool {
  kind is .Interface(_) or kind is .Generic(_) or kind is .AmbientInterface(_) or kind is .TypeAlias(_)
  or kind is .TemplateInterface(_) or kind is .GenericInterface(_) or kind is .AmbientClass(_)
  or kind is .AmbientNamespace(_) or kind is .Ambient(_) or kind is .AmbientTyped(_, _, _)
  or kind is .AmbientLiteral(_, _, _) or kind is .AmbientInitializer(_, _) or kind is .AmbientVariable(_, _, _)
  or kind is .Declare(_) or kind is .Overload(_)
}

pure cjs_target_property(property: model.PatternProperty, rename: Map[CjsRef]) -> model.ObjectElement? {
  guard let target = cjs_pattern_target(property.target, rename) else { return null }
  return model.ObjectElement("", .SpreadValue(target)) when property.rest
  var value = target
  if let fallback = property.fallback {
    guard let mapped = cjs_value(fallback, rename) else { return null }
    value = .Assignment(target, .Assign, mapped)
  }
  var computed: model.ValueExpression? = null
  if let key = property.computed {
    guard let mapped = cjs_value(key, rename) else { return null }
    computed = mapped
  }
  let label = if property.written != "" { property.written } else { property.key }
  model.ObjectElement(name: label, initializer: value, computed:, written: property.written)
}

pure cjs_target_properties(properties: List[model.PatternProperty], rename: Map[CjsRef]) -> List[model.ObjectElement]? {
  return [] when properties.is_empty()
  guard let first = cjs_target_property(properties[0], rename) else { return null }
  guard let rest = cjs_target_properties(properties[1..], rename) else { return null }
  [first] + rest
}

pure cjs_target_item(element: model.PatternElement, rename: Map[CjsRef]) -> model.ValueExpression? {
  guard let written = element.target else { return .Omitted }
  guard let target = cjs_pattern_target(written, rename) else { return null }
  var value = target
  if let fallback = element.fallback {
    guard let mapped = cjs_value(fallback, rename) else { return null }
    value = .Assignment(target, .Assign, mapped)
  }
  return .SpreadValue(value) when element.rest
  value
}

pure cjs_target_items(elements: List[model.PatternElement], rename: Map[CjsRef]) -> List[model.ValueExpression]? {
  return [] when elements.is_empty()
  guard let first = cjs_target_item(elements[0], rename) else { return null }
  guard let rest = cjs_target_items(elements[1..], rename) else { return null }
  [first] + rest
}

pure cjs_pattern_target(pattern: model.Pattern, rename: Map[CjsRef]) -> model.ValueExpression? {
  if let .NamePattern(name) = pattern {
    if let Ok(ref) = rename.get(model.plain_name(name)) { return .PropertyAccess(.ReadName(ref.base), ref.member) }
    return .PropertyAccess(.ReadName("exports"), name)
  }
  if let .ObjectPattern(properties, _) = pattern {
    guard let elements = cjs_target_properties(properties, rename) else { return null }
    return .ObjectLiteral(elements, model.flat)
  }
  if let .ArrayPattern(elements, _) = pattern {
    guard let items = cjs_target_items(elements, rename) else { return null }
    return .ArrayLiteral(items, model.flat)
  }
  null
}

pure cjs_export_term(declarator: model.Declarator, rename: Map[CjsRef]) -> model.ValueExpression? {
  guard let initializer = declarator.initializer else { return null }
  guard let mapped = cjs_value(initializer, rename) else { return null }
  if let .NamePattern(written) = declarator.target {
    return null when mapped is .FunctionExpression(_) or mapped is .ClassExpression(_, _)
    return .Assignment(.PropertyAccess(.ReadName("exports"), written), .Assign, mapped)
  }
  guard let target = cjs_pattern_target(declarator.target, rename) else { return null }
  .Assignment(target, .Assign, mapped)
}

pure cjs_export_terms(declarators: List[model.Declarator], rename: Map[CjsRef]) -> List[model.ValueExpression]? {
  return [] when declarators.is_empty()
  guard let first = cjs_export_term(declarators[0], rename) else { return null }
  guard let rest = cjs_export_terms(declarators[1..], rename) else { return null }
  [first] + rest
}

pure cjs_imported(member: model.Statement) -> Str {
  if member.value == "" { member.name } else { member.value }
}

# The export lines tsc writes after an import's require binding: a default or namespace binding is assigned, a named binding reads through a live getter.
pure cjs_import_exports(members: List[model.Statement], generated: Str, exported: Map[List[Str]]) -> Str {
  var rules = ""
  for member in members {
    let names = exported.get(member.name) ?? []
    continue when names.is_empty()
    if member.kind == .NamespaceImport {
      for name in names { rules += "\nexports." + name + " = " + member.name + ";" }
    } else if member.kind == .DefaultImport {
      for name in names { rules += "\nexports." + name + " = " + generated + ".default;" }
    } else if member.kind is .Import(_) {
      for name in names {
        rules += "\nObject.defineProperty(exports, \"" + name + "\", { enumerable: true, get: function () { return " + generated + "." + cjs_imported(member) + "; } });"
      }
    }
  }
  rules
}

pure cjs_helpers(star: Bool, default_helper: Bool, export_star: Bool) -> List[Str] {
  collect {
    yield "var __createBinding = (this && this.__createBinding) || (Object.create ? (function(o, m, k, k2) { if (k2 === undefined) k2 = k; var desc = Object.getOwnPropertyDescriptor(m, k); if (!desc || (\"get\" in desc ? !m.__esModule : desc.writable || desc.configurable)) { desc = { enumerable: true, get: function() { return m[k]; } }; } Object.defineProperty(o, k2, desc); }) : (function(o, m, k, k2) { if (k2 === undefined) k2 = k; o[k2] = m[k]; }));" when star or export_star
    yield "var __setModuleDefault = (this && this.__setModuleDefault) || (Object.create ? (function(o, v) { Object.defineProperty(o, \"default\", { enumerable: true, value: v }); }) : function(o, v) { o[\"default\"] = v; });" when star
    yield "var __importStar = (this && this.__importStar) || (function () { var ownKeys = function(o) { ownKeys = Object.getOwnPropertyNames || function (o) { var ar = []; for (var k in o) if (Object.prototype.hasOwnProperty.call(o, k)) ar[ar.length] = k; return ar; }; return ownKeys(o); }; return function (mod) { if (mod && mod.__esModule) return mod; var result = {}; if (mod != null) for (var k = ownKeys(mod), i = 0; i < k.length; i++) if (k[i] !== \"default\") __createBinding(result, mod, k[i]); __setModuleDefault(result, mod); return result; }; })();" when star
    yield "var __importDefault = (this && this.__importDefault) || function (mod) { return (mod && mod.__esModule) ? mod : { \"default\": mod }; };" when default_helper
    yield "var __exportStar = (this && this.__exportStar) || function(m, exports) { for (var p in m) if (p !== \"default\" && !Object.prototype.hasOwnProperty.call(exports, p)) __createBinding(exports, m, p); };" when export_star
  }
}

pure commonjs_lines(file: model.Parsed) -> Result[Lines, Failure] {
  let statements = file.statements
  let referenced = cjs_references(statements)
  var taken = ["exports", "module", "require", "Object", "Promise", "default"]
  for stmt in statements {
    if stmt.name != "" { taken += [stmt.name] }
    if stmt.kind == .LocalExport { taken += [stmt.value] }
    if let .ModuleStatement(_, inner) = stmt.kind { taken += cjs_declared([inner]) }
  }
  taken += referenced
  let ambient_names = collect {
    for stmt in statements {
      if let .ModuleStatement(_, .Erased(names, _)) = stmt.kind {
        yield @names
      } else if cjs_erased_kind(stmt.kind) and stmt.name != "" {
        yield stmt.name
      }
    }
  }
  let function_names = collect {
    for stmt in statements {
      if let .ModuleStatement(_, .LocalFunction(function)) = stmt.kind {
        yield function.name
      } else if stmt.kind is .Implementation(_) or stmt.kind is .ExportProcedure(_) {
        yield stmt.name
      }
    }
  }
  let bound_values = collect {
    for stmt in statements {
      if let .ModuleStatement(_, inner) = stmt.kind { yield @cjs_declared([inner]) }
      yield stmt.name when cjs_binding_kind(stmt.kind) and stmt.name != ""
    }
  }
  let iife_names = collect {
    for stmt in statements {
      if let .ModuleStatement(false, .Evaluate(value)) = stmt.kind {
        if let name = cjs_iife_name(value) { yield name }
      }
    }
  }
  let imported_names = collect {
    for stmt in statements {
      if stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport {
        yield stmt.name when stmt.name != ""
      }
    }
  }
  var import_exports: Map[List[Str]] = {name: [] for name in imported_names}
  for stmt in statements {
    if stmt.kind == .LocalExport and stmt.value in imported_names {
      let targets = import_exports[stmt.value]
      if stmt.name not in targets { import_exports[stmt.value] = [@targets, stmt.name] }
    }
  }
  var enum_exports: Map[List[Str]] = {name: [] for name in iife_names}
  for stmt in statements {
    if let .ModuleStatement(true, .Declaration(_, declarators)) = stmt.kind {
      for declarator in declarators {
        if let .NamePattern(raw_name) = declarator.target {
          let name = model.plain_name(raw_name)
          if name in iife_names and declarator.initializer == null and name not in enum_exports[name] {
            enum_exports[name] = [@enum_exports[name], name]
          }
        }
      }
    }
    if stmt.kind == .LocalExport and stmt.value in iife_names {
      let targets = enum_exports[stmt.value]
      if stmt.name not in targets { enum_exports[stmt.value] = [@targets, stmt.name] }
    }
  }
  var chain = []
  var hoisted = []
  var after = collect { for _ in range(statements.len()) { yield "" } }
  var locals = collect { for _ in range(statements.len()) { yield "" } }
  var has_export_equals = false
  var export_equals = ""
  var direct = []
  for position in range(statements.len()) {
    let stmt = statements[position]
    let kind = stmt.kind
    if kind == .ExportEquals {
      has_export_equals = true
      export_equals = stmt.name
      continue
    }
    if let .ModuleStatement(exported, inner) = kind {
      continue unless exported
      if let .Declaration(_, declarators) = inner {
        for declarator in declarators {
          if let .NamePattern(raw_written) = declarator.target {
            let written = model.plain_name(raw_written)
            if written in iife_names {
              for target in enum_exports[written] { if target not in chain { chain += [target] } }
              continue
            }
            if written not in chain { chain += [written] }
            direct += [written]
            continue
          }
          for bound in model.pattern_names(declarator.target) {
            if bound not in chain { chain += [bound] }
            direct += [bound]
          }
        }
        continue
      }
      if let .LocalFunction(function) = inner {
        var local = function.name
        if local == "" {
          local = cjs_unique("default", taken)
          taken += [local]
        }
        locals[position] = local
        hoisted += [f"exports.{local} = {local};"]
        continue
      }
      continue when inner is .Erased(_, _) or inner is .OverloadSignature(_)
      return Err(Unsupported)
    }
    if kind == .LocalExport {
      let local = stmt.value
      if local in imported_names {
        if stmt.name not in chain { chain += [stmt.name] }
        continue
      }
      if local in function_names {
        let line = f"exports.{stmt.name} = {local};"
        if line not in hoisted { hoisted += [line] }
        continue
      }
      continue when local not in bound_values and local not in iife_names and local not in ambient_names
      if stmt.name not in chain { chain += [stmt.name] }
      continue
    }
    if kind is .ExportProcedure(_) {
      let line = f"exports.{stmt.name} = {stmt.name};"
      if line not in hoisted { hoisted += [line] }
      continue
    }
    if kind is .ExportInteger(_) or kind is .ExportString(_) or kind is .ExportLet(_) {
      if stmt.name not in chain { chain += [stmt.name] }
      direct += [stmt.name]
      continue
    }
    if let .ClassDeclared(declaration) = kind {
      continue unless declaration.exported
      var local = stmt.name
      if local == "" {
        local = cjs_unique("default", taken)
        taken += [local]
      }
      locals[position] = local
      if declaration.default_export {
        after[position] = f"exports.default = {local};"
      } else {
        after[position] = f"exports.{local} = {local};"
        if local not in chain { chain += [local] }
      }
      continue
    }
    if let .Implementation(implementation) = kind {
      let exported_name = if implementation.default_export { "default" } else { stmt.name }
      hoisted += [f"exports.{exported_name} = {stmt.name};"]
      continue
    }
    if kind is .DefaultFunction(_) {
      var local = stmt.name
      if local == "" {
        local = cjs_unique("default", taken)
        taken += [local]
      }
      locals[position] = local
      hoisted += [f"exports.default = {local};"]
      continue
    }
    if let .ArrowLet(arrow) = kind {
      if arrow.exported {
        if stmt.name not in chain { chain += [stmt.name] }
        direct += [stmt.name]
      }
      continue
    }
    if kind == .Reexport {
      if stmt.name not in chain { chain += [stmt.name] }
      continue
    }
    if kind == .ExportAll {
      if stmt.name != "" and stmt.name not in chain { chain += [stmt.name] }
      continue
    }
  }
  var rename: Map[CjsRef] = {name: CjsRef(base: "exports", member: name) for name in direct}
  var heads = collect { for _ in range(statements.len()) { yield "" } }
  var need_star = false
  var need_default = false
  var need_export_star = false
  var cursor = 0
  while cursor < statements.len() {
    let start = cursor
    let stmt = statements[cursor]
    let kind = stmt.kind
    if cjs_import_equals(stmt) {
      if stmt.name in referenced {
        let quote = if stmt.single_quoted { "'" } else { "\"" }
        heads[start] = f"const {stmt.name} = require({quote}{stmt.specifier}{quote});"
      }
      cursor += 1
      continue
    }
    if kind == .SideEffectImport {
      let quote = if stmt.single_quoted { "'" } else { "\"" }
      heads[start] = f"require({quote}{stmt.specifier}{quote});"
      cursor += 1
      continue
    }
    if !clause_kind(kind) {
      cursor += 1
      continue
    }
    let end = group_end(statements, start)
    let members = statements[start..end]
    let head = statements[start]
    cursor = end
    let quote = if head.single_quoted { "'" } else { "\"" }
    let source = quote + head.specifier + quote
    continue when head.kind == .LocalExport
    continue when head.kind is .TypeOnly(_)
    if head.kind == .ExportAll {
      if head.name == "" {
        need_export_star = true
        heads[start] = f"__exportStar(require({source}), exports);"
      } else {
        need_star = true
        heads[start] = f"exports.{head.name} = __importStar(require({source}));"
      }
      continue
    }
    if head.kind == .Reexport {
      let generated = cjs_ident(head.specifier) |> cjs_unique(_, taken)
      taken += [generated]
      let rules = collect {
        for member in members {
          let imported = cjs_imported(member)
          let value = if imported == "default" { f"__importDefault({generated}).default" } else { f"{generated}.{imported}" }
          yield "\nObject.defineProperty(exports, \"" + member.name + "\", { enumerable: true, get: function () { return " + value + "; } });"
        }
      }
      if [member for member in members if cjs_imported(member) == "default"] != [] { need_default = true }
      heads[start] = f"var {generated} = require({source});" + rules.join("")
      continue
    }
    var default_live = ""
    var namespace_live = ""
    for member in members {
      if member.kind == .DefaultImport and member.name in referenced { default_live = member.name }
      if member.kind == .NamespaceImport and member.name in referenced { namespace_live = member.name }
      continue when member.kind is .Import(_) or member.kind is .TypeOnly(_) or member.kind == .DefaultImport or member.kind == .NamespaceImport
      return Err(Unsupported)
    }
    let names_live = collect {
      for member in members {
        yield member when member.kind is .Import(_) and member.name in referenced
      }
    }
    if namespace_live != "" and default_live == "" and names_live.is_empty() {
      need_star = true
      heads[start] = f"const {namespace_live} = __importStar(require({source}));" + cjs_import_exports(members, "", import_exports)
      continue
    }
    if namespace_live != "" and default_live != "" {
      let generated = cjs_ident(head.specifier) |> cjs_unique(_, taken)
      taken += [generated]
      need_star = true
      heads[start] = f"const {generated} = __importStar(require({source})), {namespace_live} = {generated};" + cjs_import_exports(members, generated, import_exports)
      rename[default_live] = CjsRef(base: generated, member: "default")
      continue
    }
    return Err(Unsupported) when namespace_live != ""
    continue when default_live == "" and names_live.is_empty()
    let generated = cjs_ident(head.specifier) |> cjs_unique(_, taken)
    taken += [generated]
    let attached = cjs_import_exports(members, generated, import_exports)
    if default_live != "" and names_live.is_empty() {
      need_default = true
      heads[start] = f"const {generated} = __importDefault(require({source}));" + attached
      rename[default_live] = CjsRef(base: generated, member: "default")
      continue
    }
    let default_refs = [member for member in names_live if cjs_imported(member) == "default"]
    if default_live == "" and default_refs.len() == names_live.len() {
      need_default = true
      heads[start] = f"const {generated} = __importDefault(require({source}));" + attached
      for member in names_live { rename[member.name] = CjsRef(base: generated, member: "default") }
      continue
    }
    if default_live != "" or !default_refs.is_empty() {
      need_star = true
      heads[start] = f"const {generated} = __importStar(require({source}));" + attached
      if default_live != "" { rename[default_live] = CjsRef(base: generated, member: "default") }
      for member in names_live { rename[member.name] = CjsRef(base: generated, member: cjs_imported(member)) }
      continue
    }
    heads[start] = f"const {generated} = require({source});" + attached
    for member in names_live { rename[member.name] = CjsRef(base: generated, member: cjs_imported(member)) }
  }
  var lines = []
  if !has_export_equals {
    lines += ["Object.defineProperty(exports, \"__esModule\", { value: true });"]
    if !chain.is_empty() {
      var assignment = "void 0"
      for name in chain { assignment = f"exports.{name} = " + assignment }
      lines += [assignment + ";"]
    }
    for line in hoisted { lines += [line] }
  }
  var consumed = 0
  for position in range(statements.len()) {
    continue when position < consumed
    let stmt = statements[position]
    let kind = stmt.kind
    continue when kind == .ExportEquals
    if cjs_import_equals(stmt) {
      if heads[position] != "" { lines += [heads[position]] }
      continue
    }
    if kind == .SideEffectImport {
      lines += [heads[position]]
      continue
    }
    if kind == .LocalExport {
      let local = stmt.value
      continue when local in function_names or local in ambient_names or local in iife_names or local not in bound_values
      var value = local
      if let Ok(ref) = rename.get(local) { value = f"{ref.base}.{ref.member}" }
      lines += [f"exports.{stmt.name} = {value};"]
      continue
    }
    if clause_kind(kind) {
      consumed = group_end(statements, position)
      if heads[position] != "" { lines += [heads[position]] }
      continue
    }
    if let .ModuleStatement(exported, inner) = kind {
      guard exported else {
        continue when inner is .Erased(_, _) or inner is .LocalType(_, _) or inner is .LocalInterface(_, _) or inner is .OverloadSignature(_) or inner is .AmbientGlobal(_) or inner is .AmbientModule(_, _)
        if let .Evaluate(value) = inner {
          if let name = cjs_iife_name(value) {
            let targets = enum_exports[name]
            if !targets.is_empty() {
              if let .Apply(callee, _) = value {
                guard let mapped = cjs_statement(.Evaluate(.Apply(callee, [cjs_exported_object(name, targets)])), rename) else { return Err(Unsupported) }
                let line = cjs_line(mapped)
                return Err(Unsupported) when line == null
                lines += [line]
                continue
              }
            }
          }
        }
        guard let mapped = cjs_statement(inner, rename) else { return Err(Unsupported) }
        let line = cjs_line(mapped)
        return Err(Unsupported) when line == null
        lines += [line]
        continue
      }
      continue when inner is .Erased(_, _) or inner is .OverloadSignature(_) or inner is .AmbientGlobal(_) or inner is .AmbientModule(_, _)
      if let .Declaration(binding, declarators) = inner {
        guard [declarator for declarator in declarators if !(declarator.target is .NamePattern(_))] == [] else {
          guard let terms = cjs_export_terms(declarators, rename) else { return Err(Unsupported) }
          var combined: model.ValueExpression? = null
          for term in terms { combined = if let earlier = combined { .Sequence(earlier, term) } else { term } }
          if let expression = combined {
            let evaluated: model.FunctionStatement = .Evaluate(expression)
            guard let mapped = cjs_statement(evaluated, rename) else { return Err(Unsupported) }
            let line = cjs_line(mapped)
            return Err(Unsupported) when line == null
            lines += [line]
          }
          continue
        }
        var assigns = []
        for declarator in declarators {
          var name = ""
          if let .NamePattern(written) = declarator.target { name = model.plain_name(written) } else { return Err(Unsupported) }
          guard let initializer = declarator.initializer else {
            if name in iife_names { lines += [f"{variable_keyword(binding)} {name};"] }
            continue
          }
          guard let mapped = cjs_value(initializer, rename) else { return Err(Unsupported) }
          if mapped is .FunctionExpression(_) or mapped is .ClassExpression(_, _) {
            let text = expression_code(mapped)
            return Err(Unsupported) when text == null
            lines += [f"{variable_keyword(binding)} {name} = " + text + ";"]
            lines += [f"exports.{name} = {name};"]
            continue
          }
          let text = expression_code(mapped)
          return Err(Unsupported) when text == null
          assigns += [f"exports.{name} = " + text]
        }
        if !assigns.is_empty() { lines += [assigns.join(", ") + ";"] }
        continue
      }
      if let .LocalFunction(function) = inner {
        var named = function
        named.name = locals[position]
        guard let mapped = cjs_function(named, rename) else { return Err(Unsupported) }
        let line = cjs_line(.LocalFunction(mapped))
        return Err(Unsupported) when line == null
        lines += [line]
        continue
      }
      return Err(Unsupported)
    }
    if let .ExportDefault(value) = kind {
      guard let mapped = cjs_value(value, rename) else { return Err(Unsupported) }
      let text = expression_code(mapped)
      return Err(Unsupported) when text == null
      lines += ["exports.default = " + text + ";"]
      continue
    }
    if let .ExportInteger(_) = kind {
      lines += [f"exports.{stmt.name} = {stmt.value};"]
      continue
    }
    if let .ExportString(_) = kind {
      lines += [f"exports.{stmt.name} = {stmt.value};"]
      continue
    }
    if let .ExportLet(number) = kind {
      lines += [f"exports.{stmt.name} = {number};"]
      continue
    }
    if let .ClassDeclared(declaration) = kind {
      guard let mapped = cjs_class(declaration, rename) else { return Err(Unsupported) }
      let local = if locals[position] != "" { locals[position] } else { stmt.name }
      let text = class_code(local, mapped)
      return Err(Unsupported) when text == null
      lines += [text]
      if after[position] != "" { lines += [after[position]] }
      continue
    }
    if let .Implementation(implementation) = kind {
      let bound = [parameter.name for parameter in implementation.parameters if parameter.kind != .ThisParameter]
      guard let body = cjs_suite(implementation.body, cjs_without(rename, bound)) else { return Err(Unsupported) }
      let body_text = block_code(body)
      return Err(Unsupported) when body_text == null
      lines += [f"function {stmt.name}(" + parameter_code(implementation.parameters) + ") " + body_text]
      continue
    }
    if let .ExportProcedure(procedure) = kind {
      lines += [f"function {stmt.name}() " + procedure_body(procedure)]
      continue
    }
    if let .DefaultFunction(function) = kind {
      var named = function
      named.name = locals[position]
      guard let mapped = cjs_function(named, rename) else { return Err(Unsupported) }
      let line = cjs_line(.LocalFunction(mapped))
      return Err(Unsupported) when line == null
      lines += [line]
      continue
    }
    if let .Constant(call) = kind {
      var expression = if stmt.specifier == "" { stmt.value } else { f"{stmt.specifier}({stmt.value})" }
      if stmt.specifier == "" {
        if let .Access(root, segments) = call.argument {
          if let Ok(ref) = rename.get(root) {
            expression = f"{ref.base}.{ref.member}"
            for segment in segments { expression += "." + segment.name }
          }
        }
      }
      lines += [f"const {stmt.name} = {expression};"]
      continue
    }
    if let .Invoke(argument) = kind {
      if let Ok(ref) = rename.get(stmt.name) {
        lines += [invocation(f"(0, {ref.base}.{ref.member})", argument)]
        continue
      }
      lines += [invocation(stmt.name, argument)]
      continue
    }
    continue when kind == .ModuleMarker or kind is .TypeOnly(_) or kind == .NamespaceExport or cjs_erased_kind(kind)
    return Err(Unsupported)
  }
  if has_export_equals {
    lines += [f"module.exports = {export_equals};"]
  }
  let dynamic = [line for line in lines if "__importStar(require(" in line] != []
  lines = ["\"use strict\";", @cjs_helpers(need_star or dynamic, need_default, need_export_star), @lines]
  Ok(Lines(lines:, segments: ["AAAA" for _ in range(lines.len())]))
}
