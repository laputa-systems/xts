use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.program

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "calltypes.ts", text:))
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

## Type arguments in an expression are erased the way Microsoft 7.1.2 erases them, and a less-than that tsc's speculative parse keeps as a comparison stays one.
type Row = {source: Str, code: Str}
for row in [
  Row(source: "export const x = f<number>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = a.b<string, number>(c);", code: "export const x = a.b(c);"),
  Row(source: "export const x = a?.b<number>(c);", code: "export const x = a?.b(c);"),
  Row(source: "export const x = f?.<number>(1);", code: "export const x = f?.(1);"),
  Row(source: "export const x = a < b > (c);", code: "export const x = a(c);"),
  Row(source: "export const x = a < b > c;", code: "export const x = a < b > c;"),
  Row(source: "export const x = a < b >> c;", code: "export const x = a < b >> c;"),
  Row(source: "export const x = f(a < b, c > 1);", code: "export const x = f(a < b, c > 1);"),
  Row(source: "export const x = a < b, c > (1);", code: "export const x = a(1);"),
  Row(source: "export const x = f<number>;", code: "export const x = f;"),
  Row(source: "export const x = f<number> ?? 1;", code: "export const x = f ?? 1;"),
  Row(source: "export const x = f<number> as any;", code: "export const x = f;"),
  Row(source: "export const x = f<Array<number>>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<{ a: number }>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<() => void>(g);", code: "export const x = f(g);"),
  Row(source: "export const x = f<number | string>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<number>(1)(2);", code: "export const x = f(1)(2);"),
  Row(source: "export const x = f<number>(1)<string>(2);", code: "export const x = f(1)(2);"),
  Row(source: "export const x = a.b<number>(c).d<string>(e);", code: "export const x = a.b(c).d(e);"),
  Row(source: "export const x = f<number[]>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<[number, string]>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<Map<string, Array<number>>>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = a < b || c > (d);", code: "export const x = a < b || c > (d);"),
  Row(source: "export const x = a < b > +c;", code: "export const x = a < b > +c;"),
  Row(source: "export const x = a < b >= c;", code: "export const x = a < b >= c;"),
  Row(source: "export const x = 1 < 2 > (3);", code: "export const x = 1(3);"),
  Row(source: "export const x = a < b > \n(c);", code: "export const x = a(c);"),
  Row(source: "export const x = f<number>\n(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<number>[0];", code: "export const x = f < number > [0];"),
  Row(source: "export const x = f<number> + 1;", code: "export const x = f < number > +1;"),
  Row(source: "export const x = f<T extends U ? X : Y>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = new K<number>(1);", code: "export const x = new K(1);"),
  Row(source: "export const x = f<number>(1) ? a : b;", code: "export const x = f(1) ? a : b;"),
  Row(source: "export const x = a < b ? c : d > (e);", code: "export const x = a < b ? c : d > (e);"),
  Row(source: "export const x = (a < b) > (c);", code: "export const x = (a < b) > (c);"),
  Row(source: "export const x = f<number>()!;", code: "export const x = f();"),
  Row(source: "export const x = f<number>(...a);", code: "export const x = f(...a);"),
  Row(source: "export function g() { return f<number>(1); }", code: "export function g() { return f(1); }"),
  Row(source: "export const x = [f<number>(1), g<string>(2)];", code: "export const x = [f(1), g(2)];"),
  Row(source: "export function g() { f<number>(1); }", code: "export function g() { f(1); }"),
  Row(source: "export function g() { a < b > (c); }", code: "export function g() { a(c); }"),
  Row(source: "export function g() { return a < b; }", code: "export function g() { return a < b; }"),
  Row(source: "export function g() { if (a < b && c > (d)) { return 1; } return 0; }", code: "export function g() { if (a < b && c > (d)) { return 1; } return 0; }"),
  Row(source: "export function g() { for (let i = 0; i < n; i++) { f<number>(i); } }", code: "export function g() { for (let i = 0; i < n; i++) { f(i); } }"),
  Row(source: "export function g() { return a.b<number>(c) < d; }", code: "export function g() { return a.b(c) < d; }"),
  Row(source: "export const x = f<number>(1) < 2;", code: "export const x = f(1) < 2;"),
  Row(source: "export const x = i < n && j > (k);", code: "export const x = i < n && j > (k);"),
  Row(source: "export const x = a < (b) > (c);", code: "export const x = a(c);"),
  Row(source: "export const x = f<A, B<C>>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<number>(a, b)(c);", code: "export const x = f(a, b)(c);"),
  Row(source: "export const x = (f<number>)(1);", code: "export const x = (f)(1);"),
  Row(source: "export const x = f<number>!(1);", code: "export const x = f < number > !(1);"),
  Row(source: "export const x = typeof f<number>;", code: "export const x = typeof f;"),
  Row(source: "export const x = f<number>?.(1);", code: "export const x = f?.(1);"),
  Row(source: "export const x = a?.[0]<number>(1);", code: "export const x = a?.[0](1);"),
  Row(source: "export const x = f<readonly string[]>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<keyof A>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<A['k']>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<A & B>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<'a'>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<true>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<void>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<this>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<A.B>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<(a: number) => void>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<new () => A>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<{ [k: string]: number }>(1);", code: "export const x = f(1);"),
  Row(source: "export const x = f<number>(a)\n(c);", code: "export const x = f(a)(c);"),
  Row(source: "export const x = a\n< b > (c);", code: "export const x = a(c);"),
  Row(source: "export default f<number>(1);", code: "export default f(1);"),
  Row(source: "export const x = f < number > 1;", code: "export const x = f < number > 1;"),
  Row(source: "export const x = a < b > ! c;", code: "export const x = a < b > !c;"),
  Row(source: "export const x = a < b > ~ c;", code: "export const x = a < b > ~c;"),
  Row(source: "export const x = a < b > ++c;", code: "export const x = a < b > ++c;"),
  Row(source: "export const x = a < b > typeof c;", code: "export const x = a < b > typeof c;"),
  Row(source: "export const x = a < b > in c;", code: "export const x = a in c;"),
  Row(source: "export const x = a < b > instanceof c;", code: "export const x = a instanceof c;"),
  Row(source: "export const x = a < b > ? c : d;", code: "export const x = a ? c : d;"),
  Row(source: "export const x = a < b > = c;", code: "export const x = a = c;"),
] {
  assert emitted(row.source) == row.code, row.source
}

## An empty list, a trailing comma, and an instantiation expression followed by a property access are rejected where tsc rejects them.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "export const x = f<number>.y;", code: "TS1477", column: 19),
  Rejection(source: "export const x = f<number>?.y;", code: "TS1477", column: 19),
  Rejection(source: "export const x = f<>(1);", code: "TS1099", column: 19),
  Rejection(source: "export const x = f<number,>(1);", code: "TS1009", column: 26),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert emitted(row.source) == "emit error", row.source
}

## Forms whose type arguments or call XTS does not parse yet stay Unsupported rather than printing a guess.
for source in [
  "export const x = a<number>`x`;",
  "export const x = f<-1>(1);",
  "export const x = f<1n>(1);",
  "export const x = f<typeof a>(1);",
  "f<number>;",
  "export const x = new K<number>;",
  "export function g() { f<number>; }",
  "export const x = f<unique symbol>(1);",
  "export const x = f<import('m').T>(1);",
] {
  assert first_error(source).category == .Unsupported, source
  assert emitted(source) == "emit error", source
}

## Checking, linking and bundling report Unsupported for a call with type arguments and emit nothing.
let config = p"tests/project/tsconfig.json".read_text()?
for text in ["declare const f: any\nexport const x = f<number>(1)", "declare const a: any\nexport const x = a < a > (a)"] {
  for operation in [program.Check, program.CheckedEmit, program.Bundle, program.CheckedBundle] {
    let result = program.compile({"main.ts": text, "tsconfig.json": config, "ambient.d.ts": ""}, operation)
    assert result.artifacts.is_empty() and result.bundle == "", text
    assert result.diagnostics[0].category == .Unsupported, text
  }
}

print "calltypes tests passed"
