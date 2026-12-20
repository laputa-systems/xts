use src.core.model
use src.parser.parser

const source = "export function identity<T>(x: T): T { return x; }\nimport { identity } from \"./lib\";\nconst result: number = identity(42);\nprint(result);\ndeclare function print(x: number): void;"

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text:))
}

let parsed = parse(source)
assert parsed.diagnostics.is_empty()
assert parsed.statements.len() == 5
assert parsed.statements[0] == model.Statement(
  kind: .Identity,
  span: model.Span(start: 0, end: 50),
  name: "identity",
  annotation: "T",
  value: "x",
  specifier: "",
)
assert parsed.statements[1].name == "identity" and parsed.statements[1].specifier == "./lib"
assert parsed.statements[2].name == "result" and parsed.statements[2].annotation == "number" and parsed.statements[2].value == "42" and parsed.statements[2].specifier == "identity"
assert parsed.statements[3].kind == .Print and parsed.statements[3].name == "result"
assert parsed.statements[4].kind == .Declare and parsed.statements[4].value == "x" and parsed.statements[4].annotation == "number"
let renamed = parse("export function copy<U>(item: U): U { return item; }\nconst answer: string = copy(\"é\");")
assert renamed.diagnostics.is_empty() and renamed.statements[0].name == "copy" and renamed.statements[1].value == "\"é\""
assert renamed.statements[1].span.end == renamed.source.text.byte_len()

for invalid in [
  "export function f<T>(x: U): T { return x; }",
  "export function f<T>(x: T): T { return y; }",
  "export function f<T>(x: T): T { return\nx; }",
  "const x: number = f(1); broken",
  "import { x } from \"x';",
  "const const: number = f(1);",
  "const x: return = f(1);",
  "const\u{85}x: number = f(1);",
] {
  let result = parse(invalid)
  assert ! result.diagnostics.is_empty() and result.statements == [], invalid
}

var many = ""

for _ in range(100) { many += "print(value);\n" }

let scaled = parse(many)
assert scaled.diagnostics.is_empty() and scaled.statements.len() == 100
print "parser tests passed"
