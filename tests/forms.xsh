## Statement, expression, class and declaration forms compared with tsc 7.1.2 (strict, target and module esnext, comments removed).
use src.core.model
use src.emit.printer
use src.parser.parser

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text:))
}

pure parse_tsx(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "forms.tsx", text:))
}

## Each source is a module, and its output has the tokens tsc prints.
type Form = {source: Str, code: Str}
for row in [
  Form(source: "for (let of = 0; of < 3; of++) {}\nexport {};\n", code: "for (let of = 0; of < 3; of++) { }\nexport {};"),
  Form(source: "for (k in f(), o) {}\nexport {};\n", code: "for (k in f(), o) { }\nexport {};"),
  Form(source: "while (a, b) { break; }\nexport {};\n", code: "while (a, b) { break; }\nexport {};"),
  Form(source: "do { } while (a, b);\nexport {};\n", code: "do { } while (a, b);\nexport {};"),
  Form(source: "function q() { return a, b; }\nexport {};\n", code: "function q() { return a, b; }\nexport {};"),
  Form(source: "(a) = 1;\nexport {};\n", code: "(a) = 1;\nexport {};"),
  Form(source: "(a as any) = 1;\nexport {};\n", code: "a = 1;\nexport {};"),
  Form(source: "a!.x = 1;\nexport {};\n", code: "a.x = 1;\nexport {};"),
  Form(source: "(a.b as any) = 1;\nexport {};\n", code: "a.b = 1;\nexport {};"),
  Form(source: "switch (f(), a) { case (f(), b): break; }\nexport {};\n", code: "switch (f(), a) { case (f(), b): break; }\nexport {};"),
  Form(source: "switch (a) { case f(), b: }\nexport {};\n", code: "switch (a) { case f(), b: }\nexport {};"),
  Form(source: "a, b;\nexport {};\n", code: "a, b;\nexport {};"),
  Form(source: "throw_: { }\nexport {};\n", code: "throw_: { }\nexport {};"),
  Form(source: "a++, b++;\nexport {};\n", code: "a++, b++;\nexport {};"),
  Form(source: "void f(), f();\nexport {};\n", code: "void f(), f();\nexport {};"),
  Form(source: "[a, b] = [b, a];\nexport {};\n", code: "[a, b] = [b, a];\nexport {};"),
  Form(source: "({ a, b } = o);\nexport {};\n", code: "({ a, b } = o);\nexport {};"),
  Form(source: "for ([a, b] of o) {}\nexport {};\n", code: "for ([a, b] of o) { }\nexport {};"),
  Form(source: "for ({ a, b } of o) {}\nexport {};\n", code: "for ({ a, b } of o) { }\nexport {};"),
  Form(source: "[a = 1, ...b] = o;\nexport {};\n", code: "[a = 1, ...b] = o;\nexport {};"),
  Form(source: "[a, , b] = o;\nexport {};\n", code: "[a, , b] = o;\nexport {};"),
  Form(source: "({ a: b, ...c } = o);\nexport {};\n", code: "({ a: b, ...c } = o);\nexport {};"),
  Form(source: "({ a = 1, b: [c] } = o);\nexport {};\n", code: "({ a = 1, b: [c] } = o);\nexport {};"),
  Form(source: "[a.x, a[0]] = o;\nexport {};\n", code: "[a.x, a[0]] = o;\nexport {};"),
  Form(source: "({ a: a.x, \"k\": b, 1: c, [k]: a } = o);\nexport {};\n", code: "({ a: a.x, \"k\": b, 1: c, [k]: a } = o);\nexport {};"),
  Form(source: "const h1 = [1, , 2];\nexport {};\n", code: "const h1 = [1, , 2];\nexport {};"),
  Form(source: "const h2 = [, ];\nexport {};\n", code: "const h2 = [,];\nexport {};"),
  Form(source: "const h3 = [a, ,];\nexport {};\n", code: "const h3 = [a, ,];\nexport {};"),
  Form(source: "class A { constructor(private x: number) { } }\nexport {};\n", code: "class A { x; constructor(x) { this.x = x; } }\nexport {};"),
  Form(source: "class A { constructor(readonly x: number, public y = 1) { f(); } }\nexport {};\n", code: "class A { x; y; constructor(x, y = 1) { this.x = x; this.y = y; f(); } }\nexport {};"),
  Form(source: "class B { } class A extends B { constructor(private x: number) { super(); f(); } }\nexport {};\n", code: "class B { }\nclass A extends B { x; constructor(x) { super(); this.x = x; f(); } }\nexport {};"),
  Form(source: "class A { #x = 1; m() { return this.#x; } }\nexport {};\n", code: "class A { #x = 1; m() { return this.#x; } }\nexport {};"),
  Form(source: "class A { #m() { } static #s = 1; get #g() { return 1; } n() { this.#m(); return A.#s; } }\nexport {};\n", code: "class A { #m() { } static #s = 1; get #g() { return 1; } n() { this.#m(); return A.#s; } }\nexport {};"),
  Form(source: "class A { #x; h(o: any) { return #x in o; } }\nexport {};\n", code: "class A { #x; h(o) { return #x in o; } }\nexport {};"),
  Form(source: "class A { async m() { await f(); } }\nexport {};\n", code: "class A { async m() { await f(); } }\nexport {};"),
  Form(source: "class A { async *g() { yield 1; } }\nexport {};\n", code: "class A { async *g() { yield 1; } }\nexport {};"),
  Form(source: "class A { *g() { yield* f(); } }\nexport {};\n", code: "class A { *g() { yield* f(); } }\nexport {};"),
  Form(source: "class A { static async m() { } }\nexport {};\n", code: "class A { static async m() { } }\nexport {};"),
  Form(source: "class A { static *g() { yield; } }\nexport {};\n", code: "class A { static *g() { yield; } }\nexport {};"),
  Form(source: "class A { *[Symbol.iterator]() { } }\nexport {};\n", code: "class A { *[Symbol.iterator]() { } }\nexport {};"),
  Form(source: "function* g() { yield 1; const x = yield a; }\nexport {};\n", code: "function* g() { yield 1; const x = yield a; }\nexport {};"),
  Form(source: "async function* g() { yield 1; yield* f(); }\nexport {};\n", code: "async function* g() { yield 1; yield* f(); }\nexport {};"),
  Form(source: "const g = function* () { yield; };\nexport {};\n", code: "const g = function* () { yield; };\nexport {};"),
  Form(source: "const u = { *g() { yield 1; }, async *h() { yield 2; } };\nexport {};\n", code: "const u = { *g() { yield 1; }, async *h() { yield 2; } };\nexport {};"),
  Form(source: "abstract class A { }\nexport {};\n", code: "class A { }\nexport {};"),
  Form(source: "abstract class A { abstract m(): void; abstract x: number; n() { } }\nexport {};\n", code: "class A { n() { } }\nexport {};"),
  Form(source: "export abstract class A { protected abstract m(): void; }\nexport {};\n", code: "export class A { }"),
  Form(source: "class A { accessor x = 1; }\nexport {};\n", code: "class A { accessor x = 1; }\nexport {};"),
  Form(source: "class A { static { f(); } }\nexport {};\n", code: "class A { static { f(); } }\nexport {};"),
  Form(source: "class A { [k: string]: any; }\nexport {};\n", code: "class A { }\nexport {};"),
  Form(source: "class A { declare x: number; }\nexport {};\n", code: "class A { }\nexport {};"),
  Form(source: "abstract class H { abstract p1: number; declare abstract p2: number; }\nexport {};\n", code: "class H { }\nexport {};"),
  Form(source: "enum E { A, B = 2, C = \"x\" }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = 0] = \"A\"; E[E[\"B\"] = 2] = \"B\"; E[\"C\"] = \"x\"; })(E || (E = {}));\nexport {};"),
  Form(source: "const enum E { A }\nexport {};\n", code: "export {};"),
  Form(source: "export enum E { A = 1 << 2, B }\nexport {};\n", code: "export var E;\n(function (E) { E[E[\"A\"] = 4] = \"A\"; E[E[\"B\"] = 5] = \"B\"; })(E || (E = {}));"),
  Form(source: "declare namespace N { const x: number; }\nexport {};\n", code: "export {};"),
  Form(source: "declare module \"m\" { export const x: number; }\nexport {};\n", code: "export {};"),
  Form(source: "const s = a satisfies any;\nexport {};\n", code: "const s = a;\nexport {};"),
  Form(source: "const m = import.meta.url;\nexport {};\n", code: "const m = import.meta.url;\nexport {};"),
  Form(source: "const d = import(\"m\");\nexport {};\n", code: "const d = import(\"m\");\nexport {};"),
  Form(source: "await f();\nexport {};\n", code: "await f();\nexport {};"),
  Form(source: "f`x`;\nexport {};\n", code: "f `x`;\nexport {};"),
  Form(source: "f`x\u{24}{a}y`;\nexport {};\n", code: "f `x\u{24}{a}y`;\nexport {};"),
  Form(source: "a.b`x`;\nexport {};\n", code: "a.b `x`;\nexport {};"),
  Form(source: "f<number>`x`;\nexport {};\n", code: "f `x`;\nexport {};"),
  Form(source: "const t = <any>a;\nexport {};\n", code: "const t = a;\nexport {};"),
  Form(source: "label: for (;;) { break label; }\nexport {};\n", code: "label: for (; ; ) { break label; }\nexport {};"),
  Form(source: "function o1(): void; function o1(x?: number) { }\nexport {};\n", code: "function o1(x) { }\nexport {};"),
  Form(source: ";\nexport {};\n", code: ";\nexport {};"),
  Form(source: "function f1() {};\nexport {};\n", code: "function f1() { }\n;\nexport {};"),
  Form(source: "export default async function () { }\nexport {};\n", code: "export default async function () { }"),
  Form(source: "export default function* () { }\nexport {};\n", code: "export default function* () { }"),
  Form(source: "export default class { }\nexport {};\n", code: "export default class { }"),
  Form(source: "export default abstract class Q { }\nexport {};\n", code: "export default class Q { }"),
  Form(source: "let x: typeof a;\nexport {};\n", code: "let x;\nexport {};"),
  Form(source: "type T1 = -1 | 1n;\nexport {};\n", code: "export {};"),
  Form(source: "type T2 = import(\"m\").T;\nexport {};\n", code: "export {};"),
  Form(source: "debugger;\nexport {};\n", code: "debugger;\nexport {};"),
  Form(source: "new f;\nexport {};\n", code: "new f;\nexport {};"),
  Form(source: "new f.a();\nexport {};\n", code: "new f.a();\nexport {};"),
  Form(source: "const r = a ?? (b || c);\nexport {};\n", code: "const r = a ?? (b || c);\nexport {};"),
  Form(source: "a ||= b; a &&= b; a ??= b;\nexport {};\n", code: "a ||= b;\na &&= b;\na ??= b;\nexport {};"),
  Form(source: "a **= 2;\nexport {};\n", code: "a **= 2;\nexport {};"),
  Form(source: "const big = 0xFFn;\nexport {};\n", code: "const big = 0xffn;\nexport {};"),
  Form(source: "var v1 = 1, v2;\nexport {};\n", code: "var v1 = 1, v2;\nexport {};"),
  Form(source: "if (a) f(); else if (b) c(); else { }\nexport {};\n", code: "if (a) f(); else if (b) c(); else { }\nexport {};"),
  Form(source: "try { } catch { } finally { }\nexport {};\n", code: "try { } catch { } finally { }\nexport {};"),
  Form(source: "const { x: { y: z } = {}, ...rest } = o;\nexport {};\n", code: "const { x: { y: z } = {}, ...rest } = o;\nexport {};"),
  Form(source: "const fn = async (x: number) => { await x; };\nexport {};\n", code: "const fn = async (x) => { await x; };\nexport {};"),
  Form(source: "using q1 = f();\nexport {};\n", code: "using q1 = f();\nexport {};"),
  Form(source: "await using q2 = f();\nexport {};\n", code: "await using q2 = f();\nexport {};"),
  Form(source: "const re = /a[/]b/gi;\nexport {};\n", code: "const re = /a[/]b/gi;\nexport {};"),
  Form(source: "({ get x() { return 1; }, set x(v) { } });\nexport {};\n", code: "({ get x() { return 1; }, set x(v) { } });\nexport {};"),
  Form(source: "class A { get x() { return 1; } set x(v: any) { } }\nexport {};\n", code: "class A { get x() { return 1; } set x(v) { } }\nexport {};"),
  Form(source: "@f class A { }\nexport {};\n", code: "@f class A { }\nexport {};"),
  Form(source: "class A { @f m() { } }\nexport {};\n", code: "class A { @f m() { } }\nexport {};"),
  Form(source: "class A<T> { constructor(x: T); constructor(x: any) { } }\nexport {};\n", code: "class A { constructor(x) { } }\nexport {};"),
  Form(source: "import type { Z } from \"z\"; let z: Z;\nexport {};\n", code: "let z;\nexport {};"),
  Form(source: "import { type Z, w } from \"z\"; w;\nexport {};\n", code: "import { w } from \"z\";\nw;"),
  Form(source: "function th(this: any) { }\nexport {};\n", code: "function th() { }\nexport {};"),
  Form(source: "function as(x: any): asserts x is string { }\nexport {};\n", code: "function as(x) { }\nexport {};"),
  Form(source: "class A { static x = 1; static { this.x = 2; } }\nexport {};\n", code: "class A { static x = 1; static { this.x = 2; } }\nexport {};"),
  Form(source: "function nt() { return new.target; }\nexport {};\n", code: "function nt() { return new.target; }\nexport {};"),
  Form(source: "a?.b?.[c]?.(1);\nexport {};\n", code: "a?.b?.[c]?.(1);\nexport {};"),
  Form(source: "a!;\nexport {};\n", code: "a;\nexport {};"),
  Form(source: "a?.b!.c;\nexport {};\n", code: "a?.b.c;\nexport {};"),
  Form(source: "delete a.b, void 0;\nexport {};\n", code: "delete a.b, void 0;\nexport {};"),
  Form(source: "declare const p1: any, p2: any;\nexport {};\n", code: "export {};"),
  Form(source: "declare let p3: any, p4: any;\nexport {};\n", code: "export {};"),
  Form(source: "declare function df(): void;\nexport {};\n", code: "export {};"),
  Form(source: "declare class DC { x: number; }\nexport {};\n", code: "export {};"),
  Form(source: "declare enum DE { A }\nexport {};\n", code: "export {};"),
  Form(source: "declare global { var gx: number; }\nexport {};\n", code: "export {};"),
  Form(source: "(a) += 1; (a!) = 1; a.b! = 2;\nexport {};\n", code: "(a) += 1;\n(a) = 1;\na.b = 2;\nexport {};"),
  Form(source: "a = 1, b = 2;\nexport {};\n", code: "a = 1, b = 2;\nexport {};"),
  Form(source: "const c1 = (yield_ as any);\nexport {};\n", code: "const c1 = yield_;\nexport {};"),
  Form(source: "function* g() { const x = (yield) + 1; a = yield; f(yield, yield 1); [yield]; }\nexport {};\n", code: "function* g() { const x = (yield) + 1; a = yield; f(yield, yield 1); [yield]; }\nexport {};"),
  Form(source: "function* g() { return yield* yield a; }\nexport {};\n", code: "function* g() { return yield* yield a; }\nexport {};"),
  Form(source: "function* g() { yield (a as any); (yield a) as any; (yield a)!; (yield a).b; }\nexport {};\n", code: "function* g() { yield a; (yield a); (yield a); (yield a).b; }\nexport {};"),
  Form(source: "function* g() { yield\na; }\nexport {};\n", code: "function* g() { yield; a; }\nexport {};"),
  Form(source: "function* g() { const q = () => 1; yield q; }\nexport {};\n", code: "function* g() { const q = () => 1; yield q; }\nexport {};"),
  Form(source: "function* g() { a ? yield : yield 1; }\nexport {};\n", code: "function* g() { a ? yield : yield 1; }\nexport {};"),
  Form(source: "function o2(): void\nfunction o2(x?: number): void\nfunction o2(x?: any) { }\nexport {};\n", code: "function o2(x) { }\nexport {};"),
  Form(source: "export function o8(): void; export function o8(x?: any) { }\nexport {};\n", code: "export function o8(x) { }"),
  Form(source: "export function o9(): void; function o9(x?: any) { }\nexport {};\n", code: "function o9(x) { }\nexport {};"),
  Form(source: "class A { *'a'() { } *1() { } static async *[k]() { } }\nexport {};\n", code: "class A { *'a'() { } *1() { } static async *[k]() { } }\nexport {};"),
  Form(source: "({ *[k]() { }, async *'q'() { }, *1() { } });\nexport {};\n", code: "({ *[k]() { }, async *'q'() { }, *1() { } });\nexport {};"),
  Form(source: "export default function* named() { yield named; }\nexport {};\n", code: "export default function* named() { yield named; }"),
  Form(source: "export default function () { }\n(f);\nexport {};\n", code: "export default function () { }\n(f);"),
  Form(source: "export default async function n2<T>(x: T): Promise<void> { }\nexport {};\n", code: "export default async function n2(x) { }"),
  Form(source: "export default function () { } f();\nexport {};\n", code: "export default function () { }\nf();"),
  Form(source: "a.b.c`x\u{24}{b}y\u{24}{c}`;\nexport {};\n", code: "a.b.c `x\u{24}{b}y\u{24}{c}`;\nexport {};"),
  Form(source: "new f`x`;\nexport {};\n", code: "new f `x`;\nexport {};"),
  Form(source: "new (f`x`)();\nexport {};\n", code: "new (f `x`)();\nexport {};"),
  Form(source: "new f`x`(1);\nexport {};\n", code: "new f `x`(1);\nexport {};"),
  Form(source: "f`\\u`;\nexport {};\n", code: "f `\\u`;\nexport {};"),
  Form(source: "f`x``y`;\nexport {};\n", code: "f `x` `y`;\nexport {};"),
  Form(source: "f<any>`x`.y;\nexport {};\n", code: "f `x`.y;\nexport {};"),
  Form(source: "(a as any)`x`;\nexport {};\n", code: "a `x`;\nexport {};"),
  Form(source: "import.meta;\nexport {};\n", code: "import.meta;\nexport {};"),
  Form(source: "import.meta.env.X;\nexport {};\n", code: "import.meta.env.X;\nexport {};"),
  Form(source: "new (import('m'))();\nexport {};\n", code: "new (import('m'))();\nexport {};"),
  Form(source: "import('m').then(f);\nexport {};\n", code: "import('m').then(f);\nexport {};"),
  Form(source: "import('m', { with: { a: 'b' } });\nexport {};\n", code: "import('m', { with: { a: 'b' } });\nexport {};"),
  Form(source: "await import('m');\nexport {};\n", code: "await import('m');\nexport {};"),
  Form(source: "<any>a.b;\nexport {};\n", code: "a.b;\nexport {};"),
  Form(source: "(<any>a).b;\nexport {};\n", code: "a.b;\nexport {};"),
  Form(source: "-<any>a;\nexport {};\n", code: "-a;\nexport {};"),
  Form(source: "<any>-a;\nexport {};\n", code: "-a;\nexport {};"),
  Form(source: "<any>a + 1;\nexport {};\n", code: "a + 1;\nexport {};"),
  Form(source: "<const>[a];\nexport {};\n", code: "[a];\nexport {};"),
  Form(source: "<any>f(1);\nexport {};\n", code: "f(1);\nexport {};"),
  Form(source: "const z1 = <T>(x: T) => x;\nexport {};\n", code: "const z1 = (x) => x;\nexport {};"),
  Form(source: "typeof <any>a;\nexport {};\n", code: "typeof a;\nexport {};"),
  Form(source: "(<any>a) = 1;\nexport {};\n", code: "a = 1;\nexport {};"),
  Form(source: "a satisfies any as any;\nexport {};\n", code: "a;\nexport {};"),
  Form(source: "(a satisfies any).b;\nexport {};\n", code: "a.b;\nexport {};"),
  Form(source: "[...a, , b];\nexport {};\n", code: "[...a, , b];\nexport {};"),
  Form(source: "[,];\nexport {};\n", code: "[,];\nexport {};"),
  Form(source: "[, ,];\nexport {};\n", code: "[, ,];\nexport {};"),
  Form(source: "[a, , ];\nexport {};\n", code: "[a, ,];\nexport {};"),
  Form(source: "0XFFn;\nexport {};\n", code: "0xffn;\nexport {};"),
  Form(source: "debugger; debugger\nexport {};\n", code: "debugger;\ndebugger;\nexport {};"),
  Form(source: "for (k in b, c) {}\nexport {};\n", code: "for (k in b, c) { }\nexport {};"),
  Form(source: "throw a, b;\nexport {};\n", code: "throw a, b;\nexport {};"),
  Form(source: "if (a, b) f();\nexport {};\n", code: "if (a, b) f();\nexport {};"),
  Form(source: "() => { ; };\nexport {};\n", code: "() => { ; };\nexport {};"),
  Form(source: "export function* eg() { yield 1; }\nexport {};\n", code: "export function* eg() { yield 1; }"),
  Form(source: "export const eg2 = async function* () { };\nexport {};\n", code: "export const eg2 = async function* () { };"),
  Form(source: "function* g() { for (const x of yield) { } }\nexport {};\n", code: "function* g() { for (const x of yield) { } }\nexport {};"),
  Form(source: "function* g() { yield /a/; yield [1]; yield `t`; yield { a: 1 }; yield !a; yield typeof a; yield () => 1; yield async () => 1; yield function () { }; yield new f; }\nexport {};\n", code: "function* g() { yield /a/; yield [1]; yield `t`; yield { a: 1 }; yield !a; yield typeof a; yield () => 1; yield async () => 1; yield function () { }; yield new f; }\nexport {};"),
  Form(source: "async function ag() { for await (const x of f()) yield_; }\nexport {};\n", code: "async function ag() { for await (const x of f()) yield_; }\nexport {};"),
  Form(source: "class B { } class A extends B { constructor(private x: number) { f(); super(); f(); } }\nexport {};\n", code: "class B { }\nclass A extends B { x; constructor(x) { f(); super(); this.x = x; f(); } }\nexport {};"),
  Form(source: "class A { z = 1; constructor(public x: number, readonly w?: string) { 'use asm'; f(x); } m() { } }\nexport {};\n", code: "class A { x; w; z = 1; constructor(x, w) { 'use asm'; this.x = x; this.w = w; f(x); } m() { } }\nexport {};"),
  Form(source: "class A { constructor(x: number); constructor(private x: any) { } }\nexport {};\n", code: "class A { x; constructor(x) { this.x = x; } }\nexport {};"),
  Form(source: "class A { constructor(readonly, x: any) { } }\nexport {};\n", code: "class A { constructor(readonly, x) { } }\nexport {};"),
  Form(source: "const c5 = class { constructor(private x: number) { } };\nexport {};\n", code: "const c5 = class { x; constructor(x) { this.x = x; } };\nexport {};"),
  Form(source: "class A { get #x() { return 1; } set #x(v) { } m() { this.#x = 2; this.#x++; } }\nexport {};\n", code: "class A { get #x() { return 1; } set #x(v) { } m() { this.#x = 2; this.#x++; } }\nexport {};"),
  Form(source: "class A { #x = 1; m() { class C { #y = 2; n(a: A) { return a.#x + this.#y; } } } }\nexport {};\n", code: "class A { #x = 1; m() { class C { #y = 2; n(a) { return a.#x + this.#y; } } } }\nexport {};"),
  Form(source: "class A { static async *#g() { } }\nexport {};\n", code: "class A { static async *#g() { } }\nexport {};"),
  Form(source: "class A { readonly #x: number = 1; static readonly #y = 2; }\nexport {};\n", code: "class A { #x = 1; static #y = 2; }\nexport {};"),
  Form(source: "class A { #x = 1; m() { return new this.#x(); } }\nexport {};\n", code: "class A { #x = 1; m() { return new this.#x(); } }\nexport {};"),
  Form(source: "class A { #x = f; m() { this.#x`t`; this.#x(1); this.#x[0]; return () => this.#x; } }\nexport {};\n", code: "class A { #x = f; m() { this.#x `t`; this.#x(1); this.#x[0]; return () => this.#x; } }\nexport {};"),
  Form(source: "export default abstract class Q { abstract get x(): number; abstract set x(v: number); }\nexport {};\n", code: "export default class Q { }"),
  Form(source: "abstract class A { abstract m(): void; abstract m(x: number): void; abstract o?(): void; }\nexport {};\n", code: "class A { }\nexport {};"),
  Form(source: "abstract class A { abstract readonly x: number; abstract accessor y: number; readonly abstract z: number }\nexport {};\n", code: "class A { }\nexport {};"),
  Form(source: "function g3() { abstract class L { abstract m(): void } return L; }\nexport {};\n", code: "function g3() { class L { } return L; }\nexport {};"),
  Form(source: "abstract class A { abstract; abstract2 = 1 }\nexport {};\n", code: "class A { abstract; abstract2 = 1; }\nexport {};"),
  Form(source: "class A { static accessor y: number; accessor #z = 1; accessor = 2; }\nexport {};\n", code: "class A { static accessor y; accessor #z = 1; accessor = 2; }\nexport {};"),
  Form(source: "class A { accessor\nx = 1; }\nexport {};\n", code: "class A { accessor; x = 1; }\nexport {};"),
  Form(source: "class A { static { () => { return 1; }; function z() { return; } } }\nexport {};\n", code: "class A { static { () => { return 1; }; function z() { return; } } }\nexport {};"),
  Form(source: "class A { static { var v = 1; v; let w = v; } }\nexport {};\n", code: "class A { static { var v = 1; v; let w = v; } }\nexport {};"),
  Form(source: "class B { static x = 1 } class A extends B { static { super.x; } }\nexport {};\n", code: "class B { static x = 1; }\nclass A extends B { static { super.x; } }\nexport {};"),
  Form(source: "class A { static\n{ } }\nexport {};\n", code: "class A { static { } }\nexport {};"),
  Form(source: "class A { static [k: string]: any; readonly [n: number]: any; x = 1 }\nexport {};\n", code: "class A { x = 1; }\nexport {};"),
  Form(source: "class A { [k] = 1; [a]: any; }\nexport {};\n", code: "class A { [k] = 1; [a]; }\nexport {};"),
  Form(source: "f<import('m').T>(1);\nexport {};\n", code: "f(1);\nexport {};"),
  Form(source: "const x = f?.<number>();\nexport {};\n", code: "const x = f?.();\nexport {};"),
  Form(source: "const x = f?.<number>(1);\nexport {};\n", code: "const x = f?.(1);\nexport {};"),
  Form(source: "f<typeof import('m')>(1);\nexport {};\n", code: "f(1);\nexport {};"),
  Form(source: "for (let of of o) {}\nexport {};\n", code: "for (let of of o) { }\nexport {};"),
  Form(source: "for (const x of o) {}\nexport {};\n", code: "for (const x of o) { }\nexport {};"),
  Form(source: "for ({ a = 1 } of o) {}\nexport {};\n", code: "for ({ a = 1 } of o) { }\nexport {};"),
  Form(source: "[(a), b!, c as any] = o;\nexport {};\n", code: "[(a), b, c] = o;\nexport {};"),
  Form(source: "({ a: { b = 1 } = { b: 2 } } = o);\nexport {};\n", code: "({ a: { b = 1 } = { b: 2 } } = o);\nexport {};"),
  Form(source: "({ a: b, a: c } = o);\nexport {};\n", code: "({ a: b, a: c } = o);\nexport {};"),
  Form(source: "const d1 = [a, b] = o;\nexport {};\n", code: "const d1 = [a, b] = o;\nexport {};"),
  Form(source: "f([a] = o);\nexport {};\n", code: "f([a] = o);\nexport {};"),
  Form(source: "() => ({ a } = o);\nexport {};\n", code: "() => ({ a } = o);\nexport {};"),
  Form(source: "() => [a] = o;\nexport {};\n", code: "() => [a] = o;\nexport {};"),
  Form(source: "[[a], { b }] = o;\nexport {};\n", code: "[[a], { b }] = o;\nexport {};"),
  Form(source: "[...[a, b]] = o;\nexport {};\n", code: "[...[a, b]] = o;\nexport {};"),
  Form(source: "[a, b] = [b, a], c = 1;\nexport {};\n", code: "[a, b] = [b, a], c = 1;\nexport {};"),
  Form(source: "enum E { }\nexport {};\n", code: "var E;\n(function (E) { })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { A = 'q', B = 1, C }\nexport {};\n", code: "var E;\n(function (E) { E[\"A\"] = \"q\"; E[E[\"B\"] = 1] = \"B\"; E[E[\"C\"] = 2] = \"C\"; })(E || (E = {}));\nexport {};"),
  Form(source: "export enum E { A = 1 << 2, B, C = A | B, D = E.A, F = E[\"B\"], G = -1, H, I = ~1, J = (3 + 4) * 2, K = 7 % 4, L = 8 / 2, M = 5 >> 1, N = 5 >>> 1, O = 1 << 31, P = 6 & 3, Q = 6 ^ 3 }\nexport {};\n", code: "export var E;\n(function (E) { E[E[\"A\"] = 4] = \"A\"; E[E[\"B\"] = 5] = \"B\"; E[E[\"C\"] = 5] = \"C\"; E[E[\"D\"] = 4] = \"D\"; E[E[\"F\"] = 5] = \"F\"; E[E[\"G\"] = -1] = \"G\"; E[E[\"H\"] = 0] = \"H\"; E[E[\"I\"] = -2] = \"I\"; E[E[\"J\"] = 14] = \"J\"; E[E[\"K\"] = 3] = \"K\"; E[E[\"L\"] = 4] = \"L\"; E[E[\"M\"] = 2] = \"M\"; E[E[\"N\"] = 2] = \"N\"; E[E[\"O\"] = -2147483648] = \"O\"; E[E[\"P\"] = 2] = \"P\"; E[E[\"Q\"] = 5] = \"Q\"; })(E || (E = {}));"),
  Form(source: "enum E { 'a-b' = 1, \"c d\" }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"a-b\"] = 1] = \"a-b\"; E[E[\"c d\"] = 2] = \"c d\"; })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { 'fo\"o' }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"fo\\\"o\"] = 0] = \"fo\\\"o\"; })(E || (E = {}));\nexport {};"),
  Form(source: "function g1() { enum L { A, B } return L.A; }\nexport {};\n", code: "function g1() { let L; (function (L) { L[L[\"A\"] = 0] = \"A\"; L[L[\"B\"] = 1] = \"B\"; })(L || (L = {})); return L.A; }\nexport {};"),
  Form(source: "{ enum L { A } }\nexport {};\n", code: "{ let L; (function (L) { L[L[\"A\"] = 0] = \"A\"; })(L || (L = {})); }\nexport {};"),
  Form(source: "enum E { A, } f(E.A, E[0]);\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = 0] = \"A\"; })(E || (E = {}));\nf(E.A, E[0]);\nexport {};"),
  Form(source: "let enumx = 1;\nexport {};\n", code: "let enumx = 1;\nexport {};"),
  Form(source: "declare class DC { x: number; m(): void; constructor(y: any); static s: any; get z(): any; private p; }\nexport {};\n", code: "export {};"),
  Form(source: "declare abstract class DA { abstract m(): void; } class R extends DA { m() { } }\nexport {};\n", code: "class R extends DA { m() { } }\nexport {};"),
  Form(source: "declare enum DE { A } f(DE.A);\nexport {};\n", code: "f(DE.A);\nexport {};"),
  Form(source: "declare namespace DN { const x: number; let y: any, z: any; function f(): void; class C { } interface I { } type T = 1; namespace M { } export const w: any; enum G { } } f(DN.x);\nexport {};\n", code: "f(DN.x);\nexport {};"),
  Form(source: "declare namespace A1.B1 { const x: number; }\nexport {};\n", code: "export {};"),
  Form(source: "export declare class EC { }\nexport {};\n", code: "export {};"),
  Form(source: "declare global { var ga: number, gb: any; class GC { } namespace GN { } }\nexport {};\n", code: "export {};"),
  Form(source: "using [q9] = f();\nexport {};\n", code: "using[q9] = f();\nexport {};"),
  Form(source: "using(1);\nexport {};\n", code: "using(1);\nexport {};"),
  Form(source: "using\nq = 1;\nexport {};\n", code: "using;\nq = 1;\nexport {};"),
  Form(source: "async function u2() { await using x = f(), y = f(); using z = f(); }\nexport {};\n", code: "async function u2() { await using x = f(), y = f(); using z = f(); }\nexport {};"),
  Form(source: "q;\nexport {};\n", code: "q;\nexport {};"),
  Form(source: "{ using w = f(); }\nexport {};\n", code: "{ using w = f(); }\nexport {};"),
  Form(source: "@f @f.g(1) class A { @f x = 1; @f() m() { } @f static y = 1; @(f.x) get z() { return 1; } @f accessor w = 2; @f #p = 1; @f async *g() { } }\nexport {};\n", code: "@f @f.g(1) class A { @f x = 1; @f() m() { } @f static y = 1; @(f.x) get z() { return 1; } @f accessor w = 2; @f #p = 1; @f async *g() { } }\nexport {};"),
  Form(source: "@f export class A { }\nexport {};\n", code: "@f export class A { }"),
  Form(source: "@f export default class A { }\nexport {};\n", code: "@f export default class A { }"),
  Form(source: "function g2() { @f class L { } return L; }\nexport {};\n", code: "function g2() { @f class L { } return L; }\nexport {};"),
  Form(source: "@f\nclass A {\n @f\n m() { }\n}\nexport {};\n", code: "@f class A { @f m() { } }\nexport {};"),
  Form(source: "export * from \"q\";\nexport {};\n", code: "export * from \"q\";"),
  Form(source: "type T3 = 1.5 | 0x10 | -1n | import('m').A.B<string>;\nexport {};\n", code: "export {};"),
  Form(source: "let t4: import('m').T[] = a;\nexport {};\n", code: "let t4 = a;\nexport {};"),
  Form(source: "f<-1>(1);\nexport {};\n", code: "f(1);\nexport {};"),
  Form(source: "f<1n>(1);\nexport {};\n", code: "f(1);\nexport {};"),
  Form(source: "type T5 = - 1;\nexport {};\n", code: "export {};"),
  Form(source: "enum E { A = 0x10, B = A | 0xFF }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = 16] = \"A\"; E[E[\"B\"] = 255] = \"B\"; })(E || (E = {}));\nexport {};"),
  Form(source: "const w1 = 1; export { w1 as \"str\" };\nexport {};\n", code: "const w1 = 1;\nexport { w1 as \"str\" };"),
  Form(source: "const { 'a': x, 1: y, [k]: z, b, ...r } = o; x; y; z; b; r\nexport {};\n", code: "const { 'a': x, 1: y, [k]: z, b, ...r } = o;\nx;\ny;\nz;\nb;\nr;\nexport {};"),
  Form(source: "function f({ 'a': x = 1, [g('q')]: { y } }: any) { return x + y }\nexport {};\n", code: "function f({ 'a': x = 1, [g('q')]: { y } }) { return x + y; }\nexport {};"),
  Form(source: "for (const { [k]: v } of o) v\nexport {};\n", code: "for (const { [k]: v } of o) v;\nexport {};"),
  Form(source: "let { [k]: k2 = 1 } = o\nexport {};\n", code: "let { [k]: k2 = 1 } = o;\nexport {};"),
  Form(source: "import { k } from 'm'; const { [k]: v } = o; v\nexport {};\n", code: "import { k } from 'm';\nconst { [k]: v } = o;\nv;"),
  Form(source: "try {} catch ({ [k]: v }) { v }\nexport {};\n", code: "try { } catch ({ [k]: v }) { v; }\nexport {};"),
  Form(source: "({ [k]: v }: any) => v\nexport {};\n", code: "({ [k]: v }) => v;\nexport {};"),
  Form(source: "let { 0x10: v } = o\nexport {};\n", code: "let { 0x10: v } = o;\nexport {};"),
  Form(source: "let { 'a': a } = o\nexport {};\n", code: "let { 'a': a } = o;\nexport {};"),
  Form(source: "let { 'a': x, 'a': y } = o\nexport {};\n", code: "let { 'a': x, 'a': y } = o;\nexport {};"),
  Form(source: "async function f() { const { [await g()]: v } = o }\nexport {};\n", code: "async function f() { const { [await g()]: v } = o; }\nexport {};"),
  Form(source: "function* f() { const { [yield 1]: v } = o }\nexport {};\n", code: "function* f() { const { [yield 1]: v } = o; }\nexport {};"),
  Form(source: "const { ['a']: x } = o\nexport {};\n", code: "const { ['a']: x } = o;\nexport {};"),
  Form(source: "declare type A = 1\nexport {};\n", code: "export {};"),
  Form(source: "export declare type B = string\nexport {};\n", code: "export {};"),
  Form(source: "declare type A<T> = T[]\nexport {};\n", code: "export {};"),
  Form(source: "async function g(): Promise<void>; async function g(a?: any) {}\nexport {};\n", code: "async function g(a) { }\nexport {};"),
  Form(source: "async function g(): Promise<void>; function g(a?: any): any {}\nexport {};\n", code: "function g(a) { }\nexport {};"),
  Form(source: "function g(): Promise<void>; async function g(a?: any) {}\nexport {};\n", code: "async function g(a) { }\nexport {};"),
  Form(source: "export async function g(): Promise<void>; export async function g(a?: any) {}\nexport {};\n", code: "export async function g(a) { }"),
  Form(source: "type T = abstract new () => object\nexport {};\n", code: "export {};"),
  Form(source: "type T = abstract new <K>(x: K) => K | string\nexport {};\n", code: "export {};"),
  Form(source: "type T = (abstract new () => object)[]\nexport {};\n", code: "export {};"),
  Form(source: "let x: abstract\nexport {};\n", code: "let x;\nexport {};"),
  Form(source: "enum E { A = 'a' + 'b', B = A + 'c' }\nexport {};\n", code: "var E;\n(function (E) { E[\"A\"] = \"ab\"; E[\"B\"] = \"abc\"; })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { A = 'a' + 1 }\nexport {};\n", code: "var E;\n(function (E) { E[\"A\"] = \"a1\"; })(E || (E = {}));\nexport {};"),
  Form(source: "function h<const T>(x: abstract new () => T) {}\nexport {};\n", code: "function h(x) { }\nexport {};"),
  Form(source: "let f = <T extends abstract new () => object>(x: T) => x\nexport {};\n", code: "let f = (x) => x;\nexport {};"),
  Form(source: "export { a as \"str\" };\nexport {};\n", code: "export { a as \"str\" };"),
  Form(source: "export { a as 'x y', b };\nexport {};\n", code: "export { a as 'x y', b };"),
  Form(source: "export { undefined };\n", code: "export { undefined };"),
  Form(source: "export { X };\n", code: "export { X };"),
  Form(source: "export const r = /[a]/v;\nexport {};\n", code: "export const r = /[a]/v;"),
  Form(source: "export const r = /[[a]--[b]]/v;\nexport {};\n", code: "export const r = /[[a]--[b]]/v;"),
  Form(source: "export const r = /[\\q{ab}]/v;\nexport {};\n", code: "export const r = /[\\q{ab}]/v;"),
  Form(source: "export const r = /(?<\\u0061>a)/;\nexport {};\n", code: "export const r = /(?<\\u0061>a)/;"),
  Form(source: "export const r = /[?&]/v;\nexport {};\n", code: "export const r = /[?&]/v;"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## The first diagnostic has the code tsc reports, at the byte tsc reports it.
type Rejection = {source: Str, code: Str, start: Int}
for row in [
  Rejection(source: "let y: unique symbol;\nexport {};\n", code: "TS1332", start: 4),
  Rejection(source: "new.target;\nexport {};\n", code: "TS17013", start: 0),
  Rejection(source: "if (a);\nexport {};\n", code: "TS1313", start: 6),
  Rejection(source: "if (a) ; else ;\nexport {};\n", code: "TS1313", start: 7),
  Rejection(source: "function* g(x = yield) { }\nexport {};\n", code: "TS2523", start: 16),
  Rejection(source: "function o3(): void; function o4() { }\nexport {};\n", code: "TS2389", start: 30),
  Rejection(source: "function o5(): void;\nexport {};\n", code: "TS2391", start: 9),
  Rejection(source: "function o6(): void; f();\nexport {};\n", code: "TS2391", start: 9),
  Rejection(source: "function* o7(): any; function* o7(x?: any) { }\nexport {};\n", code: "TS1222", start: 8),
  Rejection(source: "class A { *constructor() { } }\nexport {};\n", code: "TS1368", start: 11),
  Rejection(source: "a?.b`x`;\nexport {};\n", code: "TS1358", start: 4),
  Rejection(source: "const x = f?.<number>;\nexport {};\n", code: "TS1005", start: 21),
  Rejection(source: "const x = f?.<number>.y;\nexport {};\n", code: "TS1005", start: 21),
  Rejection(source: "const x = f?.<number>\nexport {};\n", code: "TS1005", start: 22),
  Rejection(source: "<any>a ** 2;\nexport {};\n", code: "TS17007", start: 0),
  Rejection(source: "for (a of b, c) {}\nexport {};\n", code: "TS1005", start: 11),
  Rejection(source: "for (let in of x);\nexport {};\n", code: "TS1005", start: 15),
  Rejection(source: "for (let in in o);\nexport {};\n", code: "TS1109", start: 12),
  Rejection(source: "for (let in; ;);\nexport {};\n", code: "TS1109", start: 11),
  Rejection(source: "for (let in) ;\nexport {};\n", code: "TS1109", start: 11),
  Rejection(source: "class A { constructor(private x: number); constructor(private x: any) { } }\nexport {};\n", code: "TS2369", start: 22),
  Rejection(source: "class A { m(private x: number) { } }\nexport {};\n", code: "TS2369", start: 12),
  Rejection(source: "function q1(public x: any) { }\nexport {};\n", code: "TS2369", start: 12),
  Rejection(source: "const q2 = (private x: any) => x;\nexport {};\n", code: "TS2369", start: 12),
  Rejection(source: "class A { constructor(private { a }: any) { } }\nexport {};\n", code: "TS1187", start: 22),
  Rejection(source: "class A { constructor(private ...x: any[]) { } }\nexport {};\n", code: "TS1317", start: 22),
  Rejection(source: "class A { constructor(readonly private x: number) { } }\nexport {};\n", code: "TS1029", start: 31),
  Rejection(source: "class A { constructor(private private x: number) { } }\nexport {};\n", code: "TS1028", start: 30),
  Rejection(source: "class A { private #x = 1; }\nexport {};\n", code: "TS18010", start: 10),
  Rejection(source: "class A { #constructor() { } }\nexport {};\n", code: "TS18012", start: 10),
  Rejection(source: "abstract class A { abstract #x: number; }\nexport {};\n", code: "TS18019", start: 19),
  Rejection(source: "class A { #x = 1; f() { delete this.#x; } }\nexport {};\n", code: "TS18011", start: 31),
  Rejection(source: "class A { #x = 1; #x = 2; }\nexport {};\n", code: "TS2300", start: 10),
  Rejection(source: "class A { declare #x: number; }\nexport {};\n", code: "TS18019", start: 10),
  Rejection(source: "class A { #x = 1; m(o?: A) { return o?.#x; } }\nexport {};\n", code: "TS18030", start: 39),
  Rejection(source: "class A { abstract m(): void; }\nexport {};\n", code: "TS1244", start: 10),
  Rejection(source: "class A { abstract x: number; }\nexport {};\n", code: "TS1253", start: 10),
  Rejection(source: "abstract class A { abstract m() { } }\nexport {};\n", code: "TS1245", start: 28),
  Rejection(source: "abstract class A { abstract x = 1; }\nexport {};\n", code: "TS1267", start: 28),
  Rejection(source: "abstract class A { abstract get x() { return 1; } }\nexport {};\n", code: "TS1318", start: 32),
  Rejection(source: "abstract class A { static abstract m(): void; }\nexport {};\n", code: "TS1243", start: 26),
  Rejection(source: "abstract class A { private abstract m(): void; }\nexport {};\n", code: "TS1243", start: 27),
  Rejection(source: "abstract class A { abstract protected m(): void; }\nexport {};\n", code: "TS1029", start: 28),
  Rejection(source: "abstract class A { abstract async m(): Promise<void>; }\nexport {};\n", code: "TS1243", start: 28),
  Rejection(source: "class B { x = 1 } abstract class A extends B { override abstract x: number; }\nexport {};\n", code: "TS1029", start: 56),
  Rejection(source: "abstract class A { abstract static x: number; }\nexport {};\n", code: "TS1243", start: 28),
  Rejection(source: "abstract class A { m(): void; }\nexport {};\n", code: "TS2391", start: 19),
  Rejection(source: "abstract class A { abstract constructor(); }\nexport {};\n", code: "TS1242", start: 19),
  Rejection(source: "class A { accessor m() { } }\nexport {};\n", code: "TS1275", start: 10),
  Rejection(source: "class A { readonly accessor x = 1; }\nexport {};\n", code: "TS1243", start: 19),
  Rejection(source: "class A { accessor static x = 1; }\nexport {};\n", code: "TS1029", start: 19),
  Rejection(source: "class A { m() { return this.#y; } }\nexport {};\n", code: "TS2339", start: 28),
  Rejection(source: "class A { #x = 1; m() { return a + #x in o; } }\nexport {};\n", code: "TS1451", start: 35),
  Rejection(source: "class A { #x = 1; m(o: any) { return (#x) in o; } }\nexport {};\n", code: "TS1451", start: 38),
  Rejection(source: "class A { accessor readonly x = 1; }\nexport {};\n", code: "TS1243", start: 19),
  Rejection(source: "abstract class A { declare accessor c: any; }\nexport {};\n", code: "TS1243", start: 27),
  Rejection(source: "abstract class A { accessor declare n: any; }\nexport {};\n", code: "TS1243", start: 28),
  Rejection(source: "interface I1 { accessor a: number; }\n", code: "TS1070", start: 15),
  Rejection(source: "accessor class C3 {}\n", code: "TS1275", start: 0),
  Rejection(source: "accessor var V1: any;\n", code: "TS1275", start: 0),
  Rejection(source: "class A { static { await f(); } }\nexport {};\n", code: "TS18037", start: 19),
  Rejection(source: "class A { static { return; } }\nexport {};\n", code: "TS18041", start: 19),
  Rejection(source: "class A { public static { } }\nexport {};\n", code: "TS1184", start: 10),
  Rejection(source: "class A { static { new.target; } }\nexport {};\n", code: "TS17013", start: 19),
  Rejection(source: "for (;;) { class A { static { break; } } }\nexport {};\n", code: "TS1107", start: 30),
  Rejection(source: "class A { [k: string]: any = 1; }\nexport {};\n", code: "TS1005", start: 27),
  Rejection(source: "for ([a] in o) {}\nexport {};\n", code: "TS2491", start: 5),
  Rejection(source: "[a] += o;\nexport {};\n", code: "TS2364", start: 0),
  Rejection(source: "[a] ||= o;\nexport {};\n", code: "TS2364", start: 0),
  Rejection(source: "({ a = 1 });\nexport {};\n", code: "TS1312", start: 5),
  Rejection(source: "f({ a = 1 });\nexport {};\n", code: "TS1312", start: 6),
  Rejection(source: "enum E { A = \"a\", B }\nexport {};\n", code: "TS1061", start: 18),
  Rejection(source: "enum A { X = \"\".length, Y = X, Z }\nexport {};\n", code: "TS1061", start: 31),
  Rejection(source: "enum E { 1 = 2 }\nexport {};\n", code: "TS2452", start: 9),
  Rejection(source: "using q1;\nexport {};\n", code: "TS1155", start: 6),
  Rejection(source: "await using q1;\nexport {};\n", code: "TS1155", start: 12),
  Rejection(source: "function u1() { await using x = f(); }\nexport {};\n", code: "TS2852", start: 16),
  Rejection(source: "export using q3 = f();\nexport {};\n", code: "TS1491", start: 0),
  Rejection(source: "export await using q4 = f();\nexport {};\n", code: "TS1495", start: 0),
  Rejection(source: "declare using y: null;\nexport {};\n", code: "TS1491", start: 0),
  Rejection(source: "declare await using y: null;\nexport {};\n", code: "TS1495", start: 0),
  Rejection(source: "class A { static { await using x = f(); } }\nexport {};\n", code: "TS18054", start: 19),
  Rejection(source: "let { 'a' } = o\nexport {};\n", code: "TS1005", start: 10),
  Rejection(source: "let { 1 } = o\nexport {};\n", code: "TS1005", start: 8),
  Rejection(source: "let { [a] } = o\nexport {};\n", code: "TS1005", start: 10),
  Rejection(source: "let { [a] = 1 } = o\nexport {};\n", code: "TS1005", start: 10),
  Rejection(source: "async function g(): Promise<void>; async function h() {}\nexport {};\n", code: "TS2389", start: 50),
  Rejection(source: "async function g(): Promise<void>;\nexport {};\n", code: "TS2391", start: 15),
  Rejection(source: "async function* g(): any; async function* g(a?: any) {}\nexport {};\n", code: "TS1222", start: 14),
  Rejection(source: "class C { constructor(readonly { 'a': x }: any) {} }\nexport {};\n", code: "TS1187", start: 22),
  Rejection(source: "class A { [super.x]() {} }\nexport {};\n", code: "TS2466", start: 11),
  Rejection(source: "var o = { [super.x]: 1 };\nexport {};\n", code: "TS2466", start: 11),
  Rejection(source: "class B {}\nclass A extends B { constructor() { super(); () => { var obj = { [super()]() {} }; } } }\nexport {};\n", code: "TS2466", start: 77),
  Rejection(source: "export as namespace R;\nexport {};\n", code: "TS1315", start: 0),
  Rejection(source: "export as namespace R;\n", code: "TS1314", start: 0),
  Rejection(source: "export as namespace default;\n", code: "TS1359", start: 20),
  Rejection(source: "export as namespace \"R\";\n", code: "TS1003", start: 20),
  Rejection(source: "export as namespace;\n", code: "TS1003", start: 19),
  Rejection(source: "export as namespace R export {};\n", code: "TS1005", start: 22),
  Rejection(source: "namespace N { export as namespace R; }\n", code: "TS1316", start: 14),
  Rejection(source: "declare export as namespace R;\nexport {};\n", code: "TS1184", start: 0),
  Rejection(source: "@dec export as namespace R;\n", code: "TS1184", start: 0),
  Rejection(source: "export as namespace await;\nexport {};\n", code: "TS1315", start: 0),
  Rejection(source: "export as namespace let;\nexport {};\n", code: "TS1315", start: 0),
  Rejection(source: "if (a) type T = number;\nexport {};\n", code: "TS1156", start: 12),
  Rejection(source: "if (a) interface I { }\nexport {};\n", code: "TS1156", start: 17),
  Rejection(source: "if (a) using u = null;\nexport {};\n", code: "TS1156", start: 7),
  Rejection(source: "import type A, { B } from \"m\";\n", code: "TS1363", start: 7),
  Rejection(source: "import type A, * as B from \"m\";\n", code: "TS1363", start: 7),
  Rejection(source: "class C { p!; }\n", code: "TS1264", start: 11),
  Rejection(source: "class C { p! = 1; }\n", code: "TS1263", start: 11),
  Rejection(source: "class C { static p!: number; }\n", code: "TS1255", start: 18),
  Rejection(source: "abstract class H { declare p!: any; }\nexport {};\n", code: "TS1255", start: 28),
  Rejection(source: "class eval {}\nexport {};\n", code: "TS1210", start: 6),
  Rejection(source: "const C = class eval {};\n", code: "TS1210", start: 16),
  Rejection(source: "class C { *f(): void; *f() { } }\nexport {};\n", code: "TS1222", start: 10),
  Rejection(source: "@x().y class C {}\nexport {};\n", code: "TS1497", start: 1),
  Rejection(source: "function foo(a = 1) { 'use strict'; }\nexport {};\n", code: "TS1346", start: 13),
  Rejection(source: "function bar({ a }: any) {\n  \"use strict\";\n}\nexport {};\n", code: "TS1346", start: 13),
  Rejection(source: "function baz(...rest: any[]) {\n  'use strict';\n}\nexport {};\n", code: "TS1346", start: 13),
  Rejection(source: "var x: this is string;\nexport {};\n", code: "TS1228", start: 7),
  Rejection(source: "class C { p: this is C; }\nexport {};\n", code: "TS1228", start: 13),
  Rejection(source: "interface A { f(x: any): x is string; g(x: any): asserts x; readonly x: this is string }\nexport {};", code: "TS1228", start: 72),
  Rejection(source: "function isTypeA(_value: any): value is number { return true }\nexport {};\n", code: "TS1225", start: 31),
  Rejection(source: "function assertCondition(_condition: boolean): asserts condition { }\nexport {};\n", code: "TS1225", start: 55),
  Rejection(source: "declare enum E2 {\n    x = 'foo'.length\n}\nexport {};\n", code: "TS1066", start: 26),
  Rejection(source: "declare enum E { A, B = 1, C = 'x'.length }\nexport {};", code: "TS1066", start: 31),
  Rejection(source: "import type { A } from \"pkg\" with { \"resolution-mode\": \"foobar\" };\n", code: "TS1453", start: 55),
  Rejection(source: "import { A } from \"pkg\" with { \"resolution-mode\": \"import\" };\n", code: "TS1454", start: 24),
  Rejection(source: "import {type A} from \"pkg\" with { \"resolution-mode\": \"require\" };\n", code: "TS1454", start: 27),
  Rejection(source: "export { A } from \"pkg\" with { \"resolution-mode\": \"require\" };\n", code: "TS1454", start: 24),
  Rejection(source: "type A = import(\"pkg\", { with: { \"resolution-mode\": \"foobar\" } }).A;\n", code: "TS1453", start: 52),
  Rejection(source: "/// <reference types=\"pkg\" resolution-mode=\"esm\"/>\nfoo;\nexport {};\n", code: "TS1453", start: 44),
  Rejection(source: "/// <reference types=\"pkg\" resolution-mode=\"\"/>\nfoo;\nexport {};\n", code: "TS1453", start: 44),
  Rejection(source: "class A { # x = 1; }\nexport {};\n", code: "TS1127", start: 10),
  Rejection(source: "#\nexport {};\n", code: "TS1127", start: 0),
  Rejection(source: "foo\u{0}+bar;\nexport {};\n", code: "TS1127", start: 3),
  Rejection(source: "abstract declare class B {}\nexport {};\n", code: "TS1029", start: 9),
  Rejection(source: "export abstract declare class D {}\n", code: "TS1029", start: 16),
  Rejection(source: "class A { constructor(static a: number) { } }\nexport {};\n", code: "TS1090", start: 22),
  Rejection(source: "class A { constructor(public static a: number) { } }\nexport {};\n", code: "TS1090", start: 29),
  Rejection(source: "class A { constructor(export a: number) { } }\nexport {};\n", code: "TS1090", start: 22),
  Rejection(source: "class A { constructor(declare p) { } }\nexport {};\n", code: "TS1090", start: 22),
  Rejection(source: "class A { m(override x: number) {} }\nexport {};\n", code: "TS2369", start: 12),
  Rejection(source: "class C { m() x }\nexport {};\n", code: "TS1144", start: 14),
  Rejection(source: "class C { m() ) {} }\nexport {};\n", code: "TS1144", start: 14),
  Rejection(source: "class C { constructor() x }\nexport {};\n", code: "TS1144", start: 24),
  Rejection(source: "class C { static m() x }\nexport {};\n", code: "TS1144", start: 21),
  Rejection(source: "class C { get x() y }\nexport {};\n", code: "TS1005", start: 18),
  Rejection(source: "abstract class C { abstract m() x }\nexport {};\n", code: "TS1144", start: 32),
  Rejection(source: "abstract class C { abstract get x() y }\nexport {};\n", code: "TS1005", start: 36),
  Rejection(source: "declare class C { m() x; }\nexport {};\n", code: "TS1144", start: 22),
  Rejection(source: "declare class C { get x() y; }\nexport {};\n", code: "TS1005", start: 26),
  Rejection(source: "declare function f(): number x;\nexport {};\n", code: "TS1144", start: 29),
  Rejection(source: "declare namespace N { function f(a: number): string string; }\nexport {};\n", code: "TS1144", start: 52),
  Rejection(source: "export default function f(): number x;\nexport {};\n", code: "TS1144", start: 36),
  Rejection(source: "const a = 1;\nexport default function f(): number return { 1; }\nexport {};\n", code: "TS1144", start: 49),
  Rejection(source: "const  = [1, 2, 3];\nexport {};\n", code: "TS1134", start: 7),
  Rejection(source: "let a = 1, 2;\nexport {};\n", code: "TS1134", start: 11),
  Rejection(source: "const a = 1, ...rest = x;\nexport {};\n", code: "TS1134", start: 13),
  Rejection(source: "const (a) = x;\nexport {};\n", code: "TS1134", start: 6),
  Rejection(source: "for (const  = 0; ;) {}\n", code: "TS1134", start: 12),
  Rejection(source: "export const  = 1;\n", code: "TS1134", start: 14),
  Rejection(source: "var  = 1;\nexport {};\n", code: "TS1134", start: 5),
  Rejection(source: "let class = 1;\nexport {};\n", code: "TS1440", start: 0),
  Rejection(source: "let enum = 1;\nexport {};\n", code: "TS1440", start: 0),
  Rejection(source: "let 1 = 2;\nexport {};\n", code: "TS1440", start: 0),
  Rejection(source: "let ...rest = x;\nexport {};\n", code: "TS1440", start: 0),
  Rejection(source: "let a = 1, if = 2;\nexport {};\n", code: "TS1389", start: 11),
  Rejection(source: "for (let class = 0;;) {}\n", code: "TS1389", start: 9),
  Rejection(source: "export let class = 1;\n", code: "TS1389", start: 11),
  Rejection(source: "class Esc {\nexport {};\n", code: "TS1068", start: 12),
  Rejection(source: "class Esc { export {}; }\n", code: "TS1068", start: 12),
  Rejection(source: "function f(public\nv: number) {}\nexport {};\n", code: "TS1005", start: 18),
  Rejection(source: "function f(declare\nx) {}\nexport {};\n", code: "TS1005", start: 19),
  Rejection(source: "function f(a b) {}\nexport {};\n", code: "TS1005", start: 13),
  Rejection(source: "function f(a: number b: string) {}\nexport {};\n", code: "TS1005", start: 21),
  Rejection(source: "function f(a: number, b c) {}\nexport {};\n", code: "TS1005", start: 24),
  Rejection(source: "declare function f(a b): void;\nexport {};\n", code: "TS1005", start: 21),
  Rejection(source: "class A { m(a b) {} }\nexport {};\n", code: "TS1005", start: 14),
  Rejection(source: "class A { constructor(override\nx: number) {} }\nexport {};\n", code: "TS1005", start: 31),
  Rejection(source: "const f = (a as number) => 1;\nexport {};\n", code: "TS1005", start: 24),
  Rejection(source: "function f(s: T...): void {}\nexport {};\n", code: "TS1005", start: 15),
  Rejection(source: "f(a b);\nexport {};\n", code: "TS1005", start: 4),
  Rejection(source: "f(a });\nexport {};\n", code: "TS1005", start: 4),
  Rejection(source: "f(a, b c);\nexport {};\n", code: "TS1005", start: 7),
  Rejection(source: "new F(a b);\nexport {};\n", code: "TS1005", start: 8),
  Rejection(source: "f(...a b);\nexport {};\n", code: "TS1005", start: 7),
  Rejection(source: "[a b];\nexport {};\n", code: "TS1005", start: 3),
  Rejection(source: "const x = [a;];\nexport {};\n", code: "TS1005", start: 12),
  Rejection(source: "const x = [a }];\nexport {};\n", code: "TS1005", start: 13),
  Rejection(source: "[...a b];\nexport {};\n", code: "TS1005", start: 6),
  Rejection(source: "function f<extends T>() {}\nexport {};\n", code: "TS1005", start: 11),
  Rejection(source: "type T<extends> = 1;\nexport {};\n", code: "TS1005", start: 7),
  Rejection(source: "function f<T implements>() {}\nexport {};\n", code: "TS1005", start: 13),
  Rejection(source: "interface I<extends> {}\nexport {};\n", code: "TS1005", start: 12),
  Rejection(source: "interface Shape<T if object = {}> {}\nexport {};\n", code: "TS1005", start: 18),
  Rejection(source: "function f<T extends object = from}>() {}\nexport {};\n", code: "TS1005", start: 34),
  Rejection(source: "type T<() => void> = 1;\nexport {};\n", code: "TS1005", start: 7),
  Rejection(source: "class C<class> {}\nexport {};\n", code: "TS1139", start: 8),
  Rejection(source: "interface I<var> {}\nexport {};\n", code: "TS1139", start: 12),
  Rejection(source: "function f<new>() {}\nexport {};\n", code: "TS1139", start: 11),
  Rejection(source: "namespace N {\n", code: "TS1005", start: 14),
  Rejection(source: "namespace N { export const x = 1;\n", code: "TS1005", start: 34),
  Rejection(source: "namespace N { export {};\n", code: "TS1005", start: 25),
  Rejection(source: "namespace N {\nexport {};\n", code: "TS1005", start: 25),
  Rejection(source: "export namespace Util { export const v\nexport {};\n", code: "TS1005", start: 50),
  Rejection(source: "const y = = 2;\nexport {};\n", code: "TS1109", start: 10),
  Rejection(source: "export const answer = = is;\n", code: "TS1109", start: 22),
  Rejection(source: "if (= 1) {}\nexport {};\n", code: "TS1109", start: 4),
  Rejection(source: "const x = * 1;\nexport {};\n", code: "TS1109", start: 10),
  Rejection(source: "const x = !== 1;\nexport {};\n", code: "TS1109", start: 10),
  Rejection(source: "const y = a > ;\nexport {};\n", code: "TS1109", start: 14),
  Rejection(source: "const x = <number>;\nexport {};\n", code: "TS1109", start: 18),
  Rejection(source: "const angle = <number>;1\nexport {};\n", code: "TS1109", start: 22),
  Rejection(source: "type T = A<B C>;\nexport {};\n", code: "TS1005", start: 13),
  Rejection(source: "type T = typeof A<B C>;\nexport {};\n", code: "TS1005", start: 20),
  Rejection(source: "type T = A extends B ? C D : E;\nexport {};\n", code: "TS1005", start: 25),
  Rejection(source: "type T = [a b];\nexport {};\n", code: "TS1005", start: 12),
  Rejection(source: "type T = [a? b];\nexport {};\n", code: "TS1005", start: 11),
  Rejection(source: "type T = { [key key: string]: unknown };\nexport {};\n", code: "TS1005", start: 16),
  Rejection(source: "type T = (A B);\nexport {};\n", code: "TS1005", start: 12),
  Rejection(source: "const x = a.(b);\nexport {};\n", code: "TS1003", start: 12),
  Rejection(source: "const x = a.[0];\nexport {};\n", code: "TS1003", start: 12),
  Rejection(source: "const x = a. .b;\nexport {};\n", code: "TS1003", start: 13),
  Rejection(source: "const x = a.+b;\nexport {};\n", code: "TS1003", start: 12),
  Rejection(source: "const x = a.\"s\";\nexport {};\n", code: "TS1003", start: 12),
  Rejection(source: "class Esc { #\\if = 1; }\nexport {};\n", code: "TS1127", start: 12),
  Rejection(source: "function num<T, U = infer>(a: number): void {}\nexport {};\n", code: "TS1003", start: 25),
  Rejection(source: "function f<T = infer>() {}\nexport {};\n", code: "TS1003", start: 20),
  Rejection(source: "type T = infer extends number ? 1 : 2;\nexport {};\n", code: "TS1359", start: 15),
  Rejection(source: "export default function\nexport {};\n", code: "TS1005", start: 24),
  Rejection(source: "export default function class() {}\nexport {};\n", code: "TS1005", start: 24),
  Rejection(source: "* row(n: number): number { return n; }\nexport {};\n", code: "TS1109", start: 0),
  Rejection(source: "const y = 1;\n== 2;\nexport {};\n", code: "TS1109", start: 13),
  Rejection(source: ">= x;\nexport {};\n", code: "TS1109", start: 0),
  Rejection(source: "?? x;\nexport {};\n", code: "TS1109", start: 0),
  Rejection(source: "% x;\nexport {};\n", code: "TS1109", start: 0),
  Rejection(source: "&& x;\nexport {};\n", code: "TS1109", start: 0),
  Rejection(source: ", x;\nexport {};\n", code: "TS1128", start: 0),
  Rejection(source: "? x;\nexport {};\n", code: "TS1128", start: 0),
  Rejection(source: "function f() { == 1; }\nexport {};\n", code: "TS1109", start: 15),
  Rejection(source: "function f() { , x; }\nexport {};\n", code: "TS1128", start: 15),
  Rejection(source: "function f() { ? x; }\nexport {};\n", code: "TS1128", start: 15),
  Rejection(source: "function f() { = x; }\nexport {};\n", code: "TS1128", start: 15),
  Rejection(source: "is x = 1;\nexport {};\n", code: "TS1228", start: 0),
  Rejection(source: "function f() { is o = { a: 1 }; }\nexport {};\n", code: "TS1228", start: 15),
  Rejection(source: "global total += 1;\nexport {};\n", code: "TS1005", start: 7),
  Rejection(source: "function f() { global total += 1; }\nexport {};\n", code: "TS1005", start: 22),
  Rejection(source: "export namespace { }\nexport {};\n", code: "TS1128", start: 0),
  Rejection(source: "export module { }\nexport {};\n", code: "TS1128", start: 0),
  Rejection(source: "const x = a..b;\nexport {};\n", code: "TS1003", start: 12),
  Rejection(source: "const x = a.\n.b;\nexport {};\n", code: "TS1003", start: 13),
  Rejection(source: "type T = A[B, C];\nexport {};\n", code: "TS1005", start: 12),
  Rejection(source: "let x: Array<A[B, C]>;\nexport {};\n", code: "TS1005", start: 16),
  Rejection(source: "function d1({ a, b = 2 }: { a: number } [c, d]): number { return a + b; }\nexport {};\n", code: "TS1005", start: 42),
  Rejection(source: "const { a, :b renamed, c = 1, ...rest\nexport {};\n", code: "TS1180", start: 11),
  Rejection(source: "const { ab ,: renamed, c = 1, ...rest } = { a: 1 };\nexport {};\n", code: "TS1180", start: 12),
  Rejection(source: "const { : a } = o;\nexport {};\n", code: "TS1180", start: 8),
  Rejection(source: "const { a, , b } = o;\nexport {};\n", code: "TS1180", start: 11),
  Rejection(source: "function f({ : a }) {}\nexport {};\n", code: "TS1180", start: 13),
  Rejection(source: "const { a: { :b } } = o;\nexport {};\n", code: "TS1180", start: 13),
  Rejection(source: "const { .a } = o;\nexport {};\n", code: "TS1180", start: 8),
  Rejection(source: "var { = 1 } = o;\nexport {};\n", code: "TS1180", start: 6),
  Rejection(source: "for (const { a, :b } of xs) {}\nexport {};\n", code: "TS1180", start: 16),
  Rejection(source: "for for (const { a, b } of [{ a: 1, b: 2 }]) { const s = a + b; }\nexport {};\n", code: "TS1005", start: 4),
  Rejection(source: "for (let i = 0; i < 3; i\n++) { total += i; }\nexport {};\n", code: "TS1005", start: 25),
  Rejection(source: "for x) {}\nexport {};\n", code: "TS1005", start: 4),
  Rejection(source: "for (let i = 0; i < 3; i++ {}\nexport {};\n", code: "TS1005", start: 27),
  Rejection(source: "for (let i = 0; i < 3 i++) {}\nexport {};\n", code: "TS1005", start: 22),
  Rejection(source: "for (let i of x {}\nexport {};\n", code: "TS1005", start: 16),
  Rejection(source: "const o = { a: , b: 1 };\nexport {};\n", code: "TS1109", start: 15),
  Rejection(source: "const o = { :a 1 };\nexport {};\n", code: "TS1136", start: 12),
  Rejection(source: "const o = { a: 1, : 4 };\nexport {};\n", code: "TS1136", start: 18),
  Rejection(source: "const o = { () { } };\nexport {};\n", code: "TS1136", start: 12),
  Rejection(source: "f(= 1);\nexport {};\n", code: "TS1135", start: 2),
  Rejection(source: "const x = [= 1];\nexport {};\n", code: "TS1137", start: 11),
  Rejection(source: "const [[m], [n]] = [[1][ ,2]];\nexport {};\n", code: "TS1109", start: 25),
  Rejection(source: "function f() {\n  return n n;\n}\nexport {};\n", code: "TS1005", start: 26),
  Rejection(source: "let total == 0;\nexport {};\n", code: "TS1005", start: 10),
  Rejection(source: "for (defer v of arr) {}\nexport {};\n", code: "TS1005", start: 11),
  Rejection(source: "const [p, q = 2, ...others = [1, 2, 3];\nexport {};\n", code: "TS1005", start: 38),
  Rejection(source: "const [a\nexport {};\n", code: "TS1005", start: 9),
  Rejection(source: "const { a\nexport {};\n", code: "TS1005", start: 10),
  Rejection(source: "if (1) *= 1;\nexport {};\n", code: "TS1109", start: 7),
  Rejection(source: "class A { get { } }\nexport {};\n", code: "TS1434", start: 10),
  Rejection(source: "class A { export class B {} }\nexport {};\n", code: "TS1068", start: 10),
  Rejection(source: "class A { public export {} }\nexport {};\n", code: "TS1434", start: 17),
  Rejection(source: "class A { get *x() { } }\nexport {};\n", code: "TS1434", start: 10),
  Rejection(source: "do { total += 1; } while (falseget;\nexport {};\n", code: "TS1005", start: 34),
  Rejection(source: "do { total += 1; } while (false;)\nexport {};\n", code: "TS1005", start: 31),
  Rejection(source: "do {} while x)\nexport {};\n", code: "TS1005", start: 12),
  Rejection(source: "while (x;\nexport {};\n", code: "TS1005", start: 8),
  Rejection(source: "while x) {}\nexport {};\n", code: "TS1005", start: 6),
  Rejection(source: "export default Util { export const v = 1; }\n", code: "TS1005", start: 20),
  Rejection(source: "export default require DefaultWidget { m(): void {} }\n", code: "TS1005", start: 23),
  Rejection(source: "export default x y;\n", code: "TS1005", start: 17),
  Rejection(source: "export default x, y;\n", code: "TS1005", start: 16),
  Rejection(source: "const x = <number;\nexport {};\n", code: "TS1005", start: 17),
  Rejection(source: "const x = <number, 1>;\nexport {};\n", code: "TS1005", start: 17),
  Rejection(source: "const x = <number);\nexport {};\n", code: "TS1005", start: 17),
  Rejection(source: "f(<T;\nexport {};\n", code: "TS1005", start: 4),
  Rejection(source: "function f() { for (let i = 0; < n; i++) { yield i; } }\nexport {};\n", code: "TS1005", start: 34),
  Rejection(source: "try interface Ambient {\n}\nexport {};\n", code: "TS1005", start: 4),
  Rejection(source: "try x;\nexport {};\n", code: "TS1005", start: 4),
  Rejection(source: "try\nexport {};\n", code: "TS1005", start: 4),
  Rejection(source: "function g() { try interface I {} }\nexport {};\n", code: "TS1005", start: 19),
  Rejection(source: "f(+=x);\nexport {};\n", code: "TS1135", start: 2),
  Rejection(source: "f(-=x);\nexport {};\n", code: "TS1135", start: 2),
  Rejection(source: "f(*=x);\nexport {};\n", code: "TS1135", start: 2),
  Rejection(source: "f(&&=x);\nexport {};\n", code: "TS1135", start: 2),
  Rejection(source: "f(x, +=y);\nexport {};\n", code: "TS1135", start: 5),
  Rejection(source: "f(>>=x);\nexport {};\n", code: "TS1109", start: 2),
  Rejection(source: "const x = [+= 1];\nexport {};\n", code: "TS1137", start: 11),
  Rejection(source: "function mdec(t: any, c: any): void {}\nclass C {\n  @mdec\nexport {};\n", code: "TS1434", start: 57),
  Rejection(source: "function mdec(t: any, c: any): void {}\nclass C {\n  @mdec\n;\n}\n", code: "TS1146", start: 56),
  Rejection(source: "function mdec(t: any, c: any): void {}\nclass C {\n  @mdec\nexport class D {}\n}\n", code: "TS1434", start: 64),
  Rejection(source: "{ export local as alias };\nexport {};\n", code: "TS1128", start: 2),
  Rejection(source: "{ export x; }\nexport {};\n", code: "TS1128", start: 2),
  Rejection(source: "function f() { export local as alias; }\nexport {};\n", code: "TS1128", start: 15),
  Rejection(source: "{ export with { a: 1 }; }\nexport {};\n", code: "TS1128", start: 2),
  Rejection(source: "{ export local as namespace N; }\nexport {};\n", code: "TS1128", start: 2),
  Rejection(source: "declare global export {};\n", code: "TS1005", start: 15),
  Rejection(source: "declare global x;\nexport {};\n", code: "TS1005", start: 15),
  Rejection(source: "do {}\n", code: "TS1109", start: 5),
  Rejection(source: "interface Opt { a?: readonly b?: number } }\nexport {};\n", code: "TS1005", start: 31),
  Rejection(source: "type A = string? | number;\nexport {};\n", code: "TS1005", start: 15),
  Rejection(source: "type A = string?, B = number;\nexport {};\n", code: "TS1005", start: 16),
  Rejection(source: "type A = b?[];\nexport {};\n", code: "TS1005", start: 10),
  Rejection(source: "type A = readonly b?: number;\nexport {};\n", code: "TS1005", start: 20),
  Rejection(source: "const a = [1, return, 3];\nexport {};\n", code: "TS1137", start: 14),
  Rejection(source: "const a = [export];\nexport {};\n", code: "TS1137", start: 11),
  Rejection(source: "const a = [if];\nexport {};\n", code: "TS1137", start: 11),
  Rejection(source: "this { hidden };\nexport {};\n", code: "TS1005", start: 5),
  Rejection(source: "override foo;\nexport {};\n", code: "TS1434", start: 0),
  Rejection(source: "async foo;\nexport {};\n", code: "TS1434", start: 0),
  Rejection(source: "class C { m() { override #x = 1; } }\nexport {};\n", code: "TS1434", start: 16),
  Rejection(source: "else x;\nexport {};\n", code: "TS1128", start: 0),
  Rejection(source: "type A = B\n extends C ? 1 : 2;\nexport {};\n", code: "TS1128", start: 12),
  Rejection(source: "function f() { extends x; }\nexport {};\n", code: "TS1128", start: 15),
  Rejection(source: "class C { constructor constructor() {} }\nexport {};\n", code: "TS1068", start: 10),
  Rejection(source: "class C { constructor x() {} }\nexport {};\n", code: "TS1068", start: 10),
  Rejection(source: "class C { type x }\nexport {};\n", code: "TS1068", start: 10),
  Rejection(source: "type T = new (a: numberoverride => object;\nexport {};\n", code: "TS1005", start: 32),
  Rejection(source: "type T = (a: number => void);\nexport {};\n", code: "TS1005", start: 20),
  Rejection(source: "const { ...typeof } = o;\nexport {};\n", code: "TS1005", start: 18),
  Rejection(source: "const { ...typeof = 1 } = o;\nexport {};\n", code: "TS1005", start: 18),
  Rejection(source: "const { ...in } = o;\nexport {};\n", code: "TS1005", start: 14),
  Rejection(source: "export var {...{ }} = x;\n", code: "TS1003", start: 15),
  Rejection(source: "const x = a[0;\nexport {};\n", code: "TS1005", start: 13),
  Rejection(source: "const x = a?.[0;\nexport {};\n", code: "TS1005", start: 15),
  Rejection(source: "function f() { return this.items[0; }\nexport {};\n", code: "TS1005", start: 34),
  Rejection(source: "try {} finally set\nexport {};\n", code: "TS1005", start: 15),
  Rejection(source: "try {} catch (e) set\nexport {};\n", code: "TS1005", start: 17),
  Rejection(source: "try {} catch set\nexport {};\n", code: "TS1005", start: 13),
  Rejection(source: "try {} finally\n", code: "TS1005", start: 15),
  Rejection(source: "if if (x) {}\nexport {};\n", code: "TS1005", start: 3),
  Rejection(source: "if x) {}\nexport {};\n", code: "TS1005", start: 3),
  Rejection(source: "const x = c ? 1 0;\nexport {};\n", code: "TS1005", start: 16),
  Rejection(source: "const x = c ? 1\n0;\nexport {};\n", code: "TS1005", start: 16),
  Rejection(source: "type A == string;\nexport {};\n", code: "TS1005", start: 7),
  Rejection(source: "export type Id == string;\nexport {};\n", code: "TS1005", start: 15),
  Rejection(source: "declare type A === string;\n", code: "TS1005", start: 15),
  Rejection(source: "type A => string;\nexport {};\n", code: "TS1005", start: 7),
  Rejection(source: "let u = 0; ({ a: u } = a: 1);\nexport {};\n", code: "TS1005", start: 24),
  Rejection(source: "let u = 0; let v = 0; ({ a: u, b: v } = a: 1, b: 2 });\nexport {};\n", code: "TS1005", start: 41),
  Rejection(source: "const x = (a = a: 1);\nexport {};\n", code: "TS1005", start: 16),
  Rejection(source: "class C { abstract\nexport {}; }\n", code: "TS1068", start: 10),
  Rejection(source: "class C { async\nexport {}; }\n", code: "TS1068", start: 10),
  Rejection(source: "class C { readonly\nexport {}; }\n", code: "TS1068", start: 19),
  Rejection(source: "const f = (in a: number) => a;\nexport {};\n", code: "TS1274", start: 11),
  Rejection(source: "const f = (out a: number) => a;\nexport {};\n", code: "TS1274", start: 11),
  Rejection(source: "const f = (abstract a: number) => a;\nexport {};\n", code: "TS1242", start: 11),
  Rejection(source: "const f = (accessor a: number) => a;\nexport {};\n", code: "TS1275", start: 11),
  Rejection(source: "function f(accessor a: number) {}\nexport {};\n", code: "TS1275", start: 11),
  Rejection(source: "type F = (abstract a: number) => void;\nexport {};\n", code: "TS1242", start: 10),
  Rejection(source: "let u = 0; let v = 0; (accessor a: u, b: v } = { a: 1, b: 2 });\nexport {};\n", code: "TS1005", start: 43),
  Rejection(source: "const [p, q == 2] = x;\nexport {};\n", code: "TS1005", start: 12),
  Rejection(source: "const { a == 1 } = o;\nexport {};\n", code: "TS1005", start: 10),
  Rejection(source: "const {...a == 1} = o;\nexport {};\n", code: "TS1005", start: 12),
  Rejection(source: "const [a => 1] = x;\nexport {};\n", code: "TS1005", start: 9),
  Rejection(source: "const [...a == 1] = x;\nexport {};\n", code: "TS1005", start: 12),
  Rejection(source: "function f(a == 1) {}\nexport {};\n", code: "TS1005", start: 13),
  Rejection(source: "function f({ a == 1 }) {}\nexport {};\n", code: "TS1005", start: 15),
  Rejection(source: "interface I<T == number> {}\nexport {};\n", code: "TS1005", start: 14),
  Rejection(source: "type A<T == number> = T;\nexport {};\n", code: "TS1005", start: 9),
  Rejection(source: "const f = (a == 1) => a;\nexport {};\n", code: "TS1005", start: 19),
  Rejection(source: "const f = (a => 1) => a;\nexport {};\n", code: "TS1005", start: 19),
  Rejection(source: "let { a: b == 1 } = o;\nexport {};\n", code: "TS1005", start: 11),
  Rejection(source: "const o = { m(a == 1) {} };\nexport {};\n", code: "TS1005", start: 16),
  Rejection(source: "class C { m(a == 1) {} }\nexport {};\n", code: "TS1005", start: 14),
  Rejection(source: "const inst = (function f<T>(x: T)T : { return x; });\nexport {};\n", code: "TS1005", start: 33),
  Rejection(source: "const f = function g(a: number) T;\nexport {};\n", code: "TS1005", start: 32),
  Rejection(source: "const f = function (): number T {};\nexport {};\n", code: "TS1005", start: 30),
  Rejection(source: "namespace N { export default function f(): void x }\n", code: "TS1144", start: 48),
  Rejection(source: "interface <Sourceout T> {\n  get():\nexport {};\n", code: "TS1005", start: 21),
  Rejection(source: "interface 1;\nexport {};\n", code: "TS2427", start: 10),
  Rejection(source: "const sat = { a: 1 } satisfies Record<\nexport {};\n", code: "TS1005", start: 39),
  Rejection(source: "type A = Record<\nexport {};\n", code: "TS1005", start: 17),
  Rejection(source: "type A = [export];\nexport {};\n", code: "TS1110", start: 10),
  Rejection(source: "class C implements { Named\n  name(): string { return \"c\"; }\n}\nexport {};\n", code: "TS1005", start: 29),
  Rejection(source: "class C implements { a }\nexport {};\n", code: "TS1005", start: 25),
  Rejection(source: "class C implements A B {}\nexport {};\n", code: "TS1005", start: 21),
  Rejection(source: "interface Shape<T extends await = {}> {}\nexport {};\n", code: "TS1109", start: 32),
  Rejection(source: "interface S<T extends await> {}\nexport {};\n", code: "TS1109", start: 27),
  Rejection(source: "type S<T extends await = {}> = T;\nexport {};\n", code: "TS1109", start: 23),
  Rejection(source: "class C<T extends await = {}> {}\nexport {};\n", code: "TS1109", start: 24),
] {
  let failure = parse(row.source)
  assert failure.statements.is_empty() and failure.diagnostics.len() == 1, row.source
  assert failure.diagnostics[0].code == row.code and failure.diagnostics[0].span.start == row.start, row.source
}

assert parse("class A { #x = 1; m(o: any) { return #x in o; } }\nexport {};\n").diagnostics.is_empty()

## Forms whose meaning XTS does not follow fail closed instead of printing a guess.
for source in [
  "(eval) = 1;\nexport {};\n",
  "a++`x`;\nexport {};\n",
  "0b11n;\nexport {};\n",
  "0o17n;\nexport {};\n",
  "class A { y = 1; constructor(protected override x: number) { } }\nexport {};\n",
  "[a = { b = 1 }] = o;\nexport {};\n",
  "[eval] = o;\nexport {};\n",
  "let { [a, b]: x } = o;\nexport {};\n",
  "export { a as \"default\" };\nexport {};\n",
  "export { \"a\" as z } from \"q\";\nexport {};\n",
  "type T6 = -a;\nexport {};\n",
] {
  let parsed = parse(source)
  if parsed.diagnostics.is_empty() {
    assert printer.emit(parsed, false) is Err(_), source
  } else {
    assert parsed.diagnostics[0].category == .Unsupported, source
  }
}

for row in [
  Form(source: "class A { ; m() { }; x = 1; }\nexport {};", code: "class A { ; m() { } ; x = 1; }\nexport {};"),
  Form(source: "class A { static { }; get a() { return 1; }; }\nexport {};", code: "class A { static { } ; get a() { return 1; } ; }\nexport {};"),
  Form(source: "const v = { a: 1 }; const { a: a } = v;\nexport {};", code: "const v = { a: 1 };\nconst { a: a } = v;\nexport {};"),
  Form(source: "let { a, a } = o;\nexport {};\n", code: "let { a, a } = o;\nexport {};"),
  Form(source: "type F = <T>(x: T) => x is T & string;\nexport {};", code: "export {};"),
  Form(source: "type F = ({ a }: { a: any }, [b]: any[], ...c: any[]) => void;\nexport {};", code: "export {};"),
  Form(source: "type F = (x: unknown) => asserts x is string;\nexport {};", code: "export {};"),
  Form(source: "type T = typeof import(\"node:fs\").a.b;\nexport {};", code: "export {};"),
  Form(source: "declare const o: any; new (o.a() as any).b();\nexport {};", code: "new (o.a().b)();\nexport {};"),
  Form(source: "declare const o: any; new (new o() as any).b();\nexport {};", code: "new new o().b();\nexport {};"),
  Form(source: "(function a() { } as any)().foo();\nexport {};\n", code: "(function a() { }().foo());\nexport {};"),
  Form(source: "export default (class Foo {} as any);\n", code: "export default (class Foo { });"),
  Form(source: "class C extends (class {} as any) { }\nexport {};\n", code: "class C extends class { } { }\nexport {};"),
  Form(source: "<unknown>class {}\nexport {};\n", code: "class { };\nexport {};"),
  Form(source: "<unknown>class Foo {}\nexport {};\n", code: "class Foo { };\nexport {};"),
  Form(source: "class C extends (function () {} as any) { }\nexport {};\n", code: "class C extends function () { } { }\nexport {};"),
  Form(source: "export function f() { }\nexport default f;\n", code: "export function f() { }\nexport default f;"),
  Form(source: "export default xyzzy;\n", code: "export default xyzzy;"),
  Form(source: "export default Array;\n", code: "export default Array;"),
  Form(source: "const x = (class {} as any).x;\nexport {};\n", code: "const x = class { }.x;\nexport {};"),
  Form(source: "(function* () {} as any)();\nexport {};\n", code: "(function* () { })();\nexport {};"),
  Form(source: "(async function () {} as any)();\nexport {};\n", code: "(async function () { })();\nexport {};"),
  Form(source: "let x = 1; ++x ** 2;\nexport {};", code: "let x = 1;\n(++x) ** 2;\nexport {};"),
  Form(source: "class A { #a = 1; m() { let b: typeof this.#a; } }\nexport {};", code: "class A { #a = 1; m() { let b; } }\nexport {};"),
  Form(source: "class A { m() { return 1; } } class B extends A { m() { return class { [super.m()]() { } }; } }\nexport {};", code: "class A { m() { return 1; } }\nclass B extends A { m() { return class { [super.m()]() { } }; } }\nexport {};"),
  Form(source: "function f(cb: (x: any) => x is string) { } f((x): x is string => true);\nexport {};", code: "function f(cb) { }\nf((x) => true);\nexport {};"),
  Form(source: "namespace N { export const x = 1; }\nexport {};", code: "var N;\n(function (N) { N.x = 1; })(N || (N = {}));\nexport {};"),
  Form(source: "import { A } from \"m\";\nnamespace A { export const y = 1; }\nA.y;\nexport {};\n", code: "var A;\n(function (A) { A.y = 1; })(A || (A = {}));\nA.y;\nexport {};"),
  Form(source: "import * as N from \"m\";\nnamespace N { export const y = 1; }\n", code: "var N;\n(function (N) { N.y = 1; })(N || (N = {}));\nexport {};"),
  Form(source: "namespace N { export let x = 1, y = x; x = y; }\nf(N.x);\nexport {};", code: "var N;\n(function (N) { N.x = 1, N.y = N.x; N.x = N.y; })(N || (N = {}));\nf(N.x);\nexport {};"),
  Form(source: "export namespace N { export function f() { return g(); } export function g() { return f; } }", code: "export var N;\n(function (N) { function f() { return g(); } N.f = f; function g() { return f; } N.g = g; })(N || (N = {}));"),
  Form(source: "namespace A.B.C { export const x = 1; }\nexport {};", code: "var A;\n(function (A) { var B; (function (B) { var C; (function (C) { C.x = 1; })(C = B.C || (B.C = {})); })(B = A.B || (A.B = {})); })(A || (A = {}));\nexport {};"),
  Form(source: "namespace N { export class C { } export class D extends C { } }\nexport {};", code: "var N;\n(function (N) { class C { } N.C = C; class D extends C { } N.D = D; })(N || (N = {}));\nexport {};"),
  Form(source: "namespace N { const N = 1; export const y = N; }\nexport {};", code: "var N;\n(function (N_1) { const N = 1; N_1.y = N; })(N || (N = {}));\nexport {};"),
  Form(source: "namespace N { export const x = 1; function q(x: any) { return x; } export const z = x; }\nexport {};", code: "var N;\n(function (N) { N.x = 1; function q(x) { return x; } N.z = N.x; })(N || (N = {}));\nexport {};"),
  Form(source: "namespace N { export const x = 1; } namespace N { export const y = x; }\nexport {};", code: "var N;\n(function (N) { N.x = 1; })(N || (N = {}));\n(function (N) { N.y = N.x; })(N || (N = {}));\nexport {};"),
  Form(source: "namespace N { export enum E { A } } namespace N { export const e = E.A; }\nexport {};", code: "var N;\n(function (N) { let E; (function (E) { E[E[\"A\"] = 0] = \"A\"; })(E = N.E || (N.E = {})); })(N || (N = {}));\n(function (N) { N.e = N.E.A; })(N || (N = {}));\nexport {};"),
  Form(source: "namespace T { export type A = 1; interface B { } }\nexport {};", code: "export {};"),
  Form(source: "class C { } namespace C { export const x = 1; }\nexport {};", code: "class C { }\n(function (C) { C.x = 1; })(C || (C = {}));\nexport {};"),
  Form(source: "function C() { } namespace C { export const x = 1; }\nexport {};", code: "function C() { }\n(function (C) { C.x = 1; })(C || (C = {}));\nexport {};"),
  Form(source: "namespace N { export const x = 1; }\nimport y = N.x;\nf(y);\nexport {};", code: "var N;\n(function (N) { N.x = 1; })(N || (N = {}));\nvar y = N.x;\nf(y);\nexport {};"),
  Form(source: "namespace N { export const x = 1; }\nimport y = N.x;\nexport {};", code: "var N;\n(function (N) { N.x = 1; })(N || (N = {}));\nexport {};"),
  Form(source: "namespace N { export const x = 1; }\nexport import y = N.x;", code: "var N;\n(function (N) { N.x = 1; })(N || (N = {}));\nexport var y = N.x;"),
  Form(source: "namespace N { export type T = 1; }\nimport t = N.T;\nlet v: t;\nexport {};", code: "let v;\nexport {};"),
  Form(source: "import * as ns from './a.ts';\nexport import A = ns.A;\nexport {};\n", code: "import * as ns from './a.ts';\nexport var A = ns.A;"),
  Form(source: "import * as ns from './a.ts';\nimport A = ns.A;\nexport {};\n", code: "export {};"),
  Form(source: "import * as ns from './a.ts';\nimport A = ns.A;\nf(A);\n", code: "import * as ns from './a.ts';\nvar A = ns.A;\nf(A);"),
  Form(source: "namespace ns { export type T = 1; }\nexport import X = ns.T;\n", code: "export {};"),
  Form(source: "namespace ns { export const v = 1; }\nexport import X = ns.v;\n", code: "var ns;\n(function (ns) { ns.v = 1; })(ns || (ns = {}));\nexport var X = ns.v;"),
  Form(source: "import type fs = require(\"node:fs\");\nexport {};", code: "export {};"),
  Form(source: "import T = S.T;\n", code: "\"use strict\";\nvar T = S.T;"),
  Form(source: "export import T = S.T;\nvar y: T;\n", code: "export var T = S.T;\nvar y;"),
  Form(source: "export {};\nimport T = S.T;\n", code: "export {};"),
  Form(source: "interface I { }\nimport i = I;\n", code: "\"use strict\";\nvar i = I;"),
  Form(source: "declare namespace foo { const await: any; }\nimport await = foo.await;\n", code: "\"use strict\";\nvar await = foo.await;"),
  Form(source: "namespace x { interface c { } }\nexport import a = x.c;\nvar b: a;\n", code: "export var a = x.c;\nvar b;"),
  Form(source: "namespace A { export const x = 1; namespace B { export const x = 2; f(x); } f(x); }\nexport {};", code: "var A;\n(function (A) { A.x = 1; let B; (function (B) { B.x = 2; f(B.x); })(B || (B = {})); f(A.x); })(A || (A = {}));\nexport {};"),
  Form(source: "enum E { A } enum E { B = 1 }\nexport {};", code: "var E;\n(function (E) { E[E[\"A\"] = 0] = \"A\"; })(E || (E = {}));\n(function (E) { E[E[\"B\"] = 1] = \"B\"; })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { A } enum E { B }\nexport {};", code: "var E;\n(function (E) { E[E[\"A\"] = 0] = \"A\"; })(E || (E = {}));\n(function (E) { E[E[\"B\"] = 0] = \"B\"; })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { A = 1 } enum E { A = 2 }\nexport {};", code: "var E;\n(function (E) { E[E[\"A\"] = 1] = \"A\"; })(E || (E = {}));\n(function (E) { E[E[\"A\"] = 2] = \"A\"; })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { A = 'x' - 'y' }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = 'x' - 'y'] = \"A\"; })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { A = `t` }\nexport {};\n", code: "var E;\n(function (E) { E[\"A\"] = \"t\"; })(E || (E = {}));\nexport {};"),
  Form(source: "const enum E { A } f(E.A);\nexport {};\n", code: "f(0);\nexport {};"),
  Form(source: "export const enum E { A }\nexport {};\n", code: "export {};"),
  Form(source: "function foo(a?: string, b?: number, ...b: number[]) {}\nexport {};\n", code: "function foo(a, b, ...b) { }\nexport {};"),
  Form(source: "function f([a, a]) { }\nexport {};\n", code: "function f([a, a]) { }\nexport {};"),
  Form(source: "enum E { A = b }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = b] = \"A\"; })(E || (E = {}));\nexport {};"),
  Form(source: "declare enum E { X = 1 }\nenum E { Y = X }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"Y\"] = 1] = \"Y\"; })(E || (E = {}));\nexport {};"),
  Form(source: "declare enum E { A }\nexport { E as \"c d\" };\n", code: "export { E as \"c d\" };"),
  Form(source: "namespace N { declare enum E { A } }\nexport {};\n", code: "var N;\n(function (N) { })(N || (N = {}));\nexport {};"),
  Form(source: "enum E { A } const E = 1;\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = 0] = \"A\"; })(E || (E = {}));\nconst E = 1;\nexport {};"),
  Form(source: "enum E { A, A }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = 0] = \"A\"; E[E[\"A\"] = 1] = \"A\"; })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { A = B, B = 1 }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = 0] = \"A\"; E[E[\"B\"] = 1] = \"B\"; })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { A = B }\nenum E { B = 1 }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = 0] = \"A\"; })(E || (E = {}));\n(function (E) { E[E[\"B\"] = 1] = \"B\"; })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { A = x }\nconst x = 2;\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = x] = \"A\"; })(E || (E = {}));\nconst x = 2;\nexport {};"),
  Form(source: "namespace N { enum E { A = F.B } enum F { B = 2 } }\nexport {};\n", code: "var N;\n(function (N) { let E; (function (E) { E[E[\"A\"] = 0] = \"A\"; })(E || (E = {})); let F; (function (F) { F[F[\"B\"] = 2] = \"B\"; })(F || (F = {})); })(N || (N = {}));\nexport {};"),
  Form(source: "declare const enum CE { A }\nexport {};\n", code: "export {};"),
  Form(source: "export interface A { ['a']: number }", code: "export {};"),
  Form(source: "export type T = { -readonly [K in keyof B]: B[K] };", code: "export {};"),
  Form(source: "declare let x: number;\nexport default x;\n", code: "export default x;"),
  Form(source: "declare let x: number;\nexport { x };\n", code: "export { x };"),
  Form(source: "type A = { [K in \"a\"]?: 1 };\nexport {};", code: "export {};"),
  Form(source: "type A = { readonly [K in \"a\"]: 1 };\nexport {};", code: "export {};"),
  Form(source: "type A = { -readonly [K in \"a\"]-?: 1 };\nexport {};", code: "export {};"),
  Form(source: "type A = { +readonly [K in \"a\"]+?: 1; };\nexport {};", code: "export {};"),
  Form(source: "type A<T> = { [K in keyof T as `x\u{24}{K & string}`]: T[K] };\nexport {};", code: "export {};"),
  Form(source: "type A<T> = T extends (infer U extends string) ? U : never;\nexport {};", code: "export {};"),
  Form(source: "type A<T> = T extends [infer U extends string] ? U : never;\nexport {};", code: "export {};"),
  Form(source: "type A<T> = T extends infer U extends string ? U : never;\nexport {};", code: "export {};"),
  Form(source: "type A<T> = T extends { a: infer U extends string } ? U : never;\nexport {};", code: "export {};"),
  Form(source: "type A<T> = T extends (infer U extends number ? 1 : 0) ? 1 : 0;\nexport {};", code: "export {};"),
  Form(source: "type A<T> = T extends ((infer U) extends number ? 1 : 0) ? 1 : 0;\nexport {};", code: "export {};"),
  Form(source: "type A<T> = T extends (infer U extends number) ? 1 : 0;\nexport {};", code: "export {};"),
  Form(source: "type A = { [\"x\"]: 1 };\nexport {};", code: "export {};"),
  Form(source: "type A = { [1]: 1 };\nexport {};", code: "export {};"),
  Form(source: "declare const k: unique symbol; type A = { [k]: 1; [k](): void; get [k](): 1 };\nexport {};", code: "export {};"),
  Form(source: "type A = { get a(): 1; set a(v: 1) };\nexport {};", code: "export {};"),
  Form(source: "interface A { [x]: 1; }\nexport {};", code: "export {};"),
  Form(source: "type A = import(\"x\", { with: { \"resolution-mode\": \"import\" } }).B;\nexport {};", code: "export {};"),
  Form(source: "function f(x: any): x is string { return true }\nexport {};", code: "function f(x) { return true; }\nexport {};"),
  Form(source: "let f = (x: any): asserts x is string => { };\nexport {};", code: "let f = (x) => { };\nexport {};"),
  Form(source: "interface A extends B, C { }\nexport {};", code: "export {};"),
  Form(source: "interface A extends B.C<string> { }\nexport {};", code: "export {};"),
  Form(source: "interface A extends string { }\nexport {};", code: "export {};"),
  Form(source: "type A = typeof this;\nexport {};", code: "export {};"),
  Form(source: "type A = typeof x.y<string>;\nexport {};", code: "export {};"),
  Form(source: "type A = (typeof x)[\"y\"];\nexport {};", code: "export {};"),
  Form(source: "type A = [a: string, b?: number, ...c: string[]];\nexport {};", code: "export {};"),
  Form(source: "type A = [a: string, number];\nexport {};", code: "export {};"),
  Form(source: "type A = readonly string[];\nexport {};", code: "export {};"),
  Form(source: "type A = new () => void;\nexport {};", code: "export {};"),
  Form(source: "type A = abstract new () => void;\nexport {};", code: "export {};"),
  Form(source: "type A = keyof typeof x;\nexport {};", code: "export {};"),
  Form(source: "type A = -1n;\nexport {};", code: "export {};"),
  Form(source: "type A = 0x10;\nexport {};", code: "export {};"),
  Form(source: "type A = | \"a\" | \"b\";\nexport {};", code: "export {};"),
  Form(source: "type A = & B;\nexport {};", code: "export {};"),
  Form(source: "type A = (|\"a\");\nexport {};", code: "export {};"),
  Form(source: "type A = <T>(x: T) => T;\nexport {};", code: "export {};"),
  Form(source: "type A = `a\u{24}{string}b`;\nexport {};", code: "export {};"),
  Form(source: "type A = undefined | null;\nexport {};", code: "export {};"),
  Form(source: "type A = void[];\nexport {};", code: "export {};"),
  Form(source: "type A = this;\nexport {};", code: "export {};"),
  Form(source: "type A = symbol;\nexport {};", code: "export {};"),
  Form(source: "type A = { a?(): void };\nexport {};", code: "export {};"),
  Form(source: "type A = { new: 1; new(): 1 };\nexport {};", code: "export {};"),
  Form(source: "type A = { new?: 1 };\nexport {};", code: "export {};"),
  Form(source: "type A = import(\"x\");\nexport {};", code: "export {};"),
  Form(source: "type A = typeof import(\"x\");\nexport {};", code: "export {};"),
  Form(source: "type A = (new () => void)[];\nexport {};", code: "export {};"),
  Form(source: "type A = (abstract new () => void) | string;\nexport {};", code: "export {};"),
  Form(source: "type A = asserts;\nexport {};", code: "export {};"),
  Form(source: "type A = asserts.B;\nexport {};", code: "export {};"),
  Form(source: "type A = { asserts: 1 };\nexport {};", code: "export {};"),
  Form(source: "declare global { }\nexport {};", code: "export {};"),
  Form(source: "declare global\nexport {};\n", code: "export {};"),
  Form(source: "declare global { interface X { } }\nexport {};", code: "export {};"),
  Form(source: "declare module 'x';\nexport {};", code: "export {};"),
  Form(source: "declare module in {}\nexport {};\n", code: "declare;\nmodule in {};\nexport {};"),
  Form(source: "declare namespace in {}\nexport {};\n", code: "declare;\nnamespace in {};\nexport {};"),
  Form(source: "declare module instanceof {}\nexport {};\n", code: "declare;\nmodule instanceof {};\nexport {};"),
  Form(source: "declare namespace instanceof {}\nexport {};\n", code: "declare;\nnamespace instanceof {};\nexport {};"),
  Form(source: "declare x;\nexport {};\n", code: "declare;\nx;\nexport {};"),
  Form(source: "declare module 'x' { export { a }; const a: 1; import b from 'c'; export * from 'q'; export = a; }\nexport {};", code: "export {};"),
  Form(source: "declare module 'x' { export default function f(): void; }\nexport {};", code: "export {};"),
  Form(source: "declare module 'x' { export default class A { } }\nexport {};", code: "export {};"),
  Form(source: "declare module 'x' { export default interface A { } }\nexport {};", code: "export {};"),
  Form(source: "declare namespace N { export { a }; const a: 1; }\nexport {};", code: "export {};"),
  Form(source: "declare namespace N { import a = B.c; }\nexport {};", code: "export {};"),
  Form(source: "declare const x = 4;\nexport {};", code: "export {};"),
  Form(source: "declare const x = 'a', y = -1, z = true, w = 1n;\nexport {};", code: "export {};"),
  Form(source: "declare let {a}: any;\nexport {};", code: "export {};"),
  Form(source: "declare const enum E { A }\nexport {};", code: "export {};"),
  Form(source: "declare abstract class A { abstract f(): void; }\nexport {};", code: "export {};"),
  Form(source: "declare interface A { }\nexport {};", code: "export {};"),
  Form(source: "declare type A = 1;\nexport {};", code: "export {};"),
  Form(source: "export declare function f(): void;\nexport declare function f(x: any): void;\nexport {};", code: "export {};"),
  Form(source: "declare function f(): void;\nfunction f() { }\nexport {};", code: "function f() { }\nexport {};"),
  Form(source: "export declare namespace A { const x: 1 }\nexport {};", code: "export {};"),
  Form(source: "declare namespace A { const x: 1 }\nexport { A };\nexport {};", code: "export { A };"),
  Form(source: "declare namespace A { type x = 1 }\nexport { A };\nexport {};", code: "export {};"),
  Form(source: "declare const x: any;\nexport { x };\nexport {};", code: "export { x };"),
  Form(source: "declare function f(): void;\nexport { f as g };\nexport {};", code: "export { f as g };"),
  Form(source: "declare class C { }\nexport default C;\nexport {};", code: "export default C;"),
  Form(source: "declare namespace A.B { }\nexport {};", code: "export {};"),
  Form(source: "declare module 'x' { global { } }\nexport {};", code: "export {};"),
  Form(source: "export default abstract class A { }", code: "export default class A { }"),
  Form(source: "declare namespace A { const x: 1 }\nexport { A };\nexport {};\n", code: "export { A };"),
  Form(source: "declare const x: any;\nexport { x };\nexport {};\n", code: "export { x };"),
  Form(source: "declare function f(): void;\nexport { f as g };\nexport {};\n", code: "export { f as g };"),
  Form(source: "declare class C { }\nexport default C;\nexport {};\n", code: "export default C;"),
  Form(source: "let f = (x: any): asserts x is string => { };\nexport {};\n", code: "let f = (x) => { };\nexport {};"),
  Form(source: "declare class A {}\nnamespace A { export const x = 1; }\nexport {};\n", code: "var A;\n(function (A) { A.x = 1; })(A || (A = {}));\nexport {};"),
  Form(source: "declare class eval {}\nexport {};\n", code: "export {};"),
  Form(source: "function simple(a: number) {\n  'use strict';\n}\nexport {};\n", code: "function simple(a) { 'use strict'; }\nexport {};"),
  Form(source: "function ok(value: any): value is number { return true }\nexport {};\n", code: "function ok(value) { return true; }\nexport {};"),
  Form(source: "declare enum ok { A = 1, B }\nexport {};\n", code: "export {};"),
  Form(source: "declare enum ok { A = 1 << 2 }\nexport {};\n", code: "export {};"),
  Form(source: "declare namespace A { const x: 1 }\nclass A {}\nexport {};\n", code: "class A { }\nexport {};"),
  Form(source: "declare function A(): void\ndeclare namespace A { const y: 1 }\nexport {};\n", code: "export {};"),
  Form(source: "declare class C { private x; #y; private z(); }\nexport {};\n", code: "export {};"),
  Form(source: "export @f class A { }\nexport {};\n", code: "export @f class A { }"),
  Form(source: "class A { @f [k]() { } }\nexport {};\n", code: "class A { @f [k]() { } }\nexport {};"),
  Form(source: "const cc = @f class { };\nexport {};\n", code: "const cc = @f class { };\nexport {};"),
  Form(source: "const f = <T>(await: T) => 1;\nexport {};\n", code: "const f = (await) => 1;\nexport {};"),
  Form(source: "declare const dec: any;\nvar v = @dec class C { static p = 1 };\nexport {};\n", code: "var v = @dec class C { static p = 1; };\nexport {};"),
  Form(source: "declare const dec: any;\nvar v = @dec class {};\nexport {};\n", code: "var v = @dec class { };\nexport {};"),
  Form(source: "declare const dec: any;\nexport @dec class C4 {}\nexport {};\n", code: "export @dec class C4 { }"),
  Form(source: "declare const dec: any;\nexport default @dec class C5 {}\nexport {};\n", code: "export default @dec class C5 { }"),
  Form(source: "declare const dec: any;\nexport @dec abstract class C11 {}\nexport {};\n", code: "export @dec class C11 { }"),
  Form(source: "declare const dec: any;\nexport default @dec abstract class C12 {}\nexport {};\n", code: "export default @dec class C12 { }"),
  Form(source: "declare const dec: any;\nexport default @dec class {}\nexport {};\n", code: "export default @dec class { }"),
  Form(source: "declare const dec: any;\n@dec export default class C7 {}\nexport {};\n", code: "@dec export default class C7 { }"),
  Form(source: "declare const dec: any;\nclass C { @dec [\"1\"]() {} }\nexport {};\n", code: "class C { @dec [\"1\"]() { } }\nexport {};"),
  Form(source: "declare const dec: any;\nclass C { @dec() [\"m\"]() {} }\nexport {};\n", code: "class C { @dec() [\"m\"]() { } }\nexport {};"),
  Form(source: "declare const dec: any;\nclass C { @dec [\"f\"]: any; }\nexport {};\n", code: "class C { @dec [\"f\"]; }\nexport {};"),
  Form(source: "declare const dec: any;\nclass C { @dec(2) [\"f\"] = 2; }\nexport {};\n", code: "class C { @dec(2) [\"f\"] = 2; }\nexport {};"),
  Form(source: "declare const dec: any;\n(@dec class C {});\nexport {};\n", code: "(@dec class C { });\nexport {};"),
  Form(source: "declare const dec: any;\n(@dec class {});\nexport {};\n", code: "(@dec class { });\nexport {};"),
  Form(source: "declare const dec: any;\nclass C { get x() { return 1 } @dec set x(v) {} }\nexport {};\n", code: "class C { get x() { return 1; } @dec set x(v) { } }\nexport {};"),
  Form(source: "export {} from \"q\";\nimport {} from \"q\";\nexport {};\n", code: "export {};"),
  Form(source: "import source x from \"q\";\nx;\n", code: "import source x from \"q\";\nx;"),
  Form(source: "import defer * as ns from \"q\";\nns;\n", code: "import defer * as ns from \"q\";\nns;"),
  Form(source: "import { \"x y\" as b } from \"q\";\nb;\n", code: "import { \"x y\" as b } from \"q\";\nb;"),
  Form(source: "export default interface I { }\nexport default class A { }\n", code: "export default class A { }"),
  Form(source: "namespace N { export const { a, b: { c = 1 } } = o(); }\nexport {};\n", code: "var N;\n(function (N) { var _a, _b; _a = o(), N.a = _a.a, _b = _a.b.c, N.c = _b === void 0 ? 1 : _b; })(N || (N = {}));\nexport {};"),
  Form(source: "namespace N { export const [d, [e] = [2]] = o; }\nexport {};\n", code: "var N;\n(function (N) { var _a, _b; N.d = o[0], _a = o[1], _b = _a === void 0 ? [2] : _a, N.e = _b[0]; })(N || (N = {}));\nexport {};"),
  Form(source: "for (using x of o) {}\nexport {};\n", code: "for (using x of o) { }\nexport {};"),
  Form(source: "enum E { [\"a\"] = 2, b }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"a\"] = 2] = \"a\"; E[E[\"b\"] = 3] = \"b\"; })(E || (E = {}));\nexport {};"),
  Form(source: "var o = { [+\"bar\"]: 0 };\nexport {};\n", code: "var o = { [+\"bar\"]: 0 };\nexport {};"),
  Form(source: "(0,eval)(\"10\");\nexport {};\n", code: "(0, eval)(\"10\");\nexport {};"),
  Form(source: "eval(\"1\");\nexport {};\n", code: "eval(\"1\");\nexport {};"),
  Form(source: "var a = import.source(\"./a\");\nexport {};\n", code: "var a = import.source(\"./a\");\nexport {};"),
  Form(source: "import.defer(\"a\");\nexport {};\n", code: "import.defer(\"a\");\nexport {};"),
  Form(source: "class C { [x: string]: any; [y: number]: any }\nexport {};\n", code: "class C { }\nexport {};"),
  Form(source: "class C { [x]: any }\nexport {};\n", code: "class C { [x]; }\nexport {};"),
  Form(source: "for (let of of []) {}\nexport {};\n", code: "for (let of of []) { }\nexport {};"),
  Form(source: "for (using x of []) {}\nexport {};\n", code: "for (using x of []) { }\nexport {};"),
  Form(source: "for (using d1 = null, d2 = null;;) {}\nexport {};\n", code: "for (using d1 = null, d2 = null; ; ) { }\nexport {};"),
  Form(source: "for (await using x of []) {}\nexport {};\n", code: "for (await using x of []) { }\nexport {};"),
  Form(source: "for await (using x of []) {}\nexport {};\n", code: "for await (using x of []) { }\nexport {};"),
  Form(source: "for (using of = null;;) break;\nexport {};\n", code: "for (using of = null; ; ) break;\nexport {};"),
  Form(source: "using [a] = null;\nexport {};\n", code: "using[a] = null;\nexport {};"),
  Form(source: "var o = { get 0.0() { return ''; }, set 0(n) { } };\nexport {};\n", code: "var o = { get 0.0() { return ''; }, set 0(n) { } };\nexport {};"),
  Form(source: "namespace N { export interface I { } }\nimport II = N.I;\nexport { II };\n", code: "export {};"),
  Form(source: "namespace M {\n  namespace N {\n    class C { }\n  }\n  import R = N;\n  export import X = R;\n}\n", code: "\"use strict\";\nvar M;\n(function (M) { let N; (function (N) { class C { } })(N || (N = {})); var R = N; M.X = R; })(M || (M = {}));"),
  Form(source: "const enum E { A = 1, B = \"w\" as string }\nexport const v = E.A;\nexport {};\n", code: "export const v = 1;"),
  Form(source: "const enum D { d = 10, e = 1 + f(), g = 2 }\nexport {};\n", code: "export {};"),
  Form(source: "const v: Color = Color.Green;\nconst v2: ConstColor = ConstColor.Green;\nenum Color { Red, Green, Blue }\nconst enum ConstColor { Red, Green, Blue }\nexport {};\n", code: "const v = Color.Green;\nconst v2 = 1;\nvar Color;\n(function (Color) { Color[Color[\"Red\"] = 0] = \"Red\"; Color[Color[\"Green\"] = 1] = \"Green\"; Color[Color[\"Blue\"] = 2] = \"Blue\"; })(Color || (Color = {}));\nexport {};"),
  Form(source: "const enum S { Type = \"Type\" }\nconst v = S.Type;\nexport {};\n", code: "const v = \"Type\";\nexport {};"),
  Form(source: "enum A { X = \"\".length, Y = X }\nexport {};\n", code: "var A;\n(function (A) { A[A[\"X\"] = \"\".length] = \"X\"; A[A[\"Y\"] = A.X] = \"Y\"; })(A || (A = {}));\nexport {};"),
  Form(source: "const enum En { A, B, C, D }\nfunction f(a: En) { return a === En[\"\\u{44}\"]; }\nexport {};\n", code: "function f(a) { return a === 3; }\nexport {};"),
  Form(source: "const enum E { A }\nvar x = E[\"B\"];\nexport {};\n", code: "var x = E[\"B\"];\nexport {};"),
  Form(source: "const enum G { A = 1 }\nvar z = G;\nexport {};\n", code: "var z = G;\nexport {};"),
  Form(source: "function f(): number { return 2; }\nconst foo = f();\nconst enum E { A = foo, B }\nexport const x = E.B;\n", code: "function f() { return 2; }\nconst foo = f();\nexport const x = E.B;"),
  Form(source: "function f(): number { return 2; }\nconst enum E { A = f(), B = 3 }\nexport const x = E.A;\nexport const y = E.B;\n", code: "function f() { return 2; }\nexport const x = E.A;\nexport const y = 3;"),
  Form(source: "namespace x {}\nnamespace d { export import a = x.A; }\nexport {};\n", code: "var d;\n(function (d) { d.a = x.A; })(d || (d = {}));\nexport {};"),
  Form(source: "declare namespace c { export const enum A { B } }\nnamespace d { export import B = c.A; }\nexport {};\n", code: "var d;\n(function (d) { })(d || (d = {}));\nexport {};"),
  Form(source: "namespace A { export namespace B { export namespace C { export const enum E { V1 = 1, V2 = A.B.C.E.V1 | 100 } } } }\nimport I = A.B.C.E;\nexport const v = I.V2;\nexport {};\n", code: "export const v = 101;"),
  Form(source: "enum E { A = 2 ** 3, B = 2 ** -1, C = 0 ** 0, D = (-2) ** 3, E1 = 1 ** Infinity, F = 1 ** NaN, G = (-1) ** Infinity, H = 2 ** 0, I = 0 ** -1, J = Infinity ** 0, K = NaN ** 0, L = (2 ** 63) ** 1, M = (2 ** 63) ** 2, N = (-(2 ** 63)) ** 3, O = (2 ** 63 - 1024) ** 1 }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = 8] = \"A\"; E[E[\"B\"] = 0.5] = \"B\"; E[E[\"C\"] = 1] = \"C\"; E[E[\"D\"] = -8] = \"D\"; E[E[\"E1\"] = NaN] = \"E1\"; E[E[\"F\"] = NaN] = \"F\"; E[E[\"G\"] = NaN] = \"G\"; E[E[\"H\"] = 1] = \"H\"; E[E[\"I\"] = Infinity] = \"I\"; E[E[\"J\"] = 1] = \"J\"; E[E[\"K\"] = 1] = \"K\"; E[E[\"L\"] = 9223372036854776000] = \"L\"; E[E[\"M\"] = 8.507059173023462e+37] = \"M\"; E[E[\"N\"] = -7.846377169233351e+56] = \"N\"; E[E[\"O\"] = 9223372036854775000] = \"O\"; })(E || (E = {}));\nexport {};"),
  Form(source: "namespace A { export namespace B { export namespace C { export const enum E { V1 = 1, V2 = A.B.C.E.V1 | 100 } } } }\nnamespace A { export namespace B { export namespace C { export const enum E { V3 = A.B.C.E[\"V2\"] & 200, V4 = A.B.C.E[`V1`] << 1 } } } }\nexport const x = A.B.C.E.V3;\nexport const y = A.B.C.E.V4;\nexport {};\n", code: "export const x = 64;\nexport const y = 2;"),
  Form(source: "var y = \"line 1\\\r\nline 2\";\nexport {};\n", code: "var y = \"line 1\\\r\nline 2\";\nexport {};"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## Decorators written around export and default keep their written place while the checker reports the modifier error.
for row in [
  ModifierForm(source: "declare const dec: any;\nexport @dec default class C3 {}\nexport {};\n", printed: "export @dec default class C3 { }", error: "TS1206"),
  ModifierForm(source: "declare const dec: any;\n@dec export @dec class C6 {}\nexport {};\n", printed: "@dec export @dec class C6 { }", error: "TS8038"),
  ModifierForm(source: "declare const dec: any;\n@dec export default @dec class C7 {}\nexport {};\n", printed: "@dec export default @dec class C7 { }", error: "TS8038"),
  ModifierForm(source: "declare const dec: any;\n@dec export default class C2 {}\nexport {};\n", printed: "@dec export default class C2 { }", error: ""),
  ModifierForm(source: "declare const dec: any;\n@dec export class C1 {}\nexport {};\n", printed: "@dec export class C1 { }", error: ""),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty(), row.source
  let code = if parsed.checks.is_empty() { "" } else { parsed.checks[0].code }
  assert code == row.error and parsed.checks.len() <= 1, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## The first error of each source is tsc's, at tsc's position.
type Refusal = {source: Str, code: Str, start: Int}
for row in [
  Refusal(source: "{ continue; }\nexport {};", code: "TS1104", start: 2),
  Refusal(source: "if (1) { break; }\nexport {};", code: "TS1105", start: 9),
  Refusal(source: "a: { () => { break a; } }\nexport {};", code: "TS1107", start: 13),
  Refusal(source: "while (1) { function f() { continue; } }\nexport {};", code: "TS1107", start: 27),
  Refusal(source: "class A { constructor(); }\nexport {};", code: "TS2390", start: 10),
  Refusal(source: "class A { const x = 1; }\nexport {};", code: "TS1248", start: 16),
  Refusal(source: "class A { export x = 1; }\nexport {};", code: "TS1031", start: 10),
  Refusal(source: "class A { in x = 1; }\nexport {};", code: "TS1274", start: 10),
  Refusal(source: "class A { declare x = 1; }\nexport {};", code: "TS1039", start: 22),
  Refusal(source: "class A { #a = 1; static #a = 2; }\nexport {};", code: "TS2804", start: 10),
  Refusal(source: "class C { #x() {} #x() {} }\nexport {};\n", code: "TS2393", start: 10),
  Refusal(source: "class C { get #x() { return 1; } #x() {} }\nexport {};\n", code: "TS2300", start: 14),
  Refusal(source: "let a, ;\nexport {};", code: "TS1009", start: 5),
  Refusal(source: "interface A { } interface B { } class C implements A implements B { }\nexport {};", code: "TS1175", start: 53),
  Refusal(source: "interface A { } interface B implements A { }\nexport {};", code: "TS1176", start: 28),
  Refusal(source: "type F = (...x) => void;\nexport {};", code: "TS7019", start: 10),
  Refusal(source: "class A extends null { constructor() { super(); } }\nexport {};", code: "TS17005", start: 39),
  Refusal(source: "class A { } class B extends A { [(super(), \"a\")]() { } }\nexport {};", code: "TS2466", start: 34),
  Refusal(source: "class A { m() { let arguments = 1; } }\nexport {};", code: "TS1210", start: 20),
  Refusal(source: "let eval = 1;\nexport {};", code: "TS1215", start: 4),
  Refusal(source: "import fs = require(\"node:fs\");\nfs;", code: "TS1202", start: 0),
  Refusal(source: "const q = 1;\nexport = q;", code: "TS1203", start: 13),
  Refusal(source: "/x/++;\nexport {};", code: "TS2356", start: 0),
  Refusal(source: "(function () { })++;\nexport {};", code: "TS2356", start: 0),
  Refusal(source: "`a`++;\nexport {};", code: "TS2356", start: 0),
  Refusal(source: "++/x/;\nexport {};", code: "TS2356", start: 2),
  Refusal(source: "(1)++;\nexport {};", code: "TS2357", start: 0),
  Refusal(source: "(null)++;\nexport {};", code: "TS2357", start: 0),
  Refusal(source: "('a')++;\nexport {};", code: "TS2356", start: 0),
  Refusal(source: "declare namespace NN { f(); }\nexport {};\n", code: "TS1036", start: 23),
  Refusal(source: "export interface A { get x() }", code: "TS7033", start: 25),
  Refusal(source: "export type T = { a: number; a: string };", code: "TS2300", start: 18),
  Refusal(source: "export interface A { a: number; a: string }", code: "TS2300", start: 21),
  Refusal(source: "export interface A { a: number; a: number }", code: "TS2300", start: 21),
  Refusal(source: "export interface A { m(): void; m: number }", code: "TS2300", start: 21),
  Refusal(source: "export interface A { [k: string]: number; [k: string]: string }", code: "TS2374", start: 21),
  Refusal(source: "export interface A { [k: string]: number; [j: string]: number }", code: "TS2374", start: 21),
  Refusal(source: "export interface A { a?: number; a: number }", code: "TS2300", start: 21),
  Refusal(source: "export interface A { 'a': number; a: string }", code: "TS2300", start: 21),
  Refusal(source: "export interface A { 1: number; '1': string }", code: "TS2300", start: 21),
  Refusal(source: "declare global { var a: number; }\n", code: "TS2669", start: 8),
  Refusal(source: "declare global { interface I { a: number } }\n", code: "TS2669", start: 8),
  Refusal(source: "export interface A { get x(): number; get x(): number }", code: "TS2300", start: 25),
  Refusal(source: "export interface A { set x(v: number); set x(v: number) }", code: "TS2300", start: 25),
  Refusal(source: "export interface A { get x(): number; x: number }", code: "TS2300", start: 25),
  Refusal(source: "export interface A { readonly a: number; a: number }", code: "TS2300", start: 30),
  Refusal(source: "export type T = { get x(): number; get x(): number };", code: "TS2300", start: 22),
  Refusal(source: "declare const x: number = 1;\nexport {};\n", code: "TS1039", start: 26),
  Refusal(source: "declare let x: number = 1;\nexport {};\n", code: "TS1039", start: 24),
  Refusal(source: "declare function f() {}\nexport {};\n", code: "TS1183", start: 21),
  Refusal(source: "function f() { declare const x: number; }\nexport {};\n", code: "TS1184", start: 15),
  Refusal(source: "function f() { declare global { } }\nexport {};\n", code: "TS1234", start: 15),
  Refusal(source: "declare global { global { } }\nexport {};\n", code: "TS2669", start: 17),
  Refusal(source: "declare global { declare var a: number; }\nexport {};\n", code: "TS1038", start: 17),
  Refusal(source: "declare global { interface I { a: number } export {} }\nexport {};\n", code: "TS2666", start: 43),
  Refusal(source: "declare let x;\nexport {};\n", code: "TS7005", start: 12),
  Refusal(source: "declare var a, b;\nexport {};\n", code: "TS7005", start: 12),
  Refusal(source: "type A = { [K in \"a\"] };\nexport {};", code: "TS7039", start: 9),
  Refusal(source: "type A = { [K in \"a\"]: 1, b: 2 };\nexport {};", code: "TS1005", start: 24),
  Refusal(source: "type A = { get a() };\nexport {};", code: "TS7033", start: 15),
  Refusal(source: "type A = { get a() { return 1 } };\nexport {};", code: "TS1183", start: 19),
  Refusal(source: "type A = { set a(v: any) { } };\nexport {};", code: "TS1183", start: 25),
  Refusal(source: "type A = { set a(v: any): void };\nexport {};", code: "TS1095", start: 15),
  Refusal(source: "interface A { [x: string] }\nexport {};", code: "TS7062", start: 14),
  Refusal(source: "interface A { [x: number]; }\nexport {};", code: "TS7062", start: 14),
  Refusal(source: "interface A { [x?: number]: 1; }\nexport {};", code: "TS1019", start: 16),
  Refusal(source: "interface A { [...x: number[]]: 1; }\nexport {};", code: "TS1017", start: 15),
  Refusal(source: "interface A { [x: string, y: string]: 1; }\nexport {};", code: "TS1096", start: 15),
  Refusal(source: "interface A { [x] }\nexport {};", code: "TS7008", start: 14),
  Refusal(source: "interface A { [x: string = \"\"]: 1; }\nexport {};", code: "TS1020", start: 15),
  Refusal(source: "interface A { [public x: string]: 1; }\nexport {};", code: "TS1018", start: 22),
  Refusal(source: "interface A { [public a] }\nexport {};", code: "TS1018", start: 22),
  Refusal(source: "interface A { []: number }\nexport {};", code: "TS1096", start: 14),
  Refusal(source: "interface A { [k: string,]: number }\nexport {};", code: "TS1025", start: 24),
  Refusal(source: "async class C {}\nexport {};\n", code: "TS1042", start: 0),
  Refusal(source: "async enum E { A }\nexport {};\n", code: "TS1042", start: 0),
  Refusal(source: "async interface I {}\nexport {};\n", code: "TS1042", start: 0),
  Refusal(source: "async namespace M {}\nexport {};\n", code: "TS1042", start: 0),
  Refusal(source: "public interface I {}\nexport {};\n", code: "TS1044", start: 0),
  Refusal(source: "static interface I {}\nexport {};\n", code: "TS1044", start: 0),
  Refusal(source: "protected class C {}\nexport {};\n", code: "TS1044", start: 0),
  Refusal(source: "namespace N { public class C { } }\nexport {};\n", code: "TS1044", start: 14),
  Refusal(source: "interface A { (x: any); }\nexport {};", code: "TS7020", start: 14),
  Refusal(source: "interface A { new (x: any); }\nexport {};", code: "TS7013", start: 14),
  Refusal(source: "interface A { (x); }\nexport {};", code: "TS7020", start: 14),
  Refusal(source: "interface A { \"a\"; }\nexport {};", code: "TS7008", start: 14),
  Refusal(source: "interface A { \"a\"(); }\nexport {};", code: "TS7010", start: 14),
  Refusal(source: "interface A { 1; }\nexport {};", code: "TS7008", start: 14),
  Refusal(source: "interface A { a: 1; a: 1 }\nexport {};", code: "TS2300", start: 14),
  Refusal(source: "interface A { a: 1; b: 2; a(): void }\nexport {};", code: "TS2300", start: 14),
  Refusal(source: "interface A { a: 1; \"a\": 1 }\nexport {};", code: "TS2300", start: 14),
  Refusal(source: "interface A { [x: string]: 1; [y: string]: 1 }\nexport {};", code: "TS2374", start: 14),
  Refusal(source: "interface A { a: 1 = 1 }\nexport {};", code: "TS1246", start: 21),
  Refusal(source: "type A = { a: 1 = 1 };\nexport {};", code: "TS1247", start: 18),
  Refusal(source: "type A = string?;\nexport {};", code: "TS17019", start: 9),
  Refusal(source: "type A = ?string;\nexport {};", code: "TS17020", start: 9),
  Refusal(source: "type A = !string;\nexport {};", code: "TS17020", start: 9),
  Refusal(source: "type A = string!;\nexport {};", code: "TS17019", start: 9),
  Refusal(source: "let a: x is string;\nexport {};", code: "TS1005", start: 9),
  Refusal(source: "type A = asserts x;\nexport {};", code: "TS1228", start: 9),
  Refusal(source: "type A = (string) => void;\nexport {};", code: "TS7051", start: 10),
  Refusal(source: "type A = (x = 1) => void;\nexport {};", code: "TS2371", start: 10),
  Refusal(source: "type A = (x: number = 1) => void;\nexport {};", code: "TS2371", start: 10),
  Refusal(source: "type A = (a?, ...b?) => void;\nexport {};", code: "TS7006", start: 10),
  Refusal(source: "type A<T, T> = 1;\nexport {};", code: "TS2300", start: 10),
  Refusal(source: "interface A extends { }\nexport {};", code: "TS1097", start: 19),
  Refusal(source: "interface A { } interface B extends A extends A { }\nexport {};", code: "TS1172", start: 38),
  Refusal(source: "interface string { }\nexport {};", code: "TS2427", start: 10),
  Refusal(source: "type string = 1;\nexport {};", code: "TS2457", start: 5),
  Refusal(source: "interface A<T = string, U> { }\nexport {};", code: "TS2706", start: 24),
  Refusal(source: "type A = [a?: string, b: number];\nexport {};", code: "TS1257", start: 22),
  Refusal(source: "type A = [string?, number];\nexport {};", code: "TS1257", start: 19),
  Refusal(source: "type A = [...string[], ...number[]];\nexport {};", code: "TS1265", start: 23),
  Refusal(source: "type A = [...a?: string[]];\nexport {};", code: "TS5085", start: 10),
  Refusal(source: "type A = [element: string?];\nexport {};\n", code: "TS5086", start: 19),
  Refusal(source: "type A = [...string?];\nexport {};\n", code: "TS17019", start: 13),
  Refusal(source: "type A = readonly string;\nexport {};", code: "TS1354", start: 9),
  Refusal(source: "type A = { a; b, c };\nexport {};", code: "TS7008", start: 11),
  Refusal(source: "type A = { a: 1 b: 2 };\nexport {};", code: "TS1005", start: 16),
  Refusal(source: "type A = { readonly a?: 1; readonly b(): void };\nexport {};", code: "TS1024", start: 27),
  Refusal(source: "type A = { public a: 1 };\nexport {};", code: "TS1070", start: 11),
  Refusal(source: "type A = { async a(): void };\nexport {};", code: "TS1070", start: 11),
  Refusal(source: "type A = { static a: 1 };\nexport {};", code: "TS1070", start: 11),
  Refusal(source: "type A = { *a(): void };\nexport {};", code: "TS1131", start: 11),
  Refusal(source: "type A = () => ;\nexport {};", code: "TS1110", start: 15),
  Refusal(source: "type A = ;\nexport {};", code: "TS1110", start: 9),
  Refusal(source: "type T\n", code: "TS1110", start: 6),
  Refusal(source: "export type test\n", code: "TS1110", start: 16),
  Refusal(source: "type A = Array<string,>;\nexport {};", code: "TS1009", start: 21),
  Refusal(source: "type A = { get(): 1; set(): 1; get: 1 };\nexport {};", code: "TS2300", start: 11),
  Refusal(source: "type A = infer U;\nexport {};", code: "TS1338", start: 9),
  Refusal(source: "import type * as a from './a.ts';\nimport A = a.A;\n", code: "TS1380", start: 45),
  Refusal(source: "module A { }\nexport {};", code: "TS1540", start: 7),
  Refusal(source: "module A { export const x = 1; }\nexport {};", code: "TS1540", start: 7),
  Refusal(source: "declare module A { }\nexport {};", code: "TS1540", start: 15),
  Refusal(source: "declare module 'x' { const a = 1; a; }\nexport {};", code: "TS1036", start: 34),
  Refusal(source: "declare namespace N { export default 1; }\nexport {};", code: "TS1319", start: 22),
  Refusal(source: "declare namespace N { export = a; }\nexport {};", code: "TS1063", start: 22),
  Refusal(source: "declare namespace N { import a from 'b'; }\nexport {};", code: "TS1147", start: 36),
  Refusal(source: "declare namespace N { import a = require('b'); }\nexport {};", code: "TS1147", start: 41),
  Refusal(source: "declare namespace N { declare const x: 1; }\nexport {};", code: "TS1038", start: 22),
  Refusal(source: "declare namespace N { if (1) { } }\nexport {};", code: "TS1036", start: 22),
  Refusal(source: "declare namespace N { const a, b; }\nexport {};", code: "TS7005", start: 28),
  Refusal(source: "declare namespace N { function f(); }\nexport {};", code: "TS7010", start: 31),
  Refusal(source: "declare function f();\nexport {};", code: "TS7010", start: 17),
  Refusal(source: "declare function f(x);\nexport {};", code: "TS7010", start: 17),
  Refusal(source: "declare function f(x): void { }\nexport {};", code: "TS7006", start: 19),
  Refusal(source: "declare function f() { }\nexport {};", code: "TS1183", start: 21),
  Refusal(source: "declare async function f(): any;\nexport {};", code: "TS1040", start: 8),
  Refusal(source: "declare function* f(): any;\nexport {};", code: "TS1221", start: 16),
  Refusal(source: "declare var x;\nexport {};", code: "TS7005", start: 12),
  Refusal(source: "declare var x, y: string;\nexport {};", code: "TS7005", start: 12),
  Refusal(source: "declare var x = 4;\nexport {};", code: "TS1039", start: 16),
  Refusal(source: "declare const x: number = 4;\nexport {};", code: "TS1039", start: 26),
  Refusal(source: "declare let x: number = 4;\nexport {};", code: "TS1039", start: 24),
  Refusal(source: "declare import a = b;\nexport {};", code: "TS1079", start: 0),
  Refusal(source: "class B {}\nclass A extends B extends B {}\nexport {};\n", code: "TS1172", start: 29),
  Refusal(source: "class B {}\nclass A extends B, D {}\nexport {};\n", code: "TS1174", start: 30),
  Refusal(source: "class B {}\ninterface A { readonly a: 1; a: 1 }\nexport {};\n", code: "TS2300", start: 34),
  Refusal(source: "class B {}\ninterface A { get x(): 1; get x(): 1 }\nexport {};\n", code: "TS2300", start: 29),
  Refusal(source: "class B {}\ninterface A extends {} {}\nexport {};\n", code: "TS2499", start: 31),
  Refusal(source: "class B {}\ninterface A extends { a } {}\nexport {};\n", code: "TS2499", start: 31),
  Refusal(source: "class B {}\ninterface A extends 1 {}\nexport {};\n", code: "TS2499", start: 31),
  Refusal(source: "class B {}\ninterface A extends foo() {}\nexport {};\n", code: "TS2499", start: 31),
  Refusal(source: "class B {}\ninterface A extends {}\nexport {};\n", code: "TS1097", start: 30),
  Refusal(source: "class B {}\nclass A extends B, {}\nexport {};\n", code: "TS1009", start: 28),
  Refusal(source: "class B {}\nclass A implements B extends D {}\nexport {};\n", code: "TS1173", start: 32),
  Refusal(source: "class B {}\nclass A extends void {}\nexport {};\n", code: "TS1109", start: 27),
  Refusal(source: "declare global { export {} }\nexport {};\n", code: "TS2666", start: 17),
  Refusal(source: "declare global { import x from \"y\"; }\nexport {};\n", code: "TS2667", start: 17),
  Refusal(source: "function f() { declare namespace N { } }\nexport {};\n", code: "TS1235", start: 15),
  Refusal(source: "function f() { namespace N { } }\nexport {};\n", code: "TS1235", start: 15),
  Refusal(source: "{ module \"x\" { } }\nexport {};\n", code: "TS1234", start: 2),
  Refusal(source: "{ import a = b; }\nexport {};\n", code: "TS1232", start: 2),
  Refusal(source: "{ export const a = 1; }\nexport {};\n", code: "TS1184", start: 2),
  Refusal(source: "{ import \"x\"; }\nexport {};\n", code: "TS1232", start: 2),
  Refusal(source: "{ export {} }\nexport {};\n", code: "TS1233", start: 2),
  Refusal(source: "function f() { export default 1 }\nexport {};\n", code: "TS1258", start: 15),
  Refusal(source: "{ export = a }\nexport {};\n", code: "TS1231", start: 2),
  Refusal(source: "#foo in {};\nexport {};\n", code: "TS18016", start: 0),
  Refusal(source: "function f() { declare function g(a: string): void; g(\"\") }\nexport {};\n", code: "TS1184", start: 15),
  Refusal(source: "declare let v!: number;\nexport {};\n", code: "TS1255", start: 13),
  Refusal(source: "class A {\n", code: "TS1005", start: 10),
  Refusal(source: "try {}\n", code: "TS1472", start: 7),
  Refusal(source: "declare module \"x\" with { type: \"css\" } {}\n", code: "TS1550", start: 15),
  Refusal(source: "declare class D4 { x = 1; }\nexport {};\n", code: "TS1039", start: 23),
  Refusal(source: "declare class C { x() }\nexport {};\n", code: "TS7010", start: 18),
  Refusal(source: "declare class C { static x; 'y'; }\nexport {};\n", code: "TS7008", start: 25),
  Refusal(source: "declare class C { x: number = 1 }\nexport {};\n", code: "TS1039", start: 30),
  Refusal(source: "declare class C { private\np }\nexport {};\n", code: "TS7008", start: 18),
  Refusal(source: "declare class A { x; f(); constructor(x); }\nexport {};\n", code: "TS7008", start: 18),
  Refusal(source: "declare global { interface }\nexport {};\n", code: "TS1036", start: 17),
  Refusal(source: "async function f(await: number) {}\nexport { f };", code: "TS1359", start: 17),
  Refusal(source: "class A { constructor(@f p: any) { } }\nexport {};\n", code: "TS1206", start: 22),
  Refusal(source: "class A { @f constructor() { } }\nexport {};\n", code: "TS1206", start: 10),
  Refusal(source: "class A { @f static { } }\nexport {};\n", code: "TS1206", start: 10),
  Refusal(source: "class A { static @f x = 1; }\nexport {};\n", code: "TS1436", start: 17),
  Refusal(source: "class A { @f }\nexport {};\n", code: "TS1146", start: 12),
  Refusal(source: "function* g() { const f = <T>(x: T) => yield x; }\nexport {};\n", code: "TS1163", start: 39),
  Refusal(source: "const f = async <T>(x: T) => { yield x; };\nexport {};\n", code: "TS1163", start: 31),
  Refusal(source: "const f = <T>(yield: T) => 1;\nexport {};\n", code: "TS1214", start: 14),
  Refusal(source: "const f = <T>(static: T) => 1;\nexport {};\n", code: "TS1214", start: 14),
  Refusal(source: "const f = <yield>(x: yield) => x;\nexport {};\n", code: "TS1214", start: 11),
  Refusal(source: "import a, from './x';", code: "TS1005", start: 10),
  Refusal(source: "import a, b from './x';", code: "TS1005", start: 10),
  Refusal(source: "import * n from './x';", code: "TS1005", start: 9),
  Refusal(source: "import { a b } from './x';", code: "TS1005", start: 11),
  Refusal(source: "export { a b };", code: "TS1005", start: 11),
  Refusal(source: "import n = 5;\nexport {};\n", code: "TS1003", start: 11),
  Refusal(source: "B.\nnamespace B {}\n", code: "TS1003", start: 2),
  Refusal(source: "export { 1 };", code: "TS1003", start: 9),
  Refusal(source: "export { a as };", code: "TS1003", start: 14),
  Refusal(source: "export { 0n as foo };", code: "TS1003", start: 9),
  Refusal(source: "export { foo as 0n };", code: "TS1003", start: 16),
  Refusal(source: "import { 0n as foo } from './x';", code: "TS1003", start: 9),
  Refusal(source: "import { * } from './x';", code: "TS1003", start: 9),
  Refusal(source: "import a = b.", code: "TS1003", start: 13),
  Refusal(source: "const a = ;\nexport {};\n", code: "TS1109", start: 10),
  Refusal(source: "export default;\nexport {};\n", code: "TS1109", start: 14),
  Refusal(source: "let a = (<unknown function foo() {});\nexport {};\n", code: "TS1005", start: 18),
  Refusal(source: "if(<numOrStr is string>(x)) {}\nexport {};\n", code: "TS1005", start: 13),
  Refusal(source: "export type X = typeof import.defer(\"./a\").Foo;\n", code: "TS1005", start: 29),
  Refusal(source: "1\\u005F01234\nexport {};\n", code: "TS1005", start: 1),
  Refusal(source: "var v = { *() { } }\nexport {};\n", code: "TS1003", start: 11),
  Refusal(source: "var v = { * }\nexport {};\n", code: "TS1003", start: 12),
  Refusal(source: "import { foo as 0n } from './x';\n", code: "TS1003", start: 16),
  Refusal(source: "type A = import(\"x\", { assert: { \"resolution-mode\": \"import\" } }).B;\nexport {};\n", code: "TS2880", start: 23),
  Refusal(source: "type A = import(\"x\", { \"resolution-mode\": \"import\" }).B;\nexport {};\n", code: "TS1005", start: 23),
  Refusal(source: "export default class A { } export default class B { }", code: "TS2528", start: 21),
  Refusal(source: "export function f() { let implements = 1; }", code: "TS1214", start: 26),
  Refusal(source: "export function f() { let interface = 1; }", code: "TS1214", start: 26),
  Refusal(source: "export function f() { let package = 1; }", code: "TS1214", start: 26),
  Refusal(source: "export function f() { let private = 1; }", code: "TS1214", start: 26),
  Refusal(source: "export function f() { let protected = 1; }", code: "TS1214", start: 26),
  Refusal(source: "export function f() { let public = 1; }", code: "TS1214", start: 26),
  Refusal(source: "export function f() { let static = 1; }", code: "TS1214", start: 26),
  Refusal(source: "export function f() { let yield = 1; }", code: "TS1214", start: 26),
  Refusal(source: "declare const dec: any;\nclass C { m(@dec x: string) {} }\nexport {};\n", code: "TS1206", start: 36),
  Refusal(source: "declare const dec: any;\nclass C { constructor(@dec private x: string) {} }\nexport {};\n", code: "TS1206", start: 46),
  Refusal(source: "declare const dec: any;\nclass C { constructor(@dec(1) @dec x) {} }\nexport {};\n", code: "TS1206", start: 46),
  Refusal(source: "declare const dec: any;\nfunction f(@dec x: number) {}\nexport {};\n", code: "TS1206", start: 35),
  Refusal(source: "declare const dec: any;\n@dec export @dec class C6 {}\nexport {};\n", code: "TS8038", start: 36),
  Refusal(source: "declare const dec: any;\n@dec export default @dec class C7 {}\nexport {};\n", code: "TS8038", start: 44),
  Refusal(source: "declare const dec: any;\n@dec interface I {}\nexport {};\n", code: "TS1206", start: 24),
  Refusal(source: "declare const dec: any;\n@dec function F() {}\nexport {};\n", code: "TS1206", start: 24),
  Refusal(source: "declare const dec: any;\n@dec enum E {}\nexport {};\n", code: "TS1206", start: 24),
  Refusal(source: "declare const dec: any;\n@dec var x: number;\nexport {};\n", code: "TS1206", start: 24),
  Refusal(source: "declare const dec: any;\n@dec namespace M {}\nexport {};\n", code: "TS1206", start: 24),
  Refusal(source: "declare const dec: any;\n@dec type T = 1;\nexport {};\n", code: "TS1206", start: 24),
  Refusal(source: "declare const dec: any;\n@dec export {};\nexport {};\n", code: "TS1206", start: 24),
  Refusal(source: "declare const dec: any;\nclass C { @dec constructor() {} }\nexport {};\n", code: "TS1206", start: 34),
  Refusal(source: "declare const dec: any;\nclass C { @dec foo(); foo() {} }\nexport {};\n", code: "TS1249", start: 34),
  Refusal(source: "declare const dec: any;\nclass C { @dec static {} }\nexport {};\n", code: "TS1206", start: 34),
  Refusal(source: "declare const dec: any;\nclass C { @dec [x: string]: any }\nexport {};\n", code: "TS1206", start: 34),
  Refusal(source: "declare const dec: any;\nabstract class C { @dec abstract foo(): void; }\nexport {};\n", code: "TS1249", start: 43),
  Refusal(source: "declare const dec: any;\nabstract class C { @dec abstract foo: string; }\nexport {};\n", code: "TS1206", start: 43),
  Refusal(source: "declare const dec: any;\nclass C { @dec declare a: number; }\nexport {};\n", code: "TS1206", start: 34),
  Refusal(source: "declare const dec: any;\nclass C { public @dec foo() {} }\nexport {};\n", code: "TS1436", start: 41),
  Refusal(source: "declare const dec: any;\nclass C { static @dec x = 1; }\nexport {};\n", code: "TS1436", start: 41),
  Refusal(source: "declare const dec: any;\nclass C { @dec }\nexport {};\n", code: "TS1146", start: 38),
  Refusal(source: "declare const dec: any;\nclass C { m(this: C, @dec x) {} }\nexport {};\n", code: "TS1206", start: 45),
  Refusal(source: "declare const dec: any;\nexport default @dec class A {}\nexport default function f() {}\nexport {};\n", code: "TS2323", start: 50),
  Refusal(source: "var x = async function await() {};", code: "TS1359", start: 23),
  Refusal(source: "function* yield() {}", code: "TS1212", start: 10),
  Refusal(source: "function yield() {}", code: "TS1212", start: 9),
  Refusal(source: "var yield = 1;", code: "TS1212", start: 4),
  Refusal(source: "class yield {}", code: "TS1213", start: 6),
  Refusal(source: "interface yield {}", code: "TS1212", start: 10),
  Refusal(source: "yield(1);", code: "TS1212", start: 0),
  Refusal(source: "yield;", code: "TS1212", start: 0),
  Refusal(source: "yield 1;", code: "TS1163", start: 0),
  Refusal(source: "var x: yield;", code: "TS1212", start: 7),
  Refusal(source: "var x = function* yield() {};", code: "TS1212", start: 18),
  Refusal(source: "class C { static { await; } }", code: "TS1109", start: 24),
  Refusal(source: "class C { static { await: 1; } }\nexport {};\n", code: "TS1109", start: 24),
  Refusal(source: "() => yield 1;", code: "TS1163", start: 6),
  Refusal(source: "yield => 1;", code: "TS1212", start: 0),
  Refusal(source: "var public = 1;", code: "TS1212", start: 4),
  Refusal(source: "var x: public;", code: "TS1212", start: 7),
  Refusal(source: "interface private {}", code: "TS1212", start: 10),
  Refusal(source: "namespace public {}", code: "TS1212", start: 10),
  Refusal(source: "var [public] = [1];", code: "TS1212", start: 5),
  Refusal(source: "public;", code: "TS1212", start: 0),
  Refusal(source: "var o = { public };", code: "TS1212", start: 10),
  Refusal(source: "type package = 1;", code: "TS1212", start: 5),
  Refusal(source: "interface I { [public]: 0 }", code: "TS1212", start: 15),
  Refusal(source: "await 1;", code: "TS1375", start: 0),
  Refusal(source: "@f abstract class A { @f abstract m(): void; }\nexport {};\n", code: "TS1249", start: 22),
  Refusal(source: "import source { x } from \"q\";\n", code: "TS18112", start: 7),
  Refusal(source: "import defer x from \"q\";\n", code: "TS18058", start: 7),
  Refusal(source: "import defer { x } from \"q\";\n", code: "TS18059", start: 7),
  Refusal(source: "export import { a } from \"q\";\n", code: "TS1191", start: 0),
  Refusal(source: "import { \"x y\" } from \"q\";\n", code: "TS1003", start: 9),
  Refusal(source: "export default class A { }\nexport default function f() { }\n", code: "TS2323", start: 21),
  Refusal(source: "const x = 1;\nexport default x;\nexport default class A { }\n", code: "TS2323", start: 13),
  Refusal(source: "export default 1;\nexport default 2;\n", code: "TS2528", start: 0),
  Refusal(source: "const await = 1;\nexport {};\n", code: "TS1262", start: 6),
  Refusal(source: "import { await } from \"q\";\n", code: "TS1262", start: 9),
  Refusal(source: "class A { x = yield; }\nexport {};\n", code: "TS1213", start: 14),
  Refusal(source: "function* g(a = yield) { }\nexport {};\n", code: "TS2523", start: 16),
  Refusal(source: "function f(public x: number) { }\nexport {};\n", code: "TS2369", start: 11),
  Refusal(source: "class A { m() { yield; } }\nexport {};\n", code: "TS1213", start: 16),
  Refusal(source: "class A { constructor(private) { } }\nexport {};\n", code: "TS1213", start: 22),
  Refusal(source: "with (a) { }\nexport {};\n", code: "TS1101", start: 0),
  Refusal(source: "class A { [k: boolean]: any; }\nexport {};\n", code: "TS1268", start: 11),
  Refusal(source: "class A { private [k: string]: any; }\nexport {};\n", code: "TS1071", start: 10),
  Refusal(source: "declare class D3 { m() { } }\nexport {};\n", code: "TS1183", start: 23),
  Refusal(source: "const f = <T>(let: T) => 1;\nexport {};\n", code: "TS1214", start: 14),
  Refusal(source: "const f = <let>(x: let) => x;\nexport {};\n", code: "TS1214", start: 11),
  Refusal(source: "const f = <T>(x: T, ...r: T[], y: T) => x;\nexport {};\n", code: "TS1014", start: 20),
  Refusal(source: "const f = <T>(x: T, ...r: T[],) => x;\nexport {};\n", code: "TS1013", start: 29),
  Refusal(source: "const f = <T>(x?: T = 1) => x;\nexport {};\n", code: "TS1015", start: 14),
  Refusal(source: "const o = { '__proto__': 1, __proto__: 2 };\nexport {};\n", code: "TS1117", start: 28),
  Refusal(source: "const o = { __proto__: 1, '__proto__'() {} };\nexport {};\n", code: "TS2300", start: 12),
  Refusal(source: "const o = { '__proto__': 1, '__proto__': 2 };\nexport {};\n", code: "TS1117", start: 28),
  Refusal(source: "const o = { class: 1, 'class'() {} };\nexport {};\n", code: "TS2300", start: 12),
  Refusal(source: "const o = { [-1]: 1, [-1]: 2 };\nexport {};\n", code: "TS1117", start: 21),
  Refusal(source: "const o = { 1000000000000000: 1, '1000000000000000': 2 };\nexport {};\n", code: "TS1117", start: 33),
  Refusal(source: "var foo = \"a\"; enum E { [foo] = 1 }\nexport {};\n", code: "TS1164", start: 24),
  Refusal(source: "enum E { [2] = 2, a }\nexport {};\n", code: "TS2452", start: 9),
  Refusal(source: "declare const e: any; enum E { [e] = 1, [e + \"\"] }\nexport {};\n", code: "TS1164", start: 31),
  Refusal(source: "with (x) { y; }\nexport {};\n", code: "TS1101", start: 0),
  Refusal(source: "function f() { with (1) {} }\nexport {};\n", code: "TS1101", start: 15),
  Refusal(source: "with ({}) x;\nexport {};\n", code: "TS1101", start: 0),
  Refusal(source: "async function f() { with (1) {} }\nexport {};\n", code: "TS1101", start: 21),
  Refusal(source: "function f(...x, y) { }\nexport {};\n", code: "TS1014", start: 11),
  Refusal(source: "function f(...x: number[], ...y: number[]) {}\nexport {};\n", code: "TS1014", start: 11),
  Refusal(source: "var f2 = (...x, ...y) => { }\nexport {};\n", code: "TS1014", start: 10),
  Refusal(source: "function f(x?: string = \"a\") {}\nexport {};\n", code: "TS1015", start: 11),
  Refusal(source: "var a = (arg?: number = 0) => 47;\nexport {};\n", code: "TS1015", start: 9),
  Refusal(source: "function f([a]?: any = 1) {}\nexport {};\n", code: "TS1015", start: 11),
  Refusal(source: "var X = { 0b11: \"\", 3: \"\" };\nexport {};\n", code: "TS1117", start: 20),
  Refusal(source: "var o = { [+1]: 0, [+1]: 1 };\nexport {};\n", code: "TS1117", start: 19),
  Refusal(source: "var o = { [\"\"]: 0, [\"\"]: 1 };\nexport {};\n", code: "TS1117", start: 19),
  Refusal(source: "var o = { 1.0: 0, \"1\": 0 };\nexport {};\n", code: "TS1117", start: 18),
  Refusal(source: "var o = { a: 0b1, a: 0o45436 };\nexport {};\n", code: "TS1117", start: 18),
  Refusal(source: "var let = 0;\nexport {};\n", code: "TS1214", start: 4),
  Refusal(source: "let let = 10;\nexport {};\n", code: "TS1214", start: 4),
  Refusal(source: "function let() {}\nexport {};\n", code: "TS1214", start: 9),
  Refusal(source: "const x = 50, let = 5;\nexport {};\n", code: "TS1214", start: 14),
  Refusal(source: "for (let let of [1]) {}\nexport {};\n", code: "TS1214", start: 9),
  Refusal(source: "for (var let of [1]) {}\nexport {};\n", code: "TS1214", start: 9),
  Refusal(source: "class C { constructor(let) {} }\nexport {};\n", code: "TS1213", start: 22),
  Refusal(source: "class let {}\nexport {};\n", code: "TS1213", start: 6),
  Refusal(source: "let;\nexport {};\n", code: "TS1214", start: 0),
  Refusal(source: "++eval;\nexport {};\n", code: "TS1215", start: 2),
  Refusal(source: "eval = 1;\nexport {};\n", code: "TS1215", start: 0),
  Refusal(source: "eval += 1;\nexport {};\n", code: "TS1215", start: 0),
  Refusal(source: "eval++;\nexport {};\n", code: "TS1215", start: 0),
  Refusal(source: "arguments = 1;\nexport {};\n", code: "TS1215", start: 0),
  Refusal(source: "import.source;\nexport {};\n", code: "TS1005", start: 13),
  Refusal(source: "typeof import.source;\nexport {};\n", code: "TS1005", start: 20),
  Refusal(source: "class C { private [x: string]: string; }\nexport {};\n", code: "TS1071", start: 10),
  Refusal(source: "class C { public static readonly [x: string]: string; }\nexport {};\n", code: "TS1071", start: 10),
  Refusal(source: "class C { [x: string]; }\nexport {};\n", code: "TS7062", start: 10),
  Refusal(source: "for (var a: number of [1]) {}\nexport {};\n", code: "TS2483", start: 9),
  Refusal(source: "for (var a: number in []) {}\nexport {};\n", code: "TS2404", start: 9),
  Refusal(source: "for (var a = 1 of [1]) {}\nexport {};\n", code: "TS1190", start: 9),
  Refusal(source: "for (var a = 1 in []) {}\nexport {};\n", code: "TS1189", start: 9),
  Refusal(source: "for (let a, b of [1]) {}\nexport {};\n", code: "TS1188", start: 12),
  Refusal(source: "for (let a, b in []) {}\nexport {};\n", code: "TS1091", start: 12),
  Refusal(source: "for (var of []) {}\nexport {};\n", code: "TS1005", start: 12),
  Refusal(source: "for (var of of) {}\nexport {};\n", code: "TS1123", start: 8),
  Refusal(source: "for (1 in []) {}\nexport {};\n", code: "TS2405", start: 5),
  Refusal(source: "for (this in []) {}\nexport {};\n", code: "TS2405", start: 5),
  Refusal(source: "for (async of []) {}\nexport {};\n", code: "TS1106", start: 5),
  Refusal(source: "for (using x in {}) {}\nexport {};\n", code: "TS1493", start: 5),
  Refusal(source: "switch (1) { case 1: using x = null; }\nexport {};\n", code: "TS1547", start: 21),
  Refusal(source: "switch (1) { case 1: await using x = null; }\nexport {};\n", code: "TS1548", start: 21),
  Refusal(source: "using {a} = null;\nexport {};\n", code: "TS1492", start: 6),
  Refusal(source: "await using {a} = null;\nexport {};\n", code: "TS1492", start: 12),
  Refusal(source: "var o = { a() {}, a: 1 };\nexport {};\n", code: "TS2300", start: 10),
  Refusal(source: "var o = { a: 1, a() {} };\nexport {};\n", code: "TS2300", start: 10),
  Refusal(source: "var o = { a() {}, a() {} };\nexport {};\n", code: "TS2300", start: 10),
  Refusal(source: "var o = { get a() { return 1; }, get a() { return 2; } };\nexport {};\n", code: "TS2300", start: 14),
  Refusal(source: "var o = { get a() { return 1; }, a: 1 };\nexport {};\n", code: "TS1119", start: 33),
  Refusal(source: "var o = { a: 1, get a() { return 1; } };\nexport {};\n", code: "TS1119", start: 20),
  Refusal(source: "var o = { set a(v) {}, a() {} };\nexport {};\n", code: "TS2300", start: 14),
  Refusal(source: "var o = { a, a() {} };\nexport {};\n", code: "TS2300", start: 10),
  Refusal(source: "var o = { a() {}, a };\nexport {};\n", code: "TS2300", start: 10),
  Refusal(source: "var o = { get a() { return 1; }, a };\nexport {};\n", code: "TS1119", start: 33),
  Refusal(source: "var o = { __proto__: null, __proto__: null };\nexport {};\n", code: "TS1117", start: 27),
  Refusal(source: "var o = { __proto__: null, \"__proto__\": null };\nexport {};\n", code: "TS1117", start: 27),
  Refusal(source: "var o = { __proto__: null, [\"__proto__\"]: null };\nexport {};\n", code: "TS1117", start: 27),
  Refusal(source: "var o = { a: 1, a: 1, a: 1 };\nexport {};\n", code: "TS1117", start: 16),
  Refusal(source: "var o = { a: 1, get a() { return 1; }, set a(v) {} };\nexport {};\n", code: "TS1119", start: 20),
  Refusal(source: "var o = { [\"a\"]() {}, a: 1 };\nexport {};\n", code: "TS2300", start: 10),
  Refusal(source: "var o = { a?: 1 };\nexport {};\n", code: "TS1162", start: 11),
  Refusal(source: "var o = { [\"\"]() {}, [\"\"]() {} };\nexport {};\n", code: "TS2300", start: 10),
  Refusal(source: "var o = { set a(v = 1) {} };\nexport {};\n", code: "TS1052", start: 14),
  Refusal(source: "var o = { set a(v): void {} };\nexport {};\n", code: "TS1095", start: 14),
  Refusal(source: "var o = { get a<T>() { return 1; } };\nexport {};\n", code: "TS1094", start: 14),
  Refusal(source: "class C { set a(v = 1) {} }\nexport {};\n", code: "TS1052", start: 14),
  Refusal(source: "class C { get a<T>() { return 1; } }\nexport {};\n", code: "TS1094", start: 14),
  Refusal(source: "class C { set a(v): void {} }\nexport {};\n", code: "TS1095", start: 14),
  Refusal(source: "switch (a) { case 1: using z = f(); }\nexport {};\n", code: "TS1547", start: 21),
  Refusal(source: "const f = <T>(...x?: T[]) => x;\nexport {};\n", code: "TS1047", start: 18),
  Refusal(source: "const o = { a? };\nexport {};\n", code: "TS1162", start: 13),
  Refusal(source: "export const r = /[😀-😁]/;\nexport {};\n", code: "TS1517", start: 19),
  Refusal(source: "export const r = /[^\\q{xy}b]/v;\nexport {};\n", code: "TS1518", start: 20),
  Refusal(source: "export const r = /(?<\\u0030>a)/;\nexport {};\n", code: "TS1514", start: 21),
  Refusal(source: "\\ declare var v;\nexport {};\n", code: "TS1127", start: 0),
  Refusal(source: "a\\u===\nexport {};\n", code: "TS1127", start: 1),
  Refusal(source: "x = ¿;\nexport {};\n", code: "TS1127", start: 4),
  Refusal(source: "export const \\u{} = 1;\nexport {};\n", code: "TS1127", start: 13),
  Refusal(source: "Foo<A,B,\\ C>(4, 5, 6);\nexport {};\n", code: "TS1127", start: 8),
  Refusal(source: "x;\n\u{fffd}\nexport {};\n", code: "TS1490", start: 0),
  Refusal(source: "\\u0061wait 12;\nexport {};\n", code: "TS1260", start: 0),
  Refusal(source: "\\u{0076}ar x = \"hello\";\nexport {};\n", code: "TS1260", start: 0),
  Refusal(source: "const a = \"a\" \\u0069n { a: 1 };\nexport {};\n", code: "TS1260", start: 14),
  Refusal(source: "\\u0063lass C {}\nexport {};\n", code: "TS1260", start: 0),
  Refusal(source: "\\u0069f (1) {}\nexport {};\n", code: "TS1260", start: 0),
  Refusal(source: "var x = \\u0074rue;\nexport {};\n", code: "TS1260", start: 8),
  Refusal(source: "function f(){ \\u0072eturn; }\nexport {};\n", code: "TS1260", start: 14),
  Refusal(source: "\\u006eamespace N {}\nexport {};\n", code: "TS1260", start: 0),
  Refusal(source: "in x;\nexport {};\n", code: "TS1109", start: 0),
  Refusal(source: "x\n\\u0069n;\nexport {};\n", code: "TS1109", start: 2),
  Refusal(source: "x\n\\u{69}nstanceof y;\nexport {};\n", code: "TS1109", start: 2),
  Refusal(source: "foo(in);\nexport {};\n", code: "TS1109", start: 4),
  Refusal(source: "var v = catch;\nexport {};\n", code: "TS1109", start: 8),
  Refusal(source: "foo(return);\nexport {};\n", code: "TS1135", start: 4),
  Refusal(source: "const f = x => var y;\nexport {};\n", code: "TS1005", start: 15),
  Refusal(source: "const f = x => export const y = 1;\nexport {};\n", code: "TS1005", start: 15),
  Refusal(source: "const f = x => export x = 1;\nexport {};\n", code: "TS1109", start: 15),
  Refusal(source: "catch (x) {}\nexport {};\n", code: "TS1005", start: 0),
  Refusal(source: "finally {}\nexport {};\n", code: "TS1005", start: 0),
  Refusal(source: "if (a { }\nexport {};\n", code: "TS1005", start: 6),
  Refusal(source: "foo(a;\nexport {};\n", code: "TS1005", start: 5),
  Refusal(source: "var v = [a;\nexport {};\n", code: "TS1005", start: 10),
  Refusal(source: "var v = [1, 2, 3\n4, 5, 6, 7];\nexport {};\n", code: "TS1005", start: 17),
  Refusal(source: "function boo {}\nexport {};\n", code: "TS1005", start: 13),
  Refusal(source: "({x(A.#}=\nexport {};\n", code: "TS1005", start: 5),
  Refusal(source: "function identity<T>(arg: T: T {\n}\nexport {};\n", code: "TS1005", start: 27),
  Refusal(source: "export async function arrayFromAsync<T>(asyncIterable!: AsyncIterable<T>): Promise<T[]> {\n  return [];\n}\nexport {};\n", code: "TS1005", start: 53),
  Refusal(source: "class C { constructor(public @dec p: number) {} }\nexport {};\n", code: "TS1005", start: 29),
  Refusal(source: "function f(a {\n}\nexport {};\n", code: "TS1005", start: 13),
  Refusal(source: "function f(a, {\n}\n", code: "TS1005", start: 18),
  Refusal(source: "class C { constructor(...public rest: string[]) {} }\nexport {};\n", code: "TS1005", start: 32),
  Refusal(source: "var { while } = { while: 1 };\nexport {};\n", code: "TS1005", start: 12),
  Refusal(source: "function a({while}) { }\nexport {};\n", code: "TS1005", start: 17),
  Refusal(source: "export default function getThing( { return 'thing'; }\n", code: "TS1005", start: 43),
  Refusal(source: "export function getHtml({\n    return  \" string\"\n}\n", code: "TS1005", start: 38),
  Refusal(source: "var v = { a; }\nexport {};\n", code: "TS1005", start: 11),
  Refusal(source: "var v = C[];\nexport {};\n", code: "TS1011", start: 10),
  Refusal(source: "module { }\n", code: "TS1437", start: 7),
  Refusal(source: "namespace { }\n", code: "TS1437", start: 10),
  Refusal(source: "declare module {\n    export class XDate {}\n}\n", code: "TS1437", start: 15),
  Refusal(source: "declare namespace {}\n", code: "TS1437", start: 18),
  Refusal(source: "interface { }\n", code: "TS1438", start: 10),
  Refusal(source: "}\n", code: "TS1128", start: 0),
  Refusal(source: ")\n", code: "TS1128", start: 0),
  Refusal(source: "._\n", code: "TS1128", start: 0),
  Refusal(source: "= 1;\n", code: "TS1128", start: 0),
  Refusal(source: "{ a, b } = fn();\n", code: "TS2809", start: 9),
  Refusal(source: "if (true) {} = 1;\n", code: "TS2809", start: 13),
  Refusal(source: "function f() {} = 1;\n", code: "TS2809", start: 16),
  Refusal(source: "() => {} = 1;\n", code: "TS2809", start: 9),
  Refusal(source: "class C {} = 1;\n", code: "TS1128", start: 11),
  Refusal(source: "enum E {} = 1;\n", code: "TS1128", start: 10),
  Refusal(source: "namespace N {} = 1;\n", code: "TS1128", start: 15),
  Refusal(source: "interface I {} = 1;\n", code: "TS1128", start: 15),
  Refusal(source: "type T = {} = 1;\n", code: "TS1005", start: 12),
  Refusal(source: "function outer() { class C {} = 1; }\n", code: "TS1128", start: 30),
  Refusal(source: "var v = ;\nexport {};\n", code: "TS1109", start: 8),
  Refusal(source: "1 >> = 2;\nexport {};\n", code: "TS1109", start: 5),
  Refusal(source: "1 > > 2;\nexport {};\n", code: "TS1109", start: 4),
  Refusal(source: "var v = } x;\nexport {};\n", code: "TS1109", start: 8),
  Refusal(source: "var v = > 2;\nexport {};\n", code: "TS1109", start: 8),
  Refusal(source: "var v = || b;\nexport {};\n", code: "TS1109", start: 8),
  Refusal(source: "foo(\n}\n", code: "TS1135", start: 5),
  Refusal(source: "bar(;\n", code: "TS1005", start: 4),
  Refusal(source: "var v = [);\nexport {};\n", code: "TS1137", start: 9),
  Refusal(source: "<<<<<<< B\n", code: "TS1185", start: 0),
  Refusal(source: "var v = { a b }\nexport {};\n", code: "TS1005", start: 12),
  Refusal(source: "var v = { a.b }\nexport {};\n", code: "TS1005", start: 11),
  Refusal(source: "var v = { a + }\nexport {};\n", code: "TS1005", start: 12),
  Refusal(source: "var v = { a satisfies x }\nexport {};\n", code: "TS1005", start: 12),
  Refusal(source: "var v = { a\nexport {};\n", code: "TS1005", start: 12),
  Refusal(source: "class void {}\nexport {};\n", code: "TS1005", start: 6),
  Refusal(source: "class function {}\nexport {};\n", code: "TS1005", start: 6),
  Refusal(source: "export default class void {}\nexport {};\n", code: "TS1005", start: 21),
  Refusal(source: "let x = class void {};\nexport {};\n", code: "TS1005", start: 14),
  Refusal(source: "if (true) {", code: "TS1005", start: 11),
  Refusal(source: "const f = <T>(x: T) => {;\nexport {};\n", code: "TS1005", start: 37),
  Refusal(source: "export type { type a };\n", code: "TS2207", start: 14),
  Refusal(source: "enum void {}\nexport {};\n", code: "TS1359", start: 5),
  Refusal(source: "var { while: while } = { while: 1 };\nexport {};\n", code: "TS1359", start: 13),
  Refusal(source: "var { \"while\": while } = { while: 1 };\nexport {};\n", code: "TS1359", start: 15),
  Refusal(source: "type T1<in in> = T1;\nexport {};\n", code: "TS1359", start: 11),
  Refusal(source: "var export;\nexport {};\n", code: "TS1389", start: 4),
  Refusal(source: "function f(enum) {}\nexport {};\n", code: "TS1390", start: 11),
  Refusal(source: "interface void {}\nexport {};\n", code: "TS2427", start: 10),
  Refusal(source: "type void = 1;\nexport {};\n", code: "TS2457", start: 5),
  Refusal(source: "var [if] = x;\nexport {};\n", code: "TS1181", start: 5),
  Refusal(source: "var void;\nexport {};\n", code: "TS1389", start: 4),
  Refusal(source: "enum E { @dec A }\nexport {};\n", code: "TS1132", start: 9),
  Refusal(source: "enum E { , }\nexport {};\n", code: "TS1132", start: 9),
  Refusal(source: "new <T>Foo()\nexport {};\n", code: "TS1109", start: 4),
  Refusal(source: "var x = <<T>(x: T) => T>f;\nexport {};\n", code: "TS1109", start: 8),
  Refusal(source: "var x = <= 1;\nexport {};\n", code: "TS1109", start: 8),
  Refusal(source: "async function foo(a = await => await): Promise<void> {}\nexport {};\n", code: "TS1109", start: 29),
  Refusal(source: "var foo = async (a = await => await): Promise<void> => {};\nexport {};\n", code: "TS1109", start: 27),
  Refusal(source: "async (a = await => await): Promise<void> => {};\n", code: "TS1109", start: 17),
  Refusal(source: "x = async (a = await => await): Promise<void> => {};\n", code: "TS1109", start: 21),
  Refusal(source: "var foo = async (a = await => await): Promise<void> => {};\n", code: "TS1005", start: 36),
  Refusal(source: "import Foo From './Foo';\nexport {};\n", code: "TS1005", start: 11),
  Refusal(source: "import type defer * as ns1 from \"./a\";\nexport {};\n", code: "TS1005", start: 18),
  Refusal(source: "declare type\nT1 = null;\nexport {};\n", code: "TS1142", start: 13),
  Refusal(source: "enum E { A = 1 B = 2 }\nexport {};\n", code: "TS1357", start: 15),
  Refusal(source: "enum E {\n    [e] = id++\n    [e2] = 1\n}\nexport {};\n", code: "TS1357", start: 28),
  Refusal(source: r"var v = `foo ${ a ", code: "TS1005", start: 18),
  Refusal(source: "({...@d} = {});\n", code: "TS1109", start: 7),
  Refusal(source: "{ @g<number> class C {} }\n", code: "TS1146", start: 4),
  Refusal(source: "var f: { <- };\n", code: "TS1139", start: 10),
  Refusal(source: "function f<1>() {}\nexport {};\n", code: "TS1139", start: 11),
  Refusal(source: "type T<,> = 1;\nexport {};\n", code: "TS1139", start: 7),
  Refusal(source: "abstract @dec class C13 {}\n", code: "TS1434", start: 0),
  Refusal(source: "abstract 1;\nexport {};\n", code: "TS1434", start: 0),
  Refusal(source: "import import from './a';\n", code: "TS1109", start: 7),
  Refusal(source: "import\nimport { foo } from './0';\n", code: "TS1109", start: 7),
  Refusal(source: "export { x, from \"./t1\"\n", code: "TS1005", start: 12),
  Refusal(source: "export { from \"./t1\"\n", code: "TS1005", start: 9),
  Refusal(source: "export { x as a from \"./t1\"\n", code: "TS1005", start: 16),
  Refusal(source: "import { type as as \"invalid 4\" } from \"./m\";\n", code: "TS1003", start: 20),
  Refusal(source: "namespace 100 {}\nexport {};\n", code: "TS2819", start: 10),
  Refusal(source: "module 1.5 {}\nexport {};\n", code: "TS2819", start: 7),
  Refusal(source: "declare module 1 {}\nexport {};\n", code: "TS2819", start: 15),
  Refusal(source: "declare module { }\nexport {};\n", code: "TS1437", start: 15),
  Refusal(source: "function f(this: any, @dec this: any) {}\nexport {};\n", code: "TS1433", start: 21),
  Refusal(source: "function f(this: any,   @dec this: any) {}\nexport {};\n", code: "TS1433", start: 21),
  Refusal(source: "function f(a: number, this: C) { }\nexport {};\n", code: "TS2680", start: 22),
  Refusal(source: "function f(a?: number, this: any) {}\nexport {};\n", code: "TS1016", start: 23),
  Refusal(source: "function f(this: any, this: any) {}\nexport {};\n", code: "TS2300", start: 11),
  Refusal(source: "function f(a: number, async this: C) { }\nexport {};\n", code: "TS1433", start: 21),
  Refusal(source: "declare function f(public this: C): void;\n", code: "TS1433", start: 19),
  Refusal(source: "class C { m() { static f = 3; } }\nexport {};\n", code: "TS1128", start: 16),
  Refusal(source: "namespace N { private y = 1; }\nexport {};\n", code: "TS1128", start: 14),
  Refusal(source: "class C { constructor() { public p1 = 0; } }\nexport {};\n", code: "TS1128", start: 26),
  Refusal(source: "let x: C[#bar];\nexport {};\n", code: "TS1005", start: 9),
  Refusal(source: "{ a: 0 } *= value;\nexport {};\n", code: "TS1128", start: 9),
  Refusal(source: "function f() { { a: 0 } += 1; }\nexport {};\n", code: "TS1128", start: 24),
  Refusal(source: "\"abc\nexport {};\n", code: "TS1002", start: 4),
  Refusal(source: "\"a\\", code: "TS1126", start: 3),
  Refusal(source: "class C { var x = 1; }\nexport {};\n", code: "TS1068", start: 10),
  Refusal(source: "class C { try { } }\nexport {};\n", code: "TS1068", start: 10),
  Refusal(source: "class C { foo bar; }\nexport {};\n", code: "TS1434", start: 10),
  Refusal(source: "function f() => 4;\nexport {};\n", code: "TS1144", start: 13),
  Refusal(source: "class C { m() { super<T>(0); } }\nexport {};\n", code: "TS2754", start: 21),
  Refusal(source: "class C { m() { super<T> `x`; } }\nexport {};\n", code: "TS1034", start: 25),
  Refusal(source: "function * foo(a = yield => yield) { }\nexport {};\n", code: "TS1005", start: 25),
  Refusal(source: "function* f() { yield => 1 }\nexport {};\n", code: "TS1005", start: 22),
  Refusal(source: "x = !", code: "TS1109", start: 5),
  Refusal(source: "3333%!!!\r\n", code: "TS1109", start: 8),
  Refusal(source: "declare const dec: any;\nclass C { public @dec get accessor() { return 1; } }\nexport {};\n", code: "TS1436", start: 41),
  Refusal(source: "declare const dec: any;\nclass C { prop @dec }\nexport {};\n", code: "TS1436", start: 39),
  Refusal(source: "++ delete x;\nexport {};\n", code: "TS1109", start: 3),
  Refusal(source: "async function f() { ++ await 42; }\nexport {};\n", code: "TS1109", start: 24),
  Refusal(source: "var x = 1;\n++\n++\nx;\nexport {};\n", code: "TS1109", start: 14),
  Refusal(source: "+++x;\nexport {};\n", code: "TS1109", start: 2),
  Refusal(source: "var F = @dec () => {\n}\n", code: "TS1109", start: 15),
  Refusal(source: "var F = @dec function () {\n}\n", code: "TS1109", start: 12),
  Refusal(source: "var x = @d 1;\nexport {};\n", code: "TS1109", start: 10),
  Refusal(source: "x = @dec 1;\nexport {};\n", code: "TS1109", start: 8),
  Refusal(source: "for await (@d of y) {}\nexport {};\n", code: "TS1109", start: 13),
  Refusal(source: "_0.0e0\n\n", code: "TS1434", start: 0),
  Refusal(source: "foo 1.5;\nexport {};\n", code: "TS1434", start: 0),
  Refusal(source: "x = -01;\n", code: "TS1121", start: 4),
  Refusal(source: "x = +01;\n", code: "TS1121", start: 5),
  Refusal(source: "class C { public {}; }\nexport {};\n", code: "TS1146", start: 16),
  Refusal(source: "class C { readonly { } }\nexport {};\n", code: "TS1146", start: 18),
  Refusal(source: "type A = import(\"pkg\", { with: {1234, \"resolution-mode\": \"require\"} }).A;\nexport {};\n", code: "TS1478", start: 32),
  Refusal(source: "class C {\n<<<<<<< HEAD\n    v = 1;\n=======\n    v = 2;\n>>>>>>> Branch-a\n}\n", code: "TS1185", start: 10),
  Refusal(source: "class C { public const var export foo = 10; }\nexport {};\n", code: "TS1440", start: 23),
  Refusal(source: "class C { public let x = 1; }\nexport {};\n", code: "TS1440", start: 17),
  Refusal(source: "function* f() {\n    <number> yield 0;\n}\n", code: "TS1109", start: 29),
  Refusal(source: "function* f() { var x = 1 + yield 0; }\nexport {};\n", code: "TS1109", start: 28),
  Refusal(source: "default function () {\n\n}\n", code: "TS1005", start: 0),
  Refusal(source: "default abstract class C {}\n", code: "TS1005", start: 0),
  Refusal(source: "class C {\n   *() { }\n}", code: "TS1003", start: 14),
  Refusal(source: "class C {\n   *\n}", code: "TS1003", start: 15),
  Refusal(source: "a.public /*", code: "TS1010", start: 11),
  Refusal(source: "a = 1; /* open\nstill", code: "TS1010", start: 20),
  Refusal(source: "var v: [", code: "TS1005", start: 8),
  Refusal(source: "var v: [number", code: "TS1005", start: 14),
  Refusal(source: "type T = IPromise<", code: "TS1005", start: 18),
  Refusal(source: "var v: Array<number,", code: "TS1005", start: 20),
  Refusal(source: "const #foo = 3;\n", code: "TS18029", start: 6),
  Refusal(source: "var #b = 2;\n", code: "TS18029", start: 4),
  Refusal(source: "for (const #a of x) {}\n", code: "TS18029", start: 11),
  Refusal(source: "function f(#a) {}\n", code: "TS18009", start: 11),
  Refusal(source: "class A { setFoo(#foo: string) {} }\n", code: "TS18009", start: 17),
  Refusal(source: "type T = string | (x: number) => void;\n", code: "TS1385", start: 17),
  Refusal(source: "type T = string & (x: number) => void;\n", code: "TS1387", start: 17),
  Refusal(source: "type T = string | new () => void;\n", code: "TS1386", start: 17),
  Refusal(source: "type T = string & new () => void;\n", code: "TS1388", start: 17),
  Refusal(source: "type T = string | abstract new () => void;\n", code: "TS1386", start: 17),
  Refusal(source: "type T = string | <T>(x: T) => T;\n", code: "TS1385", start: 17),
  Refusal(source: "asynd function f() {}\nexport {};\n", code: "TS1435", start: 0),
  Refusal(source: "interfaceICompiled {\n}\nexport {};\n", code: "TS1435", start: 0),
  Refusal(source: "classAé {}\nexport {};\n", code: "TS1435", start: 0),
  Refusal(source: "foo bar;\nexport {};\n", code: "TS1434", start: 0),
  Refusal(source: "foo { }\n", code: "TS1434", start: 0),
  Refusal(source: "class C {\n    m(): any.#a { return \"\"; }\n}\n", code: "TS1003", start: 25),
  Refusal(source: "type T = A.#b;\n", code: "TS1003", start: 13),
  Refusal(source: "type F1 = {\n    (n: number) => string;\n}\n", code: "TS1005", start: 28),
  Refusal(source: "type F = { (): void => number };\n", code: "TS1005", start: 20),
  Refusal(source: "var a = () { };\n", code: "TS1005", start: 11),
  Refusal(source: "(x) { }\n", code: "TS1005", start: 4),
  Refusal(source: "var c = (x): void { };\n", code: "TS1005", start: 18),
  Refusal(source: "var c = async () { };\n", code: "TS1005", start: 17),
  Refusal(source: "var tt = (a, (b, c)) => a+b+c;\n", code: "TS1005", start: 21),
  Refusal(source: "var tt2 = ((a), b, c) => a+b+c;\n", code: "TS1005", start: 22),
  Refusal(source: "foo() => 1;\n", code: "TS1005", start: 6),
  Refusal(source: "var x = 1 => 2;\n", code: "TS1005", start: 10),
  Refusal(source: "var x: TypeModule1.\nnamespace TypeModule2 {\n}\n", code: "TS1003", start: 19),
  Refusal(source: "var x: A.\nfoo bar;\n", code: "TS1003", start: 9),
  Refusal(source: "type T = typeof A.\nB extends string ? 1 : 2;\n", code: "TS1003", start: 18),
  Refusal(source: "var x: typeof A.\nfoo bar;\n", code: "TS1003", start: 16),
  Refusal(source: "class C { static static p: string; }\n", code: "TS1434", start: 17),
  Refusal(source: "class C { static static [x: string]: string; }\n", code: "TS1434", start: 17),
  Refusal(source: "class C { x [y: string]: string; }\n", code: "TS1434", start: 10),
  Refusal(source: "class C { x { } }\n", code: "TS1434", start: 10),
  Refusal(source: "class C { fooo bar; }\n", code: "TS1434", start: 10),
  Refusal(source: "class C { gget x(): number { return 1; } }\n", code: "TS1435", start: 10),
  Refusal(source: "class C { asyn q }\n", code: "TS1435", start: 10),
  Refusal(source: "class C { asyncfoo q }\n", code: "TS1435", start: 10),
  Refusal(source: "class C { ASYNC q }\n", code: "TS1435", start: 10),
  Refusal(source: "class Base { masync): number { return 1; } }\n", code: "TS1435", start: 13),
  Refusal(source: "class Config { readonly idfrom number = 1; }\n", code: "TS1435", start: 24),
  Refusal(source: "let x: number[)];\n", code: "TS1005", start: 14),
  Refusal(source: "let x: number[}];\n", code: "TS1005", start: 14),
  Refusal(source: "let x: number[;];\n", code: "TS1005", start: 14),
  Refusal(source: "let x: number[?];\n", code: "TS1110", start: 15),
  Refusal(source: "function f() { .x; }\n", code: "TS1128", start: 15),
  Refusal(source: "const f = () => { .x; };\n", code: "TS1128", start: 18),
  Refusal(source: "switch (x) { case 1: .x; }\n", code: "TS1129", start: 21),
  Refusal(source: "if (a) .x;\n", code: "TS1109", start: 7),
  Refusal(source: "for (let\nexport {};\n", code: "TS1005", start: 9),
  Refusal(source: "var\nclass = 1;\n", code: "TS1005", start: 10),
  Refusal(source: "const\nclass = 1;\n", code: "TS1005", start: 12),
  Refusal(source: "class X { get x(,) { return 0; } }\n", code: "TS1138", start: 16),
  Refusal(source: "function f(:, 1) {}\n", code: "TS1138", start: 11),
  Refusal(source: "function f(;) {}\n", code: "TS1138", start: 11),
  Refusal(source: "function f((a)) {}\n", code: "TS1138", start: 11),
  Refusal(source: "function f(export) {}\n", code: "TS1359", start: 11),
  Refusal(source: "function f(export: number) {}\n", code: "TS1359", start: 11),
  Refusal(source: "function f(a, export) {}\n", code: "TS1359", start: 14),
  Refusal(source: "class A { m(export) {} }\n", code: "TS1359", start: 12),
  Refusal(source: "declare function f(export: number): void;\n", code: "TS1359", start: 19),
  Refusal(source: "const { a: export } = o;\n", code: "TS1359", start: 11),
  Refusal(source: "function f(export {}) {}\n", code: "TS1359", start: 11),
  Refusal(source: "function f(...: number[]) {}\n", code: "TS1003", start: 14),
  Refusal(source: "function f(..., a) {}\n", code: "TS1003", start: 14),
  Refusal(source: "function f(... = 1) {}\n", code: "TS1003", start: 15),
  Refusal(source: "let #x;\n", code: "TS1440", start: 0),
  Refusal(source: "declare var #x;\n", code: "TS18029", start: 12),
  Refusal(source: "declare let #x;\n", code: "TS18029", start: 12),
  Refusal(source: "var {#x} = y;\n", code: "TS1005", start: 7),
  Refusal(source: "const { #a } = x;\n", code: "TS1005", start: 11),
  Refusal(source: "using #x = 1;\n", code: "TS1434", start: 0),
  Refusal(source: "const f = (#x) => 1;\n", code: "TS1005", start: 15),
  Refusal(source: "const f = (a, , b) => 1;\n", code: "TS1138", start: 14),
  Refusal(source: "const f = (a, : b) => 1;\n", code: "TS1138", start: 14),
  Refusal(source: "const f = (a, = b) => 1;\n", code: "TS1138", start: 14),
  Refusal(source: "f<number,string>.\n", code: "TS1477", start: 1),
  Refusal(source: "f<number>.\n", code: "TS1477", start: 1),
  Refusal(source: "f<number>.g;\n", code: "TS1477", start: 1),
  Refusal(source: "f<number>?.g;\n", code: "TS1477", start: 1),
  Refusal(source: "for (let in) {}\n", code: "TS1109", start: 11),
  Refusal(source: "for (const in) {}\n", code: "TS1109", start: 13),
  Refusal(source: "for (var in) {}\n", code: "TS1109", start: 11),
  Refusal(source: "import 10;\n", code: "TS1128", start: 0),
  Refusal(source: "import 1 from \"x\";\n", code: "TS1128", start: 0),
  Refusal(source: "import 0x10;\n", code: "TS1128", start: 0),
  Refusal(source: "import 1.5;\n", code: "TS1128", start: 0),
  Refusal(source: "/// <reference path=\"missingquote.ts />\nclass C {\n}\n", code: "TS1084", start: 0),
  Refusal(source: "/// <reference foo=\"bar\" />\nclass C {}\n", code: "TS1084", start: 0),
  Refusal(source: "/// <reference path=a />\nclass C {}\n", code: "TS1084", start: 0),
  Refusal(source: "/// <reference />\nclass C {}\n", code: "TS1084", start: 0),
  Refusal(source: "/// <reference no-default-lib=\"false\"/>\nclass C {}\n", code: "TS1084", start: 0),
  Refusal(source: "/// <reference resolution-mode=\"import\" />\nclass C {}\n", code: "TS1084", start: 0),
  Refusal(source: "/// <reference preserve=\"true\"/>\nconst a = 1;\n", code: "TS1084", start: 0),
  Refusal(source: "// plain comment\n/// <reference />\nconst a = 1;\n", code: "TS1084", start: 17),
  Refusal(source: "var v = (x: any).y;\n", code: "TS1005", start: 16),
  Refusal(source: "var v = (x: any) + 1;\n", code: "TS1005", start: 17),
  Refusal(source: "var v = (x?: any).y;\n", code: "TS1005", start: 17),
  Refusal(source: "var v = (x: any): number;\n", code: "TS1005", start: 24),
  Refusal(source: "var v = (x: any: number);\n", code: "TS1005", start: 15),
  Refusal(source: "var v = (x: any,);\n", code: "TS1005", start: 17),
  Refusal(source: "function f(a = (x: any).y) {}\n", code: "TS1005", start: 23),
  Refusal(source: "var v = (x: any)!\n", code: "TS1005", start: 16),
  Refusal(source: "(a:number => { }\n", code: "TS1005", start: 10),
  Refusal(source: "function f(a=> 1) {}\n", code: "TS1005", start: 12),
  Refusal(source: "@<T> class C {}\n", code: "TS1109", start: 1),
  Refusal(source: "@<T>x class C {}\n", code: "TS1109", start: 1),
  Refusal(source: "@<[x] class C {}\n", code: "TS1109", start: 1),
  Refusal(source: "@<[[import(obju2c77,\n", code: "TS1109", start: 1),
  Refusal(source: "class C { @<T> m() {} }\n", code: "TS1109", start: 11),
  Refusal(source: "@dec<T>.x() class C {}\n", code: "TS1477", start: 4),
  Refusal(source: "(a: number, (b: number)) => a\n", code: "TS1138", start: 12),
  Refusal(source: "(a: number, (b)) => a\n", code: "TS1138", start: 12),
  Refusal(source: "(a: number, b: number, (c: number)) => a\n", code: "TS1138", start: 23),
  Refusal(source: "export const f = (a: number, (b: number)) => a;\n", code: "TS1138", start: 29),
  Refusal(source: "async (a: number, (b: number)) => a\n", code: "TS1138", start: 18),
  Refusal(source: "import while = require(\"dfdf\");\n", code: "TS1109", start: 7),
  Refusal(source: "import if = require(\"x\");\n", code: "TS1109", start: 7),
  Refusal(source: "import type = require(\"x\");\n", code: "TS1202", start: 0),
  Refusal(source: "const WhatFoo = foo<?>;\n", code: "TS1110", start: 21),
  Refusal(source: "const WhatFoo = foo<?>();\n", code: "TS1110", start: 21),
  Refusal(source: "const WhatBar = Bar<?>;\n", code: "TS1110", start: 21),
  Refusal(source: "const x = foo<number, ?>;\n", code: "TS1110", start: 23),
  Refusal(source: "const x = foo<?, number>;\n", code: "TS1110", start: 15),
  Refusal(source: "const x = foo<A | ?>(1);\n", code: "TS1110", start: 19),
  Refusal(source: "type T = Array<?>;\n", code: "TS1110", start: 16),
  Refusal(source: "const HuhFoo = foo<string?>;\n", code: "TS17019", start: 19),
  Refusal(source: "const NopeFoo = foo<?string>;\n", code: "TS17020", start: 20),
  Refusal(source: "type T = Array<?number>;\n", code: "TS17020", start: 15),
  Refusal(source: "g.2n;\n", code: "TS1434", start: 0),
  Refusal(source: "g.2n.x;\n", code: "TS1434", start: 0),
  Refusal(source: "g .2n;\n", code: "TS1434", start: 0),
  Refusal(source: "G@\u{0004}\u{fffd}\u{0004}\n", code: "TS1490", start: 0),
  Refusal(source: "const a = b / c;\n\u{fffd}\n", code: "TS1490", start: 0),
  Refusal(source: "declare namespace M {\n    export extension class C {}\n}\n", code: "TS1128", start: 26),
  Refusal(source: "namespace M {\n    export extension class C {}\n}\n", code: "TS1128", start: 18),
  Refusal(source: "declare module \"m\" {\n    export extension class C {}\n}\n", code: "TS1128", start: 25),
  Refusal(source: "declare global {\n    export extension class C {}\n}\n", code: "TS1128", start: 21),
  Refusal(source: "declare namespace M {\n    export foo;\n}\n", code: "TS1128", start: 26),
  Refusal(source: "declare namespace M {\n    export 1;\n}\n", code: "TS1128", start: 26),
  Refusal(source: "declare namespace M {\n    export (1);\n}\n", code: "TS1128", start: 26),
  Refusal(source: "declare namespace M {\n    export \"s\";\n}\n", code: "TS1128", start: 26),
  Refusal(source: "declare namespace M {\n    export extension;\n}\n", code: "TS1128", start: 26),
  Refusal(source: "namespace M {\n    export override class C {}\n}\n", code: "TS1128", start: 18),
  Refusal(source: "declare namespace M {\n    export with class C {}\n}\n", code: "TS1128", start: 26),
  Refusal(source: "declare namespace M {\n    export\n}\n", code: "TS1128", start: 26),
  Refusal(source: "namespace M {\n    export 1;\n}\n", code: "TS1128", start: 18),
  Refusal(source: "namespace M {\n    export (1);\n}\n", code: "TS1128", start: 18),
  Refusal(source: "let \\{62} source 2;\nexport {};\n", code: "TS1440", start: 0),
  Refusal(source: "abstract abstract class C {}\nexport {};\n", code: "TS1030", start: 9),
  Refusal(source: "export abstract abstract class C {}\nexport {};\n", code: "TS1030", start: 16),
  Refusal(source: "declare declare class C {}\nexport {};\n", code: "TS1030", start: 8),
  Refusal(source: "declare declare global {}\nexport {};\n", code: "TS1030", start: 8),
  Refusal(source: "declare abstract abstract class C {}\nexport {};\n", code: "TS1030", start: 17),
  Refusal(source: "abstract abstract declare class C {}\nexport {};\n", code: "TS1030", start: 9),
  Refusal(source: "abstract declare declare class C {}\nexport {};\n", code: "TS1029", start: 9),
  Refusal(source: "declare abstract declare class C {}\nexport {};\n", code: "TS1030", start: 17),
  Refusal(source: "abstract abstract interface I {}\nexport {};\n", code: "TS1242", start: 0),
  Refusal(source: "declare defer AmbientEnum {}\nexport {};\n", code: "TS1146", start: 7),
  Refusal(source: "export declare defer X {}\nexport {};\n", code: "TS1146", start: 14),
  Refusal(source: "declare defer class C {}\nexport {};\n", code: "TS1434", start: 8),
  Refusal(source: "declare defer\nX {}\nexport {};\n", code: "TS1434", start: 14),
] {
  let parsed = parse(row.source)
  assert !parsed.diagnostics.is_empty(), row.source
  assert parsed.diagnostics[0].code == row.code and parsed.diagnostics[0].span.start == row.start, row.source
}

## A numeric enum member name prints as its number text while the checker reports TS2452.
for row in [
  Form(source: "enum Nums { 1.0, 11e-1, 0.12e1, \"13e-1\", 0xF00D }\nexport {};\n", code: "var Nums;\n(function (Nums) { Nums[Nums[1] = 0] = 1; Nums[Nums[1.1] = 1] = 1.1; Nums[Nums[1.2] = 2] = 1.2; Nums[Nums[\"13e-1\"] = 3] = \"13e-1\"; Nums[Nums[61453] = 4] = 61453; })(Nums || (Nums = {}));\nexport {};"),
  Form(source: "enum X { 1 = 1, [2] = 2, \"3\" = 3 }\nexport {};\n", code: "var X;\n(function (X) { X[X[1] = 1] = 1; X[X[2] = 2] = 2; X[X[\"3\"] = 3] = \"3\"; })(X || (X = {}));\nexport {};"),
  Form(source: "enum E { 0n = 0 }\nexport {};\n", code: "var E;\n(function (E) { E[E[0n] = 0] = 0n; })(E || (E = {}));\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS2452", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A labeled enum is wrapped in a block, with var at module top level and let inside a block.
for row in [
  Form(source: "label: enum E { A }\nexport {};\n", code: "label: { var E; (function (E) { E[E[\"A\"] = 0] = \"A\"; })(E || (E = {})); }\nexport {};"),
  Form(source: "if (x) { inner: enum F { B } }\nexport {};\n", code: "if (x) { inner: { let F; (function (F) { F[F[\"B\"] = 0] = \"B\"; })(F || (F = {})); } }\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1344", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## An empty variable declaration keeps its keyword while the checker reports TS1123, or TS1344 under a label.
for row in [
  Form(source: "label: var;\nexport {};\n", code: "label: var ;\nexport {};"),
  Form(source: "namespace N { var; export var a = 1; }\nexport {};\n", code: "var N;\n(function (N) { var ; N.a = 1; })(N || (N = {}));\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  let code = if row.source.starts_with("label") { "TS1344" } else { "TS1123" }
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == code, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A constructor parameter property is assigned after the super call when one is written, in a base class too.
for row in [
  ModifierForm(source: "class D<T> { public constructor(public x: T) { super(); } }\nexport {};\n", printed: "class D { x; constructor(x) { super(); this.x = x; } }\nexport {};", error: "TS2335"),
  ModifierForm(source: "class B { constructor(public x: number) { f(); super(); g(); } }\nexport {};\n", printed: "class B { x; constructor(x) { f(); super(); this.x = x; g(); } }\nexport {};", error: "TS2335"),
  ModifierForm(source: "class A { constructor(public x: number) { f(); } }\nexport {};\n", printed: "class A { x; constructor(x) { this.x = x; f(); } }\nexport {};", error: ""),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty(), row.source
  let code = if parsed.checks.is_empty() { "" } else { parsed.checks[0].code }
  assert code == row.error and parsed.checks.len() <= 1, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A sequence expression in a computed property name is printed in parentheses, as tsc prints it after reporting TS1171.
for row in [
  ModifierForm(source: "var x = { [0, 1]: {} };\nexport {};\n", printed: "var x = { [(0, 1)]: {} };\nexport {};", error: "TS1171"),
  ModifierForm(source: "class C { [(0, 1)] = 1; }\nexport {};\n", printed: "class C { [(0, 1)] = 1; }\nexport {};", error: "TS1166"),
  ModifierForm(source: "const { [(0, 1)]: x } = o;\nexport {};\n", printed: "const { [(0, 1)]: x } = o;\nexport {};", error: ""),
  ModifierForm(source: "var x = { [(0, 1)]: {} };\nexport {};\n", printed: "var x = { [(0, 1)]: {} };\nexport {};", error: ""),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty(), row.source
  let code = if parsed.checks.is_empty() { "" } else { parsed.checks[0].code }
  assert code == row.error and parsed.checks.len() <= 1, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## An instantiated namespace misplaced in a block is lowered like a top-level one, while an empty or type-only one is erased.
for row in [
  ModifierForm(source: "function f() { namespace N { export const x = 1; } }\nexport {};\n", printed: "function f() { let N; (function (N) { N.x = 1; })(N || (N = {})); }\nexport {};", error: "TS1235"),
  ModifierForm(source: "if (true) { namespace C { export function g() {} } }\nexport {};\n", printed: "if (true) { let C; (function (C) { function g() { } C.g = g; })(C || (C = {})); }\nexport {};", error: "TS1235"),
  ModifierForm(source: "function f() { namespace A.B { export const x = 1; } }\nexport {};\n", printed: "function f() { let A; (function (A) { var B; (function (B) { B.x = 1; })(B = A.B || (A.B = {})); })(A || (A = {})); }\nexport {};", error: "TS1235"),
  ModifierForm(source: "function f() { namespace E { } namespace T { export type X = number; } }\nexport {};\n", printed: "function f() { }\nexport {};", error: "TS1235"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A declaration misplaced in a block is erased while the checker reports TS1235.
for row in [
  Form(source: "function f() { namespace M { } }\nexport {};\n", code: "function f() { }\nexport {};"),
  Form(source: "function f() { declare namespace M { } return 1; }\nexport {};\n", code: "function f() { return 1; }\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1235", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## An import declaration with a declare modifier reports TS1079 and is erased.
for row in [
  ModifierForm(source: "declare import a = b;\nexport {};\n", printed: "export {};", error: "TS1079"),
  ModifierForm(source: "declare import a = b;\n", printed: "\"use strict\";", error: "TS1079"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A generator constructor reports TS1368 and keeps its asterisk.
for row in [
  ModifierForm(source: "class C { *constructor() { } }\nexport {};\n", printed: "class C { *constructor() { } }\nexport {};", error: "TS1368"),
  ModifierForm(source: "class C { *constructor() { yield 1; } }\nexport {};\n", printed: "class C { *constructor() { yield 1; } }\nexport {};", error: "TS1368"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A bodiless accessor outside an abstract member reports TS1005 and prints with an empty body, while a bodiless method stays erased.
for row in [
  ModifierForm(source: "class C { get x(): number; }\nexport {};\n", printed: "class C { get x() { } }\nexport {};", error: "TS1005"),
  ModifierForm(source: "class C { set y(v: number); }\nexport {};\n", printed: "class C { set y(v) { } }\nexport {};", error: "TS1005"),
  ModifierForm(source: "abstract class A { abstract get ax(): number; get sub(): number; }\nexport {};\n", printed: "class A { get sub() { } }\nexport {};", error: "TS1005"),
  ModifierForm(source: "class C { m(a: any); m(a: any) { } }\nexport {};\n", printed: "class C { m(a) { } }\nexport {};", error: "TS7010"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A side-effect import with a defer or source phase is erased, while a binding keeps the phase in the printed import.
for row in [
  ModifierForm(source: "import source \"./a.js\";\nexport {};\n", printed: "export {};", error: "TS18111"),
  ModifierForm(source: "import defer \"./a.js\";\nexport {};\n", printed: "export {};", error: ""),
  ModifierForm(source: "import defer foo from \"./a\";\nfoo();\nimport defer \"./a.js\";\n", printed: "import defer foo from \"./a.js\";\nfoo();", error: "TS18058"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty(), row.source
  let codes = if parsed.checks.is_empty() { "" } else { parsed.checks[0].code }
  assert codes == row.error and parsed.checks.len() <= 1, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## An import alias that uses import type reports TS1392, and one whose root is a type-only import binding reports TS1380.
type ImportAliasCheck = {source: Str, code: Str, start: Int}
for row in [
  ImportAliasCheck(source: "import type * as a from './a';\nimport A = a.A;\nexport {};\n", code: "TS1380", start: 42),
  ImportAliasCheck(source: "import type { X } from './a';\nimport Y = X;\nexport {};\n", code: "TS1380", start: 41),
  ImportAliasCheck(source: "import type A from './a';\nimport B = A;\nexport {};\n", code: "TS1380", start: 37),
  ImportAliasCheck(source: "namespace ns { export class Foo {} }\nimport type Foo = ns.Foo;\n", code: "TS1392", start: 37),
  ImportAliasCheck(source: "import * as ns from './a';\nimport type A = ns.A;\n", code: "TS1392", start: 27),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.code and parsed.checks[0].span.start == row.start, row.source
}
for source in ["import * as ns from './a';\nimport A = ns.A;\nexport {};\n", "namespace N { export type T = 1; }\nimport t = N.T;\nexport {};\n"] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), source
}
## A catch annotation that names a same-file alias of any or unknown is accepted, and a catch block may redeclare its binding.
let aliased_catch = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: "type A = any;\nfunction f() {\n  try { } catch (e: A) { }\n  try { } catch (e: Error) { }\n}\n"), checking: true)
assert aliased_catch.diagnostics.is_empty() and aliased_catch.checks.len() == 1 and aliased_catch.checks[0].code == "TS1196" and aliased_catch.checks[0].span.start == 76
let redeclared_catch = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: "function f() { try { } catch (e: string) { let e; } }\n"), checking: true)
assert redeclared_catch.diagnostics.is_empty() and redeclared_catch.checks.len() == 1 and redeclared_catch.checks[0].code == "TS1196" and redeclared_catch.checks[0].span.start == 33

let typed_alias = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: "namespace ns { export class Foo {} }\nimport type Foo = ns.Foo;\n"), checking: true)
if let Ok(output) = printer.emit(typed_alias, false) {
  assert output.code == "\"use strict\";\nvar ns;\n(function (ns) { class Foo { } ns.Foo = Foo; })(ns || (ns = {}));", output.code
} else { assert false, "typed alias emit" }

## An async modifier on a class or enum and a static modifier on a namespace member are reported by the checker and kept in the printed declaration.
for row in [
  ModifierForm(source: "async class C { }\nexport {};\n", printed: "async class C { }\nexport {};", error: "TS1042"),
  ModifierForm(source: "async enum E { Value }\nexport {};\n", printed: "async var E;\n(function (E) { E[E[\"Value\"] = 0] = \"Value\"; })(E || (E = {}));\nexport {};", error: "TS1042"),
  ModifierForm(source: "namespace N { static var x = 0; }\nexport {};\n", printed: "var N;\n(function (N) { static var x = 0; })(N || (N = {}));\nexport {};", error: "TS1044"),
  ModifierForm(source: "namespace N { static function fn(x: string) { } }\nexport {};\n", printed: "var N;\n(function (N) { static function fn(x) { } })(N || (N = {}));\nexport {};", error: "TS1044"),
  ModifierForm(source: "namespace N { static class SC { } }\nexport {};\n", printed: "var N;\n(function (N) { static class SC { } })(N || (N = {}));\nexport {};", error: "TS1044"),
  ModifierForm(source: "namespace N { static enum SE { X } }\nexport {};\n", printed: "var N;\n(function (N) { static let SE; (function (SE) { SE[SE[\"X\"] = 0] = \"X\"; })(SE || (SE = {})); })(N || (N = {}));\nexport {};", error: "TS1044"),
  ModifierForm(source: "namespace N { static namespace M { class A { } } }\nexport {};\n", printed: "var N;\n(function (N) { static let M; (function (M) { class A { } })(M || (M = {})); })(N || (N = {}));\nexport {};", error: "TS1044"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## An abstract member with an implementation is reported by the checker and printed without the abstract modifier, while a bodiless one is erased.
for row in [
  ModifierForm(source: "abstract class A { abstract constructor() {} }\nexport {};\n", printed: "class A { constructor() { } }\nexport {};", error: "TS1242"),
  ModifierForm(source: "class B { abstract foo() {} }\nexport {};\n", printed: "class B { foo() { } }\nexport {};", error: "TS1244"),
  ModifierForm(source: "abstract class A { abstract foo() {} }\nexport {};\n", printed: "class A { foo() { } }\nexport {};", error: "TS1245"),
  ModifierForm(source: "abstract class A { abstract get aa() { return 1; } abstract set bb(x: string) {} }\nexport {};\n", printed: "class A { get aa() { return 1; } set bb(x) { } }\nexport {};", error: "TS1318"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A rest parameter property reports TS1317 and still declares the field and the constructor assignment.
for row in [
  ModifierForm(source: "class C { constructor(public ...args: string[]) {} }\nexport {};\n", printed: "class C { args; constructor(...args) { this.args = args; } }\nexport {};", error: "TS1317"),
  ModifierForm(source: "class C { x = 1; constructor(public ...rest: string[]) {} }\nexport {};\n", printed: "class C { rest; x = 1; constructor(...rest) { this.rest = rest; } }\nexport {};", error: "TS1317"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A stray export modifier in a block, label, if body or class element is reported by the checker and kept in written position when printed.
type ModifierForm = {source: Str, printed: Str, error: Str}
for row in [
  ModifierForm(source: "class C { export bar = 1; }\nexport {};\n", printed: "class C { export bar = 1; }\nexport {};", error: "TS1031"),
  ModifierForm(source: "class C { static export t = 3; export static s = 2; }\nexport {};\n", printed: "class C { static export t = 3; export static s = 2; }\nexport {};", error: "TS1031"),
  ModifierForm(source: "class C { export get a() { return 1; } export m() { } }\nexport {};\n", printed: "class C { export get a() { return 1; } export m() { } }\nexport {};", error: "TS1031"),
  ModifierForm(source: "{ export var x = 1; }\nexport {};\n", printed: "{ export var x = 1; }\nexport {};", error: "TS1184"),
  ModifierForm(source: "function f() { export function bar() { } }\nexport {};\n", printed: "function f() { export function bar() { } }\nexport {};", error: "TS1184"),
  ModifierForm(source: "label: export const title = 1;\nexport {};\n", printed: "label: export const title = 1;\nexport {};", error: "TS1344"),
  ModifierForm(source: "if (true) export const cssExports = 1;\nexport {};\n", printed: "if (true) export const cssExports = 1;\nexport {};", error: "TS1184"),
  ModifierForm(source: "class C { export constructor() { } }\nexport {};\n", printed: "class C { constructor() { } }\nexport {};", error: "TS1031"),
  ModifierForm(source: "class C { export async constructor() { } }\nexport {};\n", printed: "class C { constructor() { } }\nexport {};", error: "TS1031"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A rest element initializer is reported as TS1186 and still printed in an array pattern, with tsc's slice form under a namespace.
for row in [
  ModifierForm(source: "declare var a: number[];\nvar [...x = a] = a;\nexport {};\n", printed: "var [...x = a] = a;\nexport {};", error: "TS1186"),
  ModifierForm(source: "declare var a: number[];\nnamespace N { export const [...y = a] = a; }\nexport {};\n", printed: "var N;\n(function (N) { var _a; _a = a.slice(), N.y = _a === void 0 ? a : _a; })(N || (N = {}));\nexport {};", error: "TS1186"),
  ModifierForm(source: "declare var a: number[];\nnamespace N { export const [...y] = a; }\nexport {};\n", printed: "var N;\n(function (N) { N.y = a.slice(); })(N || (N = {}));\nexport {};", error: ""),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty(), row.source
  let code = if parsed.checks.is_empty() { "" } else { parsed.checks[0].code }
  assert code == row.error and parsed.checks.len() <= 1, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A repeated modifier is erased with its declaration while the checker reports TS1030.
type RepeatedModifier = {source: Str, start: Int, output: Str}
for row in [
  RepeatedModifier(source: "namespace M { export export var x = 1; }\nexport {};\n", start: 21, output: "var M;\n(function (M) { M.x = 1; })(M || (M = {}));\nexport {};"),
  RepeatedModifier(source: "namespace M { declare declare var x; }\nexport {};\n", start: 22, output: "var M;\n(function (M) { })(M || (M = {}));\nexport {};"),
  RepeatedModifier(source: "export export interface I {}\n", start: 7, output: "export {};"),
  RepeatedModifier(source: "abstract abstract class C {}\nexport {};\n", start: 9, output: "class C { }\nexport {};"),
  RepeatedModifier(source: "abstract abstract class C { abstract m(): void; }\nexport {};\n", start: 9, output: "class C { }\nexport {};"),
  RepeatedModifier(source: "export abstract abstract class C {}\nexport {};\n", start: 16, output: "export class C { }"),
  RepeatedModifier(source: "declare declare class C {}\nexport {};\n", start: 8, output: "export {};"),
  RepeatedModifier(source: "declare declare global {}\nexport {};\n", start: 8, output: "export {};"),
  RepeatedModifier(source: "declare abstract abstract class C {}\nexport {};\n", start: 17, output: "export {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == "TS1030" and parsed.checks[0].span.start == row.start, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.output, row.source } else { assert false, row.source }
}

## A repeated readonly modifier in a type member still parses and erases its type while the checker reports TS1030.
for row in [
  Form(source: "type T = { readonly readonly a: number };\nexport {};\n", code: "export {};"),
  Form(source: "interface I { readonly readonly a: number }\nexport {};\n", code: "export {};"),
  Form(source: "type T = { readonly readonly [K in \"a\"]?: number };\nexport {};\n", code: "export {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1030", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A second export keyword in front of an export declaration defers TS1193 at the first one.
type ExportModifierError = {source: Str, code: Str, start: Int}
for row in [
  ExportModifierError(source: "export\nexport {};\n", code: "TS1193", start: 0),
  ExportModifierError(source: "export export {};\n", code: "TS1193", start: 0),
  ExportModifierError(source: "export\nexport * from \"m\";\n", code: "TS1193", start: 0),
  ExportModifierError(source: "export\nexport type { A } from \"m\";\n", code: "TS1193", start: 0),
  ExportModifierError(source: "const local = 1;\nexport { local as alias };\nexport\nexport {};\n", code: "TS1193", start: 44),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == row.code and parsed.checks[0].span.start == row.start, row.source
}

## A misplaced modifier sequence is reported while the declaration is erased.
type ModifierError = {source: Str, code: Str, start: Int}
for row in [
  ModifierError(source: "declare export import a = x.c;\nexport {};\n", code: "TS1029", start: 8),
  ModifierError(source: "declare export = x;\nexport {};\n", code: "TS1120", start: 0),
  ModifierError(source: "export export = x;\nexport {};\n", code: "TS1120", start: 0),
  ModifierError(source: "export public import a = x.c;\nexport {};\n", code: "TS1044", start: 7),
  ModifierError(source: "function f() { declare export function g() { } }\nexport {};\n", code: "TS1184", start: 15),
  ModifierError(source: "declare module \"m\" { declare export import a = x.c; }\nexport {};\n", code: "TS1038", start: 21),
  ModifierError(source: "declare export module \"m\" {\n}\nexport {};\n", code: "TS1029", start: 8),
  ModifierError(source: "var x = \"filename\";\nimport foo = require(x);\n", code: "TS1141", start: 41),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == row.code and parsed.checks[0].span.start == row.start, row.source
}

assert parse("export declare module \"m\" {\n}\nexport {};\n").checks.is_empty()

## A module element inside a block is erased while the checker reports TS1232 or TS1233.
type BlockModule = {source: Str, code: Str, start: Int}
for row in [
  BlockModule(source: "{ import c = require(\"m\"); }\nexport {};\n", code: "TS1232", start: 2),
  BlockModule(source: "{ export { a } from \"m\"; }\nexport {};\n", code: "TS1233", start: 2),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == row.code and parsed.checks[0].span.start == row.start, row.source
}

## Module syntax written inside a block reports its diagnostic and prints where it was written.
type BlockSyntax = {source: Str, code: Str, error: Str}
for row in [
  BlockSyntax(source: "{\n  export { a } from \"exportNamed\";\n  export * from \"exportStar\";\n  import { b } from \"importNamed\";\n  import c = require(\"importEquals\");\n  import \"sideEffect\";\n}\n", code: "\"use strict\";\n{ export { a } from \"exportNamed\"; export * from \"exportStar\"; import { b } from \"importNamed\"; import c = require(\"importEquals\"); import \"sideEffect\"; }", error: "TS1233"),
  BlockSyntax(source: "{\n  export = M;\n  export { foo };\n  export { baz as b } from \"ambient\";\n  export default v;\n  export default class C { }\n  export function bee() { }\n  import I = M;\n  import I2 = require(\"foo\");\n  import * as Foo from \"ambient\";\n  import bar from \"ambient\";\n  import { baz } from \"ambient\";\n  import \"ambient\";\n}\n", code: "\"use strict\";\n{ export = M; export { foo }; export { baz as b } from \"ambient\"; export default v; export default class C { } export function bee() { } var I = M; import I2 = require(\"foo\"); import * as Foo from \"ambient\"; import bar from \"ambient\"; import { baz } from \"ambient\"; import \"ambient\"; }", error: "TS1231"),
  BlockSyntax(source: "namespace P { { export = M; import I = M; import I2 = require(\"foo\"); } }\n", code: "\"use strict\";\nvar P;\n(function (P) { { export = M; import I2 = require(\"foo\"); } })(P || (P = {}));", error: "TS1231"),
  BlockSyntax(source: "export export class Foo { public Bar() { } }\n", code: "export export class Foo { Bar() { } }", error: "TS1030"),
  BlockSyntax(source: "namespace x { interface c { } }\nexport public import a = x.c;\nexport private import b = x.c;\nvar b: a;\n", code: "export var a = x.c;\nexport var b = x.c;\nvar b;", error: "TS1044"),
  BlockSyntax(source: "namespace x { interface c { } }\ndeclare export import a = x.c;\nvar b: a;\n", code: "var b;\nexport {};", error: "TS1029"),
  BlockSyntax(source: "{\n   declare function f() { }\n   export function f() { }\n   declare export function f() { }\n}\n", code: "\"use strict\";\n{ export function f() { } }", error: "TS1184"),
  BlockSyntax(source: "typeof import.source;\n", code: "\"use strict\";\ntypeof import.source;", error: "TS1005"),
  BlockSyntax(source: "import.defer;\n\n(import.defer)(\"a\");\n\nFunction(import.defer);\n\nimport.defer\n", code: "\"use strict\";\nimport.defer;\n(import.defer)(\"a\");\nFunction(import.defer);\nimport.defer;", error: "TS1005"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty(), row.source
  assert !parsed.checks.is_empty() and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## An entity import alias rooted in a require import keeps its value form while the checker reports TS1202.
for row in [
  Form(source: "import x = require(\"foo\");\nimport y = x;\ny.m.foo();\nexport {};\n", code: "var y = x;\ny.m.foo();\nexport {};"),
  Form(source: "import x = require(\"foo\");\nimport y = x;\nexport {};\n", code: "export {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1202", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A parameter decorator prints before its parameter while the checker reports TS1206.
for row in [
  Form(source: "declare const dec: any;\nclass C { method(@dec p: number) {} }\nexport {};\n", code: "class C { method(@dec p) { } }\nexport {};"),
  Form(source: "class C { constructor(@a @b(1) x: any) {} }\nexport {};\n", code: "class C { constructor(@a @b(1) x) { } }\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1206", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## An async modifier on an accessor, constructor or before static keeps its written place while the checker reports the modifier error.
for row in [
  Form(source: "class C { async constructor() {} }\nexport {};\n", code: "class C { async constructor() { } }\nexport {};"),
  Form(source: "class C { async get x() { return 1; } async set y(v) {} }\nexport {};\n", code: "class C { async get x() { return 1; } async set y(v) { } }\nexport {};"),
  Form(source: "const C = class { async static *g() { yield; } };\nexport {};\n", code: "const C = class { async static *g() { yield; } };\nexport {};"),
  Form(source: "class C { static async get x() { return 1; } }\nexport {};\n", code: "class C { static async get x() { return 1; } }\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A for-in or for-of head keeps its whole declaration list while the checker reports the head error.
for row in [
  Form(source: "for (var a, b of X) {}\nexport {};\n", code: "for (var a, b of X) { }\nexport {};"),
  Form(source: "for (const a = 1 of X) {}\nexport {};\n", code: "for (const a = 1 of X) { }\nexport {};"),
  Form(source: "for (var of X) {}\nexport {};\n", code: "for (var  of X) { }\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## An import written with an export modifier reports TS1191 and keeps the modifier when its binding is used.
for row in [
  Form(source: "export import x from \"m\";\nexport var y = x;\n", code: "export import x from \"m\";\nexport var y = x;"),
  Form(source: "export import { a } from \"m\";\nexport var y = a;\n", code: "export import { a } from \"m\";\nexport var y = a;"),
  Form(source: "export import \"server\";\n", code: "export import \"server\";"),
  Form(source: "export import x from \"m\";\n", code: "export {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1191", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## An extra class base after a comma or a second extends clause is reported by the checker and printed in place.
for row in [
  Form(source: "class C extends A, B { }\nexport {};\n", code: "class C extends A, B { }\nexport {};"),
  Form(source: "class C extends A extends B { }\nexport {};\n", code: "class C extends A extends B { }\nexport {};"),
  Form(source: "class C implements I { }\nclass D extends A, B { }\nexport {};\n", code: "class C { }\nclass D extends A, B { }\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## An export assignment is erased from ESNext output while the checker reports TS1203, and a name it references keeps its import.
for row in [
  Form(source: "import { foo } from \"m\";\nexport = foo;\n", code: "import { foo } from \"m\";"),
  Form(source: "const a = 1;\nexport = { a };\n", code: "const a = 1;\nexport {};"),
  Form(source: "export = class { x = 1 };\n", code: "export {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1203", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## In the checking channel a four-digit TS1xxx grammar check wins over other deferred reports; diagnostics mode keeps the earliest report and files without a grammar check keep theirs.
for row in [
  Form(source: "interface A { (x): void }\nexport = 1;\n", code: "TS1203"),
  Form(source: "interface A { m() }\nexport = 1;\n", code: "TS1203"),
  Form(source: "declare var v;\nexport = 1;\n", code: "TS1203"),
  Form(source: "declare class C { x; }\nexport = 1;\n", code: "TS1203"),
  Form(source: "interface A { [k: string]; }\nexport = 1;\n", code: "TS1203"),
  Form(source: "var x = {\n  get x() { return 1; },\n  get x() { return 1; }\n};\n", code: "TS1118"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.code, row.source
}
for row in [
  Form(source: "interface A { (x): void }\nexport = 1;\n", code: "TS7006"),
  Form(source: "interface A { m() }\nexport = 1;\n", code: "TS7010"),
  Form(source: "declare var v;\nexport = 1;\n", code: "TS7005"),
  Form(source: "declare class C { x; }\nexport = 1;\n", code: "TS7008"),
  Form(source: "interface A { [k: string]; }\nexport = 1;\n", code: "TS7062"),
  Form(source: "var x = {\n  get x() { return 1; },\n  get x() { return 1; }\n};\n", code: "TS2300"),
] {
  assert parse(row.source).diagnostics[0].code == row.code, row.source
}
for row in [
  Form(source: "interface A { (x): void }\n", code: "TS7006"),
  Form(source: "interface A { m() }\n", code: "TS7010"),
  Form(source: "declare var v;\n", code: "TS7005"),
  Form(source: "declare class C { x; }\n", code: "TS7008"),
  Form(source: "interface A { [k: string]; }\n", code: "TS7062"),
  Form(source: "interface I { [k: string]: any; [k: string]: any; }\n", code: "TS2374"),
  Form(source: "function f(): void;\nfunction f(): void;\n", code: "TS2391"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.checks.len() == 1 and parsed.checks[0].code == row.code, row.source
}

## A computed enum member name prints its expression in both the key and reverse mapping while the checker reports TS1164.
for row in [
  Form(source: "enum E { [e] = 1 }\nexport {};\n", code: "var E;\n(function (E) { E[E[e] = 1] = e; })(E || (E = {}));\nexport {};"),
  Form(source: "declare const o: { v: number };\nenum E { [o.v] = 1 }\nexport {};\n", code: "var E;\n(function (E) { E[E[o.v] = 1] = o.v; })(E || (E = {}));\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1164", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A strict-mode `with` statement emits its condition and body while the checker reports TS1101.
for row in [
  Form(source: "with (x) { y; }\nexport {};\n", code: "with (x) { y; }\nexport {};"),
  Form(source: "with (a, b) x;\nexport {};\n", code: "with (a, b) x;\nexport {};"),
  Form(source: "function f() { with (1) {} }\nexport {};\n", code: "function f() { with (1) { } }\nexport {};"),
  Form(source: "// @ts-ignore\nwith (false) { }\n", code: "\"use strict\";\nwith (false) { }"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1101", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## An empty variable declaration prints as written while the checker reports TS1123.
for row in [
  Form(source: "var;\nexport {};\n", code: "var ;\nexport {};"),
  Form(source: "const;\nexport {};\n", code: "const ;\nexport {};"),
  Form(source: "var\n1;\nexport {};\n", code: "var ;\n1;\nexport {};"),
  Form(source: "const\nexport {};\n", code: "const ;\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1123", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A require import inside a namespace body erases while the checker reports TS1147.
for row in [
  Form(source: "namespace m { import x = require(\"m\"); }\nexport {};\n", code: "export {};"),
  Form(source: "namespace m { import x = require(\"m\"); var a = x.b; }\nexport {};\n", code: "var m;\n(function (m) { var a = x.b; })(m || (m = {}));\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1147", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A namespace export assignment prints inside the namespace body while the checker reports TS1063.
for row in [
  Form(source: "namespace N { export = exportOperandName; }\n", code: "\"use strict\";\nvar N;\n(function (N) { export = exportOperandName; })(N || (N = {}));"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1063", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A namespace export clause erases while the checker reports TS1194; a non-empty clause keeps the namespace instantiated.
for row in [
  Form(source: "namespace M { export {}; }\nexport {};\n", code: "export {};"),
  Form(source: "namespace M { export var v = 0; export { v as w }; }\nexport {};\n", code: "var M;\n(function (M) { M.v = 0; })(M || (M = {}));\nexport {};"),
  Form(source: "namespace M { export var v = 0; }\nnamespace M { export { v as w }; }\nexport {};\n", code: "var M;\n(function (M) { M.v = 0; })(M || (M = {}));\n(function (M) { })(M || (M = {}));\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1194", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## An import type with a non-string argument erases while the checker reports TS1141 at the argument.
for row in [
  Form(source: "export const x: import(Foo).Bar = undefined as any;\n", code: "export const x = undefined;"),
  Form(source: "type T = import(import(\"./a\").Bar).Baz;\n", code: "\"use strict\";"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1141", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A computed member key that is not a literal or an entity erases while the checker reports TS1169 or TS1170 at the bracket.
type KeyCheck = {source: Str, code: Str, check: Str}
for row in [
  KeyCheck(source: "interface I { [\"\" + \"\"](): void; }\n", code: "\"use strict\";", check: "TS1169"),
  KeyCheck(source: "interface I<T> { [foo<T>()](): void; }\n", code: "\"use strict\";", check: "TS1169"),
  KeyCheck(source: "var v: { [\"\" + \"\"](): void; };\n", code: "\"use strict\";\nvar v;", check: "TS1170"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.check, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A namespace star export with a non-string source erases while the checker reports TS1141 at the source.
for row in [
  Form(source: "namespace Bbb { export class SomeType { } export * from Aaa; }\nexport {};\n", code: "var Bbb;\n(function (Bbb) { class SomeType { } Bbb.SomeType = SomeType; })(Bbb || (Bbb = {}));\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1141", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A namespace default export reports TS1319 and emits as tsc emits it: classes under a local name, functions with the default prefix, expressions as written.
for row in [
  Form(source: "namespace N { export default class {} }\nexport {};\n", code: "var N;\n(function (N) { class default_1 { } N.default_1 = default_1; })(N || (N = {}));\nexport {};"),
  Form(source: "namespace N { export default class C {} }\nexport {};\n", code: "var N;\n(function (N) { class C { } N.C = C; })(N || (N = {}));\nexport {};"),
  Form(source: "namespace N { export default function () {} }\nexport {};\n", code: "var N;\n(function (N) { default function () { } N.default_1 = default_1; })(N || (N = {}));\nexport {};"),
  Form(source: "namespace N { export default foo; }\nexport {};\n", code: "var N;\n(function (N) { export default foo; })(N || (N = {}));\nexport {};"),
  Form(source: "namespace N { export default class {} }\nnamespace M { export default abstract class {} }\nexport {};\n", code: "var N;\n(function (N) { class default_1 { } N.default_1 = default_1; })(N || (N = {}));\nvar M;\n(function (M) { class default_2 { } M.default_2 = default_2; })(M || (M = {}));\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1319", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## An anonymous class declaration with decorators takes the next generated default name, while a default export carrying only class decorators stays anonymous.
for row in [
  ModifierForm(source: "class { @x m() {} };\nexport {};\n", printed: "class default_1 { @x m() { } }\n;\nexport {};", error: "TS1211"),
  ModifierForm(source: "@dec class {}\nexport {};\n", printed: "@dec class default_1 { }\nexport {};", error: "TS1211"),
  ModifierForm(source: "export default class { @x m() {} }\n", printed: "export default class default_1 { @x m() { } }", error: ""),
  ModifierForm(source: "@dec export default class {}\nexport {};\n", printed: "@dec export default class { }", error: ""),
  ModifierForm(source: "class { @x m() {} };\nclass { @x m() {} };\nexport {};\n", printed: "class default_1 { @x m() { } }\n;\nclass default_2 { @x m() { } }\n;\nexport {};", error: "TS1211"),
  ModifierForm(source: "declare var dec: any;\n@dec default class {}\nexport {};\n", printed: "@dec default class default_1 { }\nexport {};", error: "TS1029"),
  ModifierForm(source: "declare function decorator(constructor: any): any;\n@decorator\ndefault class {}\n", printed: "\"use strict\";\n@decorator default class default_1 { }", error: "TS1029"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty(), row.source
  let code = if parsed.checks.is_empty() { "" } else { parsed.checks[0].code }
  assert code == row.error and parsed.checks.len() <= 1, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A decorator on an abstract accessor or an import alias reports TS1206 at the decorator and the member is erased.
for row in [
  ModifierForm(source: "declare let dec: any;\nabstract class C {\n  @dec(11) abstract get method1(): number;\n}\n", printed: "\"use strict\";\nclass C { }", error: "TS1206"),
  ModifierForm(source: "var a,\nreturn;\n", printed: "\"use strict\";\nvar a;\nreturn;", error: "TS1009"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## Assignment expressions whose target is not a reference print as written while the checker reports TS2364 or TS2405.
type Checked = {source: Str, code: Str, check: Str}
for row in [
  Checked(source: "var x;\n(1, x)=0;\n", code: "\"use strict\";\nvar x;\n(1, x) = 0;", check: "TS2364"),
  Checked(source: "declare var y: any;\nvar x = new y = 5;\n", code: "\"use strict\";\nvar x = new y = 5;", check: "TS2364"),
  Checked(source: "(foo()) = bar;\n", code: "\"use strict\";\n(foo()) = bar;", check: "TS2364"),
  Checked(source: "import.meta = foo;\n", code: "import.meta = foo;\nexport {};", check: "TS2364"),
  Checked(source: "for (a = 1 in b) {\n}\n", code: "\"use strict\";\nfor (a = 1 in b) { }", check: "TS2405"),
  Checked(source: "try {\n}\ncatch (e = 1) {\n}\n", code: "\"use strict\";\ntry { } catch (e = 1) { }", check: "TS1197"),
  Checked(source: "var [...x = a] = a;\n", code: "\"use strict\";\nvar [...x = a] = a;", check: "TS1186"),
  Checked(source: "declare var b: any;\nvar {...x = a} = b;\n", code: "\"use strict\";\nvar { ...x = a } = b;", check: "TS1186"),
  Checked(source: "var f = ()\n  => 1;\n", code: "\"use strict\";\nvar f = () => 1;", check: "TS1200"),
  Checked(source: "interface I {\n  [a = 0]\n}\n", code: "\"use strict\";", check: "TS1169"),
  Checked(source: "type T = { [y = 0]: string };\n", code: "\"use strict\";", check: "TS1170"),
  Checked(source: "type X = { a: 1; [K in T]: void };\nexport {};\n", code: "export {};", check: "TS7061"),
  Checked(source: "class C { [P in T]: any }\nexport {};\n", code: "class C { [P in T]; }\nexport {};", check: "TS7061"),
  Checked(source: "class C { [P in 'a' | 'b']: any }\nexport {};\n", code: "class C { [P in 'a' | 'b']; }\nexport {};", check: "TS1166"),
  Checked(source: "class C { m(): void\n [x: string]: any }\nexport {};\n", code: "class C { }\nexport {};", check: "TS2391"),
  Checked(source: "@dec\nimport lib = require('./x');\n", code: "export {};", check: "TS1206"),
  Checked(source: "declare function dec(x: any): any;\nnamespace M2 { @dec import X = M1.X; }\nexport {};\n", code: "export {};", check: "TS1206"),
  Checked(source: "(this as any) = 1;\nexport {};\n", code: "this = 1;\nexport {};", check: "TS2364"),
  Checked(source: "declare var o: any;\n({ a: 1 }) = o;\n", code: "\"use strict\";\n({ a: 1 }) = o;", check: "TS2364"),
  Checked(source: "declare var o: any;\n({ a }) = o;\n", code: "\"use strict\";\n({ a }) = o;", check: "TS2364"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.check, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A global namespace export parses in a declaration file and erases from emit.
for row in [
  Form(source: "export as namespace R;\n", code: ""),
  Form(source: "export as namespace R;\nexport {};\n", code: ""),
] {
  let declared = parser.parse(model.Source(id: model.FileId(0), name: "forms.d.ts", text: row.source))
  assert declared.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(declared, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## Type aliases parse in `.tsx` and erase like in `.ts`; JSX stays preserve-mode.
for row in [
  Form(source: "type T = number;\nexport {};\n", code: "export {};"),
  Form(source: "export type U = string;\nexport {};\n", code: "export {};"),
] {
  let parsed = parse_tsx(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## JSX elements, fragments, attributes and children parse in `.tsx` and print in preserve mode.
for row in [
  Form(source: "const a = <div />;\nexport {};\n", code: "const a = <div />;\nexport {};"),
  Form(source: "const a = <div/>;\nexport {};\n", code: "const a = <div />;\nexport {};"),
  Form(source: "const b = <div>Hello</div>;\nexport {};\n", code: "const b = <div>Hello</div>;\nexport {};"),
  Form(source: "const c = <Comp a={1} b=\"x\" {...p}/>;\nexport {};\n", code: "const c = <Comp a={1} b=\"x\" {...p}/>;\nexport {};"),
  Form(source: "const d = <><span>hi</span></>;\nexport {};\n", code: "const d = <><span>hi</span></>;\nexport {};"),
  Form(source: "const e = <Foo.Bar />;\nexport {};\n", code: "const e = <Foo.Bar />;\nexport {};"),
  Form(source: "const f = <a:b />;\nexport {};\n", code: "const f = <a:b />;\nexport {};"),
  Form(source: "const g = <Foo<T> />;\nexport {};\n", code: "const g = <Foo />;\nexport {};"),
  Form(source: "const h = <div>{x}</div>;\nexport {};\n", code: "const h = <div>{x}</div>;\nexport {};"),
  Form(source: "const i = async () => <div />;\nexport {};\n", code: "const i = async () => <div />;\nexport {};"),
  Form(source: "const j = <div x='' {...foo} y=''/>;\nexport {};\n", code: "const j = <div x='' {...foo} y=''/>;\nexport {};"),
  Form(source: "const k = <a>#<i/></a>;\nexport {};\n", code: "const k = <a>#<i /></a>;\nexport {};"),
  Form(source: "const f = <T,>(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Form(source: "const g = <T extends unknown>(x: T) => x;\nexport {};\n", code: "const g = (x) => x;\nexport {};"),
  Form(source: "const f = <T, U>(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Form(source: "const f = <T = string>(x: T) => x;\nexport {};\n", code: "const f = (x) => x;\nexport {};"),
  Form(source: "const a = <div b={} c={1} />;\nexport {};\n", code: "const a = <div b= c={1}/>;\nexport {};"),
  Form(source: "const x = </**/div></div>;\nexport {};\n", code: "const x = <div></div>;\nexport {};"),
] {
  let parsed = parse_tsx(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## Malformed JSX reports tsc's syntax diagnostics at the same positions.
for row in [
  Rejection(source: "const a = <div>;", code: "TS17008", start: 11),
  Rejection(source: "const a = <a></b>;", code: "TS17002", start: 15),
  Rejection(source: "const a = <a:b></b>;", code: "TS17002", start: 17),
  Rejection(source: "const a = <>hi</div>;", code: "TS17015", start: 16),
  Rejection(source: "const a = <>hi;", code: "TS17014", start: 10),
  Rejection(source: "const a = <div {props} />;", code: "TS1005", start: 16),
  Rejection(source: "const a = <a b=d />;", code: "TS1145", start: 15),
  Rejection(source: "const a = <div foo= />;", code: "TS1145", start: 20),
  Rejection(source: "const a = <div>stuff</div {p}>;", code: "TS1005", start: 26),
  Rejection(source: "const a = <div>}</div>;", code: "TS1381", start: 15),
  Rejection(source: "const a = <div>{\"foo\"}}</div>;", code: "TS1381", start: 22),
  Rejection(source: "const a = <div>></div>;", code: "TS1382", start: 15),
  Rejection(source: "const a = <div>a>b</div>;", code: "TS1382", start: 16),
  Rejection(source: "const a = <a[foo]></a>;", code: "TS1003", start: 12),
  Rejection(source: "const a = <a: />;", code: "TS1003", start: 14),
  Rejection(source: "const a = <a.></a.>;", code: "TS1003", start: 13),
  Rejection(source: "const a = <a ... />;", code: "TS1003", start: 13),
  Rejection(source: "const a = <a:b.c></a:b.c>;", code: "TS1003", start: 14),
  Rejection(source: "const a = <a.b:c></a.b:c>;", code: "TS1003", start: 14),
  Rejection(source: "const a = <a b=<} />;", code: "TS1003", start: 16),
  Rejection(source: "const a = <div className\"app\">;", code: "TS1003", start: 24),
  Rejection(source: "const a = <span className=\"a\", id=\"b\" />;", code: "TS1003", start: 29),
  Rejection(source: "const a = <div #b />;", code: "TS1003", start: 15),
  Rejection(source: "const a = <div></div><div></div>;", code: "TS2657", start: 10),
  Rejection(source: "const a = <:a />;", code: "TS1109", start: 10),
  Rejection(source: "const a = <.a></.a>;", code: "TS1109", start: 10),
  Rejection(source: "const a = </div>;", code: "TS1109", start: 10),
  Rejection(source: "</>;", code: "TS1128", start: 0),
  Rejection(source: "const a = <X b={...a} />;", code: "TS1109", start: 16),
  Rejection(source: "const a = <div> { </div>\n};\n", code: "TS1109", start: 18),
  Rejection(source: "const b = <div x=\"a;\n", code: "TS1002", start: 21),
  Rejection(source: "const o = { a: 1; };", code: "TS1005", start: 16),
  Rejection(source: "const t = <\\u0061></a>;", code: "TS17021", start: 11),
  Rejection(source: "const t = <\\u{61}></a>;", code: "TS17021", start: 11),
  Rejection(source: "const t = <x.\\u0076ideo />;", code: "TS17021", start: 13),
] {
  let failure = parse_tsx(row.source)
  assert failure.statements.is_empty() and failure.diagnostics.len() == 1, row.source
  assert failure.diagnostics[0].code == row.code and failure.diagnostics[0].span.start == row.start, row.source
}

## A JSX attribute list that meets a token inside JSX children ends the tag there without failing the parent, a spread attribute missing `...` parses its expression and resumes the attribute list, and a closing tag without its name reports TS17002 at the position right after `</`.
type JsxRecoveryRow = {source: Str, code: Str, start: Int}
for row in [
  JsxRecoveryRow(source: "const x = <div><span title={props props.title}>t</span><>{p\n}</></div>;\nexport {};\n", code: "TS2657", start: 10),
  JsxRecoveryRow(source: "function f() { return <div{props.children}</div>; }\nexport {};\n", code: "TS17008", start: 23),
  JsxRecoveryRow(source: "function f() { return <div>{props.children}</\nexport {};\n", code: "TS17002", start: 45),
  JsxRecoveryRow(source: "function f() { return <div><div className=>x</div></div>; }\nexport {};\n", code: "TS1003", start: 41),
] {
  let failure = parse_tsx(row.source)
  assert failure.statements.is_empty() and !failure.diagnostics.is_empty(), row.source
  assert failure.diagnostics[0].code == row.code and failure.diagnostics[0].span.start == row.start, row.source
}

## A JSX element with two attributes of the same name reports TS17001 at the repeated name and the tag still parses; names are case-sensitive and spread attributes do not repeat a name.
type JsxDuplicate = {source: Str, start: Int}
for row in [
  JsxDuplicate("const a = <div id id=\"x\" />;\n", 18),
  JsxDuplicate("const a = <div id=\"x\" id=\"y\" />;\n", 22),
  JsxDuplicate("const a = <div a:b=\"1\" a:b=\"2\" />;\n", 23),
  JsxDuplicate("const a = <div id=\"1\" id=\"2\" id=\"3\" />;\n", 22),
  JsxDuplicate("const a = <div title title=\"c\"><span /></div>;\n", 21),
] {
  let repeated = parser.parse(model.Source(id: model.FileId(0), name: "forms.tsx", text: row.source), checking: true)
  assert repeated.statements.len() == 1 and repeated.diagnostics.is_empty() and repeated.checks.len() == 1, row.source
  assert repeated.checks[0].code == "TS17001" and repeated.checks[0].span.start == row.start, row.source
  assert repeated.checks[0].message == "JSX elements cannot have multiple attributes with the same name.", row.source
}
for source in [
  "const a = <div id=\"x\" />;\n",
  "const a = <div ID=\"1\" id=\"2\" />;\n",
  "const a = <div {...p} id=\"x\" />;\n",
] {
  let single = parser.parse(model.Source(id: model.FileId(0), name: "forms.tsx", text: source), checking: true)
  assert single.statements.len() == 1 and single.diagnostics.is_empty() and single.checks.is_empty(), source
}

## A tag opener in attribute position reports TS1003 there and leaves the tag opener for the enclosing parse: in expression context the next tag reports TS2657 at the element start, as tsc reports them.
type JsxRecovery = {source: Str, codes: List[Str], starts: List[Int]}
for row in [
  JsxRecovery(source: "const a = <X a=<b/><c/> />;\n", codes: ["TS2657", "TS1003"], starts: [10, 19]),
  JsxRecovery(source: "const a = <div attr=<span /><span /> />;\n", codes: ["TS2657", "TS1003"], starts: [10, 28]),
] {
  let failure = parse_tsx(row.source)
  assert failure.statements.is_empty() and failure.diagnostics.len() == row.codes.len(), row.source
  for index in range(row.codes.len()) {
    assert failure.diagnostics[index].code == row.codes[index] and failure.diagnostics[index].span.start == row.starts[index], row.source
  }
}

## A numeric JSX tag name reports TS1003 and recovers as a self-closing missing name, and JSX text keeps scanning past `>` and `}` as tsc recovers.
let numeric_jsx = parse_tsx("const a = + <number> x;\nconst b = + <> x;\nconst c = + <1234> x;\n")
assert numeric_jsx.statements.is_empty() and numeric_jsx.diagnostics.len() == 4
assert numeric_jsx.diagnostics[0].code == "TS17008" and numeric_jsx.diagnostics[0].span.start == 13
assert numeric_jsx.diagnostics[1].code == "TS17014" and numeric_jsx.diagnostics[1].span.start == 36
assert numeric_jsx.diagnostics[2].code == "TS1003" and numeric_jsx.diagnostics[2].span.start == 55
assert numeric_jsx.diagnostics[3].code == "TS1382" and numeric_jsx.diagnostics[3].span.start == 59

## A `let` declaration immediately followed by `in` in a for head is an empty declaration list, as tsc reports TS1123.
let for_let_in = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: "for (let in o) {}\nexport {};\n"), checking: true)
assert for_let_in.diagnostics.is_empty() and for_let_in.checks.len() == 1 and for_let_in.checks[0].code == "TS1123", "for (let in o)"
if let Ok(output) = printer.emit(for_let_in, false) { assert output.code == "for (let  in o) { }\nexport {};" } else { assert false }

## A merge conflict marker in JSX children reports TS1005 at the children start or the end of the last element or expression child, and TS1185 at the marker.
type ConflictJsx = {source: Str, missing: Int, marker: Int}
for row in [
  ConflictJsx(source: "const x = <div>\n<<<<<<< HEAD", missing: 15, marker: 16),
  ConflictJsx(source: "const x = <div><a/>\n<<<<<<< HEAD\n</div>;\n", missing: 19, marker: 20),
  ConflictJsx(source: "const x = <div>{foo}\n<<<<<<< HEAD\n</div>;\n", missing: 20, marker: 21),
  ConflictJsx(source: "const x = <div>\n<span/>\ntext\n<<<<<<< HEAD\n</div>;\n", missing: 23, marker: 29),
  ConflictJsx(source: "const x = <div>text\n<<<<<<< HEAD\n</div>;\n", missing: 15, marker: 20),
] {
  let conflict_jsx = parse_tsx(row.source)
  assert conflict_jsx.statements.is_empty() and conflict_jsx.diagnostics.len() == 2, row.source
  assert conflict_jsx.diagnostics[0].code == "TS1005" and conflict_jsx.diagnostics[0].span.start == row.missing, row.source
  assert conflict_jsx.diagnostics[1].code == "TS1185" and conflict_jsx.diagnostics[1].span.start == row.marker, row.source
}
## Other conflict-marker shaped lines are plain JSX text, as in tsc.
let conflict_equals_text = parse_tsx("const x = <div>\n======= HEAD\n</div>;")
assert conflict_equals_text.diagnostics.is_empty()
if let Ok(output) = printer.emit(conflict_equals_text, false) { assert output.code == "\"use strict\";\nconst x = <div>\n======= HEAD\n</div>;" } else { assert false }
let conflict_base_text = parse_tsx("const x = <div>\n||||||| base\n</div>;")
assert conflict_base_text.diagnostics.is_empty()

## A merge conflict marker in a JSX expression or attribute value reports TS1185 at the marker and parsing continues on the next line.
let conflict_attr = parse_tsx("const x = <div a={1 +\n<<<<<<< HEAD\n} />;\n")
assert conflict_attr.statements.is_empty() and conflict_attr.diagnostics.len() == 1
assert conflict_attr.diagnostics[0].code == "TS1185" and conflict_attr.diagnostics[0].span.start == 22
let conflict_child = parse_tsx("const x = <div>{1 +\n<<<<<<< HEAD\n}</div>;\n")
assert conflict_child.statements.is_empty() and conflict_child.diagnostics.len() == 1
assert conflict_child.diagnostics[0].code == "TS1185" and conflict_child.diagnostics[0].span.start == 20
let mid_text_marker = parse_tsx("const x = <div>abc <<<<<<< HEAD</div>;\n")
assert mid_text_marker.statements.is_empty()
assert mid_text_marker.diagnostics[0].code == "TS1003" and mid_text_marker.diagnostics[0].span.start == 20
let conflict_eof_operand = parse("const x = <div>\n<<<<<<< HEAD\n")
assert conflict_eof_operand.statements.is_empty() and conflict_eof_operand.diagnostics.len() == 2
assert conflict_eof_operand.diagnostics[0].code == "TS1109" and conflict_eof_operand.diagnostics[0].span.start == 15
assert conflict_eof_operand.diagnostics[1].code == "TS1185" and conflict_eof_operand.diagnostics[1].span.start == 16

## A merge conflict marker inside a JSX expression is only recognized at the start of a line, and a base or theirs marker at a line start reports TS1185 like tsc.
let midline_child = parse_tsx("const x = <div>{<<<<<<< HEAD\n}</div>;\n")
assert midline_child.statements.is_empty() and midline_child.diagnostics[0].code == "TS1109" and midline_child.diagnostics[0].span == model.Span(start: 16, end: 17)
let midline_attr = parse_tsx("const x = <div a={<<<<<<< HEAD\n} />;\n")
assert midline_attr.statements.is_empty() and midline_attr.diagnostics.len() == 1
assert midline_attr.diagnostics[0].code == "TS1109" and midline_attr.diagnostics[0].span == model.Span(start: 18, end: 19)
let equals_operand_child = parse_tsx("const x = <div>{1 +\n=======\n2}</div>;\n")
assert equals_operand_child.statements.is_empty() and equals_operand_child.diagnostics.len() == 3
assert equals_operand_child.diagnostics[0].code == "TS1109" and equals_operand_child.diagnostics[0].span == model.Span(start: 19, end: 19)
assert equals_operand_child.diagnostics[1].code == "TS1185" and equals_operand_child.diagnostics[1].span == model.Span(start: 20, end: 27)
assert equals_operand_child.diagnostics[2].code == "TS1381" and equals_operand_child.diagnostics[2].span == model.Span(start: 29, end: 30)
let equals_operand_attr = parse_tsx("const x = <div a={1 +\n=======\n2} />;\n")
assert equals_operand_attr.statements.is_empty() and equals_operand_attr.diagnostics.len() == 2
assert equals_operand_attr.diagnostics[0].code == "TS1109" and equals_operand_attr.diagnostics[0].span == model.Span(start: 21, end: 21)
assert equals_operand_attr.diagnostics[1].code == "TS1185" and equals_operand_attr.diagnostics[1].span == model.Span(start: 22, end: 29)
## A conflict marker in a required operand position that ends the file reports TS1109 at the previous token's end before TS1185, as tsc reports the missing operand.
let conflict_assign_marker = parse("x =\n<<<<<<< HEAD\n")
assert conflict_assign_marker.statements.is_empty() and conflict_assign_marker.diagnostics.len() == 2
assert conflict_assign_marker.diagnostics[0].code == "TS1109" and conflict_assign_marker.diagnostics[0].span.start == 3
assert conflict_assign_marker.diagnostics[1].code == "TS1185" and conflict_assign_marker.diagnostics[1].span.start == 4
let conflict_let_marker = parse("let x =\n<<<<<<< HEAD\n")
assert conflict_let_marker.diagnostics.len() == 2
assert conflict_let_marker.diagnostics[0].code == "TS1109" and conflict_let_marker.diagnostics[0].span.start == 7
assert conflict_let_marker.diagnostics[1].code == "TS1185" and conflict_let_marker.diagnostics[1].span.start == 8
## tsc reports TS1109@1:22, TS1185@2:1 and TS1005@2:13; the first two diagnostics match here.
let conflict_attr_eof = parse_tsx("const x = <div a={1 +\n<<<<<<< HEAD")
assert conflict_attr_eof.diagnostics.len() == 2
assert conflict_attr_eof.diagnostics[0].code == "TS1109" and conflict_attr_eof.diagnostics[0].span.start == 21
assert conflict_attr_eof.diagnostics[1].code == "TS1185" and conflict_attr_eof.diagnostics[1].span.start == 22

## A conflict marker line between an operator and its operand is skipped as trivia: the expression continues on the next line and the marker is a check.
type MarkerCheck = {name: Str, source: Str, marker: Int, code: Str}
for row in [
  MarkerCheck(name: "forms.ts", source: "x =\n<<<<<<< HEAD\n2\n", marker: 4, code: "\"use strict\";\nx = 2;"),
  MarkerCheck(name: "forms.ts", source: "const y = 1 +\n<<<<<<< HEAD\n+ 2;\n", marker: 14, code: "\"use strict\";\nconst y = 1 + +2;"),
  MarkerCheck(name: "forms.tsx", source: "const x = <div>{1 +\n<<<<<<< HEAD\n+ 2}</div>;\n", marker: 20, code: "\"use strict\";\nconst x = <div>{1 + +2}</div>;"),
  MarkerCheck(name: "forms.tsx", source: "const x = <div a={1 +\n<<<<<<< HEAD\n+ 2} />;\n", marker: 22, code: "\"use strict\";\nconst x = <div a={1 + +2}/>;"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: row.name, text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == "TS1185" and parsed.checks[0].span.start == row.marker, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A `}` where a JSX attribute value belongs reports TS1145 at the brace; inside a declaration, block or JSX children the tag is abandoned at the brace, while at the top level of an expression statement the attribute list continues past it.
let brace_value_const = parse_tsx("const x = <a b=} c=\"d\" />;\n")
assert brace_value_const.statements.is_empty() and brace_value_const.diagnostics.len() == 1
assert brace_value_const.diagnostics[0].code == "TS1145" and brace_value_const.diagnostics[0].span.start == 15
let brace_value_top = parse_tsx("<a b=}>;\n\n")
assert brace_value_top.statements.is_empty() and brace_value_top.diagnostics.len() == 2
assert brace_value_top.diagnostics[0].code == "TS17008" and brace_value_top.diagnostics[0].span.start == 1
assert brace_value_top.diagnostics[1].code == "TS1145" and brace_value_top.diagnostics[1].span.start == 5
let brace_value_child = parse_tsx("const x = <div><a b=} c=\"d\" /></div>;\n")
assert brace_value_child.statements.is_empty() and brace_value_child.diagnostics.len() == 2
assert brace_value_child.diagnostics[0].code == "TS1145" and brace_value_child.diagnostics[0].span.start == 20
assert brace_value_child.diagnostics[1].code == "TS1382" and brace_value_child.diagnostics[1].span.start == 29
let brace_value_block = parse_tsx("function f() { const x = <a b=} c=\"d\" />; }\n")
assert brace_value_block.statements.is_empty() and brace_value_block.diagnostics.len() == 1
assert brace_value_block.diagnostics[0].code == "TS1145" and brace_value_block.diagnostics[0].span.start == 30

## A JSX expression container whose expression is not followed by `}` reports TS1005 at that token and the children keep scanning from it, as tsc recovers.
let unclosed_container = parse_tsx("x = <any> { test: 1 };\n")
assert unclosed_container.statements.is_empty() and unclosed_container.diagnostics.len() == 3
assert unclosed_container.diagnostics[0].code == "TS17008" and unclosed_container.diagnostics[0].span.start == 5
assert unclosed_container.diagnostics[1].code == "TS1005" and unclosed_container.diagnostics[1].span.start == 16
assert unclosed_container.diagnostics[2].code == "TS1381" and unclosed_container.diagnostics[2].span.start == 20

## A closing tag or fragment ended by `>` in name position reports TS1003 at that `>`, as tsc does for `</>` with extra text or text after a fragment.
let closing_fragment_text = parse_tsx("const x = <Card title=\"c\"><span>child</>span</Card>;\nexport {};\n")
assert closing_fragment_text.statements.is_empty() and closing_fragment_text.diagnostics.len() == 1
assert closing_fragment_text.diagnostics[0].code == "TS1003" and closing_fragment_text.diagnostics[0].span == model.Span(start: 39, end: 40)
let closing_empty_name = parse_tsx("const x = <div></>;\nexport {};\n")
assert closing_empty_name.statements.is_empty() and closing_empty_name.diagnostics.len() == 1
assert closing_empty_name.diagnostics[0].code == "TS1003" and closing_empty_name.diagnostics[0].span == model.Span(start: 17, end: 18)

## An unclosed parenthesis in a tsx expression reports TS1005 at the token where the close belongs, and a doubled equals in a JSX attribute reports TS1003 at the first equals, as tsc reports them.
let tsx_paren_attribute = parse_tsx("const x = <div a={(a => b} />;\nexport {};\n")
assert tsx_paren_attribute.statements.is_empty() and tsx_paren_attribute.diagnostics.len() == 1
assert tsx_paren_attribute.diagnostics[0].code == "TS1005" and tsx_paren_attribute.diagnostics[0].span == model.Span(start: 25, end: 26)
let jsx_double_equals = parse_tsx("const x = <div id==x />;\nexport {};\n")
assert jsx_double_equals.statements.is_empty() and jsx_double_equals.diagnostics.len() == 1
assert jsx_double_equals.diagnostics[0].code == "TS1003" and jsx_double_equals.diagnostics[0].span == model.Span(start: 17, end: 18)

## A JSX spread attribute whose object literal expression has a syntax error keeps that error at its token, as tsc reports it.
let spread_missing_comma = parse_tsx("const x = <div {...{ id \"spread\" }} />;\nexport {};\n")
assert spread_missing_comma.statements.is_empty() and spread_missing_comma.diagnostics.len() == 1
assert spread_missing_comma.diagnostics[0].code == "TS1005" and spread_missing_comma.diagnostics[0].message == "',' expected."
assert spread_missing_comma.diagnostics[0].span == model.Span(start: 24, end: 32)
let spread_missing_colon = parse_tsx("const x = <div {...{ \"s\" }} />;\nexport {};\n")
assert spread_missing_colon.statements.is_empty() and spread_missing_colon.diagnostics.len() == 1
assert spread_missing_colon.diagnostics[0].code == "TS1005" and spread_missing_colon.diagnostics[0].message == "':' expected."
assert spread_missing_colon.diagnostics[0].span.start == 25
let spread_valid = parse_tsx("const x = <div {...{ id: 1 }} a=\"b\" />;\nexport {};\n")
assert spread_valid.diagnostics.is_empty() and spread_valid.statements.len() == 2

## A JSX tag whose nested tag ends without `>` or starts with a non-identifier token reports that error at the token, and the enclosing element's missing closing tag reports TS17008 first, as tsc reports them.
let slash_tag_text = parse_tsx("const x = <div id=\"inner\" className=\"nested\"><span title=\"t\"><text/span></div>;\n")
assert slash_tag_text.statements.is_empty() and slash_tag_text.diagnostics.len() == 3
assert slash_tag_text.diagnostics[0].code == "TS17008" and slash_tag_text.diagnostics[0].span == model.Span(start: 46, end: 47)
assert slash_tag_text.diagnostics[1].code == "TS1005" and slash_tag_text.diagnostics[1].span == model.Span(start: 67, end: 71)
assert slash_tag_text.diagnostics[2].code == "TS1382" and slash_tag_text.diagnostics[2].span == model.Span(start: 71, end: 72)
let star_tag_text = parse_tsx("const x = <div id=\"inner\" className=\"nested\"><span title=\"t\">text<*span></div>;\n")
assert star_tag_text.statements.is_empty() and star_tag_text.diagnostics.len() == 3
assert star_tag_text.diagnostics[0].code == "TS17008" and star_tag_text.diagnostics[0].span == model.Span(start: 46, end: 47)
assert star_tag_text.diagnostics[1].code == "TS1003" and star_tag_text.diagnostics[1].span == model.Span(start: 66, end: 67)
assert star_tag_text.diagnostics[2].code == "TS1382" and star_tag_text.diagnostics[2].span == model.Span(start: 71, end: 72)

## A `<` where a JSX element or attribute name belongs reports TS1003 at that token and recovers as a self-closing missing name, as tsc recovers.
let unclosed_angle = parse_tsx("var donkey = <div>\n    <\n</div>;\n")
assert unclosed_angle.statements.is_empty() and unclosed_angle.diagnostics.len() == 1
assert unclosed_angle.diagnostics[0].code == "TS1003" and unclosed_angle.diagnostics[0].span.start == 25
let unclosed_tag_attrs = parse_tsx("var donkey = <div>\n    <diddy\n</div>;\n")
assert unclosed_tag_attrs.statements.is_empty() and unclosed_tag_attrs.diagnostics.len() == 1
assert unclosed_tag_attrs.diagnostics[0].code == "TS1003" and unclosed_tag_attrs.diagnostics[0].span.start == 30
let unclosed_nested_angle = parse_tsx("var donkey = <div>\n    <\n    <diddy/>\n</div>;\n")
assert unclosed_nested_angle.statements.is_empty() and unclosed_nested_angle.diagnostics.len() == 1
assert unclosed_nested_angle.diagnostics[0].code == "TS1003" and unclosed_nested_angle.diagnostics[0].span.start == 29

## Resolution-mode attributes are accepted only with valid values on type-only imports and exports.
for source in [
  "import type { A } from \"pkg\" with { \"resolution-mode\": \"require\" };\nexport {};\n",
  "import type { A } from \"pkg\" with { \"resolution-mode\": \"import\" };\nexport {};\n",
  "export type { A } from \"pkg\" with { \"resolution-mode\": \"require\" };\n",
  "import { A } from \"pkg\" with { \"resolution-mode\": \"foobar\" };\nexport {};\n",
  "import { A } from \"pkg\" with { type: \"json\" };\nexport {};\n",
] {
  let parsed = parse(source)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), source
}

## Declaration files with CommonJS export or require assignments parse in `.d.cts`.
for row in [
  "declare function foo(): void;\nexport = foo;\n",
  "import foo = require(\"./other.cjs\");\nexport = foo;\n",
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.d.cts", text: row))
  assert parsed.diagnostics.is_empty(), row
}

## Ambient declaration files accept the export-default forms tsc allows.
for row in [
  "export default class X { private x: number; }\n",
  "export default function styled(tag: string): (o: object) => any;\n",
  "export default 2 + 2;\n",
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.d.ts", text: row))
  assert parsed.diagnostics.is_empty(), row
}

## A class decorator whose expression is a class, a zero-argument call to a declared function returning a function type, or an arrow or function with too few or too many required parameters defers TS1238 at the position tsc reports.
type DecoratorCheck = {source: Str, code: Str, start: Int}
for row in [
  DecoratorCheck(source: "class CtorDtor {}\n@CtorDtor\nclass C {}\n", code: "TS1238", start: 19),
  DecoratorCheck(source: "class CtorDtor {}\n@(CtorDtor)\nclass C {}\n", code: "TS1238", start: 19),
  DecoratorCheck(source: "declare function dec(): (target: Function, paramIndex: number) => void;\n@dec()\nclass C {}\n", code: "TS1238", start: 73),
  DecoratorCheck(source: "@(() => {})\nclass C {}\n", code: "TS1238", start: 1),
  DecoratorCheck(source: "@((a: any, b: any, c: any) => {})\nclass C {}\n", code: "TS1238", start: 0),
  DecoratorCheck(source: "@((a: any, b: any, c: any, ...d: any[]) => {})\nclass C {}\n", code: "TS1238", start: 0),
  DecoratorCheck(source: "function dec(a, b, c) {}\n@dec\nclass C {}\n", code: "TS1238", start: 25),
  DecoratorCheck(source: "function f() {\n  @dec()\n  class C {}\n}\ndeclare function dec(): (target: Function, paramIndex: number) => void;\n", code: "TS1238", start: 18),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == row.code and parsed.checks[0].span.start == row.start, row.source
}
for source in [
  "declare function dec(): <T>(target: T) => T;\n@dec()\nclass C {}\n",
  "@((a: any) => {})\nclass C {}\n",
  "@((a: any, b: any) => {})\nclass C {}\n",
  "@((a: any, b: any, ...c: any[]) => {})\nclass C {}\n",
  "declare function dec(): Function;\n@dec()\nclass C {}\n",
  "function dec(a, b) {}\n@dec\nclass C {}\n",
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), source
}

## A class decorator whose declared function parameter is a same-file interface that the decorated class statics do not satisfy defers TS1238 at the decorator expression.
for row in [
  DecoratorCheck(source: "interface I<T> { prototype: T, m: () => T }\nfunction dec<T>(c: I<T>) { }\n@dec\nclass C { static m() {} }\n", code: "TS1238", start: 74),
  DecoratorCheck(source: "interface I<T> { prototype: T, m: () => T }\nfunction dec(c: I<number>) { }\n@dec\nclass C {}\n", code: "TS1238", start: 76),
  DecoratorCheck(source: "interface I<T> { prototype: T, m: () => T }\nfunction dec<T>(c: I<T>) { }\n@dec\nclass C { _brand: any; m() {} }\n", code: "TS1238", start: 74),
  DecoratorCheck(source: "interface I<T> { prototype: T, m: () => T }\nfunction dec<T>(c: I<T>) { }\n@dec\nclass C { static m(): void {} }\n", code: "TS1238", start: 74),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == row.code and parsed.checks[0].span.start == row.start, row.source
}
for source in [
  "interface I<T> { prototype: T, m: () => T }\nfunction dec<T>(c: I<T>) { }\n@dec\nclass C { static m() { return new C(); } }\n",
  "interface I<T> { prototype: T, m: () => T }\nfunction dec<T>(c: I<T>) { }\n@dec\nclass C { static m(): C { return new C(); } }\n",
  "interface I<T> { prototype: T }\nfunction dec<T>(c: I<T>) { }\n@dec\nclass C {}\n",
  "interface I<T> { prototype: T, m: () => T }\nfunction other<T>(c: I<T>) { }\n@dec\nclass C { static m() {} }\n",
  "interface I<T> { prototype: T, m?: () => T }\nfunction dec<T>(c: I<T>) { }\n@dec\nclass C {}\n",
  "interface I<T> { prototype: T, m: () => T }\nfunction dec<T>(c: I<T>) { }\n@dec\nclass C { static m(): any { return null; } }\n",
  "interface I<T> { prototype: T, m: () => T, other: T }\nfunction dec<T>(c: I<T>) { }\n@dec\nclass C { static m(): C { return new C(); } static other: C; }\n",
  "interface I<T> { prototype: T, m: () => T }\nfunction dec<T>(c: I<T>) { }\n@dec\nclass C { static get m(): () => C { return () => new C(); } }\n",
  "class D {}\ninterface I<T> { prototype: T, m: () => T }\nfunction dec(c: I<D>) { }\n@dec\nclass C { static m(): C { return new C(); } }\n",
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), source
}

## A member decorator whose declared return type is a non-void named type defers TS1270 at the decorator expression.
for row in [
  DecoratorCheck(source: "declare function dec(target: any, propertyKey: string, descriptor: PropertyDescriptor): PropertyDescriptor;\nclass C {\n  @dec get accessor() { return 1; }\n}\n", code: "TS1270", start: 121),
  DecoratorCheck(source: "declare function dec<T>(target: any, propertyKey: string, descriptor: TypedPropertyDescriptor<T>): TypedPropertyDescriptor<T>;\nclass C {\n  @dec method() {}\n}\n", code: "TS1270", start: 140),
  DecoratorCheck(source: "declare const decorator: MethodDecorator;\nclass C {\n  @decorator method() {}\n}\n", code: "TS1270", start: 55),
  DecoratorCheck(source: "declare function dec(): <T>(target: any, propertyKey: string, descriptor: TypedPropertyDescriptor<T>) => TypedPropertyDescriptor<T>;\nclass C {\n  @dec() [\"method\"]() {}\n}\n", code: "TS1270", start: 146),
  DecoratorCheck(source: "function annotation1(): MethodDecorator { return (target: any): void => {}; }\nclass C {\n  @annotation1() foo() {}\n}\n", code: "TS1270", start: 91),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == row.code and parsed.checks[0].span.start == row.start, row.source
}
for source in [
  "declare function deco(...args: [any, any, any]): any;\nclass G {\n  @deco greet() {}\n}\n",
  "declare function dec(target: any, propertyKey: string): void;\nclass C {\n  @dec method() {}\n}\n",
  "declare var dec: (target: any, key: PropertyKey, desc: PropertyDescriptor) => void;\nclass C {\n  @dec accessor a: any;\n}\n",
  "declare const d: ClassDecorator;\nclass C {\n  @d method() {}\n}\n",
  "declare const d: PropertyDecorator;\nclass C {\n  @d method() {}\n}\n",
  "declare function dec<T>(target: any, propertyKey: string, descriptor: TypedPropertyDescriptor<T>): TypedPropertyDescriptor<T>;\nclass C {\n  method() {}\n}\n",
  "declare const d: any;\nclass C {\n  @d method() {}\n}\n",
  "type Dec = (target: any, key: string, desc: any) => void;\ndeclare const d: Dec;\nclass C { @d method() {} }\n",
  "declare const dec: number;\nclass C { @dec method() {} }\n",
  "class D {}\ndeclare const dec: D;\nclass C { @dec method() {} }\n",
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), source
}

## A bare reference to a zero-parameter function defers TS1329 at the '@'; calls and other arities stay quiet.
for row in [
  Form(source: "declare function dec(): any;\nclass C {\n  @dec prop;\n}\n", code: "@"),
  Form(source: "declare function dec(): any;\nclass C {\n  @dec [\"method\"]() {}\n}\n", code: "@"),
  Form(source: "declare function noArgs(): any;\n@noArgs\nclass A {}\n", code: "@"),
] {
  let source = row.source
  let index = source.find("@") ?? 0
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1329", source
  assert parsed.checks[0].span.start == index, source
}

for source in [
  "declare function dec(): any;\nclass C {\n  @dec() prop;\n}\n",
  "declare function dec(x: any): any;\nclass C {\n  @dec prop;\n}\n",
  "declare function dec(...x: any[]): any;\nclass C {\n  @dec prop;\n}\n",
  "class C {\n  @dec prop;\n}\n",
  "class C {\n  @dec prop;\n}\ndeclare function dec(): any;\n",
  "declare function Input(bindingPropertyName?: string): any;\nclass C {\n  @Input foo: string;\n}\n",
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), source
}

## Parameter names eval and arguments in loose signatures report the strict-mode diagnostic, while ambient declarations and declaration files stay quiet.
for row in [
  Form(source: "var v: (arguments: number) => void;\n", code: "TS1100"),
  Form(source: "var v: (i: number, ...arguments: any[]) => void;\n", code: "TS1100"),
  Form(source: "interface A { (arguments: number): void }\n", code: "TS1100"),
  Form(source: "type T = { m(eval: number): void };\n", code: "TS1100"),
  Form(source: "type F = (eval: number) => void;\n", code: "TS1100"),
  Form(source: "interface I { [arguments: string]: any; }\n", code: "TS1100"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.code, row.source
  let name = if "eval" in row.source { "eval" } else { "arguments" }
  assert row.source.find(name) == parsed.checks[0].span.start, row.source
  assert parsed.checks[0].span.end - parsed.checks[0].span.start == name.byte_len(), row.source
}
for row in [
  Form(source: "class C { p: (arguments: number) => void; }\n", code: "TS1210"),
  Form(source: "export type T = (arguments: number) => void;\n", code: "TS1215"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.code, row.source
}
for row in [
  Form(source: "declare function f(arguments: number): void;\n", code: "forms.ts"),
  Form(source: "declare class C { p: (arguments: number) => void; }\n", code: "forms.ts"),
  Form(source: "declare interface I { (arguments: number): void; }\n", code: "forms.ts"),
  Form(source: "declare type T = (arguments: number) => void;\n", code: "forms.ts"),
  Form(source: "declare namespace N { function f(arguments: number): void; }\n", code: "forms.ts"),
  Form(source: "export type T = (arguments: number) => void;\n", code: "forms.d.ts"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: row.code, text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), row.source
}

## Modifier and static-block using forms keep tsc's printed form while the checker reports the modifier.
for row in [
  Form(source: "export await using q4 = f();\n", code: "export await using q4 = f();"),
  Form(source: "class A { static { await using x = f(); } }\nexport {};\n", code: "class A { static { await using x = f(); } }\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A source-phase import may bind `type`, and an invalid import meta property reports its checker code at the property name.
for row in [
  Form(source: "import source type from \"./f.wasm\";\nconst a: AbstractModuleSource = type;\n", code: "import source type from \"./f.wasm\";\nconst a = type;"),
  Form(source: "import.metal;\nexport {};\n", code: "import.metal;\nexport {};"),
  Form(source: "import.a(\"./a.js\");\nexport {};\n", code: "import.a(\"./a.js\");\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

for row in [
  Form(source: "import.metal;\nexport {};\n", code: "TS17012"),
  Form(source: "import.a(\"./a.js\");\nexport {};\n", code: "TS18061"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.checks.len() == 1 and parsed.checks[0].code == row.code and parsed.checks[0].span.start == 7, row.source
}

## A line break after `type` or `interface` keeps the word as an identifier, not a declaration.
for row in [
  Form(source: "var type;\nvar Foo;\ntype\nFoo = type;\nexport {};\n", code: "var type;\nvar Foo;\ntype;\nFoo = type;\nexport {};"),
  Form(source: "var interface: number;\ninterface\nI\n{ }\nexport {};\n", code: "var interface;\ninterface;\nI;\n{ }\nexport {};"),
  Form(source: "var interface: number = 123;\ninterface\nI\n{ }\nexport {};\n", code: "var interface = 123;\ninterface;\nI;\n{ }\nexport {};"),
  Form(source: "function f() { type\nAlias = T }\nexport {};\n", code: "function f() { type; Alias = T; }\nexport {};"),
  Form(source: "namespace container { type\nFoo = container; }\nexport {};\n", code: "var container;\n(function (container) { type; Foo = container; })(container || (container = {}));\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}
for row in [
  Form(source: "var interface: number;\ninterface\nI\n{ }\n", code: "TS1212"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.code, row.source
  assert parsed.checks[0].span == model.Span(start: 4, end: 13), row.source
}

## A quoted module name outside an ambient context reports TS1035 at the quoted name and erases the block.
for row in [
  Form(source: "module 'M' {}\n", code: "TS1035"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.code, row.source
  assert parsed.checks[0].span == model.Span(start: 7, end: 10), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == "\"use strict\";", row.source } else { assert false, row.source }
}

## A line break after `throw` reports TS1142 at the line break and prints an empty expression.
for row in [
  Form(source: "throw\na;\nexport {};\n", code: "throw ;\na;\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1142", row.source
  assert parsed.checks[0].span == model.Span(start: 5, end: 5), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## An object binding rest element with a property name keeps the name in the output and reports TS2566 at the bound name.
type RenamedRest = {source: Str, code: Str, start: Int}
for row in [
  RenamedRest(source: "const { ...a: b } = {};\nexport {};\n", code: "const { ...a: b } = {};\nexport {};", start: 14),
  RenamedRest(source: "function e(...{ 0: a = 1, ...rest: rest }) { }\nexport {};\n", code: "function e(...{ 0: a = 1, ...rest: rest }) { }\nexport {};", start: 35),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS2566", row.source
  assert parsed.checks[0].span.start == row.start, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## Contextual declaration keywords followed by a line break start expression statements instead of declarations.
for row in [
  Form(source: "abstract\nclass A { }\nexport {};\n", code: "abstract;\nclass A { }\nexport {};"),
  Form(source: "var type;\nvar string;\nvar Foo;\ntype\nFoo = string;\n", code: "\"use strict\";\nvar type;\nvar string;\nvar Foo;\ntype;\nFoo = string;"),
  Form(source: "let module = 10;\nmodule in {}\n", code: "\"use strict\";\nlet module = 10;\nmodule in {};"),
  Form(source: "function f() { type\nAlias = T }\nexport {};\n", code: "function f() { type; Alias = T; }\nexport {};"),
  Form(source: "abstract interface I {}\nexport {};\n", code: "export {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

for row in [
  Form(source: "var interface: number, I: string;\ninterface\nI\n{}\n", code: "TS1212"),
  Form(source: "abstract interface I {}\nexport {};\n", code: "TS1242"),
  Form(source: "abstract\nclass NonAbstractClass {\n  abstract s();\n}\n", code: "TS1244"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.code, row.source
}

## Destructuring assignment targets whose elements are not plain references print as written.
for row in [
  Form(source: "[a, 1] = o;\nexport {};\n", code: "[a, 1] = o;\nexport {};"),
  Form(source: "[f()] = o;\nexport {};\n", code: "[f()] = o;\nexport {};"),
  Form(source: "[a + b] = o;\nexport {};\n", code: "[a + b] = o;\nexport {};"),
  Form(source: "({ a: 1 } = o);\nexport {};\n", code: "({ a: 1 } = o);\nexport {};"),
  Form(source: "[a?.x] = o;\nexport {};\n", code: "[a?.x] = o;\nexport {};"),
  Form(source: "[a, ...b, c] = o;\nexport {};\n", code: "[a, ...b, c] = o;\nexport {};"),
  Form(source: "({ ...a, b } = o);\nexport {};\n", code: "({ ...a, b } = o);\nexport {};"),
  Form(source: "[...a,] = o;\nexport {};\n", code: "[...a,] = o;\nexport {};"),
  Form(source: "[this] = o;\nexport {};\n", code: "[this] = o;\nexport {};"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## Dynamic import accepts any argument list and type arguments while the checker reports TS1325, TS1450 or TS1326.
for row in [
  Form(source: "import(\"./0\");\nimport(\"./0\", {}, {});\nimport(...a);\nexport {};\n", code: "import(\"./0\");\nimport(\"./0\", {}, {});\nimport(...a);\nexport {};"),
  Form(source: "import<Promise<any>>(\"./0\");\nexport {};\n", code: "import(\"./0\");\nexport {};"),
  Form(source: "import<T>\nconst a = import<string, number>\nexport {};\n", code: "import;\nconst a = import;\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

type DynamicImportCheck = {source: Str, code: Str, start: Int}
for row in [
  DynamicImportCheck(source: "import(...a);\nexport {};\n", code: "TS1325", start: 7),
  DynamicImportCheck(source: "import();\nexport {};\n", code: "TS1450", start: 0),
  DynamicImportCheck(source: "import(\"./0\", {}, {});\nexport {};\n", code: "TS1450", start: 0),
  DynamicImportCheck(source: "import<Promise<any>>(\"./0\");\nexport {};\n", code: "TS1326", start: 0),
  DynamicImportCheck(source: "import<T>\nconst a = import<string, number>\nexport {};\n", code: "TS1326", start: 0),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == row.code and parsed.checks[0].span.start == row.start, row.source
}

## Enum members fold decimal, non-finite and out-of-range numbers as JavaScript doubles.
for row in [
  Form(source: "enum E { A = 1.5 }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = 1.5] = \"A\"; })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { A = 1 / 2 }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = 0.5] = \"A\"; })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { A = 9007199254740993 }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = 9007199254740992] = \"A\"; })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { A = 1e3, B = 0x10 }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = 1000] = \"A\"; E[E[\"B\"] = 16] = \"B\"; })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { A = 0 / 0, B }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = NaN] = \"A\"; E[E[\"B\"] = NaN] = \"B\"; })(E || (E = {}));\nexport {};"),
  Form(source: "enum E { A = 1e999, B = -1e999 }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = Infinity] = \"A\"; E[E[\"B\"] = -Infinity] = \"B\"; })(E || (E = {}));\nexport {};"),
  Form(source: "const enum F { Y = 0.5, Z = 2., N = -1.5 }\nlet y = F.Y.toString();\nlet z = F.Z.toString();\nlet n = F.N.toString();\nexport {};\n", code: "let y = 0.5.toString();\nlet z = 2..toString();\nlet n = (-1.5).toString();\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## Quoted module names, mixed nullish operators, empty loop heads, ambient forms, bodiless object methods and generic-arrow calls print tsc's shape with their grammar errors.
for row in [
  Form(source: "a ?? b || c;\nexport {};\n", code: "a ?? b || c;\nexport {};"),
  Form(source: "declare var [a, b];\n", code: "\"use strict\";"),
  Form(source: "declare const a: number;\nfunction foo<T>(_x: T) {}\nconst b = foo<<T>(x: T) => number>(() => 1);\n", code: "\"use strict\";\nfunction foo(_x) { }\nconst b = foo(() => 1);"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

type RecoveryForm = {source: Str, code: Str, error: Str, start: Int}
for row in [
  RecoveryForm(source: "module \"Foo\" {\n}\n", code: "\"use strict\";", error: "TS1035", start: 7),
  RecoveryForm(source: "for (var in X) {}\nexport {};\n", code: "for (var  in X) { }\nexport {};", error: "TS1123", start: 8),
  RecoveryForm(source: "for (new foo() in b) {}\nexport {};\n", code: "for (new foo() in b) { }\nexport {};", error: "TS2406", start: 5),
  RecoveryForm(source: "declare class C {\n  *g(): any;\n}\n", code: "\"use strict\";", error: "TS1221", start: 20),
  RecoveryForm(source: "global {\n  interface A { x }\n}\n", code: "\"use strict\";", error: "TS2669", start: 0),
  RecoveryForm(source: "var v = { foo(); }\n", code: "\"use strict\";\nvar v = {};", error: "TS1005", start: 15),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == row.error and parsed.checks[0].span.start == row.start, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## Enum member shifts count modulo 32 and wrap to a signed 32-bit word, and numeric separators fold.
for row in [
  Form(source: "enum E { A = 1 << 32, B = 1 << -1, C = -1 >> 1, D = -1 >>> 0, E1 = 1_000, F = 0xFF_FF_FF_FF >> 1, G = 0b101 }\nexport {};\n", code: "var E;\n(function (E) { E[E[\"A\"] = 1] = \"A\"; E[E[\"B\"] = -2147483648] = \"B\"; E[E[\"C\"] = -1] = \"C\"; E[E[\"D\"] = 4294967295] = \"D\"; E[E[\"E1\"] = 1000] = \"E1\"; E[E[\"F\"] = -1] = \"F\"; E[E[\"G\"] = 5] = \"G\"; })(E || (E = {}));\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## Object methods and rest initializers in destructuring assignment targets print as written with TS1136 at the method name and TS1186 at the initializer.
type TargetForm = {source: Str, code: Str, error: Str, start: Int}
for row in [
  TargetForm(source: "({ m() { } } = o);\nexport {};\n", code: "({ m() { } } = o);\nexport {};", error: "TS1136", start: 3),
  TargetForm(source: "[...a = 1] = o;\nexport {};\n", code: "[...a = 1] = o;\nexport {};", error: "TS1186", start: 6),
  TargetForm(source: "({ ...a = 1 } = o);\nexport {};\n", code: "({ ...a = 1 } = o);\nexport {};", error: "TS1186", start: 8),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == row.error and parsed.checks[0].span.start == row.start, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## Folded enum strings decode escapes and escape non-ASCII characters as uppercase \u sequences.
for row in [
  Form(source: "const enum Currency { Euro = \"\\\u{20AC}\" }\nconst currency = Currency.Euro;\nexport {};\n", code: "const currency = \"\\u20AC\";\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## An empty type argument list on a call or construction reports TS1099 and prints the call without type arguments.
for row in [
  ModifierForm(source: "function foo<T>() { }\nfoo<>();\nexport {};\n", printed: "function foo() { }\nfoo();\nexport {};", error: "TS1099"),
  ModifierForm(source: "class foo<T> { }\nnew foo<>();\nexport {};\n", printed: "class foo { }\nnew foo();\nexport {};", error: "TS1099"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A malformed heritage clause reports its diagnostic and still prints the parsed extends bases, with `extends` alone when no base was read.
for row in [
  ModifierForm(source: "class C extends { }\nexport {};\n", printed: "class C extends  { }\nexport {};", error: "TS1097"),
  ModifierForm(source: "class C extends A, { }\nexport {};\n", printed: "class C extends A { }\nexport {};", error: "TS1009"),
  ModifierForm(source: "class C extends implements A { }\nexport {};\n", printed: "class C extends  { }\nexport {};", error: "TS1097"),
  ModifierForm(source: "class C extends A implements { }\nexport {};\n", printed: "class C extends A { }\nexport {};", error: "TS1097"),
  ModifierForm(source: "class C extends A, implements B, { }\nexport {};\n", printed: "class C extends A { }\nexport {};", error: "TS1009"),
  ModifierForm(source: "class C implements { }\nexport {};\n", printed: "class C { }\nexport {};", error: "TS1097"),
  ModifierForm(source: "class C implements A, { }\nexport {};\n", printed: "class C { }\nexport {};", error: "TS1009"),
  ModifierForm(source: "class C extends A implements B, { }\nexport {};\n", printed: "class C extends A { }\nexport {};", error: "TS1009"),
  ModifierForm(source: "class C { foo: number }\nclass D extends C, {\n}\nexport {};\n", printed: "class C { foo; }\nclass D extends C { }\nexport {};", error: "TS1009"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}
## A rest element written before other properties or elements reports TS2462 and prints in its written position.
for row in [
  ModifierForm(source: "var { ...a, x } = o;\nexport {};\n", printed: "var { ...a, x } = o;\nexport {};", error: "TS2462"),
  ModifierForm(source: "var { ...a, x, ...b } = o;\nexport {};\n", printed: "var { ...a, x, ...b } = o;\nexport {};", error: "TS2462"),
  ModifierForm(source: "var [...a, x] = o;\nexport {};\n", printed: "var [...a, x] = o;\nexport {};", error: "TS2462"),
  ModifierForm(source: "function f({ ...a, x }) { }\nexport {};\n", printed: "function f({ ...a, x }) { }\nexport {};", error: "TS2462"),
  ModifierForm(source: "var { ...rest: x } = o;\nexport {};\n", printed: "var { ...rest: x } = o;\nexport {};", error: "TS2566"),
  ModifierForm(source: "const { ...\\u0061: b } = o;\nexport {};\n", printed: "const { ...\\u0061: b } = o;\nexport {};", error: "TS2566"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## An enum member named with a private identifier reports TS18024 at the hash and prints an empty member name.
for row in [
  ModifierForm(source: "enum E { #x }\nexport {};\n", printed: "var E;\n(function (E) { E[E[] = 0] = ; })(E || (E = {}));\nexport {};", error: "TS18024"),
  ModifierForm(source: "enum E { A, #x = 2 }\nexport {};\n", printed: "var E;\n(function (E) { E[E[\"A\"] = 0] = \"A\"; E[E[] = 2] = ; })(E || (E = {}));\nexport {};", error: "TS18024"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## Every private-name enum member reports TS18024 in the check channel, at the hash.
let two_private_enum = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: "enum E { #x, #y }\nexport {};\n"), checking: true)
assert two_private_enum.diagnostics.is_empty() and two_private_enum.checks.len() == 2
assert two_private_enum.checks[0].code == "TS18024" and two_private_enum.checks[0].span.start == 9
assert two_private_enum.checks[1].code == "TS18024" and two_private_enum.checks[1].span.start == 13
let spaced_private_enum = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: "enum E { #x, A, #y }\nexport {};\n"), checking: true)
assert spaced_private_enum.diagnostics.is_empty() and spaced_private_enum.checks.len() == 2
assert spaced_private_enum.checks[0].code == "TS18024" and spaced_private_enum.checks[0].span.start == 9
assert spaced_private_enum.checks[1].code == "TS18024" and spaced_private_enum.checks[1].span.start == 16

## A quoted local export name reports TS1003 while the clause prints as written, or is erased when type-only.
for row in [
  ModifierForm(source: "export { \"invalid 3\" as baz };\n", printed: "export { \"invalid 3\" as baz };", error: "TS1003"),
  ModifierForm(source: "export type { \"invalid 3\" as baz };\n", printed: "export {};", error: "TS1003"),
  ModifierForm(source: "export { type \"invalid 3\" as baz };\n", printed: "export {};", error: "TS1003"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A tagged template after an optional chain reports TS1358 and prints as a plain tagged template.
for row in [
  ModifierForm(source: "declare let a: any;\na?.`b`;\nexport {};\n", printed: "a `b`;\nexport {};", error: "TS1358"),
  ModifierForm(source: "declare let a: any;\na?.`b\u{24}{1}c`;\nexport {};\n", printed: "a `b\u{24}{1}c`;\nexport {};", error: "TS1358"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A private name in a type member reports TS18016 and the member stays erased.
for row in [
  ModifierForm(source: "type A = { #foo: string; };\nexport {};\n", printed: "export {};", error: "TS18016"),
  ModifierForm(source: "interface B { #bar(): string; }\nexport {};\n", printed: "export {};", error: "TS18016"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A unique type that does not name symbol reports TS1005 and the declaration stays erased.
for row in [
  ModifierForm(source: "declare const x: unique number;\nexport {};\n", printed: "export {};", error: "TS1005"),
  ModifierForm(source: "let a: unique number;\n", printed: "\"use strict\";\nlet a;", error: "TS1005"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A stray accessor modifier before a declaration reports TS1275 and keeps its written position.
for row in [
  ModifierForm(source: "accessor class C3 {}\nexport {};\n", printed: "accessor class C3 { }\nexport {};", error: "TS1275"),
  ModifierForm(source: "accessor var V1: any;\nexport {};\n", printed: "accessor var V1;\nexport {};", error: "TS1275"),
  ModifierForm(source: "accessor enum E1 {}\nexport {};\n", printed: "accessor var E1;\n(function (E1) { })(E1 || (E1 = {}));\nexport {};", error: "TS1275"),
  ModifierForm(source: "accessor function F1() {}\nexport {};\n", printed: "accessor function F1() { }\nexport {};", error: "TS1275"),
  ModifierForm(source: "accessor import \"x\";\nexport {};\n", printed: "accessor import \"x\";\nexport {};", error: "TS1275"),
  ModifierForm(source: "accessor export { V1 };\nexport {};\n", printed: "export { V1 };", error: "TS1275"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## `for await` inside a class static block reports TS18038 at `await` and still prints the loop.
for row in [
  ModifierForm(source: "class C { static { for await (const x of xs) { } } }\nexport {};\n", printed: "class C { static { for await (const x of xs) { } } }\nexport {};", error: "TS18038"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A `new` meta-property other than `new.target` reports TS17012 at the property and prints as written.
for row in [
  ModifierForm(source: "function foo() { new.targ; }\nexport {};\n", printed: "function foo() { new.targ; }\nexport {};", error: "TS17012"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A `*` type in an annotation reports TS8020 and erases like any other type.
for row in [
  ModifierForm(source: "class X { a?: *; }\nexport {};\n", printed: "class X { a; }\nexport {};", error: "TS8020"),
  ModifierForm(source: "type A = B.<T>;\nexport {};\n", printed: "export {};", error: "TS8020"),
  ModifierForm(source: "var ara: Array.<number> = [1, 2, 3];\nexport {};\n", printed: "var ara = [1, 2, 3];\nexport {};", error: "TS8020"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A type reference does not take type arguments that begin on a new line; the next line starts an overload signature.
for row in [
  Form(source: "declare const dual: {\n  <A>(x: A): A\n  <B>(y: B): B\n};\nexport {};\n", code: "export {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A const declaration list continues across a newline before its comma.
for row in [
  Form(source: "const a: number = 1\n    , b: number = 2\nexport {};\n", code: "const a = 1, b = 2;\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## An await binding declared directly in a class static block reports TS1359 while the declaration is kept.
for row in [
  ModifierForm(source: "class C { static { let await; } }\nexport {};\n", printed: "class C { static { let await; } }\nexport {};", error: "TS1359"),
  ModifierForm(source: "class C { static { let { await } = {} as any; } }\nexport {};\n", printed: "class C { static { let { await } = {}; } }\nexport {};", error: "TS1359"),
  ModifierForm(source: "class C { static { function await() { }; class await { }; } }\nexport {};\n", printed: "class C { static { function await() { } ; class await { } ; } }\nexport {};", error: "TS1359"),
  ModifierForm(source: "class C { static { (function await() { }); (class await { }); } }\nexport {};\n", printed: "class C { static { (function await() { }); (class await { }); } }\nexport {};", error: "TS1359"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## An optional chain in an implements clause reports TS2500 and the clause is erased.
for row in [
  ModifierForm(source: "class C2 implements A?.B {}\nexport {};\n", printed: "class C2 { }\nexport {};", error: "TS2500"),
  ModifierForm(source: "class C2 implements A.B?.C {}\nexport {};\n", printed: "class C2 { }\nexport {};", error: "TS2500"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## An optional chain in an extends clause prints parenthesized.
for row in [
  Form(source: "class C1 extends A?.B {}\nexport {};\n", code: "class C1 extends (A?.B) { }\nexport {};"),
  Form(source: "class C1 extends (A?.B) {}\nexport {};\n", code: "class C1 extends (A?.B) { }\nexport {};"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A lone surrogate escape in a template stays spelled as written, as tsc prints it.
for row in [
  Form(source: "var x = `\\u{D800}`;\nexport {};\n", code: "var x = `\\u{D800}`;\nexport {};"),
  Form(source: "var x = `\\u{DC00}`;\nexport {};\n", code: "var x = `\\u{DC00}`;\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A trailing comma or an empty type argument list in a JSX tag reports its grammar error and drops the arguments.
type JsxTypeArgument = {source: Str, printed: Str, error: Str}
for row in [
  JsxTypeArgument(source: "const b = <div<number,>></div>;\nexport {};\n", printed: "const b = <div></div>;\nexport {};", error: "TS1009"),
  JsxTypeArgument(source: "const a = <div<>></div>;\nexport {};\n", printed: "const a = <div></div>;\nexport {};", error: "TS1099"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.tsx", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A parenthesized arrow with a return type is parsed in a conditional consequent only when the arrow ends at the colon, as tsc resolves the ambiguity.
for row in [
  Form(source: "a ? (b) : c => (d) : e => f;\nexport {};\n", code: "a ? (b) => (d) : e => f;\nexport {};"),
  Form(source: "a ? (b) => (d) : e => f;\nexport {};\n", code: "a ? (b) => (d) : e => f;\nexport {};"),
  Form(source: "a ? (b) => (c): d => e;\nexport {};\n", code: "a ? (b) => (c) : d => e;\nexport {};"),
  Form(source: "a ? b ? c : (d) : e => f;\nexport {};\n", code: "a ? b ? c : (d) : e => f;\nexport {};"),
  Form(source: "x ? y => ({ y }) : z => ({ z });\nexport {};\n", code: "x ? y => ({ y }) : z => ({ z });\nexport {};"),
  Form(source: "a ? (b) : c;\nexport {};\n", code: "a ? (b) : c;\nexport {};"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A value declaration that collides with an import binding is accepted in either order, and the import is kept only when an exported declaration reads the name through it, as tsc emits it.
type Collision = {source: Str, code: Str}
for row in [
  Collision(source: "import Obj from \"./assignment\";\n\nexport const Obj = void Obj;\n", code: "import Obj from \"./assignment.js\";\nexport const Obj = void Obj;"),
  Collision(source: "import { x } from \"./m\";\n\nexport const x = 1;\nvoid x;\n", code: "import { x } from \"./m.js\";\nexport const x = 1;\nvoid x;"),
  Collision(source: "import { x } from \"./m\";\n\nexport let x = void x;\n", code: "import { x } from \"./m.js\";\nexport let x = void x;"),
  Collision(source: "import Obj from \"./assignment\";\n\nexport const Obj = 1;\n", code: "export const Obj = 1;"),
  Collision(source: "import Obj from \"./assignment\";\n\nexport { Obj };\nconst Obj = 1;\n", code: "export { Obj };\nconst Obj = 1;"),
  Collision(source: "export const Obj = 1;\nimport Obj from \"./assignment\";\nvoid Obj;\n", code: "export const Obj = 1;\nimport Obj from \"./assignment.js\";\nvoid Obj;"),
  Collision(source: "import { x } from \"./m\";\nconst x = 2;\n", code: "const x = 2;\nexport {};"),
  Collision(source: "import { x } from \"./m\";\nlet x = 2;\n", code: "let x = 2;\nexport {};"),
  Collision(source: "import { x } from \"./m\";\nvar x = 2;\n", code: "var x = 2;\nexport {};"),
  Collision(source: "import { x } from \"./m\";\nconst x = void x;\n", code: "const x = void x;\nexport {};"),
  Collision(source: "import { x } from \"./m\";\nlet x = void x;\n", code: "let x = void x;\nexport {};"),
  Collision(source: "import { x } from \"./m\";\nfunction x() {}\n", code: "function x() { }\nexport {};"),
  Collision(source: "import { x } from \"./m\";\nclass x {}\n", code: "class x { }\nexport {};"),
  Collision(source: "import { x } from \"./m\";\nconst x = 2;\nvoid x;\n", code: "const x = 2;\nvoid x;\nexport {};"),
  Collision(source: "const x = 2;\nimport { x } from \"./m\";\nvoid x;\n", code: "const x = 2;\nvoid x;\nexport {};"),
  Collision(source: "const x = 2;\nconst y = x;\nimport { x } from \"./m\";\n", code: "const x = 2;\nconst y = x;\nexport {};"),
  Collision(source: "import { x } from \"./m\";\nexport enum x { A }\n", code: "export var x;\n(function (x) { x[x[\"A\"] = 0] = \"A\"; })(x || (x = {}));"),
  Collision(source: "import { x } from \"./m\";\nimport { x as y } from \"./n\";\nvoid y;\n", code: "import { x as y } from \"./n.js\";\nvoid y;"),
  Collision(source: "import x from \"./m\";\nexport namespace x { export const y = x; }\n", code: "import x from \"./m.js\";\nexport var x;\n(function (x) { x.y = x; })(x || (x = {}));"),
  Collision(source: "import x from \"./m\";\nexport namespace x { export const y = 1; export const z = x.y; }\n", code: "import x from \"./m.js\";\nexport var x;\n(function (x) { x.y = 1; x.z = x.y; })(x || (x = {}));"),
  Collision(source: "import x from \"./m\";\nexport namespace x { export class C { m() { return x; } } }\n", code: "import x from \"./m.js\";\nexport var x;\n(function (x) { class C { m() { return x; } } x.C = C; })(x || (x = {}));"),
  Collision(source: "import x from \"./m\";\nexport namespace x { export const y = 1; }\n", code: "export var x;\n(function (x) { x.y = 1; })(x || (x = {}));"),
  Collision(source: "import x from \"./m\";\nexport namespace N { export const x = 1; export const z = x; }\n", code: "export var N;\n(function (N) { N.x = 1; N.z = N.x; })(N || (N = {}));"),
  Collision(source: "import x from \"./m\";\nexport function x(y = x) { }\n", code: "import x from \"./m.js\";\nexport function x(y = x) { }"),
  Collision(source: "import x from \"./m\";\nexport function f(y = x) { }\n", code: "import x from \"./m.js\";\nexport function f(y = x) { }"),
  Collision(source: "import x from \"./m\";\nexport function x() { return x; }\n", code: "import x from \"./m.js\";\nexport function x() { return x; }"),
  Collision(source: "import x from \"./m\";\nexport function x(y = 1) { }\n", code: "export function x(y = 1) { }"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source))
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}
for row in [
  Collision(source: "import d from \"./m\";\nimport d from \"./m\";\nvoid d;\n", code: "import d from \"./m.js\";\nvoid d;"),
  Collision(source: "import d from \"./m\";\nimport d from \"./m\";\nimport q from \"./q\";\nvoid q;\n", code: "import q from \"./q.js\";\nvoid q;"),
  Collision(source: "import { a } from \"./m\";\nimport { a, x } from \"./n\";\nvoid a;\nvoid x;\n", code: "import { a } from \"./m.js\";\nimport { x } from \"./n.js\";\nvoid a;\nvoid x;"),
  Collision(source: "import * as n from \"./m\";\nimport { x as n } from \"./m\";\nvoid n;\n", code: "import * as n from \"./m.js\";\nvoid n;"),
  Collision(source: "import d from \"./m\";\nimport d from \"./m\";\n", code: "export {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source))
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}
let mixed_type_import = parse("import type { a } from \"./m\";\nimport a from \"./n\";\n")
assert mixed_type_import.statements.is_empty() and mixed_type_import.diagnostics.len() == 1 and mixed_type_import.diagnostics[0].category == .Unsupported

## `type` before a module specifier names the default binding rather than the type-only modifier.
for row in [
  Form(source: "import type from './a';\n", code: "export {};"),
  Form(source: "import type from from './a';\n", code: "export {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A type-only namespace alias is erased, and a local interface does not hide an outer namespace for a qualified alias.
for row in [
  Form(source: "namespace Z { export namespace M { export function bar() { return \"\"; } } export interface I { } }\nnamespace A.M { import M = Z.M; import M = Z.I; export function bar() { } M.bar(); }\n", code: "\"use strict\";\nvar Z;\n(function (Z) { let M; (function (M) { function bar() { return \"\"; } M.bar = bar; })(M = Z.M || (Z.M = {})); })(Z || (Z = {}));\nvar A;\n(function (A) { var M; (function (M_1) { var M = Z.M; function bar() { } M_1.bar = bar; M.bar(); })(M = A.M || (A.M = {})); })(A || (A = {}));"),
  Form(source: "namespace Z { export namespace M { export function bar() { return \"\"; } } export interface I { } }\nnamespace A.M { import M = Z.I; import M = Z.M; export function bar() { } M.bar(); }\n", code: "\"use strict\";\nvar Z;\n(function (Z) { let M; (function (M) { function bar() { return \"\"; } M.bar = bar; })(M = Z.M || (Z.M = {})); })(Z || (Z = {}));\nvar A;\n(function (A) { var M; (function (M_1) { function bar() { } M_1.bar = bar; M.bar(); })(M = A.M || (A.M = {})); })(A || (A = {}));"),
  Form(source: "namespace A { export interface X { s: string } export var X: X; }\nnamespace B { interface A { n: number } import Y = A; import Z = A.X; var v: Z = Z; }\n", code: "\"use strict\";\nvar A;\n(function (A) { })(A || (A = {}));\nvar B;\n(function (B) { var Z = A.X; var v = Z; })(B || (B = {}));"),
  Form(source: "namespace Z { export namespace M { export const a = 1; } }\nnamespace A { var M = 1; import M = Z.M; export const y = M; }\nexport {};\n", code: "var Z;\n(function (Z) { let M; (function (M) { M.a = 1; })(M = Z.M || (Z.M = {})); })(Z || (Z = {}));\nvar A;\n(function (A) { var M = 1; A.y = M; })(A || (A = {}));\nexport {};"),
  Form(source: "namespace Z { export namespace M { export const a = 1; } }\nnamespace A { import M = Z.M; var M = 1; export const y = M; }\nexport {};\n", code: "var Z;\n(function (Z) { let M; (function (M) { M.a = 1; })(M = Z.M || (Z.M = {})); })(Z || (Z = {}));\nvar A;\n(function (A) { var M = 1; A.y = M; })(A || (A = {}));\nexport {};"),
  Form(source: "namespace Z { export namespace M { export const a = 1; } }\nnamespace A { namespace M { export const q = 1; } import M = Z.M; export const y = M; }\nexport {};\n", code: "var Z;\n(function (Z) { let M; (function (M) { M.a = 1; })(M = Z.M || (Z.M = {})); })(Z || (Z = {}));\nvar A;\n(function (A) { let M; (function (M) { M.q = 1; })(M || (M = {})); A.y = M; })(A || (A = {}));\nexport {};"),
  Form(source: "namespace Z { export namespace M { export const a = 1; } }\nnamespace A { import M = Z.M; namespace M { export const q = 1; } export const y = M; }\nexport {};\n", code: "var Z;\n(function (Z) { let M; (function (M) { M.a = 1; })(M = Z.M || (Z.M = {})); })(Z || (Z = {}));\nvar A;\n(function (A) { let M; (function (M) { M.q = 1; })(M || (M = {})); A.y = M; })(A || (A = {}));\nexport {};"),
  Form(source: "namespace Z { export namespace M { export const a = 1; } }\nnamespace A { export namespace M { export const q = 1; } import M = Z.M; export const y = M; }\nexport {};\n", code: "var Z;\n(function (Z) { let M; (function (M) { M.a = 1; })(M = Z.M || (Z.M = {})); })(Z || (Z = {}));\nvar A;\n(function (A) { let M; (function (M) { M.q = 1; })(M = A.M || (A.M = {})); var M = Z.M; A.y = M; })(A || (A = {}));\nexport {};"),
  Form(source: "namespace Z { export namespace M { export const a = 1; } }\nnamespace A { import M = Z.M; export const y = M; }\nexport {};\n", code: "var Z;\n(function (Z) { let M; (function (M) { M.a = 1; })(M = Z.M || (Z.M = {})); })(Z || (Z = {}));\nvar A;\n(function (A) { var M = Z.M; A.y = M; })(A || (A = {}));\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A comma expression is allowed as an element access index, including a new expression without arguments.
for row in [
  Form(source: "a[b, c];\nexport {};\n", code: "a[b, c];\nexport {};"),
  Form(source: "new C[a, b];\nexport {};\n", code: "new C[a, b];\nexport {};"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A line break after a postfix update ends the expression, so a following bracket starts the next property.
for row in [
  Form(source: "class C {\n    [e] = id++\n    [e2]: number\n}\nexport {};\n", code: "class C { [e] = id++; [e2]; }\nexport {};"),
  Form(source: "let a = 1;\na++\n(b);\nexport {};\n", code: "let a = 1;\na++;\n(b);\nexport {};"),
  Form(source: "let a = 1;\na++\n[b];\nexport {};\n", code: "let a = 1;\na++;\n[b];\nexport {};"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A class member named with an escaped keyword keeps its written spelling and is not a keyword; a private name read alone reports TS1451.
for row in [
  Form(source: "class A {\n    a = 1\n    \\u{69}n\n    b = 2\n}\nexport {};\n", code: "class A { a = 1; \\u{69}n; b = 2; }\nexport {};"),
  Form(source: "class C {\n    \\u0069n() { }\n}\nexport {};\n", code: "class C { \\u0069n() { } }\nexport {};"),
  Form(source: "class E {\n    \\u0069n = 2\n    b = 3\n}\nexport {};\n", code: "class E { \\u0069n = 2; b = 3; }\nexport {};"),
  Form(source: "x = { \\u0069f: 1 };\nclass C { \\u0061 = 1; }\nexport {};\n", code: "x = { \\u0069f: 1 };\nclass C { \\u0061 = 1; }\nexport {};"),
  Form(source: "x = { \\u0061: 1, \\u0062() { }, get \\u0063() { return 1; } };\nexport {};\n", code: "x = { \\u0061: 1, \\u0062() { }, get \\u0063() { return 1; } };\nexport {};"),
  Form(source: "y = 1;\nx = { \\u0061 };\nexport {};\n", code: "y = 1;\nx = { \\u0061 };\nexport {};"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}
for row in [
  ModifierForm(source: "class A {\n    #a;\n    b = #a\n    \\u0069n\n}\nexport {};\n", printed: "class A { #a; b = #a; \\u0069n; }\nexport {};", error: "TS1451"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}
for text in [
  "y = \\u0069f;\nexport {};\n",
] {
  assert printer.emit(parse(text), false) is Err(_), text
}

## A private identifier keeps its written escapes in declarations, accesses and diagnostics; names compare decoded.
for row in [
  Form(source: "class C { #\\u0078 = 1; m() { return this.#\\u0078; } }\nexport {};\n", code: "class C { #\\u0078 = 1; m() { return this.#\\u0078; } }\nexport {};"),
  Form(source: "class C { #x\\u0078 = 1; m() { return this.#x\\u0078 + this.#xx; } }\nexport {};\n", code: "class C { #x\\u0078 = 1; m() { return this.#x\\u0078 + this.#xx; } }\nexport {};"),
  Form(source: "class C { #a\\u0062c\\u0064e = 1; m() { return this.#abcde; } }\nexport {};\n", code: "class C { #a\\u0062c\\u0064e = 1; m() { return this.#abcde; } }\nexport {};"),
  Form(source: "class C { #\\u{78} = 1; m() { return this.#\\u{78}; } }\nexport {};\n", code: "class C { #\\u{78} = 1; m() { return this.#\\u{78}; } }\nexport {};"),
  Form(source: "class C { #\\u0069n = 1; }\nexport {};\n", code: "class C { #\\u0069n = 1; }\nexport {};"),
  Form(source: "class C { #\\u0078() { } get #\\u0079() { return 1; } set #\\u0079(v: number) { } static #\\u007a = 2; static #\\u0061() { } m(o: any) { return #\\u0078 in o; } }\nexport {};\n", code: "class C { #\\u0078() { } get #\\u0079() { return 1; } set #\\u0079(v) { } static #\\u007a = 2; static #\\u0061() { } m(o) { return #\\u0078 in o; } }\nexport {};"),
  Form(source: "class C { static #\\u0078 = 1; static { C.#\\u0078++; } }\nexport {};\n", code: "class C { static #\\u0078 = 1; static { C.#\\u0078++; } }\nexport {};"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}
for row in [
  ModifierForm(source: "class A { #x = 1; #\\u0078; }\nexport {};\n", printed: "class A { #x = 1; #\\u0078; }\nexport {};", error: "TS2300"),
  ModifierForm(source: "class C { #\\u0078 = 1; #x = 2; }\nexport {};\n", printed: "class C { #\\u0078 = 1; #x = 2; }\nexport {};", error: "TS2300"),
  ModifierForm(source: "class C { m() { return this.#\\u0079; } }\nexport {};\n", printed: "class C { m() { return this.#\\u0079; } }\nexport {};", error: "TS2339"),
  ModifierForm(source: "var o = { #\\u0078: 1 };\nexport {};\n", printed: "var o = { #\\u0078: 1 };\nexport {};", error: "TS18016"),
  ModifierForm(source: "class A { #\\u0078 = 1; m() { const { #\\u0078: v } = this; } }\nexport {};\n", printed: "class A { #\\u0078 = 1; m() { const { #\\u0078: v } = this; } }\nexport {};", error: "TS18064"),
  ModifierForm(source: "enum E { #\\u0078 }\nexport {};\n", printed: "var E;\n(function (E) { E[E[] = 0] = ; })(E || (E = {}));\nexport {};", error: "TS18024"),
  ModifierForm(source: "class A { #\\u0078(); #x() { } }\nexport {};\n", printed: "class A { #x() { } }\nexport {};", error: "TS7010"),
  ModifierForm(source: "class A { #\\u0063onstructor = 1; }\nexport {};\n", printed: "class A { #\\u0063onstructor = 1; }\nexport {};", error: "TS18012"),
  ModifierForm(source: "class A { #\\u0078 = 1; m() { return #\\u0078; } }\nexport {};\n", printed: "class A { #\\u0078 = 1; m() { return #\\u0078; } }\nexport {};", error: "TS1451"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## Escapes stay written in binding-pattern keys, member access names and labels; a dotted path still resolves to the decoded name.
for row in [
  Form(source: "x.\\u0061;\nexport {};\n", code: "x.\\u0061;\nexport {};"),
  Form(source: "x.\\u0061.\\u0062;\nexport {};\n", code: "x.\\u0061.\\u0062;\nexport {};"),
  Form(source: "x?.\\u0061;\nexport {};\n", code: "x?.\\u0061;\nexport {};"),
  Form(source: "x?.\\u0061.\\u0062;\nexport {};\n", code: "x?.\\u0061.\\u0062;\nexport {};"),
  Form(source: "x.\\u0069f;\nexport {};\n", code: "x.\\u0069f;\nexport {};"),
  Form(source: "x?.\\u0069f;\nexport {};\n", code: "x?.\\u0069f;\nexport {};"),
  Form(source: "x.\\u{61};\nexport {};\n", code: "x.\\u{61};\nexport {};"),
  Form(source: "new C().\\u0061;\nexport {};\n", code: "new C().\\u0061;\nexport {};"),
  Form(source: "class C { m() { return this.\\u0061; } }\nexport {};\n", code: "class C { m() { return this.\\u0061; } }\nexport {};"),
  Form(source: "f().\\u0061;\nexport {};\n", code: "f().\\u0061;\nexport {};"),
  Form(source: "const { \\u0061: v } = o;\nexport {};\n", code: "const { \\u0061: v } = o;\nexport {};"),
  Form(source: "const { \\u0061 } = o;\nexport {};\n", code: "const { \\u0061 } = o;\nexport {};"),
  Form(source: "const { \\u0061: { \\u0062: v } } = o;\nexport {};\n", code: "const { \\u0061: { \\u0062: v } } = o;\nexport {};"),
  Form(source: "const { \\u0061 = 1 } = o;\nexport {};\n", code: "const { \\u0061 = 1 } = o;\nexport {};"),
  Form(source: "const { \\u0069f: v } = o;\nexport {};\n", code: "const { \\u0069f: v } = o;\nexport {};"),
  Form(source: "function f({ \\u0061: v }) {}\nexport {};\n", code: "function f({ \\u0061: v }) { }\nexport {};"),
  Form(source: "const f = ({ \\u0061: v }) => v;\nexport {};\n", code: "const f = ({ \\u0061: v }) => v;\nexport {};"),
  Form(source: "try {} catch ({ \\u0061: v }) {}\nexport {};\n", code: "try { } catch ({ \\u0061: v }) { }\nexport {};"),
  Form(source: "for (const { \\u0061: v } of xs) {}\nexport {};\n", code: "for (const { \\u0061: v } of xs) { }\nexport {};"),
  Form(source: "var { \\u0061: v = x } = o;\nexport {};\n", code: "var { \\u0061: v = x } = o;\nexport {};"),
  Form(source: "namespace N { export const { \\u0061: v } = o; }\nexport {};\n", code: "var N;\n(function (N) { N.v = o.a; })(N || (N = {}));\nexport {};"),
  Form(source: "\\u0061: for (;;) { break \\u0061; }\nexport {};\n", code: "\\u0061: for (; ; ) { break \\u0061; }\nexport {};"),
  Form(source: "\\u0061: for (;;) { continue \\u0061; }\nexport {};\n", code: "\\u0061: for (; ; ) { continue \\u0061; }\nexport {};"),
  Form(source: "\\u0061: for (;;) { break a; }\nexport {};\n", code: "\\u0061: for (; ; ) { break a; }\nexport {};"),
  Form(source: "a: for (;;) { break \\u0061; }\nexport {};\n", code: "a: for (; ; ) { break \\u0061; }\nexport {};"),
  Form(source: "\\u0061: { break \\u0061; }\nexport {};\n", code: "\\u0061: { break \\u0061; }\nexport {};"),
  Form(source: "\\u0061: switch (x) { default: break \\u0061; }\nexport {};\n", code: "\\u0061: switch (x) { default: break \\u0061; }\nexport {};"),
  Form(source: "\\u{61}: for (;;) { break \\u{61}; }\nexport {};\n", code: "\\u{61}: for (; ; ) { break \\u{61}; }\nexport {};"),
  Form(source: "const enum E { \\u0041 = 1 }\nE.\\u0041;\nexport {};\n", code: "1;\nexport {};"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## Binding and reference identifiers keep their written escapes; plain and escaped spellings of the same name are one binding.
for row in [
  Form(source: "const \\u0061 = 1;\na++;\n\\u0061++;\nexport {};\n", code: "const a = 1;\na++;\n\\u0061++;\nexport {};"),
  Form(source: "let \\u0062 = 2;\n\\u0062 += 1;\nexport {};\n", code: "let \\u0062 = 2;\n\\u0062 += 1;\nexport {};"),
  Form(source: "var \\u0064 = 4;\n\\u0064 = 5;\nexport {};\n", code: "var \\u0064 = 4;\n\\u0064 = 5;\nexport {};"),
  Form(source: "function f(\\u0076: number): number { return \\u0076; }\nexport {};\n", code: "function f(\\u0076) { return \\u0076; }\nexport {};"),
  Form(source: "const g = (\\u0077: number) => \\u0077;\nexport {};\n", code: "const g = (\\u0077) => \\u0077;\nexport {};"),
  Form(source: "for (const \\u0064 of [1]) { \\u0064; }\nexport {};\n", code: "for (const \\u0064 of [1]) { \\u0064; }\nexport {};"),
  Form(source: "try { } catch (\\u0065) { \\u0065; }\nexport {};\n", code: "try { } catch (\\u0065) { \\u0065; }\nexport {};"),
  Form(source: "class C { m() { return \\u0066; } }\nvar \\u0066 = 1;\nexport {};\n", code: "class C { m() { return \\u0066; } }\nvar \\u0066 = 1;\nexport {};"),
  Form(source: "const { \\u0062: \\u0063 } = { b: 1 };\n\\u0063;\nexport {};\n", code: "const { \\u0062: \\u0063 } = { b: 1 };\n\\u0063;\nexport {};"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## `import type from './a'` imports a default binding named `type`; `type` is a modifier only when what follows can be an import clause.
for row in [
  Form(source: "import type from './a';\nexport {};\n", code: "export {};"),
  Form(source: "import type from from './a';\nfrom;\n", code: "from;\nexport {};"),
  Form(source: "import type, { Y } from './a';\nY;\n", code: "import { Y } from './a.js';\nY;"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A keyword written where a type name belongs is recovered as a type name and its annotation is erased.
for row in [
  Form(source: "class Foo {\n    public banana (x: break) { }\n}\nexport {};\n", code: "class Foo { banana(x) { } }\nexport {};"),
  Form(source: "const x: return = f(1);\nexport {};\n", code: "const x = f(1);\nexport {};"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## An abstract overload with the same name restarts the overload chain instead of refusing.
let abstract_overload = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: "abstract class A { abstract m(); abstract m(): number; abstract m(); }\nexport {};\n"), checking: true)
assert abstract_overload.diagnostics.is_empty() and abstract_overload.checks.len() == 1 and abstract_overload.checks[0].code == "TS7010"
assert printer.emit(abstract_overload, false)?.code == "class A { }\nexport {};"

## A namespace after a same-named local variable reuses the binding and defers the duplicate name.
let merged_namespace = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: "namespace T { var x = 2; namespace x { export class Bar { test: number; } } }\nexport {};\n"), checking: true)
assert merged_namespace.diagnostics.is_empty() and merged_namespace.checks.len() == 1 and merged_namespace.checks[0].code == "TS2300"
assert printer.emit(merged_namespace, false)?.code == "var T;\n(function (T) { var x = 2; (function (x) { class Bar { test; } x.Bar = Bar; })(x || (x = {})); })(T || (T = {}));\nexport {};"

## A parameter property is assigned at the top of a derived constructor body when super is nested in a block or conditional.
for row in [
  Form(source: "class D extends Object { constructor(private p = 2) { { super(); } } }\n", code: "\"use strict\";\nclass D extends Object { p; constructor(p = 2) { this.p = p; { super(); } } }"),
  Form(source: "class D extends Object { constructor(private p = 2) { if (a) { super(1); } else { super(0); } } }\n", code: "\"use strict\";\nclass D extends Object { p; constructor(p = 2) { this.p = p; if (a) { super(1); } else { super(0); } } }"),
] {
  let parsed = parse(row.source)
  assert parsed.diagnostics.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## A private name as an object literal property reports TS18016 at the hash and prints as written.
for row in [
  ModifierForm(source: "var o = { #z: 3 };\nexport {};\n", printed: "var o = { #z: 3 };\nexport {};", error: "TS18016"),
  ModifierForm(source: "var o = { #z() { } };\nexport {};\n", printed: "var o = { #z() { } };\nexport {};", error: "TS18016"),
  ModifierForm(source: "var o = { get #z() { return 1; } };\nexport {};\n", printed: "var o = { get #z() { return 1; } };\nexport {};", error: "TS18016"),
  ModifierForm(source: "var o = { a: 1, #z: 2, b: 3 };\nexport {};\n", printed: "var o = { a: 1, #z: 2, b: 3 };\nexport {};", error: "TS18016"),
  ModifierForm(source: "class A { #foo = 1; bar() { const { #foo: foo } = this; } }\nexport {};\n", printed: "class A { #foo = 1; bar() { const { #foo: foo } = this; } }\nexport {};", error: "TS18064"),
  ModifierForm(source: "class A { #foo = 1; bar() { let b; ({ #foo: b } = this); } }\nexport {};\n", printed: "class A { #foo = 1; bar() { let b; ({ #foo: b } = this); } }\nexport {};", error: "TS18064"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == row.error, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.printed, row.source } else { assert false, row.source }
}

## A private name on a value outside a class body prints as written; its diagnostic depends on the type.
for row in [
  Form(source: "x.#foo;\nexport {};\n", code: "x.#foo;\nexport {};"),
  Form(source: "@dec(x => x.#foo)\nclass A { #foo = 3; }\nexport {};\n", code: "@dec(x => x.#foo) class A { #foo = 3; }\nexport {};"),
  Form(source: "a.b.#c = 1;\nexport {};\n", code: "a.b.#c = 1;\nexport {};"),
  Form(source: "new A().#foo;\nexport {};\n", code: "new A().#foo;\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

print "form tests passed"

## A tsx expression whose expression is missing reports TS1109 at the missing token, as tsc reports it.
let tsx_container_missing = parse_tsx("const x = <div>{;}</div>;\nexport {};\n")
assert tsx_container_missing.statements.is_empty() and tsx_container_missing.diagnostics[0].code == "TS1109"
assert tsx_container_missing.diagnostics[0].span == model.Span(start: 16, end: 17)
let tsx_operator_missing = parse_tsx("const x = <div>{1 + }</div>;\nexport {};\n")
assert tsx_operator_missing.diagnostics[0].code == "TS1109" and tsx_operator_missing.diagnostics[0].span == model.Span(start: 20, end: 21)
let tsx_object_missing = parse_tsx("const x = <div>{{ id: }}</div>;\nexport {};\n")
assert tsx_object_missing.diagnostics[0].code == "TS1109" and tsx_object_missing.diagnostics[0].span == model.Span(start: 22, end: 23)

## A JSX spread attribute parses after recovered JSX text errors, so the enclosing unclosed element reports TS17008 first, as tsc reports it.
let tsx_spread_recovery = parse_tsx("const x = <div id=\"app\"><span title=\"t\">text<*span>\n<span>x</span>\n<div {...o} />\n</div>;\n")
assert tsx_spread_recovery.statements.is_empty() and tsx_spread_recovery.diagnostics.len() == 3
assert tsx_spread_recovery.diagnostics[0].code == "TS17008" and tsx_spread_recovery.diagnostics[0].span == model.Span(start: 25, end: 26)
