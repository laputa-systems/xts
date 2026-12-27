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
  Printed(source: "export {};\ndeclare global { const enum F { A, B } }\n", code: "export {};"),
  Printed(source: "import s from \"./a.css\" with { type: \"css\" };\nexport const x = s;\n", code: "import s from \"./a.css\" with { type: \"css\" };\nexport const x = s;"),
  Printed(source: "import s from \"./a.jsx\";\nexport const x = s;\n", code: "import s from \"./a.jsx\";\nexport const x = s;"),
  Printed(source: "import s from \"./a.TS\";\nexport const x = s;\n", code: "import s from \"./a.TS\";\nexport const x = s;"),
  Printed(source: "import s from \"./a.b.c\";\nexport const x = s;\n", code: "import s from \"./a.b.c\";\nexport const x = s;"),
  Printed(source: "import s from \"./data\" with { type: \"json\" };\nexport const x = s;\n", code: "import s from \"./data\" with { type: \"json\" };\nexport const x = s;"),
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
  Printed(source: "export declare var x: number;\nexport var x = 1;\n", code: "export var x = 1;"),
  Printed(source: "export var x = 1;\nexport var x = 2;\n", code: "export var x = 1;\nexport var x = 2;"),
  Printed(source: "declare const x: number;\nexport const x = 1;\n", code: "export const x = 1;"),
  Printed(source: "declare var x: number;\nlet x = 1;\nexport { x };\n", code: "let x = 1;\nexport { x };"),
  Printed(source: "declare var x: number;\ndeclare let x: number;\nexport {};\n", code: "export {};"),
  Printed(source: "declare let x: number;\nlet x = 1;\nexport { x };\n", code: "let x = 1;\nexport { x };"),
  Printed(source: "declare let x: number;\nexport let x = 1;\n", code: "export let x = 1;"),
  Printed(source: "export declare let x: number;\nexport let x = 1;\n", code: "export let x = 1;"),
  Printed(source: "declare let x: number;\nfunction x() {}\nexport {};\n", code: "function x() { }\nexport {};"),
  Printed(source: "declare let x: number;\ndeclare let x: number;\nexport {};\n", code: "export {};"),
  Printed(source: "declare const x: number;\nconst x = 1;\nexport {};\n", code: "const x = 1;\nexport {};"),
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
  Printed(source: "import data from \"./a.json\" with { \"type\": \"json\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { \"type\": \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: \"json\", other: \"x\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\", other: \"x\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: \"json\", };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with {};\nexport const x = data;\n", code: "import data from \"./a.json\" with {};\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: 'json' };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: 'json' };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: \"json\", type: \"json\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\", type: \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: /* c */ \"json\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: /* a */ \"json\", other: /* b */ \"x\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\", other: \"x\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { default: \"json\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { default: \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\"\nwith { type: \"json\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with\n{ type: \"json\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: \"json\" }\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\" };\nexport const x = data;"),
  Printed(source: "import data, { a } from \"./a.json\" with { type: \"json\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: \"json\" };\nexport {};\n", code: "export {};"),
  Printed(source: "import { x } from \"./a.js\";\ndeclare let x: number;\nexport {};\n", code: "export {};"),
  Printed(source: "import { type a } from \"./a.js\" with { type: \"json\" };\nexport {};\n", code: "export {};"),
  Printed(source: "import type T from \"./a.js\" with { \"resolution-mode\": \"import\" };\nexport {};\n", code: "export {};"),
  Printed(source: "import * as e from \"./a.mts\";\nexport const x = e;\n", code: "import * as e from \"./a.mts\";\nexport const x = e;"),
  Printed(source: "import * as e from \"./a.cjs\";\nexport const x = e;\n", code: "import * as e from \"./a.cjs\";\nexport const x = e;"),
  Printed(source: "import * as e from \"./a.tsx\";\nexport const x = e;\n", code: "import * as e from \"./a.tsx\";\nexport const x = e;"),
  Printed(source: "import { a } from \"./a.ts\";\nexport const x = a;\n", code: "import { a } from \"./a.ts\";\nexport const x = a;"),
  Printed(source: "export {};\ndeclare global { type T = number; interface J<A> {} interface I<A> extends J<A> { a: A } function g<T>(x: T): T; }\n", code: "export {};"),
] {
  assert emitted(row.source) == row.code, row.source
  assert parse(row.source).diagnostics.is_empty(), row.source
}

## A named re-export keeps its attribute clause only in a project that proves what it names, so a single file refuses it.
for source in ["export { a } from \"./a.css\" with { type: \"css\" };\n", "export { a } from \"./a.mts\";\n", "export { a } from \"./a.js\" with { type: \"json\" };\n", "export { default as d } from \"./a.json\" with { type: \"json\" };\n"] {
  assert parse(source).diagnostics.is_empty(), source
  assert emitted(source) == "emit error", source
}

## An import attribute list or a `declare global` body that tsc rejects with a syntax error reports the same code at the same offset.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "import data from \"./a.json\" with { type };\nexport const x = data;\n", code: "TS1005", column: 41),
  Rejection(source: "import data from \"./a.json\" with { type: \"json\" x };\nexport const x = data;\n", code: "TS1005", column: 49),
  Rejection(source: "import data from \"./a.json\" with type: \"json\";\nexport const x = data;\n", code: "TS1005", column: 34),
  Rejection(source: "import data from \"./a.json\" with { type: \"json\"\nexport const x = data;\n", code: "TS1005", column: 49),
  Rejection(source: "import data from \"./a.json\" assert { type: \"json\" };\nexport const x = data;\n", code: "TS2880", column: 29),
  Rejection(source: "import data from \"./a.json\" with { [a]: \"json\" };\nexport const x = data;\n", code: "TS1478", column: 36),
  Rejection(source: "import data from \"./a.json\" with { 1: \"json\" };\nexport const x = data;\n", code: "TS1478", column: 36),
  Rejection(source: "import data from \"./a.json\" with { , };\nexport const x = data;\n", code: "TS1478", column: 36),
  Rejection(source: "import data from \"./a.json\" with { type: \"json\",, };\nexport const x = data;\n", code: "TS1478", column: 49),
  Rejection(source: "import data from \"./a.json\" with {", code: "TS1005", column: 35),
  Rejection(source: "import data from \"./a.json\" with {\n", code: "TS1005", column: 36),
  Rejection(source: "declare global { var a: number var b: string }\nexport {};\n", code: "TS1005", column: 32),
  Rejection(source: "declare global { var a number; }\nexport {};\n", code: "TS1005", column: 24),
  Rejection(source: "declare global { var a: ; }\nexport {};\n", code: "TS1110", column: 25),
  Rejection(source: "declare global { function f(; }\nexport {};\n", code: "TS1138", column: 29),
  Rejection(source: "declare global { type T = ; }\nexport {};\n", code: "TS1110", column: 27),
  Rejection(source: "declare global { var a: number;\nexport {};\n", code: "TS1005", column: 44),
  Rejection(source: "export default declare const x: number;\n", code: "TS1005", column: 24),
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
  Grammar(source: "declare export const x: number;\n", code: "TS1029", column: 9),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert failure.category == .Semantic, row.source
  assert emitted(row.source) == "emit error", row.source
}

## Forms this slice cannot decide stay Unsupported: `assert` clauses, attribute values that are not plain strings, attribute lists that span lines or hold a comment (tsc keeps their layout and comments), and a redeclaration of an erased name that mixes exported and local variables.
for source in [
  "import d from \"./a.json\" with {\n  type: \"json\",\n};\nexport const x = d;\n",
  "import d from \"./a.json\" with { type: \"json\",\nb: \"c\" };\nexport const x = d;\n",
  "import d from \"./a.json\" with { type:\n\"json\" };\nexport const x = d;\n",
  "import d from \"./a.json\" with { type: \"json\"\n};\nexport const x = d;\n",
  "import d from \"./a.json\" with { type: \"json\" /* c */ };\nexport const x = d;\n",
  "import d from \"./a.json\" with { type: \"json\" // c\n};\nexport const x = d;\n",
  "import data from \"./a.json\" with { type: };\nexport const x = data;\n",
  "export declare var x: number;\nvar x = 1;\nexport {};\n",
  "declare var x: number;\nexport var x = 1;\n",
] {
  assert first_error(source).category == .Unsupported, source
  assert emitted(source) == "emit error", source
}

## A declare that is followed by a line break is an identifier, so the global block after it reports the augmentation position.
let split_declare = first_error("declare\nglobal { var a: number; }\nexport {};\n")
assert split_declare.code == "TS2669" and split_declare.span.start == 8, split_declare.message

## An import attribute value that is not a plain string literal is printed as written and reports TS2858 at its start.
for row in [
  Printed(source: "import data from \"./a.json\" with { type: json };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: json };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: 1 };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: 1 };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: \"json\" + \"\" };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: \"json\" + \"\" };\nexport const x = data;"),
  Printed(source: "import data from \"./a.json\" with { type: `json` };\nexport const x = data;\n", code: "import data from \"./a.json\" with { type: `json` };\nexport const x = data;"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "ambient.mts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS2858", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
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
  "declare module \"x\" { export var a: number; }\nexport const y = 1;",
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

## A readonly property initializer in a declare class without a type annotation is accepted, and one with an annotation reports TS1039.
let readonly_ambient = parser.parse(model.Source(id: model.FileId(0), name: "ambient.d.ts", text: "declare class C {\n  static readonly r1 = E.A;\n}\n"), checking: true)
assert readonly_ambient.diagnostics.is_empty() and readonly_ambient.checks.is_empty(), "readonly ambient initializer"
let readonly_typed = parser.parse(model.Source(id: model.FileId(0), name: "ambient.ts", text: "declare class C { static readonly r: number = 1; }\n"), checking: true)
assert readonly_typed.diagnostics.is_empty() and readonly_typed.checks.len() == 1 and readonly_typed.checks[0].code == "TS1039", "typed readonly ambient initializer"

## An export assignment in a declaration file takes any expression without a parser diagnostic.
let export_expr = parser.parse(model.Source(id: model.FileId(0), name: "ambient.d.ts", text: "export = 2 + 2;\nexport as namespace Foo2;\n"), checking: true)
assert export_expr.diagnostics.is_empty(), "ambient export assignment expression"
let export_name = parser.parse(model.Source(id: model.FileId(0), name: "ambient.d.ts", text: "export = a.b;\n"), checking: true)
assert export_name.diagnostics.is_empty() and export_name.statements[0].name == "a.b", "ambient export assignment name"

print "ambient tests passed"
