use src.build.modules
use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.program

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "toplevel.ts", text:))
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

pure general(parsed: model.Parsed) -> Bool {
  parsed.diagnostics.is_empty() and !parsed.statements.is_empty() and parsed.statements[0].kind is .ModuleStatement(_, _)
}

## Emit matches Microsoft 7.1.2 for module-level statements: types are erased and the statement text is kept.
type Row = {source: Str, code: Str}
for row in [
  Row(source: "function f() { return 1; }\nexport { f };", code: "function f() { return 1; }\nexport { f };"),
  Row(source: "function f(a: number, b = 2, ...c: number[]): number { return a; }\nexport { f };", code: "function f(a, b = 2, ...c) { return a; }\nexport { f };"),
  Row(source: "function f<T>(a: T): T { return a; }\nexport { f };", code: "function f(a) { return a; }\nexport { f };"),
  Row(source: "const MAX = 5;\nfunction f() { return MAX; }\nexport { f };", code: "const MAX = 5;\nfunction f() { return MAX; }\nexport { f };"),
  Row(source: "let a;\nlet b: number;\nvar c = [1, 2];\nexport { c };", code: "let a;\nlet b;\nvar c = [1, 2];\nexport { c };"),
  Row(source: "const o = { a: 1, b: 2 };\nconst { a, b } = o;\nconst [x, y] = [1, 2];\nexport {};", code: "const o = { a: 1, b: 2 };\nconst { a, b } = o;\nconst [x, y] = [1, 2];\nexport {};"),
  Row(source: "const g = () => 1;\nconst h = (a: number) => a;\nexport { g, h };", code: "const g = () => 1;\nconst h = (a) => a;\nexport { g, h };"),
  Row(source: "const s = new Set(['a']);\nexport { s };", code: "const s = new Set(['a']);\nexport { s };"),
  Row(source: "export const a = { b: 1 };\nexport let x = [];\nexport var v = 1;", code: "export const a = { b: 1 };\nexport let x = [];\nexport var v = 1;"),
  Row(source: "export const { a } = { a: 1 }, b = 2;", code: "export const { a } = { a: 1 }, b = 2;"),
  Row(source: "const a = 1, b = 2, c = 3;\nexport { a, b as c, c as default };", code: "const a = 1, b = 2, c = 3;\nexport { a, b as c, c as default };"),
  Row(source: "const a = 1;\nexport default a;", code: "const a = 1;\nexport default a;"),
  Row(source: "function f() { return 1; }\nexport default f();", code: "function f() { return 1; }\nexport default f();"),
  Row(source: "export default { a: 1 };", code: "export default { a: 1 };"),
  Row(source: "export default 1 + 2", code: "export default 1 + 2;"),
  Row(source: "const x = 1;\nexport {};", code: "const x = 1;\nexport {};"),
  Row(source: "type T = 1;\nexport {};", code: "export {};"),
  Row(source: "var a = 1;\nvar a = 2;\nexport { a };", code: "var a = 1;\nvar a = 2;\nexport { a };"),
  Row(source: "function f() {}\nfunction f() {}\nexport {};", code: "function f() { }\nfunction f() { }\nexport {};"),
  Row(source: "function f() {}\nexport function f() {}", code: "function f() { }\nexport function f() { }"),
  Row(source: "export const a = 1;\nfunction f() {}\nfunction f() {}", code: "export const a = 1;\nfunction f() { }\nfunction f() { }"),
  Row(source: "var a = [1];\nexport const a = 1;", code: "var a = [1];\nexport const a = 1;"),
  Row(source: "export let a = 1;\nvar a = 1;", code: "export let a = 1;\nvar a = 1;"),
  Row(source: "let a = 1;\nlet a = 2;\nexport {};", code: "let a = 1;\nlet a = 2;\nexport {};"),
  Row(source: "let a = [1];\nexport const a = 1;", code: "let a = [1];\nexport const a = 1;"),
  Row(source: "export const a = 1;\nlet a = [1];", code: "export const a = 1;\nlet a = [1];"),
  Row(source: "export const a = 1;\nfunction a() {}", code: "export const a = 1;\nfunction a() { }"),
  Row(source: "function f() {}\nexport const f = 1;", code: "function f() { }\nexport const f = 1;"),
  Row(source: "throw new Error('x');\nexport {};", code: "throw new Error('x');\nexport {};"),
  Row(source: "declare const o: any;\nif (o) { o.f(); }\nfor (const k of o) { k(); }\nexport {};", code: "if (o) { o.f(); }\nfor (const k of o) { k(); }\nexport {};"),
  Row(source: "declare function f(): void;\ndeclare const o: any;\nf();\no.b = 1;\nvoid f();\n'use strict';\no.c++;\nexport {};", code: "f();\no.b = 1;\nvoid f();\n'use strict';\no.c++;\nexport {};"),
  Row(source: "import a from './x';\nconsole.log(a);", code: "import a from './x.js';\nconsole.log(a);"),
  Row(source: "import a, { b } from './x';\nconsole.log(a, b);", code: "import a, { b } from './x.js';\nconsole.log(a, b);"),
  Row(source: "import * as ns from './x';\nconsole.log(ns);", code: "import * as ns from './x.js';\nconsole.log(ns);"),
  Row(source: "import a, * as ns from './x';\nconsole.log(a, ns);", code: "import a, * as ns from './x.js';\nconsole.log(a, ns);"),
  Row(source: "import a from './x'\nexport const b = a.f()", code: "import a from './x.js';\nexport const b = a.f();"),
  Row(source: "import a from './x';\nexport const b = 1;", code: "export const b = 1;"),
  Row(source: "import { a } from './x';\nconst MAX = a.b;\nfunction f() { return MAX; }\nexport { f };", code: "import { a } from './x.js';\nconst MAX = a.b;\nfunction f() { return MAX; }\nexport { f };"),
  Row(source: "const x = 1;\nlet y = 2\nexport const z = x + y", code: "const x = 1;\nlet y = 2;\nexport const z = x + y;"),
  Row(source: "f()\n(g)()\nexport {};", code: "f()(g)();\nexport {};"),
  Row(source: "f(1)\n[0].x = 1\nexport {};", code: "f(1)[0].x = 1;\nexport {};"),
  Row(source: "f(1)\n(g)\n(x)\nexport {};", code: "f(1)(g)(x);\nexport {};"),
  Row(source: "print(x)\n(foo)()\nexport {};", code: "print(x)(foo)();\nexport {};"),
  Row(source: "f(1);\n(g)();\nexport {};", code: "f(1);\n(g)();\nexport {};"),
  Row(source: "const q = f\n(g)()\nexport {};", code: "const q = f(g)();\nexport {};"),
  Row(source: "export const id = api.make('id')\n[0].x = 1", code: "export const id = api.make('id')[0].x = 1;"),
  Row(source: "export let t = new Map()\n(foo)()", code: "export let t = new Map()(foo)();"),
  Row(source: "import a from './x';\nfoo();", code: "foo();\nexport {};"),
  Row(source: "import * as ns from './x';\nfoo();", code: "foo();\nexport {};"),
  Row(source: "const a = 1;\nexport type { a };", code: "const a = 1;\nexport {};"),
  Row(source: "const a = 1;\nexport { type a };", code: "const a = 1;\nexport {};"),
  Row(source: "export {};\nconst x = [1];", code: "const x = [1];\nexport {};"),
  Row(source: "export {};\nexport const a = 1;", code: "export const a = 1;"),
  Row(source: "import './a';\nexport {};\nconst x = [1];", code: "import './a';\nconst x = [1];"),
  Row(source: "import type { I } from './x';\nconst I = [1];\nexport {};", code: "const I = [1];\nexport {};"),
  Row(source: "import d from './x';\nlet d = [1];\nexport {};", code: "let d = [1];\nexport {};"),
  Row(source: "import * as d from './x';\nvar d = [1];\nexport {};", code: "var d = [1];\nexport {};"),
  Row(source: "import a from './x';\nimport a from './y';\nexport {};", code: "export {};"),
  Row(source: "import a, * as a from './x';\nexport {};", code: "export {};"),
  Row(source: "import * as n from './x';\nimport * as n from './y';\nexport {};", code: "export {};"),
  Row(source: "import d from './x';\nimport { a as d } from './y';\nexport {};", code: "export {};"),
  Row(source: "const f = (x: number) => { return x; };\nexport { f };", code: "const f = (x) => { return x; };\nexport { f };"),
] {
  assert emitted(row.source) == row.code, row.source
}

## A re-export from another module is emitted only when a project proves what it names, so a single file refuses it.
assert emitted("import * as ns from './x';\nexport { y } from './z';") == "emit error"

let mapped = printer.emit(parse("const a = 1;\nfunction f() { return a; }\n\nexport { f };"), false)?
assert mapped.code == "const a = 1;\nfunction f() { return a; }\nexport { f };"
assert mapped.mappings == "AAAA;AACA;AAEA"

## A module-level statement is never read as a narrower fixture form: those keep their statements.
for source in ["export const id = x('a');", "export const id = x.for(a);", "export const id = x.for(1);", "export let items = new Set<T>(value);"] {
  assert general(parse(source)), source
}
for source in ["export const id = api.make('id');", "export let table = new ns.Map<string, T>();", "export let n = 1;"] {
  assert !general(parse(source)), source
}

## The linker renames a module binding to its bundle symbol and keeps the exported name, and the checker accepts a local export of a declared binding.
type Linked = {source: Str, code: Str}
for row in [
  Linked(source: "function f() { return 1; }\nexport { f };", code: "function m0_0() { return 1; }\nexport { m0_0 as f };\n"),
  Linked(source: "const a = 1;\nexport default a;", code: "const m0_0 = 1;\nconst m0_1 = m0_0;\nexport { m0_1 as default };\n"),
  Linked(source: "export default 1;", code: "const m0_0 = 1;\nexport { m0_0 as default };\n"),
  Linked(source: "const a = 1;\nexport { a };", code: "const m0_0 = 1;\nexport { m0_0 as a };\n"),
  Linked(source: "a.b = 1;\nexport {};", code: "a.b = 1;\n"),
  Linked(source: "export let value = 1.5;\nexport function change(n) { value = n; }", code: "function m0_1(n) { m0_0 = n; }\nlet m0_0 = 1.5;\nexport { m0_0 as value };\nexport { m0_1 as change };\n"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  assert printer.emit(parsed, true) is Err(.Unsupported), row.source
  assert modules.bundle([parsed], {}) == modules.LinkResult(.Linked, row.code), row.source
}
## A default import of a module that exports a default links when the entry reads it, and one whose module is outside the bundle stays Invalid.
let importer = parse("import a from './x';\nconsole.log(a);")
assert modules.bundle([importer], {}) == modules.LinkResult(.Invalid, "")
let supplier = parse("const a = 1;\nexport default a;")
var edges: Map[Str] = {}
edges[modules.edge_key("toplevel.ts", "./x")] = "supplier.ts"
var named_supplier = supplier
named_supplier.source.name = "supplier.ts"
assert modules.bundle([importer, named_supplier], edges) == modules.LinkResult(.Linked, "const m1_0 = 1;\nconst m1_1 = m1_0;\nconsole.log(m1_1);\n")
## A namespace import, an async function and a general write to an undeclared name stay Unsupported, while a general call links as written.
for source in ["import * as ns from './x';\nconsole.log(ns);", "export async function f() { return 1; }", "export function f() { missing = 1; }"] {
  let parsed = parse(source)
  assert parsed.diagnostics.is_empty(), source
  assert printer.emit(parsed, true) is Err(.Unsupported), source
  assert modules.bundle([parsed], {}) == modules.LinkResult(.Unsupported, ""), source
}
assert modules.bundle([parse("print(1.0);")], {}) == modules.LinkResult(.Linked, "print(1.0);\n")
let project: Map[Str] = {"main.ts": "const a = 1;\nexport { a };", "tsconfig.json": p"tests/project/tsconfig.json".read_text()?, "ambient.d.ts": ""}
assert program.compile(project, .Emit).artifacts[0].output.code == "const a = 1;\nexport { a };"
assert program.compile(project, .Check).diagnostics.is_empty()
assert program.compile(project, .CheckedEmit).artifacts[0].output.code == "const a = 1;\nexport { a };"
for operation in [program.Bundle, program.CheckedBundle] {
  let linked = program.compile(project, operation)
  assert linked.diagnostics.is_empty() and linked.artifacts.is_empty() and linked.bundle == "const m0_0 = 1;\nexport { m0_0 as a };\n"
}

## A file with no import or export is a script, which tsc prefixes with "use strict"; unless a "use strict" directive is its first statement.
type Script = {source: Str, code: Str}
for row in [
  Script(source: "const a = 1, b = 2;", code: "\"use strict\";\nconst a = 1, b = 2;"),
  Script(source: "function f() {}", code: "\"use strict\";\nfunction f() { }"),
  Script(source: "a.b = 1;", code: "\"use strict\";\na.b = 1;"),
  Script(source: "'use strict';\nfoo();", code: "'use strict';\nfoo();"),
  Script(source: "declare const o: any;\no.f();", code: "\"use strict\";\no.f();"),
] {
  assert parse(row.source).diagnostics.is_empty(), row.source
  assert emitted(row.source) == row.code, row.source
}

## An export that names a type declared in the same module is erased, as tsc erases it.
for source in [
  "interface I { a: number }\nexport { I };",
  "interface I { a: number }\nexport default I;",
  "type T = { a: number };\nexport { T };",
  "type T = number;\nexport default T;",
] {
  assert parse(source).diagnostics.is_empty(), source
  assert emitted(source) == "export {};", source
}

## A local export of an imported binding keeps the import and the export as written without a project.
assert emitted("import { a } from './x';\nexport { a };") == "import { a } from './x.js';\nexport { a };"
assert emitted("import a from './x';\nexport default a;") == "import a from './x.js';\nexport default a;"

## An import that a procedure body does not read is elided, and one it reads is kept.
assert emitted("import a from './x';\nexport function f() {}") == "export function f() { }"
assert emitted("import { a } from './x';\nexport function f() { a.run(); }") == "import { a } from './x.js';\nexport function f() { a.run(); }"
assert emitted("import { a } from './x';\nexport function f() { for (const b of a) { b.run(); } }") == "import { a } from './x.js';\nexport function f() { for (const b of a) { b.run(); } }"
assert emitted("import { b } from './x';\nexport function f(a: any) { for (const b of a) { b.run(); } }") == "export function f(a) { for (const b of a) { b.run(); } }"

## tsc 7.1.2 reports no diagnostic for a binding named eval or arguments in an import, but a module is strict, so the emitted JavaScript would be a SyntaxError; XTS fails closed.
## These parse but have no emit: a repeated declaration tsc reports (TS2393, TS2451), a bare name, an overload, an empty statement and TypeScript-only forms.
for source in [
  "export default 1;\nexport default 2;",
  "export { default };",
  "export const a = 1\n[1].forEach(f)",
  "export let n = 1\n[n].forEach(f)",
  "var a = 1;\nexport var a = 2;",
  "import type { a } from './x';\nimport a from './y';\nexport {};",
  "import arguments from './x';\nexport {};",
  "import * as arguments from './x';\nexport {};",
  "import eval from './x';\nexport {};",
  "import { a as arguments } from './x';\nexport {};",
  "let = 1;\nexport {};",
  "let;\nexport {};",
  "let.x = 1;\nexport {};",
  "let(1);\nexport {};",
] {
  let failure = first_error(source)
  assert failure.category == .Unsupported or failure.category == .Semantic, source
  assert emitted(source) == "emit error", source
}

## Diagnostics carry the Microsoft 7.1.2 code and the column tsc reports, or fail closed at the construct.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "function () {}", code: "TS1003", column: 10),
  Rejection(source: "import a, from './x';", code: "TS1005", column: 11),
  Rejection(source: "import a, b from './x';", code: "TS1005", column: 11),
  Rejection(source: "const a;", code: "TS1155", column: 7),
  Rejection(source: "const [a] ;", code: "TS1182", column: 7),
  Rejection(source: "export const arguments = x();", code: "TS1215", column: 14),
  Rejection(source: "let eval = 1;\nexport {};", code: "TS1215", column: 5),
  Rejection(source: "function arguments() {}\nexport {};", code: "TS1215", column: 10),
  Rejection(source: "const [eval] = x;\nexport {};", code: "TS1215", column: 8),
  Rejection(source: "export function", code: "TS1003", column: 16),
  Rejection(source: "let a b;", code: "TS1005", column: 7),
  Rejection(source: "const a = 1 const b = 2;", code: "TS1005", column: 13),
  Rejection(source: "return 1;", code: "TS1108", column: 1),
  Rejection(source: "export const a = 1;\nreturn;", code: "TS1108", column: 21),
  Rejection(source: "export {};\nif (x) { return 1; }", code: "TS1108", column: 21),
  Rejection(source: "export default const a = 1;", code: "TS1109", column: 16),
  Rejection(source: "function f( {}", code: "TS1005", column: 15),
  Rejection(source: "if (1) {", code: "TS1005", column: 9),
  Rejection(source: "import * ns from './x';", code: "TS1005", column: 10),
  Rejection(source: "import { a b } from './x';", code: "TS1005", column: 12),
  Rejection(source: "export { a b };", code: "TS1005", column: 12),
  Rejection(source: "export { 1 };", code: "TS1003", column: 10),
  Rejection(source: "export { a as };", code: "TS1003", column: 15),
  Rejection(source: "export default;", code: "TS1109", column: 15),
  Rejection(source: "const a = ;", code: "TS1109", column: 11),
  Rejection(source: "foo(;", code: "TS1005", column: 5),
  Rejection(source: "a = 1 +;", code: "TS1109", column: 8),
  Rejection(source: "return", code: "TS1108", column: 1),
  Rejection(source: "'use strict' 1", code: "TS1005", column: 14),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
}
for source in ["const = 1;", "let eval = 1;", "function arguments() {}"] {
  assert !parse(source).diagnostics.is_empty() and parse(source).statements.is_empty(), source
}
for source in [
  "import * as from './x';",
  "import {a}, b from './x';",
] {
  let failure = first_error(source)
  assert failure.category == .Unsupported, source
  assert parse(source).statements.is_empty(), source
}

let marked = printer.emit(parse("import a from './x';\nfoo();"), false)?
assert marked.code == "foo();\nexport {};" and marked.mappings.split(";").len() == 2

print "toplevel tests passed"
