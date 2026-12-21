use src.core.model
use src.emit.printer
use src.parser.parser

const prefix = "export default function host() { "

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "optional.ts", text:))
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

pure returned(text: Str) -> model.ValueExpression {
  let parsed = parse(shell("return " + text))
  if parsed.diagnostics.is_empty() and parsed.statements.len() == 1 {
    if let .Implementation(function) = parsed.statements[0].kind {
      if function.body.len() == 1 {
        if let .ReturnValue(value) = function.body[0] { return value }
      }
    }
  }
  .ReadName("missing")
}

pure name(text: Str) -> model.ValueExpression {
  .ReadName(text)
}

pure same_value(left: model.ValueExpression, right: model.ValueExpression) -> Bool {
  left == right
}

## A chain link wraps what precedes it; a parenthesis ends the chain and a later access is ordinary.
assert same_value(returned("a?.b"), .OptionalAccess(name("a"), "b"))
assert same_value(returned("a?.[b]"), .OptionalIndex(name("a"), name("b")))
assert same_value(returned("a?.(b)"), .OptionalCall(name("a"), [name("b")]))
assert same_value(returned("a?.b.c"), .PropertyAccess(.OptionalAccess(name("a"), "b"), "c"))
assert same_value(returned("(a?.b).c"), .PropertyAccess(.ParenthesizedValue(.OptionalAccess(name("a"), "b")), "c"))
assert same_value(returned("a?.b()"), .Apply(.OptionalAccess(name("a"), "b"), []))
assert same_value(returned("a?.b?.[c]"), .OptionalIndex(.OptionalAccess(name("a"), "b"), name("c")))
assert same_value(returned("a?.b ?? c"), .Binary(.OptionalAccess(name("a"), "b"), .NullishCoalescing, name("c")))
assert same_value(returned("a\n?.b"), .OptionalAccess(name("a"), "b"))
assert same_value(returned("a?.\nb"), .OptionalAccess(name("a"), "b"))

## Chains print with the spelling tsc keeps, and a non-null assertion is erased inside them.
type Print = {source: Str, code: Str}
for row in [
  Print(source: "return a?.b", code: "return a?.b;"),
  Print(source: "return a?.[0]", code: "return a?.[0];"),
  Print(source: "return a?.()", code: "return a?.();"),
  Print(source: "return a?.b.c", code: "return a?.b.c;"),
  Print(source: "return a?.b!.c", code: "return a?.b.c;"),
  Print(source: "return a?.b!", code: "return a?.b;"),
  Print(source: "return (a?.b).c", code: "return (a?.b).c;"),
  Print(source: "return a?.b?.c", code: "return a?.b?.c;"),
  Print(source: "return a?.b()", code: "return a?.b();"),
  Print(source: "return a.b?.()", code: "return a.b?.();"),
  Print(source: "return a?.b[0]", code: "return a?.b[0];"),
  Print(source: "return a?.b?.[c]?.(s)", code: "return a?.b?.[c]?.(s);"),
  Print(source: "return a ?. b", code: "return a?.b;"),
  Print(source: "return a?. b", code: "return a?.b;"),
  Print(source: "return a\n?.b", code: "return a?.b;"),
  Print(source: "return a?.b\n(c)", code: "return a?.b(c);"),
  Print(source: "return a?.new", code: "return a?.new;"),
  Print(source: "return typeof a?.b", code: "return typeof a?.b;"),
  Print(source: "return -a?.b", code: "return -a?.b;"),
  Print(source: "return a?.b ?? c", code: "return a?.b ?? c;"),
  Print(source: "return a?.b ** 2", code: "return a?.b ** 2;"),
  Print(source: "return a?.b as any", code: "return a?.b;"),
  Print(source: "delete a?.b", code: "delete a?.b;"),
  Print(source: "(a?.b).c = 1", code: "(a?.b).c = 1;"),
  Print(source: "(a?.b).c++", code: "(a?.b).c++;"),
  Print(source: "a?.b()", code: "a?.b();"),
  Print(source: "a?.()", code: "a?.();"),
] {
  assert emitted(shell(row.source)) == prefix + row.code + " }", row.source
}

## Diagnostics carry the Microsoft 7.1.2 code and the column tsc reports on the statement's line.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "a?.b = 1", code: "TS2779", column: 1),
  Rejection(source: "a?.b += 1", code: "TS2779", column: 1),
  Rejection(source: "a?.b ||= 1", code: "TS2779", column: 1),
  Rejection(source: "a?.[0] = 1", code: "TS2779", column: 1),
  Rejection(source: "(a?.b) = 1", code: "TS2779", column: 1),
  Rejection(source: "(a?.b as any) = 1", code: "TS2779", column: 1),
  Rejection(source: "a?.b!.c = 1", code: "TS2779", column: 1),
  Rejection(source: "return a?.b.c = 1", code: "TS2779", column: 8),
  Rejection(source: "a?.b++", code: "TS2777", column: 1),
  Rejection(source: "++a?.b", code: "TS2777", column: 3),
  Rejection(source: "(a?.b)++", code: "TS2777", column: 1),
  Rejection(source: "(a?.b)!++", code: "TS2777", column: 1),
  Rejection(source: "a?.b.c++", code: "TS2777", column: 1),
  Rejection(source: "a?.b!++", code: "TS2777", column: 1),
  Rejection(source: "a?.b()++", code: "TS2357", column: 1),
  Rejection(source: "for (a?.b of c) {}", code: "TS2781", column: 6),
  Rejection(source: "for ((a?.b) of c) {}", code: "TS2781", column: 6),
  Rejection(source: "for (a?.b in c) {}", code: "TS2780", column: 6),
  Rejection(source: "return new a?.b()", code: "TS1209", column: 13),
  Rejection(source: "return a?.b`x`", code: "TS1358", column: 12),
  Rejection(source: "return a?.`x`", code: "TS1358", column: 11),
  Rejection(source: "return a?.b.c`x`", code: "TS1358", column: 14),
  Rejection(source: "return a?.b()`x`", code: "TS1358", column: 14),
  Rejection(source: "return a?.b[0]`x`", code: "TS1358", column: 15),
  Rejection(source: "return a?.b!.c`x`", code: "TS1358", column: 15),
  Rejection(source: "return a?.b!()`x`", code: "TS1358", column: 15),
  Rejection(source: "return a?.b!?.c`x`", code: "TS1358", column: 16),
  Rejection(source: "return a?.#x", code: "TS18030", column: 11),
  Rejection(source: "return a?. #x", code: "TS18030", column: 12),
  Rejection(source: "return a?.b.#x", code: "TS18030", column: 13),
  Rejection(source: "return a?.b!.#x", code: "TS18030", column: 14),
  Rejection(source: "return a?.[0].#x", code: "TS18030", column: 15),
  Rejection(source: "return a?.;", code: "TS1003", column: 11),
  Rejection(source: "return a?.)", code: "TS1003", column: 11),
  Rejection(source: "return a?.+1", code: "TS1003", column: 11),
] {
  let failure = first_error(shell(row.source))
  assert failure.code == row.code and failure.span.start == prefix.byte_len() + row.column - 1, row.source
  let deferred = row.code in ["TS2779", "TS2777", "TS2357", "TS2780", "TS2781"]
  assert failure.category == .Semantic or !deferred, row.source
  assert failure.category != .Semantic or deferred, row.source
}
assert first_error(shell("a?.b = 1")).message == "The left-hand side of an assignment expression may not be an optional property access."
assert first_error(shell("a?.b++")).message == "The operand of an increment or decrement operator may not be an optional property access."
assert first_error(shell("return new a?.b()")).message == "Invalid optional chain from new expression. Did you mean to call 'a()'?"
assert first_error(shell("a?.b = 1; return (")).category != .Semantic

## A non-null assertion or a parenthesis ends the chain, so a template after it is a tag XTS does not parse, not TS1358.
for source in ["return a?.b!`x`", "return a?.b!!`x`", "return (a?.b)`x`"] {
  let failure = first_error(shell(source))
  assert failure.category == .Unsupported and failure.code == "unsupported", source
}

## Explicit type arguments after the chain link are a valid form XTS does not parse yet.
let generic = first_error(shell("return a?.<number>(b)"))
assert generic.category == .Unsupported and generic.message == "Unsupported syntax: type arguments in a call"
assert generic.span.start == prefix.byte_len() + 10

print "optional chain tests passed"
