use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.program

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "constructions.ts", text:))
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

## A `new` expression takes any member expression as its callee (`new a.b(x)`, `new a[b]()`, `new (f())()`, `new new a()()`) and keeps the parentheses it was written with, as tsc does. An arrow function with a block body may be the value of an object property.
type Printed = {source: Str, code: Str}
for row in [
  Printed(source: "new a.b(x);\nexport {};\n", code: "new a.b(x);\nexport {};"),
  Printed(source: "new a.b.c<T>(x);\nexport {};\n", code: "new a.b.c(x);\nexport {};"),
  Printed(source: "new (f())();\nexport {};\n", code: "new (f())();\nexport {};"),
  Printed(source: "new a[b]();\nexport {};\n", code: "new a[b]();\nexport {};"),
  Printed(source: "new a.b;\nexport {};\n", code: "new a.b;\nexport {};"),
  Printed(source: "new a.b<T>;\nexport {};\n", code: "new a.b;\nexport {};"),
  Printed(source: "new a!.b();\nexport {};\n", code: "new a.b();\nexport {};"),
  Printed(source: "new a!();\nexport {};\n", code: "new a();\nexport {};"),
  Printed(source: "new (a.b)();\nexport {};\n", code: "new (a.b)();\nexport {};"),
  Printed(source: "new (a, b)();\nexport {};\n", code: "new (a, b)();\nexport {};"),
  Printed(source: "new this();\nexport {};\n", code: "new this();\nexport {};"),
  Printed(source: "new this.x();\nexport {};\n", code: "new this.x();\nexport {};"),
  Printed(source: "new function () {}();\nexport {};\n", code: "new function () { }();\nexport {};"),
  Printed(source: "new a.b().c.d();\nexport {};\n", code: "new a.b().c.d();\nexport {};"),
  Printed(source: "new new a.b()();\nexport {};\n", code: "new new a.b()();\nexport {};"),
  Printed(source: "new a.b()();\nexport {};\n", code: "new a.b()();\nexport {};"),
  Printed(source: "new a.b(x)(y);\nexport {};\n", code: "new a.b(x)(y);\nexport {};"),
  Printed(source: "new a.b<T>(x).c<U>(y);\nexport {};\n", code: "new a.b(x).c(y);\nexport {};"),
  Printed(source: "new [1, 2]();\nexport {};\n", code: "new [1, 2]();\nexport {};"),
  Printed(source: "new {}();\nexport {};\n", code: "new {}();\nexport {};"),
  Printed(source: "new 'a'();\nexport {};\n", code: "new 'a'();\nexport {};"),
  Printed(source: "new 1();\nexport {};\n", code: "new 1();\nexport {};"),
  Printed(source: "new a\n.b();\nexport {};\n", code: "new a.b();\nexport {};"),
  Printed(source: "new\na();\nexport {};\n", code: "new a();\nexport {};"),
  Printed(source: "new /re/();\nexport {};\n", code: "new /re/();\nexport {};"),
  Printed(source: "new a.b!;\nexport {};\n", code: "new a.b;\nexport {};"),
  Printed(source: "async function f() { await new a.b(); }\nexport {};\n", code: "async function f() { await new a.b(); }\nexport {};"),
  Printed(source: "x = new a.b();\nexport {};\n", code: "x = new a.b();\nexport {};"),
  Printed(source: "new a.b(...c);\nexport {};\n", code: "new a.b(...c);\nexport {};"),
  Printed(source: "new new a;\nexport {};\n", code: "new (new a);\nexport {};"),
  Printed(source: "new a['b'].c(1);\nexport {};\n", code: "new a['b'].c(1);\nexport {};"),
  Printed(source: "new a.b(1)<T>;\nexport {};\n", code: "new a.b(1);\nexport {};"),
  Printed(source: "const o = new a.b(1, 2);\nexport {};\n", code: "const o = new a.b(1, 2);\nexport {};"),
  Printed(source: "new (a?.b)();\nexport {};\n", code: "new (a?.b)();\nexport {};"),
  Printed(source: "new a.b\n(1);\nexport {};\n", code: "new a.b(1);\nexport {};"),
  Printed(source: "new a.b<T>\n(1);\nexport {};\n", code: "new a.b(1);\nexport {};"),
  Printed(source: "class C { m() { return new this.constructor(); } }\nexport {};\n", code: "class C { m() { return new this.constructor(); } }\nexport {};"),
  Printed(source: "new Intl.DateTimeFormat('en').format(1);\nexport {};\n", code: "new Intl.DateTimeFormat('en').format(1);\nexport {};"),
  Printed(source: "new crypto.DigestStream('SHA-256');\nexport {};\n", code: "new crypto.DigestStream('SHA-256');\nexport {};"),
  Printed(source: "new (a.b())();\nexport {};\n", code: "new (a.b())();\nexport {};"),
  Printed(source: "new a(b)(c)(d);\nexport {};\n", code: "new a(b)(c)(d);\nexport {};"),
  Printed(source: "new new new a;\nexport {};\n", code: "new (new (new a));\nexport {};"),
  Printed(source: "new a.b.c.d.e(1);\nexport {};\n", code: "new a.b.c.d.e(1);\nexport {};"),
  Printed(source: "f(new a.b(1), new c.d);\nexport {};\n", code: "f(new a.b(1), new c.d);\nexport {};"),
  Printed(source: "new a.b(function () { });\nexport {};\n", code: "new a.b(function () { });\nexport {};"),
  Printed(source: "new a.b!.c();\nexport {};\n", code: "new a.b.c();\nexport {};"),
  Printed(source: "x = new a + b;\nexport {};\n", code: "x = new a + b;\nexport {};"),
  Printed(source: "x = new a < b;\nexport {};\n", code: "x = new a < b;\nexport {};"),
  Printed(source: "x = new a.b ?? c;\nexport {};\n", code: "x = new a.b ?? c;\nexport {};"),
  Printed(source: "x = new a.b || c;\nexport {};\n", code: "x = new a.b || c;\nexport {};"),
  Printed(source: "x = new a.b instanceof c;\nexport {};\n", code: "x = new a.b instanceof c;\nexport {};"),
  Printed(source: "x = !new a.b;\nexport {};\n", code: "x = !new a.b;\nexport {};"),
  Printed(source: "x = typeof new a.b;\nexport {};\n", code: "x = typeof new a.b;\nexport {};"),
  Printed(source: "x = -new a.b();\nexport {};\n", code: "x = -new a.b();\nexport {};"),
  Printed(source: "x = new a.b() ? 1 : 2;\nexport {};\n", code: "x = new a.b() ? 1 : 2;\nexport {};"),
  Printed(source: "x = new a.b() as T;\nexport {};\n", code: "x = new a.b();\nexport {};"),
  Printed(source: "x = (new a.b)!;\nexport {};\n", code: "x = (new a.b);\nexport {};"),
  Printed(source: "x = new a.b(1)[0];\nexport {};\n", code: "x = new a.b(1)[0];\nexport {};"),
  Printed(source: "x = (new a.b);\nexport {};\n", code: "x = (new a.b);\nexport {};"),
  Printed(source: "x = new a\n+ b;\nexport {};\n", code: "x = new a + b;\nexport {};"),
  Printed(source: "x = new a.b(1) + new c.d;\nexport {};\n", code: "x = new a.b(1) + new c.d;\nexport {};"),
  Printed(source: "x = new new a.b(1)(2);\nexport {};\n", code: "x = new new a.b(1)(2);\nexport {};"),
  Printed(source: "x = new a.b\n.c;\nexport {};\n", code: "x = new a.b.c;\nexport {};"),
  Printed(source: "x = new a<T>;\nexport {};\n", code: "x = new a;\nexport {};"),
  Printed(source: "x = new new a;\nexport {};\n", code: "x = new (new a);\nexport {};"),
  Printed(source: "x = new new new a;\nexport {};\n", code: "x = new (new (new a));\nexport {};"),
  Printed(source: "x = new (new a)();\nexport {};\n", code: "x = new (new a)();\nexport {};"),
  Printed(source: "x = new new a();\nexport {};\n", code: "x = new new a();\nexport {};"),
  Printed(source: "const o = { e: () => { x = 1; } };\nexport {};\n", code: "const o = { e: () => { x = 1; } };\nexport {};"),
  Printed(source: "const o = { e: () => {} };\nexport {};\n", code: "const o = { e: () => { } };\nexport {};"),
  Printed(source: "const o = { e: () => ({}) };\nexport {};\n", code: "const o = { e: () => ({}) };\nexport {};"),
  Printed(source: "const o = { e: async () => { await 1; } };\nexport {};\n", code: "const o = { e: async () => { await 1; } };\nexport {};"),
  Printed(source: "const o = { e: (x: number) => { return x; } };\nexport {};\n", code: "const o = { e: (x) => { return x; } };\nexport {};"),
  Printed(source: "const o = { e: () => () => { } };\nexport {};\n", code: "const o = { e: () => () => { } };\nexport {};"),
  Printed(source: "const o = { e: () => 1, f: () => { } };\nexport {};\n", code: "const o = { e: () => 1, f: () => { } };\nexport {};"),
  Printed(source: "const a = [() => {}];\nexport {};\n", code: "const a = [() => { }];\nexport {};"),
  Printed(source: "const o = { e: () => { return { a: () => {} }; } };\nexport {};\n", code: "const o = { e: () => { return { a: () => { } }; } };\nexport {};"),
  Printed(source: "const o = { e: () => 1 };\nexport {};\n", code: "const o = { e: () => 1 };\nexport {};"),
  Printed(source: "const o = { e: () => x, f: 2 };\nexport {};\n", code: "const o = { e: () => x, f: 2 };\nexport {};"),
  Printed(source: "const o = { e: () =>\n 1 };\nexport {};\n", code: "const o = { e: () => 1 };\nexport {};"),
  Printed(source: "const o = { e: (\n) => 1 };\nexport {};\n", code: "const o = { e: () => 1 };\nexport {};"),
  Printed(source: "const o = { e: ( ) => 1 };\nexport {};\n", code: "const o = { e: () => 1 };\nexport {};"),
  Printed(source: "const o = { 'e': () => { x = 1; } };\nexport {};\n", code: "const o = { 'e': () => { x = 1; } };\nexport {};"),
  Printed(source: "const o = { [k]: () => { x = 1; } };\nexport {};\n", code: "const o = { [k]: () => { x = 1; } };\nexport {};"),
  Printed(source: "const o = { e: (): void => { x = 1; } };\nexport {};\n", code: "const o = { e: () => { x = 1; } };\nexport {};"),
  Printed(source: "const o = { e: <T,>() => { x = 1; } };\nexport {};\n", code: "const o = { e: () => { x = 1; } };\nexport {};"),
  Printed(source: "const o = { e: () => 1 + 2 };\nexport {};\n", code: "const o = { e: () => 1 + 2 };\nexport {};"),
  Printed(source: "const o = { e: () => a ? b : c };\nexport {};\n", code: "const o = { e: () => a ? b : c };\nexport {};"),
  Printed(source: "const o = { e: () => a, };\nexport {};\n", code: "const o = { e: () => a, };\nexport {};"),
  Printed(source: "const o = { e: () => { x = 1; } }.e();\nexport {};\n", code: "const o = { e: () => { x = 1; } }.e();\nexport {};"),
  Printed(source: "f({ error: () => { audioDecoder = null; }, output: (chunk: any) => { g(chunk); } });\nexport {};\n", code: "f({ error: () => { audioDecoder = null; }, output: (chunk) => { g(chunk); } });\nexport {};"),
  Printed(source: "const o = { e: () => ({ a: 1 }) };\nexport {};\n", code: "const o = { e: () => ({ a: 1 }) };\nexport {};"),
  Printed(source: "const o = { e: () => `t` };\nexport {};\n", code: "const o = { e: () => `t` };\nexport {};"),
  Printed(source: "const o = { e: () => 1 }.e;\nexport {};\n", code: "const o = { e: () => 1 }.e;\nexport {};"),
  Printed(source: "const o = { e() { return () => { }; } };\nexport {};\n", code: "const o = { e() { return () => { }; } };\nexport {};"),
  Printed(source: "function f() { new a.b(); return new a.b.c(1); }\nexport {};\n", code: "function f() { new a.b(); return new a.b.c(1); }\nexport {};"),
  Printed(source: "class C { x = new a.b(); m() { return new this.x.y(); } }\nexport {};\n", code: "class C { x = new a.b(); m() { return new this.x.y(); } }\nexport {};"),
  Printed(source: "export const t = new ns.Map();", code: "export const t = new ns.Map();"),
  Printed(source: "export let t = new ns.Map(1, 2);", code: "export let t = new ns.Map(1, 2);"),
  Printed(source: "export const t = new a.b;", code: "export const t = new a.b;"),
  Printed(source: "export default new a.b();", code: "export default new a.b();"),
  Printed(source: "const f = (x: number) => new a.b(x);\nexport {};\n", code: "const f = (x) => new a.b(x);\nexport {};"),
  Printed(source: "const { y } = new a.b();\nexport {};\n", code: "const { y } = new a.b();\nexport {};"),
  Printed(source: "for (const x of new a.b()) { }\nexport {};\n", code: "for (const x of new a.b()) { }\nexport {};"),
  Printed(source: "if (new a.b()) { }\nexport {};\n", code: "if (new a.b()) { }\nexport {};"),
  Printed(source: "throw new a.b('x');\nexport {};\n", code: "throw new a.b('x');\nexport {};"),
  Printed(source: "const f = async () => await new a.b();\nexport {};\n", code: "const f = async () => await new a.b();\nexport {};"),
  Printed(source: "new Foo.Bar<string>(x)\nexport {};\n", code: "new Foo.Bar(x);\nexport {};"),
  Printed(source: "x = new (a.b())(c);\nexport {};\n", code: "x = new (a.b())(c);\nexport {};"),
  Printed(source: "x = new (a || b)();\nexport {};\n", code: "x = new (a || b)();\nexport {};"),
  Printed(source: "x = new (await a)();\nexport {};\n", code: "x = new (await a)();\nexport {};"),
  Printed(source: "x = new (a as any)();\nexport {};\n", code: "x = new a();\nexport {};"),
  Printed(source: "x = new (a!)();\nexport {};\n", code: "x = new (a)();\nexport {};"),
  Printed(source: "x = new (function () {})();\nexport {};\n", code: "x = new (function () { })();\nexport {};"),
  Printed(source: "x = new (() => 1)();\nexport {};\n", code: "x = new (() => 1)();\nexport {};"),
  Printed(source: "x = new a.b.c.d(1)(2).e;\nexport {};\n", code: "x = new a.b.c.d(1)(2).e;\nexport {};"),
  Printed(source: "x = new a\n.b\n.c();\nexport {};\n", code: "x = new a.b.c();\nexport {};"),
  Printed(source: "x = new a.b(1)\n.c();\nexport {};\n", code: "x = new a.b(1).c();\nexport {};"),
  Printed(source: "x = new (a, b);\nexport {};\n", code: "x = new (a, b);\nexport {};"),
  Printed(source: "x = new a.b(`t`);\nexport {};\n", code: "x = new a.b(`t`);\nexport {};"),
  Printed(source: "x = new a[0].b;\nexport {};\n", code: "x = new a[0].b;\nexport {};"),
  Printed(source: "x = new a['b' + c]();\nexport {};\n", code: "x = new a['b' + c]();\nexport {};"),
  Printed(source: "x = new a[b](c)[d];\nexport {};\n", code: "x = new a[b](c)[d];\nexport {};"),
  Printed(source: "x = new a.b<T, U>(1);\nexport {};\n", code: "x = new a.b(1);\nexport {};"),
  Printed(source: "x = new a.b<Array<T>>(1);\nexport {};\n", code: "x = new a.b(1);\nexport {};"),
  Printed(source: "x = new a.b < c;\nexport {};\n", code: "x = new a.b < c;\nexport {};"),
  Printed(source: "x = new a.b <c> d;\nexport {};\n", code: "x = new a.b < c > d;\nexport {};"),
  Printed(source: "let k = new a.b();\nk = new a.b();\nexport {};\n", code: "let k = new a.b();\nk = new a.b();\nexport {};"),
  Printed(source: "export const t = { k: new a.b(), l: () => { new a.b(); } };", code: "export const t = { k: new a.b(), l: () => { new a.b(); } };"),
  Printed(source: "x = new a.b(...c, d);\nexport {};\n", code: "x = new a.b(...c, d);\nexport {};"),
  Printed(source: "x = new a.if();\nexport {};\n", code: "x = new a.if();\nexport {};"),
  Printed(source: "x = new a.class;\nexport {};\n", code: "x = new a.class;\nexport {};"),
  Printed(source: "x = new a.default.new();\nexport {};\n", code: "x = new a.default.new();\nexport {};"),
  Printed(source: "const o = { m: new a.b(), n: () => new a.b() };\nexport {};\n", code: "const o = { m: new a.b(), n: () => new a.b() };\nexport {};"),
] {
  assert emitted(row.source) == row.code, row.source
}

## Checker grammar errors match Microsoft 7.1.2 in code and start position, and surface only when the parse finds no syntax error.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "x = new a<T>.b();\nexport {};\n", code: "TS1477", column: 10),
  Rejection(source: "x = new a<T>\n.b;\nexport {};\n", code: "TS1477", column: 10),
  Rejection(source: "x = new a<T>.b;\nexport {};\n", code: "TS1477", column: 10),
  Rejection(source: "new a<T>.b();\nexport {};\n", code: "TS1477", column: 6),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert failure.category == .Semantic, row.source
  assert emitted(row.source) == "emit error", row.source
}

## Syntax errors match Microsoft 7.1.2 in code and start position.
for row in [
  Rejection(source: "new a?.b();\nexport {};\n", code: "TS1209", column: 6),
  Rejection(source: "new a.b?.();\nexport {};\n", code: "TS1209", column: 8),
  Rejection(source: "new -a();\nexport {};\n", code: "TS1109", column: 5),
  Rejection(source: "new typeof a();\nexport {};\n", code: "TS1109", column: 5),
  Rejection(source: "new a.b.;\nexport {};\n", code: "TS1003", column: 9),
  Rejection(source: "new a(,);\nexport {};\n", code: "TS1135", column: 7),
  Rejection(source: "new a.b?.c();\nexport {};\n", code: "TS1209", column: 8),
  Rejection(source: "x = new a<T>?.b;\nexport {};\n", code: "TS1209", column: 13),
  Rejection(source: "x = new -a();\nexport {};\n", code: "TS1109", column: 9),
  Rejection(source: "x = new typeof a();\nexport {};\n", code: "TS1109", column: 9),
  Rejection(source: "x = new void 0;\nexport {};\n", code: "TS1109", column: 9),
  Rejection(source: "x = new !a;\nexport {};\n", code: "TS1109", column: 9),
  Rejection(source: "x = new ++a;\nexport {};\n", code: "TS1109", column: 9),
  Rejection(source: "const o = { e: () => { };\nexport {};\n", code: "TS1005", column: 25),
  Rejection(source: "const o = { e: () => {}.x };\nexport {};\n", code: "TS1005", column: 24),
  Rejection(source: "new (;\nexport {};\n", code: "TS1109", column: 6),
  Rejection(source: "new a(;\nexport {};\n", code: "TS1005", column: 7),
  Rejection(source: "const o = { e: () = > 1 };\nexport {};\n", code: "TS1109", column: 17),
  Rejection(source: "const o = { e: () => };\nexport {};\n", code: "TS1109", column: 22),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert failure.category == .Syntax, row.source
  assert emitted(row.source) == "emit error", row.source
}

## An empty type argument list on a construction reports TS1099 while the construction still prints.
let empty_type_arguments = parser.parse(model.Source(id: model.FileId(0), name: "constructions.ts", text: "new a.b<>();\nexport {};\n"), checking: true)
assert empty_type_arguments.diagnostics.is_empty() and empty_type_arguments.checks.len() == 1 and empty_type_arguments.checks[0].code == "TS1099" and empty_type_arguments.checks[0].span.start == 7, "new a.b<>()"
if let Ok(output) = printer.emit(empty_type_arguments, false) { assert output.code == "new a.b();\nexport {};", "new a.b<>()" } else { assert false, "new a.b<>()" }

## An arrow after a line terminator prints as tsc prints it while the checker reports TS1200.
for row in [
  Printed(source: "const o = { e: ()\n=> 1 };\nexport {};\n", code: "const o = { e: () => 1 };\nexport {};"),
] {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "constructions.ts", text: row.source), checking: true)
  assert parsed.diagnostics.is_empty() and parsed.checks.len() == 1 and parsed.checks[0].code == "TS1200", row.source
  if let Ok(output) = printer.emit(parsed, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}

## Forms this slice cannot decide stay Unsupported.
for source in [
  "new .a;\nexport {};\n",
] {
  assert first_error(source).category == .Unsupported, source
  assert emitted(source) == "emit error", source
}
let construction_dots = first_error("x = new a<T>...b;\nexport {};\n")
assert construction_dots.code == "TS1005" and construction_dots.span.start == 12, construction_dots.message
assert emitted("x = new a<T>...b;\nexport {};\n") == "emit error"

## Checking and checked emit report the unresolved name the entry checker finds; linking and bundling still refuse the unlinked entry.
let config = p"tests/project/tsconfig.json".read_text()?
type UnresolvedConstruction = {source: Str, start: Int, end: Int}
let unresolved_construction = [
  UnresolvedConstruction(source: "export const made = new ns.Thing(1);", start: 24, end: 26),
  UnresolvedConstruction(source: "export const table = { run: () => { made(); } };", start: 36, end: 40),
]
for row in unresolved_construction {
  for operation in [program.Check, program.CheckedEmit] {
    let result = program.compile({"main.ts": row.source, "tsconfig.json": config, "ambient.d.ts": ""}, operation)
    assert result.artifacts.is_empty() and result.bundle == "", row.source
    assert result.diagnostics.len() == 1 and result.diagnostics[0].code == "TS2304", row.source
    assert result.diagnostics[0].span == model.Span(start: row.start, end: row.end), row.source
  }
  for operation in [program.Bundle, program.CheckedBundle] {
    let result = program.compile({"main.ts": row.source, "tsconfig.json": config, "ambient.d.ts": ""}, operation)
    assert result.artifacts.is_empty() and result.bundle == "", row.source
    assert result.diagnostics[0].category == .Unsupported, row.source
  }
}

print "construction tests passed"
