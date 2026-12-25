use src.core.model
use src.emit.printer
use src.parser.parser

const prefix = "export default function host() { "

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "labels.ts", text:))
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

pure same(left: List[model.FunctionStatement], right: List[model.FunctionStatement]) -> Bool {
  left == right
}

## A label wraps the one statement it names, and a jump keeps its target.
assert same(body("x: while (a) { break x }"), [
  .Labeled("x", [.While(.ReadName("a"), model.inline([.BreakTo("x")]))]),
])
assert same(body("a: b: for (;;) { continue a }"), [
  .Labeled("a", [.Labeled("b", [.ForLoop(null, null, null, model.inline([.ContinueTo("a")]))])]),
])
assert same(body("x: ;"), [.Labeled("x", [])])
assert same(body("while (a) { break }"), [.While(.ReadName("a"), model.inline([.Break]))])

assert same(body("x: { break x }"), [.Labeled("x", [.NestedBlock(model.inline([.BreakTo("x")]))])])
assert same(body("x: switch (a) { default: break x }"), [.Labeled("x", [.Switch(.ReadName("a"), [.DefaultCase, .BreakTo("x")])])])

## Labels print before their statement, and an empty labeled statement keeps its semicolon.
type Print = {source: Str, code: Str}
for row in [
  Print(source: "x: while (a) { break x }", code: "x: while (a) { break x; }"),
  Print(source: "x: while (a) { continue x }", code: "x: while (a) { continue x; }"),
  Print(source: "x: do { continue x } while (a)", code: "x: do { continue x; } while (a);"),
  Print(source: "a: b: while (a) { continue a }", code: "a: b: while (a) { continue a; }"),
  Print(source: "x: for (;;) { y: for (;;) { continue x } }", code: "x: for (; ; ) { y: for (; ; ) { continue x; } }"),
  Print(source: "x: for (const k of a) { if (k) { continue x } else { break x } }", code: "x: for (const k of a) { if (k) { continue x; } else { break x; } }"),
  Print(source: "x: for (const k in a) { break x }", code: "x: for (const k in a) { break x; }"),
  Print(source: "x: while (a) { }\nx: while (b) { }", code: "x: while (a) { } x: while (b) { }"),
  Print(source: "x: f()", code: "x: f();"),
  Print(source: "x: return 1", code: "x: return 1;"),
  Print(source: "x: ;", code: "x: ;"),
  Print(source: "x: if (a) { break x }", code: "x: if (a) { break x; }"),
  Print(source: "x: try { break x } catch (e) { }", code: "x: try { break x; } catch (e) { }"),
  Print(source: "async: while (a) { break async }", code: "async: while (a) { break async; }"),
  Print(source: "of: while (a) { }", code: "of: while (a) { }"),
  Print(source: "x: while (a) { break\nf() }", code: "x: while (a) { break; f(); }"),
  Print(source: "x: { break x }", code: "x: { break x; }"),
  Print(source: "x: { f(); break x; }", code: "x: { f(); break x; }"),
  Print(source: "x: { y: { break x } }", code: "x: { y: { break x; } }"),
  Print(source: "x: { while (a) { break x } }", code: "x: { while (a) { break x; } }"),
  Print(source: "x: { y: while (a) { continue y } }", code: "x: { y: while (a) { continue y; } }"),
  Print(source: "x: while (a) { y: { continue x } }", code: "x: while (a) { y: { continue x; } }"),
  Print(source: "x: { }", code: "x: { }"),
  Print(source: "x: switch (a) { case 1: break x; default: break }", code: "x: switch (a) { case 1: break x; default: break; }"),
  Print(source: "x: switch (a) { case 1: while (b) { continue } }", code: "x: switch (a) { case 1: while (b) { continue; } }"),
  Print(source: "switch (a) { case 1: x: { break x } }", code: "switch (a) { case 1: x: { break x; } }"),
  Print(source: "x: switch (a) { }", code: "x: switch (a) { }"),
] {
  assert emitted(shell(row.source)) == prefix + row.code + " }", row.source
}

## Diagnostics carry the Microsoft 7.1.2 code and the column tsc reports on the statement's line.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "break y", code: "TS1107", column: 1),
  Rejection(source: "while (a) { break y }", code: "TS1107", column: 13),
  Rejection(source: "while (a) { continue y }", code: "TS1107", column: 13),
  Rejection(source: "x: while (a) { (() => { break x })() }", code: "TS1107", column: 25),
  Rejection(source: "x: while (a) { function g() { continue x } }", code: "TS1107", column: 31),
  Rejection(source: "x: if (a) { continue x }", code: "TS1115", column: 13),
  Rejection(source: "x: if (a) { while (b) { } }\ny: if (a) { while (b) { continue y } }", code: "TS1115", column: 25),
  Rejection(source: "x: x: while (a) { }", code: "TS1114", column: 4),
  Rejection(source: "x: while (a) { x: while (b) { } }", code: "TS1114", column: 16),
  Rejection(source: "x: let q = 1", code: "TS1344", column: 1),
  Rejection(source: "x: const q = 1", code: "TS1344", column: 1),
  Rejection(source: "x: var q = 1", code: "TS1344", column: 1),
  Rejection(source: "x: function g() { }", code: "TS1344", column: 1),
  Rejection(source: "x: type T = number", code: "TS1344", column: 1),
  Rejection(source: "x: interface I { }", code: "TS1344", column: 1),
  Rejection(source: "x: enum E { A }", code: "TS1344", column: 1),
  Rejection(source: "x: namespace N { }", code: "TS1344", column: 1),
  Rejection(source: "x: abstract class C { }", code: "TS1344", column: 1),
  Rejection(source: "x: declare const d: number", code: "TS1344", column: 1),
  Rejection(source: "x: import a = b", code: "TS1344", column: 1),
  Rejection(source: "x: using u = null", code: "TS1344", column: 1),
  Rejection(source: "x: { break }", code: "TS1107", column: 6),
  Rejection(source: "x: { continue }", code: "TS1107", column: 6),
  Rejection(source: "x: { continue x }", code: "TS1115", column: 6),
  Rejection(source: "x: { while (a) { continue x } }", code: "TS1115", column: 18),
  Rejection(source: "x: switch (a) { case 1: continue x }", code: "TS1115", column: 25),
  Rejection(source: "x: switch (a) { case 1: continue }", code: "TS1107", column: 25),
  Rejection(source: "x: { (() => { break x })() }", code: "TS1107", column: 15),
  Rejection(source: "x: { x: { } }", code: "TS1114", column: 6),
  Rejection(source: "x: switch (a) { case 1: x: { } }", code: "TS1114", column: 25),
] {
  let failure = first_error(shell(row.source))
  let lines = row.source.split("\n")
  let offset = if lines.len() == 1 { prefix.byte_len() + row.column - 1 } else { prefix.byte_len() + lines[0].byte_len() + row.column }
  assert failure.code == row.code and failure.category == .Semantic and failure.span.start == offset, row.source
}
assert first_error(shell("x: x: while (a) { }")).message == "Duplicate label 'x'."
assert first_error(shell("x: let q = 1")).message == "A label is not allowed here."
assert first_error(shell("x: if (a) { continue x }")).message == "A 'continue' statement can only jump to a label of an enclosing iteration statement."
assert first_error(shell("x: let q = 1; return (")).category != .Semantic

## A label does not survive its statement, so a sibling may reuse it and a jump after it has no target.
assert first_error(shell("x: while (a) { }\nx: while (b) { }")).code == "none"
assert first_error(shell("x: while (a) { } while (b) { break x }")).code == "TS1107"

## A label is not a reference, so an import with the same name is still elided.
type Kept = {source: Str, kept: List[Str]}
for row in [
  Kept("a: while (k) { break a }", []),
  Kept("a: while (k) { break a } return b", ["b"]),
  Kept("a: while (k) { k = a; break a }", ["a"]),
  Kept("a: { return b }", ["b"]),
  Kept("a: switch (k) { case a: break a }", ["a"]),
] {
  let module = "import { a, b } from './x'; export function f(k: any) { " + row.source + " }"
  let lines = [line for line in emitted(module).split("\n") if line.starts_with("import")]
  assert lines == (if row.kept.is_empty() { [] } else { [f"import {{ {row.kept.join(", ")} }} from './x.js';"] }), row.source
}

print "label tests passed"
