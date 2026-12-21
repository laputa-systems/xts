use src.core.model
use src.emit.printer
use src.parser.parser

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "accessors.ts", text:))
}

pure emitted(text: Str) -> Str {
  let result = printer.emit(parse(text), false)
  if let Ok(output) = result { output.code } else { "emit error" }
}

pure first_code(text: Str) -> Str {
  let found = parse(text).diagnostics
  if found.is_empty() { "none" } else { found[0].code }
}

type Row = {source: Str, code: Str}

## Object-literal accessors, local class declarations, class expressions and async function expression statements emit what Microsoft 7.1.2 emits for them (each row was compared with tsc after collapsing whitespace): accessor keys of every kind, `get` and `set` as ordinary names, classes in function bodies, arrows, blocks and switch cases, and classes in expression positions.
for row in [
  Row(source: "const o = { get a() { return 1; }, set a(v) { this._a = v; } };\nexport {};\n", code: "const o = { get a() { return 1; }, set a(v) { this._a = v; } };\nexport {};"),
  Row(source: "const o = { get a(): number { return 1; }, set a(v: number) { this._a = v; } };\nexport {};\n", code: "const o = { get a() { return 1; }, set a(v) { this._a = v; } };\nexport {};"),
  Row(source: "const o = { get \"q-r\"() { return 1; }, set \"q-r\"(v) {} };\nexport {};\n", code: "const o = { get \"q-r\"() { return 1; }, set \"q-r\"(v) { } };\nexport {};"),
  Row(source: "const o = { get 1() { return 1; }, set 1(v) {} };\nexport {};\n", code: "const o = { get 1() { return 1; }, set 1(v) { } };\nexport {};"),
  Row(source: "const o = { get [k]() { return 1; }, set [k](v) {} };\nexport {};\n", code: "const o = { get [k]() { return 1; }, set [k](v) { } };\nexport {};"),
  Row(source: "const o = { get default() { return 1; }, set class(v) {} };\nexport {};\n", code: "const o = { get default() { return 1; }, set class(v) { } };\nexport {};"),
  Row(source: "const o = { get a() { return super.x; } };\nexport {};\n", code: "const o = { get a() { return super.x; } };\nexport {};"),
  Row(source: "const o = { get\na() { return 1; } };\nexport {};\n", code: "const o = { get a() { return 1; } };\nexport {};"),
  Row(source: "const o = { ...p, get a() { return 1; }, b: 2 };\nexport {};\n", code: "const o = { ...p, get a() { return 1; }, b: 2 };\nexport {};"),
  Row(source: "const o = { get: 1, set: 2 };\nexport {};\n", code: "const o = { get: 1, set: 2 };\nexport {};"),
  Row(source: "const get = 1, set = 2; const o = { get, set };\nexport {};\n", code: "const get = 1, set = 2;\nconst o = { get, set };\nexport {};"),
  Row(source: "const o = { get() { return 1; }, set(v) {} };\nexport {};\n", code: "const o = { get() { return 1; }, set(v) { } };\nexport {};"),
  Row(source: "const o = { get: function () { return 1; } };\nexport {};\n", code: "const o = { get: function() { return 1; } };\nexport {};"),
  Row(source: "function f() { class C { m() { return 1; } } return new C(); }\nexport {};\n", code: "function f() { class C { m() { return 1; } } return new C(); }\nexport {};"),
  Row(source: "function f() { class C extends B { static s = 1; constructor() { super(); } get x() { return 1; } } return C; }\nexport {};\n", code: "function f() { class C extends B { static s = 1; constructor() { super(); } get x() { return 1; } } return C; }\nexport {};"),
  Row(source: "const f = () => { class C<T> implements I { x: T; } return C; };\nexport {};\n", code: "const f = () => { class C { x; } return C; };\nexport {};"),
  Row(source: "function f() { { class C {} } switch (x) { case 1: class D {} break; } }\nexport {};\n", code: "function f() { { class C { } } switch (x) { case 1: class D { } break; } }\nexport {};"),
  Row(source: "const C = class {};\nexport {};\n", code: "const C = class { };\nexport {};"),
  Row(source: "const C = class N extends B { static s = 1; };\nexport {};\n", code: "const C = class N extends B { static s = 1; };\nexport {};"),
  Row(source: "const C = class { [k] = 1; static [j] = 2; };\nexport {};\n", code: "const C = class { [k] = 1; static [j] = 2; };\nexport {};"),
  Row(source: "const x = new (class {})();\nexport {};\n", code: "const x = new (class { })();\nexport {};"),
  Row(source: "const o = { c: class {} };\nexport {};\n", code: "const o = { c: class { } };\nexport {};"),
  Row(source: "f(class {}, class B {});\nexport {};\n", code: "f(class { }, class B { });\nexport {};"),
  Row(source: "const x = (class {}).name;\nexport {};\n", code: "const x = (class { }).name;\nexport {};"),
  Row(source: "(async function () {});\nexport {};\n", code: "(async function() { });\nexport {};"),
  Row(source: "function f() { (async function () {}); async function h() {} }\nexport {};\n", code: "function f() { (async function() { }); async function h() { } }\nexport {};"),
  Row(source: "const o = { get async() { return 1; } };\nexport {};\n", code: "const o = { get async() { return 1; } };\nexport {};"),
] {
  assert parse(row.source).diagnostics.is_empty(), row.source
  assert emitted(row.source) == row.code, row.source
}

## Accessor shapes, repeated or colliding keys, class forms and generator or asserted function expressions that tsc accepts or reports under other codes fail closed rather than emit.
for source in [
  "const o = { get a() { return 1; }, get a() { return 2; } };\nexport {};\n",
  "const o = { get a() { return 1; }, a: 1 };\nexport {};\n",
  "const o = { a: 1, get a() { return 1; } };\nexport {};\n",
  "const o = { a() {}, set a(v) {} };\nexport {};\n",
  "const o = { set a(v?) {} };\nexport {};\n",
  "const o = { set a(...v) {} };\nexport {};\n",
  "const o = { set a(v = 1) {} };\nexport {};\n",
  "const o = { set a(v): void {} };\nexport {};\n",
  "const o = { get a<T>() { return 1; } };\nexport {};\n",
  "function f() { class C {} class C {} }\nexport {};\n",
  "function f() { class C { #p = 1; } }\nexport {};\n",
  "function f() { class C { static { } } }\nexport {};\n",
  "function f() { abstract class C {} }\nexport {};\n",
  "const x = (class {} as any).x;\nexport {};\n",
  "(function* () {});\nexport {};\n",
  "(function* () {} as any)();\nexport {};\n",
  "(async function () {} as any)();\nexport {};\n",
  "function f() { function* g() {} }\nexport {};\n",
] {
  assert parse(source).diagnostics.is_empty() == false or emitted(source) == "emit error", source
}

## The first diagnostic matches tsc's code for a getter with parameters, a setter without exactly one, and a class declaration as an embedded or labeled statement.
for row in [
  Row(source: "const o = { get a(x) { return 1; } };\nexport {};\n", code: "TS1054"),
  Row(source: "const o = { set a() {} };\nexport {};\n", code: "TS1049"),
  Row(source: "const o = { set a(x, y) {} };\nexport {};\n", code: "TS1049"),
  Row(source: "if (1) class A {}\nexport {};\n", code: "TS1156"),
  Row(source: "while (1) class A {}\nexport {};\n", code: "TS1156"),
  Row(source: "a: class A {}\nexport {};\n", code: "TS1344"),
  Row(source: "if (1) class {}\nexport {};\n", code: "TS1156"),
  Row(source: "if (1) class extends B {}\nexport {};\n", code: "TS1156"),
] {
  assert first_code(row.source) == row.code, row.source
}
print "accessors pass"
