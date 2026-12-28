use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.program

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "async.ts", text:))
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

## Async functions, arrows, methods, await and for await print as Microsoft 7.1.2 prints them, with top-level await in a module.
type Row = {source: Str, code: Str}
for row in [
  Row(source: "export async function f() { return 1; }", code: "export async function f() { return 1; }"),
  Row(source: "async function f(x: number): Promise<number> { return await g(x); }\nexport { f };", code: "async function f(x) { return await g(x); }\nexport { f };"),
  Row(source: "export const f = async () => { await g(); };", code: "export const f = async () => { await g(); };"),
  Row(source: "export const f = async (x: number) => x + 1;", code: "export const f = async (x) => x + 1;"),
  Row(source: "export const m = { async m() { await g(); }, n: async () => 1 };", code: "export const m = { async m() { await g(); }, n: async () => 1 };"),
  Row(source: "export class C { async m() { await g(); } static async s() { return 1; } }", code: "export class C { async m() { await g(); } static async s() { return 1; } }"),
  Row(source: "await g();\nexport {};", code: "await g();\nexport {};"),
  Row(source: "const v = await g();\nexport { v };", code: "const v = await g();\nexport { v };"),
  Row(source: "export const v = await g();", code: "export const v = await g();"),
  Row(source: "for await (const y of g) { h(y); }\nexport {};", code: "for await (const y of g) { h(y); }\nexport {};"),
  Row(source: "async function f() { for await (const y of g) { h(y); } }\nexport { f };", code: "async function f() { for await (const y of g) { h(y); } }\nexport { f };"),
  Row(source: "export async function f() { try { await g(); } catch (e) { await h(e); } finally { await a(); } }", code: "export async function f() { try { await g(); } catch (e) { await h(e); } finally { await a(); } }"),
  Row(source: "async function f() { const [p, q] = await g(); return p + q; }\nexport { f };", code: "async function f() { const [p, q] = await g(); return p + q; }\nexport { f };"),
  Row(source: "async function f() { return (await g()).x; }\nexport { f };", code: "async function f() { return (await g()).x; }\nexport { f };"),
  Row(source: "async function f() { return await (g()); }\nexport { f };", code: "async function f() { return await (g()); }\nexport { f };"),
  Row(source: "async function f() { return -await g(); }\nexport { f };", code: "async function f() { return -await g(); }\nexport { f };"),
  Row(source: "export async function f() { if (await g()) { await h(); } else { await a(); } }", code: "export async function f() { if (await g()) { await h(); } else { await a(); } }"),
  Row(source: "async function f() { while (await g()) { } }\nexport { f };", code: "async function f() { while (await g()) { } }\nexport { f };"),
  Row(source: "async function f() { const y = a ? await g() : await h(); return y; }\nexport { f };", code: "async function f() { const y = a ? await g() : await h(); return y; }\nexport { f };"),
  Row(source: "async function f() { return [await g(), await h()]; }\nexport { f };", code: "async function f() { return [await g(), await h()]; }\nexport { f };"),
  Row(source: "async function f() { return { k: await g() }; }\nexport { f };", code: "async function f() { return { k: await g() }; }\nexport { f };"),
  Row(source: "async function f() { return g(await h()); }\nexport { f };", code: "async function f() { return g(await h()); }\nexport { f };"),
  Row(source: "async function f() { await Promise.all([g(), h()]); }\nexport { f };", code: "async function f() { await Promise.all([g(), h()]); }\nexport { f };"),
  Row(source: "async function f() { const r = await new Promise((r) => r(1)); return r; }\nexport { f };", code: "async function f() { const r = await new Promise((r) => r(1)); return r; }\nexport { f };"),
  Row(source: "async function f() { const k = async () => await g(); return k; }\nexport { f };", code: "async function f() { const k = async () => await g(); return k; }\nexport { f };"),
  Row(source: "export class C { async m() { return await this.n(); } n() { return 1; } }", code: "export class C { async m() { return await this.n(); } n() { return 1; } }"),
  Row(source: "g(async () => { await h(); });\nexport {};", code: "g(async () => { await h(); });\nexport {};"),
  Row(source: "export const f = async (p: number, q = 2, ...r: number[]) => p;", code: "export const f = async (p, q = 2, ...r) => p;"),
  Row(source: "async function f<T>(y: T): Promise<T> { return y; }\nexport { f };", code: "async function f(y) { return y; }\nexport { f };"),
  Row(source: "export async function f() { return await g() + await h(); }", code: "export async function f() { return await g() + await h(); }"),
  Row(source: "export async function f() { await g(1)(2); }", code: "export async function f() { await g(1)(2); }"),
  Row(source: "export async function f() { for (const y of await g()) { h(y); } }", code: "export async function f() { for (const y of await g()) { h(y); } }"),
  Row(source: "export async function f() { switch (await g()) { case 1: break; } }", code: "export async function f() { switch (await g()) { case 1: break; } }"),
  Row(source: "export const t = async (): Promise<void> => { await g(); };", code: "export const t = async () => { await g(); };"),
  Row(source: "export async function f() { const z = await g?.(); return z?.x; }", code: "export async function f() { const z = await g?.(); return z?.x; }"),
  Row(source: "export async function f() { (await g()).x = 1; }", code: "export async function f() { (await g()).x = 1; }"),
  Row(source: "export async function f() { await (async () => 1)(); }", code: "export async function f() { await (async () => 1)(); }"),
  Row(source: "export const f = async () => ({ a: await g() });", code: "export const f = async () => ({ a: await g() });"),
  Row(source: "export async function f() { async function inner() { await g(); } return inner; }", code: "export async function f() { async function inner() { await g(); } return inner; }"),
  Row(source: "if (a) { await g(); }\nexport {};", code: "if (a) { await g(); }\nexport {};"),
  Row(source: "export default await g();", code: "export default await g();"),
  Row(source: "async function f() { await a.b.c(); }\nexport { f };", code: "async function f() { await a.b.c(); }\nexport { f };"),
  Row(source: "export class C { [await g()]() {} }", code: "export class C { [await g()]() { } }"),
  Row(source: "export default async () => 1;", code: "export default async () => 1;"),
  Row(source: "export async function f() { await -1; }", code: "export async function f() { await -1; }"),
  Row(source: "async function f() { await\n g(); }\nexport { f };", code: "async function f() { await g(); }\nexport { f };"),
] {
  assert parse(row.source).diagnostics.is_empty(), row.source
  assert emitted(row.source) == row.code, row.source
}

## Misplaced await, for await and async modifiers carry the Microsoft 7.1.2 code and the start tsc reports.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "function f() { await g(); }\nexport { f };", code: "TS1308", column: 16),
  Rejection(source: "function f() { await g }\nexport { f };", code: "TS1308", column: 16),
  Rejection(source: "const f = () => { await g(); };\nexport { f };", code: "TS1308", column: 19),
  Rejection(source: "function f() { for await (const y of g) {} }\nexport { f };", code: "TS1103", column: 20),
  Rejection(source: "async function f() { for await (const y in g) {} }\nexport { f };", code: "TS1005", column: 41),
  Rejection(source: "async function f() { for await (;;) {} }\nexport { f };", code: "TS1005", column: 33),
  Rejection(source: "async function f(y = await g()) {}\nexport { f };", code: "TS2524", column: 22),
  Rejection(source: "export const f = async (y = await g) => y;", code: "TS2524", column: 29),
  Rejection(source: "export class C { x = await g(); }", code: "TS1308", column: 22),
  Rejection(source: "export class C { async constructor() {} }", code: "TS1089", column: 18),
  Rejection(source: "export class C { async x = 1 }", code: "TS1042", column: 18),
  Rejection(source: "export class C { async get x() { return 1; } }", code: "TS1042", column: 18),
  Rejection(source: "export class C { async static m() {} }", code: "TS1029", column: 24),
  Rejection(source: "async function f() { return await; }\nexport { f };", code: "TS1109", column: 34),
  Rejection(source: "async function f() { await g() ** 2; }\nexport { f };", code: "TS17006", column: 22),
  Rejection(source: "async function f() { function k() { await g(); } }\nexport { f };", code: "TS1308", column: 37),
  Rejection(source: "export function f() { await 1; }", code: "TS1308", column: 23),
  Rejection(source: "export const o = { async m: 1 };", code: "TS1042", column: 20),
  Rejection(source: "export const o = { async m };", code: "TS1042", column: 20),
  Rejection(source: "export const o = { async m, n: 1 };", code: "TS1042", column: 20),
  Rejection(source: "export const o = { async m: function () {} };", code: "TS1042", column: 20),
  Rejection(source: "export const o = { async m: async () => 1 };", code: "TS1042", column: 20),
  Rejection(source: "export const o = { async async: 1 };", code: "TS1042", column: 20),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert parse(row.source).statements.is_empty() and emitted(row.source) == "emit error", row.source
}

## An async function or method return annotation must name the global Promise type; tsc reports TS1064 at the type start.
for row in [
  Rejection(source: "async function f(): number {}\nexport { f };", code: "TS1064", column: 21),
  Rejection(source: "async function f(): {} {}\nexport { f };", code: "TS1064", column: 21),
  Rejection(source: "async function f(): any {}\nexport { f };", code: "TS1064", column: 21),
  Rejection(source: "async function f(): PromiseLike<void> {}\nexport { f };", code: "TS1064", column: 21),
  Rejection(source: "interface T { then(): void; }\nasync function f(): T {}\nexport { f };", code: "TS1064", column: 51),
  Rejection(source: "declare class Thenable { then(): void; }\nasync function f(): Thenable {}\nexport { f };", code: "TS1064", column: 62),
  Rejection(source: "class C { async m(): number { return 1; } }", code: "TS1064", column: 22),
  Rejection(source: "const o = { async m(): number { return 1; } };", code: "TS1064", column: 24),
  Rejection(source: "const f = async (): number => 1;", code: "TS1064", column: 21),
  Rejection(source: "const f = async function(): number { return 1; };", code: "TS1064", column: 29),
  Rejection(source: "namespace X { export class MyPromise<T> extends Promise<T> {} }\nasync function f(): X.MyPromise<void> {}", code: "TS1064", column: 85),
  Rejection(source: "async function f(): void {}\nexport { f };", code: "TS1064", column: 21),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert failure.category == .Semantic, row.source
}

for source in [
  "async function f(): Promise<void> {}\nexport { f };",
  "async function f(): globalThis.Promise<void> {}\nexport { f };",
  "async function f(): (Promise<void>) {}\nexport { f };",
  "type P<T> = Promise<T>;\nasync function f(): P<void> {}\nexport { f };",
  "type P<T> = Promise<T>;\ntype Q<T> = P<T>;\nasync function f(): Q<void> {}\nexport { f };",
  "async function f(): P<void> {}\ntype P<T> = Promise<T>;\nexport { f };",
  "async function f(): ((Promise<void>)) {}\nexport { f };",
  "async function* f(): number { yield 1; }\nexport { f };",
  "async function* f(): Promise<number> { yield 1; }\nexport { f };",
  "function f(): number { return 1; }\nexport { f };",
  "class C { async m(): Promise<number> { return 1; } }",
  "const f = async (): Promise<number> => 1;",
] {
  assert parse(source).diagnostics.is_empty(), source
  assert emitted(source) != "emit error", source
}

let deferred = parser.parse(model.Source(id: model.FileId(0), name: "async.ts", text: "async function f(): number { 1; }\nexport { f };\n"), checking: true)
assert deferred.diagnostics.is_empty() and deferred.checks.len() == 1 and deferred.checks[0].code == "TS1064"
assert deferred.checks[0].span == model.Span(start: 20, end: 26) and !deferred.statements.is_empty()

## A script file whose text mentions await keeps failing closed: a top-level await without an import or export is TS1375 (TS1431 for for await), which the parser does not report, although tsc still emits.
assert emitted("await g();") == "emit error"
assert emitted("for await (const x of y) {}") == "emit error"
assert emitted("export {};\nawait g();") != "emit error"

## Entry async functions and top-level await are checked by Check and emitted by CheckedEmit; bundling still reports Unsupported for those entries, and an async function exported by a linked module stays Unsupported in every operation.
let config = p"tests/project/tsconfig.json".read_text()?
let async_lib = [model.Source(id: model.FileId(0), name: "lib.es5.d.ts", text: "declare var Promise: any;\ninterface Promise<T> {}\n")]
let projects: List[Map[Str]] = [
  {"main.ts": "export async function f() { return 1; }", "tsconfig.json": config, "ambient.d.ts": ""},
  {"main.ts": "export const v = await Promise.resolve(1);", "tsconfig.json": config, "ambient.d.ts": ""},
  {"main.ts": "import { f } from './lib'\nprint(f)\ndeclare function print(x: unknown): void", "lib.ts": "export async function f() { return 1; }", "tsconfig.json": config, "ambient.d.ts": ""},
]
for files in projects[0..2] {
  let checked = program.compile(files, program.Check, [], async_lib)
  assert checked.diagnostics.is_empty() and checked.artifacts.is_empty() and checked.bundle == "", files["main.ts"]
  let emitted_result = program.compile(files, program.CheckedEmit, [], async_lib)
  assert emitted_result.diagnostics.is_empty() and emitted_result.artifacts.len() == 1 and emitted_result.bundle == "", files["main.ts"]
  for operation in [program.Bundle, program.CheckedBundle] {
    let result = program.compile(files, operation, [], async_lib)
    assert result.artifacts.is_empty() and result.bundle == "" and result.diagnostics.len() == 1, files["main.ts"]
    assert result.diagnostics[0].category == .Unsupported, files["main.ts"]
  }
}
let library_async = projects[2]
for operation in [program.Check, program.CheckedEmit, program.Bundle, program.CheckedBundle] {
  let result = program.compile(library_async, operation, [], async_lib)
  assert result.artifacts.is_empty() and result.bundle == "" and result.diagnostics.len() == 1, library_async["main.ts"]
  assert result.diagnostics[0].category == .Unsupported, library_async["main.ts"]
}

print "async tests passed"
