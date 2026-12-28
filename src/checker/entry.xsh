##! Entry-module semantic diagnostics decided after the parser builds statements.
use src.checker.environment
use src.checker.suggest
use src.core.constants
use src.core.model
use src.scanner.scanner

# Node's global names tsc reports with its install-@types/node message instead of plain TS2304, per its cannot-find-name diagnostic table.
const node_globals = ["process", "require", "Buffer", "module", "NodeJS"]

# A lowercase primitive alias and the declared wrapper interface whose members it reads.
const wrapper_interfaces = [["string", "String"], ["number", "Number"], ["boolean", "Boolean"], ["object", "Object"], ["bigint", "BigInt"], ["symbol", "Symbol"]]

enum Primitive { LitNumber(Str), LitString(Str), LitBoolean(Bool) }

type EntryIndex = {
  types: Map[Bool],
  bindings: Map[List[scanner.ScopedBinding]],
  immutables: Map[List[model.ImmutableDeclaration]],
  decls: Map[List[model.ValueDeclSite]]
}

pure index_context(context: scanner.CursorContext) -> EntryIndex {
  var bindings: Map[List[scanner.ScopedBinding]] = {}
  for binding in context.bindings {
    if let Ok(existing) = bindings.get(binding.name) {
      bindings[binding.name] = existing + [binding]
    } else {
      bindings[binding.name] = [binding]
    }
  }
  var immutables: Map[List[model.ImmutableDeclaration]] = {}
  for declaration in context.immutable_decls {
    if let Ok(existing) = immutables.get(declaration.name) {
      immutables[declaration.name] = existing + [declaration]
    } else {
      immutables[declaration.name] = [declaration]
    }
  }
  var decls: Map[List[model.ValueDeclSite]] = {}
  for site in context.value_decls {
    if let Ok(existing) = decls.get(site.name) {
      decls[site.name] = existing + [site]
    } else {
      decls[site.name] = [site]
    }
  }
  EntryIndex(types: context.declared_types, bindings:, immutables:, decls:)
}

pure chain_visible(declared: List[Int], site: List[Int]) -> Bool {
  return false when declared.len() > site.len()
  for index in range(declared.len()) { return false when declared[index] != site[index] }
  true
}

pure resolved_immutable(name: Str, scopes: List[Int], index: EntryIndex) -> model.ImmutableDeclaration? {
  let declarations = index.immutables.get(name) ?? []
  var best = -1
  var found: model.ImmutableDeclaration? = null
  for declaration in declarations {
    continue unless chain_visible(declaration.scopes, scopes)
    if declaration.scopes.len() > best {
      best = declaration.scopes.len()
      found = declaration
    }
  }
  guard let resolved = found else { return null }
  let bindings = index.bindings.get(name) ?? []
  for binding in bindings {
    continue unless chain_visible(binding.scopes, scopes)
    return null when binding.scopes.len() > best
  }
  resolved
}

pure immutable_code(kind: Str) -> Str {
  return "TS2588" when kind == "const"
  return "TS2630" when kind == "function"
  return "TS2629" when kind == "class"
  return "TS2628" when kind == "enum"
  return "TS2631" when kind == "namespace"
  return "TS2632" when kind == "import"
  ""
}

pure immutable_message(name: Str, kind: Str) -> Str {
  return f"Cannot assign to '{name}' because it is a constant." when kind == "const"
  return f"Cannot assign to '{name}' because it is a function." when kind == "function"
  return f"Cannot assign to '{name}' because it is a class." when kind == "class"
  return f"Cannot assign to '{name}' because it is an enum." when kind == "enum"
  return f"Cannot assign to '{name}' because it is a namespace." when kind == "namespace"
  return f"Cannot assign to '{name}' because it is an import." when kind == "import"
  ""
}

pure known_value_name(name: Str, scopes: List[Int], nested: Bool, index: EntryIndex, global_env: environment.Environment) -> Bool {
  return true when environment.value_known(global_env, name)
  return true when name == "undefined"
  return true when name == "arguments" and nested
  let bindings = index.bindings.get(name) ?? []
  for binding in bindings { return true when chain_visible(binding.scopes, scopes) }
  let declarations = index.immutables.get(name) ?? []
  for declaration in declarations { return true when chain_visible(declaration.scopes, scopes) }
  false
}

pure known_type_name(site: model.TypeRefSite, index: EntryIndex, global_env: environment.Environment) -> Bool {
  return true when site.param
  return true when environment.type_known(global_env, site.name)
  return true when site.name in index.types
  if let Ok(_) = index.bindings.get(site.name) { return true }
  if let Ok(_) = index.immutables.get(site.name) { return true }
  false
}

pure decimal_number(text: Str) -> Bool {
  return false when text == ""
  var index = 0
  if (text.byte_at(0) ?? -1) == 45 { index = 1 }
  return false when index >= text.byte_len()
  var dots = 0
  var digits = 0
  while index < text.byte_len() {
    let byte = text.byte_at(index) ?? -1
    if byte >= 48 and byte <= 57 {
      digits += 1
    } else if byte == 46 {
      dots += 1
    } else {
      return false
    }
    index += 1
  }
  digits > 0 and dots <= 1
}

pure string_value(raw: Str) -> Str {
  constants.decoded_string(raw) ?? raw
}

pure literal_primitive(literal: model.LiteralType) -> Primitive? {
  if let .NumberLiteral(raw) = literal {
    return .LitNumber(raw) when decimal_number(raw)
    return null
  }
  if let .StringLiteral(raw) = literal { return .LitString(string_value(raw)) }
  if let .BooleanLiteral(flag) = literal { return .LitBoolean(flag) }
  null
}

pure const_assertion(target: model.SignatureType) -> Bool {
  if let .NamedType(path, arguments) = target { return path.len() == 1 and path[0] == "const" and arguments.is_empty() }
  false
}

pure literal_expression(value: model.ValueExpression) -> Primitive? {
  if let .Scalar(literal) = value { return literal_primitive(literal) }
  if let .Unary(.Minus, .Scalar(.NumberLiteral(raw))) = value {
    let text = "-" + raw
    return .LitNumber(text) when decimal_number(text)
    return null
  }
  if let .ParenthesizedValue(inner) = value { return literal_expression(inner) }
  if let .TemplateValue(text, spans) = value {
    return .LitString(text.cooked) when spans.is_empty()
    return null
  }
  if let .AsExpression(inner, target) = value {
    return literal_expression(inner) when const_assertion(target)
    return null
  }
  null
}

pure declaration_primitive(declaration: model.ImmutableDeclaration) -> Primitive? {
  if let annotation = declaration.annotation {
    if let .LiteralTypeNode(literal) = annotation { return literal_primitive(literal) }
    return null
  }
  if let initializer = declaration.initializer { return literal_expression(initializer) }
  null
}

pure expression_primitive(value: model.ValueExpression, scopes: List[Int], index: EntryIndex) -> Primitive? {
  if let .ReadName(name) = value {
    guard let declaration = resolved_immutable(name, scopes, index) else { return null }
    return null when declaration.kind != "const"
    return declaration_primitive(declaration)
  }
  if let .ParenthesizedValue(inner) = value { return expression_primitive(inner, scopes, index) }
  literal_expression(value)
}

pure primitive_kind(value: Primitive) -> Str {
  return "number" when value is .LitNumber(_)
  return "string" when value is .LitString(_)
  "boolean"
}

pure primitive_label(value: Primitive) -> Str {
  if let .LitNumber(raw) = value { return raw }
  if let .LitString(text) = value { return "\"" + text + "\"" }
  if let .LitBoolean(flag) = value { return if flag { "true" } else { "false" } }
  ""
}

pure primitives_overlap(left: Primitive, right: Primitive) -> Bool {
  if let .LitNumber(a) = left {
    if let .LitNumber(b) = right {
      guard let x = a.parse_float() else { return true }
      guard let y = b.parse_float() else { return true }
      return x == y
    }
    return false
  }
  if let .LitString(a) = left {
    if let .LitString(b) = right { return a == b }
    return false
  }
  if let .LitBoolean(a) = left {
    if let .LitBoolean(b) = right { return a == b }
    return false
  }
  true
}

pure comparison_message(left: Primitive, right: Primitive) -> Str {
  let a = if primitive_kind(left) == primitive_kind(right) { primitive_label(left) } else { primitive_kind(left) }
  let b = if primitive_kind(left) == primitive_kind(right) { primitive_label(right) } else { primitive_kind(right) }
  f"This comparison appears to be unintentional because the types '{a}' and '{b}' have no overlap."
}

pure same_scopes(left: List[Int], right: List[Int]) -> Bool {
  return false when left.len() != right.len()
  for index in range(left.len()) { return false when left[index] != right[index] }
  true
}

pure pure_expression(value: model.ValueExpression) -> Bool {
  if let .ReadName(name) = value { return name != "this" and name != "super" }
  if let .Scalar(_) = value { return true }
  if let .RegularExpression(_) = value { return true }
  if let .ParenthesizedValue(inner) = value { return pure_expression(inner) }
  if let .NonNull(inner) = value { return pure_expression(inner) }
  if let .Negate(_) = value { return true }
  if let .TypeOfValue(_) = value { return true }
  if let .Unary(operator, _) = value { return operator != .VoidOperator }
  if let .TemplateValue(_, _) = value { return true }
  if let .Binary(left, _, right) = value { return pure_expression(left) and pure_expression(right) }
  if let .Sequence(left, right) = value { return pure_expression(left) and pure_expression(right) }
  if let .Ternary(test, yes, no) = value { return pure_expression(test) and pure_expression(yes) and pure_expression(no) }
  if let .ArrayLiteral(_, _) = value { return true }
  if let .ObjectLiteral(_, _) = value { return true }
  if let .ClassExpression(_, _) = value { return true }
  if let .FunctionExpression(_) = value { return true }
  false
}

pure duplicate_code(site: model.ValueDeclSite, sites: List[model.ValueDeclSite]) -> Str {
  var block = 0
  var classes = 0
  var implementations = 0
  var overloads = 0
  for other in sites {
    continue unless other.name == site.name and other.kind in ["let", "const", "class", "function", "overload"]
    continue unless same_scopes(other.scopes, site.scopes)
    if other.kind == "function" {
      implementations += 1
    } else if other.kind == "overload" {
      overloads += 1
    } else {
      block += 1
      if other.kind == "class" { classes += 1 }
    }
  }
  let functions = implementations + overloads
  if site.kind == "function" or site.kind == "overload" {
    return "" when block == 0 and implementations < 2
    return "TS2393" when block == 0
    return "TS2300" when classes == 0
    return ""
  }
  return "" when block < 2 and functions == 0
  return "" when classes > 0 and functions > 0
  return "TS2300" when functions > 0 or classes == block
  "TS2451"
}

pure duplicate_message(code: Str, name: Str) -> Str {
  return "Duplicate function implementation." when code == "TS2393"
  return f"Duplicate identifier '{name}'." when code == "TS2300"
  return "Enum declarations can only merge with namespace or other enum declarations." when code == "TS2567"
  f"Cannot redeclare block-scoped variable '{name}'."
}

pure type_duplicate_code(site: model.TypeDeclSite, sites: List[model.TypeDeclSite]) -> Str {
  var types = 0
  var interfaces = 0
  var classes = 0
  var enums = 0
  for other in sites {
    continue unless other.name == site.name
    continue unless same_scopes(other.scopes, site.scopes)
    if other.kind == "type" {
      types += 1
    } else if other.kind == "interface" {
      interfaces += 1
    } else if other.kind == "class" {
      classes += 1
    } else if other.kind == "enum" {
      enums += 1
    }
  }
  if site.kind == "enum" {
    return "TS2567" when types + interfaces + classes > 0
    return ""
  }
  if site.kind == "class" {
    return "TS2567" when enums > 0
    return "TS2300" when types > 0
    return ""
  }
  if site.kind == "interface" {
    return "TS2567" when enums > 0
    return "TS2300" when types > 0
    return ""
  }
  return "TS2567" when enums > 0
  return "TS2300" when types > 1 or interfaces > 0 or classes > 0
  ""
}

pure value_candidates(index: EntryIndex, global_env: environment.Environment) -> List[Str] {
  [
    @[name for name in global_env.values.keys()],
    @[name for {key: name, value: _} in index.bindings],
    @[name for {key: name, value: _} in index.immutables],
    @[name for {key: name, value: _} in index.decls],
  ]
}

# Lowercase primitive aliases tsc suggests only beside their declared wrapper interface (String, Number, ...), as symbols in the global type table.
pure primitive_type_candidates(global_env: environment.Environment) -> List[Str] {
  collect {
    for entry in wrapper_interfaces {
      yield entry[0] when environment.type_known(global_env, entry[1])
    }
  }
}

pure type_candidates(index: EntryIndex, global_env: environment.Environment) -> List[Str] {
  [
    @primitive_type_candidates(global_env),
    @[name for name in global_env.types.keys()],
    @[name for {key: name, value: _} in index.types],
    @[name for {key: name, value: _} in index.bindings],
  ]
}

pure unwrap_parenthesized(value: model.ValueExpression) -> model.ValueExpression {
  if let .ParenthesizedValue(inner) = value { return unwrap_parenthesized(inner) }
  value
}

pure object_property_optional(annotation: model.SignatureType, property: Str) -> Bool? {
  if let .ParenthesizedType(inner) = annotation { return object_property_optional(inner, property) }
  if let .ObjectType(members) = annotation {
    for member in members {
      if let .RequiredProperty(prop) = member { return false when prop.name == property }
      if let .OptionalProperty(prop) = member { return true when prop.name == property }
      if let .TypedProperty(name, optional, _) = member { return optional when name == property }
    }
  }
  null
}

pure literal_has_property(value: model.ValueExpression, property: Str) -> Bool {
  if let .ObjectLiteral(elements, _) = unwrap_parenthesized(value) {
    for element in elements {
      continue when element.computed != null
      let quoted = element.name.starts_with("\"") or element.name.starts_with("'")
      let decoded = if quoted { constants.decoded_string(element.name) ?? element.name } else { element.name }
      return true when element.name == property or decoded == property or element.written == property
    }
  }
  false
}

pure delete_required(site: model.DeleteSite, index: EntryIndex) -> Bool {
  let base = unwrap_parenthesized(site.base)
  if let .ReadName(name) = base {
    guard let declaration = resolved_immutable(name, site.scopes, index) else { return false }
    if let annotation = declaration.annotation {
      if let optional = object_property_optional(annotation, site.property) { return !optional }
      return false
    }
    if let initializer = declaration.initializer { return literal_has_property(initializer, site.property) }
  }
  false
}

pure type_only_name(name: Str, param: Bool, index: EntryIndex, global_env: environment.Environment) -> Bool {
  return true when param
  return true when name in ["any", "unknown", "never", "number", "string", "boolean"]
  return true when environment.type_known(global_env, name)
  name in index.types
}

pure type_only_diagnostic(file: model.FileId, span: model.Span, shown: Str) -> model.Diagnostic {
  model.Diagnostic(category: .Semantic, code: "TS2693", message: f"'{shown}' only refers to a type, but is being used as a value here.", file:, span:)
}

pure written_name_text(text: Str, span: model.Span, name: Str) -> Str {
  let raw = text.byte_slice(span.start, span.end - span.start)
  return raw when raw != "" and raw != name
  name
}

pure shorthand_unknown(file: model.FileId, span: model.Span, name: Str, written = "") -> model.Diagnostic {
  let shown = if written == "" { name } else { written }
  model.Diagnostic(category: .Semantic, code: "TS18004", message: f"No value exists in scope for the shorthand property '{shown}'. Either declare one or provide an initializer.", file:, span:)
}

pure unknown_name(file: model.FileId, span: model.Span, name: Str, candidates: List[Str], written = "") -> model.Diagnostic {
  let shown = if written == "" { name } else { written }
  if name in node_globals {
    let message = f"Cannot find name '{shown}'. Do you need to install type definitions for node? Try `npm i --save-dev @types/node` and then add 'node' to the types field in your tsconfig."
    return model.Diagnostic(category: .Semantic, code: "TS2591", message:, file:, span:)
  }
  if let suggestion = suggest.closest(name, candidates) {
    return model.Diagnostic(category: .Semantic, code: "TS2552", message: f"Cannot find name '{shown}'. Did you mean '{suggestion}'?", file:, span:)
  }
  model.Diagnostic(category: .Semantic, code: "TS2304", message: f"Cannot find name '{shown}'.", file:, span:)
}

pure unwrap_type(target: model.SignatureType) -> model.SignatureType {
  if let .ParenthesizedType(inner) = target { return unwrap_type(inner) }
  target
}

pure allows_undefined(target: model.SignatureType) -> Bool {
  let inner = unwrap_type(target)
  if let .NamedType(path, args) = inner {
    return path.len() == 1 and args.is_empty() and path[0] in ["any", "unknown", "void", "undefined"]
  }
  if let .UnionType(parts) = inner {
    for part in parts { return true when allows_undefined(part) }
    return false
  }
  false
}

pure type_rank(name: Str) -> Int {
  return 0 when name == "string"
  return 1 when name == "number"
  return 2 when name == "boolean"
  3
}

pure format_type(target: model.SignatureType) -> Str? {
  let inner = unwrap_type(target)
  return "this" when inner is .ThisType
  if let .NamedType(path, args) = inner {
    return path[0] when path.len() == 1 and args.is_empty()
    return null
  }
  if let .LiteralTypeNode(literal) = inner {
    return "null" when literal is .NullLiteral
    return null
  }
  if let .UnionType(parts) = inner {
    var names = []
    for part in parts {
      let item = unwrap_type(part)
      if let .NamedType(path, args) = item {
        continue unless path.len() == 1 and args.is_empty() and path[0] in ["number", "string", "boolean"]
        if path[0] not in names { names += [path[0]] }
        continue
      }
      if let .LiteralTypeNode(literal) = item {
        continue unless literal is .NullLiteral
        if "null" not in names { names += ["null"] }
        continue
      }
      return null
    }
    return null when names.is_empty()
    let ordered = collect {
      for rank in range(4) {
        for name in names { yield name when type_rank(name) == rank }
      }
    }
    return ordered.join(" | ")
  }
  null
}

pure yield_target(annotation: model.SignatureType) -> model.SignatureType? {
  if let .NamedType(path, args) = unwrap_type(annotation) {
    if path.len() == 1 and path[0] in ["Generator", "AsyncGenerator"] and !args.is_empty() { return args[0] }
  }
  null
}

pure function_needs_return(target: model.SignatureType) -> Bool {
  let inner = unwrap_type(target)
  return false when inner is .Assertion(_, _)
  if let .NamedType(path, args) = inner {
    if path.len() == 1 and args.is_empty() {
      return false when path[0] in ["void", "any", "undefined", "never"]
      return true
    }
    return true
  }
  if let .UnionType(parts) = inner {
    for part in parts {
      let item = unwrap_type(part)
      if let .NamedType(path, args) = item {
        return false when path.len() == 1 and args.is_empty() and path[0] in ["void", "any"]
      }
    }
    return true
  }
  true
}

pure member_duplicate_code(matches: List[model.MemberSite]) -> Str {
  if matches.len() == 2 {
    var getters = 0
    var setters = 0
    for member in matches {
      if member.kind == "get" { getters += 1 }
      if member.kind == "set" { setters += 1 }
    }
    return "" when getters == 1 and setters == 1
  }
  var methods = 0
  for member in matches { if member.kind == "method" { methods += 1 } }
  return "TS2393" when methods == matches.len()
  "TS2300"
}

type MemberTable = {members: List[Str], display: Str}

pure member_type_display(target: model.SignatureType, depth: Int) -> Str? {
  return null when depth > 8
  if let .ParenthesizedType(inner) = target { return member_type_display(inner, depth + 1) }
  if let .ArrayType(item) = target {
    guard let text = member_type_display(item, depth + 1) else { return null }
    return "(" + text + ")[]" when " | " in text
    return text + "[]"
  }
  if let .ReadonlyType(inner) = target {
    if let .ArrayType(item) = inner {
      guard let text = member_type_display(item, depth + 1) else { return null }
      return "readonly (" + text + ")[]" when " | " in text
      return "readonly " + text + "[]"
    }
    if let .TupleType(elements) = inner {
      guard let text = member_type_display(.TupleType(elements), depth + 1) else { return null }
      return "readonly " + text
    }
    return null
  }
  if let .TupleType(elements) = target {
    let parts: List[Str] = collect {
      for element in elements {
        guard let item = member_type_display(element.target, depth + 1) else { return null }
        var piece = item
        if element.marker == .RestElement { piece = "..." + piece } else if element.marker == .OptionalElement { piece = piece + "?" }
        yield piece
      }
    }
    return "[" + parts.join(", ") + "]"
  }
  if let .NamedType(path, args) = target {
    return null when path.len() != 1
    return path[0] when args.is_empty()
    if args.len() == 1 and (path[0] == "Array" or path[0] == "ReadonlyArray") {
      guard let text = member_type_display(args[0], depth + 1) else { return null }
      return "readonly " + text + "[]" when path[0] == "ReadonlyArray" and !(" | " in text)
      return text + "[]" when path[0] == "Array" and !(" | " in text)
    }
    let parts: List[Str] = collect {
      for argument in args {
        guard let text = member_type_display(argument, depth + 1) else { return null }
        yield text
      }
    }
    return path[0] + "<" + parts.join(", ") + ">"
  }
  null
}

# The declared interface whose members a receiver type exposes and the type text tsc shows for it: array and tuple receivers read Array (ReadonlyArray when readonly), primitive aliases read their wrapper interface, and named types read the interface of the same name.
pure member_table(global_env: environment.Environment, target: model.SignatureType) -> MemberTable? {
  let inner = unwrap_type(target)
  if inner is .ArrayType(_) or inner is .TupleType(_) or inner is .ReadonlyType(_) {
    let interface = if inner is .ReadonlyType(_) { "ReadonlyArray" } else { "Array" }
    guard let members = environment.complete_members(global_env, interface) else { return null }
    guard let display = member_type_display(target, 0) else { return null }
    return MemberTable(members:, display:)
  }
  if let .NamedType(path, _) = inner {
    return null when path.len() != 1
    var interface = path[0]
    for entry in wrapper_interfaces { if entry[0] == path[0] { interface = entry[1] } }
    guard let members = environment.complete_members(global_env, interface) else { return null }
    guard let display = member_type_display(inner, 0) else { return null }
    return MemberTable(members:, display:)
  }
  null
}

pure typed_name_type(context: scanner.CursorContext, name: Str, scopes: List[Int]) -> model.SignatureType? {
  var best = -1
  var found: model.SignatureType? = null
  for entry in context.typed_names {
    continue when entry.name != name
    continue unless chain_visible(entry.scopes, scopes)
    if entry.scopes.len() >= best { best = entry.scopes.len(); found = entry.target }
  }
  found
}

pure literal_type_display(target: model.SignatureType, depth: Int) -> Str? {
  return null when depth > 8
  if let .NamedType(path, args) = target {
    if path.len() == 1 and args.is_empty() and path[0] in ["number", "string", "boolean"] { return path[0] }
  }
  if let .ObjectType(members) = target {
    let parts: List[Str] = collect {
      for member in members {
        if let .TypedProperty(name, _, field) = member {
          guard let text = literal_type_display(field, depth + 1) else { return null }
          yield f"{name}: {text};"
        }
      }
    }
    return null when parts.is_empty()
    return "{ " + parts.join(" ") + " }"
  }
  null
}

pure literal_destructure_checks(pattern: model.Pattern, shape: model.SignatureType, file: model.FileId, out: List[model.Diagnostic], depth: Int) -> List[model.Diagnostic] {
  return out when depth > 8
  if let .ParenthesizedType(inner) = shape { return literal_destructure_checks(pattern, inner, file, out, depth + 1) }
  if let .ObjectPattern(properties, _) = pattern {
    guard shape is .ObjectType(_) else { return out }
    let members: List[model.InterfaceMember] = if let .ObjectType(found) = shape { found } else { [] }
    var result = out
    for property in properties {
      continue when property.rest or property.computed != null
      var key = property.key
      if key.starts_with("\"") or key.starts_with("'") {
        if key.byte_len() >= 2 { key = key.byte_slice(1, key.byte_len() - 2) }
      }
      var present = false
      var field: model.SignatureType? = null
      for member in members {
        if let .TypedProperty(name, _, target) = member {
          if name == key { present = true; field = target }
        }
      }
      if !present {
        guard let at = property.span else { continue }
        guard let display = literal_type_display(shape, 0) else { continue }
        result = [@result, model.Diagnostic(category: .Semantic, code: "TS2339", message: f"Property '{key}' does not exist on type '{display}'.", file:, span: at)]
        continue
      }
      if let known = field { result = literal_destructure_checks(property.target, known, file, result, depth + 1) }
    }
    return result
  }
  out
}

pure class_site_for(context: scanner.CursorContext, start: Int) -> model.ClassSite? {
  for site in context.class_sites { return site when site.start == start }
  null
}

pure class_site_named(context: scanner.CursorContext, name: Str, before: Int) -> model.ClassSite? {
  var found: model.ClassSite? = null
  var best = -1
  for site in context.class_sites {
    if site.name == name and site.start < before and site.start > best { best = site.start; found = site }
  }
  found
}

# Whether a class or one of its locally declared bases declares the member on the named side; null when the heritage chain leaves the file.
pure class_member_lookup(site: model.ClassSite, member: Str, static: Bool, context: scanner.CursorContext, depth: Int) -> Bool? {
  return null when depth > 8
  for item in site.members {
    return true when item.name == member and item.static == static
  }
  return false when member.starts_with("#") or site.base_text == ""
  return null when site.base == ""
  guard let parent = class_site_named(context, site.base, site.start) else { return null }
  class_member_lookup(parent, member, static, context, depth + 1)
}

# The member names a class exposes on the named side, including those of locally declared bases.
pure class_member_names(site: model.ClassSite, static: Bool, context: scanner.CursorContext, depth: Int) -> List[Str] {
  return [] when depth > 8
  var names: List[Str] = collect {
    for item in site.members {
      yield item.name when item.static == static
    }
  }
  return names when site.base == "" or site.base_text == ""
  guard let parent = class_site_named(context, site.base, site.start) else { return names }
  for name in class_member_names(parent, static, context, depth + 1) {
    if name not in names { names += [name] }
  }
  names
}

pure missing_member(file: model.FileId, span: model.Span, member: Str, display: Str, candidates: List[Str]) -> model.Diagnostic {
  if let suggestion = suggest.closest(member, candidates) {
    return model.Diagnostic(category: .Semantic, code: "TS2551", message: f"Property '{member}' does not exist on type '{display}'. Did you mean '{suggestion}'?", file:, span:)
  }
  model.Diagnostic(category: .Semantic, code: "TS2339", message: f"Property '{member}' does not exist on type '{display}'.", file:, span:)
}

pure class_display(site: model.ClassSite) -> Str {
  return site.name when site.type_parameters.is_empty()
  site.name + "<" + site.type_parameters.join(", ") + ">"
}

pure sort_diagnostics(items: List[model.Diagnostic]) -> List[model.Diagnostic] {
  var sorted: List[model.Diagnostic] = []
  for item in items {
    var at = sorted.len()
    var index = 0
    while index < sorted.len() {
      guard item.span.start >= sorted[index].span.start else {
        at = index
        break
      }
      index += 1
    }
    sorted = sorted[..at] + [item] + sorted[at..sorted.len()]
  }
  sorted
}

## Semantic diagnostics for one entry module decided after its statements are built.
export pure checks(source: model.Source, context: scanner.CursorContext, global_env: environment.Environment) -> List[model.Diagnostic] {
  let index = index_context(context)
  let values = value_candidates(index, global_env)
  let types = type_candidates(index, global_env)
  let found = collect {
    for site in context.assign_sites {
      if let resolved = resolved_immutable(site.name, site.scopes, index) {
        let code = immutable_code(resolved.kind)
        if code != "" { yield model.Diagnostic(category: .Semantic, code:, message: immutable_message(site.name, resolved.kind), file: source.id, span: site.span) }
        continue
      }
      continue when site.name in ["this", "super"]
      var covered = false
      for ref in context.value_refs { if ref.span.start == site.span.start { covered = true } }
      continue when covered
      continue when known_value_name(site.name, site.scopes, site.nested, index, global_env)
      if type_only_name(site.name, false, index, global_env) {
        yield type_only_diagnostic(source.id, site.span, written_name_text(source.text, site.span, site.name))
        continue
      }
      yield unknown_name(source.id, site.span, site.name, values, written_name_text(source.text, site.span, site.name))
    }
    for site in context.compare_sites {
      guard let left = expression_primitive(site.left, site.scopes, index) else { continue }
      guard let right = expression_primitive(site.right, site.scopes, index) else { continue }
      continue when primitives_overlap(left, right)
      yield model.Diagnostic(category: .Semantic, code: "TS2367", message: comparison_message(left, right), file: source.id, span: site.span)
    }
    for site in context.const_enum_sites {
      yield model.Diagnostic(category: .Semantic, code: "TS2474", message: "const enum member initializers must be constant expressions.", file: source.id, span: site.span)
    }
    for site in context.value_refs {
      continue when known_value_name(site.name, site.scopes, site.nested, index, global_env)
      if type_only_name(site.name, site.param, index, global_env) {
        yield type_only_diagnostic(source.id, site.span, written_name_text(source.text, site.span, site.name))
        continue
      }
      if site.shorthand {
        yield shorthand_unknown(source.id, site.span, site.name, written_name_text(source.text, site.span, site.name))
        continue
      }
      yield unknown_name(source.id, site.span, site.name, values, written_name_text(source.text, site.span, site.name))
    }
    for site in context.type_refs {
      continue when known_type_name(site, index, global_env)
      yield unknown_name(source.id, site.span, site.name, types)
    }
    for span in context.overload_errors {
      yield model.Diagnostic(category: .Semantic, code: "TS2394", message: "This overload signature is not compatible with its implementation signature.", file: source.id, span:)
    }
    for site in context.comma_sites {
      continue unless pure_expression(site.left)
      yield model.Diagnostic(category: .Semantic, code: "TS2695", message: "Left side of comma operator is unused and has no side effects.", file: source.id, span: site.span)
    }
    for site in context.delete_sites {
      continue unless delete_required(site, index)
      yield model.Diagnostic(category: .Semantic, code: "TS2790", message: "The operand of a 'delete' operator must be optional.", file: source.id, span: site.span)
    }
    for site in context.field_sites {
      yield model.Diagnostic(category: .Semantic, code: "TS7008", message: f"Member '{site.name}' implicitly has an 'any' type.", file: source.id, span: site.span)
    }
    for site in context.jump_sites {
      yield model.Diagnostic(category: .Semantic, code: "TS1107", message: "Jump target cannot cross function boundary.", file: source.id, span: site.span)
    }
    for site in context.implicit_any_sites {
      if site.kind == "variable" {
        yield model.Diagnostic(category: .Semantic, code: "TS7005", message: f"Variable '{site.name}' implicitly has an 'any' type.", file: source.id, span: site.span)
      } else {
        yield model.Diagnostic(category: .Semantic, code: "TS7006", message: f"Parameter '{site.name}' implicitly has an 'any' type.", file: source.id, span: site.span)
      }
    }
    for site in context.member_sites {
      let matches = [other for other in context.member_sites if other.name == site.name and other.static == site.static and other.owner == site.owner]
      continue when matches.len() < 2
      let code = member_duplicate_code(matches)
      continue when code == ""
      let message = if code == "TS2393" { "Duplicate function implementation." } else { f"Duplicate identifier '{site.name}'." }
      yield model.Diagnostic(category: .Semantic, code:, message:, file: source.id, span: site.span)
    }
    for site in context.member_accesses {
      guard let owner = class_site_for(context, site.owner) else { continue }
      var receiver = owner
      if site.from_super {
        continue when owner.base == ""
        guard let parent = class_site_named(context, owner.base, owner.start) else { continue }
        receiver = parent
      }
      guard let known = class_member_lookup(receiver, site.member, site.static, context, 0) else { continue }
      continue when known
      continue when !site.static and environment.member_known(global_env, "Object", site.member)
      continue when site.static and environment.member_known(global_env, "Function", site.member)
      let display = if site.from_super {
        if site.static { "typeof " + receiver.name } else { owner.base_text }
      } else if site.static {
        "typeof " + owner.name
      } else {
        class_display(owner)
      }
      yield missing_member(source.id, site.span, site.member, display, class_member_names(receiver, site.static, context, 0))
    }
    for site in context.literal_patterns {
      for item in literal_destructure_checks(site.pattern, site.shape, source.id, [], 0) { yield item }
    }
    for site in context.name_members {
      guard let receiver = typed_name_type(context, site.name, site.scopes) else { continue }
      guard let table = member_table(global_env, receiver) else { continue }
      continue when site.member in table.members
      continue when environment.member_known(global_env, "Object", site.member)
      var candidates = table.members
      for name in environment.members_of(global_env, "Object") ?? [] {
        if name not in candidates { candidates += [name] }
      }
      yield missing_member(source.id, site.span, site.member, table.display, candidates)
    }
    for site in context.return_sites {
      guard let annotation = site.annotation else { continue }
      guard let target = if site.kind == "yield" { yield_target(annotation) } else if site.kind == "return" and !site.generator { annotation } else { null } else { continue }
      continue when allows_undefined(target)
      guard let display = format_type(target) else { continue }
      yield model.Diagnostic(category: .Semantic, code: "TS2322", message: f"Type 'undefined' is not assignable to type '{display}'.", file: source.id, span: site.span)
    }
    for site in context.function_sites {
      continue unless function_needs_return(site.result)
      var returned = false
      for ret in context.return_sites {
        if ret.kind in ["return", "value"] and ret.owner == site.body_start { returned = true }
      }
      continue when returned
      yield model.Diagnostic(category: .Semantic, code: "TS2355", message: "A function whose declared type is neither 'undefined', 'void', nor 'any' must return a value.", file: source.id, span: site.span)
    }
    for site in context.value_decls {
      let code = duplicate_code(site, index.decls.get(site.name) ?? [])
      continue when code == ""
      yield model.Diagnostic(category: .Semantic, code:, message: duplicate_message(code, site.name), file: source.id, span: site.span)
    }
    for site in context.type_decls {
      let code = type_duplicate_code(site, context.type_decls)
      continue when code == ""
      yield model.Diagnostic(category: .Semantic, code:, message: duplicate_message(code, site.name), file: source.id, span: site.span)
    }
  }
  sort_diagnostics(found)
}
