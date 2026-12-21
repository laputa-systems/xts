use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.program

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "keys.ts", text:))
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

## Quoted, numeric and computed keys of object literals parse as Microsoft 7.1.2 parses them, and print as written.
type Printed = {source: Str, code: Str}
for row in [
  Printed(source: "const o = { 'a': 1 };\nexport {};\n", code: "const o = { 'a': 1 };\nexport {};"),
  Printed(source: "const o = { \"a-b\": 1, c: 2 };\nexport {};\n", code: "const o = { \"a-b\": 1, c: 2 };\nexport {};"),
  Printed(source: "const o = { 1: 'a' };\nexport {};\n", code: "const o = { 1: 'a' };\nexport {};"),
  Printed(source: "const o = { 1.5: 'a' };\nexport {};\n", code: "const o = { 1.5: 'a' };\nexport {};"),
  Printed(source: "const o = { 0x10: 1 };\nexport {};\n", code: "const o = { 0x10: 1 };\nexport {};"),
  Printed(source: "const o = { 1e3: 1 };\nexport {};\n", code: "const o = { 1e3: 1 };\nexport {};"),
  Printed(source: "const o = { 1_0: 1 };\nexport {};\n", code: "const o = { 1_0: 1 };\nexport {};"),
  Printed(source: "const o = { .5: 1 };\nexport {};\n", code: "const o = { .5: 1 };\nexport {};"),
  Printed(source: "const o = { 'a\\nb': 1 };\nexport {};\n", code: "const o = { 'a\\nb': 1 };\nexport {};"),
  Printed(source: "const o = { 'a\\u0062': 1 };\nexport {};\n", code: "const o = { 'a\\u0062': 1 };\nexport {};"),
  Printed(source: "const o = { '': 1 };\nexport {};\n", code: "const o = { '': 1 };\nexport {};"),
  Printed(source: "const o = { 'a b': 1, 'c-d': 2, \"e\": 3 };\nexport {};\n", code: "const o = { 'a b': 1, 'c-d': 2, \"e\": 3 };\nexport {};"),
  Printed(source: "const o = { [a]: 1 };\nexport {};\n", code: "const o = { [a]: 1 };\nexport {};"),
  Printed(source: "const o = { [a + b]: 1 };\nexport {};\n", code: "const o = { [a + b]: 1 };\nexport {};"),
  Printed(source: "const o = { ['x']: 1 };\nexport {};\n", code: "const o = { ['x']: 1 };\nexport {};"),
  Printed(source: "const o = { [`x`]: 1 };\nexport {};\n", code: "const o = { [`x`]: 1 };\nexport {};"),
  Printed(source: "const o = { [1]: 1 };\nexport {};\n", code: "const o = { [1]: 1 };\nexport {};"),
  Printed(source: "const o = { [a.b]: c };\nexport {};\n", code: "const o = { [a.b]: c };\nexport {};"),
  Printed(source: "const o = { [f(x)]: 1, [g(y)]: 2 };\nexport {};\n", code: "const o = { [f(x)]: 1, [g(y)]: 2 };\nexport {};"),
  Printed(source: "const o = { [a]: 1, ...b };\nexport {};\n", code: "const o = { [a]: 1, ...b };\nexport {};"),
  Printed(source: "const o = { ...b, [a]: 1 };\nexport {};\n", code: "const o = { ...b, [a]: 1 };\nexport {};"),
  Printed(source: "const o = { [a]() {} };\nexport {};\n", code: "const o = { [a]() { } };\nexport {};"),
  Printed(source: "const o = { async [a]() {} };\nexport {};\n", code: "const o = { async [a]() { } };\nexport {};"),
  Printed(source: "const o = { async 'a'() {} };\nexport {};\n", code: "const o = { async 'a'() { } };\nexport {};"),
  Printed(source: "const o = { 'a'() {} };\nexport {};\n", code: "const o = { 'a'() { } };\nexport {};"),
  Printed(source: "const o = { 1() {} };\nexport {};\n", code: "const o = { 1() { } };\nexport {};"),
  Printed(source: "const o = { 'a-b'(x: number): number { return x; } };\nexport {};\n", code: "const o = { 'a-b'(x) { return x; } };\nexport {};"),
  Printed(source: "const o = { [a]<T>(x: T) { return x; } };\nexport {};\n", code: "const o = { [a](x) { return x; } };\nexport {};"),
  Printed(source: "const o = { [a = 1]: 1 };\nexport {};\n", code: "const o = { [a = 1]: 1 };\nexport {};"),
  Printed(source: "const o = { [(a, b)]: 1 };\nexport {};\n", code: "const o = { [(a, b)]: 1 };\nexport {};"),
  Printed(source: "const o = { [a ? b : c]: 1 };\nexport {};\n", code: "const o = { [a ? b : c]: 1 };\nexport {};"),
  Printed(source: "const o = { [await x]: 1 };\nexport {};\n", code: "const o = { [await x]: 1 };\nexport {};"),
  Printed(source: "async function f() { return { [await x]: 1 }; }\nexport {};\n", code: "async function f() { return { [await x]: 1 }; }\nexport {};"),
  Printed(source: "const o = { default: 1, class: 2, if: 3 };\nexport {};\n", code: "const o = { default: 1, class: 2, if: 3 };\nexport {};"),
  Printed(source: "const o = { default() {} };\nexport {};\n", code: "const o = { default() { } };\nexport {};"),
  Printed(source: "const o = { true: 1, null: 2, this: 3 };\nexport {};\n", code: "const o = { true: 1, null: 2, this: 3 };\nexport {};"),
  Printed(source: "const o = { get: 1, set: 2, async: 3, static: 4, of: 5 };\nexport {};\n", code: "const o = { get: 1, set: 2, async: 3, static: 4, of: 5 };\nexport {};"),
  Printed(source: "const o = { [a]: 1, [a]: 2 };\nexport {};\n", code: "const o = { [a]: 1, [a]: 2 };\nexport {};"),
  Printed(source: "const o = { '__proto__': 1 };\nexport {};\n", code: "const o = { '__proto__': 1 };\nexport {};"),
  Printed(source: "const o = { 'a': { 'b': { 'c': 1 } } };\nexport {};\n", code: "const o = { 'a': { 'b': { 'c': 1 } } };\nexport {};"),
  Printed(source: "const h = { 'content-type': 'x', 'cache-control': n };\nexport {};\n", code: "const h = { 'content-type': 'x', 'cache-control': n };\nexport {};"),
  Printed(source: "f({ 'a': 1 });\nexport {};\n", code: "f({ 'a': 1 });\nexport {};"),
  Printed(source: "new Request(u, { headers: { 'a': b } });\nexport {};\n", code: "new Request(u, { headers: { 'a': b } });\nexport {};"),
  Printed(source: "return_({ [a]: 1 });\nexport {};\n", code: "return_({ [a]: 1 });\nexport {};"),
  Printed(source: "const o = { 'a': 1,\n 'b': 2,\n };\nexport {};\n", code: "const o = { 'a': 1, 'b': 2, };\nexport {};"),
  Printed(source: "const o = { 'a'\n: 1 };\nexport {};\n", code: "const o = { 'a': 1 };\nexport {};"),
  Printed(source: "const o = {\n 'a': 1, // c\n /* d */ 'b': 2 };\nexport {};\n", code: "const o = { 'a': 1, 'b': 2 };\nexport {};"),
  Printed(source: "const o = { async: 1, async 'a'() {} };\nexport {};\n", code: "const o = { async: 1, async 'a'() { } };\nexport {};"),
  Printed(source: "const o = { async 1() {} };\nexport {};\n", code: "const o = { async 1() { } };\nexport {};"),
  Printed(source: "const o = { [a]: 1 } as any;\nexport {};\n", code: "const o = { [a]: 1 };\nexport {};"),
  Printed(source: "const o = { ['a']: 1 }['a'];\nexport {};\n", code: "const o = { ['a']: 1 }['a'];\nexport {};"),
  Printed(source: "const o = { 'a': 1 }.a;\nexport {};\n", code: "const o = { 'a': 1 }.a;\nexport {};"),
  Printed(source: "const s = [{ 'a': 1 }, { [b]: 2 }];\nexport {};\n", code: "const s = [{ 'a': 1 }, { [b]: 2 }];\nexport {};"),
  Printed(source: "const o = { 'a': 1, 'b'() { return 2; }, async 'c'() { return 3; } };\nexport {};\n", code: "const o = { 'a': 1, 'b'() { return 2; }, async 'c'() { return 3; } };\nexport {};"),
  Printed(source: "const k = 'x'; const o = { [k]: 1, [k + 'y']: 2, [`z`]: 3 };\nexport {};\n", code: "const k = 'x';\nconst o = { [k]: 1, [k + 'y']: 2, [`z`]: 3 };\nexport {};"),
  Printed(source: "const o = { ...a, ['b']: 1, ...c };\nexport {};\n", code: "const o = { ...a, ['b']: 1, ...c };\nexport {};"),
  Printed(source: "const o = { async [k]() { return 1; } };\nexport {};\n", code: "const o = { async [k]() { return 1; } };\nexport {};"),
  Printed(source: "const o = { [k]() { return 1; }, [j](x: number) { return x; } };\nexport {};\n", code: "const o = { [k]() { return 1; }, [j](x) { return x; } };\nexport {};"),
  Printed(source: "export default { 'a': 1, [b]: 2 };", code: "export default { 'a': 1, [b]: 2 };"),
  Printed(source: "const o = { 'a': 1, b: 2, 'c-d': 3, 4: 5 };\nexport {};\n", code: "const o = { 'a': 1, b: 2, 'c-d': 3, 4: 5 };\nexport {};"),
  Printed(source: "const o = { 'a b'() { return 1; } };\nexport {};\n", code: "const o = { 'a b'() { return 1; } };\nexport {};"),
  Printed(source: "const o = { [`t`]: 1 };\nexport {};\n", code: "const o = { [`t`]: 1 };\nexport {};"),
  Printed(source: "const o = { [1 + 2]: 3 };\nexport {};\n", code: "const o = { [1 + 2]: 3 };\nexport {};"),
  Printed(source: "const o = { [a.b]: 1, [a['c']]: 2 };\nexport {};\n", code: "const o = { [a.b]: 1, [a['c']]: 2 };\nexport {};"),
  Printed(source: "const o = { 1.5: 1, 2: 2, 0: 3 };\nexport {};\n", code: "const o = { 1.5: 1, 2: 2, 0: 3 };\nexport {};"),
  Printed(source: "const o = { 1234567890123456: 1 };\nexport {};\n", code: "const o = { 1234567890123456: 1 };\nexport {};"),
  Printed(source: "const o = { 0.1234: 1, 5: 2 };\nexport {};\n", code: "const o = { 0.1234: 1, 5: 2 };\nexport {};"),
  Printed(source: "const o = { 1: 1, 1.5: 2, '1.50': 3 };\nexport {};\n", code: "const o = { 1: 1, 1.5: 2, '1.50': 3 };\nexport {};"),
  Printed(source: "class C extends B { m() { return { [super.x]: 1 }; } }\nexport {};\n", code: "class C extends B { m() { return { [super.x]: 1 }; } }\nexport {};"),
  Printed(source: "const o = { m() { return { [super.x]: 1 }; } };\nexport {};\n", code: "const o = { m() { return { [super.x]: 1 }; } };\nexport {};"),
] {
  assert emitted(row.source) == row.code, row.source
}

## Checker grammar errors match Microsoft 7.1.2 in code and start position, and surface only when the parse finds no syntax error.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "const o = { 10n: 1 };\nexport {};\n", code: "TS1539", column: 13),
  Rejection(source: "const o = { [a, b]: 1 };\nexport {};\n", code: "TS1171", column: 14),
  Rejection(source: "const o = { 'a': 1, 'a': 2 };\nexport {};\n", code: "TS1117", column: 21),
  Rejection(source: "const o = { a: 1, 'a': 2 };\nexport {};\n", code: "TS1117", column: 19),
  Rejection(source: "const o = { 1: 1, '1': 2 };\nexport {};\n", code: "TS1117", column: 19),
  Rejection(source: "const o = { a: 1, a: 2 };\nexport {};\n", code: "TS1117", column: 19),
  Rejection(source: "const o = { ['__proto__']: 1, __proto__: 2 };\nexport {};\n", code: "TS1117", column: 31),
  Rejection(source: "const o = { async [a]: 1 };\nexport {};\n", code: "TS1042", column: 13),
  Rejection(source: "const o = { async 'a': 1 };\nexport {};\n", code: "TS1042", column: 13),
  Rejection(source: "const o = { 'a'?: 1 };\nexport {};\n", code: "TS1162", column: 16),
  Rejection(source: "const o = { __proto__: a, ['__proto__']: b };\nexport {};\n", code: "TS1117", column: 27),
  Rejection(source: "const o = { a?: 1 };\nexport {};\n", code: "TS1162", column: 14),
  Rejection(source: "const o = { a?() {} };\nexport {};\n", code: "TS1162", column: 14),
  Rejection(source: "const o = { 'a'?() {} };\nexport {};\n", code: "TS1162", column: 16),
  Rejection(source: "const o = { [a]?: 1 };\nexport {};\n", code: "TS1162", column: 16),
  Rejection(source: "const o = { 1?: 1 };\nexport {};\n", code: "TS1162", column: 14),
  Rejection(source: "const o = { async a?() {} };\nexport {};\n", code: "TS1162", column: 20),
  Rejection(source: "const o = { async a?: 1 };\nexport {};\n", code: "TS1042", column: 13),
  Rejection(source: "const o = { a?: 1, a: 2 };\nexport {};\n", code: "TS1162", column: 14),
  Rejection(source: "const o = { ['a']: 1, ['a']: 2 };\nexport {};\n", code: "TS1117", column: 23),
  Rejection(source: "const o = { [1]: 1, 1: 2 };\nexport {};\n", code: "TS1117", column: 21),
  Rejection(source: "const o = { 123456789012345: x, '123456789012345': y };\nexport {};\n", code: "TS1117", column: 33),
  Rejection(source: "const o = { 0.5: x, '0.5': y };\nexport {};\n", code: "TS1117", column: 21),
  Rejection(source: "const o = { 0.000001: 1, '0.000001': 2 };\nexport {};\n", code: "TS1117", column: 26),
  Rejection(source: "const o = { 'a'!: 1 };\nexport {};\n", code: "TS1255", column: 16),
  Rejection(source: "const o = { [a]!: 1 };\nexport {};\n", code: "TS1255", column: 16),
  Rejection(source: "const o = { 1!: 1 };\nexport {};\n", code: "TS1255", column: 14),
  Rejection(source: "const o = { a!: 1 };\nexport {};\n", code: "TS1255", column: 14),
  Rejection(source: "const o = { a!() {} };\nexport {};\n", code: "TS1255", column: 14),
  Rejection(source: "const o = { class?: 1 };\nexport {};\n", code: "TS1162", column: 18),
  Rejection(source: "const o = { default?: 1 };\nexport {};\n", code: "TS1162", column: 20),
  Rejection(source: "const o = { class?() {} };\nexport {};\n", code: "TS1162", column: 18),
  Rejection(source: "const o = { [super.x]: 1 };\nexport {};\n", code: "TS2466", column: 14),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert failure.category == .Semantic, row.source
  assert emitted(row.source) == "emit error", row.source
}

## Syntax errors match Microsoft 7.1.2 in code and start position.
for row in [
  Rejection(source: "const o = { 'a' };\nexport {};\n", code: "TS1005", column: 17),
  Rejection(source: "const o = { 1 };\nexport {};\n", code: "TS1005", column: 15),
  Rejection(source: "const o = { [a] };\nexport {};\n", code: "TS1005", column: 17),
  Rejection(source: "const o = { [a }; \nexport {};\n", code: "TS1005", column: 16),
  Rejection(source: "const o = { [...a]: 1 };\nexport {};\n", code: "TS1109", column: 14),
  Rejection(source: "const o = { class };\nexport {};\n", code: "TS1005", column: 19),
  Rejection(source: "const o = { default };\nexport {};\n", code: "TS1005", column: 21),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert failure.category == .Syntax, row.source
  assert emitted(row.source) == "emit error", row.source
}

## Forms this slice cannot decide stay Unsupported: accessors and generators with these keys, keys that may collide after unescaping or numeric conversion, destructuring patterns with these keys, and a few malformed members that tsc reports as syntax errors.
for source in [
  "const o = { 'a': };\nexport {};\n",
  "const o = { [a]: };\nexport {};\n",
  "const o = { []: 1 };\nexport {};\n",
  "function* g() { return { [yield]: 1 }; }\nexport {};\n",
  "const o = { get 'a'() { return 1; } };\nexport {};\n",
  "const o = { get [a]() { return 1; } };\nexport {};\n",
  "const o = { set [a](v) {} };\nexport {};\n",
  "const o = { '__proto__': 1, __proto__: 2 };\nexport {};\n",
  "const o = { __proto__: 1, '__proto__'() {} };\nexport {};\n",
  "const o = { '__proto__': 1, '__proto__': 2 };\nexport {};\n",
  "const o = { '__\\u0070roto__': 1, __proto__: 2 };\nexport {};\n",
  "const o = { 'a': [1, 2], 'b': () => 1, 'c': function () {}, 'd': class {} };\nexport {};\n",
  "const o = { async\n'a'() {} };\nexport {};\n",
  "const o = { async *[a]() {} };\nexport {};\n",
  "const o = { *[a]() {} };\nexport {};\n",
  "const o = { *'a'() {} };\nexport {};\n",
  "const o = { async\n[a]() {} };\nexport {};\n",
  "const o = { 'a': 1 } satisfies X;\nexport {};\n",
  "const { 'a': x } = o;\nexport {};\n",
  "const { [a]: x } = o;\nexport {};\n",
  "const { 1: x } = o;\nexport {};\n",
  "({ 'a': x } = o);\nexport {};\n",
  "function f({ 'a': x }) {}\nexport {};\n",
  "const o = { 0x10: 1, 1e3: 2, 1.5: 3, .5: 4 };\nexport {};\n",
  "const o = { class: 1, 'class'() {} };\nexport {};\n",
  "const o = { a? };\nexport {};\n",
  "const o = { a ? 1 : 2 };\nexport {};\n",
  "const o = { [-1]: 1, [-1]: 2 };\nexport {};\n",
  "const o = { 9007199254740993: x, 9007199254740992: y };\nexport {};\n",
  "const o = { 9007199254740993: x, '9007199254740992': y };\nexport {};\n",
  "const o = { 12345678901234567890: x, 12345678901234567000: y };\nexport {};\n",
  "const o = { 1000000000000000000000: x, '1e+21': y };\nexport {};\n",
  "const o = { 1.00000000000000001: x, 1: y };\nexport {};\n",
  "const o = { 0.1234567890123456789: x, '0.12345678901234568': y };\nexport {};\n",
  "const o = { 0.0000001: x, '1e-7': y };\nexport {};\n",
  "const o = { 9007199254740993: x, '9007199254740993': y };\nexport {};\n",
  "const o = { 1000000000000000: 1, '1000000000000000': 2 };\nexport {};\n",
  "const o = { [a satisfies string]: 1 };\nexport {};\n",
  "const o = { [a satisfies string]() {} };\nexport {};\n",
  "const o = { a?!: 1 };\nexport {};\n",
] {
  assert first_error(source).category == .Unsupported, source
  assert emitted(source) == "emit error", source
}

## Checking, linking and bundling decide none of them: each reports Unsupported for a module that declares one.
let config = p"tests/project/tsconfig.json".read_text()?
for text in [
  "export const table = { 'a-b': 1, [\"c\"]: 2 };",
  "export const later = { async [\"m\"]() { return 1; } };",
] {
  for operation in [program.Check, program.CheckedEmit, program.Bundle, program.CheckedBundle] {
    let result = program.compile({"main.ts": text, "tsconfig.json": config, "ambient.d.ts": ""}, operation)
    assert result.artifacts.is_empty() and result.bundle == "", text
    assert result.diagnostics[0].category == .Unsupported, text
  }
}

print "quoted key tests passed"
