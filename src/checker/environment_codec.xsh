##! Compact JSON-compatible codec for the shared declaration type model.
##!
##! Type nodes, members, signatures and parameters encode to maps with short keys carrying only the
##! fields their variant uses. Decoding rejects unknown tags or malformed fields, so an artifact can
##! never produce a partially decoded declaration. Decoded values are the model's own
##! InterfaceTemplate and AliasDeclaration records, usable wherever the parsed model is.
##!
##! A declaration file contributes every top-level type declaration in source order (an interface can
##! be declared more than once in one file and merges across files), its type aliases, and the types
##! of its global value declarations (`declare var JSON: JSON`). Interface forms the parser keeps as
##! GenericInterface or Generic normalize to one-parameter InterfaceTemplates whose parameter is the
##! statement's annotation.
use src.core.model
use src.parser.parser

## A declared interface template under its name.
export type NamedTemplate = {name: Str, template: model.InterfaceTemplate}

## A declared type alias under its name.
export type NamedAlias = {name: Str, alias: model.AliasDeclaration}

## A declared global value under its name with its declared type.
export type NamedValue = {name: Str, value: model.SignatureType}

## One declaration file's modeled declarations in source order.
export type TemplateFile = {name: Str, interfaces: List[NamedTemplate], aliases: List[NamedAlias], values: List[NamedValue]}

pure map_of(value: Any) -> Map[Any]? {
  guard let found = value.require(Map[Any]) else { return null }
  found
}

pure text_field(value: Map[Any], key: Str) -> Str? {
  guard let found = (value.get(key) ?? null).require(Str) else { return null }
  found
}

pure bool_field(value: Map[Any], key: Str) -> Bool? {
  guard let found = (value.get(key) ?? null).require(Bool) else { return null }
  found
}

pure texts_field(value: Map[Any], key: Str) -> List[Str]? {
  guard let found = (value.get(key) ?? null).require(List[Str]) else { return null }
  found
}

pure items_field(value: Map[Any], key: Str) -> List[Any]? {
  guard let found = (value.get(key) ?? null).require(List[Any]) else { return null }
  found
}

pure encode_literal(literal: model.LiteralType) -> Map[Any] {
  var m: Map[Any] = {}
  if let .StringLiteral(text) = literal {
    m["k"] = "s"
    m["v"] = text
    return m
  }
  if let .NumberLiteral(text) = literal {
    m["k"] = "n"
    m["v"] = text
    return m
  }
  if let .BooleanLiteral(flag) = literal {
    m["k"] = "b"
    m["v"] = flag
    return m
  }
  m["k"] = "z"
  m
}

pure decode_literal(value: Any) -> model.LiteralType? {
  guard let m = map_of(value) else { return null }
  guard let kind = text_field(m, "k") else { return null }
  if kind == "s" {
    guard let text = text_field(m, "v") else { return null }
    return .StringLiteral(text)
  }
  if kind == "n" {
    guard let text = text_field(m, "v") else { return null }
    return .NumberLiteral(text)
  }
  if kind == "b" {
    guard let flag = bool_field(m, "v") else { return null }
    return .BooleanLiteral(flag)
  }
  return .NullLiteral when kind == "z"
  null
}

pure encode_types(items: List[model.SignatureType]) -> List[Any] {
  collect {
    for item in items { yield encode_type(item) }
  }
}

pure encode_typeref(ref: model.TypeRef) -> Map[Any] {
  var m: Map[Any] = {}
  m["n"] = ref.name
  if ref.argument != "" { m["a"] = ref.argument }
  m
}

pure decode_typeref(value: Any) -> model.TypeRef? {
  guard let m = map_of(value) else { return null }
  guard let name = text_field(m, "n") else { return null }
  var argument = ""
  if "a" in m {
    guard let found = text_field(m, "a") else { return null }
    argument = found
  }
  model.TypeRef(name:, argument:)
}

pure encode_type_parameters(parameters: List[model.TypeParameter]) -> List[Any] {
  collect {
    for parameter in parameters {
      var m: Map[Any] = {}
      m["n"] = parameter.name
      if let constraint = parameter.constraint { m["t"] = encode_type(constraint) }
      if let fallback = parameter.fallback { m["d"] = encode_type(fallback) }
      if !parameter.modifiers.is_empty() { m["m"] = parameter.modifiers }
      yield m
    }
  }
}

pure decode_type_parameters(items: List[Any], depth: Int) -> List[model.TypeParameter]? {
  return null when depth > 64
  var ok = true
  let found: List[model.TypeParameter] = collect {
    for item in items {
      guard let value = decode_type_parameter(item, depth + 1) else { ok = false; break }
      yield value
    }
  }
  return null unless ok
  found
}

pure decode_type_parameter(item: Any, depth: Int) -> model.TypeParameter? {
  guard let m = map_of(item) else { return null }
  guard let name = text_field(m, "n") else { return null }
  var constraint: model.SignatureType? = null
  if "t" in m {
    guard let inner = decode_type(m.get("t") ?? null, depth + 1) else { return null }
    constraint = inner
  }
  var fallback: model.SignatureType? = null
  if "d" in m {
    guard let inner = decode_type(m.get("d") ?? null, depth + 1) else { return null }
    fallback = inner
  }
  var modifiers = []
  if "m" in m {
    guard let found = texts_field(m, "m") else { return null }
    modifiers = found
  }
  model.TypeParameter(name:, constraint:, fallback:, modifiers:)
}

pure parameter_kind_code(kind: model.ParameterKind) -> Str {
  return "q" when kind == .RequiredParameter
  return "o" when kind == .OptionalParameter
  return "t" when kind == .ThisParameter
  "r"
}

pure parameter_kind_from(code: Str) -> model.ParameterKind? {
  return .RequiredParameter when code == "q"
  return .OptionalParameter when code == "o"
  return .ThisParameter when code == "t"
  return .RestParameter when code == "r"
  null
}

pure marker_code(marker: model.TupleMarker) -> Str {
  return "f" when marker == .FixedElement
  return "o" when marker == .OptionalElement
  "r"
}

pure marker_from(code: Str) -> model.TupleMarker? {
  return .FixedElement when code == "f"
  return .OptionalElement when code == "o"
  return .RestElement when code == "r"
  null
}

pure encode_parameters(parameters: List[model.Parameter]) -> List[Any] {
  collect {
    for parameter in parameters {
      var m: Map[Any] = {}
      m["n"] = parameter.name
      m["k"] = parameter_kind_code(parameter.kind)
      m["t"] = encode_type(parameter.target)
      yield m
    }
  }
}

pure decode_parameters(items: List[Any], depth: Int) -> List[model.Parameter]? {
  return null when depth > 64
  var ok = true
  let found: List[model.Parameter] = collect {
    for item in items {
      guard let value = decode_parameter(item, depth + 1) else { ok = false; break }
      yield value
    }
  }
  return null unless ok
  found
}

pure decode_parameter(item: Any, depth: Int) -> model.Parameter? {
  guard let m = map_of(item) else { return null }
  guard let name = text_field(m, "n") else { return null }
  guard let raw_kind = text_field(m, "k") else { return null }
  guard let kind = parameter_kind_from(raw_kind) else { return null }
  guard let target = decode_type(m.get("t") ?? null, depth + 1) else { return null }
  model.Parameter(name:, kind:, target:)
}

pure encode_signature(signature: model.Signature) -> Map[Any] {
  var m: Map[Any] = {}
  if signature.exported { m["e"] = true }
  if !signature.type_parameters.is_empty() { m["g"] = encode_type_parameters(signature.type_parameters) }
  if !signature.parameters.is_empty() { m["p"] = encode_parameters(signature.parameters) }
  m["t"] = encode_type(signature.result)
  if signature.default_export { m["d"] = true }
  m
}

pure decode_signature(value: Any, depth: Int) -> model.Signature? {
  return null when depth > 64
  guard let m = map_of(value) else { return null }
  var exported = false
  if "e" in m {
    guard let flag = bool_field(m, "e") else { return null }
    exported = flag
  }
  var type_parameters: List[model.TypeParameter] = []
  if "g" in m {
    guard let items = items_field(m, "g") else { return null }
    guard let found = decode_type_parameters(items, depth + 1) else { return null }
    type_parameters = found
  }
  var parameters: List[model.Parameter] = []
  if "p" in m {
    guard let items = items_field(m, "p") else { return null }
    guard let found = decode_parameters(items, depth + 1) else { return null }
    parameters = found
  }
  guard let result = decode_type(m.get("t") ?? null, depth + 1) else { return null }
  var default_export = false
  if "d" in m {
    guard let flag = bool_field(m, "d") else { return null }
    default_export = flag
  }
  model.Signature(exported:, type_parameters:, parameters:, result:, default_export:)
}

pure encode_members(members: List[model.InterfaceMember]) -> List[Any] {
  collect {
    for member in members { yield encode_member(member) }
  }
}

pure encode_member(member: model.InterfaceMember) -> Map[Any] {
  var m: Map[Any] = {}
  if let .RequiredProperty(property) = member {
    m["k"] = "R"
    m["n"] = property.name
    m["t"] = encode_typeref(property.target)
    return m
  }
  if let .OptionalProperty(property) = member {
    m["k"] = "O"
    m["n"] = property.name
    m["t"] = encode_typeref(property.target)
    return m
  }
  if let .IndexMember(index) = member {
    m["k"] = "I"
    m["n"] = index.name
    m["y"] = encode_typeref(index.key)
    m["a"] = [encode_typeref(target) for target in index.targets]
    return m
  }
  if let .LiteralProperty(name, optional, literal) = member {
    m["k"] = "L"
    m["n"] = name
    if optional { m["o"] = true }
    m["v"] = encode_literal(literal)
    return m
  }
  if let .TypedProperty(name, optional, target) = member {
    m["k"] = "T"
    m["n"] = name
    if optional { m["o"] = true }
    m["t"] = encode_type(target)
    return m
  }
  if let .MethodSignature(name, signature) = member {
    m["k"] = "M"
    m["n"] = name
    m["s"] = encode_signature(signature)
    return m
  }
  if let .CallSignature(signature) = member {
    m["k"] = "C"
    m["s"] = encode_signature(signature)
    return m
  }
  if let .ConstructSignature(signature) = member {
    m["k"] = "N"
    m["s"] = encode_signature(signature)
    return m
  }
  if let .ComputedMethod(path, optional, signature) = member {
    m["k"] = "E"
    m["p"] = path
    if optional { m["o"] = true }
    m["s"] = encode_signature(signature)
    return m
  }
  if let .ComputedProperty(path, optional, target) = member {
    m["k"] = "P"
    m["p"] = path
    if optional { m["o"] = true }
    m["t"] = encode_type(target)
    return m
  }
  if let .OptionalMethod(name, signature) = member {
    m["k"] = "Q"
    m["n"] = name
    m["s"] = encode_signature(signature)
    return m
  }
  if let .Accessor(name, flag, signature) = member {
    m["k"] = "A"
    m["n"] = name
    if flag { m["o"] = true }
    m["s"] = encode_signature(signature)
    return m
  }
  if let .TypedIndex(name, key, value) = member {
    m["k"] = "X"
    m["n"] = name
    m["y"] = encode_type(key)
    m["t"] = encode_type(value)
    return m
  }
  if let .ReadonlyMember(inner) = member {
    m["k"] = "D"
    m["i"] = encode_member(inner)
    return m
  }
  m["k"] = "!"
  m
}

pure decode_members(items: List[Any], depth: Int) -> List[model.InterfaceMember]? {
  return null when depth > 64
  var ok = true
  let found: List[model.InterfaceMember] = collect {
    for item in items {
      guard let member = decode_member(item, depth + 1) else { ok = false; break }
      yield member
    }
  }
  return null unless ok
  found
}

pure optional_flag(m: Map[Any]) -> Bool? {
  return false when !("o" in m)
  bool_field(m, "o")
}

pure decode_member(value: Any, depth: Int) -> model.InterfaceMember? {
  return null when depth > 64
  guard let m = map_of(value) else { return null }
  guard let kind = text_field(m, "k") else { return null }
  if kind == "R" or kind == "O" {
    guard let name = text_field(m, "n") else { return null }
    guard let target = decode_typeref(m.get("t") ?? null) else { return null }
    let property = model.Property(name:, target:)
    return if kind == "R" { .RequiredProperty(property) } else { .OptionalProperty(property) }
  }
  if kind == "I" {
    guard let name = text_field(m, "n") else { return null }
    guard let key = decode_typeref(m.get("y") ?? null) else { return null }
    guard let items = items_field(m, "a") else { return null }
    var valid = true
    let targets: List[model.TypeRef] = collect {
      for item in items {
        guard let target = decode_typeref(item) else { valid = false; break }
        yield target
      }
    }
    return null unless valid
    return .IndexMember(model.IndexSignature(name:, key:, targets:))
  }
  if kind == "L" {
    guard let name = text_field(m, "n") else { return null }
    guard let optional = optional_flag(m) else { return null }
    guard let literal = decode_literal(m.get("v") ?? null) else { return null }
    return .LiteralProperty(name, optional, literal)
  }
  if kind == "T" {
    guard let name = text_field(m, "n") else { return null }
    guard let optional = optional_flag(m) else { return null }
    guard let target = decode_type(m.get("t") ?? null, depth + 1) else { return null }
    return .TypedProperty(name, optional, target)
  }
  if kind == "M" or kind == "Q" {
    guard let name = text_field(m, "n") else { return null }
    guard let signature = decode_signature(m.get("s") ?? null, depth + 1) else { return null }
    return if kind == "M" { .MethodSignature(name, signature) } else { .OptionalMethod(name, signature) }
  }
  if kind == "C" {
    guard let signature = decode_signature(m.get("s") ?? null, depth + 1) else { return null }
    return .CallSignature(signature)
  }
  if kind == "N" {
    guard let signature = decode_signature(m.get("s") ?? null, depth + 1) else { return null }
    return .ConstructSignature(signature)
  }
  if kind == "E" or kind == "P" {
    var path = []
    if "p" in m {
      guard let found = texts_field(m, "p") else { return null }
      path = found
    }
    guard let optional = optional_flag(m) else { return null }
    if kind == "E" {
      guard let signature = decode_signature(m.get("s") ?? null, depth + 1) else { return null }
      return .ComputedMethod(path, optional, signature)
    }
    guard let target = decode_type(m.get("t") ?? null, depth + 1) else { return null }
    return .ComputedProperty(path, optional, target)
  }
  if kind == "A" {
    guard let name = text_field(m, "n") else { return null }
    guard let flag = optional_flag(m) else { return null }
    guard let signature = decode_signature(m.get("s") ?? null, depth + 1) else { return null }
    return .Accessor(name, flag, signature)
  }
  if kind == "X" {
    guard let name = text_field(m, "n") else { return null }
    guard let key = decode_type(m.get("y") ?? null, depth + 1) else { return null }
    guard let target = decode_type(m.get("t") ?? null, depth + 1) else { return null }
    return .TypedIndex(name, key, target)
  }
  if kind == "D" {
    guard let inner = decode_member(m.get("i") ?? null, depth + 1) else { return null }
    return .ReadonlyMember(inner)
  }
  null
}

pure encode_tuple_element(element: model.TupleElement) -> Map[Any] {
  var m: Map[Any] = {}
  if let label = element.label { m["l"] = label }
  m["m"] = marker_code(element.marker)
  m["t"] = encode_type(element.target)
  m
}

pure decode_tuple_elements(items: List[Any], depth: Int) -> List[model.TupleElement]? {
  return null when depth > 64
  var ok = true
  let found: List[model.TupleElement] = collect {
    for item in items {
      guard let value = decode_tuple_element(item, depth + 1) else { ok = false; break }
      yield value
    }
  }
  return null unless ok
  found
}

pure decode_tuple_element(item: Any, depth: Int) -> model.TupleElement? {
  guard let m = map_of(item) else { return null }
  var label = null
  if "l" in m {
    guard let text = text_field(m, "l") else { return null }
    label = text
  }
  guard let raw_marker = text_field(m, "m") else { return null }
  guard let marker = marker_from(raw_marker) else { return null }
  guard let target = decode_type(m.get("t") ?? null, depth + 1) else { return null }
  model.TupleElement(label:, marker:, target:)
}

pure encode_text(text: model.TemplateText) -> Map[Any] {
  var m: Map[Any] = {}
  m["r"] = text.raw
  m["c"] = text.cooked
  m
}

pure encode_type(target: model.SignatureType) -> Map[Any] {
  var m: Map[Any] = {}
  if let .TypePredicate(name, inner) = target {
    m["k"] = "Y"
    m["n"] = name
    m["t"] = encode_type(inner)
    return m
  }
  if let .Assertion(name, inner) = target {
    m["k"] = "Z"
    m["n"] = name
    if let subject = inner { m["t"] = encode_type(subject) }
    return m
  }
  if let .NamedType(path, args) = target {
    m["k"] = "N"
    m["p"] = path
    if !args.is_empty() { m["a"] = encode_types(args) }
    return m
  }
  if let .FunctionType(generics, parameters, result) = target {
    m["k"] = "F"
    if !generics.is_empty() { m["g"] = encode_type_parameters(generics) }
    if !parameters.is_empty() { m["p"] = encode_parameters(parameters) }
    m["t"] = encode_type(result)
    return m
  }
  if let .ConstructorType(generics, parameters, result, abstract) = target {
    m["k"] = "C"
    if !generics.is_empty() { m["g"] = encode_type_parameters(generics) }
    if !parameters.is_empty() { m["p"] = encode_parameters(parameters) }
    m["t"] = encode_type(result)
    if abstract { m["x"] = true }
    return m
  }
  if let .ParenthesizedType(inner) = target {
    m["k"] = "P"
    m["t"] = encode_type(inner)
    return m
  }
  if let .ObjectType(members) = target {
    m["k"] = "O"
    if !members.is_empty() { m["m"] = encode_members(members) }
    return m
  }
  if let .InferType(name, constraint) = target {
    m["k"] = "I"
    m["n"] = name
    if let bound = constraint { m["t"] = encode_type(bound) }
    return m
  }
  if let .TypeOfImport(specifier, path, args) = target {
    m["k"] = "Q"
    m["s"] = specifier
    m["p"] = path
    if !args.is_empty() { m["a"] = encode_types(args) }
    return m
  }
  if let .TypeQuery(path, args) = target {
    m["k"] = "T"
    m["p"] = path
    if !args.is_empty() { m["a"] = encode_types(args) }
    return m
  }
  if target is .UniqueSymbol {
    m["k"] = "U"
    return m
  }
  if let .KeyOf(inner) = target {
    m["k"] = "K"
    m["t"] = encode_type(inner)
    return m
  }
  if let .IndexedAccess(base, index) = target {
    m["k"] = "X"
    m["b"] = encode_type(base)
    m["i"] = encode_type(index)
    return m
  }
  if let .ArrayType(inner) = target {
    m["k"] = "A"
    m["t"] = encode_type(inner)
    return m
  }
  if let .TupleType(elements) = target {
    m["k"] = "L"
    if !elements.is_empty() { m["e"] = [encode_tuple_element(element) for element in elements] }
    return m
  }
  if let .ReadonlyType(inner) = target {
    m["k"] = "R"
    m["t"] = encode_type(inner)
    return m
  }
  if let .UnionType(parts) = target {
    m["k"] = "V"
    m["a"] = encode_types(parts)
    return m
  }
  if let .IntersectionType(parts) = target {
    m["k"] = "B"
    m["a"] = encode_types(parts)
    return m
  }
  if let .MappedType(mapping) = target {
    m["k"] = "M"
    m["n"] = mapping.name
    m["y"] = encode_type(mapping.keys)
    if let body = mapping.target { m["t"] = encode_type(body) }
    if let rename = mapping.rename { m["w"] = encode_type(rename) }
    if mapping.readonly != "" { m["d"] = mapping.readonly }
    if mapping.optional != "" { m["o"] = mapping.optional }
    return m
  }
  if let .ConditionalType(subject, against, yes, no) = target {
    m["k"] = "D"
    m["a"] = [encode_type(subject), encode_type(against), encode_type(yes), encode_type(no)]
    return m
  }
  if target is .ThisType {
    m["k"] = "H"
    return m
  }
  if let .LiteralTypeNode(literal) = target {
    m["k"] = "G"
    m["l"] = encode_literal(literal)
    return m
  }
  if let .ImportedType(specifier, path, args) = target {
    m["k"] = "E"
    m["s"] = specifier
    m["p"] = path
    if !args.is_empty() { m["a"] = encode_types(args) }
    return m
  }
  if let .TemplateType(head, spans) = target {
    m["k"] = "W"
    m["h"] = encode_text(head)
    m["s"] = collect {
      for span in spans {
        var item: Map[Any] = {}
        item["t"] = encode_type(span.target)
        item["r"] = span.literal.raw
        item["c"] = span.literal.cooked
        yield item
      }
    }
    return m
  }
  m["k"] = "!"
  m
}

pure decode_type_arguments(m: Map[Any], depth: Int) -> List[model.SignatureType]? {
  return null when depth > 64
  return [] when !("a" in m)
  guard let items = items_field(m, "a") else { return null }
  var ok = true
  let found: List[model.SignatureType] = collect {
    for item in items {
      guard let inner = decode_type(item, depth + 1) else { ok = false; break }
      yield inner
    }
  }
  return null unless ok
  found
}

pure decode_type_parameter_lists(m: Map[Any], depth: Int) -> List[model.TypeParameter]? {
  return null when depth > 64
  return [] when !("g" in m)
  guard let items = items_field(m, "g") else { return null }
  decode_type_parameters(items, depth + 1)
}

pure decode_parameter_lists(m: Map[Any], depth: Int) -> List[model.Parameter]? {
  return null when depth > 64
  return [] when !("p" in m)
  guard let items = items_field(m, "p") else { return null }
  decode_parameters(items, depth + 1)
}

## Decode one encoded type node; null on any malformed field.
export pure decode_type(value: Any, depth: Int) -> model.SignatureType? {
  return null when depth > 64
  guard let m = map_of(value) else { return null }
  guard let kind = text_field(m, "k") else { return null }
  if kind == "N" {
    guard let path = texts_field(m, "p") else { return null }
    guard let args = decode_type_arguments(m, depth) else { return null }
    return .NamedType(path, args)
  }
  if kind == "P" or kind == "K" or kind == "A" or kind == "R" {
    guard let inner = decode_type(m.get("t") ?? null, depth + 1) else { return null }
    return if kind == "P" { .ParenthesizedType(inner) } else if kind == "K" { .KeyOf(inner) } else if kind == "A" { .ArrayType(inner) } else { .ReadonlyType(inner) }
  }
  if kind == "X" {
    guard let base = decode_type(m.get("b") ?? null, depth + 1) else { return null }
    guard let index = decode_type(m.get("i") ?? null, depth + 1) else { return null }
    return .IndexedAccess(base, index)
  }
  if kind == "V" or kind == "B" {
    guard let items = items_field(m, "a") else { return null }
    var valid = true
    let parts: List[model.SignatureType] = collect {
      for item in items {
        guard let inner = decode_type(item, depth + 1) else { valid = false; break }
        yield inner
      }
    }
    return null unless valid
    return if kind == "V" { .UnionType(parts) } else { .IntersectionType(parts) }
  }
  if kind == "O" {
    guard let items = items_field(m, "m") else { return .ObjectType([]) }
    guard let members = decode_members(items, depth + 1) else { return null }
    return .ObjectType(members)
  }
  if kind == "F" or kind == "C" {
    guard let generics = decode_type_parameter_lists(m, depth) else { return null }
    guard let parameters = decode_parameter_lists(m, depth) else { return null }
    guard let result = decode_type(m.get("t") ?? null, depth + 1) else { return null }
    return .FunctionType(generics, parameters, result) when kind == "F"
    var abstract = false
    if "x" in m {
      guard let flag = bool_field(m, "x") else { return null }
      abstract = flag
    }
    return .ConstructorType(generics, parameters, result, abstract)
  }
  if kind == "Y" {
    guard let name = text_field(m, "n") else { return null }
    guard let inner = decode_type(m.get("t") ?? null, depth + 1) else { return null }
    return .TypePredicate(name, inner)
  }
  if kind == "Z" {
    guard let name = text_field(m, "n") else { return null }
    var subject: model.SignatureType? = null
    if "t" in m {
      guard let inner = decode_type(m.get("t") ?? null, depth + 1) else { return null }
      subject = inner
    }
    return .Assertion(name, subject)
  }
  if kind == "I" {
    guard let name = text_field(m, "n") else { return null }
    var constraint: model.SignatureType? = null
    if "t" in m {
      guard let inner = decode_type(m.get("t") ?? null, depth + 1) else { return null }
      constraint = inner
    }
    return .InferType(name, constraint)
  }
  if kind == "Q" or kind == "E" {
    guard let specifier = text_field(m, "s") else { return null }
    guard let path = texts_field(m, "p") else { return null }
    guard let args = decode_type_arguments(m, depth) else { return null }
    return if kind == "Q" { .TypeOfImport(specifier, path, args) } else { .ImportedType(specifier, path, args) }
  }
  if kind == "T" {
    guard let path = texts_field(m, "p") else { return null }
    guard let args = decode_type_arguments(m, depth) else { return null }
    return .TypeQuery(path, args)
  }
  return .UniqueSymbol when kind == "U"
  return .ThisType when kind == "H"
  if kind == "L" {
    return .TupleType([]) when !("e" in m)
    guard let items = items_field(m, "e") else { return null }
    guard let elements = decode_tuple_elements(items, depth + 1) else { return null }
    return .TupleType(elements)
  }
  if kind == "M" {
    guard let name = text_field(m, "n") else { return null }
    guard let keys = decode_type(m.get("y") ?? null, depth + 1) else { return null }
    var body: model.SignatureType? = null
    if "t" in m {
      guard let inner = decode_type(m.get("t") ?? null, depth + 1) else { return null }
      body = inner
    }
    var rename: model.SignatureType? = null
    if "w" in m {
      guard let inner = decode_type(m.get("w") ?? null, depth + 1) else { return null }
      rename = inner
    }
    var readonly = ""
    if "d" in m {
      guard let text = text_field(m, "d") else { return null }
      readonly = text
    }
    var optional = ""
    if "o" in m {
      guard let text = text_field(m, "o") else { return null }
      optional = text
    }
    return .MappedType(model.Mapping(name:, keys:, target: body, rename:, readonly:, optional:))
  }
  if kind == "D" {
    guard let items = items_field(m, "a") else { return null }
    return null unless items.len() == 4
    guard let subject = decode_type(items[0], depth + 1) else { return null }
    guard let against = decode_type(items[1], depth + 1) else { return null }
    guard let yes = decode_type(items[2], depth + 1) else { return null }
    guard let no = decode_type(items[3], depth + 1) else { return null }
    return .ConditionalType(subject, against, yes, no)
  }
  if kind == "G" {
    guard let literal = decode_literal(m.get("l") ?? null) else { return null }
    return .LiteralTypeNode(literal)
  }
  if kind == "W" {
    guard let head_map = map_of(m.get("h") ?? null) else { return null }
    guard let raw = text_field(head_map, "r") else { return null }
    guard let cooked = text_field(head_map, "c") else { return null }
    var valid = true
    let spans: List[model.TemplateSpan] = if "s" in m {
      guard let items = items_field(m, "s") else { return null }
      collect {
        for item in items {
          guard let span = map_of(item) else { valid = false; break }
          guard let target = decode_type(span.get("t") ?? null, depth + 1) else { valid = false; break }
          guard let span_raw = text_field(span, "r") else { valid = false; break }
          guard let span_cooked = text_field(span, "c") else { valid = false; break }
          yield model.TemplateSpan(target:, literal: model.TemplateText(raw: span_raw, cooked: span_cooked))
        }
      }
    } else {
      []
    }
    return null unless valid
    return .TemplateType(model.TemplateText(raw:, cooked:), spans)
  }
  null
}

pure encode_template(template: model.InterfaceTemplate) -> Map[Any] {
  var m: Map[Any] = {}
  if template.exported { m["e"] = true }
  if !template.parameters.is_empty() { m["g"] = encode_type_parameters(template.parameters) }
  if !template.bases.is_empty() { m["b"] = encode_types(template.bases) }
  if !template.members.is_empty() { m["m"] = encode_members(template.members) }
  m
}

## Decode one encoded interface template; null on any malformed field.
export pure decode_template(value: Any, depth: Int) -> model.InterfaceTemplate? {
  return null when depth > 64
  guard let m = map_of(value) else { return null }
  var exported = false
  if "e" in m {
    guard let flag = bool_field(m, "e") else { return null }
    exported = flag
  }
  guard let parameters = decode_type_parameter_lists(m, depth) else { return null }
  var valid = true
  let bases: List[model.SignatureType] = if "b" in m {
    guard let items = items_field(m, "b") else { return null }
    collect {
      for item in items {
        guard let base = decode_type(item, depth + 1) else { valid = false; break }
        yield base
      }
    }
  } else {
    []
  }
  return null unless valid
  var members: List[model.InterfaceMember] = []
  if "m" in m {
    guard let items = items_field(m, "m") else { return null }
    guard let found = decode_members(items, depth + 1) else { return null }
    members = found
  }
  model.InterfaceTemplate(exported:, parameters:, bases:, members:)
}

pure encode_alias(alias: model.AliasDeclaration) -> Map[Any] {
  var m: Map[Any] = {}
  if alias.exported { m["e"] = true }
  if !alias.type_parameters.is_empty() { m["g"] = encode_type_parameters(alias.type_parameters) }
  m["t"] = encode_type(alias.target)
  m
}

## Decode one encoded type alias; null on any malformed field.
export pure decode_alias(value: Any, depth: Int) -> model.AliasDeclaration? {
  return null when depth > 64
  guard let m = map_of(value) else { return null }
  var exported = false
  if "e" in m {
    guard let flag = bool_field(m, "e") else { return null }
    exported = flag
  }
  guard let parameters = decode_type_parameter_lists(m, depth) else { return null }
  guard let target = decode_type(m.get("t") ?? null, depth + 1) else { return null }
  model.AliasDeclaration(exported:, type_parameters: parameters, target:)
}

pure encode_named_templates(items: List[NamedTemplate]) -> List[Any] {
  collect {
    for item in items {
      var row: Map[Any] = {}
      row["n"] = item.name
      row["v"] = encode_template(item.template)
      yield row
    }
  }
}

pure encode_named_aliases(items: List[NamedAlias]) -> List[Any] {
  collect {
    for item in items {
      var row: Map[Any] = {}
      row["n"] = item.name
      row["v"] = encode_alias(item.alias)
      yield row
    }
  }
}

pure encode_named_values(items: List[NamedValue]) -> List[Any] {
  collect {
    for item in items {
      var row: Map[Any] = {}
      row["n"] = item.name
      row["v"] = encode_type(item.value)
      yield row
    }
  }
}

pure encode_file(file: TemplateFile) -> Map[Any] {
  var entry: Map[Any] = {}
  entry["n"] = file.name
  if !file.interfaces.is_empty() { entry["t"] = encode_named_templates(file.interfaces) }
  if !file.aliases.is_empty() { entry["a"] = encode_named_aliases(file.aliases) }
  if !file.values.is_empty() { entry["d"] = encode_named_values(file.values) }
  entry
}

pure decode_named_templates(value: Any) -> List[NamedTemplate]? {
  guard let listed = value.require(List[Any]) else { return null }
  var ok = true
  let found: List[NamedTemplate] = collect {
    for pair in listed {
      guard let row = map_of(pair) else { ok = false; break }
      guard let declared = text_field(row, "n") else { ok = false; break }
      guard let template = decode_template(row.get("v") ?? null, 0) else { ok = false; break }
      yield NamedTemplate(declared, template)
    }
  }
  return null unless ok
  found
}

pure decode_named_aliases(value: Any) -> List[NamedAlias]? {
  guard let listed = value.require(List[Any]) else { return null }
  var ok = true
  let found: List[NamedAlias] = collect {
    for pair in listed {
      guard let row = map_of(pair) else { ok = false; break }
      guard let declared = text_field(row, "n") else { ok = false; break }
      guard let alias = decode_alias(row.get("v") ?? null, 0) else { ok = false; break }
      yield NamedAlias(declared, alias)
    }
  }
  return null unless ok
  found
}

pure decode_named_values(value: Any) -> List[NamedValue]? {
  guard let listed = value.require(List[Any]) else { return null }
  var ok = true
  let found: List[NamedValue] = collect {
    for pair in listed {
      guard let row = map_of(pair) else { ok = false; break }
      guard let declared = text_field(row, "n") else { ok = false; break }
      guard let declared_type = decode_type(row.get("v") ?? null, 0) else { ok = false; break }
      yield NamedValue(declared, declared_type)
    }
  }
  return null unless ok
  found
}

## Encode the declaration files to the compact JSON-compatible payload.
export pure encode_files(files: List[TemplateFile]) -> List[Any] {
  collect {
    for file in files { yield encode_file(file) }
  }
}

## Decode a declarations payload; any malformed row, unknown tag or missing field is null.
export pure decode_files(items: List[Any]) -> List[TemplateFile]? {
  var ok = true
  let decoded: List[TemplateFile] = collect {
    for item in items {
      guard let entry = map_of(item) else { ok = false; break }
      guard let name = text_field(entry, "n") else { ok = false; break }
      var interfaces: List[NamedTemplate] = []
      if "t" in entry {
        guard let found = decode_named_templates(entry.get("t") ?? null) else { ok = false; break }
        interfaces = found
      }
      var aliases: List[NamedAlias] = []
      if "a" in entry {
        guard let found = decode_named_aliases(entry.get("a") ?? null) else { ok = false; break }
        aliases = found
      }
      var values: List[NamedValue] = []
      if "d" in entry {
        guard let found = decode_named_values(entry.get("d") ?? null) else { ok = false; break }
        values = found
      }
      yield TemplateFile(name:, interfaces:, aliases:, values:)
    }
  }
  return null unless ok
  decoded
}

pure typeref_ref(base: model.TypeRef) -> model.SignatureType {
  return .NamedType([base.name], []) when base.argument == ""
  (.NamedType([base.name], [.NamedType([base.argument], [])]))
}

pure variance_modifiers(variance: model.Variance) -> List[Str] {
  return ["in"] when variance == .In
  return ["out"] when variance == .Out
  return ["in", "out"] when variance == .InOut
  []
}

pure parameterized_template(exported: Bool, annotation: Str, variance: model.Variance, bases: List[model.SignatureType], members: model.TypeMembers) -> model.InterfaceTemplate {
  let parameters = if annotation == "" { [] } else { [model.TypeParameter(name: annotation, constraint: null, fallback: null, modifiers: variance_modifiers(variance))] }
  model.InterfaceTemplate(exported:, parameters:, bases:, members:)
}

# The shared type model's interface template for a top-level statement, or null when the statement declares no interface. Interface, AmbientInterface, TemplateInterface and local interfaces keep their members; GenericInterface and Generic interfaces carry the statement annotation as their one type parameter.
pure top_level_template(statement: model.Statement) -> model.InterfaceTemplate? {
  if let .Interface(shape) = statement.kind {
    return model.InterfaceTemplate(exported: shape.exported, parameters: [], bases: [], members: [.RequiredProperty(property) for property in shape.properties])
  }
  if let .AmbientInterface(declaration) = statement.kind {
    return model.InterfaceTemplate(exported: declaration.exported, parameters: [], bases: [typeref_ref(base) for base in declaration.bases], members: declaration.members)
  }
  if let .TemplateInterface(template) = statement.kind { return template }
  if let .GenericInterface(declaration) = statement.kind {
    let bases: List[model.SignatureType] = if let base = declaration.base { [typeref_ref(base)] } else { [] }
    return parameterized_template(declaration.exported, statement.annotation, declaration.variance, bases, declaration.properties)
  }
  if let .Generic(shape) = statement.kind {
    return parameterized_template(shape.exported, statement.annotation, .Unspecified, [], [.RequiredProperty(property) for property in shape.properties])
  }
  if let .ModuleStatement(_, inner) = statement.kind {
    if let .LocalInterface(declared, template) = inner {
      return template when declared == "" or declared == statement.name
      return template
    }
  }
  null
}

# The declared type of a global value statement whose type is a plain named type, union of named types or other modeled signature type; null for other statements.
pure value_declaration(stmt: model.Statement) -> model.SignatureType? {
  if let .Ambient(variable) = stmt.kind {
    return null when variable.targets.is_empty()
    return make_declared_union([typeref_ref(target) for target in variable.targets])
  }
  if let .AmbientTyped(_, _, target) = stmt.kind { return target }
  if let .AmbientVariable(_, _, target) = stmt.kind { return target }
  if let .Declare(signature) = stmt.kind {
    return .FunctionType(signature.type_parameters, signature.parameters, signature.result)
  }
  null
}

pure make_declared_union(parts: List[model.SignatureType]) -> model.SignatureType {
  return .NamedType(["any"], []) when parts.is_empty()
  return parts[0] when parts.len() == 1
  (.UnionType(parts))
}

## Parse each library source and collect every top-level type declaration, type alias and typed global value in source order.
export pure files(sources: List[model.Source]) -> List[TemplateFile] {
  collect {
    for source in sources {
      let parsed = parser.parse(source)
      var interfaces: List[NamedTemplate] = []
      var aliases: List[NamedAlias] = []
      var values: List[NamedValue] = []
      for stmt in parsed.statements {
        continue when stmt.name == ""
        if let template = top_level_template(stmt) {
          interfaces += [NamedTemplate(stmt.name, template)]
          continue
        }
        if let .TypeAlias(alias) = stmt.kind {
          aliases += [NamedAlias(stmt.name, alias)]
          continue
        }
        if let value = value_declaration(stmt) { values += [NamedValue(stmt.name, value)] }
      }
      continue when interfaces.is_empty() and aliases.is_empty() and values.is_empty()
      yield TemplateFile(name: source.name, interfaces:, aliases:, values:)
    }
  }
}
