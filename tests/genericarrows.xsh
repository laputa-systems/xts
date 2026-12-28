use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.program

const broken_async_arrow = "const f = async\n<T>(x: T) => x;\nexport {};\n"
const unclosed_arrow = "const f = <T>(x: T) => {;\nexport {};\n"

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "arrows.ts", text:))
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

## Every form below parses as Microsoft 7.1.2 parses it and prints without its type parameters, parameter types and return type.
type Printed = {source: Str, code: Str}
for row in [
  Printed(source: "const f = <T>(x: T): T => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T,>(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T, U>(x: T, y: U) => y;\nexport {};\n", code: "const f = (x, y) => y;\nexport {};"),
  Printed(source: "const f = <T extends string>(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T = number>(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T extends string = \"a\">(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <const T>(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <const const T>(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <const T extends readonly unknown[]>(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T>(x: T) => { return x; };\nexport {};\n", code: "const f = (x) => { return x; };\nexport {};"),
  Printed(source: "const f = <T>() => 1;\nexport {};\n", code: "const f = () => 1;\nexport {};"),
  Printed(source: "const f = <T>(x: T): T | undefined => undefined;\nexport {};\n", code: "const f = (x) => undefined;\nexport {};"),
  Printed(source: "const f = <T>(x?: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T>(...r: T[]) => r;\nexport {};\n", code: "const f = (...r) => r;\nexport {};"),
  Printed(source: "const f = <T>({a}: {a: T}) => a;\nexport {};\n", code: "const f = ({ a }) => a;\nexport {};"),
  Printed(source: "const f = <T>([a]: T[]) => a;\nexport {};\n", code: "const f = ([a]) => a;\nexport {};"),
  Printed(source: "const f = <T>(x: T = null as any) => x;\nexport {};\n", code: "const f = (x = null) => x;\nexport {};"),
  Printed(source: "const f = async <T>(x: T) => x;\nexport {};\n", code: "const f = async (x) => x;\nexport {};"),
  Printed(source: "const f = async <T>(x: T): Promise<T> => { return x; };\nexport {};\n", code: "const f = async (x) => { return x; };\nexport {};"),
  Printed(source: "export const f = <T>(x: T) => x;", code: "export const f = (x) => x;"),
  Printed(source: "export default <T>(x: T) => x;", code: "export default (x) => x;"),
  Printed(source: "let f; f = <T>(x: T) => x;\nexport {};\n", code: "let f;\nf = (x) => x;\nexport {};"),
  Printed(source: "f(<T>(x: T) => x);\nexport {};\n", code: "f((x) => x);\nexport {};"),
  Printed(source: "const o = { m: <T>(x: T) => x };\nexport {};\n", code: "const o = { m: (x) => x };\nexport {};"),
  Printed(source: "const a = [<T>(x: T) => x];\nexport {};\n", code: "const a = [(x) => x];\nexport {};"),
  Printed(source: "const g = cond ? <T>(x: T) => x : null;\nexport {};\n", code: "const g = cond ? (x) => x : null;\nexport {};"),
  Printed(source: "const g = cond ? <T>(x: T): T => x : null;\nexport {};\n", code: "const g = cond ? (x) => x : null;\nexport {};"),
  Printed(source: "const f = <T>(x: T) => <U>(y: U) => [x, y];\nexport {};\n", code: "const f = (x) => (y) => [x, y];\nexport {};"),
  Printed(source: "function g() { const f = <T>(x: T) => x; return f(1); }\nexport {};\n", code: "function g() { const f = (x) => x; return f(1); }\nexport {};"),
  Printed(source: "function g() { return <T>(x: T) => x; }\nexport {};\n", code: "function g() { return (x) => x; }\nexport {};"),
  Printed(source: "const f = <T>(x: T): x is T & string => true;\nexport {};\n", code: "const f = (x) => true;\nexport {};"),
  Printed(source: "const f = <T>(x: T): asserts x => {};\nexport {};\n", code: "const f = (x) => { };\nexport {};"),
  Printed(source: "export const f = <T>(x: T) => x, g = 2;", code: "export const f = (x) => x, g = 2;"),
  Printed(source: "const f = <T extends (x: number) => void>(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T extends { a: 1 }>(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T extends keyof U, U>(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T>(x: T) => x\nexport {};", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T>\n(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T>(x: T) =>\n x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = < T >( x : T ) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <const T, const U>(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = (<T>(x: T) => x)(1);\nexport {};\n", code: "const f = ((x) => x)(1);\nexport {};"),
  Printed(source: "const f = (<T>(x: T) => x) as any;\nexport {};\n", code: "const f = ((x) => x);\nexport {};"),
  Printed(source: "const f = <T>(x: T) => x as any;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T>(x: T) => x ? 1 : 2;\nexport {};\n", code: "const f = (x) => x ? 1 : 2;\nexport {};"),
  Printed(source: "const f = <T>(x: T) => (x, 1);\nexport {};\n", code: "const f = (x) => (x, 1);\nexport {};"),
  Printed(source: "const f = <T>(x: T) => ({a: x});\nexport {};\n", code: "const f = (x) => ({ a: x });\nexport {};"),
  Printed(source: "const f = <T>(x: T) => function () {};\nexport {};\n", code: "const f = (x) => function () { };\nexport {};"),
  Printed(source: "async function g() { const f = async <T>(x: T) => await x; }\nexport {};\n", code: "async function g() { const f = async (x) => await x; }\nexport {};"),
  Printed(source: "const f = <T>(x: T) => { \"use strict\"; return 1; };\nexport {};\n", code: "const f = (x) => { \"use strict\"; return 1; };\nexport {};"),
  Printed(source: "class C { m = <T>(x: T) => x; }\nexport {};\n", code: "class C { m = (x) => x; }\nexport {};"),
  Printed(source: "class C { static m = <T>(x: T) => x; }\nexport {};\n", code: "class C { static m = (x) => x; }\nexport {};"),
  Printed(source: "class C { m() { return <T>(x: T) => x; } }\nexport {};\n", code: "class C { m() { return (x) => x; } }\nexport {};"),
  Printed(source: "class C<const T> {}\nexport {};\n", code: "class C { }\nexport {};"),
  Printed(source: "function f<const T>(x: T) {}\nexport {};\n", code: "function f(x) { }\nexport {};"),
  Printed(source: "const f = function <const T>(x: T) {};\nexport {};\n", code: "const f = function (x) { };\nexport {};"),
  Printed(source: "const o = { m<const T>(x: T) {} };\nexport {};\n", code: "const o = { m(x) { } };\nexport {};"),
  Printed(source: "class C { m<const T>(x: T) {} }\nexport {};\n", code: "class C { m(x) { } }\nexport {};"),
  Printed(source: "interface I { m<const T>(x: T): void }\nexport {};\n", code: "export {};"),
  Printed(source: "declare function f<const T>(x: T): void;\nexport {};\n", code: "export {};"),
  Printed(source: "class C<in T> {}\nexport {};\n", code: "class C { }\nexport {};"),
  Printed(source: "class C<out T> {}\nexport {};\n", code: "class C { }\nexport {};"),
  Printed(source: "const f = <T>(x: T) => x;\nconst g = <U>(y: U) => f(y);\nexport {};\n", code: "const f = (x) => x;\nconst g = (y) => f(y);\nexport {};"),
  Printed(source: "export const f = <T>(x: T) => x;\nexport const g = <T>(x: T): T[] => [x];", code: "export const f = (x) => x;\nexport const g = (x) => [x];"),
  Printed(source: "const f = async <T>\n(x: T) => x;\nexport {};\n", code: "const f = async (x) => x;\nexport {};"),
  Printed(source: "import a from \"a\";\nconst f = <T>(x: T) => a(x);", code: "import a from \"a\";\nconst f = (x) => a(x);"),
  Printed(source: "let x = <T>(a: T) => a, y = 1;\nexport {};\n", code: "let x = (a) => a, y = 1;\nexport {};"),
  Printed(source: "var f = <T>(a: T) => a;\nexport {};\n", code: "var f = (a) => a;\nexport {};"),
  Printed(source: "for (const f = <T>(a: T) => a; ;) {}\nexport {};\n", code: "for (const f = (a) => a; ; ) { }\nexport {};"),
  Printed(source: "if (1) { const f = <T>(a: T) => a; }\nexport {};\n", code: "if (1) { const f = (a) => a; }\nexport {};"),
  Printed(source: "const { a = <T>(x: T) => x } = {};\nexport {};\n", code: "const { a = (x) => x } = {};\nexport {};"),
  Printed(source: "export default async <T>(x: T) => x;", code: "export default async (x) => x;"),
  Printed(source: "export default <T>(x: T): T => x;", code: "export default (x) => x;"),
  Printed(source: "const f = <T>(x: T): ((y: T) => void) => (y) => {};\nexport {};\n", code: "const f = (x) => (y) => { };\nexport {};"),
  Printed(source: "const f = <T extends new () => object>(c: T) => new c();\nexport {};\n", code: "const f = (c) => new c();\nexport {};"),
  Printed(source: "class C<in out T> {}\nexport {};\n", code: "class C { }\nexport {};"),
  Printed(source: "class C<const T> {}\nexport {};\n", code: "class C { }\nexport {};"),
  Printed(source: "class C<const in T> {}\nexport {};\n", code: "class C { }\nexport {};"),
  Printed(source: "class C<in T, out U> { x: T; }\nexport {};\n", code: "class C { x; }\nexport {};"),
  Printed(source: "export class C<in out T> {}", code: "export class C { }"),
  Printed(source: "interface I<in T> {}\nexport {};\n", code: "export {};"),
  Printed(source: "type A<in T> = T;\nexport {};\n", code: "export {};"),
  Printed(source: "interface I { new <const T>(): I }\nexport {};\n", code: "export {};"),
  Printed(source: "interface I { <const T>(x: T): void }\nexport {};\n", code: "export {};"),
  Printed(source: "type F = <const T>(x: T) => void;\nexport {};\n", code: "export {};"),
  Printed(source: "type F = new <const T>(x: T) => void;\nexport {};\n", code: "export {};"),
  Printed(source: "const f = [1].map(<T>(x: T) => x);\nexport {};\n", code: "const f = [1].map((x) => x);\nexport {};"),
  Printed(source: "const f = new Promise<number>(<T>(r: T) => {});\nexport {};\n", code: "const f = new Promise((r) => { });\nexport {};"),
  Printed(source: "x = y = <T>(a: T) => a;\nexport {};\n", code: "x = y = (a) => a;\nexport {};"),
  Printed(source: "x ||= <T>(a: T) => a;\nexport {};\n", code: "x ||= (a) => a;\nexport {};"),
  Printed(source: "const f = <T>(x: T) => { const g = <U>(y: U) => y; return g(x); };\nexport {};\n", code: "const f = (x) => { const g = (y) => y; return g(x); };\nexport {};"),
  Printed(source: "const f = <T>(x: T) => { function h<U>(y: U) {} };\nexport {};\n", code: "const f = (x) => { function h(y) { } };\nexport {};"),
  Printed(source: "const f = <T>(x: T) => { interface J<U> { a: U } };\nexport {};\n", code: "const f = (x) => { };\nexport {};"),
  Printed(source: "const f = <T>(x: T) => { type A<U> = U };\nexport {};\n", code: "const f = (x) => { };\nexport {};"),
  Printed(source: "const f = <T>(x: T) => { for (const y of [x]) {} };\nexport {};\n", code: "const f = (x) => { for (const y of [x]) { } };\nexport {};"),
  Printed(source: "const f = <T>(x: T) => { throw x; };\nexport {};\n", code: "const f = (x) => { throw x; };\nexport {};"),
  Printed(source: "const f = <T>(x: T) => { if (x) { return 1; } else { return 2; } };\nexport {};\n", code: "const f = (x) => { if (x) { return 1; } else { return 2; } };\nexport {};"),
  Printed(source: "const f = async <T>(x: T) => { await x; };\nexport {};\n", code: "const f = async (x) => { await x; };\nexport {};"),
  Printed(source: "const f = async <T>(x: T) => { for await (const y of x) {} };\nexport {};\n", code: "const f = async (x) => { for await (const y of x) { } };\nexport {};"),
  Printed(source: "async function g() { return async <T>(x: T) => await x; }\nexport {};\n", code: "async function g() { return async (x) => await x; }\nexport {};"),
  Printed(source: "const f = <T>(async: T) => 1;\nexport {};\n", code: "const f = (async) => 1;\nexport {};"),
  Printed(source: "const f = <T>(of: T) => 1;\nexport {};\n", code: "const f = (of) => 1;\nexport {};"),
  Printed(source: "const f = <async>(x: async) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <of>(x: of) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <type>(x: type) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T>(x: T,) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T>(x = 1) => x;\nexport {};\n", code: "const f = (x = 1) => x;\nexport {};"),
  Printed(source: "const f = <T>(...x) => x;\nexport {};\n", code: "const f = (...x) => x;\nexport {};"),
  Printed(source: "const f = <T>(...x: T) => x;\nexport {};\n", code: "const f = (...x) => x;\nexport {};"),
  Printed(source: "const f = <T>({ a, b }: T) => a;\nexport {};\n", code: "const f = ({ a, b }) => a;\nexport {};"),
  Printed(source: "const f = <T>({ a = 1 }: T) => a;\nexport {};\n", code: "const f = ({ a = 1 }) => a;\nexport {};"),
  Printed(source: "const f = <T>([a, b]: T) => a;\nexport {};\n", code: "const f = ([a, b]) => a;\nexport {};"),
  Printed(source: "const f = <T>([a = 1]: T) => a;\nexport {};\n", code: "const f = ([a = 1]) => a;\nexport {};"),
  Printed(source: "const f = <T>({ a }) => a;\nexport {};\n", code: "const f = ({ a }) => a;\nexport {};"),
  Printed(source: "const f = <T>([a]) => a;\nexport {};\n", code: "const f = ([a]) => a;\nexport {};"),
  Printed(source: "const f = <T>({ a: { b } }: T) => b;\nexport {};\n", code: "const f = ({ a: { b } }) => b;\nexport {};"),
  Printed(source: "const f = <T>(x: T): void => {};\nexport {};\n", code: "const f = (x) => { };\nexport {};"),
  Printed(source: "const f = <T>(x: T): never => { throw x; };\nexport {};\n", code: "const f = (x) => { throw x; };\nexport {};"),
  Printed(source: "const f = <T>(x: T): T extends string ? 1 : 2 => 1 as any;\nexport {};\n", code: "const f = (x) => 1;\nexport {};"),
  Printed(source: "const f = <T>(x: T): { a: T } => ({ a: x });\nexport {};\n", code: "const f = (x) => ({ a: x });\nexport {};"),
  Printed(source: "const f = <T>(x: T): [T] => [x];\nexport {};\n", code: "const f = (x) => [x];\nexport {};"),
  Printed(source: "const f = <T>(x: T): typeof x => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T>(x: T): keyof T => x as any;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Printed(source: "const f = <T>(x: T): this is T => true;\nexport {};\n", code: "const f = (x) => true;\nexport {};"),
  Printed(source: "const f = <T>(x: T): asserts this => {};\nexport {};\n", code: "const f = (x) => { };\nexport {};"),
  Printed(source: "const f = <T>(x: T): T[] => [x];\nexport {};\n", code: "const f = (x) => [x];\nexport {};"),
  Printed(source: "const f = <T>(x: T): (a: number) => void => () => {};\nexport {};\n", code: "const f = (x) => () => { };\nexport {};"),
  Printed(source: "const f = <T>(x: T): new () => T => null as any;\nexport {};\n", code: "const f = (x) => null;\nexport {};"),
  Printed(source: "function f(x?: number, y = 1) {}\nexport {};\n", code: "function f(x, y = 1) { }\nexport {};"),
  Printed(source: "function f(x?: number, ...y: number[]) {}\nexport {};\n", code: "function f(x, ...y) { }\nexport {};"),
  Printed(source: "interface I<> {}\nexport {};\n", code: "export {};"),
  Printed(source: "export interface I<> {}", code: "export {};"),
  Printed(source: "type A<> = 1;\nexport {};\n", code: "export {};"),
  Printed(source: "export type A<> = 1;", code: "export {};"),
  Printed(source: "declare interface I<> {}\nexport {};\n", code: "export {};"),
  Printed(source: "export declare interface I<> {}", code: "export {};"),
  Printed(source: "export default interface I<> {}", code: "export {};"),
  Printed(source: "function g() { interface I<> {} type A<> = 1; return 1; }\nexport {};\n", code: "function g() { return 1; }\nexport {};"),
] {
  assert emitted(row.source) == row.code, row.source
}

## Checker grammar errors and implicit any reports match Microsoft 7.1.2 in code and start position, and surface only when the parse finds no syntax error.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "const f = <out T>(x: T) => x;\nexport {};\n", code: "TS1274", column: 12),
  Rejection(source: "const f = <T>(x: T) => await x;\nexport {};\n", code: "TS1308", column: 24),
  Rejection(source: "async function g() { const f = <T>(x: T) => await x; }\nexport {};\n", code: "TS1308", column: 45),
  Rejection(source: "const f = <T>(eval: T) => 1;\nexport {};\n", code: "TS1215", column: 15),
  Rejection(source: "const f = <T>(arguments: T) => 1;\nexport {};\n", code: "TS1215", column: 15),
  Rejection(source: "\"use strict\"; const f = <T>(eval: T) => 1;\nexport {};\n", code: "TS1215", column: 29),
  Rejection(source: "type F = <in T>(x: T) => void;\nexport {};\n", code: "TS1274", column: 11),
  Rejection(source: "interface I<const T> {}\nexport {};\n", code: "TS1277", column: 13),
  Rejection(source: "type A<const T> = T;\nexport {};\n", code: "TS1277", column: 8),
  Rejection(source: "function f<in T>() {}\nexport {};\n", code: "TS1274", column: 12),
  Rejection(source: "function f<out T>() {}\nexport {};\n", code: "TS1274", column: 12),
  Rejection(source: "function f<const in T>() {}\nexport {};\n", code: "TS1274", column: 18),
  Rejection(source: "type A<const in T> = T;\nexport {};\n", code: "TS1277", column: 8),
  Rejection(source: "function f<>() {}\nexport {};\n", code: "TS1098", column: 11),
  Rejection(source: "class K { m(a?: number, b: number): void }\nexport {};\n", code: "TS2391", column: 11),
  Rejection(source: "interface I { <>(): void }\nexport {};\n", code: "TS1098", column: 15),
  Rejection(source: "interface I { new <>(): I }\nexport {};\n", code: "TS1098", column: 19),
  Rejection(source: "declare function g<>(): void;\nexport {};\n", code: "TS1098", column: 19),
  Rejection(source: "class C<> {}\nexport {};\n", code: "TS1098", column: 8),
  Rejection(source: "class C { m<>() {} }\nexport {};\n", code: "TS1098", column: 12),
  Rejection(source: "class C<out in T> {}\nexport {};\n", code: "TS1029", column: 13),
  Rejection(source: "class C<in in T> {}\nexport {};\n", code: "TS1030", column: 12),
  Rejection(source: "interface I { m<in T>(): void }\nexport {};\n", code: "TS1274", column: 17),
  Rejection(source: "const o = { m<in T>() {} };\nexport {};\n", code: "TS1274", column: 15),
  Rejection(source: "const o = { m<out T>() {} };\nexport {};\n", code: "TS1274", column: 15),
  Rejection(source: "class C { m<in T>() {} }\nexport {};\n", code: "TS1274", column: 13),
  Rejection(source: "class C { constructor<const T>() {} }\nexport {};\n", code: "TS1092", column: 23),
  Rejection(source: "declare function f<const in T>(): void;\nexport {};\n", code: "TS1274", column: 26),
  Rejection(source: "const f = <T>(x?: T, y: T) => x;\nexport {};\n", code: "TS1016", column: 22),
  Rejection(source: "function f(x?: number, y: number) {}\nexport {};\n", code: "TS1016", column: 24),
  Rejection(source: "const f = (x?: number, y: number) => x;\nexport {};\n", code: "TS1016", column: 24),
  Rejection(source: "type F = (x?: number, y: number) => void;\nexport {};\n", code: "TS1016", column: 23),
  Rejection(source: "interface I { m(x?: number, y: number): void }\nexport {};\n", code: "TS1016", column: 29),
  Rejection(source: "class C { m(x?: number, y: number) {} }\nexport {};\n", code: "TS1016", column: 25),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert failure.category == .Semantic, row.source
  assert emitted(row.source) == "emit error", row.source
}

type SyntaxRejection = {source: Str, column: Int}

## Forms the grammar accepts or rejects but this slice cannot decide stay Unsupported.
for source in [
  "const f = <T extends>(x: T) => x;\nexport {};\n",
  "const f = <T,,>(x: T) => x;\nexport {};\n",
  "const f = <T U>(x: T) => x;\nexport {};\n",
  "const f = <in T>(x: T) => x;\nexport {};\n",
  "const f = <T extends U ? 1 : 2, U>(x: T) => x;\nexport {};\n",
  "const f = <T>(super: T) => 1;\nexport {};\n",
] {
  assert first_error(source).category == .Unsupported, source
  assert emitted(source) == "emit error", source
}

## An unclosed or malformed paren in a generic-arrow or type-assertion form reports TS1005 at the token tsc names.
for row in [
  SyntaxRejection("const f = <T>(x: T);\nexport {};\n", 16),
  SyntaxRejection("const f = <T>(x: T) + 1;\nexport {};\n", 16),
  SyntaxRejection("const f = <T>(x: T): => x;\nexport {};\n", 16),
  SyntaxRejection("const f = <T>(x: T => x;\nexport {};\n", 16),
  SyntaxRejection("const f = a || <T>(x: T) => x;\nexport {};\n", 21),
  SyntaxRejection("a ?? <T>(x: T) => x;\nexport {};\n", 11),
] {
  let failure = first_error(row.source)
  assert failure.code == "TS1005" and failure.span.start == row.column - 1, row.source
  assert failure.category == .Syntax, row.source
  assert emitted(row.source) == "emit error", row.source
}
let constant_assertion_arrow = first_error("const f = <const>(x: T) => x;\nexport {};\n")
assert constant_assertion_arrow.code == "TS1005" and constant_assertion_arrow.category == .Syntax
assert constant_assertion_arrow.span.start == 19
assert emitted("const f = <const>(x: T) => x;\nexport {};\n") == "emit error"
## A generic arrow after a line terminator prints as tsc prints it while the checker reports TS1200.
let late_generic_arrow = parser.parse(model.Source(id: model.FileId(0), name: "arrows.ts", text: "const f = <T>(x: T)\n=> x;\nexport {};\n"), checking: true)
assert late_generic_arrow.diagnostics.is_empty() and late_generic_arrow.checks.len() == 1 and late_generic_arrow.checks[0].code == "TS1200"
if let Ok(output) = printer.emit(late_generic_arrow, false) { assert output.code == "const f = (x) => x;\nexport {};" } else { assert false }

## Reserved words as type parameter names report TS1359 at the name.
for row in [
  SyntaxRejection("function f<const>() {}\nexport {};\n", 12),
  SyntaxRejection("function g<out extends X>() {}\nexport {};\n", 16),
  SyntaxRejection("function g<in extends X>() {}\nexport {};\n", 15),
  SyntaxRejection("function g<const extends X>() {}\nexport {};\n", 18),
] {
  let failure = first_error(row.source)
  assert failure.code == "TS1359" and failure.span.start == row.column - 1, row.source
  assert failure.category == .Syntax, row.source
}
assert parse(broken_async_arrow).statements.is_empty()
assert first_error(broken_async_arrow).code == "TS1005" and first_error(broken_async_arrow).span == model.Span(start: 21, end: 22)
assert first_error(unclosed_arrow).code == "TS1005" and first_error(unclosed_arrow).message == "'}' expected."
assert first_error(unclosed_arrow).span == model.Span(start: 37, end: 37)
assert emitted(broken_async_arrow) == "emit error"

## Checking, linking and bundling decide none of them: each reports Unsupported for a module that declares one.
let config = p"tests/project/tsconfig.json".read_text()?
for text in [
  "export const identity = <T>(x: T): T => x;",
  "export const later = async <T>(x: T) => x;",
] {
  for operation in [program.Check, program.CheckedEmit, program.Bundle, program.CheckedBundle] {
    let result = program.compile({"main.ts": text, "tsconfig.json": config, "ambient.d.ts": ""}, operation)
    assert result.artifacts.is_empty() and result.bundle == "", text
    assert result.diagnostics[0].category == .Unsupported, text
  }
}

## An ambient class takes variance modifiers as a class does.
for text in [
  "declare class K<in T> {}",
  "declare class K<out T> { m<const U>(x: U): void }",
] {
  let ambient = parser.parse(model.Source(id: model.FileId(0), name: "ambient.d.ts", text:))
  assert ambient.diagnostics.is_empty(), text
}
let misordered = parser.parse(model.Source(id: model.FileId(0), name: "ambient.ts", text: "declare class K<out in T> {}"))
assert misordered.diagnostics[0].code == "TS1029", "misordered"

print "generic arrow tests passed"
