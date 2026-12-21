use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.program

const roots = """{"compilerOptions":{"noLib":true},"files":["globals.d.ts","main.ts"]}"""

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "ambient.ts", text:))
}

pure emitted(text: Str) -> Str {
  let result = printer.emit(parse(text), false)
  if let Ok(output) = result { output.code } else { "emit error" }
}

pure first_error(text: Str) -> model.Diagnostic {
  let found = parse(text).diagnostics
  let none = model.Diagnostic(category: .Internal, code: "none", message: "", file: model.FileId(0), span: model.Span(start: -1, end: -1))
  return none when found.is_empty()
  found[0]
}

## `declare let`, `declare var` and `export declare` variables, `declare global` blocks and import attributes are erased or kept as tsc does. An import or re-export keeps its `with { ... }` clause as written, with its trailing comma dropped, and a relative specifier that already names a `.ts`, `.json` or `.js` file is kept verbatim.
type Printed = {source: Str, code: Str}
for row in [
  Printed(source: "declare let x: number;\nexport {};\n", code: "export {};"),
  Printed(source: "declare const x: Foo[];\nexport {};\n", code: "export {};"),
  Printed(source: "declare const x: unique symbol;\nexport {};\n", code: "export {};"),
  Printed(source: "export declare const x: unique symbol;\n", code: "export {};"),
  Printed(source: "declare global { const s: unique symbol; }\nexport {};\n", code: "export {};"),
  Printed(source: "import s from \"./a.css\" with { type: \"css\" };\nexport const x = s;\n", code: "import s from \"./a.css\" with { type: \"css\" };\nexport const x = s;"),
  Printed(source: "import s from \"./a.jsx\";\nexport const x = s;\n", code: "import s from \"./a.jsx\";\nexport const x = s;"),
  Printed(source: "import s from \"./a.TS\";\nexport const x = s;\n", code: "import s from \"./a.TS\";\nexport const x = s;"),
  Printed(source: "import s from \"./a.b.c\";\nexport const x = s;\n", code: "import s from \"./a.b.c\";\nexport const x = s;"),
  Printed(source: "import s from \"./data\" with { type: \"json\" };\nexport const x = s;\n", code: "import s from \"./data\" with { type: \"json\" };\nexport const x = s;"),
  Printed(source: "export { a } from \"./a.css\" with { type: \"css\" };\n", code: "export { a } from \"./a.css\" with { type: \"css\" };"),
  Printed(source: "import s from \"./lib\";\nexport const x = s;\n", code: "import s from \"./lib.js\";\nexport const x = s;"),
  Printed(source: "declare const x: Foo<number>;\nexport {};\n", code: "export {};"),
  Printed(source: "declare var x: number;\nexport {};\n", code: "export {};"),
  Printed(source: "declare const x: Map<string, number[]>;\nexport {};\n", code: "export {};"),
  Printed(source: "declare let x: { a: number; b?: string }[];\nexport {};\n", code: "export {};"),
  Printed(source: "declare var x: (a: number) => void;\nexport {};\n", code: "export {};"),
  Printed(source: "declare let x: number | string | undefined;\nexport {};\n", code: "export {};"),
  Printed(source: "declare let x: number\nexport const y = 1;\n", code: "export const y = 1;"),
  Printed(source: "export declare const x: number;\nexport const y = 1;\n", code: "export const y = 1;"),
  Printed(source: "export declare let x: number;\nexport declare var z: boolean;\nexport {};\n", code: "export {};"),
  Printed(source: "export declare var x: Array<string>;\nexport {};\n", code: "export {};"),
  Printed(source: "declare let x: number;\nconst y = x + 1;\nexport { y };\n", code: "const y = x + 1;\nexport { y };"),
  Printed(source: "declare var x: number;\nvar x = 1;\nexport { x };\n", code: "var x = 1;\nexport { x };"),
  Printed(source: "declare var x: number;\ndeclare var x: number;\nexport {};\n", code: "export {};"),
  Printed(source: "declare global { interface Window { foo: string } }\nexport {};\n", code: "export {};"),
  Printed(source: "export {};\ndeclare global { interface Window { foo: string; } }\n", code: "export {};"),
  Printed(source: "export {};\ndeclare global { }\n", code: "export {};"),
  Printed(source: "export {};\ndeclare global { var a: number; let b: string; const c: boolean; function f(x: number): void; }\n", code: "export {};"),
  Printed(source: "export {};\ndeclare global { function f(): void; function f(x: number): void; }\n", code: "export {};"),
  Printed(source: "export {};\ndeclare global { var a: number\nvar b: string }\n", code: "export {};"),
  Printed(source: "export {};\ndeclare global { function f(): void }\n", code: "export {};"),
  Printed(source: "export {};\ndeclare global\n{ var a: number; }\n", code: "export {};"),
  Printed(source: "export {};\ndeclare global { var a: number; }\ndeclare global { var b: number; }\n", code: "export {};"),
  Printed(source: "export {};\ndeclare global { interface Array<T> { first(): T } }\nconst y = 2;\nexport { y };\n", code: "const y = 2;\nexport { y };"),
  Printed(source: "export {};\ndeclare global { var a: number; }\nvar a = 1;\nexport { a };\n", code: "var a = 1;\nexport { a };"),
  Printed(source: "import data from \"./a.json\" with { type: \"json\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\" };\nexport const x = data;"),
  Printed(source: "import * as e from \"./cloudflare.ts\" with { type: \"cf-worker\" };\nexport const x = e;\n", code: "import * as e from \"./cloudflare.ts\" with { type: \"cf-worker\" };\nexport const x = e;"),
  Printed(source: "import { a } from \"./a.js\" with { type: \"json\" };\nexport const x = a;\n", code: "import { a } from \"./a.js\" with { type: \"json\" };\nexport const x = a;"),
  Printed(source: "import \"./a.css\" with { type: \"css\" };\nexport {};\n", code: "import \"./a.css\" with { type: \"css\" };"),
  Printed(source: "export * from \"./a.js\" with { type: \"json\" };\n", code: "export * from \"./a.js\" with { type: \"json\" };"),
  Printed(source: "export * as ns from \"./a.js\" with { type: \"json\" };\n", code: "export * as ns from \"./a.js\" with { type: \"json\" };"),
  Printed(source: "export { a } from \"./a.js\" with { type: \"json\" };\n", code: "export { a } from \"./a.js\" with { type: \"json\" };"),
  Printed(source: "export { default as d } from \"./a.json\" with { type: \"json\" };\n", code: "export { default as d } from \"./a.json\" with { type: \"json\" };"),
  Printed(source: "import data from \"./a.json\" with { \"type\": \"json\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { \"type\": \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: \"json\", other: \"x\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\", other: \"x\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: \"json\", };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with {};\nexport const x = data;\n", code: "import data from \"./a.json\" with {};\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: 'json' };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: 'json' };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: \"json\", type: \"json\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\", type: \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { default: \"json\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { default: \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\"\nwith { type: \"json\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with\n{ type: \"json\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: \"json\" }\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\" };\nexport const x = data;"),
  Printed(source: "import data, { a } from \"./a.json\" with { type: \"json\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: \"json\" };\nexport {};\n", code: "export {};"),
  Printed(source: "import { type a } from \"./a.js\" with { type: \"json\" };\nexport {};\n", code: "export {};"),
  Printed(source: "import type T from \"./a.js\" with { \"resolution-mode\": \"import\" };\nexport {};\n", code: "export {};"),
  Printed(source: "import * as e from \"./a.mts\";\nexport const x = e;\n", code: "import * as e from \"./a.mts\";\nexport const x = e;"),
  Printed(source: "import * as e from \"./a.cjs\";\nexport const x = e;\n", code: "import * as e from \"./a.cjs\";\nexport const x = e;"),
  Printed(source: "import * as e from \"./a.tsx\";\nexport const x = e;\n", code: "import * as e from \"./a.tsx\";\nexport const x = e;"),
  Printed(source: "import { a } from \"./a.ts\";\nexport const x = a;\n", code: "import { a } from \"./a.ts\";\nexport const x = a;"),
  Printed(source: "export { a } from \"./a.mts\";\n", code: "export { a } from \"./a.mts\";"),
  Printed(source: "export {};\ndeclare global { type T = number; interface J<A> {} interface I<A> extends J<A> { a: A } function g<T>(x: T): T; }\n", code: "export {};"),
] {
  assert emitted(row.source) == row.code, row.source
  assert parse(row.source).diagnostics.is_empty(), row.source
}

## An import attribute list or a `declare global` body that tsc rejects with a syntax error reports the same code at the same offset.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "import data from \"./a.json\" with { type };\nexport const x = data;\n", code: "TS1005", column: 41),
  Rejection(source: "import data from \"./a.json\" with { type: \"json\" x };\nexport const x = data;\n", code: "TS1005", column: 49),
  Rejection(source: "import data from \"./a.json\" with type: \"json\";\nexport const x = data;\n", code: "TS1005", column: 34),
  Rejection(source: "import data from \"./a.json\" with { type: \"json\"\nexport const x = data;\n", code: "TS1005", column: 49),
  Rejection(source: "import data from \"./a.json\" with { [a]: \"json\" };\nexport const x = data;\n", code: "TS1478", column: 36),
  Rejection(source: "import data from \"./a.json\" with { 1: \"json\" };\nexport const x = data;\n", code: "TS1478", column: 36),
  Rejection(source: "import data from \"./a.json\" with { , };\nexport const x = data;\n", code: "TS1478", column: 36),
  Rejection(source: "import data from \"./a.json\" with { type: \"json\",, };\nexport const x = data;\n", code: "TS1478", column: 49),
  Rejection(source: "declare global { var a: number var b: string }\nexport {};\n", code: "TS1005", column: 32),
  Rejection(source: "declare global { var a number; }\nexport {};\n", code: "TS1005", column: 24),
  Rejection(source: "declare global { var a: ; }\nexport {};\n", code: "TS1110", column: 25),
  Rejection(source: "declare global { function f(; }\nexport {};\n", code: "TS1138", column: 29),
  Rejection(source: "declare global { type T = ; }\nexport {};\n", code: "TS1110", column: 27),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert failure.category == .Syntax, row.source
  assert emitted(row.source) == "emit error", row.source
}

## A variable that is not `const` cannot have a `unique symbol` type; the report is a checker grammar error at the name.
type Grammar = {source: Str, code: Str, column: Int}
for row in [
  Grammar(source: "declare let x: unique symbol;\nexport {};\n", code: "TS1332", column: 13),
  Grammar(source: "declare var x: unique symbol;\nexport {};\n", code: "TS1332", column: 13),
  Grammar(source: "export declare let x: unique symbol;\n", code: "TS1332", column: 20),
  Grammar(source: "declare global { let s: unique symbol; }\nexport {};\n", code: "TS1332", column: 22),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert failure.category == .Semantic, row.source
  assert emitted(row.source) == "emit error", row.source
}

## Forms this slice cannot decide stay Unsupported: untyped, destructured and multiple declarators, initializers, `assert` clauses, attribute values that are not plain strings, attribute lists that span lines or hold a comment (tsc keeps their layout and comments), dynamic `import()`, and every redeclaration of an erased name.
for source in [
  "import d from \"./a.json\" with {\n  type: \"json\",\n};\nexport const x = d;\n",
  "import d from \"./a.json\" with { type: \"json\",\nb: \"c\" };\nexport const x = d;\n",
  "import d from \"./a.json\" with { type:\n\"json\" };\nexport const x = d;\n",
  "import d from \"./a.json\" with { type: \"json\"\n};\nexport const x = d;\n",
  "import d from \"./a.json\" with { type: \"json\" /* c */ };\nexport const x = d;\n",
  "import d from \"./a.json\" with { type: \"json\" // c\n};\nexport const x = d;\n",
  "import data from \"./a.json\" with { type: };\nexport const x = data;\n",
  "import data from \"./a.json\" with { type: json };\nexport const x = data;\n",
  "import data from \"./a.json\" assert { type: \"json\" };\nexport const x = data;\n",
  "import data from \"./a.json\" with { type: 1 };\nexport const x = data;\n",
  "import data from \"./a.json\" with { type: \"json\" + \"\" };\nexport const x = data;\n",
  "import data from \"./a.json\" with { type: `json` };\nexport const x = data;\n",
  "import(\"./a.json\", { with: { type: \"json\" } });\nexport {};\n",
  "declare global { interface }\nexport {};\n",
  "declare global { var a: number;\nexport {};\n",
  "declare const x: number = 1;\nexport {};\n",
  "declare let x: number = 1;\nexport {};\n",
  "declare function f() {}\nexport {};\n",
  "function f() { declare const x: number; }\nexport {};\n",
  "function f() { declare global { } }\nexport {};\n",
  "declare export const x: number;\n",
  "export default declare const x: number;\n",
  "declare using x: number;\nexport {};\n",
  "declare global { global { } }\nexport {};\n",
  "declare global { class C {} }\nexport {};\n",
  "declare global { namespace N {} }\nexport {};\n",
  "declare global { export const a: number; }\nexport {};\n",
  "declare global { declare var a: number; }\nexport {};\n",
  "declare global { let x: number, y: string; }\nexport {};\n",
  "declare global { interface I { a: number } export {} }\nexport {};\n",
  "declare\nglobal { var a: number; }\nexport {};\n",
  "declare let x;\nexport {};\n",
  "declare var a, b;\nexport {};\n",
  "declare let x: number, y: string;\nexport {};\n",
  "declare const [a]: number[];\nexport {};\n",
  "declare const x = 1;\nexport {};\n",
  "declare global { var a: number; };\nexport {};\n",
  "declare let x: number;\nlet x = 1;\nexport { x };\n",
  "declare let x: number;\nexport let x = 1;\n",
  "declare const x: number;\nexport const x = 1;\n",
  "export declare let x: number;\nexport let x = 1;\n",
  "declare let x: number;\nfunction x() {}\nexport {};\n",
  "declare var x: number;\nlet x = 1;\nexport { x };\n",
  "export declare var x: number;\nvar x = 1;\nexport {};\n",
  "declare var x: number;\nexport var x = 1;\n",
  "declare var x: number;\ndeclare let x: number;\nexport {};\n",
  "declare let x: number;\ndeclare let x: number;\nexport {};\n",
  "declare const x: number;\nconst x = 1;\nexport {};\n",
  "export declare var x: number;\nexport var x = 1;\n",
  "export var x = 1;\nexport var x = 2;\n",
  "import { x } from \"./a.js\";\ndeclare let x: number;\nexport {};\n",
  "declare let x: number;\nx;\n",
] {
  assert first_error(source).category == .Unsupported, source
  assert emitted(source) == "emit error", source
}

## A global augmentation in a script, and an erased variable that is exported or defaulted, parse but cannot be emitted.
for source in [
  "declare let x: number;\nexport default x;\n",
  "declare let x: number;\nexport { x };\n",
  "declare global { var a: number; }\n",
  "declare global { interface I { a: number } }\n",
] {
  assert parse(source).diagnostics.is_empty(), source
  assert emitted(source) == "emit error", source
}

## The attribute clause is kept on the statement, spelled as it will be printed.
let attributed = parse("import data from \"./a.json\" with { 'type': \"json\", };\nexport const x = data;\n")
assert attributed.diagnostics.is_empty()
assert attributed.statements[0].attributes == " with { 'type': \"json\" }"
assert parse("import \"./a.js\" with {};\nexport {};\n").statements[0].attributes == " with {" + "}"
assert parse("import \"./a.js\";\nexport {};\n").statements[0].attributes == ""

## Checking, linking and bundling decide none of them: each reports Unsupported for a module that erases a declaration.
let config = p"tests/project/tsconfig.json".read_text()?
for text in [
  "declare let x: number;\nexport const y = 1;",
  "declare global { var a: number; }\nexport const y = 1;",
] {
  for operation in [program.Check, program.CheckedEmit, program.CheckedBundle] {
    let result = program.compile({"main.ts": text, "tsconfig.json": config, "ambient.d.ts": ""}, operation)
    assert result.artifacts.is_empty() and result.bundle == "", text
    assert result.diagnostics[0].category == .Unsupported, text
  }
}

## Import attributes are not linked: bundling, as well as checking, reports Unsupported for any import or re-export that has them, where the same module without them bundles.
pure linked(text: Str, globals: Str, operation: program.Operation) -> program.ResultSet {
  program.compile({
    "main.ts": text, "values.ts": "export const count: number = 42;", "tsconfig.json": roots, "globals.d.ts": globals, "ambient.d.ts": "",
  }, operation)
}
let globals_text = p"tests/globals.d.ts".read_text()?
for text in [
  "import { count as n } from './values'; const total: number = n;",
  "import './values';",
] {
  assert linked(text, globals_text, .Bundle).bundle != "", text
}
for text in [
  "import { count as n } from './values' with { type: 'json' }; const total: number = n;",
  "export { count } from './values' with { type: 'json' };",
  "export * from './values' with { type: 'json' };",
  "import './values' with { type: 'json' };",
] {
  for operation in [program.Check, program.CheckedEmit, program.Bundle, program.CheckedBundle] {
    let result = linked(text, globals_text, operation)
    assert result.artifacts.is_empty() and result.bundle == "", text
    assert result.diagnostics[0].category == .Unsupported and result.diagnostics[0].message == "Import attributes are not linked", text
  }
  assert !linked(text, globals_text, .Emit).artifacts.is_empty(), text
}

print "ambient tests passed"
