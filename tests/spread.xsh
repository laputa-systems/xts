use src.core.model
use src.emit.printer
use src.parser.parser

const syntax_codes = ["TS1003", "TS1005", "TS1109", "TS1135", "TS1136"]

pure shell(text: Str) -> Str {
  "export function f() { " + text + " }"
}

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "spread.ts", text:))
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

pure body(text: Str) -> List[model.FunctionStatement] {
  let parsed = parse(shell(text))
  if parsed.diagnostics.is_empty() and parsed.statements.len() == 1 {
    if let .Implementation(function) = parsed.statements[0].kind { return function.body.statements }
  }
  []
}

pure same(left: List[model.FunctionStatement], right: List[model.FunctionStatement]) -> Bool {
  left == right
}

## A spread keeps its operand in source order inside an array, an object or an argument list. An object spread is an element with an empty name.
assert same(body("return [...a, 1]"), [.ReturnValue(.ArrayLiteral([.SpreadValue(.ReadName("a")), .Scalar(.NumberLiteral("1"))], model.flat))])
assert same(body("return { ...a, b }"), [.ReturnValue(.ObjectLiteral([model.ObjectElement("", .SpreadValue(.ReadName("a"))), model.ObjectElement("b", null)], model.flat))])
assert same(body("return g(x, ...a)"), [.ReturnValue(.Apply(.ReadName("g"), [.ReadName("x"), .SpreadValue(.ReadName("a"))]))])
assert same(body("return new C(...a)"), [.ReturnValue(.Construct(.ReadName("C"), [model.SpreadValue(.ReadName("a"))]))])
assert same(body("return g?.(...a)"), [.ReturnValue(.OptionalCall(.ReadName("g"), [.SpreadValue(.ReadName("a"))]))])
assert same(body("return [...a = b]"), [.ReturnValue(.ArrayLiteral([.SpreadValue(.Assignment(.ReadName("a"), .Assign, .ReadName("b")))], model.flat))])

## Emit matches tsc modulo whitespace. A call keeps no trailing comma after a spread.
for source in [
  "return [...a];",
  "return [...a, 1, ...b];",
  "return [1, ...a, 2];",
  "return [...[1, 2], ...[3]];",
  "return [...a.b, ...a[0], ...g()];",
  "return [...(a || b)];",
  "return [...a ? b : c];",
  "return [...a = b];",
  "return [...(c, a)];",
  "return { ...a };",
  "return { ...a, b: 1 };",
  "return { b: 1, ...a, c };",
  "return { ...a.b, ...g(), ...[1] };",
  "return { ...(a || b) };",
  "return { ...a, m() { return 1; } };",
  "return { ...a ? b : c };",
  "return g(...a);",
  "return g(...a, 1, ...b);",
  "return g(1, ...a, 2);",
  "return new C(...a);",
  "return new C(1, ...a);",
  "return g?.(...a);",
  "return a.b(...c);",
  "return a?.b(...c);",
  "return g(...a)(...b);",
  "return g(...[1, 2]);",
  "return [...a, [...b]];",
  "return { ...a, c: { ...b } };",
  "return g(...a.b, ...b[0]);",
  "g(...a);",
  "[...a].forEach(g);",
  "return h(...g(...a));",
  r"return [...`x${a}`];",
  "return g(...a, () => 1);",
  "return [...a, ...b].length;",
  "return { ...a }.b;",
  "return new C(...a).x;",
  "return [...1];",
  "return [...0x10, ...1.5];",
  "return [...0 || a];",
  "return g(...1 ? a : b);",
  "return g(...10, ...2);",
  "return { ...0 };",
] {
  assert emitted(shell(source)) == shell(source), source
}
assert emitted(shell("return g(...a,);")) == shell("return g(...a);")
assert emitted("export class A extends B { constructor(...a) { super(...a, 1) } }") == "export class A extends B { constructor(...a) { super(...a, 1); } }"

## Diagnostics carry the Microsoft 7.1.2 code and the column tsc reports on the function line.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "return [...];", code: "TS1109", column: 34),
  Rejection(source: "return [..., 1];", code: "TS1109", column: 34),
  Rejection(source: "return { ... };", code: "TS1109", column: 36),
  Rejection(source: "return { ...};", code: "TS1109", column: 35),
  Rejection(source: "return g(...);", code: "TS1109", column: 35),
  Rejection(source: "return g(a, ...);", code: "TS1109", column: 38),
  Rejection(source: "return g(...a ...b);", code: "TS1005", column: 37),
  Rejection(source: "return [...a ...b];", code: "TS1005", column: 36),
  Rejection(source: "return { ...a b };", code: "TS1005", column: 37),
  Rejection(source: "return { ...a b: 1 };", code: "TS1005", column: 37),
  Rejection(source: "return ...a;", code: "TS1109", column: 30),
  Rejection(source: "const q = ...a;", code: "TS1109", column: 33),
  Rejection(source: "return [.. a];", code: "TS1109", column: 31),
  Rejection(source: "return new C(...);", code: "TS1109", column: 39),
  Rejection(source: "return g?.(...);", code: "TS1109", column: 37),
  Rejection(source: "return [....a];", code: "TS1109", column: 34),
  Rejection(source: "return g(...a, ...);", code: "TS1109", column: 41),
  Rejection(source: "return a + ...b;", code: "TS1109", column: 34),
  Rejection(source: "return { ...a, ...};", code: "TS1109", column: 41),
  Rejection(source: "return [...a, ...];", code: "TS1109", column: 40),
  Rejection(source: "return { .a };", code: "TS1003", column: 32),
  Rejection(source: "return { ..a };", code: "TS1003", column: 32),
  Rejection(source: "return [...a b];", code: "TS1005", column: 36),
  Rejection(source: "return { ...a: 1 };", code: "TS1005", column: 36),
  Rejection(source: "return { ...a, ...b, c: ...a };", code: "TS1109", column: 47),
  Rejection(source: "return g(...a b);", code: "TS1005", column: 37),
  Rejection(source: "return g(. . . a);", code: "TS1135", column: 32),
  Rejection(source: "return g(.. a);", code: "TS1135", column: 32),
  Rejection(source: "return { . . . a };", code: "TS1003", column: 32),
  Rejection(source: "return [ . . . a ];", code: "TS1109", column: 32),
  Rejection(source: "return [...a }", code: "TS1005", column: 36),
  Rejection(source: "return g(...a }", code: "TS1005", column: 37),
  Rejection(source: "return { ...a )", code: "TS1005", column: 37),
  Rejection(source: "return g(...a,, b);", code: "TS1135", column: 37),
  Rejection(source: "return { ...a,, b };", code: "TS1136", column: 37),
  Rejection(source: "return [. a];", code: "TS1109", column: 31),
  Rejection(source: "return g(. a);", code: "TS1135", column: 32),
  Rejection(source: "return [...a.];", code: "TS1003", column: 36),
  Rejection(source: "return [...a, ...b c];", code: "TS1005", column: 42),
  Rejection(source: "return x = ...a;", code: "TS1109", column: 34),
] {
  let failure = first_error(shell(row.source))
  let want = if row.code in syntax_codes { model.Syntax } else { model.Semantic }
  assert failure.code == row.code and failure.category == want and failure.span.start == row.column - 1, row.source
}

## A hole between elements is valid TypeScript that XTS does not parse yet.
type Unsupported = {source: Str, start: Int}
for form in [
  Unsupported("return [1, , 2]", 33),
  Unsupported("return [...a, , b]", 36),
  Unsupported("return [...a satisfies any]", 35),
  Unsupported("return g(...a satisfies any)", 36),
  Unsupported("return { ...a satisfies any }", 36),
] {
  let failure = first_error(shell(form.source))
  assert failure.span.start == form.start and failure.category == .Unsupported, form.source
}

## A spread operand counts as a use of the names it reads, so their imports are kept.
type Kept = {source: Str, kept: List[Str]}
for row in [
  Kept("export function g() { return [...f] }", ["f"]),
  Kept("export function g() { return { ...f } }", ["f"]),
  Kept("export function g() { return h(...f) }", ["f", "h"]),
  Kept("export function g() { return new B(...f) }", ["f", "B"]),
  Kept("export function g(f: number[]) { return [...f] }", []),
] {
  let lines = [line for line in emitted("import { f, h, B } from './x'; " + row.source).split("\n") if line.starts_with("import")]
  assert lines == (if row.kept.is_empty() { [] } else { [f"import {{ {row.kept.join(", ")} }} from './x.js';"] }), row.source
}

print "spread tests passed"
