use src.core.model
use src.emit.printer
use src.parser.parser

pure shell(text: Str) -> Str {
  "export function f() { " + text + " }"
}

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "numeric.ts", text:))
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

pure same(left: List[model.FunctionStatement], right: List[model.FunctionStatement]) -> Bool {
  left == right
}

## A numeric literal is one scalar that keeps its spelling.
pure body(text: Str) -> List[model.FunctionStatement] {
  let parsed = parse(shell(text))
  if parsed.diagnostics.is_empty() and parsed.statements.len() == 1 {
    if let .Implementation(function) = parsed.statements[0].kind { return function.body.statements }
  }
  []
}

assert same(body("return 0x1F;"), [.ReturnValue(.Scalar(.NumberLiteral("0x1F")))])

## Emit matches Microsoft 7.1.2 byte for byte. A literal without separators keeps its case and form.
for source in [
  "return 0;",
  "return .5;",
  "return 5.;",
  "return 1.5e3;",
  "return 1e3;",
  "return 1E-3;",
  "return 1e+3;",
  "return 0.0;",
  "return 0e0;",
  "return 5.e3;",
  "return .5e-3;",
  "return 0x1F;",
  "return 0X1f;",
  "return 0b101;",
  "return 0B1;",
  "return 0o17;",
  "return 0O7;",
  "return 1n;",
  "return 0n;",
  "return 9007199254740993n;",
  "return 123456789012345678901234567890;",
  "return 1e400;",
  "return 0xFFFFFFFFFFFFFFFFF;",
  "return -0x10;",
  "return - -1.5;",
  "return -(-1e3);",
  "return +.5;",
  "return ~0xF;",
  "return 2 ** 3;",
  "return 2 ** -1;",
  "return a + 1e3;",
  "return a > 0xFF ? 1e3 : -.5;",
  "return 0.1 + 0.2 === 0.3;",
  "return [1, 0x2, 3e0];",
  "return [...[1.5, 0x10]];",
  "return g(1.5, 0x10);",
  "return { a: 1.5, b: 0b11 };",
  "return a?.[0x1];",
  "return new Array(1e3).length;",
  r"return `x${0x10}y${1.5}`;",
  "for (let i = 0.5; i < 1e1; i += 0.25) { g(i); }",
  "return 1..toString();",
  "return 1.5.toFixed(1);",
  "return 1.5e3.toFixed();",
  "return 0x10.toString();",
  "return 1e3.toString();",
  "return (1.5).toFixed(2) + (0x10).toString();",
] {
  assert emitted(shell(source)) == shell(source), source
}

## A number keeps its separators and a bigint is printed in decimal, as for the esnext target.
type Rewrite = {source: Str, code: Str}
for row in [
  Rewrite(source: "return 1_000;", code: "return 1_000;"),
  Rewrite(source: "return 1_0_0;", code: "return 1_0_0;"),
  Rewrite(source: "return 999_999_999_999_999;", code: "return 999_999_999_999_999;"),
  Rewrite(source: "return 1_0n;", code: "return 10n;"),
  Rewrite(source: "return 1_000n;", code: "return 1000n;"),
  Rewrite(source: "return 9_007_199_254_740_993n;", code: "return 9007199254740993n;"),
  Rewrite(source: "return [1_000, 0x2, 3e0, 1_0n];", code: "return [1_000, 0x2, 3e0, 10n];"),
  Rewrite(source: "return 0x1_F + 1_0.0_1 + 1_0e3;", code: "return 0x1_F + 1_0.0_1 + 1_0e3;"),
  Rewrite(source: "return 9_007_199_254_740_993 + 1_000_000_000_000_000;", code: "return 9_007_199_254_740_993 + 1_000_000_000_000_000;"),
  Rewrite(source: "return -(1_0);", code: "return -(1_0);"),
  Rewrite(source: r"return `x${0x10}y${1_000}`;", code: r"return `x${0x10}y${1_000}`;"),
] {
  assert emitted(shell(row.source)) == shell(row.code), row.source
}

## tsc prints a prefixed bigint as a lowercase decimal value that XTS does not compute, so emit fails closed.
for source in [
  "return 0b1n;",
  "return 0o7n;",
] {
  assert parse(shell(source)).diagnostics.is_empty(), source
  assert emitted(shell(source)) == "emit error", source
}

## Diagnostics carry the Microsoft 7.1.2 code and the column tsc reports on the function line.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "return 00;", code: "TS1121", column: 30),
  Rejection(source: "return 01;", code: "TS1121", column: 30),
  Rejection(source: "return 0777;", code: "TS1121", column: 30),
  Rejection(source: "return 01n;", code: "TS1121", column: 30),
  Rejection(source: "return 08;", code: "TS1489", column: 30),
  Rejection(source: "return 09.5;", code: "TS1489", column: 30),
  Rejection(source: "return 1_;", code: "TS6188", column: 31),
  Rejection(source: "return 0_1;", code: "TS6188", column: 31),
  Rejection(source: "return 1._0;", code: "TS6188", column: 32),
  Rejection(source: "return 0x_1;", code: "TS6188", column: 32),
  Rejection(source: "return 1__0;", code: "TS6189", column: 32),
  Rejection(source: "return 0x;", code: "TS1125", column: 32),
  Rejection(source: "return 0b;", code: "TS1177", column: 32),
  Rejection(source: "return 0b2;", code: "TS1177", column: 32),
  Rejection(source: "return 0o8;", code: "TS1178", column: 32),
  Rejection(source: "return 1e;", code: "TS1124", column: 32),
  Rejection(source: "return 1e+;", code: "TS1124", column: 33),
  Rejection(source: "return 3in a;", code: "TS1351", column: 31),
  Rejection(source: "return 1a;", code: "TS1351", column: 31),
  Rejection(source: "return 1.toString();", code: "TS1351", column: 32),
  Rejection(source: "return 1.5n;", code: "TS1353", column: 30),
  Rejection(source: "return 0.5n;", code: "TS1353", column: 30),
  Rejection(source: "return .5n;", code: "TS1353", column: 30),
  Rejection(source: "return 1.n;", code: "TS1353", column: 30),
  Rejection(source: "return 1e3n;", code: "TS1352", column: 30),
  Rejection(source: "return 0x1g;", code: "TS1005", column: 33),
] {
  let failure = first_error(shell(row.source))
  assert failure.code == row.code and failure.category == .Syntax and failure.span.start == row.column - 1, row.source
}

## Valid TypeScript that XTS does not parse yet fails closed at tsc's error position or the construct.
type Unsupported = {source: Str, start: Int}
for form in [
  Unsupported("return 1 .toString();", 31),
] {
  let failure = first_error(shell(form.source))
  assert failure.span.start == form.start and failure.category == .Unsupported, form.source
}

print "numeric tests passed"
