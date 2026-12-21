use src.core.model
use src.emit.printer
use src.parser.parser

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "operators.ts", text:))
}

pure shell(text: Str) -> Str {
  "export default function host() { " + text + " }"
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

pure returned(text: Str) -> model.ValueExpression {
  let statements = body("return " + text)
  if statements.len() == 1 {
    if let .ReturnValue(value) = statements[0] { return value }
  }
  .ReadName("missing")
}

pure name(text: Str) -> model.ValueExpression {
  .ReadName(text)
}

pure binary(left: model.ValueExpression, operator: model.BinaryOperator, right: model.ValueExpression) -> model.ValueExpression {
  .Binary(left, operator, right)
}

pure same_value(left: model.ValueExpression, right: model.ValueExpression) -> Bool {
  left == right
}

pure same_statements(left: List[model.FunctionStatement], right: List[model.FunctionStatement]) -> Bool {
  left == right
}

pure same_optional(left: model.ValueExpression?, right: model.ValueExpression) -> Bool {
  if let present = left { return present == right }
  false
}

pure same_init(left: model.ForInit?, right: model.ForInit) -> Bool {
  if let present = left { return present == right }
  false
}

## Precedence climbing follows the ECMAScript table: each row binds tighter than the one before it.
assert same_value(returned("a + b * c"), binary(name("a"), .Add, binary(name("b"), .Multiply, name("c"))))
assert same_value(returned("a * b + c"), binary(binary(name("a"), .Multiply, name("b")), .Add, name("c")))
assert same_value(returned("a - b - c"), binary(binary(name("a"), .Subtract, name("b")), .Subtract, name("c")))
assert same_value(returned("a / b % c"), binary(binary(name("a"), .Divide, name("b")), .Remainder, name("c")))
assert same_value(returned("a ** b ** c"), binary(name("a"), .Exponent, binary(name("b"), .Exponent, name("c"))))
assert same_value(returned("a * b ** c"), binary(name("a"), .Multiply, binary(name("b"), .Exponent, name("c"))))
assert same_value(returned("a + b << c"), binary(binary(name("a"), .Add, name("b")), .ShiftLeft, name("c")))
assert same_value(returned("a << b < c"), binary(binary(name("a"), .ShiftLeft, name("b")), .Less, name("c")))
assert same_value(returned("a < b == c"), binary(binary(name("a"), .Less, name("b")), .LooseEqual, name("c")))
assert same_value(returned("a == b & c"), binary(binary(name("a"), .LooseEqual, name("b")), .BitwiseAnd, name("c")))
assert same_value(returned("a & b ^ c | d"), binary(binary(binary(name("a"), .BitwiseAnd, name("b")), .BitwiseXor, name("c")), .BitwiseOr, name("d")))
assert same_value(returned("a | b && c"), binary(binary(name("a"), .BitwiseOr, name("b")), .LogicalAnd, name("c")))
assert same_value(returned("a || b && c"), binary(name("a"), .LogicalOr, binary(name("b"), .LogicalAnd, name("c"))))
assert same_value(returned("a ?? b ?? c"), binary(binary(name("a"), .NullishCoalescing, name("b")), .NullishCoalescing, name("c")))
assert same_value(returned("a in b instanceof c"), binary(binary(name("a"), .InOperator, name("b")), .InstanceOf, name("c")))
assert same_value(returned("a >>> b >> c"), binary(binary(name("a"), .UnsignedShiftRight, name("b")), .ShiftRight, name("c")))
assert same_value(returned("a >= b <= c"), binary(binary(name("a"), .GreaterEqual, name("b")), .LessEqual, name("c")))
assert same_value(returned("a !== b != c === d"), binary(binary(binary(name("a"), .StrictNotEqual, name("b")), .NotEqual, name("c")), .StrictEqual, name("d")))
assert same_value(returned("(a + b) * c"), binary(.ParenthesizedValue(binary(name("a"), .Add, name("b"))), .Multiply, name("c")))

## A unary operand binds tighter than every binary operator, so the unary applies first.
assert same_value(returned("-a * b"), binary(.Unary(.Minus, name("a")), .Multiply, name("b")))
assert same_value(returned("!a >>> b"), binary(.Negate(name("a")), .UnsignedShiftRight, name("b")))
assert same_value(returned("typeof a + b"), binary(.TypeOfValue(name("a")), .Add, name("b")))
assert same_value(returned("~a & +b"), binary(.Unary(.BitwiseNot, name("a")), .BitwiseAnd, .Unary(.Plus, name("b"))))
assert same_value(returned("void a ?? b"), binary(.Unary(.VoidOperator, name("a")), .NullishCoalescing, name("b")))
assert same_value(returned("-a.b"), .Unary(.Minus, .PropertyAccess(name("a"), "b")))
assert same_value(returned("- -a"), .Unary(.Minus, .Unary(.Minus, name("a"))))
assert same_value(returned("a - -b"), binary(name("a"), .Subtract, .Unary(.Minus, name("b"))))
assert same_value(returned("a ** -b"), binary(name("a"), .Exponent, .Unary(.Minus, name("b"))))
assert same_value(returned("(-a) ** b"), binary(.ParenthesizedValue(.Unary(.Minus, name("a"))), .Exponent, name("b")))
assert same_value(returned("++a ** b"), binary(.PrefixUpdate(.Increment, name("a")), .Exponent, name("b")))
assert same_value(returned("a++ ** b"), binary(.Update(name("a"), .Increment), .Exponent, name("b")))
assert same_value(returned("-a as number"), .AsExpression(.Unary(.Minus, name("a")), .NamedType(["number"], [])))
assert same_value(returned("a + b as number"), .AsExpression(binary(name("a"), .Add, name("b")), .NamedType(["number"], [])))

## Operators print with single spaces, so adjacent signs never fuse into an update operator.
for source_text in [
  "return a + b * c - d / e % f;", "return a ** b ** c;", "return (-a) ** b;", "return a << b >> c >>> d;", "return a < b && b <= c || a != b;",
  "return a == b === (c != d);", "return a & b | c ^ d;", "return a ?? b ?? c;", "return (a || b) ?? c;", "return a ?? (b && c);",
  "return a - -b;", "return a + +b;", "return - -a;", "return + +a;", "return - --a;", "return + ++a;", "return a-- - --b;", "return a + ++b;",
  "return ~-a;", "return void a;", "return typeof a + typeof b;", "return !a;", "return a ? -b : +c;",
  "return a / b / c;", "return (a, b);", "return (0, a);",
] {
  assert emitted(shell(source_text)) == shell(source_text), source_text
}
for pair in [
  ["return - - a", "return - -a;"], ["return a+b*c", "return a + b * c;"], ["return a<b", "return a < b;"], ["return a>>>b>>c", "return a >>> b >> c;"],
  ["return a/b", "return a / b;"], ["return a%b", "return a % b;"],
] {
  assert emitted(shell(pair[0])) == shell(pair[1]), pair[0]
}

## Every compound assignment keeps its spelling.
for operator in ["+=", "-=", "*=", "/=", "%=", "**=", "<<=", ">>=", ">>>=", "&=", "|=", "^=", "&&=", "||=", "??="] {
  assert emitted(shell(f"a {operator} b;")) == shell(f"a {operator} b;"), operator
  assert emitted(shell(f"o.x {operator} b;")) == shell(f"o.x {operator} b;"), operator
  assert emitted(shell(f"o[a] {operator} b;")) == shell(f"o[a] {operator} b;"), operator
}
assert emitted(shell("++a; --b; a++; b--;")) == shell("++a; --b; a++; b--;")

## Statements: loops, jumps and for heads.
for source_text in [
  "while (a) { b--; }", "do { a++; } while (a < 3);", "for (; ; ) { break; }", "for (let i = 0; i < 3; i++) { continue; }",
  "for (var i = 0, j = 1; i < j; i++, j--) { }", "for (a = 0, b = 1; a < b; a++, b--) { }", "for (const x of o) { a += x; }",
  "for (var k in o) { a++; }", "for (a of o) { b++; }", "for (o.x in o) { b++; }", "for (const [k, v] of o) { a += k * v; }",
  "for (let { x, y: [z] } of o) { a += x + z; }", "for (let i = 0; ; i++) { if (i > 3) { break; } }", "while (a) { while (b) { break; } continue; }",
] {
  assert emitted(shell(source_text)) == shell(source_text), source_text
}
assert emitted(shell("do a++; while (a < 3)")) == shell("do a++; while (a < 3);")
assert emitted(shell("while (a) if (b) break; else continue")) == shell("while (a) if (b) break; else continue;")
assert emitted(shell("for (const x of o) a += x")) == shell("for (const x of o) a += x;")
let counted = body("for (let i = 0; i < 3; i++) { a += i }")
assert counted.len() == 1
if let .ForLoop(init, condition, update, nested) = counted[0] {
  let declared = model.Declarator(target: .NamePattern("i"), annotation: null, initializer: .Scalar(.NumberLiteral("0")))
  assert same_init(init, .InitDeclaration(.Let, [declared]))
  assert same_optional(condition, binary(name("i"), .Less, .Scalar(.NumberLiteral("3"))))
  assert same_optional(update, .Update(name("i"), .Increment))
  assert same_statements(nested.statements, [.Evaluate(.Assignment(name("a"), .AddAssign, name("i")))])
} else { exit 1 }
let iteration = body("for (const k in o) { a++ }")
assert same_statements(iteration, [.ForEach(.IterateKeys, .Declared(.Const, .NamePattern("k")), name("o"), model.inline([.Evaluate(.Update(name("a"), .Increment))]))])
let iteration_values = body("for (a of o) b++")
assert same_statements(iteration_values, [.ForEach(.IterateValues, .Existing(name("a")), name("o"), model.bare([.Evaluate(.Update(name("b"), .Increment))]))])
assert same_statements(body("while (a) { break }"), [.While(name("a"), model.inline([.Break]))])
assert same_statements(body("do { continue } while (a)"), [.DoWhile(model.inline([.Continue]), name("a"))])
assert same_statements(body("for (;;) {}"), [.ForLoop(null, null, null, model.inline([]))])

## Valid forms parse with no diagnostic.
for source_text in [
  "for (let i = ('x' in o) ? 1 : 0; i < 2; i++) { }", "return a < b && b > (a)", "while (a) { const f = () => 1; break }",
  "for (const x of o) { const f = () => { for (;;) { break } }; f() }", "return a / b / a", "do break; while (a)",
  "return a < (() => b)()", "for (var i = 0; i < 3; i++) { var i }", "for (let i of o) { if (a) { let i = 1 } }",
] {
  assert parse(shell(source_text)).diagnostics.is_empty(), source_text
}

## Syntax errors carry the Microsoft 7.1.2 code and span.
for unary in ["-", "+", "~", "!", "typeof", "void"] {
  let source_text = f"return {unary} a ** 2"
  let failure = first_error(shell(source_text))
  let width = unary.byte_len() + 2
  assert failure.category == .Syntax and failure.code == "TS17006", source_text
  assert failure.message == f"An unary expression with the '{unary}' operator is not allowed in the left-hand side of an exponentiation expression. Consider enclosing the expression in parentheses.", source_text
  assert failure.span == model.Span(start: 40, end: 40 + width), source_text
}
let deleted = first_error(shell("return delete o.x ** 2"))
assert deleted.code == "TS17006" and deleted.span == model.Span(start: 40, end: 50)
assert parse(shell("return -a ** 2")).statements.is_empty()

## Checker grammar errors surface only without syntax errors.
let prefix_literal = first_error(shell("++1"))
assert prefix_literal.category == .Semantic and prefix_literal.code == "TS2357" and prefix_literal.span == model.Span(start: 35, end: 36)
assert first_error(shell("--o.f()")).span == model.Span(start: 35, end: 40)
for chained in [
  Unsupported(source: "++a++", construct: "", start: 36, end: 38),
  Unsupported(source: "--a--", construct: "", start: 36, end: 38),
  Unsupported(source: "++a --", construct: "", start: 37, end: 39),
] {
  let failure = first_error(shell(chained.source))
  assert failure.category == .Unsupported and failure.message == "Unsupported syntax", chained.source
  assert failure.span == model.Span(start: chained.start, end: chained.end), chained.source
}
for operand in ["++a", "--a", "++o.x", "++(a)", "++o!", "++o[a]"] {
  assert parse(shell(operand)).diagnostics.is_empty(), operand
}
for jump in ["break", "continue"] {
  let outside = first_error(shell(jump))
  assert outside.category == .Semantic and outside.code == "TS1107" and outside.message == "Jump target cannot cross function boundary.", jump
  assert outside.span == model.Span(start: 33, end: 33 + jump.byte_len()), jump
  let crossing = first_error(shell(f"while (a) {{ const f = () => {{ {jump} }}; f() }}"))
  assert crossing.code == "TS1107" and crossing.span == model.Span(start: 63, end: 63 + jump.byte_len()), jump
  let nested = first_error(shell(f"while (a) {{ if (b) {{ {jump} }} }}"))
  assert nested.code == "none", jump
}
assert first_error(shell("if (a) { break }")).code == "TS1107"
let single = first_error(shell("while (a) let x = 1"))
assert single.code == "TS1156" and single.span == model.Span(start: 43, end: 46)
assert first_error(shell("while (a) { break } break")).span == model.Span(start: 53, end: 58)
let mixed = first_error(shell("break; return ("))
assert mixed.code != "TS1107" and mixed.category != .Semantic

## Unsupported forms name themselves in source order.
type Unsupported = {source: Str, construct: Str, start: Int, end: Int}
for form in [
  Unsupported(source: "return a ?? b || c", construct: "mixed ?? with || or &&", start: 47, end: 49),
  Unsupported(source: "return a || b ?? c", construct: "mixed ?? with || or &&", start: 47, end: 49),
  Unsupported(source: "return a ?? b && c", construct: "mixed ?? with || or &&", start: 42, end: 44),
  Unsupported(source: "for ([a] of o) { }", construct: "for head target", start: 42, end: 44),
] {
  let failure = first_error(shell(form.source))
  assert failure.category == .Unsupported and failure.message == f"Unsupported syntax: {form.construct}", form.source
  assert failure.span == model.Span(start: form.start, end: form.end), form.source
}

## Heads that tsc reports as TS1188, TS1189 or TS2483 are rejected at the first token the grammar cannot place.
for form in [
  Unsupported(source: "for (const x of o, a) { }", construct: "", start: 50, end: 51),
  Unsupported(source: "for (let x, y of o) { }", construct: "", start: 43, end: 44),
  Unsupported(source: "for (var x = 1 in o) { }", construct: "", start: 44, end: 45),
  Unsupported(source: "for (let i: number of o) { }", construct: "", start: 43, end: 44),
] {
  let failure = first_error(shell(form.source))
  assert failure.category == .Unsupported and failure.message == "Unsupported syntax", form.source
  assert failure.span == model.Span(start: form.start, end: form.end), form.source
}

## Loop heads scope let and const; a var in the body collides with them.
for source_text in ["for (let i = 0; i < 3; i++) { var i = 1 }", "for (const i of o) { var i }", "for (let i in o) { if (a) { var i } }"] {
  let failure = first_error(shell(source_text))
  assert failure.category == .Unsupported and failure.message == "Unsupported syntax: redeclaration of 'i'", source_text
}
for source_text in ["for (var i = 0; i < 3; i++) { var i }", "for (let i of o) { if (a) { let i = 1 } }", "for (let i = 0; i < 1; i++) { } let i = 2", "for (let i of o) { let j = i }"] {
  assert parse(shell(source_text)).diagnostics.is_empty(), source_text
}
let hoisted = parse(shell("for (var i = 0; i < 3; i++) { } let i = 2"))
assert first_error(shell("for (var i = 0; i < 3; i++) { } let i = 2")).message == "Unsupported syntax: redeclaration of 'i'"
assert hoisted.statements.is_empty()

## A line break before ++ or -- ends the statement; it never continues as a binary operator.
for form in [
  ["x = a\n++b", "x = a; ++b;"], ["return a\n++b", "return a; ++b;"], ["x = a\n--b", "x = a; --b;"], ["a()\n++b;", "a(); ++b;"],
  ["while (a) b++\n++c;", "while (a) b++; ++c;"], ["x = a + +b", "x = a + +b;"], ["x = a+++b", "x = a++ + b;"], ["return a\n+b", "return a + b;"],
  ["x = a\n- -b", "x = a - -b;"],
] {
  assert parse(shell(form[0])).diagnostics.is_empty(), form[0]
  assert emitted(shell(form[0])) == "export default function host() { " + form[1] + " }", form[0]
}
assert first_error(shell("x = a ++b")).code == "unsupported"

## An erased assertion keeps the grouping tsc gave it, and tsc's rejections stay rejections.
for unary in [
  Unsupported(source: "return -a as number ** 2", construct: "-", start: 40, end: 42),
  Unsupported(source: "return typeof a as any ** 2", construct: "typeof", start: 40, end: 48),
  Unsupported(source: "return -a as number as any ** 2", construct: "-", start: 40, end: 42),
  Unsupported(source: "x = y || -b as number ** 2", construct: "-", start: 42, end: 44),
] {
  let failure = first_error(shell(unary.source))
  assert failure.category == .Syntax and failure.code == "TS17006", unary.source
  assert failure.message.starts_with(f"An unary expression with the '{unary.construct}' operator"), unary.source
  assert failure.span == model.Span(start: unary.start, end: unary.end), unary.source
}
for form in [
  ["return (-a as number) ** 2", "return (-a) ** 2;"], ["return a as number ** 2", "return a ** 2;"], ["return a + b as number + c", "return a + b + c;"],
  ["return a * b as number * 2", "return a * b * 2;"], ["return a - b as number - 1", "return a - b - 1;"], ["return a || b as number * 2", "return a || b * 2;"],
  ["return a + b as number < c", "return a + b < c;"], ["return a as number < c", "return a < c;"], ["return a as number * 2", "return a * 2;"],
  ["return -a as number * 2", "return -a * 2;"], ["return a + (b as number) * 2", "return a + b * 2;"],
  ["return (a as any).x", "return a.x;"], ["return (a + b as number) * 2", "return (a + b) * 2;"], ["return a - (b - c as number)", "return a - (b - c);"],
  ["return (a || b as any).x", "return (a || b).x;"], ["return a || (b && c as any)", "return a || (b && c);"], ["return (a ?? b as any) || c", "return (a ?? b) || c;"],
  ["return !(a as any)", "return !a;"], ["return !(a || b as any)", "return !(a || b);"], ["return 3 * (a * 2 as number)", "return 3 * a * 2;"],
  ["return (a + b as any) + c", "return a + b + c;"], ["return (a = b as any)", "return (a = b);"], ["return (a ? b : c as any).d", "return (a ? b : c).d;"],
  ["return ((a + b as any) as any) * 2", "return (a + b) * 2;"], ["return ({} as any).x", "return {}.x;"], ["return -(+a as number)", "return -+a;"], ["return - -a", "return - -a;"],
  ["return (a?.b as any).c", "return (a?.b).c;"], ["return (a?.b as any)()", "return (a?.b)();"], ["return (a?.b as any)[c]", "return (a?.b)[c];"], ["return (a?.() as any).c", "return (a?.()).c;"],
  ["return (a?.[b] as any).c", "return (a?.[b]).c;"], ["return (a?.b as any)?.c", "return a?.b?.c;"], ["return new (a?.b as any)()", "return new (a?.b)();"], ["return (a.b?.c() as any).d", "return (a.b?.c()).d;"],
  ["return new (a.b() as any).c()", "return new (a.b().c)();"], ["return new (a() as any).c()", "return new (a().c)();"], ["return new (a.b as any).c()", "return new a.b.c();"],
  ["return 1_0 .toString()", "return 1_0..toString();"], ["return (1 as any).toString()", "return 1..toString();"], ["return 1_5.5.toString()", "return 1_5.5.toString();"],
  ["const { x, y, } = a; return x", "const { x, y, } = a; return x;"], ["const [x, y,] = a; return x", "const [x, y,] = a; return x;"], ["const [x, , y,] = a; return x", "const [x, , y,] = a; return x;"], ["const { x, y } = a; return x", "const { x, y } = a; return x;"], ["return () => ({} as any)", "return () => ({});"], ["return (a! as any).b", "return a.b;"], ["return (a!).b", "return (a).b;"],
] {
  assert parse(shell(form[0])).diagnostics.is_empty(), form[0]
  assert emitted(shell(form[0])) == "export default function host() { " + form[1] + " }", form[0]
}
for source in ["return -(-a as number)", "return +(+a as number)", "return -(--a as number)", "return +(++a as number)"] {
  assert parse(shell(source)).diagnostics.is_empty(), source
  assert emitted(shell(source)) == "emit error", source
}
for form in [
  Unsupported(source: "return a + b as number * 2", construct: "", start: 56, end: 57),
  Unsupported(source: "return a < b as number * 2", construct: "", start: 56, end: 57),
  Unsupported(source: "return a + b as number ** 2", construct: "", start: 56, end: 57),
  Unsupported(source: "return a ** b as number ** 2", construct: "", start: 57, end: 58),
  Unsupported(source: "return a << b as number + 1", construct: "", start: 57, end: 58),
  Unsupported(source: "return a + b as number as any * 2", construct: "", start: 63, end: 64),
  Unsupported(source: "f(a + b as number * 2)", construct: "", start: 51, end: 52),
] {
  let failure = first_error(shell(form.source))
  assert failure.category == .Unsupported and failure.message == "Unsupported syntax", form.source
  assert failure.span == model.Span(start: form.start, end: form.end), form.source
}

## An assertion around a reference is still a reference.
assert emitted(shell("++(a as any)")) == "export default function host() { ++a; }"
assert emitted(shell("(a as any)++")) == "export default function host() { a++; }"
for operand in ["++(a as any)", "(a as any)++", "--(o.x as number)", "(o[k] as any)--"] {
  assert parse(shell(operand)).diagnostics.is_empty(), operand
}
assert first_error(shell("++(f() as any)")).code == "TS2357"

print "operator and loop tests passed"
