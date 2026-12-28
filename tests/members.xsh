use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.program

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "members.ts", text:))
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

## Every form below parses as Microsoft 7.1.2 parses it and erases to an empty module.
for source in [
  "export interface A { readonly a: number }",
  "export interface A { readonly a?: number }",
  "export interface A { a?: number }",
  "export interface A { a: number; b: string }",
  "export interface A { a: number, b: string }",
  "export interface A { a: number\n b: string }",
  "export interface A { a: number; }",
  "export interface A { a: number, }",
  "export interface A {}",
  "export interface A { }",
  "export interface A {\n}",
  "export interface A { m(): void }",
  "export interface A { m(x: number): void }",
  "export interface A { m?(): void }",
  "export interface A { m<T>(x: T): T }",
  "export interface A { m?<T>(x: T): T }",
  "export interface A { m(x?: number, ...r: string[]): void }",
  "export interface A { m(this: A): void }",
  "export interface A { m(): asserts this }",
  "export interface A { m(x: unknown): asserts x is string }",
  "export interface A { (x: number): void }",
  "export interface A { <T>(x: T): T }",
  "export interface A { new (x: number): A }",
  "export interface A { new <T>(x: T): A }",
  "export interface A { (): void; new (): A }",
  "export interface A { new(): A }",
  "export interface A { new: number }",
  "export interface A { new?(): A }",
  "export interface A { [k: string]: number }",
  "export interface A { readonly [k: string]: number }",
  "export interface A { [k: number]: string }",
  "export interface A { [k: symbol]: string }",
  "export interface A { [k: string | number]: string }",
  "export interface A { [key: string]: A | B }",
  "export interface A { get x(): number }",
  "export interface A { set x(v: number) }",
  "export interface A { get x(): number; set x(v: number) }",
  "export interface A { get: number }",
  "export interface A { set(): void }",
  "export interface A { get(): void }",
  "export interface A { get?: number }",
  "export interface A { readonly get: number }",
  "export interface A { get x(): number; }",
  "export interface A { \"quoted\": number }",
  "export interface A { 'q'?: number }",
  "export interface A { 0: number }",
  "export interface A { 1.5: string }",
  "export interface A { [Symbol.iterator](): Iterator<number> }",
  "export interface A { [a.b]: number }",
  "export interface A { [Symbol.iterator]?(): void }",
  "export interface A { readonly [Symbol.iterator]: number }",
  "export interface A { class: number }",
  "export interface A { readonly: number }",
  "export interface A { readonly readonly: number }",
  "export interface A { readonly?: number }",
  "export interface A { readonly(): void }",
  "export interface A { if: number; for(): void }",
  "export interface A { static: number }",
  "export interface A { public: number }",
  "export interface A { async: number }",
  "export interface A { constructor: number }",
  "export interface A { constructor(): void }",
  "export interface A { \"a-b\"(): void }",
  "export interface A { 1(): void }",
  "export interface A extends B {}",
  "export interface A extends B, C {}",
  "export interface A extends B<T> {}",
  "export interface A extends N.B<T> {}",
  "export interface A extends B<T, U> {}",
  "export interface A extends B<T>, C<U> {}",
  "export interface A extends B<{ a: number }> {}",
  "export interface A extends B<A | C> {}",
  "export interface A extends B<typeof x> {}",
  "export interface A<T> { a: T }",
  "export interface A<T extends U = V> { a: T }",
  "export interface A<in out T> { a: T }",
  "export interface A<out T> extends B<T> { a: T }",
  "export interface A<T, U> extends B<T>, C<U> { a: T }",
  "export interface A<T,> {}",
  "export default interface A { a: number }",
  "interface A { a: number }\nexport {};",
  "export declare interface A { a: number }",
  "export interface A { a: number }\nexport interface B extends A { b: string }",
  "export interface A { a: number }\nexport interface A { b: string }",
  "/** doc */ export interface A { /** a */ a: number; // c\n b: string /* x */ }",
  "export type T = typeof a;",
  "export type T = typeof a.b;",
  "export type T = typeof a.b.c;",
  "export type T = typeof a<string>;",
  "export type T = typeof a.b<string, number>;",
  "export type T = typeof import('x');",
  "export type T = typeof a[number];",
  "export type T = (typeof a)[number];",
  "export type T = keyof typeof a;",
  "export type T = typeof a | undefined;",
  "export type T = typeof a extends string ? 1 : 2;",
  "export type T = Array<typeof a>;",
  "export type T = { a: typeof b };",
  "export type T = typeof this;",
  "export type T = typeof this.a;",
  "export type T = typeof undefined;",
  "export type T = typeof null;",
  "export type T = typeof globalThis;",
  "export type T = typeof a[\"b\"];",
  "export type T = typeof\na;",
  "export type T = readonly (typeof a)[];",
  "export type T = typeof Symbol.iterator;",
  "export type T = typeof a.b[];",
  "export type T = { readonly s: unique symbol };",
  "export type T = { readonly s: unique symbol; a: number };",
  "export type T = { readonly a: number };",
  "export type T = { readonly a: number; m(): void };",
  "export type T = { get x(): number };",
  "export type T = { [k: string]: number; readonly [j: number]: string };",
  "export interface A { m(...x: number[]): void }",
  "export interface A { <T,>(): void }",
  "export interface A { [k]: string }",
  "export interface A { readonly (): void }",
  "export interface A { readonly a: unique symbol }",
  "export interface A { readonly a?: unique symbol }",
  "export interface A { readonly [Symbol.a]: unique symbol }",
  "export interface A { a: typeof x }",
  "export interface A { a: typeof x.y }",
  "export interface A { a: typeof x<number> }",
  "export interface A { get: typeof x }",
  "export interface A { 'a': number }",
  "export interface A { \"a\": number }",
  "export interface A { '': number }",
  "export interface A { 0.5: number }",
  "export interface A { 1.0: number; 2.0: number; 1.50: number }",
  "export interface A { a: number\nb: string }",
  "export interface A { a: number\n,b: string }",
  "export interface A { a\n: number }",
  "export interface A { a?\n: number }",
  "export interface A { a?: \nnumber }",
  "export interface A { m\n(): void }",
  "export interface A { m\n<T>(): void }",
  "export interface A { new\n(): A }",
  "export interface A { get\nx(): number }",
  "export interface A { [Symbol.iterator]: number }",
  "export interface A { [Symbol.iterator]?: number }",
  "export interface A { [a.b.c]: number }",
  "export interface A { [a]: number }",
  "export interface A { [Symbol.iterator](): void }",
  "export interface A { [a]?(): void }",
  "export interface A { readonly [a]: number }",
  "export interface A { m?(): void; m(): void }",
  "export interface A { a(): void; a(): number }",
  "export interface A { get a(): number; set a(v: number) }",
  "export interface A extends B.C.D<E> {}",
  "export interface A extends string {}",
  "export interface A<T> extends B<T> { a: T }",
  "export interface A<T extends B<T>> {}",
  "export interface A<T = 1> {}",
  "export interface A<in T> {}",
  "export interface A<out T> {}",
  "export interface A<in out T> {}",
  "interface A {}\nexport {};",
  "export interface A { a: Promise<number> }",
  "export interface A { m<T extends keyof A>(k: T): A[T] }",
  "export interface A { m(cb: (err: Error | null, data?: Buffer) => void): void }",
  "export interface A { m(x: number): x is 1; n(this: A): this is B }",
  "export interface A { m(): this }",
  "export interface A { readonly [i: number]: string; readonly length: number }",
  "export interface A { new <T>(x: T): A; <T>(x: T): A }",
  "export interface A { a: { b: { c: number } } }",
  "export interface A { a: [number, string?]; b: readonly string[] }",
  "export interface A { a: A['b']; b: keyof A }",
  "export interface A { a: typeof globalThis.x }",
  "export interface A { [k: string]: any; a: number }",
  "export type T = { readonly a: number }",
  "export type T = { m(): void }",
  "export type T = { get a(): number }",
  "export type T = { a: number, b?: string }",
  "export type T = {}",
  "export type T = { [k: string]: number }",
  "export type T = { readonly [k: string]: number }",
  "export type T = { readonly a: unique symbol }",
  "export type T = typeof a.b<string>;",
  "export interface I extends A, B {}",
  "export type T = [A,];",
  "export type T = (a: A,) => void;",
  "export interface A { m(a: A,): void }",
  "export interface A { m<T,>(): void }",
  "export interface A { readonly a: (unique symbol) }",
  "export interface A<out> {}",
  "export type A<in T> = T;",
  "export type A<in out T> = (x: T) => T;",
  "export interface A<out T extends U = V> { a: T }",
  "export interface A<out T, in U> { a: T; b: U }",
  "export type A<out T,> = T;",
  "export interface A { [k]: number }",
  "export\ninterface A { a: number }",
  "export type T = typeof new;",
  "export type T = typeof super;",
  "export type T = typeof super.a;",
  "export type T = typeof void;",
] {
  assert parse(source).diagnostics.is_empty(), source
  assert emitted(source) == "export {};", source
}

## Forms that keep runtime code erase only the types.
type Row = {source: Str, code: Str}
for row in [
  Row(source: "export const s: unique symbol = Symbol();", code: "export const s = Symbol();"),
  Row(source: "export class C { static readonly s: unique symbol = Symbol() }", code: "export class C { static s = Symbol(); }"),
  Row(source: "export const x: { readonly a: number } = { a: 1 };", code: "export const x = { a: 1 };"),
  Row(source: "export function f(x: { readonly a: number }): void {}", code: "export function f(x) { }"),
  Row(source: "export function f(): { m(): void } { return { m() {} }; }", code: "export function f() { return { m() { } }; }"),
  Row(source: "export let v: { a: number }[] = [];", code: "export let v = [];"),
  Row(source: "export const g = (x: { readonly a: number }) => x;", code: "export const g = (x) => x;"),
  Row(source: "export interface A { a: number }\nexport interface B { a: A }\nexport const x: B = null as any;", code: "export const x = null;"),
  Row(source: "export const x: { a: number; m(): void } = null as any;", code: "export const x = null;"),
  Row(source: "export class C { static readonly a: unique symbol = Symbol() }", code: "export class C { static a = Symbol(); }"),
  Row(source: "export const f = g<typeof a.b<string>>(1);", code: "export const f = g(1);"),
  Row(source: "export interface A { a: number }\nexport function f(x: A): number { return x.a; }", code: "export function f(x) { return x.a; }"),
  Row(source: "interface A { a: number }\nexport function f(x: A): number { return x.a; }", code: "export function f(x) { return x.a; }"),
  Row(source: "export interface A { m(): void }\nexport const a: A = { m() {} };", code: "export const a = { m() { } };"),
  Row(source: "export function f() { interface A { a: number } return 1; }", code: "export function f() { return 1; }"),
  Row(source: "export function f() { interface A { a: number } interface A { b: string } return 1; }", code: "export function f() { return 1; }"),
  Row(source: "export function f() { interface A { } return 1; }", code: "export function f() { return 1; }"),
  Row(source: "export function f() { interface A { readonly a: number } return 1; }", code: "export function f() { return 1; }"),
  Row(source: "export function f() { type T = { a: number }; interface A extends T {} return 1; }", code: "export function f() { return 1; }"),
  Row(source: "export function f() { interface A<T> extends B<T> { m(): T } const x = 1; return x; }", code: "export function f() { const x = 1; return x; }"),
  Row(source: "export function f(x: number) { if (x) { interface A {} } return x; }", code: "export function f(x) { if (x) { } return x; }"),
  Row(source: "export const g = () => { interface A { a: 1 } return 1; };", code: "export const g = () => { return 1; };"),
  Row(source: "export class C { m() { interface A { a: 1 } return 1; } }", code: "export class C { m() { return 1; } }"),
] {
  assert parse(row.source).diagnostics.is_empty(), row.source
  assert emitted(row.source) == row.code, row.source
}

## Syntax errors and checker grammar errors match Microsoft 7.1.2 in code and start position. Implicit any reports (TS7006, TS7008, TS7010) and modifier reports surface only when the parse finds no syntax error.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "export interface A { a }", code: "TS7008", column: 22),
  Rejection(source: "export interface string { }", code: "TS2427", column: 18),
  Rejection(source: "export interface any { }", code: "TS2427", column: 18),
  Rejection(source: "export interface A { a; b }", code: "TS7008", column: 22),
  Rejection(source: "export interface A { \"1\": number; 1.0: number }", code: "TS2300", column: 22),
  Rejection(source: "export interface A { 1.0: number; 1.: number }", code: "TS2300", column: 22),
  Rejection(source: "export interface A { a?; }", code: "TS7008", column: 22),
  Rejection(source: "export interface A { m() }", code: "TS7010", column: 22),
  Rejection(source: "export interface A { m(); n() }", code: "TS7010", column: 22),
  Rejection(source: "export interface A { m(x): x is string }", code: "TS7006", column: 24),
  Rejection(source: "export interface A { m(x): asserts x }", code: "TS7006", column: 24),
  Rejection(source: "export interface A { get; set }", code: "TS7008", column: 22),
  Rejection(source: "export type T = unique symbol;", code: "TS1335", column: 17),
  Rejection(source: "export type T = { s: unique symbol };", code: "TS1330", column: 19),
  Rejection(source: "export type T = unique string;", code: "TS1005", column: 24),
  Rejection(source: "export type T = unique;", code: "TS1110", column: 23),
  Rejection(source: "export let s: unique symbol;", code: "TS1332", column: 12),
  Rejection(source: "export interface A { a: number b: string }", code: "TS1005", column: 32),
  Rejection(source: "export interface A { a: number,, b: string }", code: "TS1131", column: 32),
  Rejection(source: "export interface A { a: number; ; b }", code: "TS1131", column: 33),
  Rejection(source: "export interface A { a:  }", code: "TS1110", column: 26),
  Rejection(source: "export interface A { a: }", code: "TS1110", column: 25),
  Rejection(source: "export interface A { a: number;; }", code: "TS1131", column: 32),
  Rejection(source: "export interface A { m( }", code: "TS1138", column: 25),
  Rejection(source: "export interface A { m(x: }", code: "TS1110", column: 27),
  Rejection(source: "export interface A { m():  }", code: "TS1110", column: 28),
  Rejection(source: "export interface A { m(x y): void }", code: "TS1005", column: 26),
  Rejection(source: "export interface A { m(x,): void }", code: "TS7006", column: 24),
  Rejection(source: "export interface A { m(,): void }", code: "TS1138", column: 24),
  Rejection(source: "export interface A { m(x?): void }", code: "TS7006", column: 24),
  Rejection(source: "export interface A { (x): void }", code: "TS7006", column: 23),
  Rejection(source: "export interface A { ():  }", code: "TS1110", column: 27),
  Rejection(source: "export interface A { new ():  }", code: "TS1110", column: 31),
  Rejection(source: "export interface A { new }", code: "TS7008", column: 22),
  Rejection(source: "export interface A { new? }", code: "TS7008", column: 22),
  Rejection(source: "export interface A { <T> }", code: "TS1005", column: 26),
  Rejection(source: "export interface A { [k: string]: }", code: "TS1110", column: 35),
  Rejection(source: "export interface A { get }", code: "TS7008", column: 22),
  Rejection(source: "export interface A { set }", code: "TS7008", column: 22),
  Rejection(source: "export interface A { get x }", code: "TS1005", column: 28),
  Rejection(source: "export interface A { readonly }", code: "TS7008", column: 22),
  Rejection(source: "export interface A { readonly; }", code: "TS7008", column: 22),
  Rejection(source: "export interface A { readonly new(): A }", code: "TS1024", column: 22),
  Rejection(source: "export interface A { readonly get x(): number }", code: "TS1131", column: 22),
  Rejection(source: "export interface A { public a: number }", code: "TS1070", column: 22),
  Rejection(source: "export interface A { private a: number }", code: "TS1070", column: 22),
  Rejection(source: "export interface A { protected a: number }", code: "TS1070", column: 22),
  Rejection(source: "export interface A { static a: number }", code: "TS1070", column: 22),
  Rejection(source: "export interface A { abstract a: number }", code: "TS1070", column: 22),
  Rejection(source: "export interface A { async a(): void }", code: "TS1070", column: 22),
  Rejection(source: "export interface A { declare a: number }", code: "TS1070", column: 22),
  Rejection(source: "export interface A { override a: number }", code: "TS1070", column: 22),
  Rejection(source: "export interface A { public readonly a: number }", code: "TS1070", column: 22),
  Rejection(source: "export interface A { readonly public a: number }", code: "TS1070", column: 31),
  Rejection(source: "export interface A { public public a: number }", code: "TS1070", column: 22),
  Rejection(source: "export interface A { static readonly a: number }", code: "TS1070", column: 22),
  Rejection(source: "export interface A { a = 1 }", code: "TS1131", column: 22),
  Rejection(source: "export interface A { m() {} }", code: "TS1005", column: 26),
  Rejection(source: "export interface A { m(): void {} }", code: "TS1005", column: 32),
  Rejection(source: "export interface A { #a: number }", code: "TS18016", column: 22),
  Rejection(source: "export interface A { ...a: number }", code: "TS1131", column: 22),
  Rejection(source: "export interface A { *m(): void }", code: "TS1131", column: 22),
  Rejection(source: "export interface A { a!: number }", code: "TS1131", column: 22),
  Rejection(source: "export interface A { a?!: number }", code: "TS1005", column: 24),
  Rejection(source: "export interface A { a: number |  }", code: "TS1110", column: 35),
  Rejection(source: "export interface A { a: unique symbol }", code: "TS1330", column: 22),
  Rejection(source: "export interface A { a?: unique symbol }", code: "TS1330", column: 22),
  Rejection(source: "export interface A { m(): unique symbol }", code: "TS1335", column: 27),
  Rejection(source: "export interface A { a: unique symbol[] }", code: "TS1005", column: 32),
  Rejection(source: "export interface A { a: (unique symbol) }", code: "TS1330", column: 22),
  Rejection(source: "export interface A { readonly [k: string]: unique symbol }", code: "TS1335", column: 44),
  Rejection(source: "export interface A { a(x: unique symbol): void }", code: "TS1335", column: 27),
  Rejection(source: "export interface A { a: typeof }", code: "TS1003", column: 32),
  Rejection(source: "export interface A { a: typeof x. }", code: "TS1003", column: 35),
  Rejection(source: "export interface A { 01: number }", code: "TS1121", column: 22),
  Rejection(source: "export interface A { a, b: number }", code: "TS7008", column: 22),
  Rejection(source: "export interface A { a; b: number }", code: "TS7008", column: 22),
  Rejection(source: "export interface A { a: number; b }", code: "TS7008", column: 33),
  Rejection(source: "export interface A { [a](x): void }", code: "TS7006", column: 26),
  Rejection(source: "export interface A { m?() }", code: "TS7010", column: 22),
  Rejection(source: "export interface A extends B, {}", code: "TS1009", column: 29),
  Rejection(source: "export interface A extends B C {}", code: "TS1005", column: 30),
  Rejection(source: "export interface A extends B | C {}", code: "TS1005", column: 30),
  Rejection(source: "export interface A extends B<> {}", code: "TS1099", column: 29),
  Rejection(source: "export interface A extends B<C,> {}", code: "TS1009", column: 31),
  Rejection(source: "export interface A extends B<C> D {}", code: "TS1005", column: 33),
  Rejection(source: "export interface A extends B.{}", code: "TS1003", column: 30),
  Rejection(source: "export interface A extends B. {}", code: "TS1003", column: 31),
  Rejection(source: "export interface A", code: "TS1005", column: 19),
  Rejection(source: "export interface A {", code: "TS1005", column: 21),
  Rejection(source: "export interface A { a: number", code: "TS1005", column: 31),
  Rejection(source: "export interface A }", code: "TS1005", column: 20),
  Rejection(source: "export type T = { a: unique symbol }", code: "TS1330", column: 19),
  Rejection(source: "export type T = { public a: number }", code: "TS1070", column: 19),
  Rejection(source: "let v: { a: unique symbol };", code: "TS1330", column: 10),
  Rejection(source: "let l: unique symbol = Symbol();", code: "TS1332", column: 5),
  Rejection(source: "var d: unique symbol;", code: "TS1332", column: 5),
  Rejection(source: "function f(p: unique symbol) {}", code: "TS1335", column: 15),
  Rejection(source: "export class C { readonly a: unique symbol = Symbol() }", code: "TS1331", column: 27),
  Rejection(source: "export class C { static a: unique symbol = Symbol() }", code: "TS1331", column: 25),
  Rejection(source: "export class C { a: unique symbol }", code: "TS1331", column: 18),
  Rejection(source: "export type U = unique symbol;", code: "TS1335", column: 17),
  Rejection(source: "export type U = Array<unique symbol>;", code: "TS1335", column: 23),
  Rejection(source: "export type U = unique;", code: "TS1110", column: 23),
  Rejection(source: "export type U = unique string;", code: "TS1005", column: 24),
  Rejection(source: "export type U = unique symbol[];", code: "TS1005", column: 24),
  Rejection(source: "export type U = unique (symbol);", code: "TS1005", column: 24),
  Rejection(source: "export type T = A<B,>;", code: "TS1009", column: 20),
  Rejection(source: "export type T = A<>;", code: "TS1099", column: 18),
  Rejection(source: "export interface I extends A<B,> {}", code: "TS1009", column: 31),
  Rejection(source: "export interface I extends A<> {}", code: "TS1099", column: 29),
  Rejection(source: "export interface I extends A<B> , {}", code: "TS1009", column: 33),
  Rejection(source: "export const x = f<A,>(1);", code: "TS1009", column: 21),
  Rejection(source: "export function f() { interface A { m( } return 1; }", code: "TS1138", column: 40),
  Rejection(source: "export interface A { a b }", code: "TS1131", column: 22),
  Rejection(source: "export interface A { m(): }", code: "TS1110", column: 27),
  Rejection(source: "export interface A { ]", code: "TS1131", column: 22),
  Rejection(source: "export interface A { , }", code: "TS1131", column: 22),
  Rejection(source: "export interface A { ; }", code: "TS1131", column: 22),
  Rejection(source: "export interface A { readonly m(): void }", code: "TS1024", column: 22),
  Rejection(source: "export interface A { readonly new (): A }", code: "TS1024", column: 22),
  Rejection(source: "export interface A { readonly a }", code: "TS7008", column: 31),
  Rejection(source: "export interface A { readonly readonly }", code: "TS7008", column: 31),
  Rejection(source: "export interface A { async m(): void }", code: "TS1070", column: 22),
  Rejection(source: "export interface A { public m(): void }", code: "TS1070", column: 22),
  Rejection(source: "export interface A { m(): void { } }", code: "TS1005", column: 32),
  Rejection(source: "export interface A { get<T> x(): number }", code: "TS1005", column: 29),
  Rejection(source: "export interface A { get x?(): number }", code: "TS1005", column: 27),
  Rejection(source: "export interface A { [k: boolean]: number }", code: "TS1268", column: 23),
  Rejection(source: "export interface A { public [k: string]: number }", code: "TS1071", column: 22),
  Rejection(source: "export interface A { static [k: string]: number }", code: "TS1071", column: 22),
  Rejection(source: "export interface A extends B & C {}", code: "TS1005", column: 30),
  Rejection(source: "export interface A extends B.<T> {}", code: "TS1003", column: 30),
  Rejection(source: "export interface A<T = > {}", code: "TS1110", column: 24),
  Rejection(source: "export interface A<out in T> {}", code: "TS1029", column: 24),
  Rejection(source: "export interface A;", code: "TS1005", column: 19),
  Rejection(source: "export type T = typeof;", code: "TS1003", column: 23),
  Rejection(source: "export type T = typeof 1;", code: "TS1003", column: 24),
  Rejection(source: "export type T = typeof a.;", code: "TS1003", column: 26),
  Rejection(source: "export type T = typeof a..b;", code: "TS1003", column: 26),
  Rejection(source: "export type T = typeof 'a';", code: "TS1003", column: 24),
  Rejection(source: "export type T = typeof a<>;", code: "TS1099", column: 25),
  Rejection(source: "export type T = typeof (a);", code: "TS1003", column: 24),
  Rejection(source: "export type T = typeof [a];", code: "TS1003", column: 24),
  Rejection(source: "export type T = typeof a.#b;", code: "TS18016", column: 26),
  Rejection(source: "export type T = typeof this.#a;", code: "TS18016", column: 29),
  Rejection(source: "export type T = keyof;", code: "TS1110", column: 22),
  Rejection(source: "export type T = unique a;", code: "TS1005", column: 24),
  Rejection(source: "export type T = unique symbol[];", code: "TS1005", column: 24),
  Rejection(source: "export type T = unique symbol | string;", code: "TS1335", column: 17),
  Rejection(source: "export function f(x: unique symbol): void {}", code: "TS1335", column: 22),
  Rejection(source: "export let a: unique symbol[];", code: "TS1005", column: 22),
  Rejection(source: "export const a: { b: unique symbol } = null as any;", code: "TS1330", column: 19),
  Rejection(source: "export interface A { [k: 'a']: number }", code: "TS1337", column: 23),
  Rejection(source: "export interface A { [k: 1]: number }", code: "TS1337", column: 23),
  Rejection(source: "export interface A { [k: this]: number }", code: "TS1337", column: 23),
  Rejection(source: "export type T = { [k: 'a']: number };", code: "TS1337", column: 20),
  Rejection(source: "export interface A<const T> {}", code: "TS1277", column: 20),
  Rejection(source: "export type T<const U> = U;", code: "TS1277", column: 15),
  Rejection(source: "export interface A { [k: string[]]: number }", code: "TS1268", column: 23),
  Rejection(source: "export interface A { [k: string | boolean]: number }", code: "TS1268", column: 23),
  Rejection(source: "export interface A { [k: true]: number }", code: "TS1268", column: 23),
  Rejection(source: "export interface A { [k: null]: number }", code: "TS1268", column: 23),
  Rejection(source: "export interface A { [k: [string]]: number }", code: "TS1268", column: 23),
  Rejection(source: "export interface A { [k: () => void]: number }", code: "TS1268", column: 23),
  Rejection(source: "export interface A { [k: {a: 1}]: number }", code: "TS1268", column: 23),
  Rejection(source: "export interface A { [k: readonly string[]]: number }", code: "TS1268", column: 23),
  Rejection(source: "export type T = { [k: number[]]: number };", code: "TS1268", column: 20),
  Rejection(source: "export interface A { [k: Missing]: number }", code: "TS1268", column: 23),
  Rejection(source: "export class C {} export interface A { [k: C]: number }", code: "TS1268", column: 41),
  Rejection(source: "export type Wat<T extends string> = { [x: T]: string };", code: "TS1337", column: 40),
  Rejection(source: "export enum E { A } export interface A { [k: E]: number }", code: "TS1337", column: 43),
  Rejection(source: "export interface A<T> { [k: T]: number }", code: "TS1337", column: 26),
  Rejection(source: "export interface A { [k: boolean] }", code: "TS1268", column: 23),
  Rejection(source: "export interface A { [k: RegExp] }", code: "TS1268", column: 23),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert emitted(row.source) == "emit error", row.source
}

for source in [
  "type S = string; export interface A { [k: S]: number }",
  "export interface A { [k: S]: number } type S = string;",
  "export interface A { [k: `a" + "$" + "{string}`]: number }",
  "declare const s: string; export interface A { [k: typeof s]: number }",
  "export interface A { [k: string]: number }",
  "export interface A { [k: number]: number }",
  "export interface A { [k: symbol]: number }",
] {
  assert parse(source).diagnostics.is_empty(), source
  assert emitted(source) != "emit error", source
}
assert first_error("type S = string; export interface A { [k: S] }").code == "TS7062"

## The member forms keep their shape for the checker lane, which reports Unsupported for any it cannot decide.
let any_type = model.NamedType(["any"], [])
let number_ref = model.TypeRef(name: "number", argument: "")
let void_type = model.NamedType(["void"], [])
let number_type = model.NamedType(["number"], [])
let shaped = parse("export interface A<T> extends B<T>, C.D { readonly a: number; m?<U>(x: U, y?: number): void; get g(): number; set g(v: number); readonly [k: string]: number; [j: number]: T[]; 'q-r': typeof x.y<string>; [Symbol.iterator](): void }")
assert shaped.diagnostics.is_empty() and shaped.statements.len() == 1
if let .TemplateInterface(template) = shaped.statements[0].kind {
  assert template.exported and template.parameters == [model.TypeParameter(name: "T", constraint: null, fallback: null, modifiers: [])]
  assert template.bases == [model.NamedType(["B"], [.NamedType(["T"], [])]), model.NamedType(["C", "D"], [])]
  assert template.members[0] == .ReadonlyMember(.RequiredProperty(model.Property("a", number_ref)))
  let optional = model.Signature(
    exported: false,
    type_parameters: [model.TypeParameter(name: "U", constraint: null, fallback: null, modifiers: [])],
    parameters: [model.Parameter("x", .RequiredParameter, .NamedType(["U"], [])), model.Parameter("y", .OptionalParameter, number_type)],
    result: void_type,
  )
  assert template.members[1] == .OptionalMethod("m", optional)
  let getter = model.Signature(exported: false, type_parameters: [], parameters: [], result: number_type)
  let setter = model.Signature(exported: false, type_parameters: [], parameters: [model.Parameter("v", .RequiredParameter, number_type)], result: any_type)
  assert template.members[2] == .Accessor("g", true, getter)
  assert template.members[3] == .Accessor("g", false, setter)
  assert template.members[4] == .ReadonlyMember(.IndexMember(model.IndexSignature("k", model.TypeRef(name: "string", argument: ""), [number_ref])))
  assert template.members[5] == .TypedIndex("j", number_type, .ArrayType(.NamedType(["T"], [])))
  assert template.members[6] == .TypedProperty("q-r", false, .TypeQuery(["x", "y"], [.NamedType(["string"], [])]))
  assert template.members[7] == .ComputedMethod(["Symbol", "iterator"], false, model.Signature(exported: false, type_parameters: [], parameters: [], result: void_type))
  assert template.members.len() == 8
} else { exit 1 }

## The earlier shapes are unchanged.
let plain = parse("interface Env { optional?: string; name: string }")
assert plain.diagnostics.is_empty() and plain.statements[0].kind is .AmbientInterface(_)
let required = parse("export interface Point { x: number; y: number }")
assert required.statements[0].kind is .Interface(_)

## An untyped parameter, a member without a type and a method without a return type are implicit any, which tsc reports under strict.
for row in [
  Rejection(source: "export interface A { m(x): void }", code: "TS7006", column: 24),
  Rejection(source: "export interface A { m(...x): void }", code: "TS7019", column: 24),
  Rejection(source: "export interface A { a }", code: "TS7008", column: 22),
  Rejection(source: "export interface A { m() }", code: "TS7010", column: 22),
] {
  let failure = first_error(row.source)
  assert failure.category == .Semantic and failure.code == row.code and failure.span.start == row.column - 1, row.source
}
assert first_error("export interface A { a: number b: string }").category == .Syntax
assert first_error("export interface A { m(x y): void }").code == "TS1005"

## Entry interface declarations with method, readonly or variance members check in checked operations, while bundling still refuses them and an interface declared inside a function body stays unsupported.
let config = p"tests/project/tsconfig.json".read_text()?
for text in [
  "export interface A { m(): void }\nexport const n = 1;",
  "interface A { readonly a: number }\nexport const n = 1;",
  "export interface A<in T> { a: T }\nexport const n = 1;",
] {
  for operation in [program.Check, program.CheckedEmit] {
    let result = program.compile({"main.ts": text, "tsconfig.json": config, "ambient.d.ts": ""}, operation)
    assert result.diagnostics.is_empty(), text
  }
  for operation in [program.Bundle, program.CheckedBundle] {
    let result = program.compile({"main.ts": text, "tsconfig.json": config, "ambient.d.ts": ""}, operation)
    assert result.artifacts.is_empty() and result.bundle == "", text
    assert result.diagnostics[0].category == .Unsupported, text
  }
}
for operation in [program.Check, program.CheckedEmit, program.Bundle, program.CheckedBundle] {
  let result = program.compile({"main.ts": "export function f() { interface L { a: number } return 1; }\nexport const n = f();", "tsconfig.json": config, "ambient.d.ts": ""}, operation)
  assert result.artifacts.is_empty() and result.bundle == "", "local interface"
  assert result.diagnostics[0].category == .Unsupported, "local interface"
}

## Forms the grammar accepts but this slice cannot print or decide stay Unsupported.
for source in [
  "export interface A { 1e3: number }",
  "export interface A { 9007199254740993: number }",
  "export interface A { 0.0000001: number }",
  "export interface A { 1.00000000000000001: number }",
] {
  assert first_error(source).category == .Unsupported, source
  assert emitted(source) == "emit error", source
}

## A quoted type member key with an escape decodes like tsc and erases with its interface.
for source in ["export interface A { 'a\\n': number }"] {
  let parsed = parse(source)
  assert parsed.diagnostics.is_empty(), source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == "export {};", source } else { assert false, source }
}

## A getter with a setter, method overloads and index signatures with different keys are not duplicates.
for source in [
  "export interface A { get x(): number; set x(v: number) }",
  "export interface A { m(): void; m(): void }",
  "export interface A { [k: string]: number; [k: number]: number }",
  "export interface A { [k: string | 'a']: number }",
  "export interface A { [k: string | number]: number }",
] {
  assert emitted(source) == "export {};", source
}

## Imports that only type positions use are elided, as tsc elides them, and a file left without a value statement keeps `export {};`.
type Printed = {source: Str, code: Str}
for row in [
  Printed(source: "import { X } from \"./dep\";\nexport interface A { m(): X }", code: "export {};"),
  Printed(source: "import { x } from \"./dep\";\nexport interface A { a: typeof x }", code: "export {};"),
  Printed(source: "import { x } from \"./dep\";\nexport type T = typeof x;", code: "export {};"),
  Printed(source: "import { X } from \"./dep\";\nexport interface A extends X {}", code: "export {};"),
  Printed(source: "import { X } from \"./dep\";\nexport default interface A { a: X }", code: "export {};"),
  Printed(source: "import d from \"./dep\";\nexport interface A { a: typeof d }", code: "export {};"),
  Printed(source: "import * as d from \"./dep\";\nexport interface A { a: typeof d.x }", code: "export {};"),
  Printed(source: "import { x } from \"./dep\";\nexport interface A { a: typeof x }\nexport const n = 1;", code: "export const n = 1;"),
  Printed(source: "import { X } from \"./dep\";\nexport const n = 1;", code: "export const n = 1;"),
  Printed(source: "import { x, y } from \"./dep\";\nexport interface A { a: typeof x }\nexport const z = y;", code: "import { y } from \"./dep.js\";\nexport const z = y;"),
  Printed(source: "import { x } from \"./dep\";\nexport interface A { a: typeof x }\nexport function f() { return x; }", code: "import { x } from \"./dep.js\";\nexport function f() { return x; }"),
  Printed(source: "import \"./dep\";\nexport interface A { a: number }", code: "import \"./dep\";"),
] {
  assert emitted(row.source) == row.code, row.source
}

## `declare` before a line break is an identifier, so the declaration after it is not erased.
for row in [
  Printed(source: "let declare = 1;\ndeclare\ninterface X {}\nexport { declare };", code: "let declare = 1;\ndeclare;\nexport { declare };"),
  Printed(source: "let declare = 1;\ndeclare\nconst x = 1;\nexport { declare };", code: "let declare = 1;\ndeclare;\nconst x = 1;\nexport { declare };"),
  Printed(source: "declare\nfunction f() {}\nexport {};", code: "declare;\nfunction f() { }\nexport {};"),
] {
  assert parse(row.source).diagnostics.is_empty(), row.source
  assert emitted(row.source) == row.code, row.source
}

## A loose signature with an unannotated binding pattern or capitalized name erases with TS7006.
for row in [
  Printed(source: "export type T = ({ a }) => void;", code: "export {};"),
  Printed(source: "export type T = (Value) => void;", code: "export {};"),
  Printed(source: "export declare function f({ a }): void;", code: "export {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "members.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS7006", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## Interfaces with thousands of members parse in linear time.
var wide = "export interface Wide {"
for index in range(3000) { wide += f" m{index}(x: number): void; p{index}?: string;" }
assert emitted(wide + " }") == "export {};"

print "members tests passed"
