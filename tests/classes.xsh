use src.core.model
use src.emit.printer
use src.parser.parser

const syntax_codes = ["TS1005", "TS1068", "TS1097", "TS1434", "TS1441", "TS1442", "TS1034"]

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "classes.ts", text:))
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

pure elements(text: Str) -> List[model.ClassElement] {
  let parsed = parse(text)
  if parsed.diagnostics.is_empty() and parsed.statements.len() == 1 {
    if let .ClassDeclared(declaration) = parsed.statements[0].kind { return declaration.elements }
  }
  []
}

pure same(left: List[model.ClassElement], right: List[model.ClassElement]) -> Bool {
  left == right
}

## A class keeps its name on the statement and its members in source order with only what JavaScript runs.
let parsed = parse("export class A extends B { x = 1; static y; m(a) { return a } get g() { return 1 } constructor() { super() } }")
assert parsed.diagnostics.is_empty()
assert parsed.statements.len() == 1 and parsed.statements[0].name == "A"
assert same(elements("class A { x = 1; static y: number; [k] = 2 }"), [
  model.ClassElement(.WrittenName("x"), false, .InitializedField(.Scalar(.NumberLiteral("1")))),
  model.ClassElement(.WrittenName("y"), true, .InitializedField(null), modifiers: ["static"], field_type: .NamedType(["number"], [])),
  model.ClassElement(.ComputedName(.ReadName("k")), false, .InitializedField(.Scalar(.NumberLiteral("2")))),
])
let methods = elements("class A { m() { } get g() { return 1 } set g(v) { } constructor() { } static s() { } }")
assert methods.len() == 5
assert methods[0].kind is .InstanceMethod(_) and methods[1].kind is .GetAccessor(_) and methods[2].kind is .SetAccessor(_)
assert methods[3].kind is .ConstructorBody(_) and methods[4].static and methods[4].kind is .InstanceMethod(_)

## Types, modifiers other than static, overload signatures and the implements clause are erased, and the output matches tsc.
type Print = {source: Str, code: Str}
for row in [
  Print(source: "export class A { }", code: "export class A { }"),
  Print(source: "class A { x = 1 }", code: "\"use strict\";\nclass A { x = 1; }"),
  Print(source: "export default class A { m() { return 1 } }", code: "export default class A { m() { return 1; } }"),
  Print(source: "export default class { }", code: "export default class { }"),
  Print(source: "class A extends B { constructor() { super() } m() { return super.m(1) } }", code: "\"use strict\";\nclass A extends B { constructor() { super(); } m() { return super.m(1); } }"),
  Print(source: "class A { x: number; y = 1; static z: string = \"s\"; readonly r = 2; private p?: string; declare d: number; q!: number }", code: "\"use strict\";\nclass A { x; y = 1; static z = \"s\"; r = 2; p; q; }"),
  Print(source: "class A { get g(): number { return 1 } set g(v: number) { } static get h() { return 2 } static set h(v) { } }", code: "\"use strict\";\nclass A { get g() { return 1; } set g(v) { } static get h() { return 2; } static set h(v) { } }"),
  Print(source: "class A { [k] = 1; [\"m\" + 1]() { } \"q\"() { } 2() { } static [k]() { } }", code: "\"use strict\";\nclass A { [k] = 1; [\"m\" + 1]() { } \"q\"() { } 2() { } static [k]() { } }"),
  Print(source: "class A { m(a: string): void; m(a: number): void; m(a: any) { } }", code: "\"use strict\";\nclass A { m(a) { } }"),
  Print(source: "class A { constructor(); constructor(a?: number) { } }", code: "\"use strict\";\nclass A { constructor(a) { } }"),
  Print(source: "export class A<T extends B = C> extends D<T> implements E<T>, F { }", code: "export class A extends D { }"),
  Print(source: "class A { f = () => this; g = function () { return 1 } }", code: "\"use strict\";\nclass A { f = () => this; g = function () { return 1; }; }"),
  Print(source: "class A { m(a = 1, { b }: any, ...c: number[]) { } }", code: "\"use strict\";\nclass A { m(a = 1, { b }, ...c) { } }"),
  Print(source: "class A { static() { } get() { } set() { } async() { } readonly = 1; declare = 2; static static() { } }", code: "\"use strict\";\nclass A { static() { } get() { } set() { } async() { } readonly = 1; declare = 2; static static() { } }"),
  Print(source: "class A extends a.b { } class B extends (C) { } class D extends f() { }", code: "\"use strict\";\nclass A extends a.b { }\nclass B extends (C) { }\nclass D extends f() { }"),
  Print(source: "class A { ;; x = 1;; }", code: "\"use strict\";\nclass A { ; ; x = 1; ; }"),
  Print(source: "class A { get\n foo() { return 1 } }", code: "\"use strict\";\nclass A { get foo() { return 1; } }"),
  Print(source: "class A { set\n x(v) { } }", code: "\"use strict\";\nclass A { set x(v) { } }"),
  Print(source: "class A { static\n get\n x() { return 1 } }", code: "\"use strict\";\nclass A { static get x() { return 1; } }"),
  Print(source: "class A { static\n x }", code: "\"use strict\";\nclass A { static x; }"),
  Print(source: "class A { declare\n x: number }", code: "\"use strict\";\nclass A { declare; x; }"),
  Print(source: "class A { public\n x }", code: "\"use strict\";\nclass A { public; x; }"),
  Print(source: "class A { readonly\n x }", code: "\"use strict\";\nclass A { readonly; x; }"),
  Print(source: "class A { override\n x }", code: "\"use strict\";\nclass A { override; x; }"),
  Print(source: "class A { private\n x = 1 }", code: "\"use strict\";\nclass A { private; x = 1; }"),
  Print(source: "class A { protected\n m() { } }", code: "\"use strict\";\nclass A { protected; m() { } }"),
  Print(source: "class A { async\n m() { } }", code: "\"use strict\";\nclass A { async; m() { } }"),
  Print(source: "class A { abstract\n x }", code: "\"use strict\";\nclass A { abstract; x; }"),
  Print(source: "class A { accessor\n x }", code: "\"use strict\";\nclass A { accessor; x; }"),
  Print(source: "class A { set\n }", code: "\"use strict\";\nclass A { set; }"),
  Print(source: "class A { static\n }", code: "\"use strict\";\nclass A { static; }"),
  Print(source: "class A { m?(): void; }", code: "\"use strict\";\nclass A { }"),
  Print(source: "class A { static m?(): void; }", code: "\"use strict\";\nclass A { }"),
  Print(source: "class A { m?(): void; m?() { } }", code: "\"use strict\";\nclass A { m() { } }"),
  Print(source: "class A { m?(): void; n() { } }", code: "\"use strict\";\nclass A { n() { } }"),
  Print(source: "class A { m?() { } }", code: "\"use strict\";\nclass A { m() { } }"),
  Print(source: "class A { m?(): void; m?(a: number): void; }", code: "\"use strict\";\nclass A { }"),
  Print(source: "class A { ['constructor'] = 1 }", code: "\"use strict\";\nclass A { ['constructor'] = 1; }"),
  Print(source: "class A extends B { static x = 1; static y = A.x + 1; static override z = 2 }", code: "\"use strict\";\nclass A extends B { static x = 1; static y = A.x + 1; static z = 2; }"),
] {
  assert emitted(row.source) == row.code, row.source
}

## Diagnostics carry the Microsoft 7.1.2 code and the column tsc reports on the class line. Grammar errors that tsc reports from its checker surface only when the parse has no syntax error.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "class A { x y }", code: "TS1434", column: 11),
  Rejection(source: "class A { ) }", code: "TS1068", column: 11),
  Rejection(source: "class A { constructor() {} constructor() {} }", code: "TS2392", column: 11),
  Rejection(source: "class A { m(): void; }", code: "TS2391", column: 11),
  Rejection(source: "class A { m(): void; n() {} }", code: "TS2389", column: 22),
  Rejection(source: "class A { m(): void; x = 1 }", code: "TS2391", column: 11),
  Rejection(source: "class A { static m(): void; m() {} }", code: "TS2387", column: 29),
  Rejection(source: "class A { m(): void; static m() {} }", code: "TS2388", column: 29),
  Rejection(source: "class A { constructor() { super(); } }", code: "TS2335", column: 27),
  Rejection(source: "class A { x = super.y }", code: "TS2335", column: 15),
  Rejection(source: "class A { m() { return super.x } }", code: "TS2335", column: 24),
  Rejection(source: "class A { static m() { return super.x } }", code: "TS2335", column: 31),
  Rejection(source: "class A extends B { m() { super() } }", code: "TS2337", column: 27),
  Rejection(source: "class A extends B { f = () => super() }", code: "TS2337", column: 31),
  Rejection(source: "class A extends B { constructor() { (() => super())() } }", code: "TS2377", column: 21),
  Rejection(source: "class A extends B { constructor() { } }", code: "TS2377", column: 21),
  Rejection(source: "class A extends B { constructor() { this.x = 1; super(); } }", code: "TS17009", column: 37),
  Rejection(source: "class A extends B { constructor() { function g() { super() } } }", code: "TS2377", column: 21),
  Rejection(source: "class A extends B { m() { super } }", code: "TS1034", column: 33),
  Rejection(source: "class A extends B { m() { super?.x } }", code: "TS1034", column: 32),
  Rejection(source: "class A { private public x = 1 }", code: "TS1028", column: 19),
  Rejection(source: "class A { public public x = 1 }", code: "TS1028", column: 18),
  Rejection(source: "class A { private protected x = 1 }", code: "TS1028", column: 19),
  Rejection(source: "class A { readonly private x = 1 }", code: "TS1029", column: 20),
  Rejection(source: "class A { static public x = 1 }", code: "TS1029", column: 18),
  Rejection(source: "class A { readonly static x = 1 }", code: "TS1029", column: 20),
  Rejection(source: "class A { readonly readonly x = 1 }", code: "TS1030", column: 20),
  Rejection(source: "class A { static static x = 1 }", code: "TS1434", column: 18),
  Rejection(source: "class A { get x(a: number) { return 1 } }", code: "TS1054", column: 15),
  Rejection(source: "class A { set x() {} }", code: "TS1049", column: 15),
  Rejection(source: "class A { set x(a: number, b: number) {} }", code: "TS1049", column: 15),
  Rejection(source: "class A { constructor(): void {} }", code: "TS1093", column: 26),
  Rejection(source: "class A { get constructor() { return 1 } }", code: "TS1341", column: 15),
  Rejection(source: "class A { constructor<T>() {} }", code: "TS1092", column: 23),
  Rejection(source: "export class {}", code: "TS1211", column: 1),
  Rejection(source: "class extends B {}", code: "TS1211", column: 1),
  Rejection(source: "class A { x = 1 y = 2 }", code: "TS1005", column: 17),
  Rejection(source: "class A { x: number = 1, y = 2 }", code: "TS1005", column: 24),
  Rejection(source: "class A { x: number y: number }", code: "TS1442", column: 21),
  Rejection(source: "class A { x: number )", code: "TS1442", column: 21),
  Rejection(source: "class A { x: super(); }", code: "TS1441", column: 19),
  Rejection(source: "class A extends a ? B : C {}", code: "TS1005", column: 19),
  Rejection(source: "class void {}", code: "TS1005", column: 7),
  Rejection(source: "class function {}", code: "TS1005", column: 7),
  Rejection(source: "export default class void {}", code: "TS1005", column: 22),
  Rejection(source: "class A { static override x = 1 }", code: "TS4112", column: 27),
  Rejection(source: "class A { static override m() {} }", code: "TS4112", column: 27),
] {
  let failure = first_error(row.source)
  let want = if row.code in syntax_codes { model.Syntax } else { model.Semantic }
  assert failure.code == row.code and failure.category == want and failure.span.start == row.column - 1, row.source
}

## A modifier word at a line end is a member name, except static, get and set, which continue onto the next line, and a missing accessor body or a field named constructor is reported where tsc reports it.
type Located = {source: Str, code: Str, line: Int, column: Int}
pure offset(source: Str, line: Int, column: Int) -> Int {
  var total = column - 1
  let rows = source.split("\n")
  for index in range(line - 1) { total += rows[index].byte_len() + 1 }
  total
}

for row in [
  Located(source: "class A { get;\n set\n static\n}", code: "TS1005", line: 4, column: 1),
  Located(source: "class A { get\n x }", code: "TS1005", line: 2, column: 4),
  Located(source: "class A { get\n static\n x() {} }", code: "TS1005", line: 3, column: 2),
  Located(source: "class A { get x(): number y }", code: "TS1005", line: 1, column: 27),
  Located(source: "class A { constructor = 1 }", code: "TS1005", line: 1, column: 23),
  Located(source: "class A { static constructor = 1 }", code: "TS1005", line: 1, column: 30),
  Located(source: "class A { readonly constructor = 1 }", code: "TS1005", line: 1, column: 32),
  Located(source: "class A { constructor; }", code: "TS1005", line: 1, column: 22),
  Located(source: "class A { constructor: number; }", code: "TS1005", line: 1, column: 22),
  Located(source: "class A { constructor?: number }", code: "TS1005", line: 1, column: 22),
  Located(source: "class A { 'constructor' = 1 }", code: "TS18006", line: 1, column: 11),
  Located(source: "class A { \"constructor\" = 1 }", code: "TS18006", line: 1, column: 11),
  Located(source: "class A { 'constructor': number }", code: "TS18006", line: 1, column: 11),
  Located(source: "class A { static 'constructor' = 1 }", code: "TS18006", line: 1, column: 18),
  Located(source: "class A extends B extends C { }", code: "TS1172", line: 1, column: 19),
  Located(source: "class A implements B extends C { }", code: "TS1173", line: 1, column: 22),
  Located(source: "class A extends B, C { }", code: "TS1174", line: 1, column: 20),
] {
  let failure = first_error(row.source)
  let want = if row.code in syntax_codes { model.Syntax } else { model.Semantic }
  assert failure.code == row.code and failure.category == want, row.source
  assert failure.span.start == offset(row.source, row.line, row.column), row.source
}

## A computed class property name must be a literal or an entity name expression; a computed name that is neither reports TS1166 at the bracket.
for row in [
  Located(source: "class C { [f()] = 1; }", code: "TS1166", line: 1, column: 11),
  Located(source: "class C { static [f()] = 1; }", code: "TS1166", line: 1, column: 18),
  Located(source: "class C { accessor [f()] = 1; }", code: "TS1166", line: 1, column: 20),
  Located(source: "class C { [this.c] = 1; }", code: "TS1166", line: 1, column: 11),
  Located(source: "class C { [a[\"b\"]] = 1; }", code: "TS1166", line: 1, column: 11),
  Located(source: "class C { [s + s] = 1; }", code: "TS1166", line: 1, column: 11),
  Located(source: "class C { [+s] = 1; }", code: "TS1166", line: 1, column: 11),
  Located(source: "class C { [<any>true] = 1; }", code: "TS1166", line: 1, column: 11),
  Located(source: "class C { [1n] = 1; }", code: "TS1166", line: 1, column: 11),
  Located(source: "class C { [f()]: number; }", code: "TS1166", line: 1, column: 11),
  Located(source: "declare class C { [f()]: number; }", code: "TS1166", line: 1, column: 19),
  Located(source: "abstract class C { abstract [f()]: number; }", code: "TS1166", line: 1, column: 29),
  Located(source: "class C { declare [f()]: number; }", code: "TS1166", line: 1, column: 19),
  Located(source: "class C { [P in 'a' | 'b']: any }", code: "TS1166", line: 1, column: 11),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.category == .Semantic, row.source
  assert failure.span.start == offset(row.source, row.line, row.column), row.source
}

for source in [
  "class C { [\"a\"] = 1; }",
  "class C { [1] = 1; }",
  "class C { [-1] = 1; }",
  "class C { [+1] = 1; }",
  "class C { [`x`] = 1; }",
  "class C { [a] = 1; }",
  "class C { [a.b] = 1; }",
  "class C { [a?.b] = 1; }",
  "class C { [a.b.c] = 1; }",
  "class C { [Symbol.iterator] = 1; }",
  "class C { [Symbol()]() {} }",
  "class C { [f()]() {} }",
  "class C { get [f()]() { return 1; } }",
] {
  assert parse(source).diagnostics.is_empty(), source
}
let mapped_member_check = parser.parse(model.Source(id: model.FileId(0), name: "classes.ts", text: "class C { [P in 'a']: any }"), checking: true)
assert mapped_member_check.diagnostics.is_empty() and mapped_member_check.checks.len() == 1
assert mapped_member_check.checks[0].code == "TS7061" and mapped_member_check.checks[0].span.start == 10

## An accessor without a body is a checker error at the last character of the accessor, so a later syntax error hides it.
for row in [
  Located(source: "class A { get x(): number; }", code: "TS1005", line: 1, column: 26),
  Located(source: "class A { set x(v: number); }", code: "TS1005", line: 1, column: 27),
  Located(source: "class A { static get x(): number; static set x(v: number); }", code: "TS1005", line: 1, column: 33),
  Located(source: "class A { get x(): number }", code: "TS1005", line: 1, column: 25),
  Located(source: "class A { get x() }", code: "TS1005", line: 1, column: 17),
  Located(source: "class A { get x(): number\n  y = 1 }", code: "TS1005", line: 1, column: 25),
  Located(source: "class A {\n  get x(): number\n}", code: "TS1005", line: 2, column: 17),
  Located(source: "class A { get x(): number\n; }", code: "TS1005", line: 2, column: 1),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.category == .Semantic, row.source
  assert failure.span.start == offset(row.source, row.line, row.column), row.source
}
assert first_error("class A { get x(): number; } class Z { ) }").code == "TS1068"

## A missing closing brace is reported where the file ends.
for source in ["class A {", "class A { x", "class A { m() { }"] {
  let failure = first_error(source)
  assert failure.code == "TS1005" and failure.message == "'}' expected." and failure.span.start == source.byte_len(), source
}

## A semantic grammar error does not hide a syntax error that comes later.
assert first_error("class A { private public x = 1 } class Z { ) }").code == "TS1068"
assert first_error("class A extends B { constructor() { } } class Z { ) }").code == "TS1068"

## A declare modifier on a class method and a static constructor report their modifier diagnostic while still printing tsc's shape.
for row in [
  Print(source: "class A { declare m() { } }", code: "\"use strict\";\nclass A { m() { } }"),
  Print(source: "class C { static constructor() { } }", code: "\"use strict\";\nclass C { static constructor() { } }"),
  Print(source: "class C { declare get Foo() { } }", code: "\"use strict\";\nclass C { get Foo() { } }"),
  Print(source: "class C { declare constructor() { } }", code: "\"use strict\";\nclass C { constructor() { } }"),
] {
  let checked = parser.parse(model.Source(id: model.FileId(0), name: "classes.ts", text: row.source), checking: true)
  assert checked.diagnostics.is_empty() and checked.checks.len() == 1, row.source
  if let Ok(output) = printer.emit(checked, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}
## An empty extends or implements list reports TS1097 while the class still prints.
for row in [
  Print(source: "class A extends {}", code: "\"use strict\";\nclass A extends  { }"),
  Print(source: "class A implements {}", code: "\"use strict\";\nclass A { }"),
] {
  let checked = parser.parse(model.Source(id: model.FileId(0), name: "classes.ts", text: row.source), checking: true)
  assert checked.diagnostics.is_empty() and checked.checks.len() == 1 and checked.checks[0].code == "TS1097", row.source
  if let Ok(output) = printer.emit(checked, false) { assert output.code == row.code, row.source } else { assert false, row.source }
}
let declared_method = parser.parse(model.Source(id: model.FileId(0), name: "classes.ts", text: "class A { declare m() { } }"), checking: true)
assert declared_method.checks[0].code == "TS1031" and declared_method.checks[0].span.start == 10, "declare method"
let static_constructor = parser.parse(model.Source(id: model.FileId(0), name: "classes.ts", text: "class C { static constructor() { } }"), checking: true)
assert static_constructor.checks[0].code == "TS1089" and static_constructor.checks[0].span.start == 10, "static constructor"

## A default export may leave its class unnamed.
assert first_error("export default class { }").code == "none"

## A class body counts as a use of the names it reads, so their imports are kept, and a type position or a shadowing parameter does not.
type Kept = {source: Str, kept: List[Str]}
for row in [
  Kept("export class A extends B { }", ["B"]),
  Kept("export class A { x = f() }", ["f"]),
  Kept("export class A { m() { return f() } }", ["f"]),
  Kept("export class A { [f]() { } }", ["f"]),
  Kept("export class A { static x = f }", ["f"]),
  Kept("export class A { x: f }", []),
  Kept("export class A implements f { }", []),
  Kept("export class A { m(f: number) { return f } }", []),
] {
  let lines = [line for line in emitted("import { f, B } from './x'; " + row.source).split("\n") if line.starts_with("import")]
  assert lines == (if row.kept.is_empty() { [] } else { [f"import {{ {row.kept.join(", ")} }} from './x.js';"] }), row.source
}

print "class tests passed"
