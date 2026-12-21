use src.core.model
use src.emit.printer
use src.parser.parser

const prefix = "export default function host() { "

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "switch.ts", text:))
}

pure shell(text: Str) -> Str {
  prefix + text + " }"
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

pure name(text: Str) -> model.ValueExpression {
  .ReadName(text)
}

pure number(text: Str) -> model.ValueExpression {
  .Scalar(.NumberLiteral(text))
}

pure same(left: List[model.FunctionStatement], right: List[model.FunctionStatement]) -> Bool {
  left == right
}

## A switch keeps its case block flat: a label starts each clause and the statements follow it.
assert same(body("switch (a) { case 1: return 1; default: return 0 }"), [
  .Switch(name("a"), [.Case(number("1")), .ReturnValue(number("1")), .DefaultCase, .ReturnValue(number("0"))]),
])
assert same(body("switch (a) { }"), [.Switch(name("a"), [])])
assert same(body("switch (a) { case 1: case 2: f() }"), [
  .Switch(name("a"), [.Case(number("1")), .Case(number("2")), .Evaluate(.Apply(name("f"), []))]),
])
assert same(body("{ let q = 1; f(q) }"), [
  .NestedBlock(model.inline([
    .Declaration(.Let, [model.Declarator(target: .NamePattern("q"), annotation: null, initializer: number("1"))]),
    .Evaluate(.Apply(name("f"), [name("q")])),
  ])),
])

## Switches and blocks print on one line, with a clause label before its statements.
type Print = {source: Str, code: Str}
for row in [
  Print(source: "switch (a) { case 1: return 1; default: return 0 }", code: "switch (a) { case 1: return 1; default: return 0; }"),
  Print(source: "switch (a) { }", code: "switch (a) { }"),
  Print(source: "switch (a) { case 1: case 2: f() }", code: "switch (a) { case 1: case 2: f(); }"),
  Print(source: "switch (a) { default: f(); case 1: f() }", code: "switch (a) { default: f(); case 1: f(); }"),
  Print(source: "switch (a) { case 1: default: }", code: "switch (a) { case 1: default: }"),
  Print(source: "switch (a) { case 1: ; ; }", code: "switch (a) { case 1: ; ; }"),
  Print(source: "switch (a) { case b ? 1 : 2: f() }", code: "switch (a) { case b ? 1 : 2: f(); }"),
  Print(source: "switch (a) { case (b): f() }", code: "switch (a) { case (b): f(); }"),
  Print(source: "switch (a) { case 1: { let y = 1; f(y) } }", code: "switch (a) { case 1: { let y = 1; f(y); } }"),
  Print(source: "switch (a) { case 1: function g() {} }", code: "switch (a) { case 1: function g() { } }"),
  Print(source: "switch (a) { case 1: switch (b) { default: break } }", code: "switch (a) { case 1: switch (b) { default: break; } }"),
  Print(source: "switch (a) { case 1: var y = 1; case 2: var y = 2 }", code: "switch (a) { case 1: var y = 1; case 2: var y = 2; }"),
  Print(source: "while (a) { switch (b) { case 1: continue; default: break } }", code: "while (a) { switch (b) { case 1: continue; default: break; } }"),
  Print(source: "{ let q = 1; { let q = 2; f(q) } }", code: "{ let q = 1; { let q = 2; f(q); } }"),
  Print(source: "{ }", code: "{ }"),
  Print(source: "{ function g() {} g() }", code: "{ function g() { } g(); }"),
] {
  assert emitted(shell(row.source)) == prefix + row.code + " }", row.source
}

## Diagnostics carry the Microsoft 7.1.2 code and the column tsc reports on the statement's line.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "switch (a) { default: f(); default: f() }", code: "TS1113", column: 28),
  Rejection(source: "switch (a) { default: f(); case 1: default: f() }", code: "TS1113", column: 36),
  Rejection(source: "continue", code: "TS1107", column: 1),
  Rejection(source: "break", code: "TS1107", column: 1),
  Rejection(source: "switch (a) { case 1: continue }", code: "TS1107", column: 22),
  Rejection(source: "switch (a) { case 1: break }; break", code: "TS1107", column: 31),
  Rejection(source: "while (a) { switch (b) { case 1: (() => { break })() } }", code: "TS1107", column: 43),
  Rejection(source: "switch (a) { f() }", code: "TS1130", column: 14),
  Rejection(source: "switch (a) { ; case 1: }", code: "TS1130", column: 14),
  Rejection(source: "case 1: f()", code: "TS1128", column: 1),
  Rejection(source: "default: f()", code: "TS1128", column: 1),
  Rejection(source: "{ case 1: f() }", code: "TS1128", column: 3),
  Rejection(source: "switch (a) { case 1 f() }", code: "TS1005", column: 21),
  Rejection(source: "switch (a) { default }", code: "TS1005", column: 22),
  Rejection(source: "switch a { }", code: "TS1005", column: 8),
  Rejection(source: "switch (a) { case: f() }", code: "TS1109", column: 18),
] {
  let failure = first_error(shell(row.source))
  assert failure.code == row.code and failure.span.start == prefix.byte_len() + row.column - 1, row.source
  let deferred = row.code in ["TS1113", "TS1107"]
  assert failure.category == .Semantic or !deferred, row.source
  assert failure.category != .Semantic or deferred, row.source
}
assert first_error(shell("switch (a) { default: f(); default: f() }")).message == "A 'default' clause cannot appear more than once in a 'switch' statement."
assert first_error(shell("switch (a) { f() }")).message == "'case' or 'default' expected."
assert first_error(shell("switch (a) { case 1 f() }")).message == "':' expected."
assert first_error(shell("switch a { }")).message == "'(' expected."
let duplicate_then_syntax = first_error(shell("switch (a) { default: f(); default: f() } return ("))
assert duplicate_then_syntax.category != .Semantic

## A comma in the head or a label is valid TypeScript that XTS does not parse yet, so it is rejected at the comma.
for row in [Rejection(source: "switch (a, b) { }", code: "unsupported", column: 10), Rejection(source: "switch (a) { case 1, 2: }", code: "unsupported", column: 20)] {
  let failure = first_error(shell(row.source))
  assert failure.category == .Unsupported and failure.message == "Unsupported syntax", row.source
  assert failure.span.start == prefix.byte_len() + row.column - 1, row.source
}

## The case block is one lexical scope and var declarations hoist through it, as in a function body.
for source in [
  "switch (a) { case 1: let x = 1; case 2: let x = 2 }",
  "switch (a) { case 1: let x = 1; case 2: var x = 2 }",
  "switch (a) { case 1: function g() {} case 2: function g() {} }",
  "switch (a) { case 1: let g = 1; case 2: function g() {} }",
  "let q = 1; { var q = 2 }",
  "{ var q = 2 } let q = 1",
  "switch (a) { case 1: var y = 1 } let y = 2",
] {
  let failure = first_error(shell(source))
  assert failure.category == .Unsupported and failure.message.starts_with("Unsupported syntax: redeclaration of"), source
}
for source in [
  "{ let q = 1 } { let q = 2 }",
  "{ let q = 1 } let q = 2",
  "let q = 1; { let q = 2 }",
  "switch (a) { case 1: { let x = 1 } case 2: { let x = 2 } }",
  "switch (a) { case 1: let x = 1 } switch (b) { case 1: let x = 2 }",
  "var q = 1; { var q = 2 }",
] {
  assert first_error(shell(source)).code == "none", source
}

## An import is kept exactly when a reference outside the shadowing scope resolves to it, as in Microsoft 7.1.2 emit.
type Kept = {source: Str, kept: List[Str]}
for row in [
  Kept("switch (k) { case 1: let a = 1; return a; default: return b }", ["b"]),
  Kept("switch (k) { case a: return 1; default: return 2 }", ["a"]),
  Kept("switch (a) { default: return 2 }", ["a"]),
  Kept("{ let a = 1; g(a) } return b", ["b"]),
  Kept("{ let a = 1; g(a) } return a + b", ["a", "b"]),
  Kept("{ function a() {} a() } return b", ["b"]),
  Kept("switch (k) { case 1: function a() {} a() } return b", ["b"]),
  Kept("switch (k) { case 1: let a = 1; case 2: g(a) } return b", ["b"]),
  Kept("switch (k) { case a: let a = 1; break } return b", ["b"]),
  Kept("return k?.[a]?.(b)", ["a", "b"]),
  Kept("return a?.b + b", ["a", "b"]),
] {
  let module = "import { a, b } from './x'; export function f(k: any) { " + row.source + " }"
  let code = emitted(module)
  let lines = [line for line in code.split("\n") if line.starts_with("import")]
  assert lines == (if row.kept.is_empty() { [] } else { [f"import {{ {row.kept.join(", ")} }} from './x.js';"] }), row.source
}

print "switch and block tests passed"
