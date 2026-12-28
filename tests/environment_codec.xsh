use src.checker.environment_codec
use src.core.model
const generic_text = "interface Array<T> {\n  length: number;\n  push(...items: T[]): number;\n}\ninterface Box<T extends object> {\n  value: T;\n}\ndeclare var JSON: JSON;\ninterface JSON {\n  parse(text: string): any;\n}\ntype Keys<T> = keyof T;\n"

let number_type = model.NamedType(["number"], [])
let string_type = model.NamedType(["string"], [])
let object_type = model.NamedType(["object"], [])

pure sample_parameter(name: Str, kind: model.ParameterKind, target: model.SignatureType) -> model.Parameter {
  model.Parameter(name:, kind:, target:)
}

pure sample_signature(result: model.SignatureType) -> model.Signature {
  model.Signature(
    exported: true,
    type_parameters: [model.TypeParameter(name: "U", constraint: .NamedType(["object"], []), fallback: .NamedType(["string"], []), modifiers: ["in"])],
    parameters: [
      sample_parameter("value", .RequiredParameter, .NamedType(["U"], [])),
      sample_parameter("extra", .OptionalParameter, .ArrayType(.NamedType(["number"], []))),
      sample_parameter("rest", .RestParameter, .TupleType([model.TupleElement("a", .FixedElement, .NamedType(["string"], [])), model.TupleElement(null, .OptionalElement, .NamedType(["number"], [])), model.TupleElement(null, .RestElement, .NamedType(["boolean"], []))])),
    ],
    result:,
  )
}

let template = model.InterfaceTemplate(
  exported: false,
  parameters: [
    model.TypeParameter(name: "T", constraint: .NamedType(["object"], []), fallback: null, modifiers: ["in"]),
    model.TypeParameter(name: "V", constraint: null, fallback: .NamedType(["string"], []), modifiers: []),
  ],
  bases: [.NamedType(["Base"], [.NamedType(["T"], [])]), .NamedType(["Other"], [])],
  members: [
    .RequiredProperty(model.Property("required", model.TypeRef(name: "number", argument: ""))),
    .OptionalProperty(model.Property("optional", model.TypeRef(name: "Array", argument: "T"))),
    .IndexMember(model.IndexSignature("key", model.TypeRef(name: "string", argument: ""), [model.TypeRef(name: "number", argument: ""), model.TypeRef(name: "T", argument: "")])),
    .LiteralProperty("literal", true, .StringLiteral("\"x\"")),
    .TypedProperty("typed", false, .UnionType([.NamedType(["string"], []), .NamedType(["null"], [])])),
    .MethodSignature("method", sample_signature(.NamedType(["U"], []))),
    .CallSignature(sample_signature(.NamedType(["void"], []))),
    .ConstructSignature(sample_signature(.NamedType(["T"], []))),
    .ComputedMethod(["Symbol", "iterator"], true, sample_signature(.NamedType(["U"], []))),
    .ComputedProperty(["Symbol", "toStringTag"], false, .NamedType(["string"], [])),
    .OptionalMethod("optionalMethod", sample_signature(.NamedType(["void"], []))),
    .Accessor("accessor", true, sample_signature(.NamedType(["number"], []))),
    .TypedIndex("index", .NamedType(["string"], []), .NamedType(["number"], [])),
    .ReadonlyMember(.RequiredProperty(model.Property("readonly", model.TypeRef(name: "number", argument: "")))),
  ],
)

let alias = model.AliasDeclaration(
  true,
  [model.TypeParameter(name: "T", constraint: null, fallback: null, modifiers: ["const"])],
  .IntersectionType([
    .TypePredicate("value", .NamedType(["T"], [])),
    .Assertion("value", .NamedType(["T"], [])),
    .Assertion("value", null),
    .FunctionType([model.TypeParameter(name: "U", constraint: null, fallback: null, modifiers: [])], [sample_parameter("input", .RequiredParameter, .NamedType(["U"], []))], .NamedType(["U"], [])),
    .ConstructorType([], [sample_parameter("input", .RequiredParameter, .NamedType(["T"], []))], .ObjectType([.TypedProperty("field", true, .NamedType(["T"], []))]), true),
    .ParenthesizedType(.NamedType(["T"], [])),
    .ObjectType([.TypedProperty("field", false, .NamedType(["T"], []))]),
    .InferType("U", .NamedType(["string"], [])),
    .InferType("U", null),
    .TypeOfImport("./module", ["Exported"], [.NamedType(["number"], [])]),
    .TypeQuery(["globalThis"], []),
    .UniqueSymbol,
    .KeyOf(.NamedType(["T"], [])),
    .IndexedAccess(.NamedType(["T"], []), .LiteralTypeNode(.StringLiteral("\"field\""))),
    .ArrayType(.NamedType(["T"], [])),
    .TupleType([model.TupleElement("first", .FixedElement, .NamedType(["T"], [])), model.TupleElement(null, .RestElement, .NamedType(["number"], []))]),
    .ReadonlyType(.ArrayType(.NamedType(["T"], []))),
    .UnionType([.NamedType(["T"], []), .LiteralTypeNode(.NumberLiteral("1"))]),
    .MappedType(model.Mapping(name: "K", keys: .NamedType(["T"], []), target: .NamedType(["T"], []), rename: .NamedType(["K"], []), readonly: "+readonly", optional: "?")),
    .ConditionalType(.NamedType(["T"], []), .NamedType(["string"], []), .LiteralTypeNode(.BooleanLiteral(true)), .LiteralTypeNode(.NullLiteral)),
    .ThisType,
    .LiteralTypeNode(.StringLiteral("\"a\"")),
    .ImportedType("./module", ["Other"], [.NamedType(["number"], [])]),
    .TemplateType(model.TemplateText(raw: r"`a${", cooked: "a"), [model.TemplateSpan(.NamedType(["string"], []), model.TemplateText(raw: r"}b`", cooked: "b"))]),
  ]),
)

pure decode_text(text: Str) -> List[environment_codec.TemplateFile]? {
  guard let document = json.decode(text) else { return null }
  guard let items = document.require(List[Any]) else { return null }
  environment_codec.decode_files(items)
}

pure named_template(file: environment_codec.TemplateFile, name: Str) -> model.InterfaceTemplate? {
  for item in file.interfaces {
    return item.template when item.name == name
  }
  null
}

pure named_alias(file: environment_codec.TemplateFile, name: Str) -> model.AliasDeclaration? {
  for item in file.aliases {
    return item.alias when item.name == name
  }
  null
}

pure named_value(file: environment_codec.TemplateFile, name: Str) -> model.SignatureType? {
  for item in file.values {
    return item.value when item.name == name
  }
  null
}

let files = [environment_codec.TemplateFile(name: "lib.a.d.ts", interfaces: [environment_codec.NamedTemplate("Box", template)], aliases: [environment_codec.NamedAlias("Alias", alias)], values: [environment_codec.NamedValue("JSON", .NamedType(["JSON"], []))])]
let value = environment_codec.encode_files(files)
let text = json.encode(value)?
if let back = decode_text(text) {
  assert back.len() == 1 and back[0].name == "lib.a.d.ts"
  assert back[0] == files[0], "every type and member variant round-trips through the codec"
  if let rebuilt = named_template(back[0], "Box") {
    assert rebuilt.members.len() == template.members.len() and rebuilt == template
  } else {
    assert false, "the template decodes under its name"
  }
  if let rebuilt = named_alias(back[0], "Alias") {
    assert rebuilt == alias
  } else {
    assert false, "the alias decodes under its name"
  }
  assert named_value(back[0], "JSON") == .NamedType(["JSON"], []) and named_value(back[0], "Missing") == null
} else {
  assert false, "the encoded declarations decode"
}

for broken in [
  text.replace("\"k\":\"N\"", with: "\"k\":\"?\""),
  text.replace("\"k\":\"M\"", with: "\"k\":\"?\""),
  text.replace("\"k\":\"N\",\"p\":[\"number\"]", with: "\"k\":\"N\",\"p\":7"),
  text.replace("\"n\":\"required\"", with: "\"x\":\"required\""),
  text.replace("\"k\":\"s\",\"v\":", with: "\"k\":\"x\",\"v\":"),
  text.replace("\"k\":\"Z\",\"n\":\"value\"", with: "\"k\":\"Z\""),
] {
  assert broken != text, "the corrupt fixture differs from the encoded text"
  guard let document = json.decode(broken) else { assert false, "the broken fixture stays JSON"; continue }
  guard let decoded = document.require(List[Any]) else { assert false, "the broken fixture stays a JSON list"; continue }
  assert environment_codec.decode_files(decoded) == null, "a malformed declaration node is rejected"
}
assert environment_codec.decode_files([])?.len() == 0
let empty_template = model.InterfaceTemplate(exported: true, parameters: [], bases: [], members: [])
let plain_alias = model.AliasDeclaration(false, [], number_type)
let minimal = [environment_codec.TemplateFile(name: "lib.b.d.ts", interfaces: [environment_codec.NamedTemplate("Empty", empty_template)], aliases: [environment_codec.NamedAlias("Plain", plain_alias)], values: [])]
let minimal_value = environment_codec.encode_files(minimal)
let minimal_text = json.encode(minimal_value)?
if let back = decode_text(minimal_text) {
  assert back == minimal, "empty templates and plain aliases round-trip"
  assert named_template(back[0], "Empty") == empty_template and named_alias(back[0], "Plain") == plain_alias
} else {
  assert false, "minimal declarations decode"
}
let declared_only = environment_codec.files([model.Source(id: model.FileId(0), name: "empty.d.ts", text: "declare function onlyFn(): void;\n")])
assert declared_only.len() == 1 and declared_only[0].values.len() == 1 and declared_only[0].interfaces.is_empty() and declared_only[0].aliases.is_empty(), "a declared function indexes as one global value"
assert declared_only[0].values[0].value is .FunctionType(_, _, _), "a declared function value is a function type"
let generic_file = environment_codec.files([model.Source(id: model.FileId(0), name: "lib.g.d.ts", text: generic_text)])
assert generic_file.len() == 1 and generic_file[0].interfaces.len() == 3 and generic_file[0].aliases.len() == 1 and generic_file[0].values.len() == 1
if let array = named_template(generic_file[0], "Array") {
  assert array.parameters.len() == 1 and array.parameters[0].name == "T" and array.members.len() == 2, "a GenericInterface normalizes to a parameterized template"
} else {
  assert false, "the generic Array interface is modeled"
}
if let declared = named_template(generic_file[0], "Box") {
  assert declared.parameters.len() == 1 and declared.parameters[0].name == "T"
} else {
  assert false, "the constrained generic interface is modeled"
}
let generic_text_encoded = json.encode(environment_codec.encode_files(generic_file))?
if let generic_back = decode_text(generic_text_encoded) {
  assert generic_back == generic_file, "generic interfaces and global value declarations round-trip"
} else {
  assert false, "the generic declarations decode"
}
assert object_type == .NamedType(["object"], []) and number_type == .NamedType(["number"], []) and string_type == .NamedType(["string"], [])

print "environment codec tests passed"
