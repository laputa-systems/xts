use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.program

const dollar = "$"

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
  assert factory.body.statements.len() == 3
  assert factory.body.statements[0] is .LocalType(_, _) and factory.body.statements[1] is .Reassign(_, _)
  if let .ReturnValue(.ObjectLiteral(members, _)) = factory.body.statements[2] {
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
assert mitt_js.code.ends_with("handlers = all.get('*'); if (handlers) { handlers.slice().map((handler) => { handler(type, evt); }); } } }; }")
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
        for body_statement in factory.body.statements {
          if let .ReturnValue(.ObjectLiteral(members, _)) = body_statement {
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
  if let .ReturnValue(.ObjectLiteral(members, _)) = host.body.statements[0] {
    if let generic = method_value(members[0]) {
      assert [parameter.name for parameter in generic.type_parameters] == ["T", "U"]
      assert generic.type_parameters[0].constraint == .NamedType(["object"], [])
      assert generic.type_parameters[1].fallback == .NamedType(["T"], [])
      assert generic.result == .NamedType(["U"], [])
      assert generic.body == .ArrowBlock(model.inline([.ReturnValue(.ReadName("y"))]))
    } else { exit 1 }
    if let receiver = method_value(members[2]) {
      assert [parameter.kind for parameter in receiver.parameters] == [model.ThisParameter, model.RequiredParameter, model.RestParameter]
      assert receiver.parameters[1].fallback == .Scalar(.NumberLiteral("1"))
    } else { exit 1 }
  } else { exit 1 }
} else { exit 1 }
assert emitted(shell("return { m<T extends object, U = T>(x: T, y?: U): U { return y }, n() {}, o(this: Host, a = 1, ...r: any[]) { return r } }")) == "export default function host() { return { m(x, y) { return y; }, n() { }, o(a = 1, ...r) { return r; } }; }"
assert emitted(shell("return { on: (e: string) => e, off: function (e) { return e }, run() { return this } }")) == "export default function host() { return { on: (e) => e, off: function (e) { return e; }, run() { return this; } }; }"
for rejected in ["return { m<T>(x: T) }"] {
  let failure = parse(shell(rejected))
  assert failure.statements.is_empty() and failure.diagnostics.len() == 1, rejected
  assert failure.diagnostics[0].code == "TS1005" and failure.diagnostics[0].message == "'{' expected.", rejected
}
let unclosed_call = parse(shell("return { m(x, y }"))
assert unclosed_call.statements.is_empty() and unclosed_call.diagnostics.len() == 1
assert unclosed_call.diagnostics[0].category == .Syntax and unclosed_call.diagnostics[0].code == "TS1005"
assert emitted(shell("return { *g() {} }")) == "export default function host() { return { *g() { } }; }"
assert emitted(shell("return { 'quoted'() {} }")) == "export default function host() { return { 'quoted'() { } }; }"
assert emitted(shell("return { [key]() {} }")) == "export default function host() { return { [key]() { } }; }"
assert emitted(shell("return { m(x, x) {} }")) == "export default function host() { return { m(x, x) { } }; }"
let strict_eval = first_error(shell("return { m(eval) {} }"))
assert strict_eval.category == .Semantic and strict_eval.code == "TS1215" and strict_eval.span == model.Span(start: 44, end: 48)
for word in ["implements", "interface", "package", "private", "protected", "public", "static", "yield"] {
  let reserved = first_error(shell(f"let {word} = 1"))
  assert reserved.category == .Semantic and reserved.code == "TS1214", word
}
assert strict_eval.message == "Invalid use of 'eval'. Modules are automatically in strict mode."

## Local function declarations bind in their block, take type parameters and shadow imports.
let local = parse(shell("function pick<T>(a: T, b: T): T { return a } return pick(1, 2)"))
assert local.diagnostics.is_empty()
if let .Implementation(host) = local.statements[0].kind {
  if let .LocalFunction(pick) = host.body.statements[0] {
    assert pick.form == .DeclarationForm and pick.name == "pick" and pick.type_parameters.len() == 1
    assert pick.parameters.len() == 2 and pick.result == .NamedType(["T"], [])
  } else { exit 1 }
  assert host.body.statements[1] == .ReturnValue(.Apply(.ReadName("pick"), [.Scalar(.NumberLiteral("1")), .Scalar(.NumberLiteral("2"))]))
} else { exit 1 }
assert emitted(shell("function pick<T>(a: T, b: T): T { return a } return pick(1, 2)")) == "export default function host() { function pick(a, b) { return a; } return pick(1, 2); }"
let shadowed = emitted("import { pick, other } from './lib'; export function host() { function pick() { return 1 } return other(pick()) }")
assert shadowed == "import { other } from './lib.js';\nexport function host() { function pick() { return 1; } return other(pick()); }"
assert emitted(shell("function outer() { function inner() { return 1 } return inner } return outer")) == "export default function host() { function outer() { function inner() { return 1; } return inner; } return outer; }"
assert emitted(shell("return twice(2); function twice(n: number) { return n }")) == "export default function host() { return twice(2); function twice(n) { return n; } }"
for rejected in ["function () {}", "function g()"] {
  let failure = parse(shell(rejected))
  assert failure.statements.is_empty() and failure.diagnostics.len() == 1, rejected
}
for generated in ["return function* () { }", "return function* named() { }", "function* g() { } return g"] {
  assert generated in emitted(shell(generated)), generated
}
assert emitted(shell("let g = 1; function g() {}")) == "export default function host() { let g = 1; function g() { } }"
assert emitted(shell("function g() {} let g = 1")) == "export default function host() { function g() { } let g = 1; }"
for collision in [
  "try { a() } catch (e: number) { let e = 1 }", "try { a() } catch (e: number) { const e = 1 }",
] {
  let failure = first_error(shell(collision))
  assert failure.category == .Semantic and failure.code == "TS1196", collision
}
assert emitted(shell("try { a() } catch (e) { let e = 1 }")) == "export default function host() { try { a(); } catch (e) { let e = 1; } }"
assert emitted(shell("try { a() } catch (e) { const e = 1 }")) == "export default function host() { try { a(); } catch (e) { const e = 1; } }"
assert emitted(shell("try { a() } catch ({ x: [a] }) { let a = 1 }")) == "export default function host() { try { a(); } catch ({ x: [a] }) { let a = 1; } }"
assert emitted(shell("try { a() } catch ([e]) { const e = 1 }")) == "export default function host() { try { a(); } catch ([e]) { const e = 1; } }"
for allowed in ["var z = 1; var z = 2; return z", "var z = 1; let z = 2", "var z; function z() {}", "let x = 1; let x = 2", "const x = 1; const x = 2", "function g() {} function g() {}", "let z = 1; var z = 2", "let z = 1; if (a) { var z = 2 }", "try { a() } catch (e) { var e = 1 }", "try { a() } catch (e) { function f() { var e = 1 } }", "try { a() } catch (e) { b(e) } let e = 1", "try { a() } catch ({ a }) { var a = 1 }", "try { a() } catch ([a]) { var a }", "try { a() } catch ({ a }) { if (b) { var a = 2 } }", "try { a() } catch ({ a }) { var b = 1 }", "try { a() } catch ({ a: b }) { var a = 1 }", "try { a() } catch ({ a }) { b(a) } var a = 1", "try { a() } catch ({ a }) { function a() {} }", "try { a() } catch (e) { function e() {} }"] {
  assert parse(shell(allowed)).diagnostics.is_empty(), allowed
}
assert emitted("export function f(x: any) { let x = 1 }") == "export function f(x) { let x = 1; }"
assert emitted("export function f(x: any) { function x() {} }") == "export function f(x) { function x() { } }"
assert emitted("export let g = (x: any) => { let x = 1; return x }") == "export let g = (x) => { let x = 1; return x; };"
assert emitted("export function f(x: any) { var x = 1; return x }") == "export function f(x) { var x = 1; return x; }"


## Destructuring in the forms Tinyspy uses: array and object declarations, rest, defaults, elisions and parameters.
let patterns = parse(shell("const [type, result] = next; let { value, ...desc } = original || {}; return value"))
assert patterns.diagnostics.is_empty()
if let .Implementation(host) = patterns.statements[0].kind {
  if let .Declaration(binding, declarators) = host.body.statements[0] {
    assert binding == .Const and declarators.len() == 1 and declarators[0].initializer == .ReadName("next")
    assert declarators[0].target == .ArrayPattern([
      model.PatternElement(target: .NamePattern("type"), fallback: null),
      model.PatternElement(target: .NamePattern("result"), fallback: null),
    ], false)
  } else { exit 1 }
  if let .Declaration(binding, declarators) = host.body.statements[1] {
    assert binding == .Let
    let properties = [model.PatternProperty("value", .NamePattern("value"), null, span: model.Span(start: 68, end: 73)), model.PatternProperty("", .NamePattern("desc"), null, rest: true)]
    assert declarators[0].target == .ObjectPattern(properties, false)
    assert declarators[0].initializer == .Binary(.ReadName("original"), .LogicalOr, .ObjectLiteral([], model.flat))
  } else { exit 1 }
} else { exit 1 }
assert emitted(shell("const [type, result] = next; let { value, ...desc } = original || {}; return value")) == "export default function host() { const [type, result] = next; let { value, ...desc } = original || {}; return value; }"
assert emitted(shell("const { a, b: c = 1, ...rest } = o; let [x, , y = 2, ...z] = o; return rest")) == "export default function host() { const { a, b: c = 1, ...rest } = o; let [x, , y = 2, ...z] = o; return rest; }"
assert emitted(shell("const { a: { b }, c: [d, [e]] } = o; var [] = o, {} = o")) == "export default function host() { const { a: { b }, c: [d, [e]] } = o; var [] = o, {} = o; }"
assert emitted(shell("let [first, ,] = list, other: number = 1")) == "export default function host() { let [first, ,] = list, other = 1; }"
assert emitted(shell("return items.map(([, r]) => r)")) == "export default function host() { return items.map(([, r]) => r); }"
assert emitted(shell("return (({ id, tags: [head] }: Row, ...others) => id)")) == "export default function host() { return (({ id, tags: [head] }, ...others) => id); }"
assert emitted(shell("return { move({ x, y }: Point = origin, [a, b]: Pair) { return x } }")) == "export default function host() { return { move({ x, y } = origin, [a, b]) { return x; } }; }"
assert emitted(shell("const { [key]: z } = o")) == "export default function host() { const { [key]: z } = o; }"
let scoped_import = emitted("import { a, b, c } from './lib'; export function host(o: any) { const { b } = o; let [c, d = a] = o; return b }")
assert scoped_import == "import { a } from './lib.js';\nexport function host(o) { const { b } = o; let [c, d = a] = o; return b; }"
let parameter_shadow = emitted("import { id } from './lib'; export function host(o: any) { return o.map(([id]) => id) }")
assert parameter_shadow == "export function host(o) { return o.map(([id]) => id); }"

## An import is kept exactly when some reference in the module resolves to it, as in Microsoft 7.1.2 emit.
type Elision = {source: Str, kept: List[Str]}
let elisions = [
  Elision("import { a } from \"./x\"; export function f(c: any) { if (c) { var a = 1 } return a }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { if (c) { } else { var a = 1 } return a }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { try { var a = 1 } catch (e) { } return a }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { try { c() } catch (e) { var a = 1 } return a }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { try { c() } finally { var a = 1 } return a }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { for (var a = 0; c; ) { } return a }", []),
  Elision("import { a } from \"./x\"; export function f(o: any) { for (var a of o) { } return a }", []),
  Elision("import { a } from \"./x\"; export function f(o: any) { for (var a in o) { } return a }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { while (c) { var a = 1 } return a }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { do { var a = 1 } while (c); return a }", []),
  Elision("import { a } from \"./x\"; export function f(o: any) { for (var i = 0; i < 1; i++) { for (var a in o) { } } return a }", []),
  Elision("import { a } from \"./x\"; export function f(a: any) { return a }", []),
  Elision("import { a } from \"./x\"; export function f() { return (a: any) => a }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { try { c() } catch (a) { return a } return 0 }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { try { c() } catch ({ a }) { return a } return 0 }", []),
  Elision("import { a } from \"./x\"; export function f() { function a() { return 1 } return a }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { if (c) { function a() { return 1 } } return a }", ["a"]),
  Elision("import { a } from \"./x\"; export function f(c: any) { if (c) { let a = 1 } return a }", ["a"]),
  Elision("import { a } from \"./x\"; export function f() { function g() { var a = 1 } return a }", ["a"]),
  Elision("import { a } from \"./x\"; export function f() { return (c: any) => { if (c) { var a = 1 } return a } }", []),
  Elision("import { a } from \"./x\"; export function f() { return function (c: any) { if (c) { var a = 1 } return a } }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { for (let a = 0; c; ) { } return a }", ["a"]),
  Elision("import { a } from \"./x\"; export function f(o: any) { for (const a of o) { } return a }", ["a"]),
  Elision("import { a } from \"./x\"; export function f() { let a = 1; return a }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { if (c) { return a } var a = 1; return 0 }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { while (c) { var a = 1; c = a } return 0 }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { while (c) { c = (() => { var a = 2; return a })() } return 0 }", []),
  Elision("import { a } from \"./x\"; export function f() { return a }", ["a"]),
  Elision("import { a, b } from \"./x\"; export function f(c: any) { if (c) { var a = 1 } return a + b }", ["b"]),
  Elision("import { a } from \"./x\"; export let g = (c: any) => { if (c) { var a = 1 } return a }", []),
  Elision("import { a } from \"./x\"; export let g = (o: any) => { for (var a of o) { } return a }", []),
  Elision("import { a } from \"./x\"; export let g = (c: any) => { if (c) { let a = 1 } return a }", ["a"]),
  Elision("import { a } from \"./x\"; export function f(c: any) { function g() { var a = 1; return a } return a }", ["a"]),
  Elision("import { a } from \"./x\"; export function f(c: any) { const g = () => a; if (c) { var a = 1 } return g }", []),
  Elision("import { a } from \"./x\"; export function f(o: any) { function g() { return a } for (var a of o) { } return g }", []),
  Elision("import { a } from \"./x\"; export function f() { return { m(c: any) { if (c) { var a = 1 } return a } } }", []),
  Elision("import { a } from \"./x\"; export function f(c: any) { try { c() } catch (e) { var a = e } return a }", []),
]
for case in elisions {
  let code = emitted(case.source)
  let imports = [line for line in code.split("\n") if line.starts_with("import")]
  let expected = [f"import {{ {name} }} from \"./x.js\";" for name in case.kept]
  assert imports == expected, case.source
}
let pattern_error = parse(shell("const {a};"))
assert pattern_error.statements.is_empty() and pattern_error.diagnostics.len() == 1
assert first_error(shell("const {a};")).code == "TS1182" and first_error(shell("const {a};")).span == model.Span(start: 39, end: 42)
assert first_error(shell("const {a};")).message == "A destructuring declaration must have an initializer." and first_error(shell("const {a};")).category == .Semantic
assert first_error(shell("let [a];")).code == "TS1182" and first_error(shell("let [a];")).span == model.Span(start: 37, end: 40)
assert first_error(shell("const x;")).code == "TS1155" and first_error(shell("const x;")).span == model.Span(start: 39, end: 40)
assert first_error(shell("const [...a, b] = o")).code == "TS2462" and first_error(shell("const [...a, b] = o")).span == model.Span(start: 43, end: 44)
assert first_error(shell("const {a, ...b, c} = o")).code == "TS2462" and first_error(shell("const {a, ...b, c} = o")).span == model.Span(start: 46, end: 47)
assert first_error(shell("const [...[a, b], c] = o")).span == model.Span(start: 43, end: 49)
for trailing in ["const [...a,] = o", "const {...a,} = o"] {
  let failure = first_error(shell(trailing))
  assert failure.code == "TS1013" and failure.message == "A rest parameter or binding pattern may not have a trailing comma." and failure.span == model.Span(start: 44, end: 45), trailing
}
assert first_error(shell("const [a b] = o")).code == "TS1005" and first_error(shell("const [a b] = o")).message == "',' expected."
assert first_error(shell("const [a b] = o")).span == model.Span(start: 42, end: 43)
assert first_error(shell("const {a: } = o")).code == "TS1003" and first_error(shell("const {a: } = o")).span == model.Span(start: 43, end: 44)
assert first_error(shell("const {eval} = o")).code == "TS1215" and first_error(shell("const {eval} = o")).span == model.Span(start: 40, end: 44)
assert first_error(shell("const eval = 1")).code == "TS1215" and first_error(shell("const eval = 1")).span == model.Span(start: 39, end: 43)
assert first_error(shell("let arguments = 1")).message == "Invalid use of 'arguments'. Modules are automatically in strict mode."
assert first_error(shell("return (eval: any) => 1")).code == "TS1215"
assert first_error(shell("function g(eval: any) {}")).code == "TS1215"
assert emitted(shell("const {a, a} = o")) == "export default function host() { const { a, a } = o; }"
assert emitted(shell("return ([a, a]) => a")) == "export default function host() { return ([a, a]) => a; }"


## Statement and expression forms that the methods and local functions need.
assert emitted(shell("if (a) b(); else if (c) d(); else e()")) == "export default function host() { if (a) b(); else if (c) d(); else e(); }"
assert emitted(shell("if (a) return; if (b) { return } else c()")) == "export default function host() { if (a) return; if (b) { return; } else c(); }"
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
assert emitted(shell("return x => x")) == "export default function host() { return x => x; }"
assert emitted(shell("return function named(a: number) { return named }")) == "export default function host() { return function named(a) { return named; }; }"
assert emitted(shell("a.b = c; a.d = [1]; a.e = true")) == "export default function host() { a.b = c; a.d = [1]; a.e = true; }"
assert emitted("export function exported<T extends object>(input: T, hint?: T): T[] { const out: T[] = []; out.push(input); return out }") == "export function exported(input, hint) { const out = []; out.push(input); return out; }"
let overloads = parse("export function pick<T>(a: T): T;\nexport function pick<T>(a: T, b?: T): T { return a }")
assert overloads.diagnostics.is_empty()
if let .Overload(signature) = overloads.statements[0].kind {
  assert signature.type_parameters.len() == 1 and signature.parameters.len() == 1
} else { exit 1 }
assert printer.emit(overloads, false)?.code == "export function pick(a, b) { return a; }"

let scoped = first_error(shell("with (a) {}"))
assert scoped.code == "TS1101" and scoped.span == model.Span(start: 33, end: 37)
assert first_error(shell("try { a() }")).code == "TS1472" and first_error(shell("try { a() }")).message == "'catch' or 'finally' expected."
assert first_error(shell("try { a() }")).span == model.Span(start: 45, end: 46)
assert first_error(shell("try { a() } return 1")).span == model.Span(start: 45, end: 51)

## The earliest problem in the text wins, so diagnostics stay stable when later constructs are also unsupported.
let scanner_first = parse(shell("return 'a\n'; with (a) {}"))
assert scanner_first.diagnostics.len() == 1 and scanner_first.diagnostics[0].code == "TS1002"
assert scanner_first.diagnostics[0].span == model.Span(start: 42, end: 42)
let scanner_after_expression = parse(shell("a ?? b || c; return 'a\n'"))
assert scanner_after_expression.diagnostics.len() == 1 and scanner_after_expression.diagnostics[0].code == "TS1002"
assert scanner_after_expression.diagnostics[0].span == model.Span(start: 55, end: 55)
let method_first = parse(shell("return { m() { with (a) {} }, async n() {} }"))
assert method_first.diagnostics.len() == 1 and method_first.diagnostics[0].span == model.Span(start: 48, end: 52)
for repeated in [shell("return { get x() {} }"), shell("const {a};"), shell("function* g() {}")] {
  assert parse(repeated).diagnostics == parse(repeated).diagnostics
}

## Operands, arrows and scoped declarations that the grammar or checker would reject never print as JavaScript.
for operand in ["return 1++", "this++", "o.g()++"] {
  let failure = first_error(shell(operand))
  assert failure.code == "TS2357" and failure.category == .Semantic, operand
  assert failure.message == "The operand of an increment or decrement operator must be a variable or a property access.", operand
}
assert first_error(shell("return `a`++")).code == "TS2356"
assert first_error(shell("return 1++")).span == model.Span(start: 40, end: 41)
assert first_error(shell("this++")).span == model.Span(start: 33, end: 37)
assert first_error(shell("o.g()++")).span == model.Span(start: 33, end: 38)
type Chained = {source: Str, start: Int}
for chained in [
  Chained("let x = 1; x++ ++", 48),
  Chained("let x = 1; x++ --", 48),
  Chained("let x = 1; return x++.y", 54),
  Chained("let x = 1; return x++(1)", 54),
  Chained("let x = 1; return x++[0]", 54),
  Chained("let x = 1; return x++!", 54),
] {
  let failure = parse(shell(chained.source))
  assert failure.statements.is_empty() and failure.diagnostics.len() == 1, chained.source
  assert failure.diagnostics[0].code == "TS1005" and failure.diagnostics[0].span.start == chained.start, chained.source
}
assert emitted(shell("(x)++; x!++; o.p++; o[k]--; ((o.q))--")) == "export default function host() { (x)++; x++; o.p++; o[k]--; ((o.q))--; }"
assert emitted(shell("let i = 0; return i++ !== j")) == "export default function host() { let i = 0; return i++ !== j; }"
let bare_delete = first_error(shell("delete x"))
assert bare_delete.code == "TS1102" and bare_delete.category == .Semantic and bare_delete.span == model.Span(start: 40, end: 41)
assert bare_delete.message == "'delete' cannot be called on an identifier in strict mode."
for operand in ["delete 1", "delete (x)", "delete f()", "return delete `a`"] {
  let failure = first_error(shell(operand))
  assert failure.code == "TS2703" and failure.message == "The operand of a 'delete' operator must be a property reference.", operand
}
assert first_error(shell("delete (x)")).span == model.Span(start: 41, end: 42)
assert first_error(shell("delete 1")).span == model.Span(start: 40, end: 41)
assert emitted(shell("delete o.x; delete o[k]; delete (o.y)")) == "export default function host() { delete o.x; delete o[k]; delete (o.y); }"
let top_target = first_error("export let g = () => new.target;")
assert top_target.code == "TS17013" and top_target.category == .Semantic and top_target.span == model.Span(start: 21, end: 31)
assert top_target.message == "Meta-property 'new.target' is only allowed in the body of a function declaration, function expression, or constructor."
assert first_error("export let g = () => { return () => new.target };").code == "TS17013"
assert first_error(shell("return { m() { return new.target } }")).code == "TS17013"
assert parse(shell("return { m: () => new.target }")).diagnostics.is_empty()
assert emitted(shell("return function () { return new.target }")) == "export default function host() { return function () { return new.target; }; }"
assert emitted(shell("function g() { return () => new.target } return g")) == "export default function host() { function g() { return () => new.target; } return g; }"
assert parse("export function f() { return new.target }").diagnostics.is_empty()
assert emitted("export class C { constructor() { const t = new.target; } }") == "export class C { constructor() { const t = new.target; } }"
assert emitted("export const k = class { constructor() { const f = () => new.target; } };") == "export const k = class { constructor() { const f = () => new.target; } };"
assert first_error("export class E { m() { return new.target; } }").code == "TS17013"
assert first_error("export class F { x = new.target; }").code == "TS17013"
for source in [
  "export class C { constructor() { class D { x = new.target; } } }",
  "export class C { constructor() { class D { x = () => new.target; } } }",
  "export class C { constructor() { class D { static x = new.target; } } }",
  "export class C { constructor() { const k = class { y = new.target }; } }",
  "export function f() { class D { x = new.target; } return D; }",
] {
  assert first_error(source).code == "TS17013", source
}
assert parse("export class C { constructor() { class D { x = 1; } const t = new.target; } }").diagnostics.is_empty()
assert parse("export function g() { class D { x = 1; } return new.target; }").diagnostics.is_empty()
for arrow in [
  "return a || x => x", "return !x => 1", "return typeof x => 1", "return typeof (x) => 1", "return a && (x) => 1", "return a === x => 1",
  "return x => {}(1)", "return x => {}.y", "return (x) => {}[0]", "return (x) => {} || a", "return (x) => {} as any", "return x => 1 ? 2",
] {
  let failure = parse(shell(arrow))
  assert failure.statements.is_empty() and !failure.diagnostics.is_empty(), arrow
}
assert emitted(shell("return (x => 1).y")) == "export default function host() { return (x => 1).y; }"
assert emitted(shell("return a ? (x) : y => x")) == "export default function host() { return a ? (x) : y => x; }"
assert emitted(shell("return a ? (x): y => x : z")) == "export default function host() { return a ? (x) => x : z; }"
assert emitted(shell("return f(x => 1, (y) => 2, z => { return 3 })")) == "export default function host() { return f(x => 1, (y) => 2, z => { return 3; }); }"
assert emitted(shell("let f = x => x.y; return f")) == "export default function host() { let f = x => x.y; return f; }"
let branch_let = first_error(shell("if (a) let x = 1"))
assert branch_let.code == "TS1156" and branch_let.category == .Semantic and branch_let.message == "'let' declarations can only be declared inside a block."
assert branch_let.span == model.Span(start: 40, end: 43)
assert first_error(shell("if (a) const x = 1")).message == "'const' declarations can only be declared inside a block."
let branch_type = first_error(shell("if (a) type T = number"))
assert branch_type.code == "TS1156" and branch_type.message == "'type' declarations can only be declared inside a block."
assert branch_type.span == model.Span(start: 45, end: 46)
let branch_interface = first_error(shell("if (a) interface I { }"))
assert branch_interface.code == "TS1156" and branch_interface.message == "'interface' declarations can only be declared inside a block."
let branch_using = first_error(shell("if (a) using u = null"))
assert branch_using.code == "TS1156" and branch_using.message == "'using' declarations can only be declared inside a block."
assert branch_using.span == model.Span(start: 40, end: 45)
for branch in ["if (a) function g() {}", "if (a) b(); else function g() {}"] {
  let failure = first_error(shell(branch))
  assert failure.category == .Unsupported and failure.message == "Unsupported syntax: function declaration as a branch statement", branch
}
assert emitted(shell("if (a) var x = 1")) == "export default function host() { if (a) var x = 1; }"
let arrow_this = first_error(shell("return (this: any) => 1"))
assert arrow_this.code == "TS2730" and arrow_this.category == .Semantic and arrow_this.span == model.Span(start: 41, end: 45)
assert arrow_this.message == "An arrow function cannot have a 'this' parameter."
let catch_type = first_error(shell("try { a() } catch (e: string) { b(e) }"))
assert catch_type.code == "TS1196" and catch_type.category == .Semantic and catch_type.span == model.Span(start: 55, end: 61)
assert catch_type.message == "Catch clause variable type annotation must be 'any' or 'unknown' if specified."
assert emitted(shell("try { a() } catch (e: unknown) { b(e) }")) == "export default function host() { try { a(); } catch (e) { b(e); } }"

## Checker grammar errors surface only when the parse finds no syntax error, in source order.
for mixed in ["const x; let y = ;", "const [...r, q] = o; let y = ;", "const {a}; return (", "return 1++; let y = ;"] {
  let failure = parse(shell(mixed))
  assert failure.statements.is_empty() and failure.diagnostics.len() == 1, mixed
  assert failure.diagnostics[0].category in [model.Unsupported, model.Syntax], mixed
}
assert first_error(shell("delete x; with (a) {}")).code == "TS1102"
assert first_error(shell("const x; let y = ;")).span == model.Span(start: 50, end: 51)
assert first_error(shell("const x; const [...r, q] = o")).code == "TS1155"
assert first_error(shell("return 1++; const x")).code == "TS2357"
let missing_assignment = first_error("export let g = () => new.target; let y = ;")
assert missing_assignment.category == .Syntax and missing_assignment.code == "TS1109"
assert missing_assignment.span == model.Span(start: 41, end: 42)

## A template with line breaks emits one mapping segment per generated line, so later statements keep their positions.
pure map_of(text: Str) -> printer.Output {
  printer.emit(parse(text), false)?
}

let lf_template = map_of("export function t() { return `a\nb\nc`; }\nexport function u() { return 1; }")
assert lf_template.code == "export function t() { return `a\nb\nc`; }\nexport function u() { return 1; }"
assert lf_template.mappings == "AAAA;AACA;AACA;AACA"
let crlf_template = map_of("export function t() { return `a\r\nb\r\nc`; }\r\nexport function u() { return 1; }")
assert crlf_template == lf_template
let cr_template = map_of("export function t() { return `a\rb\rc`; }\nexport function u() { return 1; }")
assert cr_template == lf_template
let separator_template = map_of("export function t() { return `a\u{2028}b\u{2029}c`; }\nexport function u() { return 1; }")
assert separator_template.mappings == "AAAA;AACA;AACA;AACA"
assert separator_template.code == "export function t() { return `a\u{2028}b\u{2029}c`; }\nexport function u() { return 1; }"
let spaced_template = map_of("export function t(x: number) { return `a" + dollar + "{x}\n\nb`; }\n\nexport function u() { return 1; }")
assert spaced_template.mappings == "AAAA;AACA;AACA;AAEA"
let reflowed = map_of("export function t() {\n  return `a\nb`;\n}\nexport function u() { return 1; }")
assert reflowed.code == "export function t() { return `a\nb`; }\nexport function u() { return 1; }"
assert reflowed.mappings == "AAAA;AAEA;AAEA"
assert map_of("export function t() {\r\n  return `a\r\nb`;\r\n}\r\nexport function u() { return 1; }") == reflowed
let plain_pair = map_of("export function t() { return 1; }\nexport function u() { return 2; }")
assert plain_pair.mappings == "AAAA;AACA"
let arrow_template = map_of("export let shout = (w: string) => `" + dollar + "{w}!\n" + dollar + "{w}!!`;\nexport function after() { return 1 }")
assert arrow_template.mappings == "AAAA;AACA;AACA"

print "frontend tests passed"
