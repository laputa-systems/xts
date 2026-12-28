use src.core.locations
use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.exports
use src.project.program

const computed_message = "TS1117 An object literal cannot have multiple properties with the same name."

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
  Printed(source: "const o = { 0b1111111111111111111111111111111111111111111111111111111: 1, 0xFFFF_FFFF_FFFF_FFFF_FFFF: 2 };\nexport {};\n", code: "const o = { 0b1111111111111111111111111111111111111111111111111111111: 1, 0xFFFF_FFFF_FFFF_FFFF_FFFF: 2 };\nexport {};"),
  Printed(source: "const o = { 1e3: 1 };\nexport {};\n", code: "const o = { 1e3: 1 };\nexport {};"),
  Printed(source: "const o = { 0x10: 1, 1e3: 2, 1.5: 3, .5: 4 };\nexport {};\n", code: "const o = { 0x10: 1, 1e3: 2, 1.5: 3, .5: 4 };\nexport {};"),
  Printed(source: "const o = { 9007199254740993: x, '9007199254740993': y };\nexport {};\n", code: "const o = { 9007199254740993: x, '9007199254740993': y };\nexport {};"),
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
  Rejection(source: "const o = { '__\\u0070roto__': 1, __proto__: 2 };\nexport {};\n", code: "TS1117", column: 34),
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
  Rejection(source: "const o = { 9007199254740993: x, 9007199254740992: y };\nexport {};\n", code: "TS1117", column: 34),
  Rejection(source: "const o = { 9007199254740993: x, '9007199254740992': y };\nexport {};\n", code: "TS1117", column: 34),
  Rejection(source: "const o = { 12345678901234567890: x, 12345678901234567000: y };\nexport {};\n", code: "TS1117", column: 38),
  Rejection(source: "const o = { 1000000000000000000000: x, '1e+21': y };\nexport {};\n", code: "TS1117", column: 40),
  Rejection(source: "const o = { 1.00000000000000001: x, 1: y };\nexport {};\n", code: "TS1117", column: 37),
  Rejection(source: "const o = { 0.1234567890123456789: x, '0.12345678901234568': y };\nexport {};\n", code: "TS1117", column: 39),
  Rejection(source: "const o = { 0.0000001: x, '1e-7': y };\nexport {};\n", code: "TS1117", column: 27),
  Rejection(source: "const o = { '\\t': 1, \"\\t\": 2 };\nexport {};\n", code: "TS1117", column: 22),
  Rejection(source: "const o = { '\\x41': 1, A: 2 };\nexport {};\n", code: "TS1117", column: 24),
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
  Rejection(source: "const o = { async\n'a'() {} };\nexport {};\n", code: "TS1005", column: 19),
  Rejection(source: "const o = { async\n[a]() {} };\nexport {};\n", code: "TS1005", column: 19),
  Rejection(source: "const o = { 'a': };\nexport {};\n", code: "TS1109", column: 18),
  Rejection(source: "const o = { [a]: };\nexport {};\n", code: "TS1109", column: 18),
  Rejection(source: "const o = { `a`: 1 };\nexport {};\n", code: "TS1136", column: 13),
  Rejection(source: "const o = { `a`() {} };\nexport {};\n", code: "TS1136", column: 13),
  Rejection(source: "const o = { []: 1 };\nexport {};\n", code: "TS1109", column: 14),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert failure.category == .Syntax, row.source
  assert emitted(row.source) == "emit error", row.source
}

## Forms this slice cannot decide stay Unsupported: keys that may collide after unescaping or numeric conversion, and a few malformed members that tsc reports as syntax errors.
for source in [
  "const o = { a ? 1 : 2 };\nexport {};\n",
  "const o = { a?!: 1 };\nexport {};\n",
] {
  assert first_error(source).category == .Unsupported, source
  assert emitted(source) == "emit error", source
}

## Check and CheckedEmit decide these entry objects; bundling still reports Unsupported for them.
let config = p"tests/project/tsconfig.json".read_text()?
for text in [
  "export const table = { 'a-b': 1, [\"c\"]: 2 };",
  "export const later = { async [\"m\"]() { return 1; } };",
] {
  for operation in [program.Check, program.CheckedEmit] {
    let result = program.compile({"main.ts": text, "tsconfig.json": config, "ambient.d.ts": ""}, operation)
    assert result.diagnostics.is_empty() and result.bundle == "", text
    let expected_artifacts = if operation == .CheckedEmit { 1 } else { 0 }
    assert result.artifacts.len() == expected_artifacts, text
  }
  for operation in [program.Bundle, program.CheckedBundle] {
    let result = program.compile({"main.ts": text, "tsconfig.json": config, "ambient.d.ts": ""}, operation)
    assert result.artifacts.is_empty() and result.bundle == "" and result.diagnostics.len() == 1, text
    assert result.diagnostics[0].category == .Unsupported, text
  }
}

## Computed keys whose names fold to a literal, enum member or well-known symbol report duplicates like tsc.
type ComputedRejection = {source: Str, code: Str, start: Int}
for row in [
  ComputedRejection(source: "const n = 1;\nconst o = { [n]: 1, [n]: 2 };\nexport {};\n", code: "TS1117", start: 33),
  ComputedRejection(source: "const s = \"s\";\nconst o = { [s]: 1, [s]: 2 };\nexport {};\n", code: "TS1117", start: 35),
  ComputedRejection(source: "const n = 1;\nconst o = { [n]: 1, [1]: 2 };\nexport {};\n", code: "TS1117", start: 33),
  ComputedRejection(source: "const n = 1;\nconst o = { 1: 1, [n]: 2 };\nexport {};\n", code: "TS1117", start: 31),
  ComputedRejection(source: "const s = \"s\";\nconst o = { [s]: 1, s: 2 };\nexport {};\n", code: "TS1117", start: 35),
  ComputedRejection(source: "enum E { A = \"a\" }\nconst o = { [E.A]: 1, [E.A]: 2 };\nexport {};\n", code: "TS1117", start: 41),
  ComputedRejection(source: "enum E { A = 1 }\nconst o = { [E.A]: 1, [E.A]: 2 };\nexport {};\n", code: "TS1117", start: 39),
  ComputedRejection(source: "enum E { A = \"a\" }\nconst o = { [E.A]: 1, [\"a\"]: 2 };\nexport {};\n", code: "TS1117", start: 41),
  ComputedRejection(source: "enum E { A = 1 << 2 }\nconst o = { [E.A]: 1, [E.A]: 2 };\nexport {};\n", code: "TS1117", start: 44),
  ComputedRejection(source: "const o = { [Symbol.isConcatSpreadable]: 0, [Symbol.isConcatSpreadable]: 1 };\nexport {};\n", code: "TS1117", start: 44),
  ComputedRejection(source: "const o = { [Symbol.iterator]: 0, [Symbol.iterator]: 1 };\nexport {};\n", code: "TS1117", start: 34),
  ComputedRejection(source: "const a = 1, b = \"b\";\nconst o = { [a]: 1, [1]: 2, [b]: 3, [\"b\"]: 4 };\nexport {};\n", code: "TS1117", start: 42),
  ComputedRejection(source: "const n = -1;\nconst o = { [n]: 1, [-1]: 2 };\nexport {};\n", code: "TS1117", start: 34),
  ComputedRejection(source: "const n = (1);\nconst o = { [n]: 1, [1]: 2 };\nexport {};\n", code: "TS1117", start: 35),
  ComputedRejection(source: "const s = `s`;\nconst o = { [s]: 1, [\"s\"]: 2 };\nexport {};\n", code: "TS1117", start: 35),
  ComputedRejection(source: "const n = 1.0;\nconst o = { [n]: 1, [1]: 2 };\nexport {};\n", code: "TS1117", start: 35),
  ComputedRejection(source: "export const n = 1;\nconst o = { [n]: 1, [1]: 2 };\nexport {};\n", code: "TS1117", start: 40),
  ComputedRejection(source: "enum E { A = \"a\" }\nconst k = E.A;\nconst o = { [k]: 1, [\"a\"]: 2 };\nexport {};\n", code: "TS1117", start: 54),
  ComputedRejection(source: "const n = 1;\nconst o = { a: { [n]: 1, [n]: 2 } };\nexport {};\n", code: "TS1117", start: 38),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.start, row.source
  assert failure.category == .Semantic, row.source
  assert emitted(row.source) == "emit error", row.source
}

## Computed keys that do not fold, or are shadowed, stay quiet.
for source in [
  "let n = 1;\nconst o = { [n]: 1, [n]: 2 };\nexport {};\n",
  "const n = 1 + 2;\nconst o = { [n]: 1, [3]: 2 };\nexport {};\n",
  "const o = { [a]: 1, [a]: 2 };\nexport {};\n",
  "function f(n: number) { return { [n]: 1, [n]: 2 }; }\nexport {};\n",
  "const n = 1;\n{ let n = 2; const o = { [n]: 1, [n]: 2 }; }\nexport {};\n",
  "const n: number = 1;\nconst o = { [n]: 1, [1]: 2 };\nexport {};\n",
  "const o = { [1 + 2]: 1, [3]: 2 };\nexport {};\n",
  "const o = { [Object.prototype]: 1, [Object.prototype]: 2 };\nexport {};\n",
  "const o = { [Symbol.unknown]: 1, [Symbol.unknown]: 2 };\nexport {};\n",
  "const o = { [n]() {}, [n]() {}, get [n]() { return 1; } };\nexport {};\n",
] {
  let quiet = parse(source)
  assert quiet.diagnostics.is_empty(), source
  assert !emitted(source).is_empty() and emitted(source) != "emit error", source
}

## Computed keys folding through a namespace import report duplicates in the project pass.
type ComputedProject = {name: Str, files: Map[Str], expected: List[Str]}

pure project_computed(files: Map[Str]) -> List[Str] {
  var parsed: Map[model.Parsed] = {}
  var texts: Map[Str] = {}
  var index = 0
  for name in files.keys() |> sort {
    let text = files[name]
    texts[name] = text
    parsed[name] = parser.parse(model.Source(id: model.FileId(index), name:, text:), checking: true)
    index += 1
  }
  let diagnostics = exports.computed_property_diagnostics(exports.Project(parsed, whole: true))
  collect {
    for item in diagnostics {
      let text = texts.get(item.unit) ?? ""
      let at = locations.locate(text, model.Span(start: item.start, end: item.start + 1)) ?? locations.origin
      yield f"{item.unit}@{item.start} {at.line + 1}:{at.column + 1} {item.code} {item.message}"
    }
  }
}

for row in [
  ComputedProject("namespace const", {"a.ts": "export const n = 1;\n", "main.ts": "import * as keys from \"./a\";\nconst o = { [keys.n]: 1, [keys.n]: 2 };\n"}, [f"main.ts@54 2:26 {computed_message}"]),
  ComputedProject("namespace string", {"a.ts": "export const s = \"s\";\n", "main.ts": "import * as keys from \"./a\";\nconst o = { [keys.s]: 1, [\"s\"]: 2 };\n"}, [f"main.ts@54 2:26 {computed_message}"]),
  ComputedProject("namespace enum", {"a.ts": "export enum E { A = \"a\" }\n", "main.ts": "import * as keys from \"./a\";\nconst o = { [keys.E.A]: 1, [keys.E.A]: 2 };\n"}, [f"main.ts@56 2:28 {computed_message}"]),
  ComputedProject("namespace literal", {"a.ts": "export const n = 1;\n", "main.ts": "import * as keys from \"./a\";\nconst o = { [keys.n]: 1, [1]: 2 };\n"}, [f"main.ts@54 2:26 {computed_message}"]),
  ComputedProject("namespace let", {"a.ts": "export let n = 1;\n", "main.ts": "import * as keys from \"./a\";\nconst o = { [keys.n]: 1, [keys.n]: 2 };\n"}, []),
  ComputedProject("namespace unknown", {"a.ts": "export const n = 1;\n", "main.ts": "import * as keys from \"./a\";\nconst o = { [keys.x]: 1, [keys.x]: 2 };\n"}, []),
  ComputedProject("namespace missing module", {"main.ts": "import * as keys from \"./missing\";\nconst o = { [keys.n]: 1, [keys.n]: 2 };\n"}, []),
  ComputedProject("namespace only", {"a.ts": "export const n = 1;\n", "main.ts": "import * as keys from \"./a\";\nconst o = { [keys.n]: 1, [keys.n]: 2 };\n", "other.ts": "const o = { [n]: 1, [n]: 2 };\n"}, [f"main.ts@54 2:26 {computed_message}"]),
] {
  assert project_computed(row.files) == row.expected, row.name
}

print "quoted key tests passed"
