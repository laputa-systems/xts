use src.checker.decorators
use src.checker.environment
use src.core.model
use src.emit.printer
use src.parser.parser

## The global names the entry-check rows reference as values or types.
const member_globals = "interface Object { toString(): string; }\ninterface Function { apply(thisArg: any): any; }\n"
const typed_member_globals = """
interface Object { toString(): string; hasOwnProperty(v: string): boolean; }
interface Number { toFixed(digits?: number): string; }
interface String { length: number; slice(start?: number, end?: number): string; }
interface Boolean {}
interface Array<T> { length: number; push(...items: T): number; }
interface ReadonlyArray<T> { length: number; }
interface Named { name: string; }
interface Person extends Named { age: number; }
interface Loose extends Missing { own: number; }
"""
const entry_globals = """
declare var Array: any;
declare var Object: any;
declare var JSON: any;
declare var Math: any;
declare var console: any;
declare var window: any;
declare var undefined: undefined;
declare var Error: any;
declare var Symbol: any;
declare var eval: any;
interface String {}
interface Number {}
interface Boolean {}
interface Symbol {}
interface Object {}
interface BigInt {}
interface Function {}
interface Report {}
interface Generator<T> {}
interface Promise<T> {}
"""
const jsx_attribute_globals = """
declare global {
  namespace JSX {
    interface Element {}
    interface IntrinsicElements {
      div: { id?: string; className?: string; children?: unknown };
      req: { must: string; opt?: number };
      lit: { kind?: "a" | "b" };
      button: { onClick?: () => void; disabled?: boolean };
      items: { items: string[] };
    }
  }
}
interface CardProps { title?: string; count: number }
"""
const jsx_component_prefix = """
declare global {
  namespace JSX {
    interface Element {}
    interface IntrinsicElements {
      div: { id?: string; className?: string; children?: unknown };
    }
  }
}
function Card(props: CardProps) { return <div />; }
"""

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "statements.ts", text:))
}

pure emitted(text: Str) -> Str {
  let result = printer.emit(parse(text), false)
  if let Ok(output) = result { output.code } else { "emit error" }
}

type Row = {source: Str, code: Str}

## Any expression is a statement, as in Microsoft 7.1.2: property reads (the chai assertion style `expect(x).to.be.ok;`), operators, literals and parenthesised forms keep their text, and types are erased.
for row in [
  Row(source: "a;", code: "\"use strict\";\na;"),
  Row(source: "a.b;", code: "\"use strict\";\na.b;"),
  Row(source: "a[0];", code: "\"use strict\";\na[0];"),
  Row(source: "a?.b;", code: "\"use strict\";\na?.b;"),
  Row(source: "a + b;", code: "\"use strict\";\na + b;"),
  Row(source: "a ? b : c;", code: "\"use strict\";\na ? b : c;"),
  Row(source: "(a, b);", code: "\"use strict\";\n(a, b);"),
  Row(source: "this;", code: "\"use strict\";\nthis;"),
  Row(source: "1;", code: "\"use strict\";\n1;"),
  Row(source: "null;", code: "\"use strict\";\nnull;"),
  Row(source: "-a;", code: "\"use strict\";\n-a;"),
  Row(source: "typeof a;", code: "\"use strict\";\ntypeof a;"),
  Row(source: "a!;", code: "\"use strict\";\na;"),
  Row(source: "a as any;", code: "\"use strict\";\na;"),
  Row(source: "`t`;", code: "\"use strict\";\n`t`;"),
  Row(source: "/re/;", code: "\"use strict\";\n/re/;"),
  Row(source: "[a];", code: "\"use strict\";\n[a];"),
  Row(source: "({});", code: "\"use strict\";\n({});"),
  Row(source: "new a < b;", code: "\"use strict\";\nnew a < b;"),
  Row(source: "f<number>;", code: "\"use strict\";\nf;"),
  Row(source: "declare let x: number;\nx;", code: "\"use strict\";\nx;"),
  Row(source: "const f = 1;\nf;", code: "\"use strict\";\nconst f = 1;\nf;"),
  Row(source: "function g() { f<number>; a.b; a; }", code: "\"use strict\";\nfunction g() { f; a.b; a; }"),
  Row(source: "if (a) b.c; else d.e;", code: "\"use strict\";\nif (a) b.c; else d.e;"),
  Row(source: "a.b!.c;", code: "\"use strict\";\na.b.c;"),
  Row(source: "void 0;", code: "\"use strict\";\nvoid 0;"),
  Row(source: "!a;", code: "\"use strict\";\n!a;"),
  Row(source: "a && b;", code: "\"use strict\";\na && b;"),
  Row(source: "a ?? b;", code: "\"use strict\";\na ?? b;"),
  Row(source: "a ** b;", code: "\"use strict\";\na ** b;"),
  Row(source: "(a as any).b;", code: "\"use strict\";\na.b;"),
  Row(source: "a?.[0];", code: "\"use strict\";\na?.[0];"),
  Row(source: "class C { m() { this.x; } }", code: "\"use strict\";\nclass C { m() { this.x; } }"),
  Row(source: "for (const a of b) a.c;", code: "\"use strict\";\nfor (const a of b) a.c;"),
  Row(source: "while (a) b;", code: "\"use strict\";\nwhile (a) b;"),
  Row(source: "label: a.b;", code: "\"use strict\";\nlabel: a.b;"),
  Row(source: "'a';\n'b';\nc.d;", code: "\"use strict\";\n'a';\n'b';\nc.d;"),
  Row(source: "expect(x).to.have.been.calledOnce;", code: "\"use strict\";\nexpect(x).to.have.been.calledOnce;"),
  Row(source: "expect(() => f()).not.to.throw;", code: "\"use strict\";\nexpect(() => f()).not.to.throw;"),
  Row(source: "x\n++\ny\nexport {};", code: "x;\n++y;\nexport {};"),
  Row(source: "(new a.b);\nexport {};\n", code: "(new a.b);\nexport {};"),
  Row(source: "new a.b(1)[0];\nexport {};\n", code: "new a.b(1)[0];\nexport {};"),
  Row(source: "new a\n+ b;\nexport {};\n", code: "new a + b;\nexport {};"),
  Row(source: "new a.b ?? c;\nexport {};\n", code: "new a.b ?? c;\nexport {};"),
  Row(source: "new a.b || c;\nexport {};\n", code: "new a.b || c;\nexport {};"),
  Row(source: "new a.b instanceof c;\nexport {};\n", code: "new a.b instanceof c;\nexport {};"),
  Row(source: "!new a.b;\nexport {};\n", code: "!new a.b;\nexport {};"),
  Row(source: "typeof new a.b;\nexport {};\n", code: "typeof new a.b;\nexport {};"),
  Row(source: "-new a.b();\nexport {};\n", code: "-new a.b();\nexport {};"),
  Row(source: "new a.b() ? 1 : 2;\nexport {};\n", code: "new a.b() ? 1 : 2;\nexport {};"),
  Row(source: "new a.b() as T;\nexport {};\n", code: "new a.b();\nexport {};"),
  Row(source: "(new a.b)!;\nexport {};\n", code: "(new a.b);\nexport {};"),
  Row(source: "function f() { ; }\nexport {};\n", code: "function f() { ; }\nexport {};"),
  Row(source: "function f() { a(); ;(b as any).c = 1; }\nexport {};\n", code: "function f() { a(); ; b.c = 1; }\nexport {};"),
  Row(source: "function f() { class A {}; return A; }\nexport {};\n", code: "function f() { class A { } ; return A; }\nexport {};"),
  Row(source: "function f() { switch (x) { case 1: ; break; } }\nexport {};\n", code: "function f() { switch (x) { case 1: ; break; } }\nexport {};"),
  Row(source: "const g = () => { ; };\nexport {};\n", code: "const g = () => { ; };\nexport {};"),
  Row(source: "function f() { let a = 1; return a; }\nexport {};\n", code: "function f() { let a = 1; return a; }\nexport {};"),
  Row(source: "function f() { let a = 1;; return a; }\nexport {};\n", code: "function f() { let a = 1; ; return a; }\nexport {};"),
  Row(source: "function f() { let a = 1\n; return a; }\nexport {};\n", code: "function f() { let a = 1; return a; }\nexport {};"),
  Row(source: "function f() { const C = class { }; return C; }\nexport {};\n", code: "function f() { const C = class { }; return C; }\nexport {};"),
  Row(source: "function f() { let a = 1, b = 2; { const c = 3; } return a + b; }\nexport {};\n", code: "function f() { let a = 1, b = 2; { const c = 3; } return a + b; }\nexport {};"),
  Row(source: "export function f<T>(x: T): T { return\nx; }", code: "export function f(x) { return; x; }"),
  Row(source: "x => x;\nexport {};\n", code: "x => x;\nexport {};"),
  Row(source: "function f() { x => x }\nexport {};\n", code: "function f() { x => x; }\nexport {};"),
  Row(source: "a == b;\na === b;\nexport {};\n", code: "a == b;\na === b;\nexport {};"),
  Row(source: "a // c\n  = 1;\na /* c */ = 2;\nexport {};\n", code: "a = 1;\na = 2;\nexport {};"),
  Row(source: "function g() { eval.x = 1; }\nexport {};\n", code: "function g() { eval.x = 1; }\nexport {};"),
  Row(source: "a.x = [];\na.x = 0x10;\nthis.y = true;\nexport {};\n", code: "a.x = [];\na.x = 0x10;\nthis.y = true;\nexport {};"),
  Row(source: "const y = (a /* c */ , b) => ((a)) ? (b) : c => d;\nexport {};\n", code: "const y = (a, b) => ((a)) ? (b) : c => d;\nexport {};"),
] {
  assert parse(row.source).diagnostics.is_empty(), row.source
  assert emitted(row.source) == row.code, row.source
}

## import.meta alone makes a file a module in tsc, so the prologue is skipped and the module marker is added.
assert emitted("import.meta;") == "import.meta;\nexport {};"

## An assertion around a function expression is erased and the function is parenthesized where the expression needs it.
assert emitted("(function () {} as any) || a;\nexport {};\n") == "(function () { } || a);\nexport {};"
assert emitted("(function () {} as any)();\nexport {};\n") == "(function () { })();\nexport {};"
assert emitted("x = (function () {} as any).x;\nexport {};\n") == "x = function () { }.x;\nexport {};"
assert emitted("(function () {} as any) + 1;\nexport {};\n") == "(function () { } + 1);\nexport {};"

## A member name keeps its written escape; a bare identifier escape prints as the character it names, and an escaped keyword used as an identifier fails closed.
assert emitted("x.\\u0061 = \\u{62};\nexport {};\n") == "x.\\u0061 = b;\nexport {};"
assert emitted("x.cl\\u0061ss = 1;\nexport {};\n") == "x.cl\\u0061ss = 1;\nexport {};"
assert emitted("var \\u0061wait = 12;\nexport {};\n") == "emit error"
assert emitted("importer();\nthis.y = 1;") == "\"use strict\";\nimporter();\nthis.y = 1;"
assert emitted("importX.y;\nthis.y = 1;") == "\"use strict\";\nimportX.y;\nthis.y = 1;"
assert emitted("functionName();\nexport {};\n") == "functionName();\nexport {};"
assert emitted("const s = '\\u0061'; const r = /\\u0061/; s; r;\nexport {};\n") == "const s = '\\u0061';\nconst r = /\\u0061/;\ns;\nr;\nexport {};"
## A void-typed expression tested for truthiness reports TS1345 at the operand start, as tsc does.
type Truthiness = {source: Str, code: Str, column: Int}
pure first_failure(text: Str) -> model.Diagnostic {
  let found = parse(text).diagnostics
  let none = model.Diagnostic(category: .Internal, code: "none", message: "", file: model.FileId(0), span: model.Span(start: -1, end: -1))
  return none when found.is_empty()
  found[0]
}
for row in [
  Truthiness(source: "declare var v: void; if (v) {}", code: "TS1345", column: 26),
  Truthiness(source: "declare var v: void; while (v) {}", code: "TS1345", column: 29),
  Truthiness(source: "declare var v: void; do {} while (v);", code: "TS1345", column: 35),
  Truthiness(source: "declare var v: void; for (; v;) {}", code: "TS1345", column: 29),
  Truthiness(source: "declare var v: void; v ? 1 : 2;", code: "TS1345", column: 22),
  Truthiness(source: "declare var v: void; !v;", code: "TS1345", column: 23),
  Truthiness(source: "declare var v: void; (v) && a;", code: "TS1345", column: 22),
  Truthiness(source: "declare var v: void; v && a;", code: "TS1345", column: 22),
  Truthiness(source: "declare var v: void; v || a;", code: "TS1345", column: 22),
  Truthiness(source: "declare var v: void; !v && a;", code: "TS1345", column: 23),
  Truthiness(source: "declare var v: void; f(v && a);", code: "TS1345", column: 24),
  Truthiness(source: "declare var v: void; var r = v && a;", code: "TS1345", column: 30),
  Truthiness(source: "const v: void = undefined; if (v) {}", code: "TS1345", column: 32),
  Truthiness(source: "function foo() {} if (foo()) {}", code: "TS1345", column: 23),
  Truthiness(source: "function g(): void {} if (g()) {}", code: "TS1345", column: 27),
  Truthiness(source: "const f = (): void => {}; if (f()) {}", code: "TS1345", column: 31),
  Truthiness(source: "class C { static doIt: () => void; } C.doIt() ? 1 : 2;", code: "TS1345", column: 38),
  Truthiness(source: "declare var v: void; if ((v)) {}", code: "TS1345", column: 26),
  Truthiness(source: "declare var v: void; function g() { if (v) {} }", code: "TS1345", column: 41),
  Truthiness(source: "class B {}; class D extends B { constructor() { if (super()) {} } }", code: "TS1345", column: 53),
  Truthiness(source: "class B {}; class D extends B { constructor() { while (super()) {} } }", code: "TS1345", column: 56),
  Truthiness(source: "class B {}; class D extends B { constructor() { for (; super();) {} } }", code: "TS1345", column: 56),
  Truthiness(source: "class B {}; class D extends B { constructor() { const x = super() ? 1 : 2; } }", code: "TS1345", column: 59),
  Truthiness(source: "class B {}; class D extends B { constructor() { const x = !super(); } }", code: "TS1345", column: 60),
  Truthiness(source: "class B {}; class D extends B { constructor() { const x = super() && 1; } }", code: "TS1345", column: 59),
] {
  let failure = first_failure(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert failure.category == .Semantic, row.source
}

for source in [
  "declare var v: void; a && v;",
  "declare var v: void; a || v;",
  "const n = 1; if (n) {}",
  "declare var n: number; if (n) {}",
  "const v = undefined; if (v) {}",
  "declare var v: void; const r = 1; if (r) {}",
  "class B {}; class D extends B { constructor() { if (super().x) {} } }",
  "class B {}; class D extends B { constructor() { super(); } }",
] {
  assert parse(source).diagnostics.is_empty(), source
  assert emitted(source) != "emit error", source
}

## A const assertion only accepts literals, array and object literals, signed numeric literals and same-file enum members.
type ConstAssertion = {source: Str, code: Str, column: Int}
pure assertion_error(text: Str) -> model.Diagnostic {
  let found = parse(text).diagnostics
  let none = model.Diagnostic(category: .Internal, code: "none", message: "", file: model.FileId(0), span: model.Span(start: -1, end: -1))
  return none when found.is_empty()
  found[0]
}
for row in [
  ConstAssertion(source: "let v1 = 1; let e1 = v1 as const;", code: "TS1355", column: 22),
  ConstAssertion(source: "let e2 = (true ? 1 : 0) as const;", code: "TS1355", column: 10),
  ConstAssertion(source: "declare function id<T>(x: T): T; let e3 = id(1) as const;", code: "TS1355", column: 43),
  ConstAssertion(source: "const E5 = { a: 'a' }; let foo = { a: E5.a as const };", code: "TS1355", column: 39),
  ConstAssertion(source: "let u = +10n as const;", code: "TS1355", column: 9),
  ConstAssertion(source: "let x = null as const;", code: "TS1355", column: 9),
  ConstAssertion(source: "let v = 1; let u = +v as const;", code: "TS1355", column: 20),
] {
  let failure = assertion_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert failure.category == .Semantic, row.source
}

for source in [
  "enum E { A } let e = E.A as const;",
  "enum E { A } let e = (E).A as const;",
  "let s = 'abc' as const; let t = `abc` as const; let n = -10n as const; let b = true as const; let a = [1] as const; let o = { a: 1 } as const;",
] {
  assert parse(source).diagnostics.is_empty(), source
  assert emitted(source) != "emit error", source
}

pure checked_statements(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "statements.ts", text:), checking: true)
}

type ThenableYield = {source: Str, marker: Str}
for row in [
  ThenableYield(source: "async function* g() { yield { then() {} }; }\n", marker: "{ then"),
  ThenableYield(source: "async function* g() { yield { \"then\"() {} }; }\n", marker: "{ \"then\""),
  ThenableYield(source: "async function* g() { yield { then: () => {} }; }\n", marker: "{ then"),
  ThenableYield(source: "async function* g() { const x = yield { then() {} }; return x; }\n", marker: "{ then"),
] {
  let parsed = checked_statements(row.source)
  let at = row.source.find(row.marker) ?? -1
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == "TS1321" and parsed.checks[0].span.start == at, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code != "", row.source } else { assert false, row.source }
}

for source in [
  "function* g() { yield { then() {} }; }\n",
  "async function* g() { yield { then: 1 }; }\n",
  "async function* g() { yield { get then() { return 1; } }; }\n",
  "async function* g() { yield* { then() {} }; }\n",
  "async function* g() { yield { then }; }\n",
  "async function* g() { yield { a: 1 }; }\n",
  "async function f() { return { then() {} }; }\n",
] {
  let parsed = checked_statements(source)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), source
}

## A literal that does not satisfy a primitive or function-like annotation defers TS1360 at the satisfies keyword.
type SatisfiesCheck = {source: Str, keyword: Str}
for row in [
  SatisfiesCheck(source: "const a = 1 satisfies boolean;\n", keyword: "satisfies"),
  SatisfiesCheck(source: "const a = \"x\" satisfies number;\n", keyword: "satisfies"),
  SatisfiesCheck(source: "const a = null satisfies object;\n", keyword: "satisfies"),
  SatisfiesCheck(source: "const a = true satisfies number;\n", keyword: "satisfies"),
  SatisfiesCheck(source: "const a = 1n satisfies number;\n", keyword: "satisfies"),
  SatisfiesCheck(source: "const a = -1 satisfies string;\n", keyword: "satisfies"),
  SatisfiesCheck(source: "const a = `x` satisfies number;\n", keyword: "satisfies"),
  SatisfiesCheck(source: "const a = 1 satisfies never;\n", keyword: "satisfies"),
  SatisfiesCheck(source: "const a = 1 satisfies number[];\n", keyword: "satisfies"),
] {
  let parsed = checked_statements(row.source)
  let at = row.source.find(row.keyword) ?? -1
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == "TS1360" and parsed.checks[0].span.start == at, row.source
}

for source in [
  "const a = 1 satisfies number;\n",
  "const a = \"x\" satisfies string;\n",
  "const a = true satisfies boolean;\n",
  "const a = null satisfies null;\n",
  "const a = 1 satisfies unknown;\n",
  "const a = 1 satisfies any;\n",
  "const a = `x` satisfies string;\n",
  "const a = 1 satisfies String;\n",
  "const a = 1 satisfies string | number;\n",
  "const a = 1 as boolean;\n",
] {
  let parsed = checked_statements(source)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), source
}

## Awaiting a value whose declared type is a self-referencing promise alias defers TS1062 at the await keyword.
type AwaitedCycle = {source: Str}
for row in [
  AwaitedCycle("type S = string | Promise<S>;\ndeclare const p: Promise<S>;\nasync function f() { await p; }\n"),
  AwaitedCycle("type S = Promise<S>;\ndeclare const p: S;\nasync function f() { await p; }\n"),
  AwaitedCycle("type T1 = 1 | Promise<T1> | T1[];\nasync function f(param: T1) { const x = await param; }\n"),
  AwaitedCycle("type S = string | Promise<S>;\nconst p: Promise<S> = null as any;\nasync function f() { await (p); }\n"),
  AwaitedCycle("type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (typeof p === \"string\") {} else { await p; } }\n"),
  AwaitedCycle("type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (typeof p === \"string\") { async function g() { await p; } } }\n"),
  AwaitedCycle("type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (p) { await p; } }\n"),
  AwaitedCycle("type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (p + \"\") { await p; } }\n"),
  AwaitedCycle("type S = string | Promise<S>;\ndeclare const p: S;\ndeclare const xs: any;\nasync function f() { for (let p of xs) { } await p; }\n"),
  AwaitedCycle("type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { try {} catch (p) {} await p; }\n"),
  AwaitedCycle("type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (p !== \"a\") { await p; } }\n"),
  AwaitedCycle("type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (p instanceof Object) { await p; } }\n"),
  AwaitedCycle("type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (typeof p !== \"string\") { await p; } }\n"),
  AwaitedCycle("type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (typeof p === \"object\") { await p; } }\n"),
] {
  let parsed = checked_statements(row.source)
  let at = row.source.find("await") ?? -1
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == "TS1062" and parsed.checks[0].span.start == at, row.source
}

for source in [
  "type S = string | Promise<S>;\ndeclare const p: Promise<S>;\n",
  "type S = string | number;\ndeclare const p: Promise<S>;\nasync function f() { await p; }\n",
  "declare const p: Promise<number>;\nasync function f() { await p; }\n",
  "type S = string | Promise<S>;\ndeclare const p: Promise<S>;\nasync function f(p: number) { await p; }\n",
  "type S = any | Promise<S>;\ndeclare const p: Promise<S>;\nasync function f() { await p; }\n",
  "type S = string | Promise<S>;\ndeclare function f(p: S): Promise<void>;\nasync function g() { await f(null as any); }\n",
  "type S = string | Promise<S>;\ndeclare const p: Promise<S>;\nasync function f() { const p = 1; await p; }\n",
  "type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (typeof p === \"string\") { await p; } }\n",
  "type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (typeof p === \"string\") await p; }\n",
  "type S = string | Promise<S>;\ndeclare const p: S;\ndeclare const cond: boolean;\nasync function f() { if (cond) { var p: any = 1; } await p; }\n",
  "type S = string | Promise<S>;\ndeclare const p: S;\ndeclare const cond: boolean;\nasync function f() { if (cond) { var p = 1; } await p; }\n",
  "type S = string | Promise<S>;\ndeclare const p: S;\ndeclare const xs: any;\nasync function f() { for (var p of xs) { } await p; }\n",
  "type S = string | Promise<S>;\ndeclare const p: S;\ndeclare const cond: boolean;\nasync function f() { if (cond && typeof p === \"string\") { await p; } }\n",
  "type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (typeof p === \"string\") { const g = async () => { await p; }; } }\n",
  "type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (typeof p === \"string\") { async function g() {} await p; } }\n",
  "type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (typeof p !== \"string\") {} else { await p; } }\n",
  "type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (!(typeof p === \"string\")) {} else { await p; } }\n",
  "type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (typeof p === \"string\" || p) { await p; } }\n",
  "type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (typeof p === \"number\" || typeof p === \"string\") { await p; } }\n",
  "type S = string | Promise<S>;\ndeclare const p: S;\nasync function f() { if (typeof p === \"string\" && typeof p === \"number\") { await p; } }\n",
] {
  let parsed = checked_statements(source)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), source
}

## A literal that does not satisfy typeof of a same-file callable defers TS1360 at the satisfies keyword.
for source in [
  "const f = () => 42 satisfies typeof f;\n",
  "const f = () => 42;\nconst x = 1 satisfies typeof f;\n",
  "function f() {}\nconst x = 1 satisfies typeof f;\n",
  "class C {}\nconst x = 1 satisfies typeof C;\n",
  "declare function d(): any;\nconst x = 1 satisfies typeof d;\n",
  "declare const g: () => void;\nconst x = 1 satisfies typeof g;\n",
  "const f = () => 42;\nconst x = \"s\" satisfies typeof f;\n",
  "function h(f: () => void) { const x = 1 satisfies typeof f; }\n",
  "function f() {}\nif (f) { var f = 1; }\nconst x = 1 satisfies typeof f;\n",
] {
  let parsed = checked_statements(source)
  let at = source.find("satisfies") ?? -1
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, source
  assert parsed.checks[0].code == "TS1360" and parsed.checks[0].span.start == at, source
}

for source in [
  "const c: any = 1;\nconst x = 1 satisfies typeof c;\n",
  "const o = {};\nconst x = 1 satisfies typeof o;\n",
  "const f = () => 42;\nfunction g() { const f = 2; const x = 1 satisfies typeof f; }\n",
  "const f = () => 42;\nconst x = 1 satisfies number;\n",
  "const f = () => 42;\nconst x = 1 as typeof f;\n",
  "namespace N { export const v = 1; }\nconst x = 1 satisfies typeof N.v;\n",
  "const g = (f: () => void) => {};\nconst x = 1 satisfies typeof f;\n",
  "let f: () => void;\nfunction h() { if (f) { var f = 1; } const x = 1 satisfies typeof f; }\n",
] {
  let parsed = checked_statements(source)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), source
}

## Delegating yield in an async generator reaches an async iterator whose next returns a callable thenable, deferring TS1320 at the operand.
type ThenableIterable = {source: Str, marker: Str}
for row in [
  ThenableIterable(source: "var obj = { [Symbol.asyncIterator]() { return { next() { return { then() {} }; } }; } };\nasync function* g() { yield* obj; }\n", marker: "obj;"),
  ThenableIterable(source: "const iter = { [Symbol.asyncIterator]: () => ({ next: () => ({ then: () => {} }) }) };\nasync function* g() { yield* iter; }\n", marker: "iter;"),
] {
  let parsed = checked_statements(row.source)
  let at = row.source.find(row.marker) ?? -1
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == "TS1320" and parsed.checks[0].span.start == at, row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code != "", row.source } else { assert false, row.source }
}

for source in [
  "var obj = { [Symbol.asyncIterator]() { return { next() { return { then() {} }; } }; } };\nfunction* g() { yield* obj; }\n",
  "var obj = { [Symbol.asyncIterator]() { return { next() { return { then: 1 }; } }; } };\nasync function* g() { yield* obj; }\n",
  "var obj = { [Symbol.asyncIterator]() { return { next() { return { value: 1, done: false }; } }; } };\nasync function* g() { yield* obj; }\n",
  "var plain = { next() { return { then() {} }; } };\nasync function* g() { yield* plain; }\n",
  "async function* g(other) { yield* other; }\n",
  "var obj = { [Symbol.asyncIterator]() { return { next() { return { then() {} }; } }; } };\nasync function* g() { yield* (obj); }\n",
  "var obj = { [Symbol.asyncIterator]() { return { next() { return { then() {} }; } }; } };\nasync function* g() { var obj = { [Symbol.asyncIterator]() { return { next() { return { value: 1, done: false }; } }; } }; yield* obj; }\n",
  "var obj = { [Symbol.asyncIterator]() { return { next() { return { then() {} }; } }; } };\nasync function* g(obj: any) { yield* obj; }\n",
] {
  let parsed = checked_statements(source)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), source
}

## A destructured binding of a union type alias that is not assignable to the satisfies target defers TS1360 at the keyword.
type DestructuredCheck = {source: Str}
for row in [
  DestructuredCheck("type Nested = { type: 'string'; resp: { data: string } } | { type: 'number'; resp: { data: number } };\n{ let resp!: Nested; const { resp: { data }, type } = resp; if (type === 'string') { data satisfies string; } }\n"),
  DestructuredCheck("type U = { kind: 'a'; value: string } | { kind: 'b'; value: number };\nlet u: U = null as any;\nconst { value } = u;\nvalue satisfies string;\n"),
] {
  let parsed = checked_statements(row.source)
  let at = row.source.find("satisfies") ?? -1
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, row.source
  assert parsed.checks[0].code == "TS1360" and parsed.checks[0].span.start == at, row.source
}

for source in [
  "type P = { value: string };\nlet p: P = null as any;\nconst { value } = p;\nvalue satisfies string;\n",
  "type U = { kind: 'a'; value: string } | { kind: 'b'; value: number };\nlet u: U = null as any;\nconst { value } = u;\nvalue satisfies string | number;\n",
  "type U = { kind: 'a'; value: string } | { kind: 'b'; value: number };\nlet u: U = null as any;\nconst { value } = u;\nvalue satisfies unknown;\n",
  "const { value } = source;\nvalue satisfies string;\n",
  "type U = { kind: 'a'; value: string } | { kind: 'b'; value: number };\nlet u: U = null as any;\nconst { value } = u;\nvalue satisfies any;\n",
  "type U = { kind: 'a'; value: string } | { kind: 'b'; value: number };\nlet u: U = null as any;\nconst { value } = u;\nfunction f() { let inner = { kind: 'a', value: 'x' as const }; const { value } = inner; value satisfies string; }\n",
] {
  let parsed = checked_statements(source)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), source
}

## Awaiting a value whose class `then` receiver parameter requires `never` while the value has another type argument defers TS1320 at the await keyword.
pure restricted_promise() -> Str {
  "class EPromise<E, A> {\n  then<B = A, B1 = never>(this: EPromise<never, A>, onfulfilled?: any, onrejected?: any): any { return null as any; }\n}\n"
}
for source in [
  restricted_promise() + "const value: EPromise<number, string> = null as any;\nasync function f() { await value; }\n",
  restricted_promise() + "declare const value: EPromise<boolean, string>;\nasync function f() { await value; }\n",
  restricted_promise() + "declare const value: EPromise<number, string>;\nasync function f() { await (value); }\n",
] {
  let parsed = checked_statements(source)
  let at = source.find("await") ?? -1
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1, source
  assert parsed.checks[0].code == "TS1320" and parsed.checks[0].span.start == at, source
}

for source in [
  restricted_promise() + "const value: EPromise<never, string> = null as any;\nasync function f() { await value; }\n",
  restricted_promise() + "declare const value: EPromise<any, string>;\nasync function f() { await value; }\n",
  "class Plain<E, A> {\n  then(onfulfilled?: any, onrejected?: any): any { return null as any; }\n}\nconst value: Plain<number, string> = null as any;\nasync function f() { await value; }\n",
  "declare const value: Promise<number>;\nasync function f() { await value; }\n",
  restricted_promise() + "declare const value: EPromise<number, string>;\n",
  restricted_promise() + "declare const value: EPromise<number, string>;\nasync function f() { const value = Promise.resolve(1); await value; }\n",
  restricted_promise() + "declare const value: EPromise<number, string>;\nasync function f(value: Promise<number>) { await value; }\n",
] {
  let parsed = checked_statements(source)
  assert parsed.diagnostics.is_empty() and parsed.checks.is_empty(), source
}

## A member decorator whose resolved call signature disagrees with the standard decorator context reports TS1240 for a field or accessor and TS1241 for a method, getter or setter: at the `@` when the arity disagrees and at the decorator expression when an argument type disagrees.
type DecoratorSignature = {source: Str, code: Str, start: Int}
for row in [
  DecoratorSignature(source: "declare function dec(target: any, propertyKey: string): void;\nclass C {\n  @dec method() {}\n}\n", code: "TS1241", start: 75),
  DecoratorSignature(source: "declare function dec(a?: string): void;\nclass C {\n  @dec method() {}\n}\n", code: "TS1241", start: 53),
  DecoratorSignature(source: "namespace N {\n  export function dec(v: any, k: string): void {}\n}\nclass C {\n  @N.dec method() {}\n}\n", code: "TS1241", start: 79),
  DecoratorSignature(source: "declare function dec(a?: string, b?: string): void;\nclass C {\n  @dec foo: string;\n}\n", code: "TS1240", start: 65),
  DecoratorSignature(source: "declare function dec(a: string): void;\nclass C {\n  @dec foo: string;\n}\n", code: "TS1240", start: 52),
  DecoratorSignature(source: "declare function dec(target: any, propertyKey: string): void;\nclass C {\n  @dec prop;\n}\n", code: "TS1240", start: 75),
  DecoratorSignature(source: "declare function dec(a: any, b: any, c: any): void;\nclass C {\n  @dec method() {}\n}\n", code: "TS1241", start: 64),
  DecoratorSignature(source: "declare function dec(a: any, b: any, c: any): void;\nclass C {\n  @dec prop;\n}\n", code: "TS1240", start: 64),
  DecoratorSignature(source: "declare function dec(a: any, b: string): void;\nclass C {\n  @dec accessor a: any;\n}\n", code: "TS1240", start: 60),
  DecoratorSignature(source: "type Dec = (target: any, key: string) => void;\ndeclare const d: Dec;\nclass C {\n  @d x = 1;\n}\n", code: "TS1240", start: 82),
  DecoratorSignature(source: "const dec = (value: any, key: string) => {};\nclass C {\n  @dec method() {}\n}\n", code: "TS1241", start: 58),
  DecoratorSignature(source: "declare function d(): PropertyDecorator;\nclass C {\n  @d() x: number;\n}\n", code: "TS1240", start: 54),
  DecoratorSignature(source: "declare const d: PropertyDecorator;\nclass C {\n  @d x = 1;\n}\n", code: "TS1240", start: 49),
  DecoratorSignature(source: "declare const d: PropertyDecorator;\nclass C {\n  @d method() {}\n}\n", code: "TS1241", start: 49),
  DecoratorSignature(source: "declare const d: MethodDecorator;\nclass C {\n  @d method() {}\n}\n", code: "TS1241", start: 46),
  DecoratorSignature(source: "function filter(handler: any) {\n  return function (target: any, propertyKey: string) {};\n}\nclass C {\n  @filter(1) method() {}\n}\n", code: "TS1241", start: 104),
  DecoratorSignature(source: "declare var dec: (target: any, key: string, desc: any) => void;\nclass C {\n  @dec accessor a: any;\n}\n", code: "TS1240", start: 76),
  DecoratorSignature(source: "namespace N {\n  export function inject(target: any, key: string): void {}\n  export class Person {\n    @inject left: number;\n  }\n}\n", code: "TS1240", start: 103),
  DecoratorSignature(source: "declare function dec(): void;\nclass C {\n  @dec() method() {}\n}\n", code: "TS1241", start: 43),
  DecoratorSignature(source: "declare function dec(...args: [any, any, any]): void;\nclass C {\n  @dec method() {}\n}\n", code: "TS1241", start: 66),
  DecoratorSignature(source: "declare function dec(a: any, b?: string): void;\nclass C {\n  @dec method() {}\n}\n", code: "TS1241", start: 61),
  DecoratorSignature(source: "declare const dec: number;\nclass C {\n  @dec method() {}\n}\n", code: "TS1241", start: 40),
  DecoratorSignature(source: "type Dec = PropertyDecorator;\ndeclare const d: Dec;\nclass C {\n  @d x = 1;\n}\n", code: "TS1240", start: 65),
  DecoratorSignature(source: "declare function d(a: any, b: string, c: string): void;\nclass C {\n  @d method() {}\n}\n", code: "TS1241", start: 68),
  DecoratorSignature(source: "declare const d: (v: any, c: ClassGetterDecoratorContext) => void;\nclass C {\n  @d get g() { return 1; }\n  @d set g(v: number) {}\n}\n", code: "TS1241", start: 107),
] {
  let parsed = checked_statements(row.source)
  let found = decorators.member_decorators(parsed)
  assert found.len() == 1, row.source
  assert found[0].code == row.code and found[0].span.start == row.start, row.source
}
for source in [
  "declare function dec(a: any, b: any): void;\nclass C {\n  @dec get g() { return 1; }\n  @dec set g(v: number) {}\n}\n",
  "declare function Input(bindingPropertyName?: string): any;\nclass FooComponent {\n  @Input foo: string;\n}\n",
  "declare function dec(value: any, context: ClassMethodDecoratorContext): void;\nclass C {\n  @dec method() {}\n}\n",
  "declare const d: any;\nclass C {\n  @d method() {}\n}\n",
  "type Dec = (value: any, context: ClassFieldDecoratorContext) => void;\ndeclare const d: Dec;\nclass C {\n  @d x = 1;\n}\n",
  "const dec = (value: any, context: ClassMethodDecoratorContext) => {};\nclass C {\n  @dec method() {}\n}\n",
  "const dec = (value: any) => {};\nclass C {\n  @dec method() {}\n}\n",
  "declare function dec(...args: any[]): void;\nclass C {\n  @dec method() {}\n}\n",
  "declare function dec<T>(target: T): void;\nclass C {\n  @dec method() {}\n}\n",
  "declare function dec(): (v: any, c: ClassMethodDecoratorContext) => void;\nclass C {\n  @dec() method() {}\n}\n",
  "const dec = () => (v: any, c: ClassMethodDecoratorContext) => {};\nclass C {\n  @dec() method() {}\n}\n",
  "declare function d(a: any): void;\ndeclare function d(a: any, b: any): void;\nclass C {\n  @d method() {}\n}\n",
] {
  let parsed = checked_statements(source)
  assert decorators.member_decorators(parsed).is_empty(), source
}

pure entry_environment() -> environment.Environment {
  let globals = parser.parse(model.Source(id: model.FileId(1), name: "globals.d.ts", text: entry_globals))
  environment.from_parsed([globals])
}

pure entry_checks(text: Str) -> List[model.Diagnostic] {
  parser.parse_checked(model.Source(id: model.FileId(0), name: "statements.ts", text:), global_env: entry_environment()).entry
}

pure tsx_checks(text: Str) -> List[model.Diagnostic] {
  parser.parse_checked(model.Source(id: model.FileId(0), name: "entry.tsx", text:), global_env: entry_environment()).entry
}

pure typed_checks(text: Str) -> List[model.Diagnostic] {
  let globals = parser.parse(model.Source(id: model.FileId(1), name: "globals.d.ts", text: typed_member_globals))
  parser.parse_checked(model.Source(id: model.FileId(0), name: "statements.ts", text:), global_env: environment.from_parsed([globals])).entry
}

## Assigning to a const, function, class, enum, namespace or import binding targets that identifier and reports its kind.
type ImmutableAssignment = {source: Str, code: Str, start: Int}
for row in [
  ImmutableAssignment(source: "const x = 1;\nx = 2;\nexport {};\n", code: "TS2588", start: 13),
  ImmutableAssignment(source: "const x = 1;\nx += 1;\nexport {};\n", code: "TS2588", start: 13),
  ImmutableAssignment(source: "const x = 1;\nx++;\nexport {};\n", code: "TS2588", start: 13),
  ImmutableAssignment(source: "const x = 1;\n++x;\nexport {};\n", code: "TS2588", start: 15),
  ImmutableAssignment(source: "const o = { a: 1 };\no = {};\nexport {};\n", code: "TS2588", start: 20),
  ImmutableAssignment(source: "const x = 1;\nfunction g() { x = 2; }\nexport {};\n", code: "TS2588", start: 28),
  ImmutableAssignment(source: "function f() {}\nf = 1;\nexport {};\n", code: "TS2630", start: 16),
  ImmutableAssignment(source: "class C {}\nC = 1;\nexport {};\n", code: "TS2629", start: 11),
  ImmutableAssignment(source: "enum E { A }\nE = 1;\nexport {};\n", code: "TS2628", start: 13),
  ImmutableAssignment(source: "namespace N { export const x = 1; }\nN = 1;\nexport {};\n", code: "TS2631", start: 36),
  ImmutableAssignment(source: "declare const d: number;\nd = 1;\nexport {};\n", code: "TS2588", start: 25),
  ImmutableAssignment(source: "import x from \"./m\";\nx = 1;\n", code: "TS2632", start: 21),
  ImmutableAssignment(source: "const x = 1;\nfor (const x of [1]) { x = 2; }\nexport {};\n", code: "TS2588", start: 36),
  ImmutableAssignment(source: "const [a] = [1];\na = 2;\nexport {};\n", code: "TS2588", start: 17),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == row.code and found[0].span.start == row.start, row.source
  assert found[0].category == .Semantic, row.source
}
for source in [
  "let x = 1;\nx = 2;\nexport {};\n",
  "var x = 1;\nx = 2;\nexport {};\n",
  "const x = 1;\n{ let x = 2; x = 3; }\nexport {};\n",
  "const x = 1;\nfunction g(x: number) { x = 2; }\nexport {};\n",
  "const o = { a: 1 };\no.a = 2;\nexport {};\n",
  "function f() {}\nconst r = f;\nexport {};\n",
  "const x = 1;\nfunction g(x: number) { return x; }\nexport {};\n",
] {
  assert entry_checks(source).is_empty(), source
}

## Assigning or updating an undeclared identifier reports TS2304 at the target; an escaped identifier is spelled as written.
type UnknownTarget = {source: Str, start: Int, message: Str}
for row in [
  UnknownTarget(source: "b = 2;\n", start: 0, message: "Cannot find name 'b'."),
  UnknownTarget(source: "b += 2;\n", start: 0, message: "Cannot find name 'b'."),
  UnknownTarget(source: "b++;\n", start: 0, message: "Cannot find name 'b'."),
  UnknownTarget(source: "function f() { b = 2; }\n", start: 15, message: "Cannot find name 'b'."),
  UnknownTarget(source: "{ let b = 1; }\nb = 2;\n", start: 15, message: "Cannot find name 'b'."),
  UnknownTarget(source: "const r = (b = 2);\n", start: 11, message: "Cannot find name 'b'."),
  UnknownTarget(source: "const r = \\u{62};\n", start: 10, message: "Cannot find name '\\u{62}'."),
  UnknownTarget(source: "\\u{62} = 2;\n", start: 0, message: "Cannot find name '\\u{62}'."),
  UnknownTarget(source: "\\u{62} += 2;\n", start: 0, message: "Cannot find name '\\u{62}'."),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == "TS2304" and found[0].span.start == row.start and found[0].message == row.message, row.source
}
for source in [
  "let b = 1;\nb = 2;\n",
  "var b = 1;\nb += 2;\nb++;\n",
  "function f(b: number) { b = 2; }\n",
  "function f() { arguments = 1; }\n",
  "this = 1;\n",
] {
  assert entry_checks(source).is_empty(), source
}

## Duplicate type declarations report TS2300 at each name; an enum sharing a name with another type declaration reports TS2567.
type TypeDeclRow = {source: Str, code: Str, starts: List[Int]}
for row in [
  TypeDeclRow(source: "type T = number;\ntype T = string;\nexport {};\n", code: "TS2300", starts: [5, 22]),
  TypeDeclRow(source: "type T = number;\ninterface T {}\nexport {};\n", code: "TS2300", starts: [5, 27]),
  TypeDeclRow(source: "interface T {}\ntype T = number;\nexport {};\n", code: "TS2300", starts: [10, 20]),
  TypeDeclRow(source: "type T = number;\nclass T {}\nexport {};\n", code: "TS2300", starts: [5, 23]),
  TypeDeclRow(source: "type T = number;\nenum T { A }\nexport {};\n", code: "TS2567", starts: [5, 22]),
  TypeDeclRow(source: "interface T {}\nenum T { A }\nexport {};\n", code: "TS2567", starts: [10, 20]),
  TypeDeclRow(source: "class T {}\nenum T { A }\nexport {};\n", code: "TS2567", starts: [6, 16]),
] {
  let found = entry_checks(row.source)
  assert found.len() == row.starts.len(), row.source
  for index in range(found.len()) {
    assert found[index].code == row.code and found[index].span.start == row.starts[index], row.source
  }
}
assert entry_checks("type T = number;\ntype T = string;\nexport {};\n")[0].message == "Duplicate identifier 'T'."
assert entry_checks("type T = number;\nenum T { A }\nexport {};\n")[0].message == "Enum declarations can only merge with namespace or other enum declarations."
for source in [
  "interface T {}\ninterface T {}\nexport {};\n",
  "class T {}\ninterface T {}\nexport {};\n",
  "interface T {}\nclass T {}\nexport {};\n",
  "interface T {}\nnamespace T {}\nexport {};\n",
  "class T {}\nnamespace T {}\nexport {};\n",
  "type T = number;\nnamespace T {}\nexport {};\n",
  "type T = number;\nconst T = 1;\nexport {};\n",
  "type T = number;\nfunction T() {}\nexport {};\n",
  "{ type T = number; }\ntype T = string;\nexport {};\n",
  "{ interface T {} }\ninterface T {}\nexport {};\n",
] {
  assert entry_checks(source).is_empty(), source
}

## A name that only exists as a type reports TS2693 when used as a value.
type TypeOnlyValue = {source: Str, start: Int, message: Str}
for row in [
  TypeOnlyValue(source: "let v = never;\n", start: 8, message: "'never' only refers to a type, but is being used as a value here."),
  TypeOnlyValue(source: "let v = any;\n", start: 8, message: "'any' only refers to a type, but is being used as a value here."),
  TypeOnlyValue(source: "let v = unknown;\n", start: 8, message: "'unknown' only refers to a type, but is being used as a value here."),
  TypeOnlyValue(source: "const r = typeof never;\n", start: 17, message: "'never' only refers to a type, but is being used as a value here."),
  TypeOnlyValue(source: "interface Foo {}\nconst r = Foo;\n", start: 27, message: "'Foo' only refers to a type, but is being used as a value here."),
  TypeOnlyValue(source: "type Alias = number;\nconst r = Alias;\n", start: 31, message: "'Alias' only refers to a type, but is being used as a value here."),
  TypeOnlyValue(source: "interface b {}\nb = 2;\n", start: 15, message: "'b' only refers to a type, but is being used as a value here."),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == "TS2693" and found[0].span.start == row.start and found[0].message == row.message, row.source
}
for source in [
  "const never = 1;\nconst r = never;\n",
  "class C {}\nconst r = C;\n",
  "enum E { A }\nconst r = E;\n",
  "interface I {}\nlet x: I;\n",
  "function f<T>(x: T): T { return x; }\n",
] {
  assert entry_checks(source).is_empty(), source
}

## A type parameter is in scope only inside its generic declaration; elsewhere it reports TS2304, and using it as a value inside the declaration reports TS2693.
type TypeParamRow = {source: Str, code: Str, start: Int}
for row in [
  TypeParamRow(source: "interface Source<out T> { get(): T; }\ninterface Sink { put(v: T): void; }\nexport {};\n", code: "TS2304", start: 62),
  TypeParamRow(source: "type Box<T> = { value: T };\nlet x: T;\nexport {};\n", code: "TS2304", start: 35),
  TypeParamRow(source: "function f<T>(x: T): T { return x; }\nlet y: T;\nexport {};\n", code: "TS2304", start: 44),
  TypeParamRow(source: "class C<T> {}\nlet z: T;\nexport {};\n", code: "TS2304", start: 21),
  TypeParamRow(source: "type F = <U>(x: U) => U;\nlet q: U;\nexport {};\n", code: "TS2304", start: 32),
  TypeParamRow(source: "function f<T>(x: T) { const r = T; }\nexport {};\n", code: "TS2693", start: 32),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == row.code and found[0].span.start == row.start, row.source
}
assert entry_checks("interface Source<out T> { get(): T; }\ninterface Sink { put(v: T): void; }\nexport {};\n")[0].message == "Cannot find name 'T'."
assert entry_checks("function f<T>(x: T) { const r = T; }\nexport {};\n")[0].message == "'T' only refers to a type, but is being used as a value here."
for source in [
  "interface Source<out T> { get(): T; }\ninterface Sink<U> { put(v: U): void; }\nexport {};\n",
  "type F<T> = <U>(x: T) => U;\ninterface A<T> { m<U>(x: T, y: U): U }\nexport {};\n",
  "class B<T> { m<U>(x: T, y: U): U { return y; } }\nconst g = <U,>(u: U): U => u;\nexport {};\n",
  "function f<T>(x: T): T { return x; }\nexport {};\n",
] {
  assert entry_checks(source).is_empty(), source
}

## A JSX component tag names a value: a capitalized tag or the base of a member tag must resolve, while lowercase, dashed and namespaced tags are intrinsic elements.
for row in [
  TypeParamRow(source: "const x = <Card/>;\n", code: "TS2304", start: 11),
  TypeParamRow(source: "const x = <Card.Sub/>;\n", code: "TS2304", start: 11),
  TypeParamRow(source: "const x = <foo.Bar/>;\n", code: "TS2304", start: 11),
  TypeParamRow(source: "const x = <Card></Card>;\n", code: "TS2304", start: 11),
] {
  let found = tsx_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == row.code and found[0].span.start == row.start, row.source
}
assert tsx_checks("const x = <Card/>;\n")[0].message == "Cannot find name 'Card'."
for source in [
  "function Card() {}\nconst x = <Card/>;\n",
  "class Card {}\nconst x = <Card.Sub/>;\n",
  "const foo = { Bar: 1 };\nconst x = <foo.Bar/>;\n",
  "const x = <div/>;\n",
  "const x = <div id=\"a\">text</div>;\n",
  "const x = <svg:path/>;\n",
  "const x = <my-elem/>;\n",
] {
  assert tsx_checks(source).is_empty(), source
}

## JSX attributes check against the declared JSX.IntrinsicElements member types and component props from the same declaration model: literal values, booleans, required props, excess and duplicate attributes report at the attribute or tag name.
pure jsx_checks(text: Str, prefix = "") -> List[model.Diagnostic] {
  let globals = parser.parse(model.Source(id: model.FileId(1), name: "globals.d.ts", text: entry_globals + jsx_attribute_globals))
  let source = model.Source(id: model.FileId(0), name: "entry.tsx", text: prefix + text)
  parser.parse_checked(source, global_env: environment.from_parsed([globals]), templates: globals.ambient_templates, aliases: globals.ambient_aliases).entry
}
type JsxAttributeRow = {source: Str, code: Str, start: Int, ends: Int, message: Str}
for row in [
  JsxAttributeRow(source: "const a = <div id={1} />;\n", code: "TS2322", start: 15, ends: 17, message: "Type '1' is not assignable to type 'string | undefined'."),
  JsxAttributeRow(source: "const a = <div id={null} />;\n", code: "TS2322", start: 15, ends: 17, message: "Type 'null' is not assignable to type 'string | undefined'."),
  JsxAttributeRow(source: "const a = <div className />;\n", code: "TS2322", start: 15, ends: 24, message: "Type 'true' is not assignable to type 'string | undefined'."),
  JsxAttributeRow(source: "const a = <req must={1} />;\n", code: "TS2322", start: 15, ends: 19, message: "Type '1' is not assignable to type 'string'."),
  JsxAttributeRow(source: "const a = <lit kind=\"c\" />;\n", code: "TS2322", start: 15, ends: 19, message: "Type '\"c\"' is not assignable to type '\"a\" | \"b\" | undefined'."),
  JsxAttributeRow(source: "const a = <button onClick=\"x\" />;\n", code: "TS2322", start: 18, ends: 25, message: "Type '\"x\"' is not assignable to type 'function | undefined'."),
  JsxAttributeRow(source: "const a = <button onClick={(e: number) => {}} />;\n", code: "TS2322", start: 18, ends: 25, message: "Type 'function' is not assignable to type 'function | undefined'."),
  JsxAttributeRow(source: "const a = <button onClick={() => {}} disabled=\"yes\" />;\n", code: "TS2322", start: 37, ends: 45, message: "Type '\"yes\"' is not assignable to type 'boolean | undefined'."),
  JsxAttributeRow(source: "const a = <req />;\n", code: "TS2741", start: 11, ends: 14, message: "Property 'must' is missing in type '{}' but required in type '{ ... }'."),
  JsxAttributeRow(source: "const a = <req opt={1} />;\n", code: "TS2741", start: 11, ends: 14, message: "Property 'must' is missing in type '{}' but required in type '{ ... }'."),
  JsxAttributeRow(source: "const a = <req extra=\"y\" must=\"x\" />;\n", code: "TS2322", start: 15, ends: 20, message: "Type '{ ... }' is not assignable to the declared attribute type."),
  JsxAttributeRow(source: "const a = <req must=\"x\" extra=\"y\" />;\n", code: "TS2322", start: 24, ends: 29, message: "Type '{ ... }' is not assignable to the declared attribute type."),
  JsxAttributeRow(source: "const a = <req must=\"x\" opt={1} extra=\"y\" />;\n", code: "TS2322", start: 32, ends: 37, message: "Type '{ ... }' is not assignable to the declared attribute type."),
  JsxAttributeRow(source: "const a = <items items={[1]} />;\n", code: "TS2322", start: 17, ends: 22, message: "Type '1[]' is not assignable to type 'string[]'."),
  JsxAttributeRow(source: "const a = <items />;\n", code: "TS2741", start: 11, ends: 16, message: "Property 'items' is missing in type '{}' but required in type '{ ... }'."),
  JsxAttributeRow(source: "const a = <div {...{ id: 1 }} />;\n", code: "TS2322", start: 11, ends: 14, message: "Type '{{ ... }}' is not assignable to the declared attributes."),
  JsxAttributeRow(source: "const a = <div id=\"a\" id=\"b\" />;\n", code: "TS17001", start: 22, ends: 24, message: "JSX elements cannot have multiple attributes with the same name."),
  JsxAttributeRow(source: "const a = <unknown />;\n", code: "TS2339", start: 10, ends: 11, message: "Property 'unknown' does not exist on type 'JSX.IntrinsicElements'."),
] {
  let found = jsx_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == row.code and found[0].span.start == row.start and found[0].span.end == row.ends and found[0].message == row.message, row.source
}
let jsx_duplicate = jsx_checks("const a = <div id id={1} />;\n")
assert jsx_duplicate.len() == 3 and [item.code for item in jsx_duplicate] == ["TS2322", "TS2322", "TS17001"], "duplicate attribute checks report the value error on each attribute before the duplicate name"
for source in [
  "const a = <div id={undefined} />;\n",
  "const a = <lit kind=\"a\" />;\n",
  "const a = <button onClick={() => {}} disabled />;\n",
  "const a = <req must=\"x\" />;\n",
  "const a = <req must=\"x\" opt={1} />;\n",
  "const a = <items items={[\"a\"]} />;\n",
  "const a = <div {...{ id: \"a\" }} />;\n",
  "const a = <div>{1}</div>;\n",
  "const a = <req must=\"x\"><div /></req>;\n",
] {
  assert jsx_checks(source).is_empty(), source
}
## A component tag checks its attributes against the declared parameter type of the component function.
for row in [
  JsxAttributeRow(source: "const a = <Card title={1} count={1} />;\n", code: "TS2322", start: 241, ends: 246, message: "Type '1' is not assignable to type 'string | undefined'."),
  JsxAttributeRow(source: "const a = <Card title=\"ok\" />;\n", code: "TS2741", start: 236, ends: 240, message: "Property 'count' is missing in type '{}' but required in type '{ ... }'."),
  JsxAttributeRow(source: "const a = <Card noSuch=\"x\" count={1} />;\n", code: "TS2322", start: 241, ends: 247, message: "Type '{ ... }' is not assignable to the declared attribute type."),
  JsxAttributeRow(source: "const a = <Card count=\"x\" />;\n", code: "TS2322", start: 241, ends: 246, message: "Type '\"x\"' is not assignable to type 'number'."),
] {
  let found = jsx_checks(row.source, prefix: jsx_component_prefix)
  assert found.len() == 1, row.source
  assert found[0].code == row.code and found[0].span.start == row.start and found[0].span.end == row.ends and found[0].message == row.message, row.source
}
assert jsx_checks("const a = <Card title=\"ok\" count={1} />;\n", prefix: jsx_component_prefix).is_empty()


## JSX attribute checks record unresolved ops for declared prop shapes the declared scope cannot model and for unmodeled attribute values; modeled declarations record none.
pure jsx_outcome(text: Str, prefix = "") -> parser.ParseOutcome {
  let globals = parser.parse(model.Source(id: model.FileId(1), name: "globals.d.ts", text: entry_globals + jsx_attribute_globals))
  let source = model.Source(id: model.FileId(0), name: "entry.tsx", text: prefix + text)
  parser.parse_checked(source, global_env: environment.from_parsed([globals]), templates: globals.ambient_templates, aliases: globals.ambient_aliases)
}
let modeled_jsx = jsx_outcome("const a = <div id={1} />;\n")
assert modeled_jsx.unresolved.is_empty() and modeled_jsx.entry.len() == 1 and modeled_jsx.entry[0].code == "TS2322", "modeled JSX records no unresolved ops"
let unmodeled_prop = jsx_outcome("const a = <div title=\"x\" />;\n", prefix: "declare global {\n  namespace JSX {\n    interface IntrinsicElements {\n      div: { title: Promise<number> };\n    }\n  }\n}\n")
assert unmodeled_prop.unresolved.len() == 1 and unmodeled_prop.unresolved[0].kind == "jsx-intrinsic-element", "unmodeled prop type records one unresolved op"
assert unmodeled_prop.unresolved[0].reason == "intrinsic element 'div' has unmodeled type: type 'Promise<number>'", unmodeled_prop.unresolved[0].reason
assert unmodeled_prop.entry.is_empty(), "an unmodeled declared prop shape is recorded, not refused"
let unmodeled_value = jsx_outcome("declare function f(): string;\nconst a = <div id={f()} />;\n")
assert unmodeled_value.unresolved.len() == 1 and unmodeled_value.unresolved[0].kind == "jsx-attribute-value", "unmodeled attribute value records one unresolved op"
assert unmodeled_value.entry.is_empty(), "an unmodeled attribute value is recorded, not refused"
assert unmodeled_value.unresolved[0].reason == "attribute 'id' has a value expression the declared checker does not model", unmodeled_value.unresolved[0].reason
assert unmodeled_value.unresolved[0].span == model.Span(start: 45, end: 47)


## A comparison of two non-overlapping literal primitive values reports TS2367 at the left operand start.
for row in [
  ImmutableAssignment(source: "const x = 1; const y = 2;\nconst r = x === y;\n", code: "TS2367", start: 36),
  ImmutableAssignment(source: "const x = 1; const y = 2;\nconst r = x == y;\n", code: "TS2367", start: 36),
  ImmutableAssignment(source: "const x = 1; const y = 2;\nconst r = (x) === y;\n", code: "TS2367", start: 36),
  ImmutableAssignment(source: "const x = 1; const y = 2;\nconst r = (x === y);\n", code: "TS2367", start: 37),
  ImmutableAssignment(source: "const r = 1 === 2;\n", code: "TS2367", start: 10),
  ImmutableAssignment(source: "const s = \"a\"; const t = \"b\";\nconst r = s === t;\n", code: "TS2367", start: 40),
  ImmutableAssignment(source: "const x = 1; const s = \"a\";\nconst r = x === s;\n", code: "TS2367", start: 38),
  ImmutableAssignment(source: "const a = true; const b = false;\nconst r = a === b;\n", code: "TS2367", start: 43),
  ImmutableAssignment(source: "const x = 1;\nconst r = x === 3;\n", code: "TS2367", start: 23),
  ImmutableAssignment(source: "const x: 1 = 1; const y: 2 = 2;\nconst r = x === y;\n", code: "TS2367", start: 42),
  ImmutableAssignment(source: "const x = -1; const y = -2;\nconst r = x === y;\n", code: "TS2367", start: 38),
  ImmutableAssignment(source: "const x = 1; const y = 2;\nif (x === y) {}\n", code: "TS2367", start: 30),
  ImmutableAssignment(source: "const x = 1; const y = 2;\nfunction f() { return x === y; }\n", code: "TS2367", start: 48),
  ImmutableAssignment(source: "const x = 1;\nconst r = x === \"a\" ? 1 : 2;\n", code: "TS2367", start: 23),
  ImmutableAssignment(source: "const x = `a`; const y = `b`;\nconst r = x === y;\n", code: "TS2367", start: 40),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == row.code and found[0].span.start == row.start, row.source
}
let double_compare = entry_checks("const a = 1; const b = 2; const c = 3;\nconst r = a === b || b === c;\n")
assert double_compare.len() == 2 and double_compare[0].span.start == 49 and double_compare[1].span.start == 60
for source in [
  "const a = null; const b = undefined;\nconst r = a === b;\n",
  "const x = 1;\nconst r = x === undefined;\n",
  "const x = 1;\nconst r = x === null;\n",
  "let x = 1; let y = 2;\nconst r = x === y;\n",
  "const x = 1; let y = 2;\nconst r = x === y;\n",
  "const x = 1;\nconst r = x === 1;\n",
  "const x: number = 1; const y = 2;\nconst r = x === y;\n",
  "const x = 1; const y = 2;\nconst r = x < y;\n",
  "const x = 1; const y = 2;\nconst r = x + 1 === y;\n",
  "const x = 1n; const y = 2n;\nconst r = x === y;\n",
  "enum E { A, B }\nconst r = E.A === E.B;\n",
] {
  assert entry_checks(source).is_empty(), source
}

## An identifier used as a value or type name with no declaration or global reports TS2304 at its span.
for row in [
  ImmutableAssignment(source: "const x = 1;\nconst r = missing;\n", code: "TS2304", start: 23),
  ImmutableAssignment(source: "const r = missing + 1;\n", code: "TS2304", start: 10),
  ImmutableAssignment(source: "missing();\n", code: "TS2304", start: 0),
  ImmutableAssignment(source: "missing.foo;\n", code: "TS2304", start: 0),
  ImmutableAssignment(source: "const o = { a: missing };\n", code: "TS2304", start: 15),
  ImmutableAssignment(source: "const r = typeof missing;\n", code: "TS2304", start: 17),
  ImmutableAssignment(source: "const r = missing as number;\n", code: "TS2304", start: 10),
  ImmutableAssignment(source: "const s = `\${missing}`;\n", code: "TS2304", start: 13),
  ImmutableAssignment(source: "function f() { return missing; }\n", code: "TS2304", start: 22),
  ImmutableAssignment(source: "{ const inner = 1; }\ninner;\n", code: "TS2304", start: 21),
  ImmutableAssignment(source: "enum E { A = missing }\n", code: "TS2304", start: 13),
  ImmutableAssignment(source: "type T = Missing;\n", code: "TS2304", start: 9),
  ImmutableAssignment(source: "interface I { x: Missing }\n", code: "TS2304", start: 17),
  ImmutableAssignment(source: "const v: Missing = 1;\n", code: "TS2304", start: 9),
  ImmutableAssignment(source: "function f(x: Missing) {}\n", code: "TS2304", start: 14),
  ImmutableAssignment(source: "const x = 1;\nfunction g(x: number) { return missing(1) + x; }\n", code: "TS2304", start: 44),
  ImmutableAssignment(source: "export { local as alias };\n", code: "TS2304", start: 9),
  ImmutableAssignment(source: "const y = 2;\nconst r = y % xrequire\nexport {};\n", code: "TS2304", start: 27),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == row.code and found[0].span.start == row.start, row.source
}
assert entry_checks("const r = missing;\n")[0].message == "Cannot find name 'missing'."
assert entry_checks("type T = Missing;\n")[0].message == "Cannot find name 'Missing'."
for source in [
  "const missing = 1;\nconst o = { missing };\n",
  "const o = { missing: 1 };\n",
  "function f() { const local = 1; return local; }\n",
  "function f() { return later; }\nlet later = 1;\n",
  "const x = 1;\n{ const x = 2; }\nx;\n",
  "class A { x = 1; m() { return this.x; } }\n",
  "const x = Array;\n",
  "const x = Object.keys({});\n",
  "const x = JSON.stringify(1);\n",
  "const x = Math.max(1, 2);\n",
  "const x = console.log;\n",
  "const x = window;\n",
  "label: for (;;) { break label; }\n",
  "const o = { a: 1 };\no.missing;\n",
] {
  assert entry_checks(source).is_empty(), source
}

## A comma expression whose left operand has no side effects reports TS2695 at the operand start.
type CommaRow = {source: Str, count: Int, starts: List[Int]}
for row in [
  CommaRow("let x = 1, y = 2;\nconst r = (x, y);\nexport {};\n", 1, [29]),
  CommaRow("let x = 1, y = 2;\nconst r = (x + 1, y);\nexport {};\n", 1, [29]),
  CommaRow("const r = (1, 2);\nexport {};\n", 1, [11]),
  CommaRow("let x = 1;\nconst r = (`a\${x}`, 1);\nexport {};\n", 1, [22]),
  CommaRow("let x = 1;\nconst r = (typeof x, 1);\nexport {};\n", 1, [22]),
  CommaRow("let x = 1;\nconst r = (!x, 1);\nexport {};\n", 1, [22]),
  CommaRow("let x = 1;\nconst r = (-x, 1);\nexport {};\n", 1, [22]),
  CommaRow("const r = (function () {}, 1);\nexport {};\n", 1, [11]),
  CommaRow("const r = (class {}, 1);\nexport {};\n", 1, [11]),
  CommaRow("const r = ([1], 2);\nexport {};\n", 1, [11]),
  CommaRow("const r = ({ a: 1 }, 2);\nexport {};\n", 1, [11]),
  CommaRow("let x = 1;\nconst r = (x, 1, 2);\nexport {};\n", 2, [22, 22]),
  CommaRow("let x = 1;\nfor (x, 1; false;) {}\nexport {};\n", 1, [16]),
] {
  let found = entry_checks(row.source)
  assert found.len() == row.count, row.source
  for index in range(found.len()) {
    assert found[index].code == "TS2695" and found[index].span.start == row.starts[index], row.source
    assert found[index].message == "Left side of comma operator is unused and has no side effects.", row.source
  }
}
for source in [
  "function f() { return 1; }\nconst r = (f(), 1);\nexport {};\n",
  "let x = 1, o = { a: 2 };\nconst r = (o.a, 2);\nexport {};\n",
  "let x = 1;\nconst r = (x = 2, 1);\nexport {};\n",
  "let x = 1;\nconst r = (void x, 1);\nexport {};\n",
  "let x = 1;\nconst r = (x as number, 1);\nexport {};\n",
  "let x = 1;\nconst r = (x++, 1);\nexport {};\n",
] {
  assert entry_checks(source).is_empty(), source
}

## Redeclaring a block-scoped binding reports TS2451 and duplicate classes report TS2300 on each declaration.
type DuplicateRow = {source: Str, code: Str, starts: List[Int]}
for row in [
  DuplicateRow(source: "const x = 1;\nconst x = 2;\nexport {};\n", code: "TS2451", starts: [6, 19]),
  DuplicateRow(source: "let x = 1;\nlet x = 2;\nexport {};\n", code: "TS2451", starts: [4, 15]),
  DuplicateRow(source: "declare const d: number;\ndeclare const d: number;\nexport {};\n", code: "TS2451", starts: [14, 39]),
  DuplicateRow(source: "export const e = 1;\nexport const e = 2;\nexport {};\n", code: "TS2451", starts: [13, 33]),
  DuplicateRow(source: "class A {}\nclass A {}\nexport {};\n", code: "TS2300", starts: [6, 17]),
  DuplicateRow(source: "declare class A {}\ndeclare class A {}\nexport {};\n", code: "TS2300", starts: [14, 33]),
] {
  let found = entry_checks(row.source)
  assert found.len() == row.starts.len(), row.source
  for index in range(found.len()) {
    assert found[index].code == row.code and found[index].span.start == row.starts[index], row.source
  }
}
assert entry_checks("const x = 1;\nconst x = 2;\nexport {};\n")[0].message == "Cannot redeclare block-scoped variable 'x'."
assert entry_checks("class A {}\nclass A {}\nexport {};\n")[1].message == "Duplicate identifier 'A'."
## Duplicate function implementations report TS2393 at each name; overload signatures merge, and a function mixed with a block-scoped declaration reports TS2300.
for row in [
  DuplicateRow(source: "function f() {}\nfunction f() {}\nexport {};\n", code: "TS2393", starts: [9, 25]),
  DuplicateRow(source: "async function f() {}\nasync function f() {}\nexport {};\n", code: "TS2393", starts: [15, 37]),
  DuplicateRow(source: "function* f() {}\nfunction* f() {}\nexport {};\n", code: "TS2393", starts: [10, 27]),
  DuplicateRow(source: "function f() {}\nconst f = 1;\nexport {};\n", code: "TS2300", starts: [9, 22]),
  DuplicateRow(source: "let f = 1;\nfunction f() {}\nexport {};\n", code: "TS2300", starts: [4, 20]),
  DuplicateRow(source: "{ function f() {}\nfunction f() {} }\nexport {};\n", code: "TS2393", starts: [11, 27]),
] {
  let found = entry_checks(row.source)
  assert found.len() == row.starts.len(), row.source
  for index in range(found.len()) {
    assert found[index].code == row.code and found[index].span.start == row.starts[index], row.source
  }
}
assert entry_checks("function f() {}\nfunction f() {}\nexport {};\n")[0].message == "Duplicate function implementation."
for row in [
  DuplicateRow(source: "function f(a: number): number;\nfunction f(a: string): string;\nfunction f(a: any) { return a; }\nfunction f(a: number): number;\nfunction f(a: string): string;\nfunction f(a: any) { return a; }\nexport {};\n", code: "TS2393", starts: [9, 40, 71, 104, 135, 166]),
  DuplicateRow(source: "function f(a: number): void;\nconst f = 1;\nexport {};\n", code: "TS2300", starts: [9, 35]),
] {
  let found = entry_checks(row.source)
  assert found.len() == row.starts.len(), row.source
  for index in range(found.len()) {
    assert found[index].code == row.code and found[index].span.start == row.starts[index], row.source
  }
}
for source in [
  "function f(a: number): void;\nfunction f(a: any) {}\nexport {};\n",
  "function f(a: number): void;\nfunction f(a: string): void;\nfunction f(a: any) {}\nexport {};\n",
] {
  assert entry_checks(source).is_empty(), source
}
for source in [
  "function f(a: number): void;\nfunction f(a: any) {}\nexport {};\n",
  "function f(a: number): void;\nfunction f(a: string): void;\nfunction f(a: any) {}\nexport {};\n",
  "function f() {}\nconst g = 1;\nexport {};\n",
  "function f() {}\nnamespace f {}\nexport {};\n",
  "function f() {}\ninterface f {}\nexport {};\n",
  "function f() {}\ntype f = number;\nexport {};\n",
  "function f() {}\nexport {};\n",
] {
  assert entry_checks(source).is_empty(), source
}
for source in [
  "let x = 1;\n{ const x = 2; }\nexport {};\n",
  "{ let x = 1; }\n{ let x = 2; }\nexport {};\n",
  "var a = 1;\nvar a = 2;\nexport {};\n",
  "class A {}\n{ class A {} }\nexport {};\n",
  "const x = 1;\nfunction g() { const x = 2; }\nexport {};\n",
  "let x = 1;\nfor (let x = 0; x < 1; x++) {}\nexport {};\n",
  "const o = 1;\nnamespace N { export const o = 2; }\nexport {};\n",
  "class A {}\nnamespace A { export const x = 1; }\nexport {};\n",
  "interface A { x: number }\nclass A {}\nexport {};\n",
  "declare namespace A { const x: number; }\ndeclare namespace B { const x: number; }\nexport {};\n",
] {
  assert entry_checks(source).is_empty(), source
}

## An unresolved name within tsc's spelling distance of a visible or global name reports TS2552 with the suggestion; otherwise TS2304.
type SuggestionRow = {source: Str, code: Str, start: Int, message: Str}
for row in [
  SuggestionRow(source: "const count = 1;\nconst x = cuont;\n", code: "TS2552", start: 27, message: "Cannot find name 'cuont'. Did you mean 'count'?"),
  SuggestionRow(source: "const value = 1;\nconst x = vallue;\n", code: "TS2552", start: 27, message: "Cannot find name 'vallue'. Did you mean 'value'?"),
  SuggestionRow(source: "const value = 1;\nconst x = val;\n", code: "TS2552", start: 27, message: "Cannot find name 'val'. Did you mean 'eval'?"),
  SuggestionRow(source: "const result = 1;\nconst x = resu;\n", code: "TS2304", start: 28, message: "Cannot find name 'resu'."),
  SuggestionRow(source: "let x: Strng;\n", code: "TS2552", start: 7, message: "Cannot find name 'Strng'. Did you mean 'String'?"),
  SuggestionRow(source: "let x: numbr;\n", code: "TS2552", start: 7, message: "Cannot find name 'numbr'. Did you mean 'number'?"),
  SuggestionRow(source: "type Count = number;\nlet x: Cuont;\n", code: "TS2552", start: 28, message: "Cannot find name 'Cuont'. Did you mean 'Count'?"),
  SuggestionRow(source: "function helper() {}\nhelperr;\n", code: "TS2552", start: 21, message: "Cannot find name 'helperr'. Did you mean 'helper'?"),
  SuggestionRow(source: "let x: function;\n", code: "TS2552", start: 7, message: "Cannot find name 'function'. Did you mean 'Function'?"),
  SuggestionRow(source: "let x: export;\n", code: "TS2552", start: 7, message: "Cannot find name 'export'. Did you mean 'Report'?"),
  SuggestionRow(source: "declare const g: numberof;\n", code: "TS2552", start: 17, message: "Cannot find name 'numberof'. Did you mean 'number'?"),
  SuggestionRow(source: "let x: unknownout;\n", code: "TS2304", start: 7, message: "Cannot find name 'unknownout'."),
  SuggestionRow(source: "let x: unknow;\n", code: "TS2304", start: 7, message: "Cannot find name 'unknow'."),
  SuggestionRow(source: "let x: anyy;\n", code: "TS2304", start: 7, message: "Cannot find name 'anyy'."),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == row.code and found[0].span.start == row.start and found[0].message == row.message, row.source
}
for source in [
  "const count = 1;\nfunction f() { return count; }\n",
  "function f(param: number) { return param; }\n",
  "class Box {}\nconst b: Box = new Box();\n",
  "import { thing } from './m';\nconst x = thing;\n",
  "let ok: number = 1;\nlet s: string = 'a';\n",
] {
  assert entry_checks(source).is_empty(), source
}

## Deleting a required property reports TS2790 at the operand span; optional, array and cast operands are accepted.
type DeleteRow = {source: Str, start: Int}
for row in [
  DeleteRow("const o = { a: 1, b: \"s\" };\nconst r = delete o.a;\n", 45),
  DeleteRow("const o = { a: 1 };\nconst r = delete o[\"a\"];\n", 37),
  DeleteRow("const o = { a: 1 };\ndelete (o).a;\n", 27),
  DeleteRow("const o: { a: number } = { a: 1 };\ndelete o.a;\n", 42),
  DeleteRow("declare const o: { a?: number; b: number };\ndelete o.b;\n", 51),
  DeleteRow("declare const o: { a?: number; b: number };\ndelete o[\"b\"];\n", 51),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == "TS2790" and found[0].span.start == row.start, row.source
  assert found[0].message == "The operand of a 'delete' operator must be optional.", row.source
}
for source in [
  "const o: { a?: number } = {};\ndelete o.a;\n",
  "declare const o: { a?: number };\ndelete o.a;\n",
  "const arr = [1, 2];\ndelete arr[0];\n",
  "const o = { a: 1 };\ndelete (o as any).a;\n",
] {
  assert entry_checks(source).is_empty(), source
}

## A bare return or yield whose declared type rejects undefined reports TS2322 at the keyword.
type ReturnRow = {source: Str, start: Int, message: Str}
for row in [
  ReturnRow(source: "function f(): number { return; }\n", start: 23, message: "Type 'undefined' is not assignable to type 'number'."),
  ReturnRow(source: "function f(): number { return\n1; }\n", start: 23, message: "Type 'undefined' is not assignable to type 'number'."),
  ReturnRow(source: "function f(): number | string { return; }\n", start: 32, message: "Type 'undefined' is not assignable to type 'string | number'."),
  ReturnRow(source: "function f(): boolean | number { return; }\n", start: 33, message: "Type 'undefined' is not assignable to type 'number | boolean'."),
  ReturnRow(source: "function f(): number | null { return; }\n", start: 30, message: "Type 'undefined' is not assignable to type 'number | null'."),
  ReturnRow(source: "function f(): never { return; }\n", start: 22, message: "Type 'undefined' is not assignable to type 'never'."),
  ReturnRow(source: "class C { m(): number { return; } }\n", start: 24, message: "Type 'undefined' is not assignable to type 'number'."),
  ReturnRow(source: "class C { m(): this { return; } }\n", start: 22, message: "Type 'undefined' is not assignable to type 'this'."),
  ReturnRow(source: "class C { m(): this { return\n this; } }\n", start: 22, message: "Type 'undefined' is not assignable to type 'this'."),
  ReturnRow(source: "const f = (): number => { return; };\n", start: 26, message: "Type 'undefined' is not assignable to type 'number'."),
  ReturnRow(source: "function* g(): Generator<number> { yield; }\n", start: 35, message: "Type 'undefined' is not assignable to type 'number'."),
  ReturnRow(source: "function* g(): Generator<number> { yield\n1; }\n", start: 35, message: "Type 'undefined' is not assignable to type 'number'."),
  ReturnRow(source: "interface Foo {}\nfunction f(): Foo { return; }\n", start: 37, message: "Type 'undefined' is not assignable to type 'Foo'."),
  ReturnRow(source: "function f<T>(): T { return; }\n", start: 21, message: "Type 'undefined' is not assignable to type 'T'."),
  ReturnRow(source: "const inst = (function f<T>(x: T): T { return ; });\n", start: 39, message: "Type 'undefined' is not assignable to type 'T'."),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == "TS2322" and found[0].span.start == row.start and found[0].message == row.message, row.source
}
for source in [
  "function f(): number | undefined { return; }\n",
  "function f(): void { return; }\n",
  "function f(): any { return; }\n",
  "function f(): undefined { return; }\n",
  "function f(): number | void { return; }\n",
  "function f(): unknown { return; }\n",
  "function f(): number { return 1; }\n",
  "function* g(): Generator<number | undefined> { yield; }\n",
  "function f(): number { function g(): 1 { return 1; } return 1; }\n",
] {
  assert entry_checks(source).is_empty(), source
}

## A class field with neither type nor initializer reports TS7008 at its name.
type FieldRow = {source: Str, start: Int, name: Str}
for row in [
  FieldRow(source: "class C { x; }\n", start: 10, name: "x"),
  FieldRow(source: "class C { private x; }\n", start: 18, name: "x"),
  FieldRow(source: "class C { static x; }\n", start: 17, name: "x"),
  FieldRow(source: "class C { readonly x; }\n", start: 19, name: "x"),
  FieldRow(source: "class C { accessor x; }\n", start: 19, name: "x"),
  FieldRow(source: "class C { #x; }\n", start: 10, name: "#x"),
  FieldRow(source: "class C { x?; }\n", start: 10, name: "x"),
  FieldRow(source: "class C {\n  private\n  secret = \"s\";\n}\n", start: 12, name: "private"),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == "TS7008" and found[0].span.start == row.start, row.source
  assert found[0].message == f"Member '{row.name}' implicitly has an 'any' type.", row.source
}
for source in [
  "class C { x = 1; }\n",
  "class C { x = undefined; }\n",
  "class C { x = null; }\n",
  "class C { x: number; }\n",
  "class C { x!: number; }\n",
  "class C { name?: string; }\n",
  "class C { get x() { return 1; } }\n",
  "class C { static { } }\n",
  "class C { constructor(public x: number) {} }\n",
] {
  assert entry_checks(source).is_empty(), source
}

## A function with a declared return type and an empty body reports TS2355 at the annotation.
type ReturnMissingRow = {source: Str, start: Int}
for row in [
  ReturnMissingRow("function f(): number {}\n", 14),
  ReturnMissingRow("function f(): string { }\n", 14),
  ReturnMissingRow("function f(): number { const x = 1; }\n", 14),
  ReturnMissingRow("function f(): number | undefined {}\n", 14),
  ReturnMissingRow("function f(): string | boolean {}\n", 14),
  ReturnMissingRow("function f(): Promise<number> {}\n", 14),
  ReturnMissingRow("class C { m(): number {} }\n", 15),
  ReturnMissingRow("const f = (): number => { const x = 1; };\n", 14),
  ReturnMissingRow("export default function main(): number { void 1; }\n", 32),
  ReturnMissingRow("async function f(): Promise<number> {}\n", 20),
  ReturnMissingRow("function isNum(v: unknown): v is number {}\n", 28),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == "TS2355" and found[0].span.start == row.start, row.source
  assert found[0].message == "A function whose declared type is neither 'undefined', 'void', nor 'any' must return a value.", row.source
}
{
  let found = entry_checks("function f(): number { function g(): number {} }\n")
  assert found.len() == 2 and found[0].span.start == 14 and found[1].span.start == 37, "nested missing returns"
}
for source in [
  "function f(): void {}\n",
  "function f(): any {}\n",
  "function f(): undefined {}\n",
  "function f(): never {}\n",
  "function f(): number | void {}\n",
  "function f(): number | any {}\n",
  "function f(): number { return 1; }\n",
  "function f(): number { throw new Error('x'); }\n",
  "function assertNum(v: unknown): asserts v is number { throw new Error('n'); }\n",
  "function assertNum(v: unknown): asserts v is number {}\n",
  "function f(): number { if (Math.random() > 0.5) { return 1; } return 2; }\n",
  "const f = (): number => 1;\n",
  "function f() {}\n",
  "function* g(): Generator<number> {}\n",
] {
  assert entry_checks(source).is_empty(), source
}

## Duplicate class members report TS2300 at each name; method implementations report TS2393; getter and setter pairs are allowed.
type MemberRow = {source: Str, code: Str, starts: List[Int]}
for row in [
  MemberRow(source: "class C { m() {} m() {} }\n", code: "TS2393", starts: [10, 17]),
  MemberRow(source: "class C { x = 1; x = 2; }\n", code: "TS2300", starts: [10, 17]),
  MemberRow(source: "class C { m() {} get m(): number { return 1 } }\n", code: "TS2300", starts: [10, 21]),
  MemberRow(source: "class C { m() {} set m(x: number) {} }\n", code: "TS2300", starts: [10, 21]),
  MemberRow(source: "class C { get v(): number { return 1 } get v(): number { return 2 } }\n", code: "TS2300", starts: [14, 43]),
  MemberRow(source: "class C { id: number = 1; value(a: number): number { return a } get value(): number { return 1 } set value(v: number) {} }\n", code: "TS2300", starts: [26, 68, 101]),
] {
  let found = entry_checks(row.source)
  assert found.len() == row.starts.len(), row.source
  for index in range(found.len()) {
    assert found[index].code == row.code and found[index].span.start == row.starts[index], row.source
  }
}
assert entry_checks("class C { m() {} m() {} }\n")[0].message == "Duplicate function implementation."
assert entry_checks("class C { x = 1; x = 2; }\n")[0].message == "Duplicate identifier 'x'."
for source in [
  "class C { get v(): number { return 1 } set v(x: number) {} }\n",
  "class C { static x = 1; x = 2; }\n",
  "class C { m(): void; m(): void; m(): void {} }\n",
  "class C { a = 1; b = 2; }\n",
] {
  assert entry_checks(source).is_empty(), source
}


## An exported variable declaration or class method parameter without a type annotation or initializer reports TS7005 or TS7006 at its name; contextual and annotated forms stay clean.
type ImplicitRow = {source: Str, code: Str, start: Int, name: Str}
for row in [
  ImplicitRow(source: "export let counter;\n", code: "TS7005", start: 11, name: "counter"),
  ImplicitRow(source: "export var v;\n", code: "TS7005", start: 11, name: "v"),
  ImplicitRow(source: "class C { m(x) { return x; } }\n", code: "TS7006", start: 12, name: "x"),
  ImplicitRow(source: "class C { constructor(x) {} }\n", code: "TS7006", start: 22, name: "x"),
  ImplicitRow(source: "class C { set v(x) {} }\n", code: "TS7006", start: 16, name: "x"),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == row.code and found[0].span.start == row.start, row.source
  let label = if row.code == "TS7005" { "Variable" } else { "Parameter" }
  assert found[0].message == f"{label} '{row.name}' implicitly has an 'any' type.", row.source
}
let pair = entry_checks("export let a, b;\n")
assert pair.len() == 2 and pair[0].code == "TS7005" and pair[0].span.start == 11 and pair[1].span.start == 14, "each untyped exported declarator reports TS7005"
for source in [
  "let counter;\n",
  "export let typed: any;\n",
  "export let typed: number = 1;\n",
  "export let started = 1;\n",
  "export const fixed = 1;\n",
  "class C { m(x: number): number { return x; } }\n",
  "class C { m(x = 1) { return x; } }\n",
  "class C { m() { const xs = [1]; return xs.map((x) => x + 1); } }\n",
] {
  assert entry_checks(source).is_empty(), source
}


## A const enum member initializer that is not a constant expression reports TS2474 at the initializer, before any unresolved-name diagnostic at the same position.
let enum_bad = entry_checks("const enum E { A = symbol }\n")
assert enum_bad.len() == 2 and enum_bad[0].code == "TS2474" and enum_bad[0].span.start == 19, "the const enum member reports TS2474"
assert enum_bad[0].message == "const enum member initializers must be constant expressions."
assert enum_bad[1].code == "TS2552" and enum_bad[1].span.start == 19
for source in [
  "const enum E { A = 1 << 2, B = A + 1, C = \"s\" }\n",
  "const X = 1;\nconst enum E { A = X }\n",
  "enum E { A = symbol }\n",
] {
  let found = entry_checks(source)
  assert [item for item in found if item.code == "TS2474"].is_empty(), source
}

## An unresolved shorthand property reports TS18004; a resolved shorthand stays clean.
type ShorthandRow = {source: Str, start: Int, name: Str}
for row in [
  ShorthandRow(source: "const o = { a };\n", start: 12, name: "a"),
  ShorthandRow(source: "let o = {};\n({ a } = o);\n", start: 15, name: "a"),
  ShorthandRow(source: "for ({ a, b } of [{ a: 1, b: 2 }]) {}\n", start: 7, name: "a"),
  ShorthandRow(source: "for ({ a, b } of [{ a: 1, b: 2 }]) {}\n", start: 10, name: "b"),
] {
  let found = [item for item in entry_checks(row.source) if item.span.start == row.start]
  assert found.len() == 1 and found[0].code == "TS18004", row.source
  assert found[0].message == f"No value exists in scope for the shorthand property '{row.name}'. Either declare one or provide an initializer.", row.source
}
for source in [
  "const a = 1;\nconst o = { a };\n",
  "const { a } = { a: 1 };\n",
  "const o = { a: 1 };\n",
] {
  assert [item for item in entry_checks(source) if item.code == "TS18004"].is_empty(), source
}

## A break that crosses a function boundary is an entry check diagnostic sorted with other entry checks.
let jump_after = entry_checks("function flow(x: from): number {\n  break;\n  return x;\n}\n")
assert jump_after.len() == 2 and jump_after[0].code == "TS2304" and jump_after[1].code == "TS1107", "earlier entry diagnostics sort before TS1107"
assert jump_after[1].message == "Jump target cannot cross function boundary."
assert jump_after[1].span.start == 35
assert entry_checks("while (1) { break; }\n").is_empty()

## Unresolved node globals report tsc's install-@types/node diagnostic; other unresolved names keep TS2304 or TS2552.
let require_bad = entry_checks("const b = require;\n")
assert require_bad.len() == 1 and require_bad[0].code == "TS2591" and require_bad[0].span.start == 10
assert require_bad[0].message == "Cannot find name 'require'. Do you need to install type definitions for node? Try `npm i --save-dev @types/node` and then add 'node' to the types field in your tsconfig."
let process_bad = entry_checks("process.exit(1);\n")
assert process_bad.len() == 1 and process_bad[0].code == "TS2591" and process_bad[0].span.start == 0
let module_type = entry_checks("let m: module;\n")
assert module_type.len() == 1 and module_type[0].code == "TS2591" and module_type[0].span.start == 7
assert entry_checks("let x: number = 1;\n").is_empty()

print "expression statements pass"


## A `this.<name>` or `super.<name>` access inside a class resolves against the class and its locally declared bases; a missing member reports TS2339 at the member name.
type ClassMemberRow = {source: Str, start: Int, message: Str}
for row in [
  ClassMemberRow(source: "class C { m() { return this.missing; } }\n", start: 28, message: "Property 'missing' does not exist on type 'C'."),
  ClassMemberRow(source: "class C { static s() { return this.missing; } }\n", start: 35, message: "Property 'missing' does not exist on type 'typeof C'."),
  ClassMemberRow(source: "class B { m(): void {} }\nclass D extends B { n() { return super.nope(); } }\n", start: 64, message: "Property 'nope' does not exist on type 'B'."),
  ClassMemberRow(source: "class B { static m() {} }\nclass D extends B { static n() { return super.nope; } }\n", start: 72, message: "Property 'nope' does not exist on type 'typeof B'."),
  ClassMemberRow(source: "class G<T> { m() { return this.nope; } }\n", start: 31, message: "Property 'nope' does not exist on type 'G<T>'."),
  ClassMemberRow(source: "class B<T> { v!: T; }\nclass D extends B<number> { n() { return super.nope; } }\n", start: 69, message: "Property 'nope' does not exist on type 'B<number>'."),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == "TS2339" and found[0].span.start == row.start and found[0].message == row.message, row.source
}
for source in [
  "class C { x = 1; m(): number { return this.x; } }\n",
  "class C { constructor(readonly id: number) {} m() { return this.id; } }\n",
  "class C { #count = 0; m() { return this.#count; } }\n",
  "class B { m(): void {} }\nclass D extends B { n() { return super.m(); } }\n",
  "class A { m() {} }\nclass B extends A { n() { return this.m; } }\n",
  "declare class Base {}\nclass D extends Base { m() { return this.nope; } }\n",
] {
  assert entry_checks(source).is_empty(), source
}

## A missing class member with a close declared name suggests it as TS2551; a nested this.<field>.<member> access checks against the declared field type, resolving array interface members and their suggestions from the declaration environment.
type MemberSuggestionRow = {source: Str, code: Str, start: Int, message: Str}
for row in [
  MemberSuggestionRow(source: "class C { count = 1; m() { return this.coun; } }\n", code: "TS2551", start: 39, message: "Property 'coun' does not exist on type 'C'. Did you mean 'count'?"),
  MemberSuggestionRow(source: "class Counter {\n  #count = 0;\n  bump(): number {\n    this.count += 1;\n    return this.#count;\n  }\n}\n", code: "TS2551", start: 58, message: "Property 'count' does not exist on type 'Counter'. Did you mean '#count'?"),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == row.code and found[0].span.start == row.start and found[0].message == row.message, row.source
}
let array_globals = parser.parse(model.Source(id: model.FileId(1), name: "globals.d.ts", text: entry_globals + "interface Array<T> { length: number; with(index: number, value: T): Array<T>; }\n"))
let array_env = environment.from_parsed([array_globals])
let chain_wrong = parser.parse_checked(model.Source(id: model.FileId(0), name: "statements.ts", text: "class Store<T> {\n  private items: T[] = [];\n  add(item: T): this {\n    this.items.switch(item);\n    return this;\n  }\n}\n"), global_env: array_env).entry
assert chain_wrong.len() == 1 and chain_wrong[0].code == "TS2551" and chain_wrong[0].span.start == 82 and chain_wrong[0].span.end == 88, "nested receiver member checks against the declared array interface"
assert chain_wrong[0].message == "Property 'switch' does not exist on type 'T[]'. Did you mean 'with'?"
let chain_ok = parser.parse_checked(model.Source(id: model.FileId(0), name: "statements.ts", text: "class Store<T> {\n  private items: T[] = [];\n  add(item: T): this {\n    this.items.with(0, item);\n    return this;\n  }\n}\n"), global_env: array_env).entry
assert chain_ok.is_empty()

## Declared Object and Function members are allowed on class instances and constructors.
let member_env = environment.from_parsed([parser.parse(model.Source(id: model.FileId(1), name: "globals.d.ts", text: member_globals))])
let member_clean = parser.parse_checked(model.Source(id: model.FileId(0), name: "statements.ts", text: "class C { m() { return this.toString(); } static s() { return this.apply; } }\n"), global_env: member_env).entry
assert member_clean.is_empty(), "declared Object and Function members resolve on class instances and constructors"
let member_missing = parser.parse_checked(model.Source(id: model.FileId(0), name: "statements.ts", text: "class C { m() { return this.nope; } }\n"), global_env: member_env).entry
assert member_missing.len() == 1 and member_missing[0].code == "TS2339"

## An overload signature incompatible with its implementation signature reports TS2394 at the overload name.
type OverloadRow = {start: Int, source: Str}
for row in [
  OverloadRow(9, "function f(a: number): number;\nfunction f(a: number): string { return \"\"; }\n"),
  OverloadRow(9, "function f(a: number): void;\nfunction f(a: number, b: number): void {}\n"),
  OverloadRow(9, "function f(a?: number): void;\nfunction f(a: number): void {}\n"),
  OverloadRow(9, "function f(...xs: string[]): void;\nfunction f(x: number): void {}\n"),
  OverloadRow(9, "function cfg(a: number): number;\nfunction cfg(a: string): string;\nfunction cfg(a: number | string): | string {\n  return a;\n}\n"),
] {
  let found = [item for item in entry_checks(row.source) if item.code == "TS2394"]
  assert found.len() == 1 and found[0].span.start == row.start, row.source
  assert found[0].message == "This overload signature is not compatible with its implementation signature.", row.source
}
for source in [
  "function f(a: number): number;\nfunction f(a: string): string;\nfunction f(a: any): any { return a; }\n",
  "function f(a: number): number;\nfunction f(a: number | string): number | string { return a; }\n",
  "function f<T>(x: T): T;\nfunction f(x: number): number { return x; }\n",
  "function f(...xs: number[]): void;\nfunction f(x: number): void {}\n",
  "function f(a: number, b: string): void;\nfunction f(a: number): void {}\n",
  "function f(a: number): number;\nfunction f(a: string): stringreadonly;\nfunction f(a: number | string): number | string { return a; }\n",
] {
  assert [item for item in entry_checks(source) if item.code == "TS2394"].is_empty(), source
}


## Destructured parameter and variable patterns take their element and property types from the annotation, and member reads on typed receivers check the declared interface members.
type PatternMemberRow = {source: Str, start: Int, message: Str}
for row in [
  PatternMemberRow(source: "function d([first, tail]: number[]): number { return first + tail.length; }\n", start: 66, message: "Property 'length' does not exist on type 'number'."),
  PatternMemberRow(source: "function d({ p }: { p: number }) { return p.length; }\n", start: 44, message: "Property 'length' does not exist on type 'number'."),
  PatternMemberRow(source: "function d([a, b]: [string, number]) { return b.length; }\n", start: 48, message: "Property 'length' does not exist on type 'number'."),
  PatternMemberRow(source: "function d([a]: readonly number[]): number { return a.length; }\n", start: 54, message: "Property 'length' does not exist on type 'number'."),
  PatternMemberRow(source: "function d([first, ...tail]: number[]): number { return tail.nope + first; }\n", start: 61, message: "Property 'nope' does not exist on type 'number[]'."),
  PatternMemberRow(source: "function d({ s }: { s: string }) { return s.nope; }\n", start: 44, message: "Property 'nope' does not exist on type 'string'."),
  PatternMemberRow(source: "function d(x: number) { return x.length; }\n", start: 33, message: "Property 'length' does not exist on type 'number'."),
  PatternMemberRow(source: "function d(x: string) { return x.nope; }\n", start: 33, message: "Property 'nope' does not exist on type 'string'."),
  PatternMemberRow(source: "function d(x: boolean) { return x.length; }\n", start: 34, message: "Property 'length' does not exist on type 'boolean'."),
  PatternMemberRow(source: "function d(x: number[]) { return x.nope; }\n", start: 35, message: "Property 'nope' does not exist on type 'number[]'."),
  PatternMemberRow(source: "function d(x: [number, string]) { return x.nope; }\n", start: 43, message: "Property 'nope' does not exist on type '[number, string]'."),
  PatternMemberRow(source: "function d(x: readonly number[]) { return x.nope; }\n", start: 44, message: "Property 'nope' does not exist on type 'readonly number[]'."),
  PatternMemberRow(source: "let y: number = 1;\ny.length;\n", start: 21, message: "Property 'length' does not exist on type 'number'."),
  PatternMemberRow(source: "function d(x: Person) { return x.missing; }\n", start: 33, message: "Property 'missing' does not exist on type 'Person'."),
  PatternMemberRow(source: "const { s }: { s: string } = { s: \"a\" };\ns.nope;\n", start: 43, message: "Property 'nope' does not exist on type 'string'."),
] {
  let found = typed_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == "TS2339" and found[0].span.start == row.start and found[0].message == row.message, row.source
}
for source in [
  "function d([first, ...tail]: number[]): number { return tail.length + first; }\n",
  "function d(x: number) { return x.toFixed(1); }\n",
  "function d(x: number) { return x.toString(); }\n",
  "function d(x: string) { return x.slice(1); }\n",
  "function d(x: string) { return x.length; }\n",
  "function d(x: number[]) { return x.length; }\n",
  "function d(x: unknown) { return x.anything; }\n",
  "function d(x: any) { return x.anything; }\n",
  "function d(x: Person) { return x.age + x.name.length; }\n",
  "function d(x: Loose) { return x.anything; }\n",
  "declare class Base { m(): void; }\nclass D extends Base { n() { return this.anything; } }\n",
] {
  assert typed_checks(source).is_empty(), source
}


## Destructuring an object literal checks each pattern property against the literal's shape and recurses into nested patterns.
type LiteralPatternRow = {source: Str, start: Int, message: Str}
for row in [
  LiteralPatternRow(source: "const { w } = { z: 1 };\n", start: 8, message: "Property 'w' does not exist on type '{ z: number; }'."),
  LiteralPatternRow(source: "const { a: { accessor: deep } } = { a: { b: 1 } };\n", start: 13, message: "Property 'accessor' does not exist on type '{ b: number; }'."),
  LiteralPatternRow(source: "for (const { a, b } of [{ a: 1, this: 2 }]) { const s = a + b; }\n", start: 16, message: "Property 'b' does not exist on type '{ a: number; this: number; }'."),
  LiteralPatternRow(source: "const { a: { b: { c } } } = { a: { b: { d: \"x\" } } };\n", start: 18, message: "Property 'c' does not exist on type '{ d: string; }'."),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == "TS2339" and found[0].span.start == row.start and found[0].message == row.message, row.source
}
for source in [
  "const { a } = { a: 1, b: \"s\" };\n",
  "const { a: { b } } = { a: { b: 1 } };\n",
  "const { a = 1 } = { a: 2 };\n",
  "const value = 1;\nconst { a } = { a: value, b: 2 };\n",
  "declare const source: { a: number };\nconst { a } = source;\n",
  "for (const { a } of [{ a: 1 }]) {}\n",
  "const [x] = [1, 2];\n",
] {
  assert entry_checks(source).is_empty(), source
}


## A missing class or typed-receiver member within tsc's spelling distance reports TS2551 with the suggestion, including private `#` names.
type SuggestionMemberRow = {source: Str, start: Int, message: Str}
for row in [
  SuggestionMemberRow(source: "class C { #count = 0; m() { return this.count; } }\n", start: 40, message: "Property 'count' does not exist on type 'C'. Did you mean '#count'?"),
  SuggestionMemberRow(source: "class D { value = 1; m() { return this.valeu; } }\n", start: 39, message: "Property 'valeu' does not exist on type 'D'. Did you mean 'value'?"),
  SuggestionMemberRow(source: "class E { static value = 1; static m() { return this.valeu; } }\n", start: 53, message: "Property 'valeu' does not exist on type 'typeof E'. Did you mean 'value'?"),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == "TS2551" and found[0].span.start == row.start and found[0].message == row.message, row.source
}
for row in [
  SuggestionMemberRow(source: "function d(x: number) { return x.toFixe(1); }\n", start: 33, message: "Property 'toFixe' does not exist on type 'number'. Did you mean 'toFixed'?"),
  SuggestionMemberRow(source: "function d(x: string) { return x.slic(1); }\n", start: 33, message: "Property 'slic' does not exist on type 'string'. Did you mean 'slice'?"),
] {
  let found = typed_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == "TS2551" and found[0].span.start == row.start and found[0].message == row.message, row.source
}


## Array destructuring over a source whose type is known to be non-iterable reports TS2488 at the array pattern, recursing into nested array patterns; iterable sources stay clean.
type IterableRow = {source: Str, start: Int, message: Str}
for row in [
  IterableRow(source: "const [a] = 1;\n", start: 6, message: "Type '1' must have a '[Symbol.iterator]()' method that returns an iterator."),
  IterableRow(source: "const [a] = true;\n", start: 6, message: "Type 'true' must have a '[Symbol.iterator]()' method that returns an iterator."),
  IterableRow(source: "const [a] = undefined;\n", start: 6, message: "Type 'undefined' must have a '[Symbol.iterator]()' method that returns an iterator."),
  IterableRow(source: "const [[a]] = [1];\n", start: 7, message: "Type 'number' must have a '[Symbol.iterator]()' method that returns an iterator."),
  IterableRow(source: "function d([a]: number) { return a; }\n", start: 11, message: "Type 'number' must have a '[Symbol.iterator]()' method that returns an iterator."),
  IterableRow(source: "function d([a]: unknown) { return a; }\n", start: 11, message: "Type 'unknown' must have a '[Symbol.iterator]()' method that returns an iterator."),
  IterableRow(source: "function d([[a]]: number) { return a; }\n", start: 11, message: "Type 'number' must have a '[Symbol.iterator]()' method that returns an iterator."),
  IterableRow(source: "function d([[a]]: number[]) { return a; }\n", start: 12, message: "Type 'number' must have a '[Symbol.iterator]()' method that returns an iterator."),
  IterableRow(source: "for (const [x] of 1) {}\n", start: 11, message: "Type '1' must have a '[Symbol.iterator]()' method that returns an iterator."),
  IterableRow(source: "function d([[a]]: readonly number[]) { return a; }\n", start: 12, message: "Type 'number' must have a '[Symbol.iterator]()' method that returns an iterator."),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == "TS2488" and found[0].span.start == row.start and found[0].message == row.message, row.source
}
for source in [
  "const [a] = \"ab\";\n",
  "const [a] = [1, 2];\n",
  "const [a, b] = [1, 2];\n",
  "const [a] = [1] as unknown as number[];\n",
  "function d([a]: string) { return a; }\n",
  "function d([a]: number[]) { return a; }\n",
  "function d([a]: any) { return a; }\n",
  "function d([[a]]: number[][]) { return a; }\n",
  "for (const [x] of [1]) {}\n",
  "for (const [x] of \"ab\") {}\n",
  "const { a } = { a: 1 };\n",
] {
  assert entry_checks(source).is_empty(), source
}


## A member with an `override` modifier reports TS4113 at its name when the locally declared base class, its bases, or neither declares that member; external or unknown bases stay silent.
type OverrideRow = {source: Str, start: Int}
for row in [
  OverrideRow("class Base { m(): void {} }\nclass D extends Base { override nope(): void {} }\n", 60),
  OverrideRow("class Base { static t(): void {} }\nclass D extends Base { static override u(): void {} }\n", 74),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == "TS4113" and found[0].span.start == row.start, row.source
  assert found[0].message == "This member cannot have an 'override' modifier because it is not declared in the base class 'Base'.", row.source
}
for source in [
  "class Base { m(): void {} }\nclass D extends Base { override m(): void {} }\n",
  "class Base { m(): void {} }\nclass Mid extends Base { x = 1; }\nclass D extends Mid { override m(): void {} }\n",
  "declare class Ext { m(): void; }\nclass D extends Ext { override m(): void {} }\n",
] {
  assert entry_checks(source).is_empty(), source
}
for item in entry_checks("class D extends Missing { override m(): void {} }\n") { assert item.code != "TS4113" }

## A get accessor whose body has no return reports TS2378 at its name, in object literals and classes; a return or a throw keeps it quiet.
type GetterRow = {source: Str, start: Int, needs: Bool}
for row in [
  GetterRow("const o = { get v(): number {} };\n", 16, true),
  GetterRow("const o = { get v() {} };\n", 16, false),
  GetterRow("class C { get v(): number {} }\n", 14, true),
  GetterRow("const o = { get v(): number { 1; }, set v(x: number) {} };\n", 16, true),
] {
  let found = entry_checks(row.source)
  assert found.len() == (if row.needs { 2 } else { 1 }), row.source
  assert found[0].code == "TS2378" and found[0].span.start == row.start, row.source
  assert found[0].message == "A 'get' accessor must return a value.", row.source
  if row.needs { assert found[1].code == "TS2355", row.source }
}
for source in [
  "const o = { get v(): number { return 1; } };\n",
  "const o = { get v(): number { throw 1; } };\n",
  "const o = { get v(): number { return; } };\n",
  "class C { get v(): number { return 1; } }\n",
  "class C { get v(): number { throw 1; } }\n",
  "const o = { set v(x: number) {} };\n",
] {
  let found = entry_checks(source)
  for item in found { assert item.code != "TS2378", source }
}

## An element access whose index type cannot name a member reports TS7053 at the receiver with the receiver display; arrays and strings report TS7015 at a non-numeric index and unusable index types report TS2538.
type ElementAccessRow = {source: Str, code: Str, start: Int, message: Str}
for row in [
  ElementAccessRow(source: "const o = { a: 1, b: \"s\" };\nconst r = o[\"z\"];\n", code: "TS7053", start: 38, message: "Element implicitly has an 'any' type because expression of type '\"z\"' can't be used to index type '{ a: number; b: string; }'.\n  Property 'z' does not exist on type '{ a: number; b: string; }'."),
  ElementAccessRow(source: "const o = { a: 1 };\nconst r = o[0];\n", code: "TS7053", start: 30, message: "Element implicitly has an 'any' type because expression of type '0' can't be used to index type '{ a: number; }'.\n  Property '0' does not exist on type '{ a: number; }'."),
  ElementAccessRow(source: "const o = { a: 1 };\nconst x = 1;\nconst r = o[x];\n", code: "TS7053", start: 43, message: "Element implicitly has an 'any' type because expression of type '1' can't be used to index type '{ a: number; }'.\n  Property '1' does not exist on type '{ a: number; }'."),
  ElementAccessRow(source: "function f(o: { a: number }) { return o[\"z\"]; }\n", code: "TS7053", start: 38, message: "Element implicitly has an 'any' type because expression of type '\"z\"' can't be used to index type '{ a: number; }'.\n  Property 'z' does not exist on type '{ a: number; }'."),
  ElementAccessRow(source: "function f(o: { a: number }, k: string) { return o[k]; }\n", code: "TS7053", start: 49, message: "Element implicitly has an 'any' type because expression of type 'string' can't be used to index type '{ a: number; }'.\n  No index signature with a parameter of type 'string' was found on type '{ a: number; }'."),
  ElementAccessRow(source: "function f(o: { a: number }, k: number) { return o[k]; }\n", code: "TS7053", start: 49, message: "Element implicitly has an 'any' type because expression of type 'number' can't be used to index type '{ a: number; }'.\n  No index signature with a parameter of type 'number' was found on type '{ a: number; }'."),
  ElementAccessRow(source: "const o = { a: 1 };\nconst r = o?.[\"z\"];\n", code: "TS7053", start: 30, message: "Element implicitly has an 'any' type because expression of type '\"z\"' can't be used to index type '{ a: number; }'.\n  Property 'z' does not exist on type '{ a: number; }'."),
  ElementAccessRow(source: "const n = 1;\nconst r = n[\"x\"];\n", code: "TS7053", start: 23, message: "Element implicitly has an 'any' type because expression of type '\"x\"' can't be used to index type 'Number'.\n  Property 'x' does not exist on type 'Number'."),
  ElementAccessRow(source: "const b = true;\nconst r = b[0];\n", code: "TS7053", start: 26, message: "Element implicitly has an 'any' type because expression of type '0' can't be used to index type 'Boolean'.\n  Property '0' does not exist on type 'Boolean'."),
  ElementAccessRow(source: "class Box { constructor(public v: number) {} }\nconst r = new Box(1)[\"w\"];\n", code: "TS7053", start: 57, message: "Element implicitly has an 'any' type because expression of type '\"w\"' can't be used to index type 'Box'.\n  Property 'w' does not exist on type 'Box'."),
  ElementAccessRow(source: "const a = [1, 2, 3];\nconst r = a[\"x\"];\n", code: "TS7015", start: 33, message: "Element implicitly has an 'any' type because index expression is not of type 'number'."),
  ElementAccessRow(source: "const s = \"abc\";\nconst r = s[\"x\"];\n", code: "TS7015", start: 29, message: "Element implicitly has an 'any' type because index expression is not of type 'number'."),
  ElementAccessRow(source: "const a = [1, 2, 3];\nlet k: string = \"x\";\nconst r = a[k];\n", code: "TS7015", start: 54, message: "Element implicitly has an 'any' type because index expression is not of type 'number'."),
  ElementAccessRow(source: "const o = { a: 1 };\nconst r = o[true];\n", code: "TS2538", start: 32, message: "Type 'true' cannot be used as an index type."),
  ElementAccessRow(source: "const o = { a: 1 };\nconst r = o[null];\n", code: "TS2538", start: 32, message: "Type 'null' cannot be used as an index type."),
  ElementAccessRow(source: "function f(o: { a: number }, k: boolean) { return o[k]; }\n", code: "TS2538", start: 52, message: "Type 'boolean' cannot be used as an index type."),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == row.code and found[0].span.start == row.start and found[0].message == row.message, row.source
}
for source in [
  "const o = { a: 1 };\nconst r = o[\"a\"];\n",
  "const o = { a: 1, b: 2 };\nconst r = o[\"a\" as \"a\" | \"b\"];\n",
  "const a = [1, 2, 3];\nconst r = a[0];\n",
  "const a = [1, 2, 3];\nconst r = a[\"0\"];\n",
  "const a = [1, 2, 3];\nconst r = a[\"length\"];\n",
  "const s = \"abc\";\nconst r = s[0];\n",
  "const s = \"abc\";\nconst r = s[\"length\"];\n",
  "const s = \"abc\";\nconst r = s[\"0\"];\n",
  "const o = { a: 1 };\nconst r = o?.[\"a\"];\n",
  "const a = [1, 2];\nconst r = a?.[1];\n",
  "class Box { v: number = 1; }\nconst r = new Box()[\"v\"];\n",
] {
  assert entry_checks(source).is_empty(), source
}

## A return value whose widened type is not assignable to the declared return annotation reports TS2322 at the return keyword; `this` returns use the enclosing class display.
type ReturnValueRow = {source: Str, start: Int, message: Str}
for row in [
  ReturnValueRow(source: "class W { m(): string { return this; } }\n", start: 24, message: "Type 'this' is not assignable to type 'string'.\n  Type 'W' is not assignable to type 'string'."),
  ReturnValueRow(source: "class W3<T> { m(): string { return this; } }\n", start: 28, message: "Type 'this' is not assignable to type 'string'.\n  Type 'W3<T>' is not assignable to type 'string'."),
  ReturnValueRow(source: "class W2 { static m(): string { return this; } }\n", start: 32, message: "Type 'typeof W2' is not assignable to type 'string'."),
  ReturnValueRow(source: "function f(): string { return 1; }\n", start: 23, message: "Type 'number' is not assignable to type 'string'."),
  ReturnValueRow(source: "function f(): 1 { return 2; }\n", start: 18, message: "Type '2' is not assignable to type '1'."),
  ReturnValueRow(source: "function f(): \"a\" | \"b\" { return \"c\"; }\n", start: 26, message: "Type '\"c\"' is not assignable to type '\"a\" | \"b\"'."),
  ReturnValueRow(source: "function f(): number { return null; }\n", start: 23, message: "Type 'null' is not assignable to type 'number'."),
  ReturnValueRow(source: "function f(): boolean | number { return \"s\"; }\n", start: 33, message: "Type 'string' is not assignable to type 'number | boolean'."),
  ReturnValueRow(source: "const x = 1;\nfunction f(): string { return x; }\n", start: 36, message: "Type 'number' is not assignable to type 'string'."),
  ReturnValueRow(source: "function f(): void { return 1; }\n", start: 21, message: "Type 'number' is not assignable to type 'void'."),
  ReturnValueRow(source: "class C { v: number = 1; m(): string { return this.v; } }\n", start: 39, message: "Type 'number' is not assignable to type 'string'."),
  ReturnValueRow(source: "function f(): number { return `x`; }\n", start: 23, message: "Type 'string' is not assignable to type 'number'."),
] {
  let found = entry_checks(row.source)
  assert found.len() == 1, row.source
  assert found[0].code == "TS2322" and found[0].span.start == row.start and found[0].message == row.message, row.source
}
for source in [
  "class W { constructor(public name: string) {} m(): string { return this.name; } }\n",
  "class C { v: number = 1; m(): number { return this.v; } }\n",
  "class W { m(): this { return this; } }\n",
  "class W { static m(): object { return this; } }\n",
  "function f(): string { return \"ok\"; }\n",
  "function f(): number { return 1 + 2; }\n",
  "function f(): string { return `x\${1}`; }\n",
  "function f(): number | string { const v: number | string = 1; return v; }\n",
  "function f(): string { const s = \"v\"; return s; }\n",
  "function f(): boolean { const ok = true; return ok; }\n",
  "function f(n: number): number { return n; }\n",
  "function* g(): Generator<number> { return 1; }\n",
] {
  assert entry_checks(source).is_empty(), source
}

## A named generic type reference with the wrong number of written type arguments reports TS2314 at the type name; an empty argument list also keeps its TS1099 which sorts after it.
type GenericArityRow = {source: Str, code: Str, start: Int, ends: Int, message: Str}
for row in [
  GenericArityRow(source: "let a: Promise;", code: "TS2314", start: 7, ends: 14, message: "Generic type 'Promise<T>' requires 1 type argument(s)."),
  GenericArityRow(source: "let a: Promise<number>;", code: "", start: 0, ends: 0, message: ""),
  GenericArityRow(source: "function* g(): Generator<number> { yield 1; }\nlet x: Generator;\n", code: "TS2314", start: 53, ends: 62, message: "Generic type 'Generator<T>' requires 1 type argument(s)."),
  GenericArityRow(source: "interface Store<K, V> { k: K; v: V }\nlet s: Store<number>;\n", code: "TS2314", start: 44, ends: 49, message: "Generic type 'Store<K, V>' requires 2 type argument(s)."),
  GenericArityRow(source: "interface Store<K, V> { k: K; v: V }\nlet s: Store<number, string>;\n", code: "", start: 0, ends: 0, message: ""),
  GenericArityRow(source: "interface Plain { x: number }\nlet p: Plain;\n", code: "", start: 0, ends: 0, message: ""),
  GenericArityRow(source: "interface Box<K extends Promise<number>, V> { k: K; v: V }\nlet b: Box<Promise<number>>;\n", code: "TS2314", start: 66, ends: 69, message: "Generic type 'Box<K, V>' requires 2 type argument(s)."),
  GenericArityRow(source: "function g<Promise>(x: Promise): Promise { return x; }\n", code: "", start: 0, ends: 0, message: ""),
  GenericArityRow(source: "interface Promise {}\nlet p: Promise;\n", code: "", start: 0, ends: 0, message: ""),
] {
  let found = entry_checks(row.source)
  if row.code == "" { assert found.is_empty(), row.source } else {
    assert found.len() == 1, row.source
    assert found[0].code == row.code and found[0].span.start == row.start and found[0].span.end == row.ends and found[0].message == row.message, row.source
  }
}
let arity_empty = entry_checks("function f(): Promise<> { throw 1; }\n")
assert arity_empty.len() == 1 and arity_empty[0].code == "TS2314" and arity_empty[0].span.start == 14, "a generic reference with an empty type argument list reports TS2314 at the name while TS1099 stays the deferred grammar check"
let arity_empty_parsed = parser.parse_checked(model.Source(id: model.FileId(0), name: "statements.ts", text: "function f(): Promise<> { throw 1; }\n"), global_env: entry_environment())
assert arity_empty_parsed.parsed.checks.len() == 1 and arity_empty_parsed.parsed.checks[0].code == "TS1099" and arity_empty_parsed.parsed.checks[0].span.start == 21, "the empty type argument list remains the deferred TS1099 grammar check"
let arity_globals = parser.parse(model.Source(id: model.FileId(1), name: "globals.d.ts", text: "interface Promise<T> {}\ninterface Box<T> { value: T }\ninterface Plain { x: number }\n"))
let arity_env = environment.from_parsed([arity_globals])
assert arity_env.type_generics.get("Promise") == Ok("T") and arity_env.type_generics.get("Box") == Ok("T"), "from_parsed records generic interface parameter names"
var arity_plain_missing = false
if let Err(_) = arity_env.type_generics.get("Plain") { arity_plain_missing = true }
assert arity_plain_missing, "a non-generic declaration has no generic display"
let arity_scan = environment.scan([model.Source(id: model.FileId(2), name: "lib.d.ts", text: "interface Map<K, V> { get(k: K): V; }\ninterface Box<in T> { value: T; }\ninterface Plain {}\n")])
var plain_missing = false
if let Err(_) = arity_scan.type_generics.get("Plain") { plain_missing = true }
assert arity_scan.type_generics.get("Map") == Ok("K, V") and arity_scan.type_generics.get("Box") == Ok("T") and plain_missing, "scan reads generic parameter names from declaration text"
assert arity_scan.type_required.get("Map") == Ok(2) and arity_scan.type_required.get("Box") == Ok(1), "scan counts required type parameters"
assert arity_scan.type_constraints.get("Box") == Ok([""]) and arity_scan.type_constraints.get("Map") == Ok(["", ""]), "scan records each generic parameter's constraint text, empty without one"
let cons_scan = environment.scan([model.Source(id: model.FileId(2), name: "cons.d.ts", text: "interface Limits<T extends number> { value: T }\ninterface Shape<T extends object> {}\n")])
assert cons_scan.type_constraints.get("Limits") == Ok(["number"]) and cons_scan.type_constraints.get("Shape") == Ok(["object"]), "scan reads a simple extends constraint"
let cons_globals = parser.parse(model.Source(id: model.FileId(3), name: "cons.d.ts", text: "interface Limits<T extends number> { value: T }\n"))
let cons_env = environment.from_parsed([cons_globals])
assert cons_env.type_constraints.get("Limits") == Ok(["number"]), "from_parsed records a declared type parameter's constraint"
let opt_globals = parser.parse(model.Source(id: model.FileId(3), name: "opt.d.ts", text: "interface Def<T, U = string> { t: T; u: U }\ninterface AllOpt<T = number> { t: T }\n"))
let opt_env = environment.from_parsed([opt_globals])
assert opt_env.type_required.get("Def") == Ok(1) and opt_env.type_required.get("AllOpt") == Ok(0), "from_parsed counts required type parameters"
let opt_bare = parser.parse_checked(model.Source(id: model.FileId(0), name: "entry.ts", text: "let a: Def;\n"), global_env: opt_env).entry
assert opt_bare.len() == 1 and opt_bare[0].code == "TS2707" and opt_bare[0].span == model.Span(start: 7, end: 10), "a generic with a default requires between its required and total type arguments"
assert opt_bare[0].message == "Generic type 'Def<T, U>' requires between 1 and 2 type arguments."
let opt_many = parser.parse_checked(model.Source(id: model.FileId(0), name: "entry.ts", text: "let a: Def<string, number, boolean>;\n"), global_env: opt_env).entry
assert opt_many.len() == 1 and opt_many[0].code == "TS2707" and opt_many[0].message == "Generic type 'Def<T, U>' requires between 1 and 2 type arguments.", "too many type arguments for a partial generic report TS2707"
for source in [
  "let a: Def<string>;\n",
  "let a: Def<string, number>;\n",
  "let a: AllOpt;\n",
  "let a: AllOpt<number>;\n",
] {
  assert parser.parse_checked(model.Source(id: model.FileId(0), name: "entry.ts", text: source), global_env: opt_env).entry.is_empty(), source
}
