use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.program

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "frontend.ts", text:))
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

pure method_value(element: model.ObjectElement) -> model.FunctionValue? {
  if let initial = element.initializer {
    if let .FunctionExpression(function) = initial { return function }
  }
  null
}

pure shell(text: Str) -> Str {
  "export default function host() { " + text + " }"
}

## Generic object methods: the mitt 3.0.1 fixture.
let mitt_text = p"tests/external/mitt/src/index.ts".read_text()?
let mitt = parse(mitt_text)
assert mitt.diagnostics.is_empty() and mitt.statements.len() == 8
if let .Implementation(factory) = mitt.statements[7].kind {
  assert factory.default_export and factory.type_parameters.len() == 1
  assert factory.body.len() == 3
  assert factory.body[0] is .LocalType(_, _) and factory.body[1] is .Reassign(_, _)
  if let .ReturnValue(.ObjectLiteral(members)) = factory.body[2] {
    assert [member.name for member in members] == ["all", "on", "off", "emit"]
    assert members[0].initializer == null
    for index in [1, 2, 3] {
      if let method = method_value(members[index]) {
        assert method.form == .MethodForm and method.name == members[index].name
        assert method.type_parameters.len() == 1 and method.type_parameters[0].name == "Key"
        assert method.parameters.len() == 2 and method.result == null
      } else { exit 1 }
    }
    if let off = method_value(members[2]) {
      assert off.parameters[1].kind == .OptionalParameter and off.parameters[1].target == .NamePattern("handler")
    } else { exit 1 }
  } else { exit 1 }
} else { exit 1 }
let mitt_js = printer.emit(mitt, false)?
assert mitt_js.mappings == "AA6CA"
assert mitt_js.code.starts_with("export default function mitt(all) { all = all || new Map(); return { all, on(type, handler) { const handlers = all.get(type); ")
assert mitt_js.code.ends_with("handlers = all.get('*'); if (handlers) { (handlers).slice().map((handler) => { handler(type, evt); }); } } }; }")
assert "!" not in mitt_js.code.replace("!==", with: "") and "<" not in mitt_js.code and "Events" not in mitt_js.code
var mitt_project: Map[Str] = {"main.ts": mitt_text, "tsconfig.json": p"tests/project/tsconfig.json".read_text()?, "ambient.d.ts": ""}
let mitt_emit = program.compile(mitt_project, .Emit)
assert mitt_emit.diagnostics.is_empty() and mitt_emit.artifacts[0].output == mitt_js
for operation in [program.Check, program.CheckedEmit, program.Bundle, program.CheckedBundle] {
  let rejected = program.compile(mitt_project, operation)
  assert rejected.artifacts.is_empty() and rejected.bundle == "" and rejected.diagnostics[0].category == .Unsupported
}

pure method_names(statements: List[model.Statement]) -> List[Str] {
  collect {
    for statement in statements {
      if let .Implementation(factory) = statement.kind {
        for body_statement in factory.body {
          if let .ReturnValue(.ObjectLiteral(members)) = body_statement {
            for member in members {
              if let method = method_value(member) { yield f"{method.name}:{method.parameters.len()}" }
            }
          }
        }
      }
    }
  }
}

## Generic and plain object methods keep order, receiver, optional and rest parameters.
let methods = parse(shell("return { m<T extends object, U = T>(x: T, y?: U): U { return y }, n() {}, o(this: Host, a = 1, ...r: any[]) { return r } }"))
assert methods.diagnostics.is_empty()
assert method_names(methods.statements) == ["m:2", "n:0", "o:3"]
if let .Implementation(host) = methods.statements[0].kind {
  if let .ReturnValue(.ObjectLiteral(members)) = host.body[0] {
    if let generic = method_value(members[0]) {
      assert [parameter.name for parameter in generic.type_parameters] == ["T", "U"]
      assert generic.type_parameters[0].constraint == .NamedType(["object"], [])
      assert generic.type_parameters[1].fallback == .NamedType(["T"], [])
      assert generic.result == .NamedType(["U"], [])
      assert generic.body == .ArrowBlock([.ReturnValue(.ReadName("y"))])
    } else { exit 1 }
    if let receiver = method_value(members[2]) {
      assert [parameter.kind for parameter in receiver.parameters] == [model.ThisParameter, model.RequiredParameter, model.RestParameter]
      assert receiver.parameters[1].fallback == .Scalar(.NumberLiteral("1"))
    } else { exit 1 }
  } else { exit 1 }
} else { exit 1 }
assert emitted(shell("return { m<T extends object, U = T>(x: T, y?: U): U { return y }, n() {}, o(this: Host, a = 1, ...r: any[]) { return r } }")) == "export default function host() { return { m(x, y) { return y; }, n() { }, o(a = 1, ...r) { return r; } }; }"
assert emitted(shell("return { on: (e: string) => e, off: function (e) { return e }, run() { return this } }")) == "export default function host() { return { on: (e) => e, off: function(e) { return e; }, run() { return this; } }; }"
for rejected in [
  "return { get x() { return 1 } }", "return { set x(v) { } }", "return { async m() {} }", "return { *g() {} }",
  "return { 'quoted'() {} }", "return { [key]() {} }", "return { m<T>(x: T) }", "return { m(x, y }",
] {
  let failure = parse(shell(rejected))
  assert failure.statements.is_empty() and failure.diagnostics.len() == 1, rejected
  assert failure.diagnostics[0].category == .Unsupported and failure.diagnostics[0].code == "unsupported", rejected
}
assert first_error(shell("return { get x() { return 1 } }")).span == model.Span(start: 46, end: 47)
assert first_error(shell("return { async m() {} }")).span == model.Span(start: 48, end: 49)
assert first_error(shell("return { *g() {} }")).span == model.Span(start: 42, end: 43)
assert first_error(shell("return { 'quoted'() {} }")).span == model.Span(start: 42, end: 50)
assert first_error(shell("return { [key]() {} }")).span == model.Span(start: 42, end: 43)
let duplicate = first_error(shell("return { m(x, x) {} }"))
assert duplicate.category == .Semantic and duplicate.code == "TS2300" and duplicate.message == "Duplicate identifier 'x'."
assert duplicate.span == model.Span(start: 47, end: 48)
assert first_error(shell("return { m(eval) {} }")).code == "TS1100"

## Local function declarations bind in their block, take type parameters and shadow imports.
let local = parse(shell("function pick<T>(a: T, b: T): T { return a } return pick(1, 2)"))
assert local.diagnostics.is_empty()
if let .Implementation(host) = local.statements[0].kind {
  if let .LocalFunction(pick) = host.body[0] {
    assert pick.form == .DeclarationForm and pick.name == "pick" and pick.type_parameters.len() == 1
    assert pick.parameters.len() == 2 and pick.result == .NamedType(["T"], [])
  } else { exit 1 }
  assert host.body[1] == .ReturnValue(.Apply(.ReadName("pick"), [.Scalar(.NumberLiteral("1")), .Scalar(.NumberLiteral("2"))]))
} else { exit 1 }
assert emitted(shell("function pick<T>(a: T, b: T): T { return a } return pick(1, 2)")) == "export default function host() { function pick(a, b) { return a; } return pick(1, 2); }"
let shadowed = emitted("import { pick, other } from './lib'; export function host() { function pick() { return 1 } return other(pick()) }")
assert shadowed == "import { other } from \"./lib.js\";\nexport function host() { function pick() { return 1; } return other(pick()); }"
assert emitted(shell("function outer() { function inner() { return 1 } return inner } return outer")) == "export default function host() { function outer() { function inner() { return 1; } return inner; } return outer; }"
assert emitted(shell("return twice(2); function twice(n: number) { return n }")) == "export default function host() { return twice(2); function twice(n) { return n; } }"
assert emitted(shell("function g() {} function g() {} return g")) == "export default function host() { function g() { } function g() { } return g; }"
for rejected in ["function* g() {}", "async function g() {}", "function () {}", "function g()"] {
  let failure = parse(shell(rejected))
  assert failure.statements.is_empty() and failure.diagnostics.len() == 1, rejected
}
assert first_error(shell("function* g() {}")).span == model.Span(start: 41, end: 42)
let redeclared = first_error(shell("let g = 1; function g() {}"))
assert redeclared.code == "TS2451" and redeclared.category == .Semantic and redeclared.message == "Cannot redeclare block-scoped variable 'g'."
assert redeclared.span == model.Span(start: 44, end: 59)
assert first_error(shell("function g() {} let g = 1")).span == model.Span(start: 49, end: 58)


## Destructuring in the forms Tinyspy uses: array and object declarations, rest, defaults, elisions and parameters.
let patterns = parse(shell("const [type, result] = next; let { value, ...desc } = original || {}; return value"))
assert patterns.diagnostics.is_empty()
if let .Implementation(host) = patterns.statements[0].kind {
  if let .Declaration(binding, declarators) = host.body[0] {
    assert binding == .Const and declarators.len() == 1 and declarators[0].initializer == .ReadName("next")
    assert declarators[0].target == .ArrayPattern([
      model.PatternElement(target: .NamePattern("type"), fallback: null),
      model.PatternElement(target: .NamePattern("result"), fallback: null),
    ], null)
  } else { exit 1 }
  if let .Declaration(binding, declarators) = host.body[1] {
    assert binding == .Let
    let properties = [model.PatternProperty("value", .NamePattern("value"), null)]
    assert declarators[0].target == .ObjectPattern(properties, .NamePattern("desc"))
    assert declarators[0].initializer == .Binary(.ReadName("original"), .LogicalOr, .ObjectLiteral([]))
  } else { exit 1 }
} else { exit 1 }
assert emitted(shell("const [type, result] = next; let { value, ...desc } = original || {}; return value")) == "export default function host() { const [type, result] = next; let { value, ...desc } = original || {}; return value; }"
assert emitted(shell("const { a, b: c = 1, ...rest } = o; let [x, , y = 2, ...z] = o; return rest")) == "export default function host() { const { a, b: c = 1, ...rest } = o; let [x, , y = 2, ...z] = o; return rest; }"
assert emitted(shell("const { a: { b }, c: [d, [e]] } = o; var [] = o, {} = o")) == "export default function host() { const { a: { b }, c: [d, [e]] } = o; var [] = o, {} = o; }"
assert emitted(shell("let [first, ,] = list, other: number = 1")) == "export default function host() { let [first, ,] = list, other = 1; }"
assert emitted(shell("return items.map(([, r]) => r)")) == "export default function host() { return items.map(([, r]) => r); }"
assert emitted(shell("return (({ id, tags: [head] }: Row, ...others) => id)")) == "export default function host() { return (({ id, tags: [head] }, ...others) => id); }"
assert emitted(shell("return { move({ x, y }: Point = origin, [a, b]: Pair) { return x } }")) == "export default function host() { return { move({ x, y } = origin, [a, b]) { return x; } }; }"
assert first_error(shell("const { [key]: z } = o")).category == .Unsupported
let scoped_import = emitted("import { a, b, c } from './lib'; export function host(o: any) { const { b } = o; let [c, d = a] = o; return b }")
assert scoped_import == "import { a } from \"./lib.js\";\nexport function host(o) { const { b } = o; let [c, d = a] = o; return b; }"
let parameter_shadow = emitted("import { id } from './lib'; export function host(o: any) { return o.map(([id]) => id) }")
assert parameter_shadow == "export function host(o) { return o.map(([id]) => id); }"
let pattern_error = parse(shell("const {a};"))
assert pattern_error.statements.is_empty() and pattern_error.diagnostics.len() == 1
assert first_error(shell("const {a};")).code == "TS1182" and first_error(shell("const {a};")).span == model.Span(start: 39, end: 42)
assert first_error(shell("const {a};")).message == "A destructuring declaration must have an initializer." and first_error(shell("const {a};")).category == .Syntax
assert first_error(shell("let [a];")).code == "TS1182" and first_error(shell("let [a];")).span == model.Span(start: 37, end: 40)
assert first_error(shell("const x;")).code == "TS1155" and first_error(shell("const x;")).span == model.Span(start: 39, end: 40)
assert first_error(shell("const [...a, b] = o")).code == "TS2462" and first_error(shell("const [...a, b] = o")).span == model.Span(start: 44, end: 45)
assert first_error(shell("const {a, ...b, c} = o")).code == "TS2462" and first_error(shell("const {a, ...b, c} = o")).span == model.Span(start: 47, end: 48)
assert first_error(shell("const [a b] = o")).code == "TS1005" and first_error(shell("const [a b] = o")).message == "',' expected."
assert first_error(shell("const [a b] = o")).span == model.Span(start: 42, end: 43)
assert first_error(shell("const {a: } = o")).code == "TS1003" and first_error(shell("const {a: } = o")).span == model.Span(start: 43, end: 44)
assert first_error(shell("const {eval} = o")).code == "TS1100" and first_error(shell("const {eval} = o")).span == model.Span(start: 40, end: 44)
assert first_error(shell("const eval = 1")).span == model.Span(start: 39, end: 43)
let twice = first_error(shell("const {a, a} = o"))
assert twice.code == "TS2451" and twice.category == .Semantic and twice.span == model.Span(start: 33, end: 49)
assert first_error(shell("return ([a, a]) => a")).code == "TS2300"


## Statement and expression forms that the methods and local functions need.
assert emitted(shell("if (a) b(); else if (c) d(); else e()")) == "export default function host() { if (a) { b(); } else { if (c) { d(); } else { e(); } } }"
assert emitted(shell("if (a) return; if (b) { return } else c()")) == "export default function host() { if (a) { return; } if (b) { return; } else { c(); } }"
assert emitted(shell("try { a() } catch (err: any) { b(err) } finally { c() }")) == "export default function host() { try { a(); } catch (err) { b(err); } finally { c(); } }"
assert emitted(shell("try { a() } catch ({ message }) { b(message) }")) == "export default function host() { try { a(); } catch ({ message }) { b(message); } }"
assert emitted(shell("try { a() } finally { c() }")) == "export default function host() { try { a(); } finally { c(); } }"
assert emitted(shell("let i = 0; i++; i--; i += 1; o.x -= 2; o[k] = v; delete o.y; x = y = 1")) == "export default function host() { let i = 0; i++; i--; i += 1; o.x -= 2; o[k] = v; delete o.y; x = y = 1; }"
assert emitted(shell(r"return `a${i}b${o.x}c`")) == r"export default function host() { return `a${i}b${o.x}c`; }"
assert emitted(shell("return a ? b : c ? d : e")) == "export default function host() { return a ? b : c ? d : e; }"
assert emitted(shell("return 'k' in o && !('j' in o)")) == "export default function host() { return 'k' in o && !('j' in o); }"
assert emitted(shell("return new.target ? [1, 2] as const : a!.b!(c!)[d!]")) == "export default function host() { return new.target ? [1, 2] : a.b(c)[d]; }"
assert emitted(shell("return x >>> 0")) == "export default function host() { return x >>> 0; }"
assert emitted(shell("let s = new Set<Item>(); return new Map<string, number>([])")) == "export default function host() { let s = new Set(); return new Map([]); }"
assert emitted(shell("return (x: number): number => x")) == "export default function host() { return (x) => x; }"
assert emitted(shell("return x => x")) == "export default function host() { return (x) => x; }"
assert emitted(shell("return function named(a: number) { return named }")) == "export default function host() { return function named(a) { return named; }; }"
assert emitted(shell("a.b = c; a.d = [1]; a.e = true")) == "export default function host() { a.b = c; a.d = [1]; a.e = true; }"
assert emitted("export function exported<T extends object>(input: T, hint?: T): T[] { const out: T[] = []; out.push(input); return out }") == "export function exported(input, hint) { const out = []; out.push(input); return out; }"
let overloads = parse("export function pick<T>(a: T): T;\nexport function pick<T>(a: T, b?: T): T { return a }")
assert overloads.diagnostics.is_empty()
if let .Overload(signature) = overloads.statements[0].kind {
  assert signature.type_parameters.len() == 1 and signature.parameters.len() == 1
} else { exit 1 }
assert printer.emit(overloads, false)?.code == "export function pick(a, b) { return a; }"

## Statements outside the accepted forms name themselves, in source order, with one span each.
type Unsupported = {source: Str, construct: Str, start: Int, end: Int}
let unsupported_forms = [
  Unsupported(source: "for (const x of xs) {}", construct: "for statement", start: 33, end: 36),
  Unsupported(source: "while (x) {}", construct: "while statement", start: 33, end: 38),
  Unsupported(source: "do {} while (x)", construct: "do statement", start: 33, end: 35),
  Unsupported(source: "switch (x) {}", construct: "switch statement", start: 33, end: 39),
  Unsupported(source: "class X {}", construct: "class statement", start: 33, end: 38),
  Unsupported(source: "break", construct: "break statement", start: 33, end: 38),
  Unsupported(source: "continue", construct: "continue statement", start: 33, end: 41),
  Unsupported(source: "a?.b()", construct: "optional chaining", start: 34, end: 35),
  Unsupported(source: "return a ?? b", construct: "nullish coalescing", start: 42, end: 43),
]
for form in unsupported_forms {
  let failure = parse(shell(form.source))
  assert failure.statements.is_empty() and failure.diagnostics.len() == 1, form.source
  assert failure.diagnostics[0].category == .Unsupported and failure.diagnostics[0].code == "unsupported", form.source
  assert failure.diagnostics[0].message == f"Unsupported syntax: {form.construct}", form.source
  assert failure.diagnostics[0].span == model.Span(start: form.start, end: form.end), form.source
}
assert first_error(shell("try { a() }")).code == "TS1472" and first_error(shell("try { a() }")).message == "'catch' or 'finally' expected."
assert first_error(shell("try { a() }")).span == model.Span(start: 33, end: 44)

## The earliest problem in the text wins, so diagnostics stay stable when later constructs are also unsupported.
let scanner_first = parse(shell("return 'a\n'; for (;;) {}"))
assert scanner_first.diagnostics.len() == 1 and scanner_first.diagnostics[0].code == "TS1002"
assert scanner_first.diagnostics[0].span == model.Span(start: 40, end: 42)
let unsupported_first = parse(shell("for (;;) {} return 'a\n'"))
assert unsupported_first.diagnostics.len() == 1 and unsupported_first.diagnostics[0].span == model.Span(start: 33, end: 36)
let method_first = parse(shell("return { m() { for (;;) {} }, async n() {} }"))
assert method_first.diagnostics.len() == 1 and method_first.diagnostics[0].span == model.Span(start: 48, end: 51)
for repeated in [shell("return { get x() {} }"), shell("const {a};"), shell("function* g() {}")] {
  assert parse(repeated).diagnostics == parse(repeated).diagnostics
}

print "frontend tests passed"
