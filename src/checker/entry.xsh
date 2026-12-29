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

# A double-quoted literal spelling that decodes back to text.
pure quoted_raw(text: Str) -> Str {
  "\"" + constants.escaped_text(text) + "\""
}

# A fresh literal's type widened for a mutable position: scalar literals become their primitive and object fields and array items widen recursively.
pure widened_literal(target: model.SignatureType) -> model.SignatureType {
  if let .LiteralTypeNode(literal) = target {
    if let .NumberLiteral(_) = literal { return .NamedType(["number"], []) }
    if let .StringLiteral(_) = literal { return .NamedType(["string"], []) }
    if let .BooleanLiteral(_) = literal { return .NamedType(["boolean"], []) }
    return target
  }
  if let .UnionType(parts) = target {
    var out: List[model.SignatureType] = []
    for part in parts {
      let mapped = widened_literal(part)
      var duplicate = false
      for existing in out {
        if existing == mapped { duplicate = true }
      }
      if !duplicate { out += [mapped] }
    }
    return out[0] when out.len() == 1
    return .UnionType(out)
  }
  if let .ArrayType(inner) = target { return .ArrayType(widened_literal(inner)) }
  if let .ObjectType(members) = target {
    let out: model.TypeMembers = collect {
      for member in members {
        if let .TypedProperty(name, optional, field) = member {
          yield .TypedProperty(name, optional, widened_literal(field))
        } else {
          yield member
        }
      }
    }
    return .ObjectType(out)
  }
  target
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

# The written names of an object type literal's members in declaration order.
pure object_member_names(members: model.TypeMembers) -> List[Str] {
  collect {
    for member in members {
      if let .TypedProperty(name, _, _) = member { yield name }
      if let .RequiredProperty(property) = member { yield property.name }
      if let .OptionalProperty(property) = member { yield property.name }
      if let .LiteralProperty(name, _, _) = member { yield name }
      if let .MethodSignature(name, _) = member { yield name }
      if let .OptionalMethod(name, _) = member { yield name }
      if let .Accessor(name, _, _) = member { yield name }
      if let .ReadonlyMember(inner) = member {
        if let .TypedProperty(name, _, _) = inner { yield name }
        if let .RequiredProperty(property) = inner { yield property.name }
        if let .OptionalProperty(property) = inner { yield property.name }
      }
    }
  }
}

# The property names a `keyof` operand names, and the object type an indexed access reads: both must be object type literals the entry checker can evaluate.
pure keyed_source_keys(index: model.SignatureType) -> List[Str]? {
  if let .KeyOf(operand) = unwrap_type(index) {
    if let .ObjectType(members) = unwrap_type(operand) { return object_member_names(members) }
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

# The members and display text a named receiver exposes: first the declared global interface environment, then the declared interface templates, aliases and object types in scope (a module's own and imported declarations).
pure member_names_of(receiver: model.SignatureType, scope: DeclaredScope, global_env: environment.Environment) -> MemberTable? {
  if let .NamedType(path, arguments) = receiver {
    if path.len() == 1 and arguments.is_empty() and (scope.interfaces.get(path[0]) is Ok(_) or scope.aliases.get(path[0]) is Ok(_)) {
      let normalized = declared_normalize(receiver, scope, 0)
      guard let fields = declared_fields(normalized, scope, 0) else { return null }
      let display = member_type_display(receiver, 0) ?? declared_type_text(normalized, scope, 0)
      return MemberTable(members: [field.name for field in fields], display:)
    }
  }
  if let table = member_table(global_env, receiver) { return table }
  let normalized = declared_normalize(receiver, scope, 0)
  guard let fields = declared_fields(normalized, scope, 0) else { return null }
  let display = member_type_display(receiver, 0) ?? declared_type_text(normalized, scope, 0)
  MemberTable(members: [field.name for field in fields], display:)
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
        } else if let .RequiredProperty(property) = member {
          yield f"{property.name}: {type_ref_display(property.target)};"
        } else if let .OptionalProperty(property) = member {
          yield f"{property.name}?: {type_ref_display(property.target)};"
        } else if let .LiteralProperty(name, optional, literal) = member {
          guard let text = literal_primitive_display(literal) else { return null }
          yield f"{name}{if optional { "?" } else { "" }}: {text};"
        } else if let .ReadonlyMember(inner) = member {
          if let .RequiredProperty(property) = inner { yield f"{property.name}: {type_ref_display(property.target)};" }
        }
      }
    }
    return null when parts.is_empty()
    return "{ " + parts.join(" ") + " }"
  }
  null
}

pure type_ref_display(ref: model.TypeRef) -> Str {
  return ref.name when ref.argument == ""
  ref.name + "<" + ref.argument + ">"
}

pure literal_primitive_display(literal: model.LiteralType) -> Str? {
  if let .StringLiteral(raw) = literal { return raw }
  if let .NumberLiteral(raw) = literal { return raw }
  if let .BooleanLiteral(flag) = literal { return if flag { "true" } else { "false" } }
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

# Where a destructuring pattern's element type comes from: an initializer expression, an
# annotation type, an expression whose scalar literals widen to their primitive type, a string's
# character type, or an unknown source that suppresses further checks.
enum DestructSource { UnknownSource, ExprSource(model.ValueExpression), WidenedSource(model.ValueExpression), TypeSource(model.SignatureType), CharSource }

pure destruct_display(source: DestructSource, context: scanner.CursorContext, scopes: List[Int], depth: Int) -> Str? {
  return null when depth > 8
  if let .UnknownSource = source { return null }
  if let .CharSource = source { return "string" }
  if let .ExprSource(value) = source {
    if let .ParenthesizedValue(inner) = value { return destruct_display(.ExprSource(inner), context, scopes, depth + 1) }
    if let .Scalar(literal) = value {
      if let .StringLiteral(_) = literal { return null }
      if let .NumberLiteral(raw) = literal { return raw }
      if let .BooleanLiteral(flag) = literal { return if flag { "true" } else { "false" } }
      return "null"
    }
    if let .ReadName(name) = value {
      return "undefined" when name == "undefined"
      if let known = typed_name_type(context, name, scopes) { return destruct_display(.TypeSource(known), context, scopes, depth + 1) }
    }
    if let .ArrayLiteral(_, _) = value { return null }
    if let .Indexed(base, index) = value {
      let index_at = if let .Scalar(.NumberLiteral(raw)) = index { raw.parse_int() ?? 0 } else { 0 }
      return destruct_display(destruct_element(.ExprSource(base), index_at, context, scopes, depth + 1), context, scopes, depth + 1)
    }
    return null
  }
  if let .WidenedSource(value) = source {
    if let .ParenthesizedValue(inner) = value { return destruct_display(.WidenedSource(inner), context, scopes, depth + 1) }
    if let .Scalar(literal) = value {
      if let .StringLiteral(_) = literal { return null }
      if let .NumberLiteral(_) = literal { return "number" }
      if let .BooleanLiteral(_) = literal { return "boolean" }
      return "null"
    }
    if let .ArrayLiteral(_, _) = value { return null }
    return destruct_display(.ExprSource(value), context, scopes, depth + 1)
  }
  if let .TypeSource(target) = source {
    if let .ParenthesizedType(inner) = target { return destruct_display(.TypeSource(inner), context, scopes, depth + 1) }
    if let .ReadonlyType(inner) = target { return destruct_display(.TypeSource(inner), context, scopes, depth + 1) }
    if let .ArrayType(_) = target { return null }
    if let .TupleType(_) = target { return null }
    if let .NamedType(path, args) = target {
      return null when path.len() != 1
      let name = path[0]
      if name in ["number", "boolean", "bigint", "symbol", "object", "unknown", "null", "undefined"] { return name }
      if name == "Array" or name == "ReadonlyArray" { return null when args.len() == 1 }
      return null
    }
  }
  null
}

pure destruct_element(source: DestructSource, index: Int, context: scanner.CursorContext, scopes: List[Int], depth: Int) -> DestructSource {
  return .UnknownSource when depth > 8
  if let .UnknownSource = source { return source }
  if let .CharSource = source { return source }
  if let .ExprSource(value) = source {
    if let .ParenthesizedValue(inner) = value { return destruct_element(.ExprSource(inner), index, context, scopes, depth + 1) }
    if let .ArrayLiteral(elements, _) = value {
      return .WidenedSource(elements[index]) when index >= 0 and index < elements.len()
      return .TypeSource(.NamedType(["undefined"], []))
    }
    if let .ReadName(name) = value {
      if let known = typed_name_type(context, name, scopes) { return destruct_element(.TypeSource(known), index, context, scopes, depth + 1) }
    }
    return .UnknownSource
  }
  if let .WidenedSource(value) = source {
    if let .ArrayLiteral(elements, _) = value {
      return .WidenedSource(elements[index]) when index >= 0 and index < elements.len()
      return .TypeSource(.NamedType(["undefined"], []))
    }
    return destruct_element(.ExprSource(value), index, context, scopes, depth + 1)
  }
  if let .TypeSource(target) = source {
    if let .ParenthesizedType(inner) = target { return destruct_element(.TypeSource(inner), index, context, scopes, depth + 1) }
    if let .ReadonlyType(inner) = target { return destruct_element(.TypeSource(inner), index, context, scopes, depth + 1) }
    if let .ArrayType(item) = target { return .TypeSource(item) }
    if let .TupleType(elements) = target {
      return .TypeSource(elements[index].target) when index >= 0 and index < elements.len()
      return .TypeSource(.NamedType(["undefined"], []))
    }
    if let .NamedType(path, args) = target {
      return .UnknownSource when path.len() != 1
      return .CharSource when path[0] == "string"
      if (path[0] == "Array" or path[0] == "ReadonlyArray") and args.len() == 1 { return .TypeSource(args[0]) }
    }
  }
  .UnknownSource
}

type IterableWalk = {at: Int, diagnostics: List[model.Diagnostic]}

pure iterable_pattern_walk(pattern: model.Pattern, source: DestructSource, starts: List[Int], at: Int, file: model.FileId, context: scanner.CursorContext, scopes: List[Int], depth: Int) -> IterableWalk {
  return IterableWalk(at:, diagnostics: []) when depth > 12
  if let .ArrayPattern(elements, _) = pattern {
    var pos = at
    var start = -1
    if pos < starts.len() { start = starts[pos]; pos += 1 }
    var diagnostics: List[model.Diagnostic] = []
    if start >= 0 {
      if let display = destruct_display(source, context, scopes, 0) {
        diagnostics += [model.Diagnostic(category: .Semantic, code: "TS2488", message: f"Type '{display}' must have a '[Symbol.iterator]()' method that returns an iterator.", file:, span: model.Span(start:, end: start + 1))]
      }
    }
    for index in range(elements.len()) {
      guard let sub = elements[index].target else { continue }
      let element = destruct_element(source, index, context, scopes, 0)
      let walked = iterable_pattern_walk(sub, element, starts, pos, file, context, scopes, depth + 1)
      pos = walked.at
      for item in walked.diagnostics { diagnostics += [item] }
    }
    return IterableWalk(at: pos, diagnostics:)
  }
  if let .ObjectPattern(properties, _) = pattern {
    var pos = at
    var diagnostics: List[model.Diagnostic] = []
    for property in properties {
      let walked = iterable_pattern_walk(property.target, .UnknownSource, starts, pos, file, context, scopes, depth + 1)
      pos = walked.at
      for item in walked.diagnostics { diagnostics += [item] }
    }
    return IterableWalk(at: pos, diagnostics:)
  }
  IterableWalk(at:, diagnostics: [])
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

pure class_site_field(site: model.ClassSite, name: Str, static: Bool, context: scanner.CursorContext, depth: Int) -> model.ClassFieldType? {
  return null when depth > 8
  for field in site.fields {
    return field when field.name == name and field.static == static
  }
  if site.base != "" {
    if let parent = class_site_named(context, site.base, site.start) {
      return class_site_field(parent, name, static, context, depth + 1)
    }
  }
  null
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

# ---------- declared interface model for entry attribute checks ----------

type DeclaredScope = {interfaces: Map[model.InterfaceTemplate], aliases: Map[model.AliasDeclaration]}

type DeclaredField = {name: Str, optional: Bool, target: model.SignatureType}

pure declared_scope(context: scanner.CursorContext, templates: List[model.AmbientTemplateSite], aliases_list: List[model.AmbientAliasSite]) -> DeclaredScope {
  var interfaces: Map[model.InterfaceTemplate] = {}
  var aliases: Map[model.AliasDeclaration] = {}
  for site in templates {
    let key = if site.path.is_empty() { site.name } else { site.path.join(".") + "." + site.name }
    interfaces[key] = site.template
  }
  for site in aliases_list {
    let key = if site.path.is_empty() { site.name } else { site.path.join(".") + "." + site.name }
    aliases[key] = site.alias
  }
  for site in context.ambient_templates {
    let key = if site.path.is_empty() { site.name } else { site.path.join(".") + "." + site.name }
    interfaces[key] = site.template
  }
  for site in context.ambient_aliases {
    let key = if site.path.is_empty() { site.name } else { site.path.join(".") + "." + site.name }
    aliases[key] = site.alias
  }
  DeclaredScope(interfaces:, aliases:)
}

# The written type parameters of a declared generic type, displayed as tsc writes them inside angle brackets; null when the name is not generic here, and a local declaration shadows a global generic.
type GenericArity = {display: Str, total: Int, required: Int}

pure generic_arity_of(scope: DeclaredScope, global_env: environment.Environment, name: Str) -> GenericArity? {
  if let Ok(template) = scope.interfaces.get(name) {
    return null when template.parameters.is_empty()
    var required = 0
    for parameter in template.parameters { required += 1 when parameter.fallback == null }
    return GenericArity(display: [parameter.name for parameter in template.parameters].join(", "), total: template.parameters.len(), required:)
  }
  if let Ok(alias) = scope.aliases.get(name) {
    return null when alias.type_parameters.is_empty()
    var required = 0
    for parameter in alias.type_parameters { required += 1 when parameter.fallback == null }
    return GenericArity(display: [parameter.name for parameter in alias.type_parameters].join(", "), total: alias.type_parameters.len(), required:)
  }
  if let Ok(found) = global_env.type_generics.get(name) {
    return null when found == ""
    let total = found.split(", ").len()
    return GenericArity(display: found, total:, required: global_env.type_required.get(name) ?? total)
  }
  null
}

pure generic_arity_diagnostics(source: model.Source, context: scanner.CursorContext, scope: DeclaredScope, global_env: environment.Environment) -> List[model.Diagnostic] {
  collect {
    for site in context.type_refs {
      continue when site.param
      guard let arity = generic_arity_of(scope, global_env, site.name) else { continue }
      let provided = if site.argument_count < 0 { 0 } else { site.argument_count }
      if arity.required == arity.total {
        continue when provided == arity.total
        yield model.Diagnostic(category: .Semantic, code: "TS2314", message: f"Generic type '{site.name}<{arity.display}>' requires {arity.total} type argument(s).", file: source.id, span: site.span)
        continue
      }
      continue when provided >= arity.required and provided <= arity.total
      yield model.Diagnostic(category: .Semantic, code: "TS2707", message: f"Generic type '{site.name}<{arity.display}>' requires between {arity.required} and {arity.total} type arguments.", file: source.id, span: site.span)
    }
  }
}

pure scope_template(scope: DeclaredScope, name: Str) -> model.InterfaceTemplate? {
  if let Ok(found) = scope.interfaces.get(name) { return found }
  null
}

pure any_signature() -> model.SignatureType {
  .NamedType(["any"], [])
}

pure declared_argument(argument: Str) -> model.SignatureType {
  .NamedType([argument], [])
}

pure declared_ref(ref: model.TypeRef) -> model.SignatureType {
  guard ref.argument == "" else { return .NamedType([ref.name], [declared_argument(ref.argument)]) }
  .NamedType([ref.name], [])
}

pure declared_word(target: model.SignatureType) -> Str {
  if let .NamedType(path, arguments) = target {
    return path[0] when path.len() == 1 and arguments.is_empty()
  }
  ""
}

pure put_field(fields: List[DeclaredField], field: DeclaredField) -> List[DeclaredField] {
  let existing = [i for i in range(fields.len()) if fields[i].name == field.name]
  return fields + [field] when existing.is_empty()
  let out: List[DeclaredField] = collect {
    for i in range(fields.len()) {
      if i == existing[0] { yield field } else { yield fields[i] }
    }
  }
  out
}

pure field_lookup(fields: List[DeclaredField], name: Str) -> DeclaredField? {
  for field in fields {
    return field when field.name == name
  }
  null
}

pure signature_of(signature: model.Signature) -> model.SignatureType {
  .FunctionType(signature.type_parameters, signature.parameters, signature.result)
}

pure member_fields(members: model.TypeMembers, depth: Int) -> List[DeclaredField]? {
  return null when depth > 10
  var fields: List[DeclaredField] = []
  for member in members {
    var item = member
    while true {
      if let .ReadonlyMember(inner) = item {
        item = inner
        continue
      }
      break
    }
    if let .RequiredProperty(property) = item {
      fields = put_field(fields, DeclaredField(name: property.name, optional: false, target: declared_ref(property.target)))
      continue
    }
    if let .OptionalProperty(property) = item {
      fields = put_field(fields, DeclaredField(name: property.name, optional: true, target: declared_ref(property.target)))
      continue
    }
    if let .LiteralProperty(name, optional, literal) = item {
      fields = put_field(fields, DeclaredField(name:, optional:, target: .LiteralTypeNode(literal)))
      continue
    }
    if let .TypedProperty(name, optional, target) = item {
      fields = put_field(fields, DeclaredField(name:, optional:, target:))
      continue
    }
    if let .MethodSignature(name, signature) = item {
      fields = put_field(fields, DeclaredField(name:, optional: false, target: signature_of(signature)))
      continue
    }
    if let .OptionalMethod(name, signature) = item {
      fields = put_field(fields, DeclaredField(name:, optional: true, target: signature_of(signature)))
      continue
    }
    return null
  }
  fields
}

pure template_fields(template: model.InterfaceTemplate, scope: DeclaredScope, depth: Int) -> List[DeclaredField]? {
  return null when depth > 10
  var fields: List[DeclaredField] = []
  for base in template.bases {
    guard let inherited = declared_fields(base, scope, depth + 1) else { return null }
    for field in inherited { fields = put_field(fields, field) }
  }
  guard let own = member_fields(template.members, depth + 1) else { return null }
  for field in own { fields = put_field(fields, field) }
  fields
}

pure declared_fields(target: model.SignatureType, scope: DeclaredScope, depth: Int) -> List[DeclaredField]? {
  return null when depth > 10
  if let .ParenthesizedType(inner) = target { return declared_fields(inner, scope, depth + 1) }
  if let .ReadonlyType(inner) = target { return declared_fields(inner, scope, depth + 1) }
  if let .ObjectType(members) = target { return member_fields(members, depth + 1) }
  if let .NamedType(path, arguments) = target {
    if path.len() == 1 and arguments.is_empty() {
      let name = path[0]
      if let Ok(alias) = scope.aliases.get(name) { return declared_fields(alias.target, scope, depth + 1) }
      if let Ok(template) = scope.interfaces.get(name) { return template_fields(template, scope, depth + 1) }
    }
  }
  null
}

pure object_of(members: model.TypeMembers) -> model.SignatureType {
  .ObjectType(members)
}

pure normalized_object(fields: List[DeclaredField], scope: DeclaredScope, depth: Int) -> model.SignatureType {
  let members: model.TypeMembers = collect {
    for field in fields {
      yield .TypedProperty(field.name, field.optional, declared_normalize(field.target, scope, depth + 1))
    }
  }
  object_of(members)
}

pure declared_normalize(target: model.SignatureType, scope: DeclaredScope, depth: Int) -> model.SignatureType {
  return any_signature() when depth > 10
  if let .ParenthesizedType(inner) = target { return declared_normalize(inner, scope, depth + 1) }
  if let .ReadonlyType(inner) = target { return declared_normalize(inner, scope, depth + 1) }
  return target when target is .LiteralTypeNode(_) or target is .ThisType
  if let .ArrayType(inner) = target { return .ArrayType(declared_normalize(inner, scope, depth + 1)) }
  if let .UnionType(parts) = target {
    let out = [declared_normalize(part, scope, depth + 1) for part in parts]
    for item in out { return any_signature() when declared_word(item) == "any" }
    return .UnionType(out)
  }
  if let .FunctionType(type_parameters, parameters, result) = target {
    let normalized = [model.Parameter(name: parameter.name, kind: parameter.kind, target: declared_normalize(parameter.target, scope, depth + 1)) for parameter in parameters]
    return .FunctionType(type_parameters, normalized, declared_normalize(result, scope, depth + 1))
  }
  if let .ObjectType(members) = target {
    guard let fields = member_fields(members, depth + 1) else { return any_signature() }
    return normalized_object(fields, scope, depth + 1)
  }
  if let .NamedType(path, arguments) = target {
    if path.len() == 1 {
      let name = path[0]
      if name in ["any", "unknown", "string", "number", "boolean", "symbol", "bigint", "object", "never", "void", "undefined", "null"] { return target }
      if name == "true" or name == "false" { return .LiteralTypeNode(.BooleanLiteral(name == "true")) }
      if name == "Array" or name == "ReadonlyArray" {
        let inner: model.SignatureType = if arguments.len() == 1 { declared_normalize(arguments[0], scope, depth + 1) } else { any_signature() }
        return .ArrayType(inner)
      }
      if arguments.is_empty() {
        if let Ok(alias) = scope.aliases.get(name) { return declared_normalize(alias.target, scope, depth + 1) }
        if let Ok(template) = scope.interfaces.get(name) {
          guard let fields = template_fields(template, scope, depth + 1) else { return any_signature() }
          return normalized_object(fields, scope, depth + 1)
        }
      }
    }
    return any_signature()
  }
  any_signature()
}

# The written form of a declared type for unresolved-op reasons: named types and arrays keep their spelling, other forms get a short kind word.
pure declared_name_text(target: model.SignatureType) -> Str {
  if let .NamedType(path, arguments) = target {
    let head = path.join(".")
    return head when arguments.is_empty()
    return head + "<" + [declared_name_text(argument) for argument in arguments].join(", ") + ">"
  }
  if let .ParenthesizedType(inner) = target { return "(" + declared_name_text(inner) + ")" }
  if let .ReadonlyType(inner) = target { return "readonly " + declared_name_text(inner) }
  if let .ArrayType(inner) = target { return declared_name_text(inner) + "[]" }
  if let .UnionType(parts) = target { return [declared_name_text(part) for part in parts].join(" | ") }
  if let .IntersectionType(parts) = target { return [declared_name_text(part) for part in parts].join(" & ") }
  if let .FunctionType(_, _, _) = target { return "function type" }
  if let .ConstructorType(_, _, _, _) = target { return "constructor type" }
  if let .ObjectType(_) = target { return "object type" }
  if let .TupleType(_) = target { return "tuple type" }
  if let .KeyOf(_) = target { return "keyof type" }
  if let .IndexedAccess(_, _) = target { return "indexed access type" }
  if let .MappedType(_) = target { return "mapped type" }
  if let .ConditionalType(_, _, _, _) = target { return "conditional type" }
  if let .TypeQuery(_, _) = target { return "typeof type" }
  "type expression"
}

# The declared shapes declared_normalize would collapse to any: each reason names the type or member form the declared scope cannot model.
pure declared_unmodeled(target: model.SignatureType, scope: DeclaredScope, depth: Int) -> List[Str] {
  return ["recursion depth"] when depth > 10
  if let .ParenthesizedType(inner) = target { return declared_unmodeled(inner, scope, depth + 1) }
  if let .ReadonlyType(inner) = target { return declared_unmodeled(inner, scope, depth + 1) }
  return [] when target is .LiteralTypeNode(_)
  if let .ArrayType(inner) = target { return declared_unmodeled(inner, scope, depth + 1) }
  if let .UnionType(parts) = target {
    return collect {
      for part in parts {
        for reason in declared_unmodeled(part, scope, depth + 1) {
          yield reason unless reason in ["recursion depth"]
        }
      }
    }
  }
  if let .FunctionType(_, parameters, result) = target {
    return collect {
      for parameter in parameters {
        for reason in declared_unmodeled(parameter.target, scope, depth + 1) {
          yield reason unless reason in ["recursion depth"]
        }
      }
      for reason in declared_unmodeled(result, scope, depth + 1) {
        yield reason unless reason in ["recursion depth"]
      }
    }
  }
  if let .ObjectType(members) = target {
    guard let fields = member_fields(members, depth + 1) else { return ["object member form"] }
    return collect {
      for field in fields {
        for reason in declared_unmodeled(field.target, scope, depth + 1) {
          yield reason unless reason in ["recursion depth"]
        }
      }
    }
  }
  if let .NamedType(path, arguments) = target {
    if path.len() == 1 {
      let name = path[0]
      if arguments.is_empty() and name in ["any", "unknown", "string", "number", "boolean", "symbol", "bigint", "object", "never", "void", "undefined", "null", "true", "false"] { return [] }
      if name == "Array" or name == "ReadonlyArray" {
        return declared_unmodeled(arguments[0], scope, depth + 1) when arguments.len() == 1
        return [f"'{name}' with {arguments.len()} type arguments"]
      }
      if arguments.is_empty() {
        if let Ok(alias) = scope.aliases.get(name) { return declared_unmodeled(alias.target, scope, depth + 1) }
        if let Ok(template) = scope.interfaces.get(name) {
          guard let fields = template_fields(template, scope, depth + 1) else { return [f"interface '{name}' with an unmodeled member"] }
          return collect {
            for field in fields {
              for reason in declared_unmodeled(field.target, scope, depth + 1) {
                yield reason unless reason in ["recursion depth"]
              }
            }
          }
        }
      }
    }
    return [f"type '{declared_name_text(target)}'"]
  }
  [f"type form '{declared_name_text(target)}'"]
}

pure literal_equal(left: model.LiteralType, right: model.LiteralType) -> Bool {
  if let .StringLiteral(a) = left {
    if let .StringLiteral(b) = right { return (constants.decoded_string(a) ?? a) == (constants.decoded_string(b) ?? b) }
    return false
  }
  if let .NumberLiteral(a) = left {
    if let .NumberLiteral(b) = right {
      return true when a == b
      if let Ok(x) = a.parse_float() {
        if let Ok(y) = b.parse_float() { return x == y }
      }
      return true
    }
    return false
  }
  if let .BooleanLiteral(a) = left {
    if let .BooleanLiteral(b) = right { return a == b }
    return false
  }
  right is .NullLiteral
}

pure literal_assignable(literal: model.LiteralType, target: model.SignatureType) -> Bool {
  if let .LiteralTypeNode(want) = target { return literal_equal(literal, want) }
  let word = declared_word(target)
  if let .StringLiteral(_) = literal { return word == "string" }
  if let .NumberLiteral(_) = literal { return word == "number" }
  if let .BooleanLiteral(_) = literal { return word == "boolean" }
  word == "null" or word == "any" or word == "unknown"
}

pure field_effective_target(field: DeclaredField, scope: DeclaredScope) -> model.SignatureType {
  let target = declared_normalize(field.target, scope, 0)
  return .UnionType([target, .NamedType(["undefined"], [])]) when field.optional
  target
}

pure declared_function_assignable(source_parameters: List[model.Parameter], source_result: model.SignatureType, target_parameters: List[model.Parameter], target_result: model.SignatureType, scope: DeclaredScope, depth: Int) -> Bool {
  var accepts = 0
  var finite = true
  for parameter in target_parameters {
    if parameter.kind == .RestParameter { finite = false; continue }
    continue when parameter.kind == .ThisParameter
    accepts += 1
  }
  var required = 0
  for parameter in source_parameters {
    if parameter.kind == .RequiredParameter { required += 1 }
  }
  return false when finite and required > accepts
  var position = 0
  for target_parameter in target_parameters {
    continue when target_parameter.kind == .ThisParameter
    break when target_parameter.kind == .RestParameter
    break when position >= source_parameters.len()
    let source_parameter = source_parameters[position]
    position += 1
    if source_parameter.kind == .RequiredParameter and target_parameter.kind == .RequiredParameter {
      return false when !declared_assignable(target_parameter.target, source_parameter.target, scope, depth + 1)
    }
  }
  let result_word = declared_word(target_result)
  return true when result_word == "void" or result_word == "any" or result_word == "unknown"
  declared_assignable(source_result, target_result, scope, depth + 1)
}

pure declared_assignable(source: model.SignatureType, target: model.SignatureType, scope: DeclaredScope, depth: Int) -> Bool {
  return true when depth > 16
  return source is .ThisType when target is .ThisType
  return false when source is .ThisType
  let tw = declared_word(target)
  let sw = declared_word(source)
  if tw == "any" or tw == "unknown" or sw == "never" or sw == "any" or sw == "unknown" { return true }
  if let .UnionType(parts) = source {
    for part in parts {
      return false when !declared_assignable(part, target, scope, depth + 1)
    }
    return true
  }
  if let .UnionType(parts) = target {
    for part in parts {
      return true when declared_assignable(source, part, scope, depth + 1)
    }
    return false
  }
  if let .ArrayType(target_item) = target {
    if let .ArrayType(source_item) = source { return declared_assignable(source_item, target_item, scope, depth + 1) }
    return false
  }
  if let .FunctionType(_, target_parameters, target_result) = target {
    if let .FunctionType(_, source_parameters, source_result) = source {
      return declared_function_assignable(source_parameters, source_result, target_parameters, target_result, scope, depth + 1)
    }
    return false
  }
  if target is .ObjectType(_) {
    return false unless source is .ObjectType(_)
    guard let target_fields = declared_fields(target, scope, 0) else { return true }
    guard let source_fields = declared_fields(source, scope, 0) else { return true }
    for field in target_fields {
      if let found = field_lookup(source_fields, field.name) {
        return false when !declared_assignable(field_effective_target(found, scope), field_effective_target(field, scope), scope, depth + 1)
      } else if !field.optional {
        return false
      }
    }
    return true
  }
  if tw == "object" {
    return source is .ObjectType(_) or source is .ArrayType(_) or source is .FunctionType(_, _, _) or sw == "object"
  }
  if let .LiteralTypeNode(literal) = source { return literal_assignable(literal, target) }
  return false when target is .LiteralTypeNode(_)
  return false when sw == "" or tw == ""
  return true when sw == tw
  return true when sw == "undefined" and tw == "void"
  false
}

pure declared_display(target: model.SignatureType) -> Str {
  let word = declared_word(target)
  return word when word != ""
  if let .LiteralTypeNode(literal) = target {
    if let .StringLiteral(raw) = literal { return "\"" + (constants.decoded_string(raw) ?? raw) + "\"" }
    if let .NumberLiteral(raw) = literal { return raw }
    if let .BooleanLiteral(flag) = literal { return if flag { "true" } else { "false" } }
    return "null"
  }
  if let .UnionType(parts) = target { return [declared_display(part) for part in parts].join(" | ") }
  if let .ArrayType(inner) = target { return declared_display(inner) + "[]" }
  return "object" when target is .ObjectType(_)
  return "function" when target is .FunctionType(_, _, _)
  "any"
}

pure union_with_undefined(found: model.SignatureType) -> model.SignatureType {
  if let .UnionType(parts) = found { return .UnionType(parts + [.NamedType(["undefined"], [])]) }
  .UnionType([found, .NamedType(["undefined"], [])])
}

pure strip_nullish(target: model.SignatureType) -> model.SignatureType {
  if let .UnionType(parts) = target {
    let out = [part for part in parts if !(declared_word(part) in ["undefined", "null"])]
    return out[0] when out.len() == 1
    return target when out.is_empty()
    return .UnionType(out)
  }
  target
}

pure entry_typed_scope(context: scanner.CursorContext, name: Str, scopes: List[Int]) -> model.SignatureType? {
  var best = -1
  var found: model.SignatureType? = null
  for entry in context.typed_names {
    continue when entry.name != name
    continue unless chain_visible(entry.scopes, scopes)
    if entry.scopes.len() > best {
      best = entry.scopes.len()
      found = entry.target
    }
  }
  for binding in context.bindings {
    continue when binding.name != name
    continue unless chain_visible(binding.scopes, scopes)
    return null when binding.scopes.len() > best
  }
  found
}

pure number_like(target: model.SignatureType) -> Bool {
  if let .LiteralTypeNode(.NumberLiteral(_)) = target { return true }
  declared_word(target) == "number"
}

pure string_like(target: model.SignatureType) -> Bool {
  if let .LiteralTypeNode(.StringLiteral(_)) = target { return true }
  declared_word(target) == "string"
}

pure jsx_value_type(expression: model.ValueExpression, context: scanner.CursorContext, scopes: List[Int], index: EntryIndex, scope: DeclaredScope, depth: Int) -> model.SignatureType? {
  return null when depth > 16
  if let .ParenthesizedValue(inner) = expression { return jsx_value_type(inner, context, scopes, index, scope, depth + 1) }
  if let .NonNull(inner) = expression {
    if let found = jsx_value_type(inner, context, scopes, index, scope, depth + 1) { return strip_nullish(found) }
    return null
  }
  if let .AsExpression(inner, target) = expression {
    if target == .NamedType(["const"], []) { return jsx_value_type(inner, context, scopes, index, scope, depth + 1) }
    return declared_normalize(target, scope, 0)
  }
  if let .Scalar(literal) = expression { return .LiteralTypeNode(literal) }
  if let .Negate(_) = expression { return .NamedType(["boolean"], []) }
  if let .Unary(operator, _) = expression {
    return .NamedType(["undefined"], []) when operator == .VoidOperator
    if let found = literal_expression(expression) {
      if let .LitNumber(text) = found { return .LiteralTypeNode(.NumberLiteral(text)) }
    }
    return .NamedType(["number"], [])
  }
  return .NamedType(["string"], []) when expression is .TypeOfValue(_)
  if let .TemplateValue(text, spans) = expression {
    return .NamedType(["string"], []) when !spans.is_empty()
    return .LiteralTypeNode(.StringLiteral(quoted_raw(text.cooked)))
  }
  if let .Sequence(_, right) = expression { return jsx_value_type(right, context, scopes, index, scope, depth + 1) }
  if let .ReadName(name) = expression {
    return .NamedType(["undefined"], []) when name == "undefined"
    if let found = entry_typed_scope(context, name, scopes) { return declared_normalize(found, scope, 0) }
    if let declaration = resolved_immutable(name, scopes, index) {
      if let annotation = declaration.annotation { return declared_normalize(annotation, scope, 0) }
      if let initializer = declaration.initializer {
        if let found = literal_expression(initializer) {
          if let .LitNumber(text) = found { return .LiteralTypeNode(.NumberLiteral(text)) }
          if let .LitString(text) = found { return .LiteralTypeNode(.StringLiteral(quoted_raw(text))) }
          if let .LitBoolean(flag) = found { return .LiteralTypeNode(.BooleanLiteral(flag)) }
        }
        if let found = jsx_value_type(initializer, context, scopes, index, scope, depth + 1) {
          if let .AsExpression(_, target) = initializer {
            return found when const_assertion(target)
          }
          return widened_literal(found)
        }
      }
    }
    return null
  }
  if let .PropertyAccess(inner, member) = expression { return jsx_member_type(inner, member, context, scopes, index, scope, depth + 1) }
  if let .OptionalAccess(inner, member) = expression {
    if let found = jsx_member_type(inner, member, context, scopes, index, scope, depth + 1) { return union_with_undefined(found) }
    return null
  }
  if let .Indexed(base, key) = expression { return jsx_index_result(base, key, context, scopes, index, scope, depth + 1) }
  if let .OptionalIndex(base, key) = expression {
    if let found = jsx_index_result(base, key, context, scopes, index, scope, depth + 1) { return union_with_undefined(found) }
    return null
  }
  if let .Binary(left, operator, right) = expression {
    if operator in [model.StrictEqual, model.NotEqual, model.StrictNotEqual, model.LooseEqual, model.InstanceOf, model.InOperator, model.Less, model.Greater, model.LessEqual, model.GreaterEqual] { return .NamedType(["boolean"], []) }
    if operator in [model.Add, model.Subtract, model.Multiply, model.Divide, model.Remainder, model.Exponent, model.BitwiseAnd, model.BitwiseOr, model.BitwiseXor, model.ShiftLeft, model.ShiftRight, model.UnsignedShiftRight] {
      guard let a = jsx_value_type(left, context, scopes, index, scope, depth + 1) else { return null }
      guard let b = jsx_value_type(right, context, scopes, index, scope, depth + 1) else { return null }
      return .NamedType(["number"], []) when number_like(a) and number_like(b)
      if operator == .Add { return .NamedType(["string"], []) when string_like(a) or string_like(b) }
    }
    return null
  }
  if let .Ternary(_, yes, no) = expression {
    if let a = jsx_value_type(yes, context, scopes, index, scope, depth + 1) {
      if let b = jsx_value_type(no, context, scopes, index, scope, depth + 1) { return .UnionType([a, b]) }
    }
    return null
  }
  if let .ObjectLiteral(elements, _) = expression { return jsx_object_literal(elements, context, scopes, index, scope, depth + 1) }
  if let .ArrayLiteral(elements, _) = expression {
    let items: List[model.SignatureType] = collect {
      for element in elements {
        continue when element == .Omitted
        guard let item_type = jsx_value_type(element, context, scopes, index, scope, depth + 1) else { return null }
        yield item_type
      }
    }
    return .ArrayType(any_signature()) when items.is_empty()
    return .ArrayType(items[0]) when items.len() == 1
    return .ArrayType(.UnionType(items))
  }
  if let .FunctionExpression(function) = expression { return jsx_function_type(function, context, scopes, index, scope, depth + 1) }
  null
}

pure jsx_member_type(inner: model.ValueExpression, member: Str, context: scanner.CursorContext, scopes: List[Int], index: EntryIndex, scope: DeclaredScope, depth: Int) -> model.SignatureType? {
  guard let receiver = jsx_value_type(inner, context, scopes, index, scope, depth + 1) else { return null }
  let normalized = strip_nullish(declared_normalize(receiver, scope, 0))
  let word = declared_word(normalized)
  return null when word == "any" or word == "unknown"
  if let .ArrayType(_) = normalized {
    return .NamedType(["number"], []) when member == "length"
    return null
  }
  if word == "string" {
    return .NamedType(["number"], []) when member == "length"
    return null
  }
  guard let fields = declared_fields(normalized, scope, 0) else { return null }
  guard let found = field_lookup(fields, member) else { return null }
  field_effective_target(found, scope)
}

pure index_key_text(key: model.SignatureType) -> Str {
  if let .LiteralTypeNode(.StringLiteral(raw)) = key { return string_value(raw) }
  if let .LiteralTypeNode(.NumberLiteral(raw)) = key { return raw }
  ""
}

pure jsx_index_result(base: model.ValueExpression, key: model.ValueExpression, context: scanner.CursorContext, scopes: List[Int], index: EntryIndex, scope: DeclaredScope, depth: Int) -> model.SignatureType? {
  guard let receiver = jsx_value_type(base, context, scopes, index, scope, depth + 1) else { return null }
  guard let index_raw = jsx_value_type(key, context, scopes, index, scope, depth + 1) else { return null }
  let normalized = strip_nullish(widened_literal(declared_normalize(receiver, scope, 0)))
  let key_type = declared_normalize(index_raw, scope, 0)
  let numbered = number_like(key_type) or decimal_number(index_key_text(key_type))
  if let .ArrayType(item) = normalized { return item when numbered }
  if declared_word(normalized) == "string" { return normalized when numbered }
  let key_text = index_key_text(key_type)
  if key_text != "" {
    guard let fields = declared_fields(normalized, scope, 0) else { return null }
    guard let found = field_lookup(fields, key_text) else { return null }
    return field_effective_target(found, scope)
  }
  null
}

pure jsx_object_literal(elements: List[model.ObjectElement], context: scanner.CursorContext, scopes: List[Int], index: EntryIndex, scope: DeclaredScope, depth: Int) -> model.SignatureType? {
  let members: model.TypeMembers = collect {
    for element in elements {
      return null when element.name == ""
      return null when element.computed != null
      let key = element.name
      var name = key
      if key.starts_with("\"") or key.starts_with("'") {
        if let decoded = constants.decoded_string(key) { name = decoded } else { return null }
      }
      var found: model.SignatureType? = null
      if let initializer = element.initializer {
        found = jsx_value_type(initializer, context, scopes, index, scope, depth + 1)
      } else {
        found = jsx_value_type(.ReadName(name), context, scopes, index, scope, depth + 1)
      }
      guard let target = found else { return null }
      yield .TypedProperty(name, false, target)
    }
  }
  object_of(members)
}

pure jsx_function_type(function: model.FunctionValue, context: scanner.CursorContext, scopes: List[Int], index: EntryIndex, scope: DeclaredScope, depth: Int) -> model.SignatureType? {
  var parameters: List[model.Parameter] = []
  for parameter in function.parameters {
    continue when parameter.kind == .ThisParameter
    var name = ""
    if let .NamePattern(bound) = parameter.target { name = bound }
    var target: model.SignatureType = any_signature()
    if let annotation = parameter.annotation { target = declared_normalize(annotation, scope, 0) }
    parameters += [model.Parameter(name:, kind: parameter.kind, target:)]
  }
  var result: model.SignatureType = any_signature()
  if let annotation = function.result {
    result = declared_normalize(annotation, scope, 0)
  } else if let .Concise(body) = function.body {
    if let found = jsx_value_type(body, context, scopes, index, scope, depth + 1) { result = found }
  }
  .FunctionType(function.type_parameters, parameters, result)
}

# The type of a JSX attribute value, or null when its expression is not modeled: callers report that as an unresolved op rather than treating it as any.
pure jsx_attribute_type(attribute: model.JsxAttributeSite, context: scanner.CursorContext, scopes: List[Int], index: EntryIndex, scope: DeclaredScope) -> model.SignatureType? {
  return .LiteralTypeNode(.BooleanLiteral(true)) when attribute.kind == "none"
  return .LiteralTypeNode(.StringLiteral(attribute.text)) when attribute.kind == "string"
  if attribute.kind == "spread" {
    if let expression = attribute.expression {
      if let found = jsx_value_type(expression, context, scopes, index, scope, 0) { return found }
    }
  }
  if attribute.kind == "expression" or attribute.kind == "element" {
    if let expression = attribute.expression {
      if let found = jsx_value_type(expression, context, scopes, index, scope, 0) { return found }
    }
  }
  null
}

pure function_props(parameters: List[model.ParameterBinding]) -> model.SignatureType? {
  var count = 0
  var target: model.SignatureType? = null
  for parameter in parameters {
    continue when parameter.kind == .ThisParameter
    count += 1
    if let annotation = parameter.annotation { target = annotation }
  }
  return .ObjectType([]) when count == 0
  return target when count == 1
  null
}

pure component_props(name: Str, statements: List[model.Statement]) -> model.SignatureType? {
  for stmt in statements {
    if let .ModuleStatement(_, .LocalFunction(function)) = stmt.kind {
      return function_props(function.parameters) when function.name == name
      continue
    }
    if let .ModuleStatement(_, .Declaration(_, declarators)) = stmt.kind {
      for declarator in declarators {
        if let .NamePattern(bound) = declarator.target {
          if bound == name {
            if let initializer = declarator.initializer {
              if let .FunctionExpression(function) = initializer { return function_props(function.parameters) }
            }
          }
        }
      }
    }
  }
  null
}

pure declared_type_text(target: model.SignatureType, scope: DeclaredScope, depth: Int) -> Str {
  return "any" when depth > 10
  if let .ParenthesizedType(inner) = target { return declared_type_text(inner, scope, depth + 1) }
  if let .ReadonlyType(inner) = target {
    if let .ArrayType(item) = inner {
      let inner_text = declared_type_text(item, scope, depth + 1)
      return "readonly (" + inner_text + ")[]" when " | " in inner_text
      return "readonly " + inner_text + "[]"
    }
    return declared_type_text(inner, scope, depth + 1)
  }
  if let .ArrayType(inner) = target {
    let text = declared_type_text(inner, scope, depth + 1)
    return "(" + text + ")[]" when " | " in text
    return text + "[]"
  }
  if let .UnionType(parts) = target { return [declared_type_text(part, scope, depth + 1) for part in parts].join(" | ") }
  if let .IntersectionType(parts) = target { return [declared_type_text(part, scope, depth + 1) for part in parts].join(" & ") }
  if let .LiteralTypeNode(literal) = target {
    if let .StringLiteral(raw) = literal { return "\"" + string_value(raw) + "\"" }
    if let .NumberLiteral(raw) = literal { return raw }
    if let .BooleanLiteral(flag) = literal { return if flag { "true" } else { "false" } }
    return "null"
  }
  if let .NamedType(path, arguments) = target {
    let name = if path.is_empty() { "any" } else { path.join(".") }
    return name when arguments.is_empty()
    return name + "<" + [declared_type_text(argument, scope, depth + 1) for argument in arguments].join(", ") + ">"
  }
  return "this" when target is .ThisType
  if let .FunctionType(_, parameters, result) = target {
    let parts: List[Str] = collect {
      for parameter in parameters {
        continue when parameter.kind == .ThisParameter
        let type_text = declared_type_text(parameter.target, scope, depth + 1)
        if parameter.kind == .RestParameter { yield "..." + parameter.name + ": " + type_text } else if parameter.kind == .OptionalParameter { yield parameter.name + "?: " + type_text } else { yield parameter.name + ": " + type_text }
      }
    }
    return "(" + parts.join(", ") + ") => " + declared_type_text(result, scope, depth + 1)
  }
  if let .ObjectType(_) = target {
    guard let fields = declared_fields(target, scope, depth + 1) else { return "object" }
    return "{}" when fields.is_empty()
    let parts: List[Str] = collect {
      for field in fields {
        let text = declared_type_text(field.target, scope, depth + 1)
        if field.optional { yield field.name + "?: " + text + " | undefined;" } else { yield field.name + ": " + text + ";" }
      }
    }
    return "{ " + parts.join(" ") + " }"
  }
  if let .TupleType(elements) = target {
    let parts: List[Str] = collect {
      for element in elements {
        let text = declared_type_text(element.target, scope, depth + 1)
        if element.marker == .RestElement { yield "..." + text } else if element.marker == .OptionalElement { yield text + "?" } else { yield text }
      }
    }
    return "[" + parts.join(", ") + "]"
  }
  "any"
}

pure literal_index_key(index_type: model.SignatureType) -> Str? {
  if let .LiteralTypeNode(.StringLiteral(raw)) = index_type { return string_value(raw) }
  if let .LiteralTypeNode(.NumberLiteral(raw)) = index_type { return raw }
  null
}

pure numeric_index_ok(key: Str) -> Bool {
  return true when key == "length"
  decimal_number(key)
}

pure ts7053_property(file: model.FileId, span: model.Span, shown: Str, display: Str, key: Str) -> model.Diagnostic {
  model.Diagnostic(category: .Semantic, code: "TS7053", message: f"Element implicitly has an 'any' type because expression of type '{shown}' can't be used to index type '{display}'.\n  Property '{key}' does not exist on type '{display}'.", file:, span:)
}

pure ts7053_signature(file: model.FileId, span: model.Span, word: Str, display: Str) -> model.Diagnostic {
  model.Diagnostic(category: .Semantic, code: "TS7053", message: f"Element implicitly has an 'any' type because expression of type '{word}' can't be used to index type '{display}'.\n  No index signature with a parameter of type '{word}' was found on type '{display}'.", file:, span:)
}

pure ts7015(file: model.FileId, span: model.Span) -> model.Diagnostic {
  model.Diagnostic(category: .Semantic, code: "TS7015", message: "Element implicitly has an 'any' type because index expression is not of type 'number'.", file:, span:)
}

pure ts2538(file: model.FileId, span: model.Span, shown: Str) -> model.Diagnostic {
  model.Diagnostic(category: .Semantic, code: "TS2538", message: f"Type '{shown}' cannot be used as an index type.", file:, span:)
}

pure objectless_index(file: model.FileId, scope: DeclaredScope, site: model.IndexedAccessSite, display: Str, index_type: model.SignatureType) -> List[model.Diagnostic] {
  if let key = literal_index_key(index_type) {
    return [ts7053_property(file, site.receiver_span, declared_type_text(index_type, scope, 0), display, key)]
  }
  let word = declared_word(index_type)
  if word == "string" or word == "number" { return [ts7053_signature(file, site.receiver_span, word, display)] }
  []
}

pure sequence_index(file: model.FileId, site: model.IndexedAccessSite, index_type: model.SignatureType) -> List[model.Diagnostic] {
  if let key = literal_index_key(index_type) {
    return [] when numeric_index_ok(key)
    return [ts7015(file, site.index_span)]
  }
  return [] when declared_word(index_type) == "number"
  return [ts7015(file, site.index_span)] when declared_word(index_type) == "string"
  []
}

pure object_index(file: model.FileId, scope: DeclaredScope, site: model.IndexedAccessSite, fields: List[DeclaredField], display: Str, index_type: model.SignatureType) -> List[model.Diagnostic] {
  if let key = literal_index_key(index_type) {
    guard field_lookup(fields, key) == null else { return [] }
    return [ts7053_property(file, site.receiver_span, declared_type_text(index_type, scope, 0), display, key)]
  }
  if let .UnionType(parts) = index_type {
    var missing = ""
    var all_literals = true
    for part in parts {
      if let key = literal_index_key(part) {
        if field_lookup(fields, key) == null and missing == "" { missing = key }
      } else {
        all_literals = false
        break
      }
    }
    if all_literals {
      return [] when missing == ""
      return [ts7053_property(file, site.receiver_span, declared_type_text(index_type, scope, 0), display, missing)]
    }
    return []
  }
  let word = declared_word(index_type)
  if word == "string" or word == "number" { return [ts7053_signature(file, site.receiver_span, word, display)] }
  []
}

pure class_index(file: model.FileId, context: scanner.CursorContext, scope: DeclaredScope, site: model.IndexedAccessSite, class_site: model.ClassSite, index_type: model.SignatureType) -> List[model.Diagnostic] {
  let display = class_display(class_site)
  if let key = literal_index_key(index_type) {
    return [] when class_member_lookup(class_site, key, false, context, 0) == true or class_site_field(class_site, key, false, context, 0) != null
    return [ts7053_property(file, site.receiver_span, declared_type_text(index_type, scope, 0), display, key)]
  }
  let word = declared_word(index_type)
  if word == "string" or word == "number" { return [ts7053_signature(file, site.receiver_span, word, display)] }
  []
}

pure indexed_access_diagnostics(source: model.Source, context: scanner.CursorContext, scope: DeclaredScope, index: EntryIndex, site: model.IndexedAccessSite) -> List[model.Diagnostic] {
  guard let index_raw = jsx_value_type(site.index, context, site.scopes, index, scope, 0) else { return [] }
  let index_type = declared_normalize(index_raw, scope, 0)
  if let .LiteralTypeNode(literal) = index_type {
    if let .BooleanLiteral(flag) = literal { return [ts2538(source.id, site.index_span, if flag { "true" } else { "false" })] }
    return [ts2538(source.id, site.index_span, "null")] when literal is .NullLiteral
  }
  let word = declared_word(index_type)
  if word == "boolean" or word == "undefined" { return [ts2538(source.id, site.index_span, word)] }
  if let .Construct(target, _) = unwrap_parenthesized(site.receiver) {
    if let .ReadName(name) = target {
      if let class_site = class_site_named(context, name, site.receiver_span.start) {
        return class_index(source.id, context, scope, site, class_site, index_type)
      }
    }
  }
  guard let receiver_raw = jsx_value_type(site.receiver, context, site.scopes, index, scope, 0) else { return [] }
  let receiver = strip_nullish(widened_literal(declared_normalize(receiver_raw, scope, 0)))
  return sequence_index(source.id, site, index_type) when receiver is .ArrayType(_)
  let rword = declared_word(receiver)
  return sequence_index(source.id, site, index_type) when rword == "string"
  if rword == "number" { return objectless_index(source.id, scope, site, "Number", index_type) }
  if rword == "boolean" { return objectless_index(source.id, scope, site, "Boolean", index_type) }
  if receiver is .ObjectType(_) {
    guard let fields = declared_fields(receiver, scope, 0) else { return [] }
    return object_index(source.id, scope, site, fields, declared_type_text(receiver, scope, 0), index_type)
  }
  []
}

pure return_target_text(annotation: model.SignatureType, scope: DeclaredScope) -> Str {
  if let formatted = format_type(annotation) { return formatted }
  declared_type_text(declared_normalize(annotation, scope, 0), scope, 0)
}

pure target_literal_union(target: model.SignatureType) -> Bool {
  let normalized = unwrap_type(target)
  return true when normalized is .LiteralTypeNode(_)
  if let .UnionType(parts) = normalized {
    for part in parts { return false unless unwrap_type(part) is .LiteralTypeNode(_) }
    return true
  }
  false
}

pure class_derives(context: scanner.CursorContext, site: model.ClassSite, name: Str, depth: Int) -> Bool {
  return false when depth > 8 or site.base == ""
  return true when site.base == name
  guard let parent = class_site_named(context, site.base, site.start) else { return false }
  class_derives(context, parent, name, depth + 1)
}

pure target_allows_this(target: model.SignatureType, context: scanner.CursorContext, site: model.ClassSite, scope: DeclaredScope, depth: Int) -> Bool {
  return true when depth > 8
  let normalized = declared_normalize(target, scope, 0)
  let word = declared_word(normalized)
  return true when word in ["any", "unknown", "object"]
  return true when normalized is .ThisType
  if let .NamedType(path, args) = normalized {
    if path.len() == 1 and args.is_empty() { return true when path[0] == site.name or class_derives(context, site, path[0], 0) }
    return false
  }
  if let .UnionType(parts) = normalized {
    for part in parts { return true when target_allows_this(part, context, site, scope, depth + 1) }
    return false
  }
  if normalized is .ObjectType(_) {
    guard let fields = declared_fields(normalized, scope, 0) else { return true }
    for field in fields {
      if !field.optional and class_member_lookup(site, field.name, false, context, 0) != true and class_site_field(site, field.name, false, context, 0) == null { return false }
    }
    return true
  }
  return true when normalized is .IntersectionType(_)
  false
}

pure return_this_diagnostics(source: model.Source, context: scanner.CursorContext, scope: DeclaredScope, site: model.ReturnSite, annotation: model.SignatureType) -> List[model.Diagnostic] {
  guard let class_site = class_site_for(context, site.class_owner) else { return [] }
  return [] when target_allows_this(annotation, context, class_site, scope, 0)
  let target_text = return_target_text(annotation, scope)
  if site.member_static {
    let shown = "typeof " + class_site.name
    return [model.Diagnostic(category: .Semantic, code: "TS2322", message: f"Type '{shown}' is not assignable to type '{target_text}'.", file: source.id, span: site.span)]
  }
  let shown = class_display(class_site)
  [model.Diagnostic(category: .Semantic, code: "TS2322", message: f"Type 'this' is not assignable to type '{target_text}'.\n  Type '{shown}' is not assignable to type '{target_text}'.", file: source.id, span: site.span)]
}

pure declared_nullable(target: model.SignatureType) -> Bool {
  return true when target is .LiteralTypeNode(.NullLiteral)
  if let .UnionType(parts) = target {
    for part in parts {
      let word = declared_word(part)
      return true when word == "undefined" or word == "null" or part is .LiteralTypeNode(.NullLiteral)
    }
  }
  false
}

pure return_assignability(source: model.Source, scope: DeclaredScope, site: model.ReturnSite, found: model.SignatureType, annotation: model.SignatureType) -> List[model.Diagnostic] {
  let target = declared_normalize(annotation, scope, 0)
  let value_type = declared_normalize(found, scope, 0)
  return [] when declared_assignable(value_type, target, scope, 0)
  let target_text = return_target_text(annotation, scope)
  let shown = if target_literal_union(annotation) { declared_type_text(value_type, scope, 0) } else { declared_type_text(widened_literal(value_type), scope, 0) }
  [model.Diagnostic(category: .Semantic, code: "TS2322", message: f"Type '{shown}' is not assignable to type '{target_text}'.", file: source.id, span: site.span)]
}

pure return_value_diagnostics(source: model.Source, context: scanner.CursorContext, scope: DeclaredScope, index: EntryIndex, site: model.ReturnSite, annotation: model.SignatureType) -> List[model.Diagnostic] {
  guard let given = site.value else { return [] }
  var value = given
  while true {
    if let .ParenthesizedValue(inner) = value {
      value = inner
      continue
    }
    break
  }
  if value == .ReadName("this") { return return_this_diagnostics(source, context, scope, site, annotation) }
  if let .PropertyAccess(.ReadName("this"), member) = value {
    if site.class_owner >= 0 {
      if let class_site = class_site_for(context, site.class_owner) {
        if let field = class_site_field(class_site, member, site.member_static, context, 0) {
          return return_assignability(source, scope, site, field.target, annotation)
        }
      }
    }
    return []
  }
  guard let found = jsx_value_type(value, context, site.scopes, index, scope, 0) else { return [] }
  let normalized = declared_normalize(found, scope, 0)
  let narrowable = value is .ReadName(_) or value is .PropertyAccess(_, _) or value is .OptionalAccess(_, _) or value is .Indexed(_, _) or value is .OptionalIndex(_, _)
  return [] when narrowable and declared_nullable(normalized)
  return_assignability(source, scope, site, found, annotation)
}

pure jsx_diag(file: model.FileId, span: model.Span, code: Str, message: Str) -> model.Diagnostic {
  model.Diagnostic(category: .Semantic, code:, message:, file:, span:)
}

type JsxAudit = {diagnostics: List[model.Diagnostic], unresolved: List[model.UnresolvedOp]}

pure jsx_op(kind: Str, span: model.Span, reason: Str) -> model.UnresolvedOp {
  model.UnresolvedOp(kind:, span:, reason:)
}

pure jsx_element_audit(source: model.Source, context: scanner.CursorContext, scope: DeclaredScope, index: EntryIndex, statements: List[model.Statement], site: model.JsxElementSite) -> JsxAudit {
  var fields: List[DeclaredField]? = null
  let name_span = model.Span(start: site.name_start, end: site.name_end)
  var unresolved: List[model.UnresolvedOp] = []
  if site.intrinsic {
    guard let template = scope_template(scope, "JSX.IntrinsicElements") else { return JsxAudit(diagnostics: [], unresolved: []) }
    guard let members = template_fields(template, scope, 0) else {
      return JsxAudit(diagnostics: [], unresolved: [jsx_op("jsx-intrinsic-elements", name_span, "JSX.IntrinsicElements has a member form the declared checker does not model")])
    }
    guard let found = field_lookup(members, site.name) else {
      return JsxAudit(diagnostics: [jsx_diag(source.id, model.Span(start: site.open, end: site.open + 1), "TS2339", f"Property '{site.name}' does not exist on type 'JSX.IntrinsicElements'.")], unresolved: [])
    }
    for reason in declared_unmodeled(found.target, scope, 0) {
      unresolved += [jsx_op("jsx-intrinsic-element", name_span, f"intrinsic element '{site.name}' has unmodeled type: {reason}")]
    }
    fields = declared_fields(found.target, scope, 0)
  } else {
    guard let annotation = component_props(site.name, statements) else { return JsxAudit(diagnostics: [], unresolved: []) }
    for reason in declared_unmodeled(annotation, scope, 0) {
      unresolved += [jsx_op("jsx-component-props", name_span, f"component '{site.name}' props have unmodeled type: {reason}")]
    }
    fields = declared_fields(annotation, scope, 0)
  }
  guard let props = fields else { return JsxAudit(diagnostics: [], unresolved:) }
  var named: List[model.JsxAttributeSite] = []
  var spreads: List[model.JsxAttributeSite] = []
  for attribute in site.attributes {
    if attribute.spread {
      spreads += [attribute]
    } else {
      named += [attribute]
    }
  }
  var last_index: Map[Int] = {}
  var position = 0
  for attribute in named {
    last_index[attribute.name] = position
    position += 1
  }
  let value_types: List[model.SignatureType?] = [jsx_attribute_type(named[last_index.get(named[i].name) ?? i], context, site.scopes, index, scope) for i in range(named.len())]
  for i in range(named.len()) {
    if value_types[i] == null {
      unresolved += [jsx_op("jsx-attribute-value", named[i].name_span, f"attribute '{named[i].name}' has a value expression the declared checker does not model")]
    }
  }
  var diagnostics: List[model.Diagnostic] = []
  var type_errors = false
  position = 0
  for attribute in named {
    if let field = field_lookup(props, attribute.name) {
      let value = value_types[position] ?? any_signature()
      let target = field_effective_target(field, scope)
      for reason in declared_unmodeled(target, scope, 0) {
        unresolved += [jsx_op("jsx-declared-type", attribute.name_span, f"attribute '{attribute.name}' has unmodeled declared type: {reason}")]
      }
      if !declared_assignable(value, target, scope, 0) {
        diagnostics += [jsx_diag(source.id, attribute.name_span, "TS2322", f"Type '{declared_display(value)}' is not assignable to type '{declared_display(target)}'.")]
        type_errors = true
      }
    }
    position += 1
  }
  if !type_errors {
    var excess: model.JsxAttributeSite? = null
    for attribute in named {
      if field_lookup(props, attribute.name) == null and excess == null { excess = attribute }
    }
    if let extra = excess {
      diagnostics += [jsx_diag(source.id, extra.name_span, "TS2322", "Type '{ ... }' is not assignable to the declared attribute type.")]
    } else {
      var covered: Set[Str] = set.empty()
      for attribute in named { covered = covered.add(attribute.name) }
      var spread_unknown = false
      var spread_mismatch = false
      for spread in spreads {
        guard let spread_type = jsx_attribute_type(spread, context, site.scopes, index, scope) else {
          unresolved += [jsx_op("jsx-attribute-spread", spread.name_span, "spread attribute has a value expression the declared checker does not model")]
          spread_unknown = true
          continue
        }
        for reason in declared_unmodeled(spread_type, scope, 0) {
          unresolved += [jsx_op("jsx-attribute-spread", spread.name_span, f"spread attribute has unmodeled type: {reason}")]
        }
        let normalized = declared_normalize(spread_type, scope, 0)
        guard let provided = declared_fields(normalized, scope, 0) else {
          spread_unknown = true
          continue
        }
        for field in provided {
          covered = covered.add(field.name)
          if let target = field_lookup(props, field.name) {
            if !declared_assignable(field_effective_target(field, scope), field_effective_target(target, scope), scope, 0) { spread_mismatch = true }
          }
        }
      }
      let missing = [field.name for field in props if !field.optional and !(field.name in covered) and !(field.name == "children" and site.children > 0)]
      if spread_mismatch {
        diagnostics += [jsx_diag(source.id, name_span, "TS2322", "Type '{{ ... }}' is not assignable to the declared attributes.")]
      } else if !missing.is_empty() and !spread_unknown {
        diagnostics += [jsx_diag(source.id, name_span, "TS2741", f"Property '{missing[0]}' is missing in type '{{}}' but required in type '{{ ... }}'.")]
      }
    }
  }
  var seen_attributes: Map[Int] = {}
  for attribute in named {
    let count = seen_attributes.get(attribute.name) ?? 0
    seen_attributes[attribute.name] = count + 1
    if count >= 1 {
      diagnostics += [jsx_diag(source.id, attribute.name_span, "TS17001", "JSX elements cannot have multiple attributes with the same name.")]
    }
  }
  JsxAudit(diagnostics:, unresolved:)
}

pure jsx_audit(source: model.Source, context: scanner.CursorContext, statements: List[model.Statement], templates: List[model.AmbientTemplateSite], aliases_list: List[model.AmbientAliasSite]) -> JsxAudit {
  return JsxAudit(diagnostics: [], unresolved: []) when context.jsx_sites.is_empty()
  let scope = declared_scope(context, templates, aliases_list)
  let index = index_context(context)
  var diagnostics: List[model.Diagnostic] = []
  var unresolved: List[model.UnresolvedOp] = []
  for site in context.jsx_sites {
    let item = jsx_element_audit(source, context, scope, index, statements, site)
    diagnostics = diagnostics + item.diagnostics
    unresolved = unresolved + item.unresolved
  }
  JsxAudit(diagnostics:, unresolved:)
}

## Semantic diagnostics for one entry module decided after its statements are built.
## The outcome of entry-module semantic checks: diagnostics and the resolutions the declared checker could not model.
export type EntryAudit = {diagnostics: List[model.Diagnostic], unresolved: List[model.UnresolvedOp]}

## Entry-module semantic checks with the resolutions the declared checker could not model reported as unresolved ops.
export pure audit(source: model.Source, context: scanner.CursorContext, global_env: environment.Environment, statements: List[model.Statement], templates: List[model.AmbientTemplateSite] = [], aliases_list: List[model.AmbientAliasSite] = [], values: Map[model.SignatureType] = {}, module_checks = false) -> EntryAudit {
  return module_audit(source, context, global_env, templates, aliases_list, values) when module_checks
  let index = index_context(context)
  let values = value_candidates(index, global_env)
  let types = type_candidates(index, global_env)
  let scope = declared_scope(context, templates, aliases_list)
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
    for item in generic_arity_diagnostics(source, context, scope, global_env) { yield item }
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
    for site in context.override_sites {
      guard let owner = class_site_for(context, site.owner) else { continue }
      continue when owner.base == ""
      guard let parent = class_site_named(context, owner.base, owner.start) else { continue }
      guard let known = class_member_lookup(parent, site.name, site.static, context, 0) else { continue }
      continue when known
      let base_name = if owner.base_text != "" { owner.base_text } else { parent.name }
      yield model.Diagnostic(category: .Semantic, code: "TS4113", message: f"This member cannot have an 'override' modifier because it is not declared in the base class '{base_name}'.", file: source.id, span: site.span)
    }
    for site in context.accessor_sites {
      var returned = false
      for ret in context.return_sites {
        if ret.kind in ["return", "value"] and ret.owner == site.body_start { returned = true }
      }
      continue when returned
      yield model.Diagnostic(category: .Semantic, code: "TS2378", message: "A 'get' accessor must return a value.", file: source.id, span: site.span)
    }
    for site in context.indexed_type_sites {
      guard let keys = keyed_source_keys(site.index) else { continue }
      guard site.object is .ObjectType(_) else { continue }
      let members = if let .ObjectType(found) = unwrap_type(site.object) { found } else { [] }
      let present = object_member_names(members)
      for key in keys {
        continue when key in present
        var display = null
        if let .ObjectType(found) = unwrap_type(site.object) { display = literal_type_display(.ObjectType(found), 0) }
        guard let shown = display else { break }
        yield model.Diagnostic(category: .Semantic, code: "TS2339", message: f"Property '{key}' does not exist on type '{shown}'.", file: source.id, span: site.span)
        break
      }
    }
    for site in context.iterable_sites {
      var origin: DestructSource = .UnknownSource
      if let annotation = site.annotation {
        origin = .TypeSource(annotation)
      } else if let initializer = site.initializer {
        origin = .ExprSource(initializer)
      }
      for item in iterable_pattern_walk(site.pattern, origin, site.starts, 0, source.id, context, site.scopes, 0).diagnostics { yield item }
    }
    for site in context.literal_patterns {
      for item in literal_destructure_checks(site.pattern, site.shape, source.id, [], 0) { yield item }
    }
    for site in context.name_members {
      guard let receiver = typed_name_type(context, site.name, site.scopes) else { continue }
      guard let table = member_names_of(receiver, scope, global_env) else { continue }
      continue when site.member in table.members
      continue when environment.member_known(global_env, "Object", site.member)
      var candidates = table.members
      for name in environment.members_of(global_env, "Object") ?? [] {
        if name not in candidates { candidates += [name] }
      }
      yield missing_member(source.id, site.span, site.member, table.display, candidates)
    }
    for site in context.member_chains {
      guard let owner = class_site_for(context, site.owner) else { continue }
      guard let field = class_site_field(owner, site.field, site.static, context, 0) else { continue }
      guard let table = member_table(global_env, field.target) else { continue }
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
      if site.kind == "value" {
        continue when site.generator
        for item in return_value_diagnostics(source, context, scope, index, site, annotation) { yield item }
        continue
      }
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
    for site in context.indexed_accesses {
      for item in indexed_access_diagnostics(source, context, scope, index, site) { yield item }
    }
  }
  let jsx = jsx_audit(source, context, statements, templates, aliases_list)
  let unresolved = jsx.unresolved
  let diagnostics = sort_diagnostics(found + jsx.diagnostics)
  EntryAudit(diagnostics:, unresolved:)
}

# Linked-module semantic checks: member access, return values and call argument and type-argument constraints decided against the module's declarations and the values its imports and declarations provide.
pure module_audit(source: model.Source, context: scanner.CursorContext, global_env: environment.Environment, templates: List[model.AmbientTemplateSite], aliases_list: List[model.AmbientAliasSite], values: Map[model.SignatureType]) -> EntryAudit {
  let index = index_context(context)
  let scope = declared_scope(context, templates, aliases_list)
  let found = collect {
    for site in context.name_members {
      guard let receiver = typed_name_type(context, site.name, site.scopes) else { continue }
      guard let table = member_names_of(receiver, scope, global_env) else { continue }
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
      if site.kind == "value" {
        continue when site.generator
        for item in return_value_diagnostics(source, context, scope, index, site, annotation) { yield item }
        continue
      }
    }
    for site in context.call_checks {
      for item in call_check_diagnostics(source, context, scope, index, global_env, values, site) { yield item }
    }
  }
  EntryAudit(diagnostics: sort_diagnostics(found), unresolved: [])
}

# The type of a module-level or imported value: named function and constructor types keep their annotations, object literals and arrows fold into structural types.
pure value_expression_type(expression: model.ValueExpression, scope: DeclaredScope, depth: Int) -> model.SignatureType? {
  return null when depth > 8
  if let .ParenthesizedValue(inner) = expression { return value_expression_type(inner, scope, depth + 1) }
  if let .AsExpression(inner, target) = expression {
    if target == .NamedType(["const"], []) { return value_expression_type(inner, scope, depth + 1) }
    return target
  }
  if let .Scalar(literal) = expression { return .LiteralTypeNode(literal) }
  if let .TemplateValue(_, spans) = expression {
    if !spans.is_empty() { return .NamedType(["string"], []) }
    return .LiteralTypeNode(.StringLiteral(""))
  }
  if let .Unary(operator, inner) = expression {
    if operator == .Minus {
      if let .Scalar(.NumberLiteral(raw)) = inner { return .LiteralTypeNode(.NumberLiteral("-" + raw)) }
    }
    return .NamedType(["number"], [])
  }
  if let .FunctionExpression(function) = expression { return function_value_signature(function, scope) }
  if let .ObjectLiteral(elements, _) = expression {
    let members: model.TypeMembers = collect {
      for element in elements {
        return null when element.name == "" or element.computed != null
        var name = element.name
        if name.starts_with("\"") or name.starts_with("'") {
          if let decoded = constants.decoded_string(name) { name = decoded } else { return null }
        }
        guard let initializer = element.initializer else { return null }
        guard let target = value_expression_type(initializer, scope, depth + 1) else { return null }
        yield .TypedProperty(name, false, target)
      }
    }
    return object_of(members)
  }
  if let .ArrayLiteral(elements, _) = expression {
    let items: List[model.SignatureType] = collect {
      for element in elements {
        continue when element == .Omitted
        guard let item_type = value_expression_type(element, scope, depth + 1) else { return null }
        yield item_type
      }
    }
    return .ArrayType(any_signature()) when items.is_empty()
    return .ArrayType(items[0]) when items.len() == 1
    return .ArrayType(.UnionType(items))
  }
  return null
}

pure function_value_signature(function: model.FunctionValue, scope: DeclaredScope) -> model.SignatureType {
  var parameters: List[model.Parameter] = []
  for parameter in function.parameters {
    continue when parameter.kind == .ThisParameter
    var name = ""
    if let .NamePattern(bound) = parameter.target { name = bound }
    var target: model.SignatureType = any_signature()
    if let annotation = parameter.annotation { target = annotation }
    parameters += [model.Parameter(name:, kind: parameter.kind, target:)]
  }
  var result: model.SignatureType = any_signature()
  if let annotation = function.result { result = annotation }
  .FunctionType(function.type_parameters, parameters, result)
}

pure arrow_signature(arrow: model.ArrowDeclaration) -> model.SignatureType {
  var parameters: List[model.Parameter] = []
  for parameter in arrow.parameters {
    var target: model.SignatureType = any_signature()
    if let annotation = parameter.target { target = annotation }
    parameters += [model.Parameter(parameter.name, .RequiredParameter, target)]
  }
  var result: model.SignatureType = any_signature()
  if let annotation = arrow.result { result = annotation }
  .FunctionType([], parameters, result)
}

## The type declarations one module makes at top level and the declared scope they give.
export type ModuleDeclared = {templates: Map[model.InterfaceTemplate], aliases: Map[model.AliasDeclaration], scope: DeclaredScope}

## The top-level interface templates and type aliases a module declares.
export pure module_declared(parsed: model.Parsed) -> ModuleDeclared {
  var templates: Map[model.InterfaceTemplate] = {}
  var aliases: Map[model.AliasDeclaration] = {}
  for stmt in parsed.statements {
    continue when stmt.name == ""
    if let .Interface(shape) = stmt.kind {
      templates[stmt.name] = model.InterfaceTemplate(exported: shape.exported, parameters: [], bases: [], members: [.RequiredProperty(property) for property in shape.properties])
      continue
    }
    if let .TemplateInterface(template) = stmt.kind {
      templates[stmt.name] = template
      continue
    }
    if let .AmbientInterface(declaration) = stmt.kind {
      templates[stmt.name] = model.InterfaceTemplate(exported: declaration.exported, parameters: [], bases: [declared_ref(base) for base in declaration.bases], members: declaration.members)
      continue
    }
    if let .TypeAlias(alias) = stmt.kind {
      aliases[stmt.name] = alias
    }
  }
  ModuleDeclared(templates:, aliases:, scope: DeclaredScope(interfaces: templates, aliases:))
}

## The value types a module's own top-level declarations give: functions, arrows and initialized variables, restricted to exports when asked.
export pure module_value_types(parsed: model.Parsed, exported_only: Bool = true) -> Map[model.SignatureType] {
  let declared = module_declared(parsed)
  var values: Map[model.SignatureType] = {}
  for stmt in parsed.statements {
    if let .Implementation(implementation) = stmt.kind {
      var result: model.SignatureType = any_signature()
      if let annotation = implementation.result { result = annotation }
      let signature: model.SignatureType = .FunctionType(implementation.type_parameters, implementation.parameters, result)
      if implementation.default_export {
        values["default"] = signature
      } else if stmt.name != "" {
        values[stmt.name] = signature
      }
      continue
    }
    if let .ExportFunction(signature, _) = stmt.kind {
      if stmt.name != "" { values[stmt.name] = .FunctionType(signature.type_parameters, signature.parameters, signature.result) }
      continue
    }
    if let .DefaultFunction(function) = stmt.kind {
      values["default"] = function_value_signature(function, declared.scope)
      continue
    }
    if let .ArrowLet(arrow) = stmt.kind {
      continue when exported_only and !arrow.exported
      if stmt.name != "" { values[stmt.name] = arrow_signature(arrow) }
      continue
    }
    if let .ModuleStatement(exported, inner) = stmt.kind {
      continue when exported_only and !exported
      if let .LocalFunction(function) = inner {
        let name = if stmt.name != "" { stmt.name } else { function.name }
        if name != "" { values[name] = function_value_signature(function, declared.scope) }
        continue
      }
      if let .Declaration(_, declarators) = inner {
        for declarator in declarators {
          if let .NamePattern(name) = declarator.target {
            var target: model.SignatureType? = null
            if let annotation = declarator.annotation {
              target = annotation
            } else if let initializer = declarator.initializer {
              target = value_expression_type(initializer, declared.scope, 0)
            }
            if let found = target { values[name] = found }
          }
        }
        continue
      }
    }
  }
  values
}

pure constraint_violated(argument: model.SignatureType, constraint: model.SignatureType, scope: DeclaredScope, global_env: environment.Environment) -> Bool {
  let a = declared_normalize(argument, scope, 0)
  # A named constraint the declared scope does not model (a global interface or library alias) stays written instead of normalizing to any.
  var c = declared_normalize(constraint, scope, 0)
  if let .NamedType(path, arguments) = constraint {
    if path.len() == 1 and arguments.is_empty() and !(path[0] in ["any", "unknown", "string", "number", "boolean", "symbol", "bigint", "object", "never", "void", "undefined", "null"]) and !(scope.interfaces.get(path[0]) is Ok(_)) and !(scope.aliases.get(path[0]) is Ok(_)) { c = constraint }
  }
  return false when declared_assignable(a, c, scope, 0)
  let sw = declared_word(a)
  let cw = declared_word(c)
  if a is .LiteralTypeNode(_) {
    if cw != "" { return !declared_assignable(a, c, scope, 0) }
    return c is .ObjectType(_)
  }
  if sw == "" or !(sw in ["number", "string", "boolean", "void", "undefined", "null", "symbol", "bigint"]) { return false }
  if cw != "" {
    if cw == "object" { return true }
    if cw in ["any", "unknown", "never", "Object", "String", "Number", "Boolean", "PropertyKey"] { return false }
    if scope.interfaces.get(cw) is Ok(_) or scope.aliases.get(cw) is Ok(_) { return true }
    return environment.type_known(global_env, cw)
  }
  if c is .ArrayType(_) or c is .TupleType(_) or c is .FunctionType(_, _, _) { return true }
  if c is .ObjectType(_) {
    guard let fields = declared_fields(c, scope, 0) else { return false }
    return !fields.is_empty()
  }
  false
}

pure call_check_diagnostics(source: model.Source, context: scanner.CursorContext, scope: DeclaredScope, index: EntryIndex, global_env: environment.Environment, values: Map[model.SignatureType], site: model.CallCheckSite) -> List[model.Diagnostic] {
  var callee_type: model.SignatureType? = null
  if site.construct {
    if let .ReadName(name) = site.callee {
      if let Ok(constraint) = global_env.type_constraints.get(name) {
        var diagnostics: List[model.Diagnostic] = []
        for i in range(site.type_arguments.len()) {
          if i >= constraint.len() { continue }
          let text = constraint[i]
          if text == "" { continue }
          guard let target = simple_constraint_type(text) else { continue }
          let argument = site.type_arguments[i].target
          if constraint_violated(argument, target, scope, global_env) {
            let shown = declared_type_text(declared_normalize(argument, scope, 0), scope, 0)
            diagnostics += [model.Diagnostic(category: .Semantic, code: "TS2344", message: f"Type '{shown}' does not satisfy the constraint '{text}'.", file: source.id, span: site.type_arguments[i].span)]
          }
        }
        return diagnostics
      }
    }
    return []
  }
  if let .ReadName(name) = site.callee {
    if let Ok(found) = values.get(name) { callee_type = found }
    if callee_type == null { callee_type = typed_name_type(context, name, site.scopes) }
  } else if let .PropertyAccess(base, member) = site.callee {
    if let .ReadName(name) = base {
      var receiver: model.SignatureType? = null
      if let Ok(found) = values.get(name) { receiver = found }
      if receiver == null { receiver = typed_name_type(context, name, site.scopes) }
      if let found = receiver {
        let normalized = declared_normalize(found, scope, 0)
        if let fields = declared_fields(normalized, scope, 0) {
          if let field = field_lookup(fields, member) { callee_type = field_effective_target(field, scope) }
        }
      }
    }
  }
  guard let resolved = callee_type else { return [] }
  var type_parameters: List[model.TypeParameter] = []
  var parameters: List[model.Parameter] = []
  if let .FunctionType(items, inputs, _) = resolved {
    type_parameters = items
    parameters = inputs
  } else if let .ConstructorType(items, inputs, _, _) = resolved {
    type_parameters = items
    parameters = inputs
  } else {
    return []
  }
  var diagnostics: List[model.Diagnostic] = []
  for i in range(site.type_arguments.len()) {
    if i >= type_parameters.len() { continue }
    guard let constraint = type_parameters[i].constraint else { continue }
    let argument = site.type_arguments[i].target
    if constraint_violated(argument, constraint, scope, global_env) {
      let shown = declared_type_text(declared_normalize(argument, scope, 0), scope, 0)
      let target_text = declared_type_text(constraint, scope, 0)
      diagnostics += [model.Diagnostic(category: .Semantic, code: "TS2344", message: f"Type '{shown}' does not satisfy the constraint '{target_text}'.", file: source.id, span: site.type_arguments[i].span)]
    }
  }
  for i in range(site.arguments.len()) {
    if i >= parameters.len() { break }
    let parameter = parameters[i]
    if parameter.kind == .RestParameter { break }
    guard let argument_type = value_expression_type(site.arguments[i], scope, 0) else { continue }
    let normalized = declared_normalize(argument_type, scope, 0)
    let target = declared_normalize(parameter.target, scope, 0)
    continue when !declared_unmodeled(normalized, scope, 0).is_empty()
    continue when !declared_unmodeled(target, scope, 0).is_empty()
    continue when declared_word(normalized) in ["any", "unknown", "never"] or declared_word(target) in ["any", "unknown", "never", "void", "object"]
    continue when declared_assignable(normalized, target, scope, 0)
    let shown = declared_type_text(widened_literal(normalized), scope, 0)
    let target_text = declared_type_text(parameter.target, scope, 0)
    var at = model.Span(start: 0, end: 0)
    if i < site.argument_spans.len() { at = site.argument_spans[i] }
    diagnostics += [model.Diagnostic(category: .Semantic, code: "TS2345", message: f"Argument of type '{shown}' is not assignable to parameter of type '{target_text}'.", file: source.id, span: at)]
  }
  diagnostics
}

pure simple_constraint_type(text: Str) -> model.SignatureType? {
  let trimmed = text.trim()
  return null when trimmed == ""
  return null unless rx"^[A-Za-z_$][A-Za-z0-9_$.]*$".matches(trimmed)
  return .NamedType(trimmed.split("."), [])
}
