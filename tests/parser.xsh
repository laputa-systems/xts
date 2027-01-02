use src.core.locations
use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.program

const alias_source = "export type Makers<T> = { [K in keyof T]: T[K] extends new (...args: any[]) => any ? K : never }[keyof T]"
const stub_text = "declare module 'vitest' {\n  export const test: {\n    (name: string, fn: () => void | Promise<void>): void\n    todo(name: string, fn: () => void | Promise<void>): void\n  }\n  export function describe(name: string, fn: () => void): void\n  export const expect: {\n    (actual: unknown): any\n    fail(message: string): never\n  }\n}\ndeclare module 'happy-dom' {\n  export class Window {\n    document: any\n  }\n}\n"
const default_source = "export default function collect<T>(all?: Map<string, T>) { type Value = T; all = all || new Map(); return { all } }"

const nested = "export function sweep() { for (const x of rows) { for (var item of x) { item.default(); } x.done(); } }"
const template_source = "export interface Pair<K extends Key = Text, V = Value> extends Map<K, V>, View<K> { key: K; value: V }"
const class_text = "export declare class C<T, U> { private p; value: T\nother: NS.Box<U> }"
const source = "export function identify<T>(x: T): T { return x; }\nimport { identity } from \"./lib\";\nconst result: number = identity(42);\nprint(result);\ndeclare function print(x: number): void;"
const signature_text = "import type { App } from 'kit'; export declare function plugin<T, U>(x: T, options?: U): Legacy.App<{ docs: T }, U>; export declare function make(): Legacy.Options;"
# The standard library declarations the check path's global environment reads for these fixtures.
const standard_library_text = """
declare var Map: any;
interface Map<K, V> {}
declare var Set: any;
interface Set<T> {}
declare var Symbol: any;
interface Symbol {}
interface Text {}
declare class Error {}
declare var Promise: any;
interface Promise<T> {}
interface PropertyDescriptor {}
declare var Object: any;
interface Object {}
"""
let parser_lib = [model.Source(id: model.FileId(0), name: "lib.standard.d.ts", text: standard_library_text)]

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text:))
}

pure declaration_file(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(9), name: "legacy.d.ts", text:))
}

pure reported(text: Str) -> Bool {
  let parsed = declaration_file(text)
  !parsed.diagnostics.is_empty() or !parsed.withheld.is_empty()
}

let arrows = parse("import { Ops, State } from './ops'\nlet reset = (s: State) => { s.ok = false\ns.n = 0; s.list = [] }\nlet get = (obj: State, k: string | number) =>\n Ops.read(obj, k)")
assert arrows.diagnostics.is_empty() and arrows.statements.len() == 4
if let .ArrowLet(arrow) = arrows.statements[3].kind {
  assert !arrow.exported and arrow.target == null
  assert arrow.parameters[1].target == .UnionType([.NamedType(["string"], []), .NamedType(["number"], [])])
  assert arrow.body == .Concise(.Apply(.PropertyAccess(.ReadName("Ops"), "read"), [.ReadName("obj"), .ReadName("k")]))
} else { exit 1 }
let arrow_js = printer.emit(arrows, false)?
assert arrow_js.code == "import { Ops } from './ops.js';\nlet reset = (s) => { s.ok = false; s.n = 0; s.list = []; };\nlet get = (obj, k) => Ops.read(obj, k);"
assert arrow_js.mappings == "AAAA;AACA;AAEA"
assert printer.emit(arrows, true) is Err(.Unsupported)
let annotated = parse("""
import { cache, Item, Store, Fallback, build } from './lib'
export let items = new cache.Store<Item>()
export let get: Store<Item> = (item, key: string): Item => (item[key] || build(item)) as Fallback as Item
""")
assert annotated.diagnostics.is_empty()
if let .ArrowLet(arrow) = annotated.statements[6].kind {
  let item = model.NamedType(["Item"], [])
  assert arrow.exported and arrow.target == .NamedType(["Store"], [item]) and arrow.result == item
  assert arrow.parameters == [model.ArrowParameter("item", null), model.ArrowParameter("key", .NamedType(["string"], []))]
  if let .Concise(value) = arrow.body {
    let lookup = model.Indexed(.ReadName("item"), .ReadName("key"))
    let fallback = model.Apply(.ReadName("build"), [.ReadName("item")])
    let inner = model.ParenthesizedValue(.Binary(lookup, .LogicalOr, fallback))
    assert value == .AsExpression(.AsExpression(inner, .NamedType(["Fallback"], [])), item)
  } else { exit 1 }
} else { exit 1 }
assert printer.emit(annotated, false)?.code == """import { cache, build } from './lib.js';
export let items = new cache.Store();
export let get = (item, key) => (item[key] || build(item));"""
assert printer.emit(annotated, true) is Err(.Unsupported)
let asserted = parse("export let test = (x: any, y: any) => x as X || y as Y && (x as Value).ok")
assert printer.emit(asserted, false)?.code == "export let test = (x, y) => x || y && x.ok;"
let contextual: Map[Str] = {
  "main.ts": "export let read: (x: number) => number = (x) => x as number",
  "tsconfig.json": p"tests/project/tsconfig.json".read_text()?,
  "ambient.d.ts": "",
}
assert program.compile(contextual, .Emit).artifacts[0].output.code == "export let read = (x) => x;"
for operation in [program.Check, program.CheckedEmit, program.Bundle, program.CheckedBundle] {
  let rejected = program.compile(contextual, operation)
  assert rejected.artifacts.is_empty() and rejected.bundle == "" and rejected.diagnostics[0].category == .Unsupported
}
let chained = parse("let read = (a: A) => a.get(1).next()")
assert printer.emit(chained, false)?.code == "\"use strict\";\nlet read = (a) => a.get(1).next();"
let assertion_precedence = parse("export let eq = (x, y) => x === y as A | B")
if let .ArrowLet(arrow) = assertion_precedence.statements[0].kind {
  let target = model.UnionType([.NamedType(["A"], []), .NamedType(["B"], [])])
  assert arrow.body == .Concise(.Binary(.ReadName("x"), .StrictEqual, .AsExpression(.ReadName("y"), target)))
} else { exit 1 }
assert declaration_file("export let f: F = (x) => x").withheld[0].code == "TS1039"
for invalid in [
  "f: = (x) => x", "f: F = (x:) => x", "f = (arguments) => x",
  "f = (x): T\n=> x", "f = (x): => x", "f = (x) => x as", "f = (x) => x\nas T",
  "f = (x) => x as A()", "f = (x) => x as A ||", "f = (x) => x as T &&& x",
  "f: F = (x) => { return (x as T }", "f = (x) => x as Box<T",
] {
  let failed = parse("let ok = () => true; export let " + invalid)
  assert !failed.diagnostics.is_empty() and failed.statements.is_empty(), invalid
}
let typed_number = parse("let ok = () => true; export let f: F = 1")
assert typed_number.diagnostics.is_empty() and typed_number.statements[1].kind is .ModuleStatement(_, _)
var deep_assertions = "x"
for _ in range(60) { deep_assertions += " as T" }
let too_many = parse("export let f = (x) => " + deep_assertions)
assert too_many.statements.is_empty() and too_many.diagnostics[0].category == .Unsupported
for invalid in [
  "(a: A) = > a.get()", "(a: A)\n=> a.get()", "(this: A) => a.get()",
  "(a: A) => { a.x = 1 a.y = false }", "(a: A) => a.get(1,,)",
  "(a: A) => { a.x = []; ", "(a: A) => a.get(a).next(",
] {
  let rejected = parse("let handler = " + invalid)
  assert rejected.statements.is_empty() and !rejected.diagnostics.is_empty(), invalid
}
let spy_on = p"tests/external/tinyspy/src/spyOn.ts".read_text()?
let prefix = parse(spy_on.split("export function internalSpyOn")[0])
assert prefix.diagnostics.is_empty()
let prefix_js = printer.emit(prefix, false)?
assert prefix_js.code == """let getDescriptor = (obj, method) => Object.getOwnPropertyDescriptor(obj, method);
let prototype = (fn, val) => { if (val != null && typeof val === 'function' && val.prototype != null) { Object.setPrototypeOf(fn.prototype, val.prototype); } };
export {};"""
let precedence_example = parse("export function ready(a: any, b: any, c: any) { return a || b && c.tag !== null }")
assert precedence_example.diagnostics.is_empty()
if let .Implementation(fn) = precedence_example.statements[0].kind {
  let test = model.Binary(.PropertyAccess(.ReadName("c"), "tag"), .StrictNotEqual, .Scalar(.NullLiteral))
  assert fn.body.statements == [model.ReturnValue(.Binary(.ReadName("a"), .LogicalOr, .Binary(.ReadName("b"), .LogicalAnd, test)))]
} else { exit 1 }
let grouped = parse("import { sink, Item, fallback } from './lib'; let call = (item: Item) => { if ((item || fallback) && !item.done) { sink.use(item.data.key) } }")
assert printer.emit(grouped, false)?.code == """import { sink, fallback } from './lib.js';
let call = (item) => { if ((item || fallback) && !item.done) { sink.use(item.data.key); } };"""
for bad_test in ["a & & b", "a |/**/| b", "a = == b", "a &&", "a || (b", "a.", "a?.", "!"] {
  let failure = parse("let check = (a: any, b: any) => { if (" + bad_test + ") { a.run(b) } }")
  assert failure.statements.is_empty() and !failure.diagnostics.is_empty(), bad_test
}
let template_alias = declaration_file(r"""type Key = `a\n${A | B}:${C}!`; type Fixed = `done`""")
assert template_alias.diagnostics.is_empty() and template_alias.statements.len() == 2
if let .TypeAlias(alias) = template_alias.statements[0].kind {
  if let .TemplateType(head, spans) = alias.target {
    assert head.raw == r"""`a\n${""" and head.cooked == "a\n"
    assert spans.len() == 2 and spans[0].literal.cooked == ":" and spans[1].literal.cooked == "!"
    assert spans[0].target == .UnionType([.NamedType(["A"], []), .NamedType(["B"], [])])
    assert spans[1].target == .NamedType(["C"], [])
  } else { exit 1 }
} else { exit 1 }
for text in [r"""`${}`""", r"""`${A""", r"""`${A}bad""", r"""`\xZZ`"""] {
  let broken = declaration_file("type Good = true; type Bad = " + text)
  assert ! broken.diagnostics.is_empty() and broken.statements.is_empty()
}

let literal_alias = declaration_file("type Flag = 'enabled' | 1 | false | null")
assert literal_alias.diagnostics.is_empty()
if let .TypeAlias(alias) = literal_alias.statements[0].kind {
  assert alias.target == .UnionType([
    .LiteralTypeNode(.StringLiteral("'enabled'")),
    .LiteralTypeNode(.NumberLiteral("1")),
    .LiteralTypeNode(.BooleanLiteral(false)),
    .LiteralTypeNode(.NullLiteral),
  ])
} else { exit 1 }

let call = parse("""export const id = util.keys.for('a\\n', "b",);""")
assert call.diagnostics.is_empty() and call.statements.len() == 1
assert call.statements[0].name == "id"
assert call.statements[0].kind == model.ExportMemberCall(["util", "keys", "for"], ["'a\\n'", "\"b\""])
assert printer.emit(call, false)?.code == """export const id = util.keys.for('a\\n', "b");"""
assert printer.emit(call, true) is Err(.Unsupported)
assert parse("export const \\u0061 = api.make('id')").diagnostics.is_empty()
assert printer.emit(parse("export const id = api.default()"), false)?.code == "export const id = api.default();"
for binding in ["await", "arguments", "eval"] {
  assert !parse(f"export const {binding} = api.make('id')").diagnostics.is_empty()
}
for invalid in ["class.for('a')", "x.1('a')", "x.for('a' 'b')", "x.for('a',,)", "x.for('\\1')"] {
  let bad = parse(f"export const id = {invalid};")
  assert bad.statements.is_empty() and !bad.diagnostics.is_empty()
}
for general in ["x('a')", "x.for(a)", "x.for(1)", "x.\\u0066or('a')"] {
  let accepted = parse(f"export const id = {general};")
  assert accepted.diagnostics.is_empty() and accepted.statements.len() == 1, general
  assert accepted.statements[0].name == "id" and accepted.statements[0].kind is .ModuleStatement(_, _), general
}
let restore = parse(p"tests/external/tinyspy/src/restoreAll.ts".read_text()?)
assert restore.diagnostics.is_empty() and restore.statements.len() == 2
let iteration = model.Iteration(binding: .Let, name: "fn", iterable: "spies")
assert restore.statements[1].name == "restoreAll"
assert restore.statements[1].kind == model.ExportProcedure([.ForOf(iteration, [.MethodCall("fn", "restore")]), .MethodCall("spies", "clear")])
let restored = printer.emit(restore, false)?
assert restored.code == "import { spies } from './internal.js';\nexport function restoreAll() { for (let fn of spies) { fn.restore(); } spies.clear(); }"
assert restored.mappings == "AAAA;AAEA"
assert printer.emit(restore, true) is Err(.Unsupported)
assert printer.emit(parse(nested), false)?.code == nested
for body in ["for (let eval of xs) {}", "for (let x of xs) { x.f()", "x.f() y.g()"] {
  let invalid = parse("export function run() { " + body + " }")
  assert invalid.statements.is_empty() and !invalid.diagnostics.is_empty(), body
}
for body in ["for (let x in xs) { x.f() }", "for (x of xs) { x.f() }", "for (let x of xs) x.f()", "for (let x of xs) { x.f(1) }", "x.f"] {
  assert parse("export function run() { " + body + " }").diagnostics.is_empty(), body
}
assert parse("export function run() { x.f().g() }").diagnostics.is_empty()
assert parse("export function run() { x.f(); value = 1; }").diagnostics.is_empty()
let construction = parse("export let table = new ns.Map<string, Set<api.Item[]>>()")
assert construction.diagnostics.is_empty() and construction.statements.len() == 1
let item_type = model.NamedType(["api", "Item"], [])
assert construction.statements[0].kind == model.ExportConstruction(["ns", "Map"], [
  .NamedType(["string"], []), .NamedType(["Set"], [.ArrayType(item_type)]),
])
assert construction.statements[0].span == model.Span(start: 0, end: construction.source.text.byte_len())
assert printer.emit(construction, false)?.code == "export let table = new ns.Map();"
assert printer.emit(construction, true) is Err(.Unsupported)
assert printer.emit(parse("export let table = new Map()"), false)?.code == "export let table = new Map();"
assert printer.emit(parse("export let items = new Set<T>"), false)?.code == "export let items = new Set;"
assert printer.emit(parse("export let items = new Set<T()"), false)?.code == "export let items = new Set < T();"
for invalid in [
  "Set<>()", "Set?.()", "void()", "a..B()",
] {
  let failed = parse(f"export let items = new {invalid}")
  assert failed.statements.is_empty() and !failed.diagnostics.is_empty(), invalid
}
assert printer.emit(parse("export let items = new Set<T>(value)"), false)?.code == "export let items = new Set(value);"
assert printer.emit(parse("export let items = new Set<T>().clear()"), false)?.code == "export let items = new Set().clear();"
assert reported("export let items = new Set<number>()")
let constructors: Map[Str] = {
  "main.ts": "export let spies = new Set<SpyImpl>()\nexport let cache = new Map<string, SpyImpl>()",
  "tsconfig.json": p"tests/project/tsconfig.json".read_text()?,
  "ambient.d.ts": p"tests/project/ambient.d.ts".read_text()?,
}
let erased = program.compile(constructors, .Emit)
assert erased.diagnostics.is_empty() and erased.artifacts.len() == 1
assert erased.artifacts[0].output.code == "export let spies = new Set();\nexport let cache = new Map();"
assert erased.artifacts[0].output.mappings == "AAAA;AACA"
for operation in [program.Check, program.CheckedEmit] {
  let rejected = program.compile(constructors, operation, [], parser_lib)
  assert rejected.artifacts.is_empty() and rejected.bundle == ""
  assert [item.code for item in rejected.diagnostics] == ["TS2304", "TS2304"]
  assert [item.span for item in rejected.diagnostics] == [model.Span(start: 27, end: 34), model.Span(start: 73, end: 80)]
}
for operation in [program.Bundle, program.CheckedBundle] {
  let rejected = program.compile(constructors, operation, [], parser_lib)
  assert rejected.artifacts.is_empty() and rejected.bundle == "" and rejected.diagnostics[0].category == .Unsupported
}
let tiny = p"tests/external/tinyspy/src/constants.ts".read_text()?
let project: Map[Str] = {"main.ts": tiny, "tsconfig.json": p"tests/project/tsconfig.json".read_text()?, "ambient.d.ts": ""}
assert program.compile(project, .Emit).artifacts[0].output.code == "export const S = Symbol.for('tinyspy:spy');"
for operation in [program.Check, program.CheckedEmit, program.Bundle, program.CheckedBundle] {
  let rejected = program.compile(project, operation, [], parser_lib)
  assert rejected.artifacts.is_empty() and rejected.bundle == "" and rejected.diagnostics[0].category == .Unsupported
}

let parsed = parse(source)
assert parsed.diagnostics.is_empty()
assert parsed.statements.len() == 5
assert parsed.statements[0] == model.Statement(
  kind: .Identity,
  span: model.Span(start: 0, end: 50),
  name: "identify",
  annotation: "T",
  value: "x",
  specifier: "",
)
assert parsed.statements[1].name == "identity" and parsed.statements[1].specifier == "./lib"
assert parsed.statements[2].name == "result" and parsed.statements[2].kind == model.Constant(model.Call(model.Span(start: 91, end: 97), [model.TypeRef(name: "number", argument: "")], .NumericArgument)) and parsed.statements[2].value == "42" and parsed.statements[2].specifier == "identity"
assert parsed.statements[3].kind == .Print and parsed.statements[3].name == "result"
let input = model.Parameter("x", .RequiredParameter, .NamedType(["number"], []))
assert parsed.statements[4].kind == .Declare(model.Signature(exported: false, type_parameters: [], parameters: [input], result: .NamedType(["void"], [])))

let signatures = parser.parse(model.Source(id: model.FileId(5), name: "index.d.ts", text: signature_text))
assert signatures.diagnostics.is_empty() and signatures.statements.len() == 3
if let .Declare(plugin) = signatures.statements[1].kind {
  assert plugin.exported and plugin.type_parameters == [model.TypeParameter(name:, constraint: null, fallback: null, modifiers: []) for name in ["T", "U"]]
  assert plugin.parameters == [model.Parameter("x", .RequiredParameter, .NamedType(["T"], [])), model.Parameter("options", .OptionalParameter, .NamedType(["U"], []))]
  let shape = model.ObjectType([.RequiredProperty(model.Property("docs", model.TypeRef(name: "T", argument: "")))])
  assert plugin.result == .NamedType(["Legacy", "App"], [shape, .NamedType(["U"], [])])
} else { exit 1 }
if let .Declare(make) = signatures.statements[2].kind {
  assert make.parameters.is_empty() and make.result == .NamedType(["Legacy", "Options"], [])
} else { exit 1 }
for malformed_signature in ["declare function f(,): void;", "declare function f(x?: ): number;", "declare function f(): App<>;", "declare function f(): NS.;"] {
  let invalid_signature = parse(malformed_signature)
  assert invalid_signature.statements.is_empty() and ! invalid_signature.diagnostics.is_empty()
}
let renamed = parse("export function copy<U>(item: U): U { return item; }\nconst answer: string = copy(\"é\");")
assert renamed.diagnostics.is_empty() and renamed.statements[0].name == "copy" and renamed.statements[1].value == "\"é\""
assert renamed.statements[1].span.end == renamed.source.text.byte_len()

for invalid in [
  "const x: number = f(1); )",
  "import { x } from \"x';",
  "const const: number = f(1);",
  "const\u{2060}x: number = f(1);",
] {
  let result = parse(invalid)
  assert ! result.diagnostics.is_empty() and result.statements == [], invalid
}
let keyword_type = parse("const x: return = f(1);")
assert keyword_type.diagnostics.is_empty() and keyword_type.statements.len() == 1 and keyword_type.statements[0].name == "x"

for separator in ["\u{85}", "\u{200b}"] {
  let spaced = parse("const" + separator + "x: number = f(1);")
  assert spaced.diagnostics.is_empty() and spaced.statements[0].name == "x", separator
}

var many = ""

for _ in range(100) { many += "print(value);\n" }

let scaled = parse(many)
assert scaled.diagnostics.is_empty() and scaled.statements.len() == 100


let imports = parse("// test\u{2028}import { α, beta, } from './lib';\nconst café: string = α('it\\'s');\nconst y: number = beta(5);")
assert imports.diagnostics == [] and imports.statements.len() == 4
assert imports.statements[0].span == imports.statements[1].span and imports.statements[0].span.start == 10
assert imports.statements[0].name == "α" and imports.statements[1].name == "beta"
assert imports.statements[2].name == "café" and imports.statements[2].value == "'it\\'s'"
assert imports.statements[3].value == "5"
let syntax = parse("const x: number = identity(;")
assert syntax.statements == [] and syntax.diagnostics[0].category == .Syntax
assert syntax.diagnostics[0].code == "TS1005" and syntax.diagnostics[0].message == "')' expected."
assert syntax.diagnostics[0].span == model.Span(start: 27, end: 28)
let trailing_question = parse(source + "?")
assert trailing_question.statements == [] and trailing_question.diagnostics.len() == 1
assert trailing_question.diagnostics[0].code == "TS1128" and trailing_question.diagnostics[0].message == "Declaration or statement expected."
assert trailing_question.diagnostics[0].span == model.Span(start: 177, end: 178)
assert printer.emit(parse("export function f<T>(x: T): T { return/*\u{2028}*/x; }"), false)?.code == "export function f(x) { return; x; }"
assert parse("const \\u0078: number = f(1);").statements[0].name == "x"

let exports = parse("export const answer = 42; export { answer as result } from './data'; export { x, y } from './more';")
assert exports.diagnostics == [] and exports.statements.len() == 4
assert exports.statements[0].kind is .ExportInteger(_) and exports.statements[0].value == "42"
assert exports.statements[1].kind == .Reexport and exports.statements[1].value == "answer" and exports.statements[1].name == "result"
assert exports.statements[2].value == "x" and exports.statements[3].value == "y"
let keyword_exports = parse("export { g as default, h as class } from './re3'; import { default as item } from './lib';")
assert keyword_exports.diagnostics.is_empty()
assert [s.name for s in keyword_exports.statements] == ["default", "class", "item"]
assert [s.value for s in keyword_exports.statements] == ["g", "h", "default"]
assert printer.emit(parse("export { g as default } from './re3'"), false) is Err(.Unsupported)
assert printer.emit(parse("export * as default from './re3'"), false)?.code == "export * as default from './re3.js';"
assert printer.emit(parse("import { default as item } from './lib'; print(item);"), false)?.code == "import { default as item } from './lib.js';\nprint(item);"
for bad_import in ["default", "a as class", "default as default"] {
  assert !parse("import { " + bad_import + " } from './lib';").diagnostics.is_empty()
}
let aliases = parse("export { x as y, z } from './lib'; import { alpha as ca, Gamma as cg } from './cancelled-a';")
assert aliases.diagnostics.is_empty() and aliases.statements.len() == 4
assert [s.name for s in aliases.statements] == ["y", "z", "ca", "cg"]
assert [s.value for s in aliases.statements] == ["x", "z", "alpha", "Gamma"]
let declarations = parser.parse(model.Source(
  id: model.FileId(3), name: "index.d.ts",
  text: "declare var dup: string; export declare const x: number; declare let flag: boolean | string;",
))
assert declarations.diagnostics.is_empty() and declarations.statements.len() == 3
assert declarations.statements[0].kind == .Ambient(model.Variable(.Var, false, [model.TypeRef(name: "string", argument: "")]))
assert declarations.statements[1].kind == .Ambient(model.Variable(.Const, true, [model.TypeRef(name: "number", argument: "")]))
assert declarations.statements[2].kind == .Ambient(model.Variable(.Let, false, [model.TypeRef(name: "boolean", argument: ""), model.TypeRef(name: "string", argument: "")]))
assert parse("export declare const x: number;").diagnostics.is_empty()
let incomplete = parser.parse(model.Source(id: model.FileId(4), name: "x.d.ts", text: "declare var a: number; export declare let b: ;"))
let ambient_expressions = parser.parse(model.Source(id: model.FileId(4), name: "x.d.ts", text: "declare const a: number; a;\na"))
assert ambient_expressions.diagnostics.is_empty() and ambient_expressions.statements.len() == 3
for item in ambient_expressions.statements[1..] {
  assert item.kind == .IdentifierExpression and item.name == "a"
}
assert ! parse("a b;").diagnostics.is_empty()
let literals = parser.parse(model.Source(id: model.FileId(4), name: "x.d.ts",
  text: "export const x = 1; export const b: 2; declare let t: true; interface Left { kind: 'left'; ok?: false; none: null }"))
assert literals.diagnostics.is_empty() and literals.statements.len() == 4
assert literals.statements[0].kind == .AmbientInitializer(true, .NumberLiteral("1"))
assert literals.statements[1].kind == .AmbientLiteral(.Const, true, .NumberLiteral("2"))
assert literals.statements[2].kind == .AmbientLiteral(.Let, false, .BooleanLiteral(true))
if let .AmbientInterface(shape) = literals.statements[3].kind {
  assert shape.members == [
    model.LiteralProperty("kind", false, .StringLiteral("'left'")),
    model.LiteralProperty("ok", true, .BooleanLiteral(false)),
    model.LiteralProperty("none", false, .NullLiteral),
  ]
} else { exit 1 }
let declaration_statements = parser.parse(model.Source(id: model.FileId(4), name: "x.d.ts", text: "for (;;) {}\nwhile (e) {}\nreturn;\nbreak;\n{}"))
assert declaration_statements.diagnostics.is_empty() and declaration_statements.checks.is_empty() and declaration_statements.statements.len() == 5
for bad in ["export const missing: ;", "export let a = 1;", "declare const b = null;", "export const c: 01;"] {
  let rejected = parser.parse(model.Source(id: model.FileId(4), name: "x.d.ts", text: bad))
  assert (!rejected.diagnostics.is_empty() and rejected.statements.is_empty()) or !rejected.withheld.is_empty(), bad
}
assert ! incomplete.diagnostics.is_empty() and incomplete.statements.is_empty()
for invalid in ["export const x = 01;", "export { x as y, z as } from './lib';"] {
  assert ! parse(invalid).diagnostics.is_empty()
}
let undeclared_export = parse("export { x };")
assert undeclared_export.diagnostics.is_empty() and printer.emit(undeclared_export, false)?.code == "export { x };"

let stars = parse("export * from './data'; export * as ns from 'pkg';")
assert stars.diagnostics.is_empty() and stars.statements.len() == 2
assert stars.statements[0].kind == .ExportAll and stars.statements[0].name == ""
assert stars.statements[0].specifier == "./data" and stars.statements[0].span == model.Span(start: 0, end: 23)
assert stars.statements[1].kind == .ExportAll and stars.statements[1].name == "ns"
assert stars.statements[1].specifier == "pkg"
for invalid in ["export *;", "export * as from 'pkg';", "export * from name;", "export * as 2 from 'pkg';"] {
  let rejected = parse(invalid)
  assert rejected.statements.is_empty() and ! rejected.diagnostics.is_empty()
}
let interfaces = parse("export interface Point { x: number, y: number\nlabel: string, }\ninterface Local { p: Point }")
assert interfaces.diagnostics.is_empty() and interfaces.statements.len() == 2
if let .Interface(point) = interfaces.statements[0].kind {
  assert point.exported and [item.name for item in point.properties] == ["x", "y", "label"]
} else { exit 1 }
if let .Interface(local) = interfaces.statements[1].kind {
  assert ! local.exported
} else { exit 1 }
let environments = parser.parse(model.Source(
  id: model.FileId(8), name: "env.d.ts",
  text: "export interface ProcessEnv { [key: string]: string | undefined; TZ?: string\n HOME: string }\ninterface Env extends ProcessEnv, RequiredEnv {}",
))
assert environments.diagnostics.is_empty() and environments.statements.len() == 2
let string_ref = model.TypeRef(name: "string", argument: "")
if let .AmbientInterface(process_env) = environments.statements[0].kind {
  assert process_env.exported and process_env.bases.is_empty()
  assert process_env.members == [
    model.IndexMember(model.IndexSignature("key", string_ref, [string_ref, model.TypeRef(name: "undefined", argument: "")])),
    model.OptionalProperty(model.Property("TZ", string_ref)),
    model.RequiredProperty(model.Property("HOME", string_ref)),
  ]
} else { exit 1 }
if let .AmbientInterface(derived) = environments.statements[1].kind {
  assert ! derived.exported and derived.members.is_empty()
  assert derived.bases == [model.TypeRef(name: "ProcessEnv", argument: ""), model.TypeRef(name: "RequiredEnv", argument: "")]
} else { exit 1 }
let computed_fields = declaration_file("interface Values { [S]: A; [N.k]?: B }")
assert computed_fields.diagnostics.is_empty()
if let .AmbientInterface(values) = computed_fields.statements[0].kind {
  assert values.members == [
    model.ComputedProperty(["S"], false, .NamedType(["A"], [])),
    model.ComputedProperty(["N", "k"], true, .NamedType(["B"], [])),
  ]
} else { exit 1 }
type AmbientInvalid = {text: Str, code: Str}
for row in [AmbientInvalid(text: "extends A,,B {}", code: "TS1109"), AmbientInvalid(text: "{ [k: string: number }", code: "TS1005"), AmbientInvalid(text: "{ [k.]: number }", code: "TS1003")] {
  let bad_env = parser.parse(model.Source(id: model.FileId(8), name: "env.d.ts", text: "interface Valid { k: number } interface Bad " + row.text))
  assert bad_env.statements.is_empty() and bad_env.diagnostics[0].code == row.code, row.text
}
let bad_env_object = parser.parse(model.Source(id: model.FileId(8), name: "env.d.ts", text: "interface Valid { k: number } interface Bad extends {}"))
assert bad_env_object.withheld[0].code == "TS1097"
let computed_initializer = parser.parse(model.Source(id: model.FileId(8), name: "env.d.ts", text: "interface Valid { k: number } interface Bad { [k + a]: number }"))
assert computed_initializer.diagnostics.is_empty() and computed_initializer.withheld[0].code == "TS1169"
for invalid in ["{ x?: }", "{ [k: string]: number | }", "{ [k]: }"] {
  let bad_env = parser.parse(model.Source(id: model.FileId(8), name: "env.d.ts", text: "interface Valid { k: number } interface Bad " + invalid))
  assert bad_env.statements.is_empty() and bad_env.diagnostics[0].code == "TS1110"
}
let optional_source = parse("interface Env { optional?: string }")
assert optional_source.diagnostics.is_empty() and optional_source.statements[0].kind is .AmbientInterface(_)
assert ! parse("interface Env { optional?: }").diagnostics.is_empty()
let globals_text = p"tests/globals.d.ts".read_text()?
let globals = declaration_file(globals_text)
assert globals.diagnostics.is_empty() and globals.statements.len() == 10
let array_decl = globals.statements[0]
assert array_decl.name == "Array" and array_decl.annotation == "T"
if let .GenericInterface(array_type) = array_decl.kind {
  let number_ref = model.TypeRef(name: "number", argument: "")
  assert array_type.properties == [
    model.RequiredProperty(model.Property("length", number_ref)),
    model.IndexMember(model.IndexSignature("index", number_ref, [model.TypeRef(name: "T", argument: "")])),
  ]
} else { exit 1 }
assert globals.statements[1].kind == .AmbientInterface(model.InterfaceDeclaration(exported: false, bases: [], members: []))
if let .AmbientInterface(callable) = globals.statements[2].kind {
  assert callable.bases == [model.TypeRef(name: "Function", argument: "")] and callable.members.is_empty()
} else { exit 1 }
assert declaration_file(globals_text + "@").statements.is_empty()
assert printer.emit(globals, false) is Err(.Unsupported)
for schema in ["interface Empty {}", "interface Values<T> { count: number; [i: number]: T }", "interface Meta<T> { name: string }"] {
  assert declaration_file(schema).diagnostics.is_empty() and parse(schema).diagnostics.is_empty()
  var root_files = project
  root_files["main.ts"] = ""
  root_files["ambient.d.ts"] = schema
  let root_check = program.compile(root_files, .CheckedEmit)
  assert root_check.artifacts.is_empty() and root_check.diagnostics[0].category == .Unsupported
}
let template_file = parse(template_source)
assert template_file.diagnostics.is_empty() and template_file.statements.len() == 1
if let .TemplateInterface(pair) = template_file.statements[0].kind {
  assert pair.exported and pair.parameters.len() == 2 and pair.members.len() == 2
  assert pair.parameters[0] == model.TypeParameter(name: "K", constraint: .NamedType(["Key"], []), fallback: .NamedType(["Text"], []), modifiers: [])
  assert pair.parameters[1] == model.TypeParameter(name: "V", constraint: null, fallback: .NamedType(["Value"], []), modifiers: [])
  assert pair.bases == [model.NamedType(["Map"], [.NamedType(["K"], []), .NamedType(["V"], [])]), model.NamedType(["View"], [.NamedType(["K"], [])])]
} else { exit 1 }
if let Ok(printed) = printer.emit(template_file, false) { assert printed.code == "export {};" } else { exit 1 }
var template_project = project
template_project["main.ts"] = template_source
let template_check = program.compile(template_project, .CheckedEmit, [], parser_lib)
assert template_check.artifacts.is_empty()
assert [item.code for item in template_check.diagnostics] == ["TS2304", "TS2304", "TS2304"]
assert [item.span for item in template_check.diagnostics] == [model.Span(start: 32, end: 35), model.Span(start: 48, end: 53), model.Span(start: 74, end: 78)]
for bad_header in ["<T, U> extends {}", "<T, U> extends Map<T,,U> { x: U }", "<T extends > { x: T }", "<T, U> extends X | Y { x: T }"] {
  assert ! parse("interface Broken" + bad_header).diagnostics.is_empty()
}
let generic = parse("export interface Cell<T> { data: T\r\nnext: Cell<T> }")
assert generic.statements[0].kind == .Generic(model.Shape([
  model.Property("data", model.TypeRef(name: "T", argument: "")),
  model.Property("next", model.TypeRef(name: "Cell", argument: "T")),
], true))
assert ! parse("interface Bad<T> { a: T; a: T }").diagnostics.is_empty()
assert parse("interface Bad<T> { next: Bad<T> }").diagnostics.is_empty()
for bad in ["interface Bad { a: number b: string }", "interface Bad { a: number,, }"] {
  assert ! parse(bad).diagnostics.is_empty()
}
let effects = parse("import './first'; import 'second'; export {};")
assert effects.diagnostics.is_empty() and effects.statements.len() == 3
assert effects.statements[0].kind == .SideEffectImport and effects.statements[0].specifier == "./first"
assert effects.statements[1].kind == .SideEffectImport and effects.statements[1].specifier == "second"
assert effects.statements[2].kind == .ModuleMarker and effects.statements[2].specifier == ""
for malformed in ["export 'side';", "import './x' from './y';", "export {,};"] {
  assert ! parse(malformed).diagnostics.is_empty()
}
let mixed = parse("import { type Node as N, type as alias, type as, type as as last } from './lib';")
assert mixed.diagnostics.is_empty() and mixed.statements.len() == 4
let keyword_alias = parse("import { type as as } from './lib';")
assert keyword_alias.diagnostics.is_empty() and keyword_alias.statements.len() == 1 and keyword_alias.statements[0].kind is .Import(_) and keyword_alias.statements[0].name == "as"
assert mixed.statements[0].kind == .TypeOnly(.NamedImport) and mixed.statements[0].name == "N" and mixed.statements[0].value == "Node"
assert mixed.statements[1].kind is .Import(_) and mixed.statements[1].value == "type" and mixed.statements[1].name == "alias"
assert mixed.statements[2].kind == .TypeOnly(.NamedImport) and mixed.statements[2].name == "as"
assert mixed.statements[3].kind == .TypeOnly(.NamedImport) and mixed.statements[3].value == "as" and mixed.statements[3].name == "last"
let types = parse("export type { X as A, Y } from 'one'; export { type Z, type as t } from 'two'; export type * from 'three';")
assert types.statements[0].kind == .TypeOnly(.NamedExport) and types.statements[0].name == "A"
assert types.statements[1].kind == .TypeOnly(.NamedExport) and types.statements[2].kind == .TypeOnly(.NamedExport)
assert types.statements[3].kind == .Reexport and types.statements[3].value == "type"
assert types.statements[4].kind == .TypeOnly(.StarExport)
for invalid_clause in ["import type 'bad';", "import type { type T } from 'bad';", "export { type X as } from 'bad';"] {
  assert ! parse(invalid_clause).diagnostics.is_empty()
}
let inserted = parse("export * from './a' /*\r\n*/ export * from './b' // tail")
assert inserted.diagnostics.is_empty() and inserted.statements.len() == 2
assert inserted.statements[0].span == model.Span(start: 0, end: 19)
assert inserted.statements[1].span == model.Span(start: 27, end: 46)
assert ! parse("export * from './a' export * from './b'").diagnostics.is_empty()
assert ! parse("export * from './a' /* inline */ export * from './b'").diagnostics.is_empty()
assert parse("export * from './a'\u{2028}export * from './b'").statements.len() == 2
assert ! parse("interface I { x: number").diagnostics.is_empty()
let classes = parser.parse(model.Source(id: model.FileId(6), name: "index.d.ts", text: class_text + " declare class Empty {}"))
assert classes.diagnostics.is_empty() and classes.statements.len() == 2
assert classes.statements[0].name == "C" and classes.statements[0].span == model.Span(start: 0, end: class_text.byte_len())
if let .AmbientClass(declaration) = classes.statements[0].kind {
  assert declaration.exported and declaration.type_parameters == [model.TypeParameter(name:, constraint: null, fallback: null, modifiers: []) for name in ["T", "U"]]
  assert declaration.members == [
    model.ClassMember(name: "p", private: true, static: false, kind: .Field(null)),
    model.ClassMember(name: "value", private: false, static: false, kind: .Field(.NamedType(["T"], []))),
    model.ClassMember(name: "other", private: false, static: false, kind: .Field(.NamedType(["NS", "Box"], [.NamedType(["U"], [])]))),
  ]
} else { exit 1 }
assert classes.statements[1].kind == .AmbientClass(model.ClassDeclaration(exported: false, type_parameters: [], base: null, members: []))
let hierarchy = parser.parse(model.Source(
  id: model.FileId(6), name: "index.d.ts",
  text: "export declare class Base { private brand: string; parse(x: unknown): unknown }\nexport declare class Widget extends Base { static first: number; static second: string; name: string }",
))
assert hierarchy.diagnostics.is_empty() and hierarchy.statements.len() == 2
if let .AmbientClass(parent) = hierarchy.statements[0].kind {
  assert parent.members[0].private and parent.members[0].name == "brand"
  let parameter = model.Parameter("x", .RequiredParameter, .NamedType(["unknown"], []))
  let method = model.Signature(exported: false, type_parameters: [], parameters: [parameter], result: .NamedType(["unknown"], []))
  assert parent.members[1] == model.ClassMember(name: "parse", private: false, static: false, kind: .Method(method))
} else { exit 1 }
if let .AmbientClass(widget) = hierarchy.statements[1].kind {
  assert widget.base == model.TypeRef(name: "Base", argument: "")
  assert [member.name for member in widget.members] == ["first", "second", "name"]
  assert [member.static for member in widget.members] == [true, true, false]
} else { exit 1 }
assert parse(class_text).diagnostics.is_empty()
for invalid_class in ["C { p: }", "C { x y }", "C { private\np }", "C { constructor: T }", "C<T { }", "C {", "C { f(): }", "C extends {}", "C { static }", "C { f(): T {} }"] {
  let rejected = parser.parse(model.Source(id: model.FileId(6), name: "index.d.ts", text: class_text + " declare class " + invalid_class))
  if invalid_class in ["C { private\np }", "C { static }"] { assert rejected.withheld[0].code == "TS7008"; continue }
  if invalid_class == "C { f(): T {} }" { assert rejected.withheld[0].code == "TS1183"; continue }
  if invalid_class == "C extends {}" { assert rejected.withheld[0].code == "TS1097"; continue }
  assert rejected.statements.is_empty() and (rejected.diagnostics[0].category == .Unsupported or rejected.diagnostics[0].code in ["TS1110", "TS1005", "TS1434", "TS1097"]), invalid_class
}
let legacy = declaration_file("declare namespace legacy { const legacyValue: number; interface LegacyOptions { on: boolean } }\nexport = legacy;")
assert legacy.diagnostics.is_empty() and legacy.statements.len() == 2
if let .AmbientNamespace(namespace) = legacy.statements[0].kind {
  assert ! namespace.exported and namespace.body.len() == 2
  assert namespace.body[0].name == "legacyValue" and namespace.body[0].span == model.Span(start: 27, end: 53)
  assert namespace.body[0].kind == .Ambient(model.Variable(.Const, false, [model.TypeRef(name: "number", argument: "")]))
  assert namespace.body[1].name == "LegacyOptions" and namespace.body[1].kind is .Interface(_)
} else { exit 1 }
assert legacy.statements[1].kind == .ExportEquals and legacy.statements[1].name == "legacy"
let shim = declaration_file("export import Options = Legacy.Options;")
assert shim.diagnostics.is_empty() and shim.statements[0].name == "Options"
assert shim.statements[0].kind == .ImportEquals(model.ImportAlias(true, ["Legacy", "Options"]))
for declaration in ["export declare namespace Widget { const third: boolean }", "export = legacy;", "import Local = Legacy.Options;"] {
  let ambient = declaration_file(declaration)
  assert ambient.diagnostics.is_empty() and printer.emit(ambient, false) is Err(.Unsupported)
  assert parse(declaration).diagnostics.is_empty() == !declaration.starts_with("export ="), declaration
  var files = project
  files["main.ts"] = ""
  files["ambient.d.ts"] = declaration
  let checked = program.compile(files, .CheckedEmit)
  assert checked.artifacts.is_empty() and checked.diagnostics[0].category == .Unsupported
}
for malformed in ["declare namespace N {", "declare namespace N { const x: T y: U }", "export import A = B.;", "export = ;"] {
  let rejected = declaration_file("declare namespace Valid {} " + malformed)
  assert rejected.statements.is_empty() and ! rejected.diagnostics.is_empty()
}
assert declaration_file("declare namespace N { print(x) }").withheld[0].code == "TS1036"
let required = declaration_file("import A = require('b');\nexport = A;")
assert required.diagnostics.is_empty() and required.withheld.is_empty()
let cts_export = parser.parse(model.Source(id: model.FileId(9), name: "other.d.cts", text: "declare function foo(): void;\nexport = foo;"))
assert cts_export.diagnostics.is_empty() and cts_export.withheld.is_empty() and cts_export.statements.len() == 2
assert cts_export.statements[1].kind == .ExportEquals
let cts_import = parser.parse(model.Source(id: model.FileId(9), name: "commonjs.d.cts", text: "import foo = require(\"./other.cjs\");\nexport = foo;"))
assert cts_import.diagnostics.is_empty() and cts_import.withheld.is_empty() and cts_import.statements.len() == 2
assert cts_import.statements[0].kind is .TypeOnly(_) and cts_import.statements[1].kind == .ExportEquals
let cts_source = parser.parse(model.Source(id: model.FileId(9), name: "other.cts", text: "export = foo;"))
assert cts_source.diagnostics.is_empty() and cts_source.checks.is_empty() and cts_source.statements.len() == 1
assert cts_source.statements[0].kind == .ExportEquals and cts_source.statements[0].name == "foo"
let cts_require = parser.parse(model.Source(id: model.FileId(9), name: "require.cts", text: "import x = require(\"./m\");\nx;"), checking: true)
assert cts_require.diagnostics.is_empty() and cts_require.statements.len() == 2
assert cts_require.checks.len() == 1 and cts_require.checks[0].code == "TS1202" and cts_require.checks[0].span.start == 0
let ambient_default_class = declaration_file("export default class X { private x: number; }")
assert ambient_default_class.diagnostics.is_empty() and ambient_default_class.withheld.is_empty() and ambient_default_class.statements.len() == 1
assert ambient_default_class.statements[0].kind is .ExportDefault(_)
let ambient_default_function = declaration_file("export default function styled(tag: string): (o: object) => any;")
assert ambient_default_function.diagnostics.is_empty() and ambient_default_function.withheld.is_empty() and ambient_default_function.statements.len() == 1
assert ambient_default_function.statements[0].kind is .DefaultFunction(_)
let ambient_default_value = declaration_file("export default 2 + 2;")
assert ambient_default_value.diagnostics.is_empty() and ambient_default_value.statements.len() == 1
assert ambient_default_value.statements[0].kind is .ExportDefault(_)

let mapped = declaration_file("type PickKeys<A, B> = { [K in keyof A | keyof B]: K extends keyof B ? B[K] : K extends keyof A ? A[K] : never }")
assert mapped.diagnostics.is_empty() and mapped.statements[0].name == "PickKeys"
let left = model.NamedType(["A"], [])
let right = model.NamedType(["B"], [])
let key = model.NamedType(["K"], [])
if let .TypeAlias(alias) = mapped.statements[0].kind {
  assert !alias.exported and [parameter.name for parameter in alias.type_parameters] == ["A", "B"]
  let other = model.ConditionalType(key, .KeyOf(left), .IndexedAccess(left, key), .NamedType(["never"], []))
  assert alias.target == .MappedType(model.Mapping(name: "K", keys: .UnionType([.KeyOf(left), .KeyOf(right)]), target: .ConditionalType(key, .KeyOf(right), .IndexedAccess(right, key), other)))
} else { exit 1 }
assert printer.emit(mapped, false) is Err(.Unsupported)
let makers = parse(alias_source + "\nexport const count = 1;")
assert makers.diagnostics.is_empty() and makers.statements.len() == 2
assert makers.statements[0].name == "Makers" and makers.statements[0].span == model.Span(start: 0, end: alias_source.byte_len())
if let .TypeAlias(alias) = makers.statements[0].kind {
  assert alias.exported and alias.type_parameters == [model.TypeParameter(name: "T", constraint: null, fallback: null, modifiers: [])]
  let item = model.NamedType(["T"], [])
  let result = model.NamedType(["any"], [])
  let factory_type = model.ConstructorType([], [model.Parameter("args", .RestParameter, .ArrayType(result))], result, false)
  let choice = model.ConditionalType(.IndexedAccess(item, key), factory_type, key, .NamedType(["never"], []))
  assert alias.target == .IndexedAccess(.MappedType(model.Mapping(name: "K", keys: .KeyOf(item), target: choice)), .KeyOf(item))
} else { exit 1 }
assert printer.emit(makers, false)? == printer.Output(code: "export const count = 1;", mappings: "AACA")
assert printer.emit(parse(alias_source), false)? == printer.Output(code: "export {};", mappings: "AAAyG")
assert printer.emit(parse(alias_source + "\nexport {};"), false)? == printer.Output(code: "export {};", mappings: "AACU")
let generic_constructor = parse("type Maker = new <A>(input: A) => Box<A>")
if let .TypeAlias(alias) = generic_constructor.statements[0].kind {
  let parameter = model.TypeParameter(name: "A", constraint: null, fallback: null, modifiers: [])
  assert alias.target == .ConstructorType([parameter], [model.Parameter("input", .RequiredParameter, left)], .NamedType(["Box"], [left]), false)
} else { exit 1 }
var nested_constructor = "R"
for _ in range(55) { nested_constructor = "new () => " + nested_constructor }
for bad in ["new () R", "new () = > R", "new (x: ) => R", "T extends new () => R ? A", "new () =>", nested_constructor] {
  let rejected = parse("export const ok = 1; type Invalid = " + bad)
  assert rejected.statements.is_empty() and !rejected.diagnostics.is_empty() and printer.emit(rejected, false) is Err(.ParseErrors)
}
let generic_class = declaration_file("""
export type Step<S, K extends string, V> = Box<Add<S, { [P in K]: V }>>
export declare class Box<S = {}> {
  add<K extends string, V>(key: K, value: V): Step<S, K, V>
  use(plugin: A | Promise<B>): this
}
""")
assert generic_class.diagnostics.is_empty() and generic_class.statements.len() == 2
let bounded = model.TypeParameter(name: "K", constraint: .NamedType(["string"], []), fallback: null, modifiers: [])
if let .TypeAlias(step) = generic_class.statements[0].kind {
  assert step.exported and step.type_parameters[1] == bounded
  let added = model.MappedType(model.Mapping(name: "P", keys: key, target: .NamedType(["V"], [])))
  assert step.target == .NamedType(["Box"], [.NamedType(["Add"], [.NamedType(["S"], []), added])])
} else { exit 1 }
if let .AmbientClass(box) = generic_class.statements[1].kind {
  assert box.type_parameters == [model.TypeParameter(name: "S", constraint: null, fallback: .ObjectType([]), modifiers: [])]
  if let .Method(add) = box.members[0].kind {
    assert add.type_parameters[0] == bounded
  } else { exit 1 }
  if let .Method(method) = box.members[1].kind {
    assert method.result == .ThisType and method.parameters[0].target == .UnionType([left, .NamedType(["Promise"], [right])])
  } else { exit 1 }
} else { exit 1 }
let tuples = declaration_file("type T = readonly [first: A, next?: B, ...rest: K[]]; type U = [A, B?, ...K[],]; type V = [];")
assert tuples.diagnostics.is_empty()
if let .TypeAlias(alias) = tuples.statements[0].kind {
  assert alias.target == .ReadonlyType(.TupleType([
    model.TupleElement("first", .FixedElement, left),
    model.TupleElement("next", .OptionalElement, right),
    model.TupleElement("rest", .RestElement, .ArrayType(key)),
  ]))
} else { exit 1 }
if let .TypeAlias(alias) = tuples.statements[1].kind {
  assert alias.target == .TupleType([
    model.TupleElement(null, .FixedElement, left),
    model.TupleElement(null, .OptionalElement, right),
    model.TupleElement(null, .RestElement, .ArrayType(key)),
  ])
} else { exit 1 }
if let .TypeAlias(alias) = tuples.statements[2].kind {
  assert alias.target == .TupleType([])
} else { exit 1 }
for malformed in ["[A,,B]", "[...x?: A]", "[. . .B]", "[A", "[foo:]", "[...A?]"] {
  assert reported(f"type X = {malformed}")
}
let tuple_markers = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "type Opt = [element: string?];\nexport {};\n"), checking: true)
assert tuple_markers.diagnostics.is_empty() and tuple_markers.checks.len() == 1
assert tuple_markers.checks[0].code == "TS5086" and tuple_markers.checks[0].span == model.Span(start: 21, end: 28)
let tuple_rest_optional = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "type Rest = [...string?];\nexport {};\n"), checking: true)
assert tuple_rest_optional.diagnostics.is_empty() and tuple_rest_optional.checks.len() == 1
assert tuple_rest_optional.checks[0].code == "TS17019" and tuple_rest_optional.checks[0].span == model.Span(start: 16, end: 23)
assert parse("type Named = [first: string, rest: ...string[]];\nexport {};\n").diagnostics.is_empty()
let combination = declaration_file("type X = | A & B | K & keyof A; type Y = & B")
assert combination.diagnostics.is_empty()
if let .TypeAlias(alias) = combination.statements[0].kind {
  assert alias.target == .UnionType([.IntersectionType([left, right]), .IntersectionType([key, .KeyOf(left)])])
} else { exit 1 }
if let .TypeAlias(alias) = combination.statements[1].kind {
  assert alias.target == .IntersectionType([right])
} else { exit 1 }
for malformed in ["A &", "&", "A && B", "A || B", "A & | B"] {
  assert reported(f"type X = {malformed}")
}
let precedence = declaration_file("type X = keyof A[K] | B extends keyof.C ? A : B")
if let .TypeAlias(alias) = precedence.statements[0].kind {
  assert alias.target == .ConditionalType(.UnionType([.KeyOf(.IndexedAccess(left, key)), right]), .NamedType(["keyof", "C"], []), left, right)
} else { exit 1 }
var deep = "A"
for _ in range(60) { deep = f"Box<{deep}>" }
for invalid in ["A |", "{ [K in ]: T }", "{ [K in A]: }", "A[K", "A extends B ? C", "A extends B extends C ? D : E", "keyof", deep] {
  let failed = declaration_file(f"type Ok = A; type Invalid = {invalid}")
  assert failed.statements.is_empty() and (failed.diagnostics[0].category == .Unsupported or failed.diagnostics[0].code in ["TS1110", "TS1005"]), invalid
}
var conditional_chain = "never"
for _ in range(100) { conditional_chain = "T extends 0 ? '0' : " + conditional_chain }
let deep_conditional = declaration_file(f"type Chain<T> = {conditional_chain}")
assert deep_conditional.diagnostics.is_empty() and deep_conditional.statements.len() == 1
if let .TypeAlias(alias) = deep_conditional.statements[0].kind {
  var branches = 0
  var current = alias.target
  while true {
    if let .ConditionalType(_, _, _, alternate) = current {
      branches += 1
      current = alternate
    } else {
      break
    }
  }
  assert branches == 100 and current == .NamedType(["never"], [])
} else { exit 1 }
let deep_conditional_module = parse(f"type Chain<T> = {conditional_chain};\nexport {{}};\n")
assert deep_conditional_module.diagnostics.is_empty()
if let Ok(output) = printer.emit(deep_conditional_module, false) { assert output.code == "export {};" } else { assert false }
let function_alternate = declaration_file("type F<T> = T extends 1 ? 2 : (x: T) => T")
assert function_alternate.diagnostics.is_empty()
let constructor_alternate = declaration_file("type C<T> = T extends 1 ? 2 : new () => T")
assert constructor_alternate.diagnostics.is_empty()
for invalid in ["type X<K extends> = K", "type X<K => = K"] {
  assert reported(invalid)
}
let declaration_type_line_break = declaration_file("type\nX = A")
assert declaration_type_line_break.diagnostics.is_empty() and declaration_type_line_break.statements.len() == 2
let variance_file = declaration_file("""
export interface B<out T> { f: (x: T) => void }
export interface D<T> extends B<T> { d: number }
interface Consumer<in T> { take: (x?: T) => T | undefined }
interface Both<in out T> { project: () => (x: T) => T }
""")
assert variance_file.diagnostics.is_empty() and variance_file.statements.len() == 4
let type_t = model.NamedType(["T"], [])
if let .GenericInterface(base) = variance_file.statements[0].kind {
  assert base.exported and base.variance == .Out and base.base == null
  assert variance_file.statements[0].annotation == "T"
  assert base.properties == [model.TypedProperty("f", false, .FunctionType([], [model.Parameter("x", .RequiredParameter, type_t)], .NamedType(["void"], [])))]
} else { exit 1 }
if let .GenericInterface(derived_type) = variance_file.statements[1].kind {
  assert derived_type.variance == .Unspecified and derived_type.base == model.TypeRef(name: "B", argument: "T")
  assert derived_type.properties == [model.RequiredProperty(model.Property("d", model.TypeRef(name: "number", argument: "")))]
} else { exit 1 }
if let .GenericInterface(consumer) = variance_file.statements[2].kind {
  assert consumer.variance == .In and !consumer.exported
  assert consumer.properties[0] == .TypedProperty("take", false, .FunctionType([], [model.Parameter("x", .OptionalParameter, type_t)], .UnionType([type_t, .NamedType(["undefined"], [])])))
} else { exit 1 }
if let .GenericInterface(both) = variance_file.statements[3].kind {
  assert both.variance == .InOut
  assert both.properties[0] == .TypedProperty("project", false, .FunctionType([], [], .FunctionType([], [model.Parameter("x", .RequiredParameter, type_t)], type_t)))
} else { exit 1 }
assert printer.emit(variance_file, false) is Err(.Unsupported)
var variance_project = project
variance_project["main.ts"] = ""
variance_project["ambient.d.ts"] = "interface B<out T> { f: (x: T) => void }"
let variance_check = program.compile(variance_project, .CheckedEmit)
assert variance_check.artifacts.is_empty() and variance_check.diagnostics[0].category == .Unsupported
assert declaration_file("interface Box<out> { value: out }").statements[0].kind is .Generic(_)
var nested_arrow = "T"
for _ in range(60) { nested_arrow = "() => " + nested_arrow }
for bad_function in ["(x:) => T", "(x: T) = > T", "(x: T) =>", "(x: T): T", nested_arrow] {
  let invalid_function = declaration_file("interface Valid { x: T } interface Bad<out T> { f: " + bad_function + " }")
  assert invalid_function.statements.is_empty() and (invalid_function.diagnostics[0].category == .Unsupported or invalid_function.diagnostics[0].code in ["TS1110", "TS1005"]), bad_function
}
assert reported("interface Bad<out T> extends {}")
assert reported("interface Bad<out in T> { f: T }")
let objects = declaration_file("""
export declare const nested: Box<{ outer: Box<{ value: null }> }, string>
declare let plain: Box<A> | B
type Unwrap<T> = T extends { value: infer U } ? U : never
export interface API {
  read(input: { path: string }): this
  mod?: typeof import('./other')
  [Symbol.iterator](): Iterator<number>
}
""")
assert objects.diagnostics.is_empty() and objects.statements.len() == 4
let inner = model.NamedType(["Box"], [.ObjectType([.LiteralProperty("value", false, .NullLiteral)])])
let outer = model.ObjectType([.TypedProperty("outer", false, inner)])
assert objects.statements[0].kind == .AmbientTyped(.Const, true, .NamedType(["Box"], [outer, .NamedType(["string"], [])]))
assert objects.statements[1].kind == .Ambient(model.Variable(.Let, false, [model.TypeRef(name: "Box", argument: "A"), model.TypeRef(name: "B", argument: "")]))
if let .TypeAlias(unwrapped) = objects.statements[2].kind {
  let infer = model.ObjectType([.TypedProperty("value", false, .InferType("U", null))])
  assert unwrapped.target == .ConditionalType(.NamedType(["T"], []), infer, .NamedType(["U"], []), .NamedType(["never"], []))
} else { exit 1 }
let conditional_infer = declaration_file("type Inner<T> = T extends (infer U extends number ? 1 : 0) ? 1 : 0")
assert conditional_infer.diagnostics.is_empty()
if let .TypeAlias(alias) = conditional_infer.statements[0].kind {
  let branch = model.ConditionalType(.InferType("U", null), .NamedType(["number"], []), .LiteralTypeNode(.NumberLiteral("1")), .LiteralTypeNode(.NumberLiteral("0")))
  assert alias.target == .ConditionalType(.NamedType(["T"], []), .ParenthesizedType(branch), .LiteralTypeNode(.NumberLiteral("1")), .LiteralTypeNode(.NumberLiteral("0")))
} else { exit 1 }
if let .AmbientInterface(api) = objects.statements[3].kind {
  let input_type = model.ObjectType([.RequiredProperty(model.Property("path", string_ref))])
  let read = model.Signature(exported: false, type_parameters: [], parameters: [model.Parameter("input", .RequiredParameter, input_type)], result: .ThisType)
  let iterator = model.Signature(exported: false, type_parameters: [], parameters: [], result: .NamedType(["Iterator"], [.NamedType(["number"], [])]))
  assert api.members == [
    model.MethodSignature("read", read),
    model.TypedProperty("mod", true, .TypeOfImport("'./other'", [], [])),
    model.ComputedMethod(["Symbol", "iterator"], false, iterator),
  ]
} else { exit 1 }
assert printer.emit(objects, false) is Err(.Unsupported)
let computed = declaration_file("type Iterable = { [Symbol.iterator](): this }")
assert computed.diagnostics.is_empty() and computed.statements.len() == 1
var nested_method = "string"
for _ in range(55) { nested_method = "{ get(): " + nested_method + " }" }
for bad in ["{ x: infer }", "{ f(x: ): void }", "{ [Symbol.](): A }", "Box<{ x: A y: B }>", nested_method] {
  let rejected = declaration_file(f"declare const ok: string; declare const bad: {bad};")
  assert rejected.statements.is_empty() and !rejected.diagnostics.is_empty(), bad
}
let import_other = declaration_file("declare const ok: string; declare const bad: { mod: typeof import(other) };")
assert import_other.diagnostics.is_empty() and import_other.withheld[0].code == "TS1141"
let callable = declaration_file("""
interface Factory {
  <A extends any[], R>(spy: Impl<A, R>): State<A, R>
  new (...args: A): R extends void ? any : R
  (this: Context, ...args: A): R
  (values: A[K][]): A[][K]
}
""")
assert callable.diagnostics.is_empty() and callable.statements.len() == 1
if let .AmbientInterface(factory) = callable.statements[0].kind {
  let a = model.NamedType(["A"], [])
  let r = model.NamedType(["R"], [])
  let any_type = model.NamedType(["any"], [])
  let rest = model.Parameter("args", .RestParameter, a)
  assert factory.members.len() == 4
  if let .CallSignature(overload) = factory.members[0] {
    assert overload.type_parameters == [
      model.TypeParameter(name: "A", constraint: .ArrayType(any_type), fallback: null, modifiers: []),
      model.TypeParameter(name: "R", constraint: null, fallback: null, modifiers: []),
    ]
    assert overload.parameters == [model.Parameter("spy", .RequiredParameter, .NamedType(["Impl"], [a, r]))]
    assert overload.result == .NamedType(["State"], [a, r])
  } else { exit 1 }
  if let .ConstructSignature(construct) = factory.members[1] {
    assert construct.parameters == [rest]
    assert construct.result == .ConditionalType(r, .NamedType(["void"], []), any_type, r)
  } else { exit 1 }
  if let .CallSignature(receiver) = factory.members[2] {
    assert receiver.parameters == [model.Parameter("this", .ThisParameter, .NamedType(["Context"], [])), rest]
    assert receiver.result == r
  } else { exit 1 }
  if let .CallSignature(indexed) = factory.members[3] {
    assert indexed.parameters[0].target == .ArrayType(.IndexedAccess(a, key))
    assert indexed.result == .IndexedAccess(.ArrayType(a), key)
  } else { exit 1 }
} else { exit 1 }
assert printer.emit(callable, false) is Err(.Unsupported)
var repeated = "T"
for _ in range(55) { repeated += "[]" }
for bad in ["new (x: A) R", "(. ..args: A): R", "(this?: A): R", "(): " + repeated] {
  let rejected = declaration_file("interface Invalid { " + bad + " }")
  assert rejected.statements.is_empty() and !rejected.diagnostics.is_empty(), bad
}
let later_this_signature = declaration_file("interface Invalid { (x: T, this: A): R }")
assert later_this_signature.withheld[0].code == "TS2680" and later_this_signature.statements.len() == 1
assert declaration_file("interface I { (...x: A[], y: B): R }").withheld[0].code == "TS1014"
assert declaration_file("interface I { (...x: A[],): R }").withheld[0].code == "TS1013"
for input_form in ["this: number", "...values: number", "value?: number"] {
  var unsupported_signature = project
  unsupported_signature["main.ts"] = "print(1);"
  unsupported_signature["ambient.d.ts"] = f"declare function print({input_form}): void;"
  let rejected = program.compile(unsupported_signature, .CheckedEmit)
  assert rejected.artifacts.is_empty() and rejected.diagnostics[0].category == .Unsupported
}
let action_calls = parse("export function f<T>(x: T): T { const y = f(x, x); return y }")
assert printer.emit(action_calls, false)?.code == "export function f(x) { const y = f(x, x); return y; }"
let object_call = parse("export function f(x: any) { a.b(x, {x: x}) }")
assert printer.emit(object_call, false)?.code == "export function f(x) { a.b(x, { x: x }); }"
let calls = parse("""
import { lookup, make, token, fallback, Config } from './support'
export function run(c: Config): boolean;
export function run(c: Config) {
  return lookup(c[token]).check(make(c.data), fallback(c))
}
""")
assert calls.diagnostics.is_empty()
assert printer.emit(calls, false)?.code == """import { lookup, make, token, fallback } from './support.js';
export function run(c) { return lookup(c[token]).check(make(c.data), fallback(c)); }"""
let generic_calls = parse("""
export function use<T, K extends keyof T>(obj: T, key: K): T {
  assert(!isType('undefined', obj), 'missing')
  assert(isType('object', obj) || isType('function', obj), 'invalid')
  return obj
}
""")
assert printer.emit(generic_calls, false)?.code == "export function use(obj, key) { assert(!isType('undefined', obj), 'missing'); assert(isType('object', obj) || isType('function', obj), 'invalid'); return obj; }"
let internal = p"tests/external/tinyspy/src/internal.ts".read_text()?
let state_prefix = parse(internal.split("type ReturnError")[0])
assert state_prefix.diagnostics.is_empty()
let state_output = printer.emit(state_prefix, false)?
assert state_output.code == """import { define } from './utils.js';
import { S } from './constants.js';
export let spies = new Set();
let reset = (state) => { state.called = false; state.callCount = 0; state.calls = []; state.results = []; state.resolves = []; state.next = []; };
let defineState = (spy) => { define(spy, S, { value: { reset: () => reset(spy[S]) } }); return spy[S]; };
export let getInternalState = (spy) => { return (spy[S] || defineState(spy)); };"""
assert state_output.mappings == "AAAA;AACA;AAOA;AAEA;AAQA;AAIA"
let define_state = parse("let defineState =" + internal.split("let defineState =")[1].split("export let getInternalState")[0])
assert printer.emit(define_state, false)?.code == "\"use strict\";\nlet defineState = (spy) => { define(spy, S, { value: { reset: () => reset(spy[S]) } }); return spy[S]; };"
for invalid_call in ["f(,x)", "f(x,,y)", "f(x", "f(x)[key", "f(x)[]", "f(1).", "f({x:})", "f({x: () = > g(x)})"] {
  let bad = parse("export function f(x: any) { return " + invalid_call + " }")
  assert bad.statements.is_empty() and !bad.diagnostics.is_empty(), invalid_call
}
for source_text in [
  "export function f(x: any) { {key: x}.run(x) }",
  "export function f<T>(x: T): T { {key: x}.run(x); return x }",
] {
  let bad = parse(source_text)
  assert bad.statements.is_empty() and !bad.diagnostics.is_empty()
}
var deep_call = "x"
var long_chain = "x"
var deep_object = "x"
for _ in range(60) {
  deep_call = "f(" + deep_call + ")"
  long_chain += ".f(x)"
  deep_object = "{p:" + deep_object + "}"
}
for invalid_depth in [deep_call, long_chain, deep_object] {
  let bad = parse("export function f(x: any) { return " + invalid_depth + " }")
  assert bad.statements.is_empty() and bad.diagnostics[0].category == .Unsupported
}
let mitt = p"tests/external/mitt/src/index.ts".read_text()?
# Exercise the frozen declarations, type alias, and initializer with a single-field return.
let default_function = parse(mitt.split("return {")[0] + "return { all }; }")
assert default_function.diagnostics.is_empty() and default_function.statements.len() == 8
let factory = default_function.statements[7]
assert factory.name == "mitt"
if let .Implementation(fn) = factory.kind {
  assert fn.default_export and fn.type_parameters.len() == 1
  assert fn.type_parameters[0].name == "Events" and fn.type_parameters[0].constraint != null
  let events = model.NamedType(["Events"], [])
  assert fn.parameters == [model.Parameter("all", .OptionalParameter, .NamedType(["EventHandlerMap"], [events]))]
  assert fn.result == .NamedType(["Emitter"], [events])
  assert fn.body.statements.len() == 3
  if let .LocalType(name, alias) = fn.body.statements[0] {
    assert name == "GenericEventHandler" and !alias.exported
    let event = model.IndexedAccess(events, .KeyOf(events))
    assert alias.target == .UnionType([.NamedType(["Handler"], [event]), .NamedType(["WildcardHandler"], [events])])
  } else { exit 1 }
  assert fn.body.statements[1] == .Reassign("all", .Binary(.ReadName("all"), .LogicalOr, .Construct(.ReadName("Map"), [])))
  assert fn.body.statements[2] == .ReturnValue(.ObjectLiteral([model.ObjectElement("all", null)], model.flat))
} else { exit 1 }
let default_js = printer.emit(default_function, false)?
assert default_js.code == "export default function mitt(all) { all = all || new Map(); return { all }; }"
let object_module = parse("""
import { key, source, empty, skipped } from './lib'
export default function pair() {
  return { key, empty: {}, nested: { first: source, second: () => key, }, }
}
""")
let object_code = printer.emit(object_module, false)?.code
assert "import { key, source }" in object_code
assert "import { empty }" not in object_code and "skipped" not in object_code
assert "return { key, empty: {}, nested: { first: source, second: () => key, }, };" in object_code
for bad_object in ["{,}", "{a,,b}", "{x:}", "{x y}", "{__proto__: a, __proto__: b}", "{x: () => { y z }}"] {
  let invalid = parse("export default function f() { return " + bad_object + " }")
  assert !invalid.diagnostics.is_empty() and invalid.statements.is_empty()
}
assert printer.emit(default_function, true) is Err(.Unsupported)
let alias_imports = parse("""
import { Type, Fallback, unused } from './values'
export default function choose<T extends Type>(value?: T) {
  type Local<U> = U | Type
  if (!value) { value = Fallback() as Local<T> }
  return value
}
""")
assert printer.emit(alias_imports, false)?.code == """import { Fallback } from './values.js';
export default function choose(value) { if (!value) { value = Fallback(); } return value; }"""
let rest = parse("export default function values<T>(this: void, ...items: T[]): T[] { return items }")
assert printer.emit(rest, false)?.code == "export default function values(...items) { return items; }"
let default_project: Map[Str] = {
  "main.ts": default_source,
  "tsconfig.json": p"tests/project/tsconfig.json".read_text()?,
  "ambient.d.ts": "",
}
assert program.compile(default_project, .Emit).artifacts[0].output.code == "export default function collect(all) { all = all || new Map(); return { all }; }"
for operation in [program.Check, program.CheckedEmit, program.Bundle, program.CheckedBundle] {
  let rejected = program.compile(default_project, operation, [], parser_lib)
  assert rejected.artifacts.is_empty() and rejected.bundle == "" and rejected.diagnostics[0].category == .Unsupported
}
assert reported(default_source)
for other in ["export { x as default } from './lib';", "export * as default from './lib';", "export { default } from './lib';"] {
  for conflict in [other + default_source, default_source + other] {
    let duplicate = parse(conflict)
    assert duplicate.statements.is_empty() and !duplicate.diagnostics.is_empty(), conflict
  }
}
let type_only_default = parse("export type { X as default } from './lib';" + default_source)
assert printer.emit(type_only_default, false)?.code == "export default function collect(all) { all = all || new Map(); return { all }; }"
let contextual_type = parse("""
export default function tweak(type: any) {
  type Alias = string
  type = type || fallback()
  return type
}
""")
assert printer.emit(contextual_type, false)?.code == "export default function tweak(type) { type = type || fallback(); return type; }"
let newline_type = parse("export default function f() { type\nAlias = T }")
assert printer.emit(newline_type, false)?.code == "export default function f() { type; Alias = T; }"
let continuation = parse("export default function f(x: any) { x = get\n(x); return x }")
assert printer.emit(continuation, false)?.code == "export default function f(x) { x = get(x); return x; }"
assert printer.emit(parse("export function f(x: any): any; export default function f(x: any) { return x }"), false) is Err(.Unsupported)
let default_overloads = parse("export default function f(x: number): number; export default function f(x: any) { return x }")
assert default_overloads.diagnostics.is_empty() and default_overloads.checks.is_empty()
assert printer.emit(default_overloads, false)?.code == "export default function f(x) { return x; }"
let default_overloads_implicit = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "export default function f();\nexport default function f(x: string);\nexport default function f(...args: any[]) {\n}\n"), checking: true)
assert default_overloads_implicit.diagnostics.is_empty() and default_overloads_implicit.checks.len() == 1
assert default_overloads_implicit.checks[0].code == "TS7010" and default_overloads_implicit.checks[0].span.start == 24 and default_overloads_implicit.checks[0].span.end == 25
assert printer.emit(default_overloads_implicit, false)?.code == "export default function f(...args) { }"
let orphan_default = parse("export default function f(x: number): number;\nexport {};\n")
assert orphan_default.statements.is_empty() and orphan_default.diagnostics.len() == 1
assert orphan_default.diagnostics[0].code == "TS2391" and orphan_default.diagnostics[0].span.start == 24
for invalid in [
  "function f<T>(x: T): T;",
  "function f<T extends>(x: T) {}", "function f() {} export default function g() {}",
  "function f() { type X = }", "function f() { type T = X return x }",
  "function f() { type X = A | ; }", "function f() { x = }", "function f() { x = y = }",
  "function f() { eval = x }", "function f() { arguments = x }", "function f() { x = = y }",
  "function f() { x = y return x }",
  "function f<T>(eval: T) {}", "function f<T>(arguments: T) {}",
] {
  let bad = parse("type Earlier = A; export default " + invalid)
  assert bad.statements.is_empty() and !bad.diagnostics.is_empty(), invalid
}
let utilities = parse(p"tests/external/tinyspy/src/utils.ts".read_text()?)
assert utilities.diagnostics.is_empty() and utilities.statements.len() == 9
if let .Implementation(fn) = utilities.statements[0].kind {
  assert !fn.default_export and fn.parameters.len() == 2 and fn.result == model.Assertion("condition", null)
  assert fn.body.statements == [model.Conditional(.Negate(.ReadName("condition")), model.Suite(statements: [.ThrowValue(.Construct(.ReadName("Error"), [model.ReadName("message")]))], bare: false, multiline: true))]
} else { exit 1 }
if let .Overload(signature) = utilities.statements[2].kind {
  assert signature.parameters[0].target == .LiteralTypeNode(.StringLiteral("'function'"))
  assert signature.result == .TypePredicate("value", .FunctionType([], [], .NamedType(["void"], [])))
} else { exit 1 }
let utility_js = printer.emit(utilities, false)?
assert utility_js.code == """export function assert(condition, message) { if (!condition) { throw new Error(message); } }
export function isType(type, value) { return typeof value === type; }
export function isPromise(value) { return value instanceof Promise; }
export function define(obj, key, descriptor) { Object.defineProperty(obj, key, descriptor); }
export function defineValue(obj, key, value) { Object.defineProperty(obj, key, { value }); }"""
assert utility_js.mappings == "AAAA;AAUA;AAIA;AAIA;AAQA"
assert printer.emit(utilities, true) is Err(.Unsupported)
let guard_function = parse("export function requireName(x: unknown): asserts x is string { if (!x) { throw new TypeError() } }")
assert guard_function.diagnostics.is_empty()
if let .Implementation(fn) = guard_function.statements[0].kind {
  assert fn.result == model.Assertion("x", .NamedType(["string"], []))
} else { exit 1 }
for source_text in [
  "export function f(x: any): x is ;", "export function f(x: any): asserts x is {} { throw\nnew Error() }",
  "export function f(x: any) { return x = = = x }", "export function f(x: any) { if (!x) }",
  "export function f(x: any) { a.b(x, {x: }) }",
] {
  let failure = parse(source_text)
  assert failure.statements.is_empty() and !failure.diagnostics.is_empty(), source_text
}
type OverloadDiagnostic = {source: Str, code: Str, start: Int}
for row in [
  OverloadDiagnostic(source: "export function f(x: any): boolean;", code: "TS2391", start: 16),
  OverloadDiagnostic(source: "export function f(x: any): boolean; export function g(x: any) { return x }", code: "TS2389", start: 52),
] {
  let outcome = parse(row.source)
  assert outcome.statements.is_empty() and outcome.diagnostics.len() == 1, row.source
  assert outcome.diagnostics[0].code == row.code and outcome.diagnostics[0].span.start == row.start, row.source
  assert printer.emit(outcome, false) is Err(_), row.source
}
let mixed_overload_modifiers = parse("declare function bar(): void;\nexport function bar(s: string): void;\nfunction bar(s?: string) { }\nexport {};\n")
assert mixed_overload_modifiers.diagnostics.is_empty() and mixed_overload_modifiers.checks.is_empty()
assert printer.emit(mixed_overload_modifiers, false)?.code == "function bar(s) { }\nexport {};"
let scoped_implementation = parse("""
import { Kind, token, ErrorCtor, api, Shape, value } from './helpers'
export function send(value: Shape): asserts value {
  if (!value) { throw new ErrorCtor(token) }
  api.use(value, { token })
}
export function test(obj: Shape) { return obj instanceof Kind }
""")
let scoped_js = printer.emit(scoped_implementation, false)?
assert scoped_js.code == """import { Kind, token, ErrorCtor, api } from './helpers.js';
export function send(value) { if (!value) { throw new ErrorCtor(token); } api.use(value, { token }); }
export function test(obj) { return obj instanceof Kind; }"""
var utility_project = project
utility_project["main.ts"] = utilities.source.text
let emitted_utilities = program.compile(utility_project, .Emit)
assert emitted_utilities.diagnostics.is_empty() and emitted_utilities.artifacts[0].output == utility_js
for operation in [program.Check, program.CheckedEmit, program.Bundle, program.CheckedBundle] {
  let rejected = program.compile(utility_project, operation, [], parser_lib)
  assert rejected.artifacts.is_empty() and rejected.bundle == "" and rejected.diagnostics[0].category == .Unsupported
}
let spy_source = p"tests/external/tinyspy/src/spy.ts".read_text()?
let spy_file = parse(spy_source)
assert spy_file.diagnostics.is_empty() and spy_file.statements.len() == 5
if let .ExportFunction(signature, body) = spy_file.statements[4].kind {
  assert signature.exported and signature.type_parameters.len() == 2
  assert signature.parameters[0].kind == .OptionalParameter
  if let .UnionType(alternatives) = signature.parameters[0].target {
    assert alternatives.len() == 2 and alternatives[0] is .ParenthesizedType(_)
    if let .ObjectType(signatures_in_union) = alternatives[1] {
      assert signatures_in_union[0] is .ConstructSignature(_)
    } else { exit 1 }
  } else { exit 1 }
  assert body.actions.len() == 2 and body.actions[0].binding == "spy" and body.actions[1].binding == null
  assert body.returned == "spy" and body.assertion == model.NamedType(["any"], [])
} else { exit 1 }
let spy_output = printer.emit(spy_file, false)?
assert spy_output.code == "import { createInternalSpy, populateSpy } from './internal.js';\nexport function spy(cb) { const spy = createInternalSpy(cb); populateSpy(spy); return spy; }"
assert spy_output.mappings == "AAAA;AAOA"
assert printer.emit(spy_file, true) is Err(.Unsupported)
var spy_project = project
spy_project["main.ts"] = spy_source
let spy_emit = program.compile(spy_project, .Emit)
assert spy_emit.diagnostics.is_empty() and spy_emit.artifacts[0].output == spy_output
let scoped = parse("""
import './startup'
import { fromArg, run as invoke, answer, input, result, Other } from './lib'
export function apply<T>(input: T): Other {
  const result = invoke(input)
  invoke(fromArg)
  return answer as Other
}
""")
assert printer.emit(scoped, false)?.code == "import './startup';\nimport { fromArg, run as invoke, answer } from './lib.js';\nexport function apply(input) { const result = invoke(input); invoke(fromArg); return answer; }"
let mixed_module = parse(spy_source + "\nexport const version = 1;")
assert mixed_module.diagnostics.is_empty() and printer.emit(mixed_module, false)?.code == spy_output.code + "\nexport const version = 1;"
spy_project["main.ts"] = mixed_module.source.text
let mixed_output = program.compile(spy_project, .Emit)
assert mixed_output.diagnostics.is_empty() and mixed_output.artifacts[0].output.code == spy_output.code + "\nexport const version = 1;"
let two_functions = parse("""
import { keep, consume, erase } from './helpers'
export function first<T>(keep: T): T { consume(keep); return keep; }
export function second<T>(x: T): T { const y = keep(x); return y; }
""")
let shared_code = printer.emit(two_functions, false)?.code
assert "import { keep, consume }" in shared_code and "erase" not in shared_code
for invalid_body in ["const y = f(x,, x); return y", "f(x); return x as"] {
  let invalid_fn = parse("export function f<T>(x: T): T { " + invalid_body + " }")
  assert invalid_fn.statements.is_empty() and !invalid_fn.diagnostics.is_empty()
}
for escaped_name in [
  "var \\u0061wait = 12;",
  "type typ\\u0065 = 12;",
  "var o = { \\u0063lass: 1, def\\u0061ult: 2 };",
  "import { \\u0064efault as x } from \"./m\";",
  "var o = {}; o.\\u0063lass;",
  "class C { \\u0063lass() {} }",
] {
  let accepted = parse(escaped_name)
  assert accepted.diagnostics.is_empty() and !accepted.statements.is_empty(), escaped_name
}
let escaped_keyword = parse("\\u0061wait 12;")
assert escaped_keyword.diagnostics.len() == 1 and escaped_keyword.diagnostics[0].code == "TS1260"
assert escaped_keyword.diagnostics[0].span == model.Span(start: 0, end: 10)
for reserved_word_expression in ["const f = x => typeof x;", "const f = x => class {};", "const f = x => import(\"./m\");", "const f = x => delete x.y;", "foo(x in y);", "x instanceof y;", "const f = x => this;", "const f = x => new X();"] {
  let accepted = parse(reserved_word_expression)
  assert accepted.diagnostics.is_empty(), reserved_word_expression
}
let arrow_missing_brace = parse("const f = x => var y;")
assert arrow_missing_brace.diagnostics.len() == 1 and arrow_missing_brace.diagnostics[0].code == "TS1005"
assert arrow_missing_brace.diagnostics[0].span == model.Span(start: 15, end: 18)
let argument_word = parse("foo(return);")
assert argument_word.diagnostics.len() == 1 and argument_word.diagnostics[0].code == "TS1135"
assert argument_word.diagnostics[0].span == model.Span(start: 4, end: 10)
let reserved_in = parse("in x;")
assert reserved_in.diagnostics.len() == 1 and reserved_in.diagnostics[0].code == "TS1109"
assert reserved_in.diagnostics[0].span == model.Span(start: 0, end: 2)
let escaped_in = parse("x\n\\u0069n;")
assert escaped_in.diagnostics.len() == 1 and escaped_in.diagnostics[0].code == "TS1109"
assert escaped_in.diagnostics[0].span == model.Span(start: 2, end: 9)
type MissingToken = {source: Str, start: Int, message: Str}
for row in [
  MissingToken(source: "if (a { }", start: 6, message: "')' expected."),
  MissingToken(source: "foo(a;", start: 5, message: "')' expected."),
  MissingToken(source: "var v = [a;", start: 10, message: "',' expected."),
  MissingToken(source: "function boo {}", start: 13, message: "'(' expected."),
  MissingToken(source: "function f(a {", start: 13, message: "',' expected."),
  MissingToken(source: "function identity<T>(arg: T: T {", start: 27, message: "',' expected."),
  MissingToken(source: "var { while } = o", start: 12, message: "':' expected."),
  MissingToken(source: "function a({while})", start: 17, message: "':' expected."),
  MissingToken(source: "var v = { a; }", start: 11, message: "',' expected."),
  MissingToken(source: "var v = { a b }", start: 12, message: "',' expected."),
  MissingToken(source: "var v = { a.b }", start: 11, message: "',' expected."),
  MissingToken(source: "var v = { a + }", start: 12, message: "',' expected."),
  MissingToken(source: "import * n from './x';", start: 9, message: "'as' expected."),
  MissingToken(source: "import { a b } from './x';", start: 11, message: "',' expected."),
  MissingToken(source: "export { a b };", start: 11, message: "',' expected."),
  MissingToken(source: "type T;\nexport {};\n", start: 6, message: "'=' expected."),
  MissingToken(source: "export type T;\nexport {};\n", start: 13, message: "'=' expected."),
  MissingToken(source: "function f(x: ()) {}\n", start: 16, message: "'=>' expected."),
  MissingToken(source: "export type X = typeof import.defer(\"./a\").Foo;\n", start: 29, message: "'(' expected."),
  MissingToken(source: "a = () => { } || a\nexport {};\n", start: 14, message: "';' expected."),
  MissingToken(source: "enum E {\n e = -(3\n}\nexport {};\n", start: 18, message: "')' expected."),
  MissingToken(source: "a = (() => { } || a)\nexport {};\n", start: 15, message: "')' expected."),
  MissingToken(source: "class Foo {\n  f1() {\n    if (a.b) {\n  }\n  f2() {\n  }\n  f3() {\n  }\n}\nexport {};\n", start: 47, message: "';' expected."),
  MissingToken(source: "foo(): Bar { }\nexport {};\n", start: 5, message: "';' expected."),
  MissingToken(source: "class C<T extends C<T>> {\n    foo<U extends C<C<T>>(x: U) {\n        return null;\n    }\n}\nexport {};\n", start: 51, message: "'>' expected."),
  MissingToken(source: "var v = { foo(x = 1), bar() {} };\nexport {};\n", start: 20, message: "'{' expected."),
  MissingToken(source: "class A\n\n{\n    constructor() {\n        this.foo: any;\n    }\n}\nexport {};\n", start: 47, message: "';' expected."),
  MissingToken(source: "x++ = 4;\nexport {};\n", start: 4, message: "';' expected."),
  MissingToken(source: "a++ ++;\nexport {};\n", start: 4, message: "';' expected."),
  MissingToken(source: "a--.toString();\nexport {};\n", start: 3, message: "';' expected."),
] {
  let failed = parse(row.source)
  assert failed.statements.is_empty() and failed.diagnostics.len() == 1, row.source
  assert failed.diagnostics[0].code == "TS1005" and failed.diagnostics[0].message == row.message, row.source
  assert failed.diagnostics[0].span == model.Span(start: row.start, end: row.start + 1), row.source
}
let unclosed_block = parse("if (true) {")
assert unclosed_block.statements.is_empty() and unclosed_block.diagnostics.len() == 1
assert unclosed_block.diagnostics[0].code == "TS1005" and unclosed_block.diagnostics[0].message == "'}' expected."
let newline_modifier = parse("function f(public\nv: number) {}\n")
assert newline_modifier.statements.is_empty() and newline_modifier.diagnostics.len() == 1
assert newline_modifier.diagnostics[0].code == "TS1005" and newline_modifier.diagnostics[0].message == "',' expected."
assert newline_modifier.diagnostics[0].span == model.Span(start: 18, end: 19)
let newline_declare = parse("function f(declare\nx) {}\n")
assert newline_declare.statements.is_empty() and newline_declare.diagnostics.len() == 1
assert newline_declare.diagnostics[0].code == "TS1005" and newline_declare.diagnostics[0].span == model.Span(start: 19, end: 20)
let missing_parameter_comma = parse("function f(a b) {}\n")
assert missing_parameter_comma.statements.is_empty() and missing_parameter_comma.diagnostics.len() == 1
assert missing_parameter_comma.diagnostics[0].code == "TS1005" and missing_parameter_comma.diagnostics[0].message == "',' expected."
assert missing_parameter_comma.diagnostics[0].span == model.Span(start: 13, end: 14)
let typed_ellipsis = parse("function f(s: T...): void {}\n")
assert typed_ellipsis.statements.is_empty() and typed_ellipsis.diagnostics.len() == 1
assert typed_ellipsis.diagnostics[0].code == "TS1005" and typed_ellipsis.diagnostics[0].message == "',' expected."
assert typed_ellipsis.diagnostics[0].span == model.Span(start: 15, end: 16)
let paren_as_not_arrow = parse("const f = (a as number) => 1;\n")
assert paren_as_not_arrow.statements.is_empty() and paren_as_not_arrow.diagnostics.len() == 1
assert paren_as_not_arrow.diagnostics[0].code == "TS1005" and paren_as_not_arrow.diagnostics[0].message == "';' expected."
assert paren_as_not_arrow.diagnostics[0].span == model.Span(start: 24, end: 25)
let missing_argument_comma = parse("f(a b);\nexport {};\n")
assert missing_argument_comma.diagnostics.len() == 1 and missing_argument_comma.diagnostics[0].code == "TS1005"
assert missing_argument_comma.diagnostics[0].message == "',' expected." and missing_argument_comma.diagnostics[0].span == model.Span(start: 4, end: 5)
let missing_array_comma = parse("const x = [a;];\nexport {};\n")
assert missing_array_comma.diagnostics.len() == 1 and missing_array_comma.diagnostics[0].code == "TS1005"
assert missing_array_comma.diagnostics[0].message == "',' expected." and missing_array_comma.diagnostics[0].span == model.Span(start: 12, end: 13)
let type_parameter_extends = parse("function f<extends T>() {}\nexport {};\n")
assert type_parameter_extends.statements.is_empty() and type_parameter_extends.diagnostics.len() == 1
assert type_parameter_extends.diagnostics[0].code == "TS1005" and type_parameter_extends.diagnostics[0].message == "'>' expected."
assert type_parameter_extends.diagnostics[0].span == model.Span(start: 11, end: 18)
let type_parameter_missing_comma = parse("type T<extends> = 1;\nexport {};\n")
assert type_parameter_missing_comma.statements.is_empty() and type_parameter_missing_comma.diagnostics.len() == 1
assert type_parameter_missing_comma.diagnostics[0].code == "TS1005" and type_parameter_missing_comma.diagnostics[0].message == "'>' expected."
assert type_parameter_missing_comma.diagnostics[0].span == model.Span(start: 7, end: 14)
let type_parameter_reserved = parse("interface I<var> {}\nexport {};\n")
assert type_parameter_reserved.statements.is_empty() and type_parameter_reserved.diagnostics.len() == 1
assert type_parameter_reserved.diagnostics[0].code == "TS1139" and type_parameter_reserved.diagnostics[0].message == "Type parameter declaration expected."
assert type_parameter_reserved.diagnostics[0].span == model.Span(start: 12, end: 15)
let type_parameter_trailing = parse("interface I<T,> {}\nexport {};\n")
assert type_parameter_trailing.diagnostics.is_empty() and type_parameter_trailing.statements.len() == 2
let unclosed_namespace = parse("namespace N {\n")
assert unclosed_namespace.statements.is_empty() and unclosed_namespace.diagnostics.len() == 1
assert unclosed_namespace.diagnostics[0].code == "TS1005" and unclosed_namespace.diagnostics[0].message == "'}' expected."
assert unclosed_namespace.diagnostics[0].span == model.Span(start: 14, end: 14)
let unclosed_export_namespace = parse("export namespace Util { export const v\nexport {};\n")
assert unclosed_export_namespace.statements.is_empty() and unclosed_export_namespace.diagnostics.len() == 1
assert unclosed_export_namespace.diagnostics[0].code == "TS1005" and unclosed_export_namespace.diagnostics[0].message == "'}' expected."
assert unclosed_export_namespace.diagnostics[0].span == model.Span(start: 50, end: 50)
let type_parameter_implements = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: "function f<implements>() {}\nexport {};\n"), checking: true)
assert type_parameter_implements.diagnostics.is_empty() and type_parameter_implements.checks.len() == 1
assert type_parameter_implements.checks[0].code == "TS1214" and type_parameter_implements.checks[0].span == model.Span(start: 11, end: 21)
let type_parameter_implements_pair = parser.parse(model.Source(id: model.FileId(0), name: "forms.ts", text: "function f<implements, protected>() {}\nexport {};\n"), checking: true)
assert type_parameter_implements_pair.diagnostics.is_empty() and type_parameter_implements_pair.checks.len() == 1
assert type_parameter_implements_pair.checks[0].code == "TS1214" and type_parameter_implements_pair.checks[0].span.start == 11
let type_parameter_implements_keyword = parse("function f<T implements>() {}\nexport {};\n")
assert type_parameter_implements_keyword.statements.is_empty() and type_parameter_implements_keyword.diagnostics.len() == 1
assert type_parameter_implements_keyword.diagnostics[0].code == "TS1005" and type_parameter_implements_keyword.diagnostics[0].span == model.Span(start: 13, end: 23)
let type_parameter_extends_name = parse("interface I<extends> {}\nexport {};\n")
assert type_parameter_extends_name.statements.is_empty() and type_parameter_extends_name.diagnostics.len() == 1
assert type_parameter_extends_name.diagnostics[0].code == "TS1005" and type_parameter_extends_name.diagnostics[0].span == model.Span(start: 12, end: 19)
assert unclosed_block.diagnostics[0].span == model.Span(start: 11, end: 11)
let missing_then = parse("if (x)")
assert missing_then.statements.is_empty() and missing_then.diagnostics.len() == 1
assert missing_then.diagnostics[0].code == "TS1109" and missing_then.diagnostics[0].message == "Expression expected."
assert missing_then.diagnostics[0].span == model.Span(start: 6, end: 6)
let reserved_class_name = parse("class void {}")
assert reserved_class_name.statements.is_empty() and reserved_class_name.diagnostics.len() == 1
assert reserved_class_name.diagnostics[0].code == "TS1005" and reserved_class_name.diagnostics[0].message == "'{' expected."
assert reserved_class_name.diagnostics[0].span == model.Span(start: 6, end: 10)
let unclosed_object = parse("var v = { a")
assert unclosed_object.statements.is_empty() and unclosed_object.diagnostics.len() == 1
assert unclosed_object.diagnostics[0].code == "TS1005" and unclosed_object.diagnostics[0].message == "'}' expected."
assert unclosed_object.diagnostics[0].span == model.Span(start: 11, end: 11)
let dot_line_break = parse("B.\nnamespace B {}")
assert dot_line_break.statements.is_empty() and dot_line_break.diagnostics.len() == 1
assert dot_line_break.diagnostics[0].code == "TS1003" and dot_line_break.diagnostics[0].message == "Identifier expected."
assert dot_line_break.diagnostics[0].span == model.Span(start: 2, end: 2)
let dot_line_break_asi = parse("B.\nfoo\nbar")
assert dot_line_break_asi.diagnostics.is_empty() and dot_line_break_asi.statements.len() == 2
let export_bigint_name = parse("export { 0n as foo };")
assert export_bigint_name.statements.is_empty() and export_bigint_name.diagnostics.len() == 1
assert export_bigint_name.diagnostics[0].code == "TS1003" and export_bigint_name.diagnostics[0].span.start == 9
let entity_import_trailing_dot = parse("import a = b.")
assert entity_import_trailing_dot.statements.is_empty() and entity_import_trailing_dot.diagnostics.len() == 1
assert entity_import_trailing_dot.diagnostics[0].code == "TS1003" and entity_import_trailing_dot.diagnostics[0].span.start == 13
let escaped_semicolon = parse("1\\u005F01234\nexport {};\n")
assert escaped_semicolon.statements.is_empty() and escaped_semicolon.diagnostics.len() == 1
assert escaped_semicolon.diagnostics[0].code == "TS1005" and escaped_semicolon.diagnostics[0].message == "';' expected."
assert escaped_semicolon.diagnostics[0].span == model.Span(start: 1, end: 12)
let prefix_of_update = parse("--ANY1--;\nexport {};\n")
assert prefix_of_update.statements.is_empty() and prefix_of_update.diagnostics.len() == 1
assert prefix_of_update.diagnostics[0].code == "TS1005" and prefix_of_update.diagnostics[0].message == "';' expected."
assert prefix_of_update.diagnostics[0].span == model.Span(start: 6, end: 8)
let guarded_this_assignment = parse("(this as any) = 1;\nexport {};\n")
assert guarded_this_assignment.statements.is_empty() and guarded_this_assignment.diagnostics.len() == 1
assert guarded_this_assignment.diagnostics[0].code == "TS2364" and guarded_this_assignment.diagnostics[0].span.start == 0
let generator_missing_name = parse("var v = { *() { } }\nexport {};\n")
assert generator_missing_name.statements.is_empty() and generator_missing_name.diagnostics.len() == 1
assert generator_missing_name.diagnostics[0].code == "TS1003" and generator_missing_name.diagnostics[0].message == "Identifier expected."
assert generator_missing_name.diagnostics[0].span == model.Span(start: 11, end: 12)
let import_alias_number = parse("import { foo as 0n } from './x';\n")
assert import_alias_number.statements.is_empty() and import_alias_number.diagnostics.len() == 1
assert import_alias_number.diagnostics[0].code == "TS1003" and import_alias_number.diagnostics[0].message == "Identifier expected."
assert import_alias_number.diagnostics[0].span == model.Span(start: 16, end: 18)
let guarded_plain_object_paren = parse("var v = { () { } }\nexport {};\n")
assert guarded_plain_object_paren.statements.is_empty() and guarded_plain_object_paren.diagnostics.len() == 1
assert guarded_plain_object_paren.diagnostics[0].code == "TS1136" and guarded_plain_object_paren.diagnostics[0].message == "Property assignment expected."
assert guarded_plain_object_paren.diagnostics[0].span == model.Span(start: 10, end: 11)
let guarded_import_alias_default = parse("import { foo as default } from './x';\n")
assert guarded_import_alias_default.statements.is_empty() and guarded_import_alias_default.diagnostics.len() == 1
assert guarded_import_alias_default.diagnostics[0].code == "TS1003" and guarded_import_alias_default.diagnostics[0].message == "Identifier expected."
assert guarded_import_alias_default.diagnostics[0].span == model.Span(start: 16, end: 23)
let type_assertion_word = parse("let a = (<unknown function foo() {});\nexport {};\n")
assert type_assertion_word.statements.is_empty() and type_assertion_word.diagnostics.len() == 1
assert type_assertion_word.diagnostics[0].code == "TS1005" and type_assertion_word.diagnostics[0].message == "'>' expected."
assert type_assertion_word.diagnostics[0].span == model.Span(start: 18, end: 26)
let type_is_word = parse("if(<numOrStr is string>(x)) {}\nexport {};\n")
assert type_is_word.statements.is_empty() and type_is_word.diagnostics.len() == 1
assert type_is_word.diagnostics[0].code == "TS1005" and type_is_word.diagnostics[0].message == "'>' expected."
assert type_is_word.diagnostics[0].span == model.Span(start: 13, end: 15)
let guarded_arrow_params = parse("(a:number => { }\n")
assert guarded_arrow_params.statements.is_empty() and guarded_arrow_params.diagnostics.len() == 1
assert guarded_arrow_params.diagnostics[0].code == "TS1005" and guarded_arrow_params.diagnostics[0].span == model.Span(start: 10, end: 11)
let guarded_method_semicolon = parse("var v = { foo(); }\nexport {};\n")
assert guarded_method_semicolon.statements.is_empty() and guarded_method_semicolon.diagnostics.len() == 1
assert guarded_method_semicolon.diagnostics[0].code == "TS1005" and guarded_method_semicolon.diagnostics[0].message == "'{' expected."
assert guarded_method_semicolon.diagnostics[0].span == model.Span(start: 15, end: 16)
let guarded_decorated_abstract = parse("export default abstract @dec class C15 {}\nexport {};\n")
assert guarded_decorated_abstract.statements.is_empty() and guarded_decorated_abstract.diagnostics.len() == 1
assert guarded_decorated_abstract.diagnostics[0].code == "TS1005" and guarded_decorated_abstract.diagnostics[0].message == "';' expected."
assert guarded_decorated_abstract.diagnostics[0].span == model.Span(start: 24, end: 25)
let guarded_variance = parse("type T20<public T> = T;\nexport {};\n")
assert guarded_variance.statements.is_empty() and guarded_variance.diagnostics.len() == 1
assert guarded_variance.diagnostics[0].code == "TS1273" and guarded_variance.diagnostics[0].span == model.Span(start: 9, end: 15)
let missing_equals_import = parse("import Foo From './Foo';\nexport {};\n")
assert missing_equals_import.statements.is_empty() and missing_equals_import.diagnostics.len() == 1
assert missing_equals_import.diagnostics[0].code == "TS1005" and missing_equals_import.diagnostics[0].message == "'=' expected."
assert missing_equals_import.diagnostics[0].span == model.Span(start: 11, end: 15)
let import_equals_alias = parse("import Foo = bar.baz;\nexport {};\n")
assert import_equals_alias.diagnostics.is_empty() and !import_equals_alias.statements.is_empty()
let type_alias_line_break = parse("declare type\nT1 = null;\nexport {};\n")
assert type_alias_line_break.statements.is_empty() and type_alias_line_break.diagnostics.len() == 1
assert type_alias_line_break.diagnostics[0].code == "TS1142" and type_alias_line_break.diagnostics[0].message == "Line break not permitted here."
assert type_alias_line_break.diagnostics[0].span == model.Span(start: 13, end: 15)
let type_line_break_expression = parse("type\nFoo = string;\nexport {};\n")
assert type_line_break_expression.diagnostics.is_empty() and type_line_break_expression.statements.len() == 3
if let Ok(output) = printer.emit(type_line_break_expression, false) { assert output.code == "type;\nFoo = string;\nexport {};" } else { assert false }
let interface_line_break = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "var interface: number;\ninterface\nI\n{ }\n"), checking: true)
assert interface_line_break.diagnostics.is_empty() and interface_line_break.statements.len() == 4
assert interface_line_break.checks.len() == 1 and interface_line_break.checks[0].code == "TS1212" and interface_line_break.checks[0].span == model.Span(start: 4, end: 13)
if let Ok(output) = printer.emit(interface_line_break, false) { assert output.code == "\"use strict\";\nvar interface;\ninterface;\nI;\n{ }" } else { assert false }
let throw_line_break = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "throw\na;\n"), checking: true)
assert throw_line_break.diagnostics.is_empty() and throw_line_break.checks.len() == 1
assert throw_line_break.checks[0].code == "TS1142" and throw_line_break.checks[0].span == model.Span(start: 5, end: 5)
if let Ok(output) = printer.emit(throw_line_break, false) { assert output.code == "\"use strict\";\nthrow ;\na;" } else { assert false }
let enum_member_continuation = parse("enum E { A = 1 B = 2 }\nexport {};\n")
assert enum_member_continuation.statements.is_empty() and enum_member_continuation.diagnostics.len() == 1
assert enum_member_continuation.diagnostics[0].code == "TS1357" and enum_member_continuation.diagnostics[0].message == "An enum member name must be followed by a ',', '=', or '}'."
assert enum_member_continuation.diagnostics[0].span == model.Span(start: 15, end: 16)
let enum_member_bracket = parse("enum E {\n    [e] = id++\n    [e2] = 1\n}\nexport {};\n")
assert enum_member_bracket.statements.is_empty() and enum_member_bracket.diagnostics.len() == 1
assert enum_member_bracket.diagnostics[0].code == "TS1357" and enum_member_bracket.diagnostics[0].span == model.Span(start: 28, end: 29)
let private_object_member = parse("var v = { get #foo() { return 1 } }")
assert private_object_member.statements.is_empty() and private_object_member.diagnostics.len() == 1
assert private_object_member.diagnostics[0].code == "TS18016" and private_object_member.diagnostics[0].span == model.Span(start: 14, end: 18)
let tsx_jsx = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: "const el = <div>{p.b}</div>;"))
assert tsx_jsx.diagnostics.is_empty() and tsx_jsx.statements.len() == 1
assert printer.emit(tsx_jsx, false)?.code == "\"use strict\";\nconst el = <div>{p.b}</div>;"
for text in ["const el = <div>Hello</div>;", "const el = <></>;"] {
  let jsx_form = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text:))
  assert jsx_form.diagnostics.is_empty(), text
}
let tsx_jsx_malformed = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: "const el = <div>;"))
assert tsx_jsx_malformed.statements.is_empty() and tsx_jsx_malformed.diagnostics.len() == 1
assert tsx_jsx_malformed.diagnostics[0].category == .Syntax and tsx_jsx_malformed.diagnostics[0].code == "TS17008"
let tsx_jsx_mismatch = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: "const el = <div></span>;"))
assert tsx_jsx_mismatch.statements.is_empty() and tsx_jsx_mismatch.diagnostics.len() == 1
assert tsx_jsx_mismatch.diagnostics[0].code == "TS17002" and tsx_jsx_mismatch.diagnostics[0].span.start == 18
## A JSX tag whose name starts with a non-identifier token reports TS1003 at that token and resumes as a self-closing tag, and a `/` not followed by `>` reports TS1005 there; the parent's missing closing tag leads when the enclosing element is never closed, as tsc reports them.
type JsxMalformedTag = {source: Str, codes: List[Str], starts: List[Int]}
for row in [
  JsxMalformedTag(source: "const x = <div><span><a/b></div>;\n", codes: ["TS17008", "TS1005", "TS1382"], starts: [16, 24, 25]),
  JsxMalformedTag(source: "const x = <div><span>t<*s></div>;\n", codes: ["TS17008", "TS1003", "TS1382"], starts: [16, 23, 25]),
  JsxMalformedTag(source: "const x = <div><*span></div>;\n", codes: ["TS1003", "TS1382"], starts: [16, 21]),
  JsxMalformedTag(source: "const x = <div><span>t<+s></span></div>;\n", codes: ["TS1003", "TS1382"], starts: [23, 25]),
] {
  let parsed_jsx = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: row.source))
  assert parsed_jsx.statements.is_empty() and parsed_jsx.diagnostics.len() == row.codes.len(), row.source
  for index in range(row.codes.len()) {
    assert parsed_jsx.diagnostics[index].code == row.codes[index] and parsed_jsx.diagnostics[index].span.start == row.starts[index], row.source
  }
}
let tsx_local_alias = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: "type T = number;"))
assert tsx_local_alias.diagnostics.is_empty() and tsx_local_alias.statements.len() == 1
let tsx_export_alias = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: "export type U = string;"))
assert tsx_export_alias.diagnostics.is_empty() and tsx_export_alias.statements.len() == 1
let anonymous_module = parse("module { }\n")
assert anonymous_module.statements.is_empty() and anonymous_module.diagnostics.len() == 1
assert anonymous_module.diagnostics[0].code == "TS1437" and anonymous_module.diagnostics[0].message == "Namespace must be given a name."
assert anonymous_module.diagnostics[0].span == model.Span(start: 7, end: 8)
let anonymous_namespace = parse("namespace { }\n")
assert anonymous_namespace.statements.is_empty() and anonymous_namespace.diagnostics.len() == 1
assert anonymous_namespace.diagnostics[0].code == "TS1437" and anonymous_namespace.diagnostics[0].span == model.Span(start: 10, end: 11)
let declared_module_brace = parse("declare module {\n    export class XDate {}\n}\n")
assert declared_module_brace.statements.is_empty() and declared_module_brace.diagnostics.len() == 1
assert declared_module_brace.diagnostics[0].code == "TS1437" and declared_module_brace.diagnostics[0].message == "Namespace must be given a name."
assert declared_module_brace.diagnostics[0].span == model.Span(start: 15, end: 16)
let declared_namespace_brace = parse("declare namespace {}\n")
assert declared_namespace_brace.statements.is_empty() and declared_namespace_brace.diagnostics.len() == 1
assert declared_namespace_brace.diagnostics[0].code == "TS1437" and declared_namespace_brace.diagnostics[0].span == model.Span(start: 18, end: 19)
let declared_module_named = parse("declare module M {}\n")
assert declared_module_named.diagnostics[0].code == "TS1540"
let declared_module_quoted = parse("declare module \"x\" {}\n")
assert declared_module_quoted.diagnostics.is_empty()
let declared_namespace_named = parse("declare namespace N {}\n")
assert declared_namespace_named.diagnostics.is_empty()
let anonymous_interface = parse("interface { }\n")
assert anonymous_interface.statements.is_empty() and anonymous_interface.diagnostics.len() == 1
assert anonymous_interface.diagnostics[0].code == "TS1438" and anonymous_interface.diagnostics[0].message == "Interface must be given a name."
assert anonymous_interface.diagnostics[0].span == model.Span(start: 10, end: 11)
let numeric_module_name = parse("module 1 { }\n")
assert numeric_module_name.statements.is_empty() and numeric_module_name.diagnostics.len() == 1
assert numeric_module_name.diagnostics[0].code == "TS2819" and numeric_module_name.diagnostics[0].message == "Namespace name cannot be '1'."
assert numeric_module_name.diagnostics[0].span == model.Span(start: 7, end: 8)
let numeric_namespace_name = parse("namespace 100 {}\nexport {};\n")
assert numeric_namespace_name.statements.is_empty() and numeric_namespace_name.diagnostics.len() == 1
assert numeric_namespace_name.diagnostics[0].code == "TS2819" and numeric_namespace_name.diagnostics[0].span == model.Span(start: 10, end: 13)
let quoted_module = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "module 'M' {}\n"), checking: true)
assert quoted_module.diagnostics.is_empty() and quoted_module.statements.len() == 1
assert quoted_module.checks.len() == 1 and quoted_module.checks[0].code == "TS1035" and quoted_module.checks[0].span == model.Span(start: 7, end: 10)
if let Ok(output) = printer.emit(quoted_module, false) { assert output.code == "\"use strict\";" } else { assert false }
let ambient_quoted_module = declaration_file("module \"Foo\" {}\n")
assert ambient_quoted_module.diagnostics.is_empty() and ambient_quoted_module.withheld.is_empty()
let module_expression = parse("let module = 10;\nmodule in {};\n")
assert module_expression.diagnostics.is_empty() and module_expression.statements.len() == 2
if let Ok(output) = printer.emit(module_expression, false) { assert output.code == "\"use strict\";\nlet module = 10;\nmodule in {};" } else { assert false }
let stray_brace = parse("}\n")
assert stray_brace.statements.is_empty() and stray_brace.diagnostics.len() == 1
assert stray_brace.diagnostics[0].code == "TS1128" and stray_brace.diagnostics[0].message == "Declaration or statement expected."
assert stray_brace.diagnostics[0].span == model.Span(start: 0, end: 1)
let stray_dot = parse("._\n")
assert stray_dot.statements.is_empty() and stray_dot.diagnostics.len() == 1
assert stray_dot.diagnostics[0].code == "TS1128" and stray_dot.diagnostics[0].message == "Declaration or statement expected."
assert stray_dot.diagnostics[0].span == model.Span(start: 0, end: 1)
let stray_equals = parse("= 1;\n")
assert stray_equals.statements.is_empty() and stray_equals.diagnostics.len() == 1
assert stray_equals.diagnostics[0].code == "TS1128" and stray_equals.diagnostics[0].span == model.Span(start: 0, end: 1)
let block_equals = parse("{ a, b } = fn();\n")
assert block_equals.statements.is_empty() and block_equals.diagnostics.len() == 1
assert block_equals.diagnostics[0].code == "TS2809" and block_equals.diagnostics[0].message == "Declaration or statement expected. This '=' follows a block of statements, so if you intended to write a destructuring assignment, you might need to wrap the whole assignment in parentheses."
assert block_equals.diagnostics[0].span == model.Span(start: 9, end: 10)
let semicolon_equals = parse("x = 2;\n= 1;\n")
assert semicolon_equals.statements.is_empty() and semicolon_equals.diagnostics.len() == 1
assert semicolon_equals.diagnostics[0].code == "TS1128" and semicolon_equals.diagnostics[0].span == model.Span(start: 7, end: 8)
let template_key = parse("var x = { `a`: 1 };\nexport {};\n")
assert template_key.statements.is_empty() and template_key.diagnostics.len() == 1
assert template_key.diagnostics[0].code == "TS1136" and template_key.diagnostics[0].message == "Property assignment expected."
assert template_key.diagnostics[0].span == model.Span(start: 10, end: 13)
let empty_index = parse("var v = C[];\nexport {};\n")
assert empty_index.statements.is_empty() and empty_index.diagnostics.len() == 1
assert empty_index.diagnostics[0].code == "TS1011" and empty_index.diagnostics[0].message == "An element access expression should take an argument."
assert empty_index.diagnostics[0].span == model.Span(start: 10, end: 11)
let missing_value = parse("var v = ;\nexport {};\n")
assert missing_value.statements.is_empty() and missing_value.diagnostics.len() == 1
assert missing_value.diagnostics[0].code == "TS1109" and missing_value.diagnostics[0].message == "Expression expected."
assert missing_value.diagnostics[0].span == model.Span(start: 8, end: 9)
let argument_brace = parse("foo(\n}\n")
assert argument_brace.statements.is_empty() and argument_brace.diagnostics.len() == 1
assert argument_brace.diagnostics[0].code == "TS1135" and argument_brace.diagnostics[0].message == "Argument expression expected."
assert argument_brace.diagnostics[0].span == model.Span(start: 5, end: 6)
let argument_semicolon = parse("bar(;\n")
assert argument_semicolon.statements.is_empty() and argument_semicolon.diagnostics.len() == 1
assert argument_semicolon.diagnostics[0].code == "TS1005" and argument_semicolon.diagnostics[0].message == "')' expected."
assert argument_semicolon.diagnostics[0].span == model.Span(start: 4, end: 5)
let array_paren = parse("var v = [);\nexport {};\n")
assert array_paren.statements.is_empty() and array_paren.diagnostics.len() == 1
assert array_paren.diagnostics[0].code == "TS1137" and array_paren.diagnostics[0].message == "Expression or comma expected."
assert array_paren.diagnostics[0].span == model.Span(start: 9, end: 10)
let conflict_marker = parse("<<<<<<< B\n")
assert conflict_marker.statements.is_empty() and conflict_marker.diagnostics.len() == 1
assert conflict_marker.diagnostics[0].code == "TS1185" and conflict_marker.diagnostics[0].message == "Merge conflict marker encountered."
assert conflict_marker.diagnostics[0].span == model.Span(start: 0, end: 7)
let conflict_equals = parse("let a = 1;\n=======\nlet b = 2;\n")
assert conflict_equals.statements.is_empty() and conflict_equals.diagnostics.len() == 1
assert conflict_equals.diagnostics[0].code == "TS1185" and conflict_equals.diagnostics[0].span == model.Span(start: 11, end: 18)
let conflict_base = parse("let a = 1;\n||||||| b\nlet b = 2;\n")
assert conflict_base.statements.is_empty() and conflict_base.diagnostics.len() == 1
assert conflict_base.diagnostics[0].code == "TS1185" and conflict_base.diagnostics[0].span == model.Span(start: 11, end: 18)
let conflict_theirs = parse("let a = 1;\n>>>>>>> b\nlet b = 2;\n")
assert conflict_theirs.statements.is_empty() and conflict_theirs.diagnostics.len() == 1
assert conflict_theirs.diagnostics[0].code == "TS1185" and conflict_theirs.diagnostics[0].span == model.Span(start: 11, end: 18)
let conflict_block = parse("function f() {\n||||||| base\n}\n")
assert conflict_block.statements.is_empty() and conflict_block.diagnostics.len() == 1
assert conflict_block.diagnostics[0].code == "TS1185" and conflict_block.diagnostics[0].span == model.Span(start: 15, end: 22)
let conflict_operand = parse("const x = 1 +\n=======\n2;\n")
assert conflict_operand.statements.is_empty() and conflict_operand.diagnostics.len() == 2
assert conflict_operand.diagnostics[0].code == "TS1109" and conflict_operand.diagnostics[0].span == model.Span(start: 13, end: 13)
assert conflict_operand.diagnostics[1].code == "TS1185" and conflict_operand.diagnostics[1].span == model.Span(start: 14, end: 21)
let mid_line_marker = parse("const x = <<<<<<< HEAD\n<div/>;\n")
assert mid_line_marker.statements.is_empty() and mid_line_marker.diagnostics.len() == 1
assert mid_line_marker.diagnostics[0].code == "TS1109" and mid_line_marker.diagnostics[0].span == model.Span(start: 10, end: 11)
let marker_no_space = parse("<<<<<<<HEAD\n")
assert marker_no_space.statements.is_empty() and marker_no_space.diagnostics.len() == 1
assert marker_no_space.diagnostics[0].code == "TS1109" and marker_no_space.diagnostics[0].span == model.Span(start: 0, end: 1)
let marker_after_statement = parse("const x = 1; <<<<<<< HEAD\n")
assert marker_after_statement.statements.is_empty() and marker_after_statement.diagnostics.len() == 1
assert marker_after_statement.diagnostics[0].code == "TS1109" and marker_after_statement.diagnostics[0].span == model.Span(start: 13, end: 14)
let shift_equal = parse("1 >> = 2;\nexport {};\n")
assert shift_equal.statements.is_empty() and shift_equal.diagnostics.len() == 1
assert shift_equal.diagnostics[0].code == "TS1109" and shift_equal.diagnostics[0].span == model.Span(start: 5, end: 6)
let greater_start = parse("1 > > 2;\nexport {};\n")
assert greater_start.statements.is_empty() and greater_start.diagnostics.len() == 1
assert greater_start.diagnostics[0].code == "TS1109" and greater_start.diagnostics[0].span == model.Span(start: 4, end: 5)
let pipe_start = parse("var v = || b;\nexport {};\n")
assert pipe_start.statements.is_empty() and pipe_start.diagnostics.len() == 1
assert pipe_start.diagnostics[0].code == "TS1109" and pipe_start.diagnostics[0].span == model.Span(start: 8, end: 9)
let missing_argument = parse("foo(\n")
assert missing_argument.statements.is_empty() and missing_argument.diagnostics.len() == 1
assert missing_argument.diagnostics[0].code == "TS1005" and missing_argument.diagnostics[0].message == "')' expected."
assert missing_argument.diagnostics[0].span == model.Span(start: 5, end: 5)
let paren_brace_arrow = parse("var a = () { };\nexport {};\n")
assert paren_brace_arrow.statements.is_empty() and paren_brace_arrow.diagnostics.len() == 1
assert paren_brace_arrow.diagnostics[0].code == "TS1005" and paren_brace_arrow.diagnostics[0].message == "'=>' expected."
assert paren_brace_arrow.diagnostics[0].span == model.Span(start: 11, end: 12)
let paren_colon_brace_arrow = parse("function f(){ return ():void {}; }\n")
assert paren_colon_brace_arrow.statements.is_empty() and paren_colon_brace_arrow.diagnostics.len() == 1
assert paren_colon_brace_arrow.diagnostics[0].code == "TS1005" and paren_colon_brace_arrow.diagnostics[0].message == "'=>' expected."
assert paren_colon_brace_arrow.diagnostics[0].span == model.Span(start: 29, end: 30)
let parenthesized_name_brace_arrow = parse("(x) { }\n")
assert parenthesized_name_brace_arrow.diagnostics[0].code == "TS1005" and parenthesized_name_brace_arrow.diagnostics[0].span == model.Span(start: 4, end: 5)
let annotated_brace_arrow = parse("var c = (x): void { };\n")
assert annotated_brace_arrow.diagnostics[0].code == "TS1005" and annotated_brace_arrow.diagnostics[0].span == model.Span(start: 18, end: 19)
let async_brace_arrow = parse("var c = async () { };\n")
assert async_brace_arrow.diagnostics[0].code == "TS1005" and async_brace_arrow.diagnostics[0].span == model.Span(start: 17, end: 18)
let generic_brace_arrow = parse("var c = <T>() { };\n")
assert generic_brace_arrow.diagnostics[0].code == "TS1005" and generic_brace_arrow.diagnostics[0].span == model.Span(start: 14, end: 15)
let object_return_brace_arrow = parse("var c = (x): { a: number } { };\n")
assert object_return_brace_arrow.diagnostics[0].code == "TS1005" and object_return_brace_arrow.diagnostics[0].span == model.Span(start: 27, end: 28)
let newline_brace_arrow = parse("var c = (x)\n{ };\n")
assert newline_brace_arrow.diagnostics[0].code == "TS1005" and newline_brace_arrow.diagnostics[0].span == model.Span(start: 12, end: 13)
let sum_parenthesized = parse("var c = (x + y) { };\n")
assert sum_parenthesized.diagnostics[0].code == "TS1005" and sum_parenthesized.diagnostics[0].message == "',' expected."
assert sum_parenthesized.diagnostics[0].span == model.Span(start: 16, end: 17)
let guarded_paren_arrow = parse("var c = (x): void => { };\n")
assert guarded_paren_arrow.diagnostics.is_empty() and guarded_paren_arrow.statements.len() == 1
let nested_paren_parameters = parse("var tt = (a, (b, c)) => a+b+c;\n")
assert nested_paren_parameters.statements.is_empty() and nested_paren_parameters.diagnostics.len() == 1
assert nested_paren_parameters.diagnostics[0].code == "TS1005" and nested_paren_parameters.diagnostics[0].message == "';' expected."
assert nested_paren_parameters.diagnostics[0].span == model.Span(start: 21, end: 22)
let parenthesized_first_parameter = parse("var tt2 = ((a), b, c) => a+b+c;\n")
assert parenthesized_first_parameter.diagnostics[0].code == "TS1005" and parenthesized_first_parameter.diagnostics[0].span == model.Span(start: 22, end: 23)
let call_before_arrow = parse("foo() => 1;\n")
assert call_before_arrow.diagnostics[0].code == "TS1005" and call_before_arrow.diagnostics[0].message == "';' expected."
assert call_before_arrow.diagnostics[0].span == model.Span(start: 6, end: 7)
let initializer_before_arrow = parse("var x = 1 => 2;\n")
assert initializer_before_arrow.diagnostics[0].code == "TS1005" and initializer_before_arrow.diagnostics[0].message == "';' expected."
assert initializer_before_arrow.diagnostics[0].span == model.Span(start: 10, end: 11)
let declaration_junk_guard = parse("var x = 1 2;\n")
assert declaration_junk_guard.diagnostics[0].code == "TS1005" and declaration_junk_guard.diagnostics[0].message == "',' expected."
let default_parenthesized_guard = parse("var f = (a = (b)) => a;\n")
assert default_parenthesized_guard.diagnostics.is_empty() and default_parenthesized_guard.statements.len() == 1
let type_argument_function_guard = parse("var f = (a: Map<string, (x: number) => void>) => a;\n")
assert type_argument_function_guard.diagnostics.is_empty()
let annotated_function_parameter_guard = parse("var f = (a: (b: number) => void, c) => c;\n")
assert annotated_function_parameter_guard.diagnostics.is_empty()
let nested_paren_brace = parse("var c = (a, (b)) { };\n")
assert nested_paren_brace.diagnostics[0].code == "TS1005" and nested_paren_brace.diagnostics[0].message == "',' expected."
assert nested_paren_brace.diagnostics[0].span == model.Span(start: 17, end: 18)
let unfinished_type_name = parse("var x: TypeModule1.\nnamespace TypeModule2 {\n}\n")
assert unfinished_type_name.statements.is_empty() and unfinished_type_name.diagnostics.len() == 1
assert unfinished_type_name.diagnostics[0].code == "TS1003" and unfinished_type_name.diagnostics[0].message == "Identifier expected."
assert unfinished_type_name.diagnostics[0].span == model.Span(start: 19, end: 19)
let unfinished_type_name_keyword = parse("var x: A.\nnamespace B {\n}\n")
assert unfinished_type_name_keyword.diagnostics[0].code == "TS1003" and unfinished_type_name_keyword.diagnostics[0].span == model.Span(start: 9, end: 9)
let dotted_type_statement = parse("var x: A.\nfoo bar;\n")
assert dotted_type_statement.diagnostics[0].code == "TS1003" and dotted_type_statement.diagnostics[0].span == model.Span(start: 9, end: 9)
let qualified_type_newline = parse("var x: A.\nfoo;\n")
assert qualified_type_newline.diagnostics.is_empty()
let qualified_type_keyword_name = parse("var x: A.\nnamespace;\n")
assert qualified_type_keyword_name.diagnostics.is_empty()
let qualified_type_nested = parse("var x: A.\nB.C;\n")
assert qualified_type_nested.diagnostics.is_empty()
let qualified_type_alias = parse("type T = A.\nB;\n")
assert qualified_type_alias.diagnostics.is_empty()
let typeof_type_newline = parse("var x: typeof A.\nfoo bar;\n")
assert typeof_type_newline.statements.is_empty() and typeof_type_newline.diagnostics.len() == 1
assert typeof_type_newline.diagnostics[0].code == "TS1003" and typeof_type_newline.diagnostics[0].message == "Identifier expected."
assert typeof_type_newline.diagnostics[0].span == model.Span(start: 16, end: 16)
let typeof_type_conditional = parse("type T = typeof A.\nB extends string ? 1 : 2;\n")
assert typeof_type_conditional.statements.is_empty() and typeof_type_conditional.diagnostics.len() == 1
assert typeof_type_conditional.diagnostics[0].code == "TS1003" and typeof_type_conditional.diagnostics[0].span == model.Span(start: 18, end: 18)
let keyof_typeof_type_conditional = parse("type T = keyof typeof A.\nB extends string ? 1 : 2;\n")
assert keyof_typeof_type_conditional.diagnostics[0].code == "TS1003" and keyof_typeof_type_conditional.diagnostics[0].span == model.Span(start: 24, end: 24)
for text in [
  "type T = typeof A.\nB;\n",
  "type T = typeof A.\nB.C;\n",
  "type T = typeof A.\nnamespace;\n",
  "type T = typeof A.\nB<C>;\n",
  "type T = typeof A.\nB\nC;\n",
  "type T = typeof A.B;\n",
] {
  let quiet = parse(text)
  assert quiet.diagnostics.is_empty(), text
}
let guarded_arrow_equal = parse("var v = => 1;\nexport {};\n")
assert guarded_arrow_equal.statements.is_empty() and guarded_arrow_equal.diagnostics.len() == 1
assert guarded_arrow_equal.diagnostics[0].category == .Unsupported
let guarded_nested_unary = parse("3333%!!!\r\n")
assert guarded_nested_unary.statements.is_empty() and guarded_nested_unary.diagnostics.len() == 1
assert guarded_nested_unary.diagnostics[0].code == "TS1109" and guarded_nested_unary.diagnostics[0].message == "Expression expected."
assert guarded_nested_unary.diagnostics[0].span == model.Span(start: 8, end: 8)
let guarded_unary_end = parse("var v = typeof")
assert guarded_unary_end.statements.is_empty() and guarded_unary_end.diagnostics.len() == 1
assert guarded_unary_end.diagnostics[0].code == "TS1109" and guarded_unary_end.diagnostics[0].span == model.Span(start: 14, end: 14)
let import_assertion = parse("import data from \"./a.json\" assert { type: \"json\" };\nexport const x = data;\n")
assert import_assertion.statements.is_empty() and import_assertion.diagnostics.len() == 1
assert import_assertion.diagnostics[0].code == "TS2880" and import_assertion.diagnostics[0].message == "Import assertions have been replaced by import attributes. Use 'with' instead of 'assert'."
assert import_assertion.diagnostics[0].span == model.Span(start: 28, end: 34)
let import_missing_with = parse("type A = import(\"x\", { \"resolution-mode\": \"import\" }).B;\nexport {};\n")
assert import_missing_with.statements.is_empty() and import_missing_with.diagnostics.len() == 1
assert import_missing_with.diagnostics[0].code == "TS1005" and import_missing_with.diagnostics[0].message == "'with' expected."
assert import_missing_with.diagnostics[0].span == model.Span(start: 23, end: 40)
let enum_reserved = parse("enum void {}\nexport {};\n")
assert enum_reserved.statements.is_empty() and enum_reserved.diagnostics.len() == 1
assert enum_reserved.diagnostics[0].code == "TS1359" and enum_reserved.diagnostics[0].message == "Identifier expected. 'void' is a reserved word that cannot be used here."
assert enum_reserved.diagnostics[0].span == model.Span(start: 5, end: 9)
let interface_reserved = parse("interface void {}\nexport {};\n")
assert interface_reserved.statements.is_empty() and interface_reserved.diagnostics.len() == 1
assert interface_reserved.diagnostics[0].code == "TS2427" and interface_reserved.diagnostics[0].message == "Interface name cannot be 'void'."
assert interface_reserved.diagnostics[0].span == model.Span(start: 10, end: 14)
let param_reserved = parse("function f(enum) {}\nexport {};\n")
assert param_reserved.statements.is_empty() and param_reserved.diagnostics.len() == 1
assert param_reserved.diagnostics[0].code == "TS1390" and param_reserved.diagnostics[0].message == "'enum' is not allowed as a parameter name."
assert param_reserved.diagnostics[0].span == model.Span(start: 11, end: 15)
let enum_member_missing = parse("enum E { @dec A }\nexport {};\n")
assert enum_member_missing.statements.is_empty() and enum_member_missing.diagnostics.len() == 1
assert enum_member_missing.diagnostics[0].code == "TS1132" and enum_member_missing.diagnostics[0].message == "Enum member expected."
assert enum_member_missing.diagnostics[0].span == model.Span(start: 9, end: 10)
let guarded_reserved_this = parse("function f(a: number, this: C): number { return 1; }\nexport {};\n")
assert guarded_reserved_this.statements.is_empty() and guarded_reserved_this.diagnostics.len() == 1
assert guarded_reserved_this.diagnostics[0].code == "TS2680" and guarded_reserved_this.diagnostics[0].message == "A 'this' parameter must be the first parameter."
assert guarded_reserved_this.diagnostics[0].span == model.Span(start: 22, end: 26)
## A this parameter after the first is kept, reported as TS2680, and dropped from emit as tsc drops it.
let later_this_checked = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "function f(a: number, this: C) { return a; }\n"), checking: true)
assert later_this_checked.diagnostics.is_empty() and later_this_checked.checks.len() == 1
assert later_this_checked.checks[0].code == "TS2680" and later_this_checked.checks[0].span == model.Span(start: 22, end: 26)
if let Ok(output) = printer.emit(later_this_checked, false) { assert output.code == "\"use strict\";\nfunction f(a) { return a; }" } else { assert false }
let later_this_arrow = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "const f = (a: number, this: C) => a;\n"), checking: true)
assert later_this_arrow.checks[0].code == "TS2680" and later_this_arrow.checks[0].span == model.Span(start: 22, end: 26)
if let Ok(output) = printer.emit(later_this_arrow, false) { assert output.code == "\"use strict\";\nconst f = (a) => a;" } else { assert false }
let later_this_declared = declaration_file("declare function f(a: number, this: C): void;\n")
assert later_this_declared.diagnostics.is_empty() and later_this_declared.withheld[0].code == "TS2680"
## A modifier or decorator before a this parameter reports TS1433 at the parameter start.
type ThisSpan = {text: Str, start: Int}
for row in [
  ThisSpan("function f(async this: C) { }\n", 11),
  ThisSpan("function f(a: number, async this: C) { }\n", 21),
  ThisSpan("function f(a: number, static this: C) { }\n", 21),
  ThisSpan("function f(a: number, export this: C) { }\n", 21),
  ThisSpan("function f(a: number, declare this: C) { }\n", 21),
  ThisSpan("function f(a: number, accessor this: C) { }\n", 21),
  ThisSpan("function f(a: number, abstract this: C) { }\n", 21),
  ThisSpan("function f(a: number, public this: C) { }\n", 21),
  ThisSpan("declare function f(async this: C): void;\n", 19),
  ThisSpan("interface I { m(public this: C): void; }\n", 16),
] {
  let failed = parse(row.text)
  assert failed.statements.is_empty() and failed.diagnostics.len() == 1, row.text
  assert failed.diagnostics[0].code == "TS1433" and failed.diagnostics[0].span.start == row.start, row.text
}
## A this parameter after an optional parameter reports TS1016 before TS2680, and a repeated this parameter reports TS2300 at both names.
let optional_before_this = parse("function f(a?: number, this: any) {}\n")
assert optional_before_this.statements.is_empty() and optional_before_this.diagnostics.len() == 1
assert optional_before_this.diagnostics[0].code == "TS1016" and optional_before_this.diagnostics[0].span == model.Span(start: 23, end: 27)
let repeated_this = parse("function f(this: any, this: any) {}\n")
assert repeated_this.statements.is_empty() and repeated_this.diagnostics.len() == 1
assert repeated_this.diagnostics[0].code == "TS2300" and repeated_this.diagnostics[0].span == model.Span(start: 11, end: 15)
let checked_optional_this = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "const g = (a?: number, this: any) => {};\n"), checking: true)
assert checked_optional_this.diagnostics.is_empty() and checked_optional_this.checks[0].code == "TS1016"
assert checked_optional_this.checks[0].span == model.Span(start: 23, end: 27)
if let Ok(output) = printer.emit(checked_optional_this, false) { assert output.code == "\"use strict\";\nconst g = (a) => { };" } else { assert false }
let signature_optional_this = declaration_file("declare function f(a?: number, this: any): void;\n")
assert signature_optional_this.diagnostics.is_empty() and signature_optional_this.withheld[0].code == "TS1016" and signature_optional_this.withheld[1].code == "TS2680"
## Duplicate private methods report TS2393 at the first method, duplicate fields and accessors report TS2300, and mixed static and instance names report TS2804.
let dup_private_method = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "class C { #x() {} #x() {} }\n"), checking: true)
assert dup_private_method.diagnostics.is_empty() and dup_private_method.checks.len() == 1
assert dup_private_method.checks[0].code == "TS2393" and dup_private_method.checks[0].message == "Duplicate function implementation."
assert dup_private_method.checks[0].span == model.Span(start: 10, end: 12)
let dup_private_method_escaped = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "class C { #\\u0078() {} #x() {} }\n"), checking: true)
assert dup_private_method_escaped.checks[0].code == "TS2393" and dup_private_method_escaped.checks[0].span == model.Span(start: 10, end: 17)
let dup_private_accessor = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "class C { get #x() { return 1; } #x() {} }\n"), checking: true)
assert dup_private_accessor.checks[0].code == "TS2300" and dup_private_accessor.checks[0].span == model.Span(start: 14, end: 16)
let private_accessor_pair = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "class C { static get #x() { return 1; } static set #x(v) {} }\n"), checking: true)
assert private_accessor_pair.checks.is_empty()
let private_static_mix = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "class C { static #x() {} #x() {} }\n"), checking: true)
assert private_static_mix.checks[0].code == "TS2804" and private_static_mix.checks[0].span == model.Span(start: 17, end: 19)
let guarded_for_in = parse("for (var in X) {}\nexport {};\n")
assert guarded_for_in.statements.is_empty() and guarded_for_in.diagnostics.len() == 1
assert guarded_for_in.diagnostics[0].code == "TS1123"
let guarded_private_enum = parse("enum E { #x }\nexport {};\n")
assert guarded_private_enum.statements.is_empty() and guarded_private_enum.diagnostics.len() == 1
assert guarded_private_enum.diagnostics[0].code == "TS18024" and guarded_private_enum.diagnostics[0].span == model.Span(start: 9, end: 11)
let new_cast = parse("new <T>Foo()\nexport {};\n")
assert new_cast.statements.is_empty() and new_cast.diagnostics.len() == 1
assert new_cast.diagnostics[0].code == "TS1109" and new_cast.diagnostics[0].message == "Expression expected."
assert new_cast.diagnostics[0].span == model.Span(start: 4, end: 5)
let shift_cast = parse("var x = <<T>(x: T) => T>f;\nexport {};\n")
assert shift_cast.statements.is_empty() and shift_cast.diagnostics.len() == 1
assert shift_cast.diagnostics[0].code == "TS1109" and shift_cast.diagnostics[0].span == model.Span(start: 8, end: 9)
let accepted_cast = parse("var x = <T>y;\nexport {};\n")
assert accepted_cast.diagnostics.is_empty() and !accepted_cast.statements.is_empty()
let async_default_arrow = parse("async function foo(a = await => await): Promise<void> {}\nexport {};\n")
assert async_default_arrow.statements.is_empty() and async_default_arrow.diagnostics.len() == 1
assert async_default_arrow.diagnostics[0].code == "TS1109" and async_default_arrow.diagnostics[0].message == "Expression expected."
assert async_default_arrow.diagnostics[0].span == model.Span(start: 29, end: 30)
let async_arrow_default = parse("var foo = async (a = await => await): Promise<void> => {};\nexport {};\n")
assert async_arrow_default.statements.is_empty() and async_arrow_default.diagnostics.len() == 1
assert async_arrow_default.diagnostics[0].code == "TS1109" and async_arrow_default.diagnostics[0].message == "Expression expected."
assert async_arrow_default.diagnostics[0].span == model.Span(start: 27, end: 28)
let guarded_arrow_default = parse("var v = => 1;\nexport {};\n")
assert guarded_arrow_default.statements.is_empty() and guarded_arrow_default.diagnostics.len() == 1
assert guarded_arrow_default.diagnostics[0].category == .Unsupported
let accepted_arrow_default = parse("async function f(a = (x) => x) {}\nexport {};\n")
assert accepted_arrow_default.diagnostics.is_empty() and !accepted_arrow_default.statements.is_empty()
let unclosed_template = parse(r"var v = `foo ${ a ")
assert unclosed_template.statements.is_empty() and unclosed_template.diagnostics.len() == 1
assert unclosed_template.diagnostics[0].code == "TS1005" and unclosed_template.diagnostics[0].message == "'}' expected."
assert unclosed_template.diagnostics[0].span == model.Span(start: 18, end: 18)
let accepted_template = parse(r"""var v = `foo ${a}`;
export {};
""")
assert accepted_template.diagnostics.is_empty() and !accepted_template.statements.is_empty()
let decorator_spread = parse("({...@d} = {});\n")
assert decorator_spread.statements.is_empty() and decorator_spread.diagnostics.len() == 1
assert decorator_spread.diagnostics[0].code == "TS1109" and decorator_spread.diagnostics[0].message == "Expression expected."
assert decorator_spread.diagnostics[0].span == model.Span(start: 7, end: 8)
let spaced_decorator_value = parse("var x = @d 1;\nexport {};\n")
assert spaced_decorator_value.statements.is_empty() and spaced_decorator_value.diagnostics.len() == 1
assert spaced_decorator_value.diagnostics[0].code == "TS1109" and spaced_decorator_value.diagnostics[0].message == "Expression expected."
assert spaced_decorator_value.diagnostics[0].span == model.Span(start: 10, end: 12)
let decorator_arrow = parse("var F = @dec () => {\n}\n")
assert decorator_arrow.statements.is_empty() and decorator_arrow.diagnostics.len() == 1
assert decorator_arrow.diagnostics[0].code == "TS1109" and decorator_arrow.diagnostics[0].span == model.Span(start: 15, end: 17)
let decorator_function_expression = parse("var F = @dec function () {\n}\n")
assert decorator_function_expression.statements.is_empty() and decorator_function_expression.diagnostics.len() == 1
assert decorator_function_expression.diagnostics[0].code == "TS1109" and decorator_function_expression.diagnostics[0].span == model.Span(start: 12, end: 21)
let decorator_assigned_value = parse("x = @dec 1;\nexport {};\n")
assert decorator_assigned_value.statements.is_empty() and decorator_assigned_value.diagnostics.len() == 1
assert decorator_assigned_value.diagnostics[0].code == "TS1109" and decorator_assigned_value.diagnostics[0].span == model.Span(start: 8, end: 10)
let accepted_decorator_class = parse("const cc = @f class { };\nexport {};\n")
assert accepted_decorator_class.diagnostics.is_empty() and !accepted_decorator_class.statements.is_empty()
let decorator_angle = parse("{ @g<number> class C {} }\nexport {};\n")
assert decorator_angle.statements.is_empty() and decorator_angle.diagnostics.len() == 1
assert decorator_angle.diagnostics[0].code == "TS1146" and decorator_angle.diagnostics[0].message == "Declaration expected."
assert decorator_angle.diagnostics[0].span == model.Span(start: 4, end: 5)
let decorator_top_angle = parse("@g<number> class C {}\nexport {};\n")
assert decorator_top_angle.statements.is_empty() and decorator_top_angle.diagnostics.len() == 1
assert decorator_top_angle.diagnostics[0].code == "TS1146" and decorator_top_angle.diagnostics[0].span == model.Span(start: 2, end: 3)
let guarded_decorator_number = parse("@d 1;\nexport {};\n")
assert guarded_decorator_number.statements.is_empty() and guarded_decorator_number.diagnostics.len() == 1
assert guarded_decorator_number.diagnostics[0].code == "TS1146" and guarded_decorator_number.diagnostics[0].message == "Declaration expected."
assert guarded_decorator_number.diagnostics[0].span == model.Span(start: 2, end: 3)
let type_param_punctuation = parse("var f: { <- };\nexport {};\n")
assert type_param_punctuation.statements.is_empty() and type_param_punctuation.diagnostics.len() == 1
assert type_param_punctuation.diagnostics[0].code == "TS1139" and type_param_punctuation.diagnostics[0].message == "Type parameter declaration expected."
assert type_param_punctuation.diagnostics[0].span == model.Span(start: 10, end: 11)
let type_param_number = parse("function f<1>() {}\nexport {};\n")
assert type_param_number.statements.is_empty() and type_param_number.diagnostics.len() == 1
assert type_param_number.diagnostics[0].code == "TS1139" and type_param_number.diagnostics[0].span == model.Span(start: 11, end: 12)
let type_param_trailing = parse("type T1<T,> = 1;\nexport {};\n")
assert type_param_trailing.diagnostics.is_empty() and !type_param_trailing.statements.is_empty()
let type_param_eof = parse("type T<")
assert type_param_eof.statements.is_empty() and type_param_eof.diagnostics.len() == 1
assert type_param_eof.diagnostics[0].category == .Unsupported
let abstract_decorator = parse("abstract @dec class C13 {}\n")
assert abstract_decorator.statements.is_empty() and abstract_decorator.diagnostics.len() == 1
assert abstract_decorator.diagnostics[0].code == "TS1434" and abstract_decorator.diagnostics[0].message == "Unexpected keyword or identifier."
assert abstract_decorator.diagnostics[0].span == model.Span(start: 0, end: 8)
let abstract_literal = parse("function g() { abstract 1; }\nexport {};\n")
assert abstract_literal.statements.is_empty() and abstract_literal.diagnostics.len() == 1
assert abstract_literal.diagnostics[0].code == "TS1434" and abstract_literal.diagnostics[0].span == model.Span(start: 15, end: 23)
let abstract_assignment = parse("abstract = 1;\nexport {};\n")
assert abstract_assignment.statements.is_empty() and abstract_assignment.diagnostics.len() == 1
assert abstract_assignment.diagnostics[0].category == .Unsupported
let abstract_call = parse("abstract (1);\nexport {};\n")
assert abstract_call.diagnostics.is_empty() and !abstract_call.statements.is_empty()
let import_reserved_name = parse("import if from './a';\nexport {};\n")
assert import_reserved_name.statements.is_empty() and import_reserved_name.diagnostics.len() == 1
assert import_reserved_name.diagnostics[0].code == "TS1109" and import_reserved_name.diagnostics[0].message == "Expression expected."
assert import_reserved_name.diagnostics[0].span == model.Span(start: 7, end: 9)
let import_equals_reserved = parse("import while = require(\"dfdf\");\n")
assert import_equals_reserved.statements.is_empty() and import_equals_reserved.diagnostics.len() == 1
assert import_equals_reserved.diagnostics[0].code == "TS1109" and import_equals_reserved.diagnostics[0].message == "Expression expected."
assert import_equals_reserved.diagnostics[0].span == model.Span(start: 7, end: 12)
let import_equals_if = parse("import if = require(\"x\");\n")
assert import_equals_if.diagnostics[0].code == "TS1109" and import_equals_if.diagnostics[0].span == model.Span(start: 7, end: 9)
let import_equals_type_name = parse("import type = require(\"x\");\n")
assert import_equals_type_name.statements.is_empty() and import_equals_type_name.diagnostics.len() == 1
assert import_equals_type_name.diagnostics[0].code == "TS1202" and import_equals_type_name.diagnostics[0].span == model.Span(start: 0, end: 27)
let import_equals_plain = parse("import x = require(\"x\");\n")
assert import_equals_plain.diagnostics[0].code == "TS1202" and import_equals_plain.diagnostics[0].span == model.Span(start: 0, end: 24)
let import_equals_type_alias = parse("import type X = require(\"x\");\n")
assert import_equals_type_alias.diagnostics.is_empty() and import_equals_type_alias.statements.len() == 1
let import_equals_while_from = parse("import while from \"foo\";\n")
assert import_equals_while_from.diagnostics[0].code == "TS1109" and import_equals_while_from.diagnostics[0].span == model.Span(start: 7, end: 12)
let import_split_line = parse("import\nimport { foo } from './0';\n")
assert import_split_line.statements.is_empty() and import_split_line.diagnostics.len() == 1
assert import_split_line.diagnostics[0].code == "TS1109" and import_split_line.diagnostics[0].span == model.Span(start: 7, end: 13)
let import_this_name = parse("import this from './a';\n")
assert import_this_name.statements.is_empty() and import_this_name.diagnostics.len() == 1
assert import_this_name.diagnostics[0].category == .Unsupported
let import_class_name = parse("import class from './a';\n")
assert import_class_name.statements.is_empty() and import_class_name.diagnostics.len() == 1
assert import_class_name.diagnostics[0].category == .Unsupported
let truncated_export = parse("export { x, from \"./t1\"\n")
assert truncated_export.statements.is_empty() and truncated_export.diagnostics.len() == 1
assert truncated_export.diagnostics[0].code == "TS1005" and truncated_export.diagnostics[0].message == "'}' expected."
assert truncated_export.diagnostics[0].span == model.Span(start: 12, end: 16)
let truncated_export_head = parse("export { from \"./t1\"\n")
assert truncated_export_head.statements.is_empty() and truncated_export_head.diagnostics.len() == 1
assert truncated_export_head.diagnostics[0].code == "TS1005" and truncated_export_head.diagnostics[0].span == model.Span(start: 9, end: 13)
let missing_comma_export = parse("export { x as a from \"./t1\"\n")
assert missing_comma_export.statements.is_empty() and missing_comma_export.diagnostics.len() == 1
assert missing_comma_export.diagnostics[0].code == "TS1005" and missing_comma_export.diagnostics[0].message == "',' expected."
assert missing_comma_export.diagnostics[0].span == model.Span(start: 16, end: 20)
let export_from_name = parse("export { from } from \"./m\";\n")
assert export_from_name.diagnostics.is_empty() and !export_from_name.statements.is_empty()
let type_as_as_import = parse("import { type as as \"invalid 4\" } from \"./m\";\n")
assert type_as_as_import.statements.is_empty() and type_as_as_import.diagnostics.len() == 1
assert type_as_as_import.diagnostics[0].code == "TS1003" and type_as_as_import.diagnostics[0].message == "Identifier expected."
assert type_as_as_import.diagnostics[0].span == model.Span(start: 20, end: 31)
let type_as_as_name = parse("import { type as as } from \"./m\";\n")
assert type_as_as_name.diagnostics.is_empty() and !type_as_as_name.statements.is_empty()
let statement_modifier = parse("class C { m() { static f = 3; } }\nexport {};\n")
assert statement_modifier.statements.is_empty() and statement_modifier.diagnostics.len() == 1
assert statement_modifier.diagnostics[0].code == "TS1128" and statement_modifier.diagnostics[0].message == "Declaration or statement expected."
assert statement_modifier.diagnostics[0].span == model.Span(start: 16, end: 22)
let statement_modifier_decl = parse("class C { m() { static class C {} } }\nexport {};\n")
assert statement_modifier_decl.statements.is_empty() and statement_modifier_decl.diagnostics.len() == 1
assert statement_modifier_decl.diagnostics[0].code == "TS1184" and statement_modifier_decl.diagnostics[0].message == "Modifiers cannot appear here."
assert statement_modifier_decl.diagnostics[0].span == model.Span(start: 16, end: 22)
let statement_modifier_newline = parse("class C { m() { static\nf = 3; } }\nexport {};\n")
assert statement_modifier_newline.diagnostics[0].code == "TS1213"
let private_type_index = parse("let x: C[#bar];\nexport {};\n")
assert private_type_index.statements.is_empty() and private_type_index.diagnostics.len() == 1
assert private_type_index.diagnostics[0].code == "TS1005" and private_type_index.diagnostics[0].message == "']' expected."
assert private_type_index.diagnostics[0].span == model.Span(start: 9, end: 10)
let lone_hash_type_index = parse("type X = C[#];\nexport {};\n")
assert lone_hash_type_index.statements.is_empty() and lone_hash_type_index.diagnostics.len() == 1
assert lone_hash_type_index.diagnostics[0].code == "TS1127" and lone_hash_type_index.diagnostics[0].span == model.Span(start: 11, end: 12)
let quoted_hash_type_index = parse("type X = C[\"#a\"];\nexport {};\n")
assert quoted_hash_type_index.diagnostics.is_empty() and !quoted_hash_type_index.statements.is_empty()
let compound_after_block = parse("{ a: 0 } *= value;\nexport {};\n")
assert compound_after_block.statements.is_empty() and compound_after_block.diagnostics.len() == 1
assert compound_after_block.diagnostics[0].code == "TS1128" and compound_after_block.diagnostics[0].message == "Declaration or statement expected."
assert compound_after_block.diagnostics[0].span == model.Span(start: 9, end: 10)
let compound_in_branch = parse("if (1) *= 1;\nexport {};\n")
assert compound_in_branch.statements.is_empty() and compound_in_branch.diagnostics.len() == 1
assert compound_in_branch.diagnostics[0].code == "TS1109" and compound_in_branch.diagnostics[0].message == "Expression expected."
assert compound_in_branch.diagnostics[0].span == model.Span(start: 7, end: 8)
let plus_after_block = parse("{ a: 0 } + value;\nexport {};\n")
assert plus_after_block.diagnostics.is_empty() and !plus_after_block.statements.is_empty()
let line_continuation = parse("var y = \"line 1\\\r\nline 2\";\nexport {};\n")
assert line_continuation.diagnostics.is_empty() and line_continuation.statements.len() == 2
assert printer.emit(line_continuation, false)?.code == "var y = \"line 1\\\r\nline 2\";\nexport {};"
let raw_break = parse("var y = \"a\nb\";\nexport {};\n")
assert raw_break.diagnostics[0].code == "TS1002" and raw_break.diagnostics[0].span == model.Span(start: 10, end: 10)
let class_keyword_member = parse("class C { var x = 1; }\nexport {};\n")
assert class_keyword_member.statements.is_empty() and class_keyword_member.diagnostics.len() == 1
assert class_keyword_member.diagnostics[0].code == "TS1068" and class_keyword_member.diagnostics[0].message == "Unexpected token. A constructor, method, accessor, or property was expected."
assert class_keyword_member.diagnostics[0].span == model.Span(start: 10, end: 13)
let class_identifier_member = parse("class C { foo bar; }\nexport {};\n")
assert class_identifier_member.statements.is_empty() and class_identifier_member.diagnostics.len() == 1
assert class_identifier_member.diagnostics[0].code == "TS1434" and class_identifier_member.diagnostics[0].span == model.Span(start: 10, end: 13)
let class_modifier_member = parse("class C { static f = 1; any: number; }\nexport {};\n")
assert class_modifier_member.diagnostics.is_empty() and class_modifier_member.statements.len() == 2
let modifier_missing_name = parse("class C { public {}; }\nexport {};\n")
assert modifier_missing_name.statements.is_empty() and modifier_missing_name.diagnostics.len() == 1
assert modifier_missing_name.diagnostics[0].code == "TS1146" and modifier_missing_name.diagnostics[0].message == "Declaration expected."
assert modifier_missing_name.diagnostics[0].span == model.Span(start: 16, end: 16)
let unmodified_junk_member = parse("class C { try { } }\nexport {};\n")
assert unmodified_junk_member.diagnostics[0].code == "TS1068" and unmodified_junk_member.diagnostics[0].span == model.Span(start: 10, end: 13)
let exported_block_member = parse("class Esc {\nexport {};\n")
assert exported_block_member.statements.is_empty() and exported_block_member.diagnostics.len() == 1
assert exported_block_member.diagnostics[0].code == "TS1068" and exported_block_member.diagnostics[0].span == model.Span(start: 12, end: 18)
let suggested_member_name = parse("class C { masync q }\n")
assert suggested_member_name.diagnostics.len() == 1 and suggested_member_name.diagnostics[0].code == "TS1435"
assert suggested_member_name.diagnostics[0].message == "Unknown keyword or identifier. Did you mean 'async'?" and suggested_member_name.diagnostics[0].span == model.Span(start: 10, end: 16)
let spaced_member_suggestion = parse("class C { asyncfoo q }\n")
assert spaced_member_suggestion.diagnostics[0].code == "TS1435" and spaced_member_suggestion.diagnostics[0].message == "Unknown keyword or identifier. Did you mean 'async foo'?"
let unsuggested_member_name = parse("class C { fooo bar; }\n")
assert unsuggested_member_name.diagnostics[0].code == "TS1434" and unsuggested_member_name.diagnostics[0].message == "Unexpected keyword or identifier."
let bracketed_missing_close = parse("let x: number[)];\n")
assert bracketed_missing_close.diagnostics.len() == 1 and bracketed_missing_close.diagnostics[0].code == "TS1005"
assert bracketed_missing_close.diagnostics[0].message == "']' expected." and bracketed_missing_close.diagnostics[0].span == model.Span(start: 14, end: 15)
let bracketed_expected_type = parse("let x: number[?];\n")
assert bracketed_expected_type.diagnostics[0].code == "TS1110" and bracketed_expected_type.diagnostics[0].span == model.Span(start: 15, end: 16)
let switch_dot_statement = parse("switch (x) { case 1: .x; }\n")
assert switch_dot_statement.diagnostics[0].code == "TS1129" and switch_dot_statement.diagnostics[0].message == "Statement expected."
assert switch_dot_statement.diagnostics[0].span == model.Span(start: 21, end: 22)
let block_dot_statement = parse("function f() { .x; }\n")
assert block_dot_statement.diagnostics[0].code == "TS1128" and block_dot_statement.diagnostics[0].span == model.Span(start: 15, end: 16)
let single_dot_statement = parse("if (a) .x;\n")
assert single_dot_statement.diagnostics[0].code == "TS1109" and single_dot_statement.diagnostics[0].span == model.Span(start: 7, end: 8)
let newline_empty_var = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "var\n1;\nexport {};\n"), checking: true)
assert newline_empty_var.diagnostics.is_empty() and newline_empty_var.checks.len() == 1
assert newline_empty_var.checks[0].code == "TS1123" and newline_empty_var.checks[0].span.start == 3
let newline_empty_const = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "const\nexport {};\n"), checking: true)
assert newline_empty_const.diagnostics.is_empty() and newline_empty_const.checks.len() == 1
assert newline_empty_const.checks[0].code == "TS1123" and newline_empty_const.checks[0].span.start == 5
let newline_for_let = parse("for (let\nexport {};\n")
assert newline_for_let.diagnostics[0].code == "TS1005" and newline_for_let.diagnostics[0].message == "';' expected."
assert newline_for_let.diagnostics[0].span == model.Span(start: 9, end: 15)
let function_missing_body = parse("function f() => 4;\nexport {};\n")
assert function_missing_body.statements.is_empty() and function_missing_body.diagnostics.len() == 1
assert function_missing_body.diagnostics[0].code == "TS1144" and function_missing_body.diagnostics[0].message == "'{' or ';' expected."
assert function_missing_body.diagnostics[0].span == model.Span(start: 13, end: 14)
let function_overload_comma = parse("function f() {}\nfunction g() => 1;\nexport {};\n")
assert function_overload_comma.diagnostics[0].code == "TS1144" and function_overload_comma.diagnostics[0].span == model.Span(start: 29, end: 30)
let method_missing_body = parse("class C { m() x }\nexport {};\n")
assert method_missing_body.statements.is_empty() and method_missing_body.diagnostics.len() == 1
assert method_missing_body.diagnostics[0].code == "TS1144" and method_missing_body.diagnostics[0].span == model.Span(start: 14, end: 15)
let accessor_missing_body = parse("class C { get x() y }\nexport {};\n")
assert accessor_missing_body.diagnostics[0].code == "TS1005" and accessor_missing_body.diagnostics[0].message == "'{' expected."
assert accessor_missing_body.diagnostics[0].span == model.Span(start: 18, end: 19)
let ambient_function_missing_body = parse("declare function f(): number x;\nexport {};\n")
assert ambient_function_missing_body.diagnostics[0].code == "TS1144" and ambient_function_missing_body.diagnostics[0].span == model.Span(start: 29, end: 30)
let default_function_missing_body = parse("const a = 1;\nexport default function f(): number return { 1; }\nexport {};\n")
assert default_function_missing_body.diagnostics[0].code == "TS1144" and default_function_missing_body.diagnostics[0].span == model.Span(start: 49, end: 55)
let super_type_arguments = parse("class C { m() { super<T>(0); } }\nexport {};\n")
assert super_type_arguments.statements.is_empty() and super_type_arguments.diagnostics.len() == 1
assert super_type_arguments.diagnostics[0].code == "TS2754" and super_type_arguments.diagnostics[0].message == "'super' may not use type arguments."
assert super_type_arguments.diagnostics[0].span == model.Span(start: 21, end: 24)
let super_tagged_template = parse("class C { m() { super<T> `x`; } }\nexport {};\n")
assert super_tagged_template.statements.is_empty() and super_tagged_template.diagnostics.len() == 1
assert super_tagged_template.diagnostics[0].code == "TS1034" and super_tagged_template.diagnostics[0].message == "'super' must be followed by an argument list or member access."
assert super_tagged_template.diagnostics[0].span == model.Span(start: 25, end: 28)
let super_value_template = parse("class C { m() { super `x`; } }\nexport {};\n")
assert super_value_template.statements.is_empty() and super_value_template.diagnostics.len() == 1
assert super_value_template.diagnostics[0].code == "TS1034" and super_value_template.diagnostics[0].span == model.Span(start: 22, end: 25)
let super_compared = parse("class C { m() { super < 1; } }\nexport {};\n")
assert super_compared.diagnostics[0].code == "TS1034" and super_compared.diagnostics[0].span == model.Span(start: 22, end: 23)
let decorated_modifier = parse("declare const dec: any;\nclass C { public @dec get accessor() { return 1; } }\nexport {};\n")
assert decorated_modifier.diagnostics[0].code == "TS1436" and decorated_modifier.diagnostics[0].message == "Decorators must precede the name and all keywords of property declarations."
assert decorated_modifier.diagnostics[0].span == model.Span(start: 41, end: 45)
let decorated_property = parse("declare const dec: any;\nclass C { prop @dec }\nexport {};\n")
assert decorated_property.diagnostics[0].code == "TS1436" and decorated_property.diagnostics[0].span == model.Span(start: 39, end: 40)
let update_delete = parse("++ delete x;\nexport {};\n")
assert update_delete.statements.is_empty() and update_delete.diagnostics.len() == 1
assert update_delete.diagnostics[0].code == "TS1109" and update_delete.diagnostics[0].message == "Expression expected."
assert update_delete.diagnostics[0].span == model.Span(start: 3, end: 9)
let update_await = parse("async function f() { ++ await 42; }\nexport {};\n")
assert update_await.statements.is_empty() and update_await.diagnostics.len() == 1
assert update_await.diagnostics[0].code == "TS1109" and update_await.diagnostics[0].span == model.Span(start: 24, end: 29)
let update_doubled = parse("var x = 1;\n++\n++\nx;\nexport {};\n")
assert update_doubled.statements.is_empty() and update_doubled.diagnostics.len() == 1
assert update_doubled.diagnostics[0].code == "TS1109" and update_doubled.diagnostics[0].span == model.Span(start: 14, end: 15)
let update_plus = parse("+++x;\nexport {};\n")
assert update_plus.diagnostics[0].code == "TS1109" and update_plus.diagnostics[0].span == model.Span(start: 2, end: 3)
let update_parenthesized = parse("++ (x);\nexport {};\n")
assert update_parenthesized.diagnostics.is_empty() and update_parenthesized.statements.len() == 2
let update_postfix = parse("async function f() { await x++; }\nexport {};\n")
assert update_postfix.diagnostics.is_empty() and update_postfix.statements.len() == 2
let identifier_number = parse("_0.0e0\n\n")
assert identifier_number.statements.is_empty() and identifier_number.diagnostics.len() == 1
assert identifier_number.diagnostics[0].code == "TS1434" and identifier_number.diagnostics[0].message == "Unexpected keyword or identifier."
assert identifier_number.diagnostics[0].span == model.Span(start: 0, end: 2)
let identifier_decimal = parse("foo 1.5;\nexport {};\n")
assert identifier_decimal.statements.is_empty() and identifier_decimal.diagnostics.len() == 1
assert identifier_decimal.diagnostics[0].code == "TS1434" and identifier_decimal.diagnostics[0].span == model.Span(start: 0, end: 3)
let identifier_word_junk = parse("foo bar;\nexport {};\n")
assert identifier_word_junk.statements.is_empty() and identifier_word_junk.diagnostics.len() == 1
assert identifier_word_junk.diagnostics[0].code == "TS1434" and identifier_word_junk.diagnostics[0].message == "Unexpected keyword or identifier."
assert identifier_word_junk.diagnostics[0].span == model.Span(start: 0, end: 3)
let keyword_misspelling = parse("asynd function f() {}\nexport {};\n")
assert keyword_misspelling.statements.is_empty() and keyword_misspelling.diagnostics.len() == 1
assert keyword_misspelling.diagnostics[0].code == "TS1435" and keyword_misspelling.diagnostics[0].message == "Unknown keyword or identifier. Did you mean 'async'?"
assert keyword_misspelling.diagnostics[0].span == model.Span(start: 0, end: 5)
let keyword_space_suggestion = parse("interfaceICompiled {\n}\nexport {};\n")
assert keyword_space_suggestion.diagnostics[0].code == "TS1435" and keyword_space_suggestion.diagnostics[0].message == "Unknown keyword or identifier. Did you mean 'interface ICompiled'?"
assert keyword_space_suggestion.diagnostics[0].span == model.Span(start: 0, end: 18)
let keyword_unicode_suggestion = parse("classAé {}\nexport {};\n")
assert keyword_unicode_suggestion.diagnostics[0].code == "TS1435" and keyword_unicode_suggestion.diagnostics[0].message == "Unknown keyword or identifier. Did you mean 'class'?"
assert keyword_unicode_suggestion.diagnostics[0].span == model.Span(start: 0, end: 8)
let keyword_two_word_suggestion = parse("declareconst x;\n")
assert keyword_two_word_suggestion.diagnostics[0].code == "TS1435" and keyword_two_word_suggestion.diagnostics[0].message == "Unknown keyword or identifier. Did you mean 'declare const'?"
let keyword_brace_junk = parse("foo { }\n")
assert keyword_brace_junk.diagnostics[0].code == "TS1434" and keyword_brace_junk.diagnostics[0].span == model.Span(start: 0, end: 3)
let declare_modifier_junk = parse("declare export const x: number;\n")
assert declare_modifier_junk.diagnostics[0].code == "TS1029" and declare_modifier_junk.diagnostics[0].span == model.Span(start: 8, end: 14)
let static_modifier_junk = parse("function f() { static class C {} }\nexport {};\n")
assert static_modifier_junk.diagnostics[0].code == "TS1184" and static_modifier_junk.diagnostics[0].span == model.Span(start: 15, end: 21)
let ambient_word_junk = parser.parse(model.Source(id: model.FileId(0), name: "x.d.ts", text: "content not parsed\n\n"))
assert ambient_word_junk.diagnostics[0].code == "TS1434" and ambient_word_junk.diagnostics[0].message == "Unexpected keyword or identifier."
assert ambient_word_junk.diagnostics[0].span == model.Span(start: 0, end: 7)
let private_type_reference = parse("class C {\n    m(): any.#a { return \"\"; }\n}\n")
assert private_type_reference.statements.is_empty() and private_type_reference.diagnostics.len() == 1
assert private_type_reference.diagnostics[0].code == "TS1003" and private_type_reference.diagnostics[0].message == "Identifier expected."
assert private_type_reference.diagnostics[0].span == model.Span(start: 25, end: 25)
let private_type_reference_dotted = parse("class C {\n    m(): any.#a.b { return \"\"; }\n}\n")
assert private_type_reference_dotted.diagnostics[0].code == "TS1003" and private_type_reference_dotted.diagnostics[0].span == model.Span(start: 25, end: 25)
let private_type_reference_type_alias = parse("type T = A.#b;\n")
assert private_type_reference_type_alias.diagnostics[0].code == "TS1003" and private_type_reference_type_alias.diagnostics[0].span == model.Span(start: 13, end: 13)
let bare_hashed_type = parse("class C {\n    m(): any.# { return \"\"; }\n}\n")
assert bare_hashed_type.diagnostics[0].code == "TS1127"
let dotted_type_reference = parse("class C {\n    m(): A.B { return 1; }\n}\n")
assert dotted_type_reference.diagnostics.is_empty()
let arrow_in_call_signature = parse("type F1 = {\n    (n: number) => string;\n}\n")
assert arrow_in_call_signature.statements.is_empty() and arrow_in_call_signature.diagnostics.len() == 1
assert arrow_in_call_signature.diagnostics[0].code == "TS1005" and arrow_in_call_signature.diagnostics[0].message == "':' expected."
assert arrow_in_call_signature.diagnostics[0].span == model.Span(start: 28, end: 29)
let arrow_in_method_signature = parse("interface A { m(n: number) => string }\n")
assert arrow_in_method_signature.diagnostics[0].code == "TS1005" and arrow_in_method_signature.diagnostics[0].message == "':' expected."
assert arrow_in_method_signature.diagnostics[0].span == model.Span(start: 27, end: 28)
let arrow_in_construct_signature = parse("type H = { new (n: number) => string };\n")
assert arrow_in_construct_signature.diagnostics[0].code == "TS1005" and arrow_in_construct_signature.diagnostics[0].span == model.Span(start: 27, end: 28)
let arrow_after_call_signature = parse("type F = { (): void => number };\n")
assert arrow_after_call_signature.diagnostics[0].code == "TS1005" and arrow_after_call_signature.diagnostics[0].message == "';' expected."
assert arrow_after_call_signature.diagnostics[0].span == model.Span(start: 20, end: 21)
let signature_initializer_guard = parse("type J = { (n: number) = string };\n")
assert signature_initializer_guard.diagnostics[0].code == "TS7020"
let closed_member_signatures = parse("type OK = { (n: number): string; m(): void; new (): X };\n")
assert closed_member_signatures.diagnostics.is_empty()
let ambient_arrow_signature = parse("declare function f(n: number) => string;\n")
assert ambient_arrow_signature.diagnostics[0].code == "TS1144" and ambient_arrow_signature.diagnostics[0].span == model.Span(start: 30, end: 31)
let negative_octal = parse("x = -01;\n")
assert negative_octal.statements.is_empty() and negative_octal.diagnostics.len() == 1
assert negative_octal.diagnostics[0].code == "TS1121" and negative_octal.diagnostics[0].message == "Octal literals are not allowed. Use the syntax '-0o1'."
assert negative_octal.diagnostics[0].span == model.Span(start: 4, end: 7)
let positive_octal = parse("x = +01;\n")
assert positive_octal.diagnostics[0].code == "TS1121" and positive_octal.diagnostics[0].message == "Octal literals are not allowed. Use the syntax '0o1'."
assert positive_octal.diagnostics[0].span == model.Span(start: 5, end: 7)
let spaced_octal = parse("x = - 01;\n")
assert spaced_octal.diagnostics[0].code == "TS1121" and spaced_octal.diagnostics[0].span == model.Span(start: 4, end: 8)
let import_type_numeric_attribute = parse("type A = import(\"pkg\", { with: {1234, \"resolution-mode\": \"require\"} }).A;\nexport {};\n")
assert import_type_numeric_attribute.statements.is_empty() and import_type_numeric_attribute.diagnostics.len() == 1
assert import_type_numeric_attribute.diagnostics[0].code == "TS1478" and import_type_numeric_attribute.diagnostics[0].message == "Identifier or string literal expected."
assert import_type_numeric_attribute.diagnostics[0].span == model.Span(start: 32, end: 36)
let import_type_string_attribute = parse("type A = import(\"pkg\", { with: { \"resolution-mode\": \"import\" } }).B;\nexport {};\n")
assert import_type_string_attribute.diagnostics.is_empty() and !import_type_string_attribute.statements.is_empty()
let class_conflict_marker = parse("class C {\n<<<<<<< HEAD\n    v = 1;\n=======\n    v = 2;\n>>>>>>> Branch-a\n}\n")
assert class_conflict_marker.statements.is_empty() and class_conflict_marker.diagnostics.len() == 1
assert class_conflict_marker.diagnostics[0].code == "TS1185" and class_conflict_marker.diagnostics[0].message == "Merge conflict marker encountered."
assert class_conflict_marker.diagnostics[0].span == model.Span(start: 10, end: 17)
let class_member_clean = parse("class C {\n  m() {}\n}\n")
assert class_member_clean.diagnostics.is_empty() and !class_member_clean.statements.is_empty()
let variable_member_name = parse("class C { public const var export foo = 10; }\nexport {};\n")
assert variable_member_name.statements.is_empty() and variable_member_name.diagnostics.len() == 1
assert variable_member_name.diagnostics[0].code == "TS1440" and variable_member_name.diagnostics[0].message == "Variable declaration not allowed at this location."
assert variable_member_name.diagnostics[0].span == model.Span(start: 23, end: 26)
let let_member_name = parse("class C { public let x = 1; }\nexport {};\n")
assert let_member_name.diagnostics[0].code == "TS1440" and let_member_name.diagnostics[0].span == model.Span(start: 17, end: 20)
let static_member_named_var = parse("class C { static var foo = 1; }\nexport {};\n")
assert static_member_named_var.diagnostics[0].code == "TS1440" and static_member_named_var.diagnostics[0].span == model.Span(start: 17, end: 20)
let yield_arrow_default = parse("function * foo(a = yield => yield) { }\nexport {};\n")
assert yield_arrow_default.statements.is_empty() and yield_arrow_default.diagnostics.len() == 1
assert yield_arrow_default.diagnostics[0].code == "TS1005" and yield_arrow_default.diagnostics[0].span.start == 25
let yield_arrow_statement = parse("function* f() { yield => 1 }\nexport {};\n")
assert yield_arrow_statement.statements.is_empty() and yield_arrow_statement.diagnostics.len() == 1
assert yield_arrow_statement.diagnostics[0].code == "TS1005" and yield_arrow_statement.diagnostics[0].message == "';' expected."
assert yield_arrow_statement.diagnostics[0].span.start == 22
let yield_unary_operand = parse("function* f() {\n    <number> yield 0;\n}\n")
assert yield_unary_operand.statements.is_empty() and yield_unary_operand.diagnostics.len() == 1
assert yield_unary_operand.diagnostics[0].code == "TS1109" and yield_unary_operand.diagnostics[0].message == "Expression expected."
assert yield_unary_operand.diagnostics[0].span == model.Span(start: 29, end: 34)
let yield_binary_operand = parse("function* f() { var x = 1 + yield 0; }\nexport {};\n")
assert yield_binary_operand.statements.is_empty() and yield_binary_operand.diagnostics.len() == 1
assert yield_binary_operand.diagnostics[0].code == "TS1109" and yield_binary_operand.diagnostics[0].span == model.Span(start: 28, end: 33)
let yield_parenthesized = parse("function* f() { var x = (yield 0); }\nexport {};\n")
assert yield_parenthesized.diagnostics.is_empty() and yield_parenthesized.statements.len() == 2
let yield_conditional = parse("function* f() { var x = 1 ? yield 1 : yield 2; }\nexport {};\n")
assert yield_conditional.diagnostics.is_empty() and yield_conditional.statements.len() == 2
let default_statement = parse("default function () {}\n")
assert default_statement.statements.is_empty() and default_statement.diagnostics.len() == 1
assert default_statement.diagnostics[0].code == "TS1005" and default_statement.diagnostics[0].message == "'export' expected."
assert default_statement.diagnostics[0].span == model.Span(start: 0, end: 7)
let default_class = parse("default abstract class C {}\n")
assert default_class.diagnostics[0].code == "TS1005" and default_class.diagnostics[0].span == model.Span(start: 0, end: 7)
let default_in_namespace = parse("namespace N { default function f() {} }\n")
assert default_in_namespace.diagnostics[0].code == "TS1128"
let default_exported = parse("export default abstract class A {}\n")
assert default_exported.diagnostics.is_empty()
let class_generator_missing_name = parse("class C {\n   *() { }\n}")
assert class_generator_missing_name.statements.is_empty() and class_generator_missing_name.diagnostics.len() == 1
assert class_generator_missing_name.diagnostics[0].code == "TS1003" and class_generator_missing_name.diagnostics[0].message == "Identifier expected."
assert class_generator_missing_name.diagnostics[0].span == model.Span(start: 14, end: 15)
let class_generator_bare_star = parse("class C {\n   *\n}")
assert class_generator_bare_star.diagnostics[0].code == "TS1003" and class_generator_bare_star.diagnostics[0].span == model.Span(start: 15, end: 16)
let class_generator_computed = parse("class C { * [x]() {} }\n")
assert class_generator_computed.diagnostics.is_empty()
let class_generator_named = parse("class C { *g() {} }\n")
assert class_generator_named.diagnostics.is_empty()
let import_attributes_eof = parse("import data from \"./a.json\" with {\n")
assert import_attributes_eof.statements.is_empty() and import_attributes_eof.diagnostics.len() == 1
assert import_attributes_eof.diagnostics[0].code == "TS1005" and import_attributes_eof.diagnostics[0].message == "'}' expected."
assert import_attributes_eof.diagnostics[0].span == model.Span(start: 35, end: 35)
let import_attributes_eof_unterminated = parse("import data from \"./a.json\" with {")
assert import_attributes_eof_unterminated.diagnostics[0].code == "TS1005" and import_attributes_eof_unterminated.diagnostics[0].span == model.Span(start: 34, end: 34)
let import_attributes_junk = parse("import data from \"./a.json\" with { 1: \"json\" };\nexport const x = data;\n")
assert import_attributes_junk.diagnostics[0].code == "TS1478"
let unterminated_tuple = parse("var v: [")
assert unterminated_tuple.statements.is_empty() and unterminated_tuple.diagnostics.len() == 1
assert unterminated_tuple.diagnostics[0].code == "TS1005" and unterminated_tuple.diagnostics[0].message == "']' expected."
assert unterminated_tuple.diagnostics[0].span == model.Span(start: 8, end: 8)
let unterminated_tuple_element = parse("var v: [number")
assert unterminated_tuple_element.diagnostics[0].code == "TS1005" and unterminated_tuple_element.diagnostics[0].span == model.Span(start: 14, end: 14)
let unterminated_type_arguments = parse("type T = IPromise<")
assert unterminated_type_arguments.statements.is_empty() and unterminated_type_arguments.diagnostics.len() == 1
assert unterminated_type_arguments.diagnostics[0].code == "TS1005" and unterminated_type_arguments.diagnostics[0].message == "'>' expected."
assert unterminated_type_arguments.diagnostics[0].span == model.Span(start: 18, end: 18)
let unterminated_type_argument_list = parse("var v: Array<number,")
assert unterminated_type_argument_list.diagnostics[0].code == "TS1005" and unterminated_type_argument_list.diagnostics[0].span == model.Span(start: 20, end: 20)
let closed_tuple = parse("var v: [number];\n")
assert closed_tuple.diagnostics.is_empty()
let closed_type_arguments = parse("type T = Array<number>;\n")
assert closed_type_arguments.diagnostics.is_empty()
## A missing separator or closing token in type syntax reports TS1005 at that token, as tsc reports it.
let unclosed_type_argument_separator = parse("type T = A<B C>;\n")
assert unclosed_type_argument_separator.statements.is_empty() and unclosed_type_argument_separator.diagnostics.len() == 1
assert unclosed_type_argument_separator.diagnostics[0].code == "TS1005" and unclosed_type_argument_separator.diagnostics[0].message == "'>' expected."
assert unclosed_type_argument_separator.diagnostics[0].span == model.Span(start: 13, end: 14)
let unclosed_type_argument_query = parse("type T = typeof A<B C>;\n")
assert unclosed_type_argument_query.diagnostics[0].code == "TS1005" and unclosed_type_argument_query.diagnostics[0].message == "'>' expected."
assert unclosed_type_argument_query.diagnostics[0].span == model.Span(start: 20, end: 21)
let unclosed_conditional_question = parse("type T = A extends B C ? D : E;\n")
assert unclosed_conditional_question.diagnostics[0].code == "TS1005" and unclosed_conditional_question.diagnostics[0].message == "'?' expected."
assert unclosed_conditional_question.diagnostics[0].span == model.Span(start: 21, end: 22)
let unclosed_conditional_colon = parse("type T = A extends B ? C D : E;\n")
assert unclosed_conditional_colon.diagnostics[0].code == "TS1005" and unclosed_conditional_colon.diagnostics[0].message == "':' expected."
assert unclosed_conditional_colon.diagnostics[0].span == model.Span(start: 25, end: 26)
let unterminated_tuple_separator = parse("type T = [a b];\n")
assert unterminated_tuple_separator.diagnostics[0].code == "TS1005" and unterminated_tuple_separator.diagnostics[0].message == "',' expected."
assert unterminated_tuple_separator.diagnostics[0].span == model.Span(start: 12, end: 13)
let unterminated_tuple_optional = parse("type T = [a? b];\n")
assert unterminated_tuple_optional.diagnostics[0].code == "TS1005" and unterminated_tuple_optional.diagnostics[0].message == "',' expected."
assert unterminated_tuple_optional.diagnostics[0].span == model.Span(start: 11, end: 12)
let unclosed_computed_member = parse("type T = { [key key: string]: unknown };\n")
assert unclosed_computed_member.diagnostics[0].code == "TS1005" and unclosed_computed_member.diagnostics[0].message == "']' expected."
assert unclosed_computed_member.diagnostics[0].span == model.Span(start: 16, end: 19)
## A for statement head expects '(' , ';' and ')' as TS1005 at the unexpected token, as tsc reports them.
type ForHeadCase = {source: Str, message: Str, start: Int, end: Int}
for row in [
  ForHeadCase(source: "for for (x) {}\n", message: "'(' expected.", start: 4, end: 7),
  ForHeadCase(source: "for x) {}\n", message: "'(' expected.", start: 4, end: 5),
  ForHeadCase(source: "for (let i = 0; i < 3; i++ {}\n", message: "')' expected.", start: 27, end: 28),
  ForHeadCase(source: "for (let i = 0; i < 3 i++) {}\n", message: "';' expected.", start: 22, end: 23),
  ForHeadCase(source: "for (let i = 0; i < 3; i\n++) {}\n", message: "')' expected.", start: 25, end: 26),
  ForHeadCase(source: "for (let i of x {}\n", message: "')' expected.", start: 16, end: 17),
] {
  let bad_for = parse(row.source)
  assert bad_for.statements.is_empty() and bad_for.diagnostics.len() == 1, row.source
  assert bad_for.diagnostics[0].code == "TS1005" and bad_for.diagnostics[0].message == row.message, row.source
  assert bad_for.diagnostics[0].span == model.Span(start: row.start, end: row.end), row.source
}

## An object binding pattern element that cannot start a property reports TS1180 at that token, as tsc reports it.
type BindingPatternCase = {source: Str, start: Int, end: Int}
for row in [
  BindingPatternCase(source: "const { a, :b } = o;\n", start: 11, end: 12),
  BindingPatternCase(source: "const { : a } = o;\n", start: 8, end: 9),
  BindingPatternCase(source: "const { .a } = o;\n", start: 8, end: 9),
  BindingPatternCase(source: "const { a, , b } = o;\n", start: 11, end: 12),
  BindingPatternCase(source: "function f({ : a }) {}\n", start: 13, end: 14),
  BindingPatternCase(source: "const { a: { :b } } = o;\n", start: 13, end: 14),
] {
  let bad_binding = parse(row.source)
  assert bad_binding.statements.is_empty() and bad_binding.diagnostics.len() == 1, row.source
  assert bad_binding.diagnostics[0].code == "TS1180" and bad_binding.diagnostics[0].message == "Property destructuring pattern expected.", row.source
  assert bad_binding.diagnostics[0].span == model.Span(start: row.start, end: row.end), row.source
}
let unclosed_parenthesized_type = parse("type T = (A B);\n")
assert unclosed_parenthesized_type.diagnostics[0].code == "TS1005" and unclosed_parenthesized_type.diagnostics[0].message == "')' expected."
assert unclosed_parenthesized_type.diagnostics[0].span == model.Span(start: 12, end: 13)
## A property access dot not followed by an identifier name reports TS1003 at that token, as tsc reports it.
type DotCase = {source: Str, start: Int, end: Int}
for row in [
  DotCase(source: "const x = a.(b);\n", start: 12, end: 13),
  DotCase(source: "const x = a.[0];\n", start: 12, end: 13),
  DotCase(source: "const x = a. .b;\n", start: 13, end: 14),
  DotCase(source: "const x = a.+b;\n", start: 12, end: 13),
  DotCase(source: "const x = a..b;\n", start: 12, end: 13),
  DotCase(source: "const x = a.\n.b;\n", start: 13, end: 14),
] {
  let bad_dot = parse(row.source)
  assert bad_dot.statements.is_empty() and bad_dot.diagnostics.len() == 1, row.source
  assert bad_dot.diagnostics[0].code == "TS1003" and bad_dot.diagnostics[0].message == "Identifier expected.", row.source
  assert bad_dot.diagnostics[0].span == model.Span(start: row.start, end: row.end), row.source
}
let private_variable = parse("const #foo = 3;\n")
assert private_variable.statements.is_empty() and private_variable.diagnostics.len() == 1
assert private_variable.diagnostics[0].code == "TS18029" and private_variable.diagnostics[0].message == "Private identifiers are not allowed in variable declarations."
assert private_variable.diagnostics[0].span == model.Span(start: 6, end: 7)
let private_for_variable = parse("for (const #a of x) {}\n")
assert private_for_variable.diagnostics[0].code == "TS18029" and private_for_variable.diagnostics[0].span == model.Span(start: 11, end: 12)
let private_parameter = parse("function f(#a) {}\n")
assert private_parameter.statements.is_empty() and private_parameter.diagnostics.len() == 1
assert private_parameter.diagnostics[0].code == "TS18009" and private_parameter.diagnostics[0].message == "Private identifiers cannot be used as parameters."
assert private_parameter.diagnostics[0].span == model.Span(start: 11, end: 12)
let private_method_parameter = parse("class A { setFoo(#foo: string) {} }\n")
assert private_method_parameter.diagnostics[0].code == "TS18009" and private_method_parameter.diagnostics[0].span == model.Span(start: 17, end: 18)
let private_arrow_parameter = parse("let g = (#a) => 1;\n")
assert private_arrow_parameter.statements.is_empty() and private_arrow_parameter.diagnostics.len() == 1
assert private_arrow_parameter.diagnostics[0].code == "TS1005" and private_arrow_parameter.diagnostics[0].message == "';' expected."
assert private_arrow_parameter.diagnostics[0].span == model.Span(start: 13, end: 14)
let private_arrow_declaration = parse("const f = (#x) => 1;\n")
assert private_arrow_declaration.diagnostics[0].code == "TS1005" and private_arrow_declaration.diagnostics[0].span == model.Span(start: 15, end: 16)
let private_arrow_method = parse("class C { m() { const f = (#x) => 1; } }\n")
assert private_arrow_method.diagnostics[0].code == "TS1005" and private_arrow_method.diagnostics[0].span == model.Span(start: 31, end: 32)
let private_expression = parse("const q = #x;\n")
assert private_expression.diagnostics.is_empty() and private_expression.statements.len() == 1
let private_pattern = parse("const { #a } = x;\n")
assert private_pattern.statements.is_empty() and private_pattern.diagnostics.len() == 1
assert private_pattern.diagnostics[0].code == "TS1005" and private_pattern.diagnostics[0].message == "':' expected."
assert private_pattern.diagnostics[0].span == model.Span(start: 11, end: 12)
let private_pattern_comma = parse("var {#x, a} = y;\n")
assert private_pattern_comma.diagnostics[0].code == "TS1005" and private_pattern_comma.diagnostics[0].span == model.Span(start: 7, end: 8)
let private_pattern_default = parse("var {#x = 1} = y;\n")
assert private_pattern_default.diagnostics[0].code == "TS1005" and private_pattern_default.diagnostics[0].span == model.Span(start: 8, end: 9)
let private_pattern_later = parse("var {a, #x} = y;\n")
assert private_pattern_later.diagnostics[0].code == "TS1005" and private_pattern_later.diagnostics[0].span == model.Span(start: 10, end: 11)
let private_pattern_renamed = parse("var {#p: z} = y;\n")
assert private_pattern_renamed.diagnostics[0].code == "TS18064" and private_pattern_renamed.diagnostics[0].span == model.Span(start: 5, end: 7)
let private_assignment_pattern = parse("let b; ({ #foo: b } = x);\n")
assert private_assignment_pattern.diagnostics[0].code == "TS18064" and private_assignment_pattern.diagnostics[0].span == model.Span(start: 10, end: 14)
let private_let_statement = parse("let #x;\n")
assert private_let_statement.statements.is_empty() and private_let_statement.diagnostics.len() == 1
assert private_let_statement.diagnostics[0].code == "TS1440" and private_let_statement.diagnostics[0].message == "Variable declaration not allowed at this location."
assert private_let_statement.diagnostics[0].span == model.Span(start: 0, end: 3)
let private_let_initializer = parse("let #x = 1;\n")
assert private_let_initializer.diagnostics[0].code == "TS1440" and private_let_initializer.diagnostics[0].span == model.Span(start: 0, end: 3)
let private_let_block = parse("function g() { let #x; }\n")
assert private_let_block.diagnostics[0].code == "TS1440" and private_let_block.diagnostics[0].span == model.Span(start: 15, end: 18)
let private_let_ambient_file = parser.parse(model.Source(id: model.FileId(0), name: "x.d.ts", text: "let #y: number;\n"))
assert private_let_ambient_file.diagnostics[0].code == "TS1440" and private_let_ambient_file.diagnostics[0].span == model.Span(start: 0, end: 3)
let missing_binding_name = parse("const  = [1, 2, 3];\nexport {};\n")
assert missing_binding_name.statements.is_empty() and missing_binding_name.diagnostics.len() == 1
assert missing_binding_name.diagnostics[0].code == "TS1134" and missing_binding_name.diagnostics[0].span == model.Span(start: 7, end: 8)
let comma_binding_name = parse("const a = 1, ...rest = x;\nexport {};\n")
assert comma_binding_name.diagnostics[0].code == "TS1134" and comma_binding_name.diagnostics[0].span == model.Span(start: 13, end: 14)
let let_reserved_word = parse("let class = 1;\nexport {};\n")
assert let_reserved_word.statements.is_empty() and let_reserved_word.diagnostics.len() == 1
assert let_reserved_word.diagnostics[0].code == "TS1440" and let_reserved_word.diagnostics[0].span == model.Span(start: 0, end: 3)
let let_bad_escape = parse("let \\{62} source 2;\nexport {};\n")
assert let_bad_escape.diagnostics.len() == 2 and let_bad_escape.diagnostics[0].code == "TS1440"
assert let_bad_escape.diagnostics[0].span == model.Span(start: 0, end: 3) and let_bad_escape.diagnostics[1].code == "TS1127"
let let_decl_list_reserved = parse("let a = 1, if = 2;\nexport {};\n")
assert let_decl_list_reserved.diagnostics[0].code == "TS1389" and let_decl_list_reserved.diagnostics[0].span == model.Span(start: 11, end: 13)
let private_declare_var = parse("declare var #x;\n")
assert private_declare_var.statements.is_empty() and private_declare_var.diagnostics.len() == 1
assert private_declare_var.diagnostics[0].code == "TS18029" and private_declare_var.diagnostics[0].span == model.Span(start: 12, end: 13)
let private_declare_let = parse("declare let #x;\n")
assert private_declare_let.statements.is_empty() and private_declare_let.diagnostics.len() == 1
assert private_declare_let.diagnostics[0].code == "TS18029" and private_declare_let.diagnostics[0].span == model.Span(start: 12, end: 13)
let private_declare_const = parse("declare const #c: number;\n")
assert private_declare_const.diagnostics[0].code == "TS18029" and private_declare_const.diagnostics[0].span == model.Span(start: 14, end: 15)
let private_declare_later = parse("declare var a, #b;\n")
assert private_declare_later.diagnostics[0].code == "TS18029" and private_declare_later.diagnostics[0].span == model.Span(start: 15, end: 16)
let private_ambient_var = parser.parse(model.Source(id: model.FileId(0), name: "x.d.ts", text: "var #y: number;\n"))
assert private_ambient_var.diagnostics[0].code == "TS18029" and private_ambient_var.diagnostics[0].span == model.Span(start: 4, end: 5)
let private_declare_ambient_var = parser.parse(model.Source(id: model.FileId(0), name: "x.d.ts", text: "declare var #y: number;\n"))
assert private_declare_ambient_var.diagnostics[0].code == "TS18029" and private_declare_ambient_var.diagnostics[0].span == model.Span(start: 12, end: 13)
let private_using_statement = parse("using #x = 1;\n")
assert private_using_statement.statements.is_empty() and private_using_statement.diagnostics.len() == 1
assert private_using_statement.diagnostics[0].code == "TS1434" and private_using_statement.diagnostics[0].message == "Unexpected keyword or identifier."
assert private_using_statement.diagnostics[0].span == model.Span(start: 0, end: 5)
let private_statement_junk = parse("foo #x;\n")
assert private_statement_junk.diagnostics[0].code == "TS1434" and private_statement_junk.diagnostics[0].span == model.Span(start: 0, end: 3)
let arrow_comma_operand = parse("const f = (a, , b) => 1;\n")
assert arrow_comma_operand.statements.is_empty() and arrow_comma_operand.diagnostics.len() == 1
assert arrow_comma_operand.diagnostics[0].code == "TS1138" and arrow_comma_operand.diagnostics[0].message == "Parameter declaration expected."
assert arrow_comma_operand.diagnostics[0].span == model.Span(start: 14, end: 15)
let arrow_colon_operand = parse("const f = (a, : b) => 1;\n")
assert arrow_colon_operand.diagnostics[0].code == "TS1138" and arrow_colon_operand.diagnostics[0].span == model.Span(start: 14, end: 15)
let arrow_equals_operand = parse("const f = (a, = b) => 1;\n")
assert arrow_equals_operand.diagnostics[0].code == "TS1138" and arrow_equals_operand.diagnostics[0].span == model.Span(start: 14, end: 15)
let arrow_nested_paren_parameter = parse("(a: number, (b: number)) => a\n")
assert arrow_nested_paren_parameter.statements.is_empty() and arrow_nested_paren_parameter.diagnostics.len() == 1
assert arrow_nested_paren_parameter.diagnostics[0].code == "TS1138" and arrow_nested_paren_parameter.diagnostics[0].message == "Parameter declaration expected."
assert arrow_nested_paren_parameter.diagnostics[0].span == model.Span(start: 12, end: 13)
let arrow_nested_paren_untyped = parse("(a: number, (b)) => a\n")
assert arrow_nested_paren_untyped.diagnostics[0].code == "TS1138" and arrow_nested_paren_untyped.diagnostics[0].span == model.Span(start: 12, end: 13)
let arrow_nested_paren_deep = parse("(a: number, ((b: number))) => a\n")
assert arrow_nested_paren_deep.diagnostics[0].code == "TS1138" and arrow_nested_paren_deep.diagnostics[0].span == model.Span(start: 12, end: 13)
let arrow_nested_paren_third = parse("(a: number, b: number, (c: number)) => a\n")
assert arrow_nested_paren_third.diagnostics[0].code == "TS1138" and arrow_nested_paren_third.diagnostics[0].span == model.Span(start: 23, end: 24)
let arrow_nested_paren_async = parse("async (a: number, (b: number)) => a\n")
assert arrow_nested_paren_async.diagnostics[0].code == "TS1138" and arrow_nested_paren_async.diagnostics[0].span == model.Span(start: 18, end: 19)
let arrow_nested_paren_brace = parse("(a: number, (b: number)) { }\n")
assert arrow_nested_paren_brace.diagnostics[0].code == "TS1138" and arrow_nested_paren_brace.diagnostics[0].span == model.Span(start: 12, end: 13)
let arrow_nested_paren_declaration = parse("export const f = (a: number, (b: number)) => a;\n")
assert arrow_nested_paren_declaration.statements.is_empty() and arrow_nested_paren_declaration.diagnostics.len() == 1
assert arrow_nested_paren_declaration.diagnostics[0].code == "TS1138" and arrow_nested_paren_declaration.diagnostics[0].span == model.Span(start: 29, end: 30)
for text in [
  "(a: number, (b: number) => 1) => a\n",
  "(a: number, (b): void) => a\n",
  "(a?: number, (b)) => a\n",
  "var f = (a: number, (b)) => a;\n",
] {
  let nested_param = parse(text)
  assert nested_param.diagnostics[0].code == "TS1138" and nested_param.diagnostics[0].message == "Parameter declaration expected.", text
}
let arrow_plain_nested = parse("(a, (b)) => a\n")
assert arrow_plain_nested.diagnostics[0].code == "TS1005" and arrow_plain_nested.diagnostics[0].span == model.Span(start: 9, end: 10)
let arrow_typed_nested = parse("(a, (b: number)) => a;\n")
assert arrow_typed_nested.diagnostics[0].code == "TS1005" and arrow_typed_nested.diagnostics[0].span == model.Span(start: 15, end: 16)
let arrow_paren_first = parse("((a: number), b) => a\n")
assert arrow_paren_first.diagnostics[0].code == "TS1005" and arrow_paren_first.diagnostics[0].span == model.Span(start: 12, end: 13)
let arrow_pattern_rest = parse("(a: number, ...b) => a\n")
assert arrow_pattern_rest.diagnostics.is_empty() and arrow_pattern_rest.statements.len() == 1
let arrow_pattern_array = parse("(a: number, [b, c]) => a\n")
assert arrow_pattern_array.diagnostics.is_empty() and arrow_pattern_array.statements.len() == 1
let arrow_pattern_object = parse("(a: number, {b}) => a\n")
assert arrow_pattern_object.diagnostics.is_empty() and arrow_pattern_object.statements.len() == 1
let arrow_parameters_valid = parse("const f = (a, b) => 1;\n")
assert arrow_parameters_valid.diagnostics.is_empty() and arrow_parameters_valid.statements.len() == 1
let arrow_patterns_valid = parse("const f = ({a}, [b]) => 1;\n")
assert arrow_patterns_valid.diagnostics.is_empty() and arrow_patterns_valid.statements.len() == 1
let union_function_type = parse("type T = string | (x: number) => void;\n")
assert union_function_type.statements.is_empty() and union_function_type.diagnostics.len() == 1
assert union_function_type.diagnostics[0].code == "TS1385" and union_function_type.diagnostics[0].message == "Function type notation must be parenthesized when used in a union type."
assert union_function_type.diagnostics[0].span == model.Span(start: 17, end: 37)
let intersection_function_type = parse("type T = string & (x: number) => void;\n")
assert intersection_function_type.diagnostics[0].code == "TS1387" and intersection_function_type.diagnostics[0].message == "Function type notation must be parenthesized when used in an intersection type."
let union_constructor_type = parse("type T = string | new () => void;\n")
assert union_constructor_type.diagnostics[0].code == "TS1386" and union_constructor_type.diagnostics[0].message == "Constructor type notation must be parenthesized when used in a union type."
assert union_constructor_type.diagnostics[0].span == model.Span(start: 17, end: 32)
let intersection_constructor_type = parse("type T = string & new () => void;\n")
assert intersection_constructor_type.diagnostics[0].code == "TS1388" and intersection_constructor_type.diagnostics[0].message == "Constructor type notation must be parenthesized when used in an intersection type."
let union_abstract_constructor_type = parse("type T = string | abstract new () => void;\n")
assert union_abstract_constructor_type.diagnostics[0].code == "TS1386" and union_abstract_constructor_type.diagnostics[0].span == model.Span(start: 17, end: 41)
let union_generic_function_type = parse("type T = string | <T>(x: T) => T;\n")
assert union_generic_function_type.diagnostics[0].code == "TS1385" and union_generic_function_type.diagnostics[0].span.start == 17
let parenthesized_union_function_type = parse("type T = string | (() => void);\n")
assert parenthesized_union_function_type.diagnostics.is_empty()
let parenthesized_union_type = parse("type T = string | (number);\n")
assert parenthesized_union_type.diagnostics.is_empty()
let top_function_type = parse("type T = () => void;\n")
assert top_function_type.diagnostics.is_empty()
let duplicate_static_field = parse("class C1 {\n    static static\n    [x: string]: string;\n}\n")
assert duplicate_static_field.diagnostics.is_empty()
let duplicate_static_method = parse("class C { static static() {} }\n")
assert duplicate_static_method.diagnostics.is_empty()
let duplicate_static_junk = parse("class C { static static p: string; }\n")
assert duplicate_static_junk.statements.is_empty() and duplicate_static_junk.diagnostics.len() == 1
assert duplicate_static_junk.diagnostics[0].code == "TS1434" and duplicate_static_junk.diagnostics[0].message == "Unexpected keyword or identifier."
assert duplicate_static_junk.diagnostics[0].span == model.Span(start: 17, end: 23)
let duplicate_static_index = parse("class C { static static [x: string]: string; }\n")
assert duplicate_static_index.diagnostics[0].code == "TS1434" and duplicate_static_index.diagnostics[0].span == model.Span(start: 17, end: 23)
let field_bracket_junk = parse("class C { x [y: string]: string; }\n")
assert field_bracket_junk.diagnostics[0].code == "TS1434" and field_bracket_junk.diagnostics[0].span == model.Span(start: 10, end: 11)
let field_brace_junk = parse("class C { x { } }\n")
assert field_brace_junk.diagnostics[0].code == "TS1434" and field_brace_junk.diagnostics[0].span == model.Span(start: 10, end: 11)
let quoted_field_junk = parse("class C { \"x\" y }\n")
assert quoted_field_junk.diagnostics[0].code == "TS1005"
assert quoted_field_junk.diagnostics[0].span == model.Span(start: 14, end: 15)
let getter_trailing_comma = parse("class X { get x(,) { return 0; } }\n")
assert getter_trailing_comma.statements.is_empty() and getter_trailing_comma.diagnostics.len() == 1
assert getter_trailing_comma.diagnostics[0].code == "TS1138" and getter_trailing_comma.diagnostics[0].message == "Parameter declaration expected."
assert getter_trailing_comma.diagnostics[0].span == model.Span(start: 16, end: 17)
let parameter_colon = parse("function f(:) {}\n")
assert parameter_colon.diagnostics[0].code == "TS1138" and parameter_colon.diagnostics[0].span == model.Span(start: 11, end: 12)
let parameter_semicolon = parse("function f(;) {}\n")
assert parameter_semicolon.diagnostics[0].code == "TS1138" and parameter_semicolon.diagnostics[0].span == model.Span(start: 11, end: 12)
let parameter_equals = parse("function f(= 1) {}\n")
assert parameter_equals.diagnostics[0].code == "TS1138" and parameter_equals.diagnostics[0].span == model.Span(start: 11, end: 12)
let parameter_brace = parse("function f(}) {}\n")
assert parameter_brace.diagnostics[0].code == "TS1138" and parameter_brace.diagnostics[0].span == model.Span(start: 11, end: 12)
let parameter_paren = parse("function f((a)) {}\n")
assert parameter_paren.diagnostics[0].code == "TS1138" and parameter_paren.diagnostics[0].span == model.Span(start: 11, end: 12)
let parameter_question = parse("function f(?) {}\n")
assert parameter_question.diagnostics[0].code == "TS1003" and parameter_question.diagnostics[0].span == model.Span(start: 11, end: 12)
let arrow_trailing_comma = parse("let g = (,) => 1;\n")
assert arrow_trailing_comma.statements.is_empty() and arrow_trailing_comma.diagnostics.len() == 1
assert arrow_trailing_comma.diagnostics[0].code == "TS1109" and arrow_trailing_comma.diagnostics[0].message == "Expression expected."
assert arrow_trailing_comma.diagnostics[0].span == model.Span(start: 9, end: 10)
let instantiation_trailing_dot = parse("f<number,string>.\n")
assert instantiation_trailing_dot.statements.is_empty() and instantiation_trailing_dot.diagnostics.len() == 1
assert instantiation_trailing_dot.diagnostics[0].code == "TS1477" and instantiation_trailing_dot.diagnostics[0].message == "An instantiation expression cannot be followed by a property access."
assert instantiation_trailing_dot.diagnostics[0].span == model.Span(start: 1, end: 16)
let instantiation_property = parse("f<number>.g;\n")
assert instantiation_property.diagnostics[0].code == "TS1477" and instantiation_property.diagnostics[0].span == model.Span(start: 1, end: 9)
let instantiation_property_chain = parse("f<number>.g<number>;\n")
assert instantiation_property_chain.diagnostics[0].code == "TS1477" and instantiation_property_chain.diagnostics[0].span == model.Span(start: 1, end: 9)
let instantiation_optional_property = parse("f<number>?.g;\n")
assert instantiation_optional_property.diagnostics[0].code == "TS1477" and instantiation_optional_property.diagnostics[0].span == model.Span(start: 1, end: 9)
let instantiation_new_property = parse("new f<number>.g;\n")
assert instantiation_new_property.diagnostics[0].code == "TS1477" and instantiation_new_property.diagnostics[0].span == model.Span(start: 5, end: 13)
let instantiation_newline_property = parse("f<number>\n.g;\n")
assert instantiation_newline_property.diagnostics[0].code == "TS1477" and instantiation_newline_property.diagnostics[0].span == model.Span(start: 1, end: 9)
let instantiation_later_error = parse("f<number>.g;\nf<number><number>;\n")
assert instantiation_later_error.diagnostics[0].code == "TS1477" and instantiation_later_error.diagnostics[0].span == model.Span(start: 1, end: 9)
let earlier_error_before_instantiation = parse("x = ; f<number>.g;\n")
assert earlier_error_before_instantiation.diagnostics[0].code == "TS1109" and earlier_error_before_instantiation.diagnostics[0].span == model.Span(start: 4, end: 5)
let instantiation_call = parse("f<number>();\n")
assert instantiation_call.diagnostics.is_empty() and instantiation_call.statements.len() == 1
let instantiation_value = parse("f<number>;\n")
assert instantiation_value.diagnostics.is_empty() and instantiation_value.statements.len() == 1
let instantiation_template = parse("f<number>`x`;\n")
assert instantiation_template.diagnostics.is_empty() and instantiation_template.statements.len() == 1
let instantiation_element = parse("f<number>[0];\n")
assert instantiation_element.diagnostics.is_empty() and instantiation_element.statements.len() == 1
let instantiation_parenthesized = parse("(f<number>).g;\n")
assert instantiation_parenthesized.diagnostics.is_empty() and instantiation_parenthesized.statements.len() == 1
let empty_let_for_in = parse("for (let in) {}\n")
assert empty_let_for_in.statements.is_empty() and empty_let_for_in.diagnostics.len() == 1
assert empty_let_for_in.diagnostics[0].code == "TS1109" and empty_let_for_in.diagnostics[0].message == "Expression expected."
assert empty_let_for_in.diagnostics[0].span == model.Span(start: 11, end: 12)
let empty_const_for_in = parse("for (const in) {}\n")
assert empty_const_for_in.diagnostics[0].code == "TS1109" and empty_const_for_in.diagnostics[0].span == model.Span(start: 13, end: 14)
let empty_var_for_in = parse("for (var in) {}\n")
assert empty_var_for_in.diagnostics[0].code == "TS1109" and empty_var_for_in.diagnostics[0].span == model.Span(start: 11, end: 12)
let empty_let_for_in_newline = parse("for (let in\n) {}\n")
assert empty_let_for_in_newline.diagnostics[0].code == "TS1109" and empty_let_for_in_newline.diagnostics[0].span == model.Span(start: 12, end: 13)
let nonempty_let_for_in = parse("for (let in x) {}\n")
assert nonempty_let_for_in.diagnostics[0].code == "TS1123" and nonempty_let_for_in.diagnostics[0].span == model.Span(start: 8, end: 8)
let valid_for_in = parse("for (const x in y) {}\n")
assert valid_for_in.diagnostics.is_empty() and valid_for_in.statements.len() == 1
let valid_for_of = parse("for (let x of y) {}\n")
assert valid_for_of.diagnostics.is_empty() and valid_for_of.statements.len() == 1
let valid_for_loop = parse("for (let i = 0; i < 2; i++) {}\n")
assert valid_for_loop.diagnostics.is_empty() and valid_for_loop.statements.len() == 1
let for_of_empty = parse("for (let of) {}\n")
assert for_of_empty.diagnostics[0].code == "TS1005" and for_of_empty.diagnostics[0].message == "';' expected."
let import_number = parse("import 10;\n")
assert import_number.statements.is_empty() and import_number.diagnostics.len() == 1
assert import_number.diagnostics[0].code == "TS1128" and import_number.diagnostics[0].message == "Declaration or statement expected."
assert import_number.diagnostics[0].span == model.Span(start: 0, end: 6)
let import_number_default = parse("import 1 from \"x\";\n")
assert import_number_default.diagnostics[0].code == "TS1128" and import_number_default.diagnostics[0].span == model.Span(start: 0, end: 6)
let import_hex = parse("import 0x10;\n")
assert import_hex.diagnostics[0].code == "TS1128" and import_hex.diagnostics[0].span == model.Span(start: 0, end: 6)
let import_float = parse("import 1.5;\n")
assert import_float.diagnostics[0].code == "TS1128" and import_float.diagnostics[0].span == model.Span(start: 0, end: 6)
let import_named_from = parse("import { a } from \"x\";\n")
assert import_named_from.diagnostics.is_empty() and import_named_from.statements.len() == 1
let import_star_from = parse("import * as a from \"x\";\n")
assert import_star_from.diagnostics.is_empty() and import_star_from.statements.len() == 1
let import_type_only = parse("import type { A } from \"x\";\n")
assert import_type_only.diagnostics.is_empty() and import_type_only.statements.len() == 1
let import_require_name = parse("import require from \"x\";\n")
assert import_require_name.diagnostics.is_empty() and import_require_name.statements.len() == 1
let import_after_default_number = parse("import a, 10;\n")
assert import_after_default_number.diagnostics[0].code == "TS1005" and import_after_default_number.diagnostics[0].message == "'{' expected."
## A dotted type reference before type arguments is legacy JSDoc syntax, reported as TS8020 at the dot.
let dotted_reference = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "type A = B.<T>;\n"), checking: true)
assert dotted_reference.diagnostics.is_empty() and dotted_reference.checks.len() == 1
assert dotted_reference.checks[0].code == "TS8020" and dotted_reference.checks[0].span == model.Span(start: 10, end: 11)
let dotted_array_reference = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "var ara: Array.<number> = [1,2,3];\n"), checking: true)
assert dotted_array_reference.diagnostics.is_empty() and dotted_array_reference.checks.len() == 1
assert dotted_array_reference.checks[0].code == "TS8020" and dotted_array_reference.checks[0].span == model.Span(start: 14, end: 15)
let dotted_spaced_reference = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "var x: B .<T>;\n"), checking: true)
assert dotted_spaced_reference.diagnostics.is_empty() and dotted_spaced_reference.checks[0].code == "TS8020"
assert dotted_spaced_reference.checks[0].span == model.Span(start: 9, end: 10)
let dotted_interface_heritage = parse("export interface A extends B.<T> {}\n")
assert dotted_interface_heritage.diagnostics[0].code == "TS1003" and dotted_interface_heritage.diagnostics[0].span == model.Span(start: 29, end: 30)
let dotted_class_implements = parse("class C implements B.<T> {}\n")
assert dotted_class_implements.diagnostics[0].code == "TS1003" and dotted_class_implements.diagnostics[0].span == model.Span(start: 21, end: 22)
let dotted_interface_extends = parse("interface I extends B.<T> {}\n")
assert dotted_interface_extends.diagnostics[0].code == "TS1003" and dotted_interface_extends.diagnostics[0].span == model.Span(start: 22, end: 23)
for text in ["const a = b < c;\n", "const a = b < c > d;\n"] {
  let quiet = parse(text)
  assert quiet.diagnostics.is_empty(), text
}
## A '?' in type argument position parses as a JSDoc nullable type and reports the missing type or the invalid position.
let jsdoc_arg_empty = parse("const WhatFoo = foo<?>;\n")
assert jsdoc_arg_empty.statements.is_empty() and jsdoc_arg_empty.diagnostics.len() == 1
assert jsdoc_arg_empty.diagnostics[0].code == "TS1110" and jsdoc_arg_empty.diagnostics[0].message == "Type expected."
assert jsdoc_arg_empty.diagnostics[0].span == model.Span(start: 21, end: 22)
let jsdoc_arg_empty_call = parse("const WhatFoo = foo<?>();\n")
assert jsdoc_arg_empty_call.diagnostics[0].code == "TS1110" and jsdoc_arg_empty_call.diagnostics[0].span == model.Span(start: 21, end: 22)
let jsdoc_arg_second = parse("const x = foo<number, ?>;\n")
assert jsdoc_arg_second.diagnostics[0].code == "TS1110" and jsdoc_arg_second.diagnostics[0].span == model.Span(start: 23, end: 24)
let jsdoc_arg_first = parse("const x = foo<?, number>;\n")
assert jsdoc_arg_first.diagnostics[0].code == "TS1110" and jsdoc_arg_first.diagnostics[0].span == model.Span(start: 15, end: 16)
let jsdoc_arg_union = parse("const x = foo<A | ?>(1);\n")
assert jsdoc_arg_union.diagnostics[0].code == "TS1110" and jsdoc_arg_union.diagnostics[0].span == model.Span(start: 19, end: 20)
let jsdoc_arg_array = parse("type T = Array<?>;\n")
assert jsdoc_arg_array.diagnostics[0].code == "TS1110" and jsdoc_arg_array.diagnostics[0].span == model.Span(start: 16, end: 17)
let jsdoc_arg_trailing = parse("const HuhFoo = foo<string?>;\n")
assert jsdoc_arg_trailing.statements.is_empty() and jsdoc_arg_trailing.diagnostics.len() == 1
assert jsdoc_arg_trailing.diagnostics[0].code == "TS17019" and jsdoc_arg_trailing.diagnostics[0].span == model.Span(start: 19, end: 26)
let jsdoc_arg_leading = parse("const NopeFoo = foo<?string>;\n")
assert jsdoc_arg_leading.diagnostics[0].code == "TS17020" and jsdoc_arg_leading.diagnostics[0].span == model.Span(start: 20, end: 27)
let jsdoc_arg_start = parse("type T = Array<?number>;\n")
assert jsdoc_arg_start.diagnostics[0].code == "TS17020" and jsdoc_arg_start.diagnostics[0].span == model.Span(start: 15, end: 22)
for text in [
  "const x = a < b ? c : d;\n",
  "const x = foo<A extends B ? C : D>();\n",
  "f<number>(1);\n",
  "const x = foo<-1>(1);\n",
  "function f() { return <T>x; }\n",
] {
  let quiet = parse(text)
  assert quiet.diagnostics.is_empty(), text
}
## A bigint literal is a numeric member name, and a dot access to one reports the statement's TS1434 ahead of the scanner's TS1353.
let bigint_member_name = parse("interface G {\n    2n: string;\n}\n")
assert bigint_member_name.diagnostics.is_empty() and bigint_member_name.statements.len() == 1
let bigint_member_many = parse("interface G { 2n: string; 3n: number }\n")
assert bigint_member_many.diagnostics.is_empty()
let bigint_class_member = parse("class K {\n    4n = 0;\n}\n")
assert bigint_class_member.diagnostics.is_empty() and bigint_class_member.statements.len() == 1
let bigint_type_union = parse("type Q = 6n | 7n;\n")
assert bigint_type_union.diagnostics.is_empty()
let bigint_dot_access = parse("g.2n;\n")
assert bigint_dot_access.statements.is_empty() and bigint_dot_access.diagnostics.len() == 2
assert bigint_dot_access.diagnostics[0].code == "TS1434" and bigint_dot_access.diagnostics[0].message == "Unexpected keyword or identifier."
assert bigint_dot_access.diagnostics[0].span == model.Span(start: 0, end: 1)
assert bigint_dot_access.diagnostics[1].code == "TS1353" and bigint_dot_access.diagnostics[1].span == model.Span(start: 1, end: 4)
let bigint_dot_tail = parse("g.2n.x;\n")
assert bigint_dot_tail.diagnostics[0].code == "TS1434" and bigint_dot_tail.diagnostics[0].span == model.Span(start: 0, end: 1)
let bigint_dot_spaced = parse("g .2n;\n")
assert bigint_dot_spaced.diagnostics[0].code == "TS1434" and bigint_dot_spaced.diagnostics[0].span == model.Span(start: 0, end: 1)
let bigint_object_key = parse("const a = { 2n: 123 };\n")
assert bigint_object_key.diagnostics[0].code == "TS1539" and bigint_object_key.diagnostics[0].span == model.Span(start: 12, end: 14)
let numeric_dot_access = parse("const x = 1; x.toString;\n")
assert numeric_dot_access.diagnostics.is_empty() and numeric_dot_access.statements.len() == 2
let bigint_jsx_attribute = parser.parse(model.Source(id: model.FileId(0), name: "form.tsx", text: "<test1 32data={32} />;\n"))
assert bigint_jsx_attribute.statements.is_empty() and bigint_jsx_attribute.diagnostics[0].code == "TS1003"
assert bigint_jsx_attribute.diagnostics[0].span == model.Span(start: 7, end: 9)

## A replacement character anywhere the scanner reaches reports TS1490 at the start of the file before parsing.
let binary_pre_scan = parse("G@\u{0004}\u{fffd}\u{0004}\n")
assert binary_pre_scan.statements.is_empty() and binary_pre_scan.diagnostics.len() == 1
assert binary_pre_scan.diagnostics[0].code == "TS1490" and binary_pre_scan.diagnostics[0].message == "File appears to be binary."
assert binary_pre_scan.diagnostics[0].span == model.Span(start: 0, end: 0)
let binary_after_division = parse("const a = b / c;\n\u{fffd}\n")
assert binary_after_division.diagnostics.len() == 1 and binary_after_division.diagnostics[0].code == "TS1490"
assert binary_after_division.diagnostics[0].span == model.Span(start: 0, end: 0)
let binary_marker = parse("x;\n\u{fffd}\nexport {};\n")
assert binary_marker.diagnostics.len() == 1 and binary_marker.diagnostics[0].code == "TS1490"
let binary_regex_character = parse("const r = /[\u{fffd}]/;\n")
assert binary_regex_character.diagnostics.is_empty() and binary_regex_character.statements.len() == 1
let binary_string_character = parse("const s = \"a\u{fffd}b\";\n")
assert binary_string_character.diagnostics.is_empty() and binary_string_character.statements.len() == 1
let binary_comment_character = parse("// \u{fffd}\nconst x = 1;\n")
assert binary_comment_character.diagnostics.is_empty() and binary_comment_character.statements.len() == 1
print "parser tests passed"
let checked = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "enum E { A = \"a\", B }\nexport {};\n"), checking: true)
assert checked.diagnostics.is_empty() and checked.checks.len() == 1 and checked.checks[0].code == "TS1061"
assert !checked.statements.is_empty()
let unchecked = parse("enum E { A = \"a\", B }\nexport {};\n")
assert unchecked.checks.is_empty() and unchecked.diagnostics.len() == 1 and unchecked.statements.is_empty()

let self_checked = parser.parse(model.Source(id: model.FileId(0), name: "selfReferencingFile3.ts", text: "// @target: es2015\n///<reference path='selfReferencingFile3.ts'/>\n\nclass selfReferencingFile3 {\n\n}"), checking: true)
assert self_checked.diagnostics.is_empty() and self_checked.checks.len() == 1
assert self_checked.checks[0].code == "TS1006" and self_checked.checks[0].message == "A file cannot have a reference to itself."
assert self_checked.checks[0].span == model.Span(start: 39, end: 62) and !self_checked.statements.is_empty()
let self_unchecked = parser.parse(model.Source(id: model.FileId(0), name: "selfReferencingFile3.ts", text: "// @target: es2015\n///<reference path='selfReferencingFile3.ts'/>\n\nclass selfReferencingFile3 {\n\n}"))
assert self_unchecked.checks.is_empty() and self_unchecked.diagnostics.len() == 1
assert self_unchecked.diagnostics[0].code == "TS1006" and self_unchecked.diagnostics[0].span.start == 39
let self_dotted = parser.parse(model.Source(id: model.FileId(0), name: "sub/file.ts", text: "///<reference path='./file.ts'/>\nconst a = 1;\n"), checking: true)
assert self_dotted.checks.len() == 1 and self_dotted.checks[0].code == "TS1006" and self_dotted.checks[0].span == model.Span(start: 20, end: 29)
let self_parent = parser.parse(model.Source(id: model.FileId(0), name: "sub/file.ts", text: "///<reference path='../sub/file.ts'/>\nconst a = 1;\n"), checking: true)
assert self_parent.checks.len() == 1 and self_parent.checks[0].code == "TS1006" and self_parent.checks[0].span.start == 20
let self_spaced = parser.parse(model.Source(id: model.FileId(0), name: "file.ts", text: "/// <reference path = \"./file.ts\" />\n"), checking: true)
assert self_spaced.checks.len() == 1 and self_spaced.checks[0].span.start == 23
let self_extension = parser.parse(model.Source(id: model.FileId(0), name: "file.ts", text: "///<reference path='file'/>\n"), checking: true)
assert self_extension.checks.len() == 1 and self_extension.checks[0].span.start == 20
for text in [
  "///<reference path='other.ts'/>\nconst a = 1;\n",
  "///<reference path='../file.ts'/>\nconst a = 1;\n",
  "const a = 1;\n///<reference path='file.ts'/>\n",
  "///<reference lib='es5' path='file.ts'/>\nconst a = 1;\n",
  "///<reference types='node' path='file.ts'/>\nconst a = 1;\n",
  "///<reference path='file.ts' no-default-lib='true'/>\nconst a = 1;\n",
  "// reference path='file.ts'\nconst a = 1;\n",
] {
  let quiet = parser.parse(model.Source(id: model.FileId(0), name: "file.ts", text:), checking: true)
  assert quiet.checks.is_empty() and quiet.diagnostics.is_empty(), text
}
let declaration_self = parser.parse(model.Source(id: model.FileId(0), name: "file.d.ts", text: "///<reference path='file.d.ts'/>\ndeclare const a: number;\n"), checking: true)
assert declaration_self.checks.is_empty() and declaration_self.diagnostics.is_empty()

## A reference types directive validates resolution-mode at its quoted value.
let reference_mode = parser.parse(model.Source(id: model.FileId(0), name: "file.ts", text: "/// <reference types=\"pkg\" resolution-mode=\"esm\"/>\nfoo;\n"), checking: true)
assert reference_mode.statements.is_empty() and reference_mode.checks.is_empty() and reference_mode.diagnostics.len() == 1
assert reference_mode.diagnostics[0].code == "TS1453" and reference_mode.diagnostics[0].message == "`resolution-mode` should be either `require` or `import`."
assert reference_mode.diagnostics[0].span == model.Span(start: 44, end: 47)
let reference_mode_empty = parse("/// <reference types=\"pkg\" resolution-mode=\"\"/>\nfoo;\n")
assert reference_mode_empty.diagnostics.len() == 1 and reference_mode_empty.diagnostics[0].code == "TS1453"
assert reference_mode_empty.diagnostics[0].span == model.Span(start: 44, end: 44)
let reference_mode_declaration = declaration_file("/// <reference types=\"pkg\" resolution-mode=\"esm\"/>\ndeclare const a: number;\n")
assert reference_mode_declaration.diagnostics.len() == 1 and reference_mode_declaration.diagnostics[0].code == "TS1453"
assert reference_mode_declaration.diagnostics[0].span == model.Span(start: 44, end: 47)
for text in [
  "/// <reference types=\"pkg\" resolution-mode=\"import\"/>\nfoo;\n",
  "/// <reference types=\"pkg\" resolution-mode=\"require\"/>\nfoo;\n",
  "/// <reference types='pkg' resolution-mode='import'/>\nfoo;\n",
  "/// <reference path=\"x.ts\" resolution-mode=\"esm\"/>\nfoo;\n",
  "/// <reference lib=\"dom\" resolution-mode=\"esm\"/>\nfoo;\n",
  "/// <reference no-default-lib=\"true\" types=\"pkg\" resolution-mode=\"esm\"/>\nfoo;\n",
  "/// <reference types=\"pkg\" resolution-mode=esm/>\nfoo;\n",
] {
  let quiet = parse(text)
  assert quiet.diagnostics.is_empty(), text
}

## An invalid reference directive reports at its comment.
let invalid_reference = parse("/// <reference path=\"missingquote.ts />\nclass C {\n}\n")
assert invalid_reference.statements.is_empty() and invalid_reference.diagnostics.len() == 1
assert invalid_reference.diagnostics[0].code == "TS1084" and invalid_reference.diagnostics[0].message == "Invalid 'reference' directive syntax."
assert invalid_reference.diagnostics[0].span == model.Span(start: 0, end: 39)
let invalid_reference_key = parse("/// <reference foo=\"bar\" />\nclass C {}\n")
assert invalid_reference_key.diagnostics[0].code == "TS1084" and invalid_reference_key.diagnostics[0].span == model.Span(start: 0, end: 27)
let invalid_reference_unquoted = parse("/// <reference path=a />\nclass C {}\n")
assert invalid_reference_unquoted.diagnostics[0].code == "TS1084" and invalid_reference_unquoted.diagnostics[0].span == model.Span(start: 0, end: 24)
let invalid_reference_empty = parse("/// <reference />\nclass C {}\n")
assert invalid_reference_empty.diagnostics[0].code == "TS1084" and invalid_reference_empty.diagnostics[0].span == model.Span(start: 0, end: 17)
let invalid_reference_false = parse("/// <reference no-default-lib=\"false\"/>\nclass C {}\n")
assert invalid_reference_false.diagnostics[0].code == "TS1084" and invalid_reference_false.diagnostics[0].span == model.Span(start: 0, end: 39)
let invalid_reference_mode = parse("/// <reference resolution-mode=\"import\" />\nclass C {}\n")
assert invalid_reference_mode.diagnostics[0].code == "TS1084" and invalid_reference_mode.diagnostics[0].span == model.Span(start: 0, end: 42)
let invalid_reference_after_comment = parse("// plain comment\n/// <reference />\nconst a = 1;\n")
assert invalid_reference_after_comment.diagnostics[0].code == "TS1084" and invalid_reference_after_comment.diagnostics[0].span == model.Span(start: 17, end: 34)
let invalid_reference_preserve = parse("/// <reference preserve=\"true\"/>\nconst a = 1;\n")
assert invalid_reference_preserve.diagnostics[0].code == "TS1084" and invalid_reference_preserve.diagnostics[0].span == model.Span(start: 0, end: 32)
let invalid_reference_declaration = declaration_file("/// <reference />\ndeclare const a: number;\n")
assert invalid_reference_declaration.diagnostics[0].code == "TS1084" and invalid_reference_declaration.diagnostics[0].span == model.Span(start: 0, end: 17)
for text in [
  "/// <reference path=\"x\"\nconst a = 1;\n",
  "/// <reference path=\"a.ts\" preserve=\"true\"/>\nconst a = 1;\n",
  "/// <reference no-default-lib=\"true\"/>\nconst a = 1;\n",
  "const a = 1;\n/// <reference />\n",
  "//// <reference />\nconst a = 1;\n",
  "/// <reference types=\"a\" types= />\nconst a = 1;\n",
  "///<reference path=\"a.ts\" foo=bar />\nconst a = 1;\n",
  "/* block */\n/// <reference path=\"x\"\nconst a = 1;\n",
  "/// <reference PATH=\"a.ts\" />\nconst a = 1;\n",
] {
  let quiet = parse(text)
  assert quiet.diagnostics.is_empty(), text
}

## A leading byte-order mark shifts byte offsets but takes no column, as tsc strips it.
let bom_directive = parse("\u{feff}/// <reference />\nvar x = 1;")
assert bom_directive.statements.is_empty() and bom_directive.diagnostics.len() == 1
assert bom_directive.diagnostics[0].code == "TS1084" and bom_directive.diagnostics[0].span == model.Span(start: 3, end: 20)
let bom_directive_at = locations.locate(bom_directive.source.text, bom_directive.diagnostics[0].span) ?? locations.origin
assert bom_directive_at.offset == 3 and bom_directive_at.line == 0 and bom_directive_at.column == 0
let bom_self = parser.parse(model.Source(id: model.FileId(0), name: "t.ts", text: "\u{feff}/// <reference path=\"t.ts\" />\n"))
assert bom_self.diagnostics.len() == 1 and bom_self.diagnostics[0].code == "TS1006" and bom_self.diagnostics[0].span == model.Span(start: 24, end: 28)
let bom_self_at = locations.locate(bom_self.source.text, bom_self.diagnostics[0].span) ?? locations.origin
assert bom_self_at.offset == 24 and bom_self_at.line == 0 and bom_self_at.column == 21
let bom_expression = parse("\u{feff}1 + ;\n")
assert bom_expression.diagnostics[0].code == "TS1109" and bom_expression.diagnostics[0].span == model.Span(start: 7, end: 8)
let bom_expression_at = locations.locate(bom_expression.source.text, bom_expression.diagnostics[0].span) ?? locations.origin
assert bom_expression_at.line == 0 and bom_expression_at.column == 4
let bom_import = parse("\u{feff}import 10;\n")
assert bom_import.diagnostics[0].code == "TS1128" and bom_import.diagnostics[0].span == model.Span(start: 3, end: 9)
let bom_import_at = locations.locate(bom_import.source.text, bom_import.diagnostics[0].span) ?? locations.origin
assert bom_import_at.line == 0 and bom_import_at.column == 0
let bom_second_line = parse("\u{feff}var a = 1;\nvar b = ;\n")
assert bom_second_line.diagnostics[0].code == "TS1109" and bom_second_line.diagnostics[0].span == model.Span(start: 22, end: 23)
let bom_second_line_at = locations.locate(bom_second_line.source.text, bom_second_line.diagnostics[0].span) ?? locations.origin
assert bom_second_line_at.line == 1 and bom_second_line_at.column == 8
let plain_expression = parse("1 + ;\n")
assert plain_expression.diagnostics[0].span == model.Span(start: 4, end: 5)
let plain_expression_at = locations.locate(plain_expression.source.text, plain_expression.diagnostics[0].span) ?? locations.origin
assert plain_expression_at.line == 0 and plain_expression_at.column == 4

## A typed parenthesized parameter list that is not an arrow reports the missing arrow at the next token.
let typed_paren_property = parse("var v = (x: any).y;\n")
assert typed_paren_property.statements.is_empty() and typed_paren_property.diagnostics.len() == 1
assert typed_paren_property.diagnostics[0].code == "TS1005" and typed_paren_property.diagnostics[0].message == "'=>' expected."
assert typed_paren_property.diagnostics[0].span == model.Span(start: 16, end: 17)
let typed_paren_plus = parse("var v = (x: any) + 1;\n")
assert typed_paren_plus.diagnostics[0].code == "TS1005" and typed_paren_plus.diagnostics[0].span == model.Span(start: 17, end: 18)
let typed_paren_semicolon = parse("var v = (x: any);\n")
assert typed_paren_semicolon.diagnostics[0].code == "TS1005" and typed_paren_semicolon.diagnostics[0].span == model.Span(start: 16, end: 17)
let typed_paren_bracket = parse("var v = (x: any)[0];\n")
assert typed_paren_bracket.diagnostics[0].code == "TS1005" and typed_paren_bracket.diagnostics[0].span == model.Span(start: 16, end: 17)
let typed_paren_conditional = parse("var v = (x: any) ? 1 : 2;\n")
assert typed_paren_conditional.diagnostics[0].code == "TS1005" and typed_paren_conditional.diagnostics[0].span == model.Span(start: 17, end: 18)
let typed_paren_return = parse("var v = (x: any): number;\n")
assert typed_paren_return.diagnostics[0].code == "TS1005" and typed_paren_return.diagnostics[0].span == model.Span(start: 24, end: 25)
let typed_paren_optional = parse("var v = (x?: any).y;\n")
assert typed_paren_optional.diagnostics[0].code == "TS1005" and typed_paren_optional.diagnostics[0].span == model.Span(start: 17, end: 18)
let typed_paren_this = parse("var v = (this: any).x;\n")
assert typed_paren_this.diagnostics[0].code == "TS1005" and typed_paren_this.diagnostics[0].span == model.Span(start: 19, end: 20)
let typed_paren_double_colon = parse("var v = (x: any: number);\n")
assert typed_paren_double_colon.diagnostics[0].code == "TS1005" and typed_paren_double_colon.diagnostics[0].message == "',' expected."
assert typed_paren_double_colon.diagnostics[0].span == model.Span(start: 15, end: 16)
let typed_paren_trailing = parse("var v = (x: any,);\n")
assert typed_paren_trailing.diagnostics[0].code == "TS1005" and typed_paren_trailing.diagnostics[0].span == model.Span(start: 17, end: 18)
let typed_paren_pair = parse("var v = (x: any, y: any).z;\n")
assert typed_paren_pair.diagnostics[0].code == "TS1005" and typed_paren_pair.diagnostics[0].span == model.Span(start: 24, end: 25)
let typed_paren_argument = parse("f((x: any).y);\n")
assert typed_paren_argument.diagnostics[0].code == "TS1005" and typed_paren_argument.diagnostics[0].span == model.Span(start: 10, end: 11)
let typed_paren_default_argument = parse("function f(a = (x: any).y) {}\n")
assert typed_paren_default_argument.diagnostics[0].code == "TS1005" and typed_paren_default_argument.diagnostics[0].span == model.Span(start: 23, end: 24)
let typed_paren_bang = parse("var v = (x: any)!\n")
assert typed_paren_bang.diagnostics[0].code == "TS1005" and typed_paren_bang.diagnostics[0].span == model.Span(start: 16, end: 17)
let typed_paren_missing_return = parse("var v = (x: any): ;\n")
assert typed_paren_missing_return.diagnostics[0].code == "TS1110" and typed_paren_missing_return.diagnostics[0].span == model.Span(start: 18, end: 19)
let typed_paren_unclosed_arrow = parse("(a:number => { }\n")
assert typed_paren_unclosed_arrow.diagnostics[0].code == "TS1005" and typed_paren_unclosed_arrow.diagnostics[0].span == model.Span(start: 10, end: 11)
let typed_paren_unclosed_arrow_value = parse("(a: number => 1)\n")
assert typed_paren_unclosed_arrow_value.diagnostics[0].code == "TS1005" and typed_paren_unclosed_arrow_value.diagnostics[0].span == model.Span(start: 11, end: 12)
let typed_paren_default_brace = parse("(a: number = 1 { }\n")
assert typed_paren_default_brace.diagnostics[0].code == "TS1005" and typed_paren_default_brace.diagnostics[0].span == model.Span(start: 15, end: 16)
let typed_paren_second_arrow = parse("(a: number, b => { }\n")
assert typed_paren_second_arrow.diagnostics[0].code == "TS1005" and typed_paren_second_arrow.diagnostics[0].span == model.Span(start: 14, end: 15)
let typed_function_unclosed_arrow = parse("function f(a: number => 1) {}\n")
assert typed_function_unclosed_arrow.diagnostics[0].code == "TS1005" and typed_function_unclosed_arrow.diagnostics[0].span == model.Span(start: 21, end: 22)
let function_arrow_param = parse("function f(a=> 1) {}\n")
assert function_arrow_param.diagnostics[0].code == "TS1005" and function_arrow_param.diagnostics[0].span == model.Span(start: 12, end: 13)
let spaced_arrow_initializer = parse("var f = (a= > 1);\n")
assert spaced_arrow_initializer.diagnostics[0].code == "TS1109" and spaced_arrow_initializer.diagnostics[0].span == model.Span(start: 12, end: 13)

## A type assertion cannot start a decorator expression.
let decorator_assertion = parse("@<T> class C {}\n")
assert decorator_assertion.statements.is_empty() and decorator_assertion.diagnostics.len() == 1
assert decorator_assertion.diagnostics[0].code == "TS1109" and decorator_assertion.diagnostics[0].message == "Expression expected."
assert decorator_assertion.diagnostics[0].span == model.Span(start: 1, end: 2)
let decorator_angle_operand = parse("@<T>x class C {}\n")
assert decorator_angle_operand.diagnostics[0].code == "TS1109" and decorator_angle_operand.diagnostics[0].span == model.Span(start: 1, end: 2)
let decorator_angle_bracket = parse("@<[x] class C {}\n")
assert decorator_angle_bracket.diagnostics[0].code == "TS1109" and decorator_angle_bracket.diagnostics[0].span == model.Span(start: 1, end: 2)
let decorator_angle_unmatched = parse("@<[[import(obju2c77,\n")
assert decorator_angle_unmatched.diagnostics[0].code == "TS1109" and decorator_angle_unmatched.diagnostics[0].span == model.Span(start: 1, end: 2)
let decorator_angle_member = parse("class C { @<T> m() {} }\n")
assert decorator_angle_member.diagnostics[0].code == "TS1109" and decorator_angle_member.diagnostics[0].span == model.Span(start: 11, end: 12)
let decorator_angle_export = parse("@<T> export class C {}\n")
assert decorator_angle_export.diagnostics[0].code == "TS1109" and decorator_angle_export.diagnostics[0].span == model.Span(start: 1, end: 2)
let decorator_instantiation = parse("@dec<T>.x() class C {}\n")
assert decorator_instantiation.diagnostics[0].code == "TS1477" and decorator_instantiation.diagnostics[0].span == model.Span(start: 4, end: 7)
for text in [
  "@dec class C {}\n",
  "@dec() class C {}\n",
  "@dec<T>() class C {}\n",
  "@foo(<T>x) class C {}\n",
  "@(<T>x) class C {}\n",
  "@(dec) class C {}\n",
] {
  let quiet = parse(text)
  assert quiet.diagnostics.is_empty(), text
}
let typed_paren_second = parse("var v = (x: any) => x;\nvar w = (y: any).z;\n")
assert typed_paren_second.diagnostics[0].code == "TS1005" and typed_paren_second.diagnostics[0].span == model.Span(start: 39, end: 40)
for text in [
  "var v = (x: any) => 1;\n",
  "var v = (x: any, y: any) => 1;\n",
  "var v = (x: any): number => 1;\n",
  "var v = (x?, y?) => 1;\n",
  "var v = (x) => 1;\n",
  "var v = (x) + 1;\n",
  "var v = (x = 1) + 2;\n",
  "var v = (x = 1).y;\n",
  "var v = (a ? b : c);\n",
  "var v = (a, b) + 1;\n",
  "var v = (a, b) => 1;\n",
  "function f(a = () => 1) {}\n",
  "var f = (a: number = b => 1) => a;\n",
  "var f = (a? : number) => a;\n",
  "function f(...a: number[]) {}\n",
  "const f = <T>(x: T) => x;\n",
] {
  let quiet = parse(text)
  assert quiet.diagnostics.is_empty(), text
}

## Invalid namespace and module declaration names.
let reserved_namespace = parse("declare namespace debugger {}\n")
assert reserved_namespace.statements.is_empty() and reserved_namespace.diagnostics.len() == 1
assert reserved_namespace.diagnostics[0].code == "TS2819" and reserved_namespace.diagnostics[0].message == "Namespace name cannot be 'debugger'."
assert reserved_namespace.diagnostics[0].span == model.Span(start: 18, end: 26)
let dotted_namespace = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "declare namespace chrome.debugger {\n    declare var tabId: number;\n}\n"), checking: true)
assert dotted_namespace.diagnostics.is_empty() and dotted_namespace.checks.len() == 1 and dotted_namespace.checks[0].code == "TS1038" and !dotted_namespace.statements.is_empty()
let operator_namespace = parse("module in {}\n")
assert operator_namespace.diagnostics.is_empty() and !operator_namespace.statements.is_empty()
## An operator word after declare names an expression, not a module, so declare ends as its own statement.
let declared_module_in = parse("declare module in {}\n")
assert declared_module_in.diagnostics.is_empty() and declared_module_in.statements.len() == 2
if let Ok(output) = printer.emit(declared_module_in, false) { assert output.code == "\"use strict\";\ndeclare;\nmodule in {};" } else { assert false }
let declared_namespace_in = parse("declare namespace in {}\n")
assert declared_namespace_in.diagnostics.is_empty() and declared_namespace_in.statements.len() == 2
if let Ok(output) = printer.emit(declared_namespace_in, false) { assert output.code == "\"use strict\";\ndeclare;\nnamespace in {};" } else { assert false }
let declared_module_instanceof = parse("declare module instanceof {}\n")
assert declared_module_instanceof.diagnostics.is_empty() and declared_module_instanceof.statements.len() == 2
if let Ok(output) = printer.emit(declared_module_instanceof, false) { assert output.code == "\"use strict\";\ndeclare;\nmodule instanceof {};" } else { assert false }
let declared_namespace_instanceof = parse("declare namespace instanceof {}\n")
assert declared_namespace_instanceof.diagnostics.is_empty() and declared_namespace_instanceof.statements.len() == 2
if let Ok(output) = printer.emit(declared_namespace_instanceof, false) { assert output.code == "\"use strict\";\ndeclare;\nnamespace instanceof {};" } else { assert false }
let declared_identifier = parse("declare x;\n")
assert declared_identifier.diagnostics.is_empty() and declared_identifier.statements.len() == 2
if let Ok(output) = printer.emit(declared_identifier, false) { assert output.code == "\"use strict\";\ndeclare;\nx;" } else { assert false }
let declared_module_number = parse("declare module 1 {}\n")
assert declared_module_number.statements.is_empty() and declared_module_number.diagnostics.len() == 1
assert declared_module_number.diagnostics[0].code == "TS2819" and declared_module_number.diagnostics[0].span == model.Span(start: 15, end: 16)
let declared_module_anonymous = parse("declare module { }\n")
assert declared_module_anonymous.statements.is_empty() and declared_module_anonymous.diagnostics.len() == 1
assert declared_module_anonymous.diagnostics[0].code == "TS1437" and declared_module_anonymous.diagnostics[0].span == model.Span(start: 15, end: 16)
let template_module = parse("declare module `M1` {\n}\n")
assert template_module.statements.is_empty() and template_module.diagnostics.len() == 1
assert template_module.diagnostics[0].code == "TS1443" and template_module.diagnostics[0].message == "Module declaration names may only use ' or \" quoted strings."
assert template_module.diagnostics[0].span == model.Span(start: 15, end: 19)

## Decorator placement diagnostics.
let decorated_this_parameter = parse("class C {\n    method(@dec this: C) {}\n}\n")
assert decorated_this_parameter.diagnostics.len() == 1
assert decorated_this_parameter.diagnostics[0].code == "TS1433" and decorated_this_parameter.diagnostics[0].span == model.Span(start: 21, end: 25)
let decorated_later_this = parse("function f(this: any, @dec this: any) {}\n")
assert decorated_later_this.diagnostics.len() == 1
assert decorated_later_this.diagnostics[0].code == "TS1433" and decorated_later_this.diagnostics[0].span == model.Span(start: 21, end: 26)
let decorated_spaced_this = parse("function f(  @dec this: any) {}\n")
assert decorated_spaced_this.diagnostics.len() == 1
assert decorated_spaced_this.diagnostics[0].code == "TS1433" and decorated_spaced_this.diagnostics[0].span == model.Span(start: 11, end: 17)
let modified_later_this = parse("class C { constructor(this: any, private this: any) {} }\n")
assert modified_later_this.diagnostics.len() == 1
assert modified_later_this.diagnostics[0].code == "TS1433" and modified_later_this.diagnostics[0].span.start == 32
let decorated_await = parse("@dec\nawait 1\n")
assert decorated_await.diagnostics.len() == 1 and decorated_await.diagnostics[0].code == "TS1146" and decorated_await.diagnostics[0].span == model.Span(start: 4, end: 5)
let decorated_using = parse("@dec\nusing 1\n")
assert decorated_using.diagnostics.len() == 1 and decorated_using.diagnostics[0].code == "TS1134" and decorated_using.diagnostics[0].span == model.Span(start: 11, end: 12)
let decorated_using_name = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "@dec\nusing x = 1;\n"), checking: true)
assert decorated_using_name.diagnostics.is_empty() and decorated_using_name.checks.len() == 1 and decorated_using_name.checks[0].code == "TS1206" and !decorated_using_name.statements.is_empty()
let exported_abstract_decorator = parse("export abstract @dec class C14 {}\n")
assert exported_abstract_decorator.diagnostics.len() == 1 and exported_abstract_decorator.diagnostics[0].code == "TS1128" and exported_abstract_decorator.diagnostics[0].span == model.Span(start: 0, end: 6)
let exported_default_abstract_decorator = parse("export default abstract @dec class C15 {}\n")
assert exported_default_abstract_decorator.diagnostics.len() == 1 and exported_default_abstract_decorator.diagnostics[0].code == "TS1005" and exported_default_abstract_decorator.diagnostics[0].span == model.Span(start: 24, end: 25)

## Invalid assignment and import expression diagnostics.
let get_set_generator = parse("class A {\n    get\n    *x() {}\n}\n")
assert get_set_generator.diagnostics.is_empty() and !get_set_generator.statements.is_empty()
let invalid_binary_assignment = parse("function f() { a + b = 1; }\n")
assert invalid_binary_assignment.diagnostics.len() == 1
assert invalid_binary_assignment.diagnostics[0].code == "TS1005" and invalid_binary_assignment.diagnostics[0].message == "';' expected."
assert invalid_binary_assignment.diagnostics[0].span == model.Span(start: 21, end: 22)
let constructed_import = parse("new import.source(\"./a.js\");\n")
assert constructed_import.diagnostics.len() == 1 and constructed_import.diagnostics[0].code == "TS1109" and constructed_import.diagnostics[0].span == model.Span(start: 4, end: 10)
let import_object_expression = parse("var x = import { foo } from './0';\n")
assert import_object_expression.diagnostics.len() == 1 and import_object_expression.diagnostics[0].code == "TS1109" and import_object_expression.diagnostics[0].span == model.Span(start: 8, end: 14)
let exported_unknown_name = parse("export defer * as ns from \"a\";\n")
assert exported_unknown_name.diagnostics.len() == 1 and exported_unknown_name.diagnostics[0].code == "TS1128" and exported_unknown_name.diagnostics[0].span == model.Span(start: 0, end: 6)
let export_modifier_on_declaration = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "export\nexport {};\n"), checking: true)
assert export_modifier_on_declaration.diagnostics.is_empty() and export_modifier_on_declaration.checks.len() == 1
assert export_modifier_on_declaration.checks[0].code == "TS1193" and export_modifier_on_declaration.checks[0].span == model.Span(start: 0, end: 6)
let export_modifier_on_class = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "export\nexport class C {}\n"), checking: true)
assert export_modifier_on_class.checks[0].code == "TS1030" and export_modifier_on_class.checks[0].span == model.Span(start: 7, end: 13)
let reserved_import_alias = parse("import { type import } from \"./mod.js\";\n")
assert reserved_import_alias.diagnostics.len() == 1 and reserved_import_alias.diagnostics[0].code == "TS1003" and reserved_import_alias.diagnostics[0].span == model.Span(start: 14, end: 20)
let ambient_modified_export = parser.parse(model.Source(id: model.FileId(0), name: "err3.d.ts", text: "static export as namespace oo1;\npublic export as namespace oo3;\nconst export as namespace oo4;\n"), checking: true)
assert ambient_modified_export.diagnostics.len() == 1 and ambient_modified_export.diagnostics[0].code == "TS1389"
assert ambient_modified_export.diagnostics[0].span == model.Span(start: 70, end: 76)

## Assignment LHS statements follow tsc: reserved words parse as expressions, super needs a call or member access, and an own-line arrow or block followed by '=' is TS2809.
let this_assignment = parse("var value: any;\nthis = value;\n")
assert this_assignment.diagnostics.is_empty() and this_assignment.statements.len() == 2
let null_assignment = parse("var value: any;\nnull = value;\n")
assert null_assignment.diagnostics.len() == 1 and null_assignment.diagnostics[0].code == "TS2364" and null_assignment.diagnostics[0].span == model.Span(start: 16, end: 20)
let super_assignment = parse("var value: any;\nclass D extends C {\n    constructor() { super(); super = value; }\n}\n")
assert super_assignment.diagnostics.len() == 1 and super_assignment.diagnostics[0].code == "TS1034" and super_assignment.diagnostics[0].span == model.Span(start: 71, end: 72)
let arrow_assignment = parse("var value: any;\n() => { } = value;\n")
assert arrow_assignment.diagnostics.len() == 1 and arrow_assignment.diagnostics[0].code == "TS2809" and arrow_assignment.diagnostics[0].span == model.Span(start: 26, end: 27)
let function_assignment = parse("var value: any;\nfunction bar() { } = value;\n")
assert function_assignment.diagnostics.len() == 1 and function_assignment.diagnostics[0].code == "TS2809" and function_assignment.diagnostics[0].span == model.Span(start: 35, end: 36)
let block_assignment = parse("var value: any;\n{ a: 0} = value;\n")
assert block_assignment.diagnostics.len() == 1 and block_assignment.diagnostics[0].code == "TS2809" and block_assignment.diagnostics[0].span == model.Span(start: 24, end: 25)
let array_assignment = parse("var value: any;\n['', ''] = value;\n")
assert array_assignment.diagnostics.is_empty() and array_assignment.statements.len() == 2

## '=' after a block, loop, try, with, labeled statement, function declaration or arrow expression is TS2809, while after a class, enum, namespace, interface, switch or do-while it is TS1128 and after a type alias TS1005, at top level and inside functions alike.
type AssignmentEnd = {source: Str, code: Str, start: Int}
for row in [
  AssignmentEnd(source: "if (true) {} = 1;\n", code: "TS2809", start: 13),
  AssignmentEnd(source: "while (false) {} = 1;\n", code: "TS2809", start: 17),
  AssignmentEnd(source: "for (;;) {} = 1;\n", code: "TS2809", start: 12),
  AssignmentEnd(source: "for (const x of []) {} = 1;\n", code: "TS2809", start: 23),
  AssignmentEnd(source: "try {} catch {} = 1;\n", code: "TS2809", start: 16),
  AssignmentEnd(source: "try {} finally {} = 1;\n", code: "TS2809", start: 18),
  AssignmentEnd(source: "with (o) {} = 1;\n", code: "TS2809", start: 12),
  AssignmentEnd(source: "lbl: {} = 1;\n", code: "TS2809", start: 8),
  AssignmentEnd(source: "function f() {} = 1;\n", code: "TS2809", start: 16),
  AssignmentEnd(source: "function* g() {} = 1;\n", code: "TS2809", start: 17),
  AssignmentEnd(source: "async function f() {} = 1;\n", code: "TS2809", start: 22),
  AssignmentEnd(source: "() => {} = 1;\n", code: "TS2809", start: 9),
  AssignmentEnd(source: "async () => {} = 1;\n", code: "TS2809", start: 15),
  AssignmentEnd(source: "function outer() { if (true) {} = 1; }\n", code: "TS2809", start: 32),
  AssignmentEnd(source: "function outer() { function f() {} = 1; }\n", code: "TS2809", start: 35),
  AssignmentEnd(source: "function outer() { lbl: {} = 1; }\n", code: "TS2809", start: 27),
  AssignmentEnd(source: "function outer() { try {} catch {} = 1; }\n", code: "TS2809", start: 35),
  AssignmentEnd(source: "function outer() { for (const x of []) {} = 1; }\n", code: "TS2809", start: 42),
  AssignmentEnd(source: "function outer() { {} = 1; }\n", code: "TS2809", start: 22),
  AssignmentEnd(source: "function outer() { { a: 0} = value; }\n", code: "TS2809", start: 27),
  AssignmentEnd(source: "function outer() { () => {} = 1; }\n", code: "TS2809", start: 28),
  AssignmentEnd(source: "class C {} = 1;\n", code: "TS1128", start: 11),
  AssignmentEnd(source: "abstract class C {} = 1;\n", code: "TS1128", start: 20),
  AssignmentEnd(source: "declare class C {} = 1;\n", code: "TS1128", start: 19),
  AssignmentEnd(source: "enum E {} = 1;\n", code: "TS1128", start: 10),
  AssignmentEnd(source: "const enum E {} = 1;\n", code: "TS1128", start: 16),
  AssignmentEnd(source: "namespace N {} = 1;\n", code: "TS1128", start: 15),
  AssignmentEnd(source: "module N {} = 1;\n", code: "TS1128", start: 12),
  AssignmentEnd(source: "interface I {} = 1;\n", code: "TS1128", start: 15),
  AssignmentEnd(source: "interface I extends J {} = 1;\n", code: "TS1128", start: 25),
  AssignmentEnd(source: "switch (x) {} = 1;\n", code: "TS1128", start: 14),
  AssignmentEnd(source: "do {} while (false) = 1;\n", code: "TS1128", start: 20),
  AssignmentEnd(source: "class C {}\n= 1;\n", code: "TS1128", start: 11),
  AssignmentEnd(source: "{}; = 1;\n", code: "TS1128", start: 4),
  AssignmentEnd(source: "function outer() { class C {} = 1; }\n", code: "TS1128", start: 30),
  AssignmentEnd(source: "function outer() { switch (x) {} = 1; }\n", code: "TS1128", start: 33),
  AssignmentEnd(source: "function outer() { enum E {} = 1; }\n", code: "TS1128", start: 29),
  AssignmentEnd(source: "function outer() { do {} while (false) = 1; }\n", code: "TS1128", start: 39),
  AssignmentEnd(source: "type T = {} = 1;\n", code: "TS1005", start: 12),
  AssignmentEnd(source: "function outer() { type T = {} = 1; }\n", code: "TS1005", start: 31),
] {
  let outcome = parse(row.source)
  assert outcome.statements.is_empty() and outcome.diagnostics.len() == 1, row.source
  assert outcome.diagnostics[0].code == row.code and outcome.diagnostics[0].span.start == row.start, row.source
}
let assignment_type_error = parse("type T = {} = 1;\n")
assert assignment_type_error.diagnostics[0].message == "';' expected." and assignment_type_error.diagnostics[0].span == model.Span(start: 12, end: 13)

## An async arrow whose parameter default is an await arrow reports TS1109 at that arrow, and re-reads as a call only in a script variable declaration initializer, where the trailing annotation reports TS1005 at the colon.
let async_arrow_await_parameter = parse("var foo = async (a = await => await): Promise<void> => {\n}\n")
assert async_arrow_await_parameter.statements.is_empty() and async_arrow_await_parameter.diagnostics.len() == 1
assert async_arrow_await_parameter.diagnostics[0].code == "TS1005" and async_arrow_await_parameter.diagnostics[0].message == "',' expected."
assert async_arrow_await_parameter.diagnostics[0].span == model.Span(start: 36, end: 37)
let async_arrow_identifier_parameter = parse("var foo = async (a = x => x): Promise<void> => {\n}\n")
assert async_arrow_identifier_parameter.diagnostics.is_empty() and !async_arrow_identifier_parameter.statements.is_empty()
let async_body_await_arrow = parse("async function f() { await => await; }\n")
assert async_body_await_arrow.diagnostics.len() == 1 and async_body_await_arrow.diagnostics[0].code == "TS1109" and async_body_await_arrow.diagnostics[0].span == model.Span(start: 27, end: 28)
type AwaitArrowError = {source: Str, code: Str, start: Int}
for row in [
  AwaitArrowError(source: "async (a = await => await): Promise<void> => {};\n", code: "TS1109", start: 17),
  AwaitArrowError(source: "x = async (a = await => await): Promise<void> => {};\n", code: "TS1109", start: 21),
  AwaitArrowError(source: "function g() { return async (a = await => await): Promise<void> => {}; }\n", code: "TS1109", start: 39),
  AwaitArrowError(source: "f(async (a = await => await): Promise<void> => {});\n", code: "TS1109", start: 19),
  AwaitArrowError(source: "(async (a = await => await): Promise<void> => {});\n", code: "TS1109", start: 18),
  AwaitArrowError(source: "[async (a = await => await): Promise<void> => {}];\n", code: "TS1109", start: 18),
  AwaitArrowError(source: "async function h() { var foo = async (a = await => await): Promise<void> => {}; }\n", code: "TS1109", start: 48),
  AwaitArrowError(source: "function h() { var foo = async (a = await => await): Promise<void> => {}; }\n", code: "TS1005", start: 51),
  AwaitArrowError(source: "var o = { k: async (a = await => await): Promise<void> => {} };\n", code: "TS1005", start: 39),
  AwaitArrowError(source: "var foo = async (a = await => await) => {};\n", code: "TS1005", start: 37),
  AwaitArrowError(source: "var o = { k: async (a = await => await): Promise<void> => {} };\nexport {};\n", code: "TS1109", start: 30),
  AwaitArrowError(source: "class C { p = async (a = await => await): Promise<void> => {}; }\n", code: "TS1109", start: 31),
  AwaitArrowError(source: "function g(p = async (a = await => await): Promise<void> => {}) {}\n", code: "TS1109", start: 32),
] {
  let outcome = parse(row.source)
  assert outcome.statements.is_empty() and outcome.diagnostics.len() == 1, row.source
  assert outcome.diagnostics[0].code == row.code and outcome.diagnostics[0].span.start == row.start, row.source
}
let async_arrow_script_var = parse("var foo = async (a = await => await): Promise<void> => {};\n")
assert async_arrow_script_var.diagnostics.len() == 1 and async_arrow_script_var.diagnostics[0].code == "TS1005"
assert async_arrow_script_var.diagnostics[0].message == "',' expected." and async_arrow_script_var.diagnostics[0].span == model.Span(start: 36, end: 37)
let async_arrow_script_var_nocolon = parse("var foo = async (a = await => await) => {};\n")
assert async_arrow_script_var_nocolon.diagnostics[0].code == "TS1005" and async_arrow_script_var_nocolon.diagnostics[0].message == "';' expected."
assert async_arrow_script_var_nocolon.diagnostics[0].span == model.Span(start: 37, end: 38)
let call_assignment = parse("var value: any;\nfoo() = value;\n")
assert call_assignment.diagnostics.len() == 1 and call_assignment.diagnostics[0].code == "TS2364" and call_assignment.diagnostics[0].span == model.Span(start: 16, end: 21)

## An export in a namespace body whose next token cannot start a declaration reports TS1128 at the export keyword.
let namespace_export_valid = parse("declare namespace M {\n    export class C {}\n    export abstract class D {}\n    export interface I {}\n    export type T = number;\n    export namespace N {}\n    export let x: number;\n    export const enum E { A }\n    export function f(): void;\n    export import q = Other.y;\n}\n")
assert namespace_export_valid.diagnostics.is_empty() and namespace_export_valid.statements.len() == 1
let namespace_export_valid_body = parse("namespace M {\n    export class C {}\n    export abstract class D {}\n    export interface I {}\n    export type T = number;\n    export namespace N {}\n    export let x: number;\n    export enum E { A }\n    export function f() {}\n    export import q = Other.y;\n}\n")
assert namespace_export_valid_body.diagnostics.is_empty() and namespace_export_valid_body.statements.len() == 1
type ExportKeywordError = {source: Str, code: Str, start: Int, end: Int}
for row in [
  ExportKeywordError(source: "declare namespace M {\n    export extension class C {}\n}\n", code: "TS1128", start: 26, end: 32),
  ExportKeywordError(source: "namespace M {\n    export extension class C {}\n}\n", code: "TS1128", start: 18, end: 24),
  ExportKeywordError(source: "declare module \"m\" {\n    export extension class C {}\n}\n", code: "TS1128", start: 25, end: 31),
  ExportKeywordError(source: "declare global {\n    export extension class C {}\n}\n", code: "TS1128", start: 21, end: 27),
  ExportKeywordError(source: "declare namespace M {\n    export foo;\n}\n", code: "TS1128", start: 26, end: 32),
  ExportKeywordError(source: "declare namespace M {\n    export 1;\n}\n", code: "TS1128", start: 26, end: 32),
  ExportKeywordError(source: "declare namespace M {\n    export (1);\n}\n", code: "TS1128", start: 26, end: 32),
  ExportKeywordError(source: "declare namespace M {\n    export \"s\";\n}\n", code: "TS1128", start: 26, end: 32),
  ExportKeywordError(source: "declare namespace M {\n    export extension;\n}\n", code: "TS1128", start: 26, end: 32),
  ExportKeywordError(source: "namespace M {\n    export override class C {}\n}\n", code: "TS1128", start: 18, end: 24),
  ExportKeywordError(source: "declare namespace M {\n    export with class C {}\n}\n", code: "TS1128", start: 26, end: 32),
  ExportKeywordError(source: "declare namespace M {\n    export\n}\n", code: "TS1128", start: 26, end: 32),
  ExportKeywordError(source: "namespace M {\n    export 1;\n}\n", code: "TS1128", start: 18, end: 24),
  ExportKeywordError(source: "namespace M {\n    export (1);\n}\n", code: "TS1128", start: 18, end: 24),
] {
  let outcome = parse(row.source)
  assert outcome.statements.is_empty() and outcome.diagnostics.len() == 1, row.source
  assert outcome.diagnostics[0].code == row.code and outcome.diagnostics[0].message == "Declaration or statement expected.", row.source
  assert outcome.diagnostics[0].span == model.Span(start: row.start, end: row.end), row.source
}
let namespace_export_as_namespace = parse("declare namespace M {\n    export as namespace X;\n}\n")
assert namespace_export_as_namespace.diagnostics.len() == 1 and namespace_export_as_namespace.diagnostics[0].code == "TS1316"
let namespace_export_static_class = parse("namespace M {\n    export static class C {}\n}\n")
assert namespace_export_static_class.diagnostics.len() == 1 and namespace_export_static_class.diagnostics[0].code == "TS1044"
let namespace_export_static_class_ambient = parse("declare namespace M {\n    export static class C {}\n}\n")
assert namespace_export_static_class_ambient.diagnostics[0].category == .Unsupported
let namespace_export_readonly_class = parse("declare namespace M {\n    export readonly class C {}\n}\n")
assert namespace_export_readonly_class.diagnostics[0].category == .Unsupported
let namespace_export_using = parse("declare namespace M {\n    export using x = y;\n}\n")
assert namespace_export_using.diagnostics[0].category == .Unsupported
let namespace_export_decorator = parse("declare namespace M {\n    export @dec class C {}\n}\n")
assert namespace_export_decorator.diagnostics[0].category == .Unsupported and namespace_export_decorator.diagnostics[0].span == model.Span(start: 33, end: 34)
let namespace_export_as_class = parse("declare namespace M {\n    export as class C {}\n}\n")
assert namespace_export_as_class.diagnostics[0].category == .Unsupported
let namespace_export_static_junk = parse("namespace M {\n    export static foo;\n}\n")
assert namespace_export_static_junk.diagnostics.len() == 2 and namespace_export_static_junk.diagnostics[0].code == "TS1128" and namespace_export_static_junk.diagnostics[0].span == model.Span(start: 18, end: 24)
assert namespace_export_static_junk.diagnostics[1].code == "TS1128" and namespace_export_static_junk.diagnostics[1].span == model.Span(start: 25, end: 31)
let namespace_export_readonly_member = parse("namespace N { export readonly x = 1; }\n")
assert namespace_export_readonly_member.statements.is_empty() and namespace_export_readonly_member.diagnostics.len() == 2
assert namespace_export_readonly_member.diagnostics[0].code == "TS1128" and namespace_export_readonly_member.diagnostics[0].span == model.Span(start: 14, end: 20)
let namespace_export_declare_member = parse("namespace N { export declare x: number; }\n")
assert namespace_export_declare_member.diagnostics[0].code == "TS1128" and namespace_export_declare_member.diagnostics[0].span == model.Span(start: 14, end: 20)
let class_accessor_brace = parse("class A { get { } }\nexport {};\n")
assert class_accessor_brace.statements.is_empty() and class_accessor_brace.diagnostics.len() == 1
assert class_accessor_brace.diagnostics[0].code == "TS1434" and class_accessor_brace.diagnostics[0].message == "Unexpected keyword or identifier."
assert class_accessor_brace.diagnostics[0].span == model.Span(start: 10, end: 13)
let class_member_export_class = parse("class A { export class B {} }\nexport {};\n")
assert class_member_export_class.statements.is_empty() and class_member_export_class.diagnostics.len() == 1
assert class_member_export_class.diagnostics[0].code == "TS1068" and class_member_export_class.diagnostics[0].message == "Unexpected token. A constructor, method, accessor, or property was expected."
assert class_member_export_class.diagnostics[0].span == model.Span(start: 10, end: 16)
let class_member_public_export = parse("class A { public export {} }\nexport {};\n")
assert class_member_public_export.statements.is_empty() and class_member_public_export.diagnostics.len() == 1
assert class_member_public_export.diagnostics[0].code == "TS1434" and class_member_public_export.diagnostics[0].message == "Unexpected keyword or identifier."
assert class_member_public_export.diagnostics[0].span == model.Span(start: 17, end: 23)
let export_export_default = parse("export export default 1;\n")
assert export_export_default.diagnostics.len() == 1 and export_export_default.diagnostics[0].code == "TS1120"
assert export_export_default.diagnostics[0].span == model.Span(start: 0, end: 6)
let export_public_import = parse("export public import x from \"m\";\n")
assert export_public_import.statements.is_empty() and export_public_import.diagnostics.len() == 1
assert export_public_import.diagnostics[0].code == "TS1044" and export_public_import.diagnostics[0].span == model.Span(start: 7, end: 13)
let missing_expression_equals = parse("const y = = 2;\nexport {};\n")
assert missing_expression_equals.statements.is_empty() and missing_expression_equals.diagnostics.len() == 1
assert missing_expression_equals.diagnostics[0].code == "TS1109" and missing_expression_equals.diagnostics[0].message == "Expression expected."
assert missing_expression_equals.diagnostics[0].span == model.Span(start: 10, end: 11)
let missing_expression_after_greater = parse("const y = a > ;\nexport {};\n")
assert missing_expression_after_greater.statements.is_empty() and missing_expression_after_greater.diagnostics.len() == 1
assert missing_expression_after_greater.diagnostics[0].code == "TS1109" and missing_expression_after_greater.diagnostics[0].message == "Expression expected."
assert missing_expression_after_greater.diagnostics[0].span == model.Span(start: 14, end: 15)
let assertion_without_operand = parse("const angle = <number>;1\nexport {};\n")
assert assertion_without_operand.statements.is_empty() and assertion_without_operand.diagnostics.len() == 1
assert assertion_without_operand.diagnostics[0].code == "TS1109" and assertion_without_operand.diagnostics[0].message == "Expression expected."
assert assertion_without_operand.diagnostics[0].span == model.Span(start: 22, end: 23)
let object_member_colon = parse("const o = { :a 1 };\nexport {};\n")
assert object_member_colon.statements.is_empty() and object_member_colon.diagnostics.len() == 1
assert object_member_colon.diagnostics[0].code == "TS1136" and object_member_colon.diagnostics[0].message == "Property assignment expected."
assert object_member_colon.diagnostics[0].span == model.Span(start: 12, end: 13)
let argument_equals_start = parse("f(= 1);\nexport {};\n")
assert argument_equals_start.statements.is_empty() and argument_equals_start.diagnostics.len() == 1
assert argument_equals_start.diagnostics[0].code == "TS1135" and argument_equals_start.diagnostics[0].span == model.Span(start: 2, end: 3)
let array_equals_start = parse("const x = [= 1];\nexport {};\n")
assert array_equals_start.statements.is_empty() and array_equals_start.diagnostics.len() == 1
assert array_equals_start.diagnostics[0].code == "TS1137" and array_equals_start.diagnostics[0].span == model.Span(start: 11, end: 12)

## An ambient module declaration keeps the declared shapes of its exported members for checking: functions, typed variables, classes, interfaces and type aliases, with other exported declarations opaque.
let ambient_stubs = parser.parse(model.Source(id: model.FileId(0), name: "stubs.d.ts", text: stub_text))
assert ambient_stubs.diagnostics.is_empty() and ambient_stubs.ambient_modules.len() == 2
let vitest_record = ambient_stubs.ambient_modules[0]
assert vitest_record.name == "vitest" and [item.name for item in vitest_record.exports] == ["test", "describe", "expect"]
if let .AmbientBinding(binding, target) = vitest_record.exports[0].kind {
  assert binding == .Const
  if let .ObjectType(members) = target {
    assert members.len() == 2
    if let .CallSignature(signature) = members[0] {
      assert [parameter.name for parameter in signature.parameters] == ["name", "fn"]
      assert signature.result == .NamedType(["void"], [])
    } else { assert false, "expected call signature" }
    if let .MethodSignature(name, signature) = members[1] {
      assert name == "todo" and signature.parameters.len() == 2
    } else { assert false, "expected method signature" }
  } else { assert false, "expected object type" }
} else { assert false, "expected binding" }
if let .AmbientCall(signature) = vitest_record.exports[1].kind {
  assert signature.parameters.len() == 2 and signature.result == .NamedType(["void"], [])
  if let .FunctionType(_, parameters, result) = signature.parameters[1].target {
    assert parameters.is_empty() and result == .NamedType(["void"], [])
  } else { assert false, "expected function type" }
} else { assert false, "expected call" }
if let .AmbientBinding(_, _) = vitest_record.exports[2].kind {} else { assert false, "expected binding" }
let dom_record = ambient_stubs.ambient_modules[1]
assert dom_record.name == "happy-dom" and [item.name for item in dom_record.exports] == ["Window"]
if let .AmbientShape(shape) = dom_record.exports[0].kind {
  assert shape.members.len() == 1 and shape.members[0].name == "document"
  if let .Field(target) = shape.members[0].kind { assert target == .NamedType(["any"], []) } else { assert false, "expected field" }
} else { assert false, "expected class shape" }

## Interfaces, type aliases and unmodeled exports: the first two keep their templates, enums and namespaces stay opaque, and unexported members are not recorded.
let ambient_typed = parser.parse(model.Source(id: model.FileId(0), name: "mods.d.ts", text: "declare module 'typed' {\n  export interface Item { value: string }\n  export type Pair<T = unknown> = (a: T) => void\n  interface Hidden { value: number }\n  export enum Kind { A }\n  export namespace Space { function inner(): void }\n}\n"))
assert ambient_typed.diagnostics.is_empty() and ambient_typed.ambient_modules.len() == 1
assert [item.name for item in ambient_typed.ambient_modules[0].exports] == ["Item", "Pair", "Kind", "Space"]
if let .AmbientTemplate(template) = ambient_typed.ambient_modules[0].exports[0].kind {
  assert template.parameters.is_empty() and template.members.len() == 1
} else { assert false, "expected template" }
if let .AmbientAlias(alias) = ambient_typed.ambient_modules[0].exports[1].kind {
  assert alias.type_parameters.len() == 1 and alias.type_parameters[0].name == "T"
} else { assert false, "expected alias" }
assert ambient_typed.ambient_modules[0].exports[2].kind is .AmbientUnknown
assert ambient_typed.ambient_modules[0].exports[3].kind is .AmbientUnknown

## An operator-led statement reports TS1109 or TS1128 at the operator, as tsc reports it.
type OperatorStatement = {source: Str, code: Str, start: Int, end: Int}
for row in [
  OperatorStatement(source: "* row(n: number): number { return n; }\nexport {};\n", code: "TS1109", start: 0, end: 1),
  OperatorStatement(source: "const y = 1;\n== 2;\nexport {};\n", code: "TS1109", start: 13, end: 14),
  OperatorStatement(source: ">= x;\nexport {};\n", code: "TS1109", start: 0, end: 1),
  OperatorStatement(source: "?? x;\nexport {};\n", code: "TS1109", start: 0, end: 1),
  OperatorStatement(source: "% x;\nexport {};\n", code: "TS1109", start: 0, end: 1),
  OperatorStatement(source: "&& x;\nexport {};\n", code: "TS1109", start: 0, end: 1),
  OperatorStatement(source: ", x;\nexport {};\n", code: "TS1128", start: 0, end: 1),
  OperatorStatement(source: "? x;\nexport {};\n", code: "TS1128", start: 0, end: 1),
  OperatorStatement(source: "function f() { == 1; }\nexport {};\n", code: "TS1109", start: 15, end: 16),
  OperatorStatement(source: "function f() { , x; }\nexport {};\n", code: "TS1128", start: 15, end: 16),
  OperatorStatement(source: "function f() { ? x; }\nexport {};\n", code: "TS1128", start: 15, end: 16),
  OperatorStatement(source: "function f() { = x; }\nexport {};\n", code: "TS1128", start: 15, end: 16),
] {
  let operator_statement = parse(row.source)
  assert operator_statement.statements.is_empty() and operator_statement.diagnostics.len() == 1, row.source
  assert operator_statement.diagnostics[0].code == row.code and operator_statement.diagnostics[0].span == model.Span(start: row.start, end: row.end), row.source
}

## A leading is statement reports TS1228 at is, a global identifier declaration reports TS1005 at the identifier, and an unnamed exported namespace reports TS1128 at export, as tsc reports them.
let is_statement = parse("is x = 1;\nexport {};\n")
assert is_statement.statements.is_empty() and is_statement.diagnostics.len() == 1
assert is_statement.diagnostics[0].code == "TS1228" and is_statement.diagnostics[0].message == "A type predicate is only allowed in return type position for functions and methods."
assert is_statement.diagnostics[0].span == model.Span(start: 0, end: 3)
let is_field_initializer = parse("function f() { is o = { a: 1 }; }\nexport {};\n")
assert is_field_initializer.diagnostics[0].code == "TS1228" and is_field_initializer.diagnostics[0].span == model.Span(start: 15, end: 18)
let global_declaration = parse("global total += 1;\nexport {};\n")
assert global_declaration.statements.is_empty() and global_declaration.diagnostics.len() == 1
assert global_declaration.diagnostics[0].code == "TS1005" and global_declaration.diagnostics[0].message == "';' expected."
assert global_declaration.diagnostics[0].span == model.Span(start: 7, end: 12)
let global_in_function = parse("function f() { global total += 1; }\nexport {};\n")
assert global_in_function.diagnostics[0].code == "TS1005" and global_in_function.diagnostics[0].span == model.Span(start: 22, end: 27)
let unnamed_exported_namespace = parse("export namespace { }\nexport {};\n")
assert unnamed_exported_namespace.statements.is_empty() and unnamed_exported_namespace.diagnostics.len() == 1
assert unnamed_exported_namespace.diagnostics[0].code == "TS1128" and unnamed_exported_namespace.diagnostics[0].message == "Declaration or statement expected."
assert unnamed_exported_namespace.diagnostics[0].span == model.Span(start: 0, end: 6)
let unnamed_exported_module = parse("export module { }\nexport {};\n")
assert unnamed_exported_module.diagnostics[0].code == "TS1128" and unnamed_exported_module.diagnostics[0].span == model.Span(start: 0, end: 6)

## A for statement declaration whose initializer is named of keeps a classic for head, as tsc reads it.
let for_initializer_of = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "function f() { for (let i = of; i < 3; i++) {} }\nexport {};\n"), checking: true)
assert for_initializer_of.diagnostics.is_empty() and for_initializer_of.checks.is_empty()

## An unclosed parenthesis in tsx reports TS1005 at the token where the close belongs, as tsc reports it.
let tsx_unclosed_paren = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: "const x = <div a={(a => b} />;\nexport {};\n"))
assert tsx_unclosed_paren.statements.is_empty() and tsx_unclosed_paren.diagnostics.len() == 1
assert tsx_unclosed_paren.diagnostics[0].code == "TS1005" and tsx_unclosed_paren.diagnostics[0].message == "')' expected."
assert tsx_unclosed_paren.diagnostics[0].span == model.Span(start: 25, end: 26)

## A doubled equals in a JSX attribute name position reports TS1003 at the first equals, as tsc reports it.
let jsx_attr_double_equals = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: "const x = <div id==x />;\nexport {};\n"))
assert jsx_attr_double_equals.statements.is_empty() and jsx_attr_double_equals.diagnostics.len() == 1
assert jsx_attr_double_equals.diagnostics[0].code == "TS1003" and jsx_attr_double_equals.diagnostics[0].message == "Identifier expected."
assert jsx_attr_double_equals.diagnostics[0].span == model.Span(start: 17, end: 18)

## A missing or reserved identifier after infer reports TS1003 or TS1359 at that token, as tsc reports it.
let infer_missing_name = parse("function num<T, U = infer>(a: number): void {}\nexport {};\n")
assert infer_missing_name.statements.is_empty() and infer_missing_name.diagnostics.len() == 1
assert infer_missing_name.diagnostics[0].code == "TS1003" and infer_missing_name.diagnostics[0].message == "Identifier expected."
assert infer_missing_name.diagnostics[0].span == model.Span(start: 25, end: 26)
let infer_missing_default = parse("function f<T = infer>() {}\nexport {};\n")
assert infer_missing_default.diagnostics[0].code == "TS1003" and infer_missing_default.diagnostics[0].span == model.Span(start: 20, end: 21)
let infer_reserved_name = parse("type T = infer extends number ? 1 : 2;\nexport {};\n")
assert infer_reserved_name.statements.is_empty() and infer_reserved_name.diagnostics.len() == 1
assert infer_reserved_name.diagnostics[0].code == "TS1359"
assert infer_reserved_name.diagnostics[0].message == "Identifier expected. 'extends' is a reserved word that cannot be used here."
assert infer_reserved_name.diagnostics[0].span == model.Span(start: 15, end: 22)

## An export default function whose name is not an identifier stays anonymous and reports TS1005 at that token.
let default_function_no_paren = parse("export default function\nexport {};\n")
assert default_function_no_paren.statements.is_empty() and default_function_no_paren.diagnostics.len() == 1
assert default_function_no_paren.diagnostics[0].code == "TS1005" and default_function_no_paren.diagnostics[0].message == "'(' expected."
assert default_function_no_paren.diagnostics[0].span == model.Span(start: 24, end: 30)
let default_function_reserved = parse("export default function class() {}\nexport {};\n")
assert default_function_reserved.statements.is_empty() and default_function_reserved.diagnostics.len() == 1
assert default_function_reserved.diagnostics[0].code == "TS1005" and default_function_reserved.diagnostics[0].message == "'(' expected."
assert default_function_reserved.diagnostics[0].span == model.Span(start: 24, end: 29)

## A repeated readonly modifier in a type member defers TS1030 at the second modifier, as tsc reports it.
type ReadonlyRepeat = {source: Str, start: Int}
for row in [
  ReadonlyRepeat("type T = { readonly readonly a: number };\nexport {};\n", 20),
  ReadonlyRepeat("interface I { readonly readonly a: number }\nexport {};\n", 23),
  ReadonlyRepeat("type T = { readonly readonly [K in \"a\"]?: number };\nexport {};\n", 20),
] {
  let readonly_parsed = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: row.source), checking: true)
  assert readonly_parsed.diagnostics.is_empty() and readonly_parsed.checks.len() == 1, row.source
  assert readonly_parsed.checks[0].code == "TS1030" and readonly_parsed.checks[0].message == "'readonly' modifier already seen.", row.source
  assert readonly_parsed.checks[0].span == model.Span(start: row.start, end: row.start + 8), row.source
}

## A private name escape that does not decode to an identifier start reports TS1127 at the `#`, while valid escapes stay accepted.
let bad_private_escape = parse("class Esc { #\\if = 1; }\nexport {};\n")
assert bad_private_escape.statements.is_empty() and bad_private_escape.diagnostics.len() == 1
assert bad_private_escape.diagnostics[0].code == "TS1127" and bad_private_escape.diagnostics[0].message == "Invalid character."
assert bad_private_escape.diagnostics[0].span == model.Span(start: 12, end: 13)
assert parse("class A { #\\u0061 = 1; }\nexport {};\n").diagnostics.is_empty()

## A class with a method keeps its method signature, and a class with a constructor or an extends clause stays opaque.
let ambient_classes = parser.parse(model.Source(id: model.FileId(0), name: "classes.d.ts", text: "declare module 'cls' {\n  export class Box {\n    value: number\n    read(flag: boolean): string\n  }\n  export class Made { constructor(x: number) }\n  export class Sub extends Box { }\n}\n"))
assert ambient_classes.diagnostics.is_empty() and ambient_classes.ambient_modules[0].exports.len() == 3
if let .AmbientShape(shape) = ambient_classes.ambient_modules[0].exports[0].kind {
  assert [member.name for member in shape.members] == ["value", "read"]
  if let .Method(signature) = shape.members[1].kind {
    assert signature.parameters.len() == 1 and signature.result == .NamedType(["string"], [])
  } else { assert false, "expected method" }
} else { assert false, "expected class shape" }
assert ambient_classes.ambient_modules[0].exports[1].kind is .AmbientUnknown
assert ambient_classes.ambient_modules[0].exports[2].kind is .AmbientUnknown

## A plain source records no ambient modules, and a module augmentation's members stay out of an outer declaration.
let ambient_plain = parse("const value = 1; export {};\n")
assert ambient_plain.ambient_modules.is_empty()
let ambient_global = parser.parse(model.Source(id: model.FileId(0), name: "aug.d.ts", text: "declare module 'aug' {\n  global { interface Window { value: number } }\n  export function run(): void\n}\n"))
assert ambient_global.diagnostics.is_empty() and ambient_global.ambient_modules.len() == 1
assert [item.name for item in ambient_global.ambient_modules[0].exports] == ["run"]

## A while or do-while header missing a parenthesis reports TS1005 at the offending token, as tsc reports it.
type LoopHeaderError = {source: Str, code: Str, start: Int, message: Str}
for row in [
  LoopHeaderError(source: "do { total += 1; } while (falseget;\n", code: "TS1005", start: 34, message: "')' expected."),
  LoopHeaderError(source: "do { total += 1; } while (false;)\n", code: "TS1005", start: 31, message: "')' expected."),
  LoopHeaderError(source: "do {} while x)\n", code: "TS1005", start: 12, message: "'(' expected."),
  LoopHeaderError(source: "while (x;\n", code: "TS1005", start: 8, message: "')' expected."),
  LoopHeaderError(source: "while x) {}\n", code: "TS1005", start: 6, message: "'(' expected."),
  LoopHeaderError(source: "while ;\n", code: "TS1005", start: 6, message: "'(' expected."),
  LoopHeaderError(source: "do {} while (x", code: "TS1005", start: 14, message: "')' expected."),
] {
  let header_parse = parse(row.source)
  assert header_parse.statements.is_empty() and header_parse.diagnostics.len() == 1, row.source
  assert header_parse.diagnostics[0].code == row.code and header_parse.diagnostics[0].message == row.message, row.source
  assert header_parse.diagnostics[0].span.start == row.start, row.source
}

## An export default expression followed by a token other than a semicolon on the same line reports TS1005 at that token, as tsc reports it.
type ExportDefaultError = {source: Str, code: Str, start: Int, message: Str}
for row in [
  ExportDefaultError(source: "export default Util { export const v = 1; }\n", code: "TS1005", start: 20, message: "';' expected."),
  ExportDefaultError(source: "export default require DefaultWidget { m(): void {} }\n", code: "TS1005", start: 23, message: "';' expected."),
  ExportDefaultError(source: "export default x y;\n", code: "TS1005", start: 17, message: "';' expected."),
  ExportDefaultError(source: "export default x, y;\n", code: "TS1005", start: 16, message: "';' expected."),
] {
  let export_default_parse = parse(row.source)
  assert export_default_parse.statements.is_empty() and export_default_parse.diagnostics.len() == 1, row.source
  assert export_default_parse.diagnostics[0].code == row.code and export_default_parse.diagnostics[0].message == row.message, row.source
  assert export_default_parse.diagnostics[0].span.start == row.start, row.source
}
assert parse("export default x\nfoo;\n").diagnostics.is_empty()
assert parse("export default x = 1;\n").diagnostics.is_empty()

## A type assertion whose type ends without its closing angle bracket reports TS1005 at the token where it belongs, as tsc reports it.
type TypeAssertionError = {source: Str, code: Str, start: Int}
for row in [
  TypeAssertionError(source: "const x = <number;\nexport {};\n", code: "TS1005", start: 17),
  TypeAssertionError(source: "const x = <number, 1>;\nexport {};\n", code: "TS1005", start: 17),
  TypeAssertionError(source: "const x = <number + 1>a;\nexport {};\n", code: "TS1005", start: 18),
  TypeAssertionError(source: "const x = <A<B>y;\nexport {};\n", code: "TS1005", start: 15),
  TypeAssertionError(source: "const x = <const;\nexport {};\n", code: "TS1005", start: 16),
  TypeAssertionError(source: "f(<T;\nexport {};\n", code: "TS1005", start: 4),
  TypeAssertionError(source: "const x = <number foo>bar;\nexport {};\n", code: "TS1005", start: 18),
  TypeAssertionError(source: "function f() { for (let i = 0; < n; i++) { } }\nexport {};\n", code: "TS1005", start: 34),
] {
  let assertion_parse = parse(row.source)
  assert assertion_parse.statements.is_empty() and assertion_parse.diagnostics.len() == 1, row.source
  assert assertion_parse.diagnostics[0].code == row.code and assertion_parse.diagnostics[0].message == "'>' expected.", row.source
  assert assertion_parse.diagnostics[0].span.start == row.start, row.source
}
assert parse("const x = <number>y;\nexport {};\n").diagnostics.is_empty()
assert parse("const x = <n | 1>y;\nexport {};\n").diagnostics.is_empty()
assert parse("const x = <>y;\nexport {};\n").diagnostics[0].code == "TS1110"
assert parse("const f = <T,>(x: T) => x;\nexport {};\n").diagnostics.is_empty()

## A try statement whose block is missing reports TS1005 at the offending token, as tsc reports it.
type TryBlockError = {source: Str, code: Str, start: Int}
for row in [
  TryBlockError(source: "try interface Ambient {\n}\nexport {};\n", code: "TS1005", start: 4),
  TryBlockError(source: "try x;\nexport {};\n", code: "TS1005", start: 4),
  TryBlockError(source: "try ;\nexport {};\n", code: "TS1005", start: 4),
  TryBlockError(source: "try\nexport {};\n", code: "TS1005", start: 4),
  TryBlockError(source: "function g() { try interface I {} }\nexport {};\n", code: "TS1005", start: 19),
] {
  let try_parse = parse(row.source)
  assert try_parse.statements.is_empty() and try_parse.diagnostics.len() == 1, row.source
  assert try_parse.diagnostics[0].code == row.code and try_parse.diagnostics[0].message == "'{' expected.", row.source
  assert try_parse.diagnostics[0].span.start == row.start, row.source
}
assert parse("try {} catch {}\nexport {};\n").diagnostics.is_empty()
assert parse("try {} finally {}\nexport {};\n").diagnostics.is_empty()

## An assignment operator where an argument or array element starts reports TS1135 or TS1137 at that token, as tsc reports it.
type AssignmentStartError = {source: Str, code: Str, start: Int}
for row in [
  AssignmentStartError(source: "f(+=x);\nexport {};\n", code: "TS1135", start: 2),
  AssignmentStartError(source: "f(-=x);\nexport {};\n", code: "TS1135", start: 2),
  AssignmentStartError(source: "f(*=x);\nexport {};\n", code: "TS1135", start: 2),
  AssignmentStartError(source: "f(**=x);\nexport {};\n", code: "TS1135", start: 2),
  AssignmentStartError(source: "f(%=x);\nexport {};\n", code: "TS1135", start: 2),
  AssignmentStartError(source: "f(<<=x);\nexport {};\n", code: "TS1135", start: 2),
  AssignmentStartError(source: "f(&=x);\nexport {};\n", code: "TS1135", start: 2),
  AssignmentStartError(source: "f(|=x);\nexport {};\n", code: "TS1135", start: 2),
  AssignmentStartError(source: "f(^=x);\nexport {};\n", code: "TS1135", start: 2),
  AssignmentStartError(source: "f(&&=x);\nexport {};\n", code: "TS1135", start: 2),
  AssignmentStartError(source: "f(||=x);\nexport {};\n", code: "TS1135", start: 2),
  AssignmentStartError(source: "f(x, +=y);\nexport {};\n", code: "TS1135", start: 5),
  AssignmentStartError(source: "total (+=x, 1);\nexport {};\n", code: "TS1135", start: 7),
  AssignmentStartError(source: "f(>>=x);\nexport {};\n", code: "TS1109", start: 2),
  AssignmentStartError(source: "const x = [+= 1];\nexport {};\n", code: "TS1137", start: 11),
] {
  let assignment_parse = parse(row.source)
  assert assignment_parse.statements.is_empty() and assignment_parse.diagnostics.len() == 1, row.source
  assert assignment_parse.diagnostics[0].code == row.code and assignment_parse.diagnostics[0].span.start == row.start, row.source
}
assert parse("f(++x);\nexport {};\n").diagnostics.is_empty()
assert parse("const o = { a: += 1 };\nexport {};\n").diagnostics[0].code == "TS1109"
assert parse("const y = += 1;\nexport {};\n").diagnostics[0].code == "TS1109"

## A decorated class member whose name is a keyword and whose decorator is followed by a stray token reports TS1434 at the name or TS1146 at the end of the decorator, as tsc reports them.
let decorated_member_export = parse("function mdec(t: any, c: any): void {}\nclass C {\n  @mdec\nexport {};\n")
assert decorated_member_export.statements.is_empty() and decorated_member_export.diagnostics.len() == 1
assert decorated_member_export.diagnostics[0].code == "TS1434" and decorated_member_export.diagnostics[0].span == model.Span(start: 57, end: 63)
let decorated_member_stray = parse("function mdec(t: any, c: any): void {}\nclass C {\n  @mdec\n;\n}\n")
assert decorated_member_stray.statements.is_empty() and decorated_member_stray.diagnostics.len() == 1
assert decorated_member_stray.diagnostics[0].code == "TS1146" and decorated_member_stray.diagnostics[0].span == model.Span(start: 56, end: 56)
let bare_member_export_block = parse("class Esc {\nexport {};\n")
assert bare_member_export_block.diagnostics[0].code == "TS1068" and bare_member_export_block.diagnostics[0].span == model.Span(start: 12, end: 18)
assert parse("function mdec(t: any, c: any): void {}\nclass C {\n  @mdec x = 1;\n}\n").diagnostics.is_empty()

## An export keyword opening a block statement that no declaration follows reports TS1128 at the keyword, as tsc reports it.
type ExportBlockError = {source: Str, code: Str, start: Int}
for row in [
  ExportBlockError(source: "{ export local as alias };\nexport {};\n", code: "TS1128", start: 2),
  ExportBlockError(source: "{ export x; }\nexport {};\n", code: "TS1128", start: 2),
  ExportBlockError(source: "{ export local = 1; }\nexport {};\n", code: "TS1128", start: 2),
  ExportBlockError(source: "function f() { export local as alias; }\nexport {};\n", code: "TS1128", start: 15),
  ExportBlockError(source: "{ export with { a: 1 }; }\nexport {};\n", code: "TS1128", start: 2),
  ExportBlockError(source: "{ export local as namespace N; }\nexport {};\n", code: "TS1128", start: 2),
] {
  let export_block_parse = parse(row.source)
  assert export_block_parse.statements.is_empty() and export_block_parse.diagnostics.len() == 1, row.source
  assert export_block_parse.diagnostics[0].code == row.code and export_block_parse.diagnostics[0].message == "Declaration or statement expected.", row.source
  assert export_block_parse.diagnostics[0].span.start == row.start, row.source
}
assert parse("{ export const v = 1; }\nexport {};\n").diagnostics[0].code == "TS1184"
assert parse("{ export class A {} }\nexport {};\n").diagnostics[0].code == "TS1184"
assert parse("{ export default 1; }\nexport {};\n").diagnostics[0].code == "TS1258"
assert parse("{ export { a }; }\nexport {};\n").diagnostics[0].code == "TS1233"
assert parse("{ export = 1; }\nexport {};\n").diagnostics[0].code == "TS1231"
assert parse("{ export namespace N { } }\nexport {};\n").diagnostics[0].code == "TS1235"
assert parse("{ export type T = number; }\nexport {};\n").diagnostics[0].code == "TS1184"
assert parse("{ export interface I {} }\nexport {};\n").diagnostics[0].code == "TS1184"
assert parse("{ export using u = x; }\nexport {};\n").diagnostics[0].code == "TS1184"
assert parse("{ export @dec class A {} }\nexport {};\n").diagnostics[0].code == "TS1184"

## A declare global without a body is an ambient global declaration when a block, export or identifier follows, as tsc reads it.
let global_without_body = parse("declare global\nexport {};\n")
assert global_without_body.diagnostics.is_empty() and global_without_body.statements.len() == 2
if let .ModuleStatement(false, .AmbientGlobal(declared_globals)) = global_without_body.statements[0].kind {
  assert declared_globals.is_empty()
} else { assert false, "expected ambient global" }
let global_identifier = parse("declare global\nx;\nexport {};\n")
assert global_identifier.diagnostics.is_empty() and global_identifier.statements.len() == 3
assert parse("declare global { var a: number; }\nexport {};\n").diagnostics.is_empty()
let global_semicolon = parse("declare global x;\nexport {};\n")
assert global_semicolon.statements.is_empty() and global_semicolon.diagnostics.len() == 1
assert global_semicolon.diagnostics[0].code == "TS1005" and global_semicolon.diagnostics[0].message == "';' expected."
assert global_semicolon.diagnostics[0].span.start == 15
let global_same_line = parse("declare global export {};\n")
assert global_same_line.diagnostics[0].code == "TS1005" and global_same_line.diagnostics[0].span.start == 15
assert parse("declare global\n").diagnostics.is_empty()
assert parse("declare global\ninterface I {}\nexport {};\n").diagnostics.is_empty()

## A reserved word after a rest binding dot is a property name: it needs a colon, and with one reports TS2566 at the target, as tsc reports it.
let rest_keyword_property = parser.parse(model.Source(id: model.FileId(0), name: "rest.ts", text: "const { ...typeof: x } = o;\nexport {};\n"), checking: true)
assert rest_keyword_property.diagnostics.is_empty() and rest_keyword_property.checks.len() == 1
assert rest_keyword_property.checks[0].code == "TS2566" and rest_keyword_property.checks[0].span == model.Span(start: 19, end: 20)
let rest_name_keyword = parser.parse(model.Source(id: model.FileId(0), name: "rest.ts", text: "const { ...typeof } = o;\nexport {};\n"))
assert rest_name_keyword.diagnostics[0].code == "TS1005" and rest_name_keyword.diagnostics[0].message == "':' expected."
assert rest_name_keyword.diagnostics[0].span == model.Span(start: 18, end: 19)
assert parser.parse(model.Source(id: model.FileId(0), name: "rest.ts", text: "const { ...a: x } = o;\nexport {};\n"), checking: true).checks[0].code == "TS2566"

## A keyword class member is accepted when the token after its name can follow a member name, as tsc scans class members.
for keyword_member in [
  "class C { constructor() {} }\nexport {};\n",
  "class C { type = 1 }\nexport {};\n",
] {
  assert parse(keyword_member).diagnostics.is_empty(), keyword_member
}

## A reserved word that cannot start an expression is not a statement start: TS1128 at the word, while binary operators keep TS1109.
assert parse("else x;\nexport {};\n").diagnostics[0].code == "TS1128"
assert parse("in x;\nexport {};\n").diagnostics[0].code == "TS1109"
assert parse("function f() { extends x; }\nexport {};\n").diagnostics[0].code == "TS1128"

## A keyword expression statement followed by a token without a semicolon reports TS1005 at that token, and a contextual keyword name keeps the unknown-keyword report at the name.
assert parse("this { hidden };\nexport {};\n").diagnostics[0].code == "TS1005" and parse("this { hidden };\nexport {};\n").diagnostics[0].message == "';' expected."
let override_statement = parse("override foo;\nexport {};\n")
assert override_statement.diagnostics[0].code == "TS1434" and override_statement.diagnostics[0].message == "Unexpected keyword or identifier."
assert override_statement.diagnostics[0].span == model.Span(start: 0, end: 8)
assert parse("async foo;\nexport {};\n").diagnostics[0].code == "TS1434"
assert parse("true run;\nexport {};\n").diagnostics[0].message == "';' expected."

## A reserved word that cannot start an expression in an array literal element position reports TS1137, while a binary operator word keeps TS1109.
assert parse("const a = [1, return, 3];\nexport {};\n").diagnostics[0].code == "TS1137"
assert parse("const a = [export];\nexport {};\n").diagnostics[0].code == "TS1137"
assert parse("const a = [in];\nexport {};\n").diagnostics[0].code == "TS1109"

## A postfix `?` or `!` after a type is a JSDoc nullable type when the next token does not start a type, as tsc parses it: the following separator reports TS1005 at that separator, and a type start leaves the marker for the caller.
let nullable_member = parse("interface Opt { a?: readonly b?: number } }\nexport {};\n")
assert nullable_member.diagnostics.len() == 1 and nullable_member.diagnostics[0].code == "TS1005" and nullable_member.diagnostics[0].message == "';' expected."
assert nullable_member.diagnostics[0].span.start == 31
let nullable_union = parse("type A = string? | number;\nexport {};\n")
assert nullable_union.diagnostics[0].code == "TS1005" and nullable_union.diagnostics[0].span.start == 15
let optional_tuple = parser.parse(model.Source(id: model.FileId(0), name: "t.ts", text: "type A = [string?, number];\nexport {};\n"), checking: true)
assert optional_tuple.diagnostics.is_empty() and optional_tuple.checks.len() == 1 and optional_tuple.checks[0].code == "TS1257"
assert parse("type A = [string?];\nexport {};\n").diagnostics.is_empty()

## A do statement whose body ends the file without a while clause reports expression expected at the trivia start, as tsc reports it, or the missing keyword when no trivia follows.
let do_trivia = parse("do {}\n")
assert do_trivia.statements.is_empty() and do_trivia.diagnostics[0].code == "TS1109" and do_trivia.diagnostics[0].span == model.Span(start: 5, end: 5)
let do_unclosed = parse("do {\nexport {};\n")
assert do_unclosed.statements.is_empty() and do_unclosed.diagnostics[0].code == "TS1109" and do_unclosed.diagnostics[0].span == model.Span(start: 15, end: 15)
assert do_unclosed.diagnostics.len() == 2 and do_unclosed.diagnostics[1].code == "TS1005" and do_unclosed.diagnostics[1].span == model.Span(start: 16, end: 16)
let do_eof = parse("do {}")
assert do_eof.diagnostics[0].code == "TS1005" and do_eof.diagnostics[0].message == "'while' expected." and do_eof.diagnostics[0].span == model.Span(start: 5, end: 5)

## A bodiless function without a following implementation reports TS2391 before the implicit any return type, as tsc reports them.
let overload_missing = parser.parse(model.Source(id: model.FileId(0), name: "ov.ts", text: "function fn(v: number)\nexport {};\n"), checking: true)
assert overload_missing.checks.len() == 1 and overload_missing.checks[0].code == "TS2391"
assert overload_missing.checks[0].span == model.Span(start: 9, end: 11)
let overload_pair = parser.parse(model.Source(id: model.FileId(0), name: "ov.ts", text: "function f(a: number);\nfunction f(a: number) {}\nexport {};\n"), checking: true)
assert overload_pair.checks.len() == 1 and overload_pair.checks[0].code == "TS7010"

## A conditional expression whose consequent is not followed by a colon reports TS1005 at the token where the colon belongs, as tsc reports it.
let ternary_missing_colon = parse("const x = c ? 1 0;\nexport {};\n")
assert ternary_missing_colon.statements.is_empty() and ternary_missing_colon.diagnostics.len() == 1
assert ternary_missing_colon.diagnostics[0].code == "TS1005" and ternary_missing_colon.diagnostics[0].message == "':' expected."
assert ternary_missing_colon.diagnostics[0].span == model.Span(start: 16, end: 17)
let ternary_newline_colon = parse("const x = c ? 1\n0;\nexport {};\n")
assert ternary_newline_colon.diagnostics[0].code == "TS1005" and ternary_newline_colon.diagnostics[0].span == model.Span(start: 16, end: 17)

## A type alias whose `=` is doubled or starts an arrow reports TS1005 at the first equals, as tsc reports it.
let alias_double_equals = parse("type A == string;\nexport {};\n")
assert alias_double_equals.statements.is_empty() and alias_double_equals.diagnostics.len() == 1
assert alias_double_equals.diagnostics[0].code == "TS1005" and alias_double_equals.diagnostics[0].message == "'=' expected."
assert alias_double_equals.diagnostics[0].span == model.Span(start: 7, end: 8)
let alias_arrow = parse("declare type A === string;\n")
assert alias_arrow.diagnostics[0].code == "TS1005" and alias_arrow.diagnostics[0].span == model.Span(start: 15, end: 16)
let alias_spaced = parse("type A = = string;\nexport {};\n")
assert alias_spaced.diagnostics[0].code == "TS1110" and alias_spaced.diagnostics[0].span == model.Span(start: 9, end: 10)

## A parenthesized expression whose close paren is missing before a colon reports TS1005 at the colon, as tsc reports it.
let paren_missing_close = parse("let u = 0; ({ a: u } = a: 1);\nexport {};\n")
assert paren_missing_close.statements.is_empty() and paren_missing_close.diagnostics.len() == 1
assert paren_missing_close.diagnostics[0].code == "TS1005" and paren_missing_close.diagnostics[0].message == "')' expected."
assert paren_missing_close.diagnostics[0].span == model.Span(start: 24, end: 25)

## A class member whose keyword modifier chain is followed by a token that cannot start a member reports TS1068 at the first modifier, as tsc reports it.
let class_abstract_chain = parse("class C { abstract\nexport {}; }\n")
assert class_abstract_chain.statements.is_empty() and class_abstract_chain.diagnostics.len() == 1
assert class_abstract_chain.diagnostics[0].code == "TS1068" and class_abstract_chain.diagnostics[0].span == model.Span(start: 10, end: 18)
let class_async_chain = parse("class C { async\nexport {}; }\n")
assert class_async_chain.diagnostics[0].code == "TS1068" and class_async_chain.diagnostics[0].span == model.Span(start: 10, end: 15)
let class_readonly_chain = parse("class C { readonly\nexport {}; }\n")
assert class_readonly_chain.diagnostics[0].code == "TS1068" and class_readonly_chain.diagnostics[0].span == model.Span(start: 19, end: 25)

## Modifier words before a parameter parse as parameter modifiers with tsc's grammar diagnostics, and a malformed accessor-led parameter list reports TS1005 at the unexpected token.
let accessor_param = parse("const f = (accessor a: number) => a;\nexport {};\n")
assert accessor_param.statements.is_empty() and accessor_param.diagnostics.len() == 1
assert accessor_param.diagnostics[0].code == "TS1275" and accessor_param.diagnostics[0].span == model.Span(start: 11, end: 19)
let abstract_param = parse("type F = (abstract a: number) => void;\nexport {};\n")
assert abstract_param.diagnostics[0].code == "TS1242" and abstract_param.diagnostics[0].span == model.Span(start: 10, end: 18)
let in_param = parse("const f = (in a: number) => a;\nexport {};\n")
assert in_param.diagnostics[0].code == "TS1274" and in_param.diagnostics[0].span == model.Span(start: 11, end: 13)
let accessor_list = parse("let u = 0; let v = 0; (accessor a: u, b: v } = { a: 1, b: 2 });\nexport {};\n")
assert accessor_list.statements.is_empty() and accessor_list.diagnostics.len() == 1
assert accessor_list.diagnostics[0].code == "TS1005" and accessor_list.diagnostics[0].message == "',' expected."
assert accessor_list.diagnostics[0].span == model.Span(start: 43, end: 44)

## A tsx expression container whose expression is missing reports TS1109 at the token where it belongs, as tsc reports it.
let tsx_missing_expression = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: "const x = <div>{;}</div>;\nexport {};\n"))
assert tsx_missing_expression.statements.is_empty() and tsx_missing_expression.diagnostics.len() == 2
assert tsx_missing_expression.diagnostics[0].code == "TS1109" and tsx_missing_expression.diagnostics[0].span == model.Span(start: 16, end: 17)
assert tsx_missing_expression.diagnostics[1].code == "TS1381" and tsx_missing_expression.diagnostics[1].span == model.Span(start: 17, end: 18)
let tsx_operator_tail = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: "const x = <div>{1 + }</div>;\nexport {};\n"))
assert tsx_operator_tail.diagnostics[0].code == "TS1109" and tsx_operator_tail.diagnostics[0].span == model.Span(start: 20, end: 21)
let tsx_object_missing = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: "const x = <div>{{ id: }}</div>;\nexport {};\n"))
assert tsx_object_missing.diagnostics[0].code == "TS1109" and tsx_object_missing.diagnostics[0].span == model.Span(start: 22, end: 23)

## A JSX spread attribute parses after recovered JSX text errors, so the enclosing unclosed element reports TS17008 first, as tsc reports it.
let spread_recovery = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: "const x = <div id=\"app\"><span title=\"t\">text<*span>\n<span>x</span>\n<div {...o} />\n</div>;\n"))
assert spread_recovery.statements.is_empty() and spread_recovery.diagnostics.len() == 3
assert spread_recovery.diagnostics[0].code == "TS17008" and spread_recovery.diagnostics[0].span == model.Span(start: 25, end: 26)

## Only a plain `=` initializes a binding element, parameter or type parameter; `==` and `=>` leave the list expecting a comma, as tsc reports them.
let binding_double_equals = parse("const [p, q == 2] = x;\nexport {};\n")
assert binding_double_equals.statements.is_empty() and binding_double_equals.diagnostics.len() == 1
assert binding_double_equals.diagnostics[0].code == "TS1005" and binding_double_equals.diagnostics[0].message == "',' expected."
assert binding_double_equals.diagnostics[0].span == model.Span(start: 12, end: 13)
let object_double_equals = parse("const { a == 1 } = o;\nexport {};\n")
assert object_double_equals.diagnostics[0].code == "TS1005" and object_double_equals.diagnostics[0].span == model.Span(start: 10, end: 11)
let parameter_double_equals = parse("function f(a == 1) {}\nexport {};\n")
assert parameter_double_equals.diagnostics[0].code == "TS1005" and parameter_double_equals.diagnostics[0].span == model.Span(start: 13, end: 14)
let type_default_double_equals = parse("type A<T == number> = T;\nexport {};\n")
assert type_default_double_equals.diagnostics[0].code == "TS1005" and type_default_double_equals.diagnostics[0].span == model.Span(start: 9, end: 10)
let arrow_expression_double_equals = parse("const f = (a == 1) => a;\nexport {};\n")
assert arrow_expression_double_equals.diagnostics[0].code == "TS1005" and arrow_expression_double_equals.diagnostics[0].span == model.Span(start: 19, end: 20)
assert parse("const f = (a: number = 1) => a;\nexport {};\n").diagnostics.is_empty()

## A function expression whose body brace is missing reports TS1005 for the brace at that token, while a namespace default function reports TS1144, as tsc reports them.
let function_expression_no_body = parse("const inst = (function f<T>(x: T)T : { return x; });\nexport {};\n")
assert function_expression_no_body.statements.is_empty() and function_expression_no_body.diagnostics.len() == 1
assert function_expression_no_body.diagnostics[0].code == "TS1005" and function_expression_no_body.diagnostics[0].message == "'{' expected."
assert function_expression_no_body.diagnostics[0].span == model.Span(start: 33, end: 34)
let function_expression_brace = parse("const f = function g(a: number) T;\nexport {};\n")
assert function_expression_brace.diagnostics[0].code == "TS1005" and function_expression_brace.diagnostics[0].span == model.Span(start: 32, end: 33)
let namespace_default_body = parse("namespace N { export default function f(): void x }\n")
assert namespace_default_body.diagnostics[0].code == "TS1144" and namespace_default_body.diagnostics[0].span == model.Span(start: 48, end: 49)

## An `interface` keyword whose next token is not an identifier on the same line is an expression statement: `interface <T>` compares, so a following word reports TS1005, and a missing name reports TS2427 or TS1438 as tsc reports them.
let interface_comparison = parse("interface <Sourceout T> {\n  get():\nexport {};\n")
assert interface_comparison.statements.is_empty() and interface_comparison.diagnostics.len() == 1
assert interface_comparison.diagnostics[0].code == "TS1005" and interface_comparison.diagnostics[0].message == "';' expected."
assert interface_comparison.diagnostics[0].span == model.Span(start: 21, end: 22)
let interface_numeric_name = parse("interface 1;\nexport {};\n")
assert interface_numeric_name.diagnostics[0].code == "TS2427" and interface_numeric_name.diagnostics[0].message == "Interface name cannot be '1'."
assert interface_numeric_name.diagnostics[0].span == model.Span(start: 10, end: 11)
let interface_angle_expression = parse("interface <T> {}\nexport {};\n")
assert interface_angle_expression.diagnostics[0].code == "TS1214" and interface_angle_expression.diagnostics[0].span == model.Span(start: 0, end: 9)

## A type argument list or tuple stops at a token that cannot start a type: type arguments report TS1005 for the closing angle and tuples report TS1110, as tsc reports them.
let satisfies_missing_angle = parse("const sat = { a: 1 } satisfies Record<\nexport {};\n")
assert satisfies_missing_angle.statements.is_empty() and satisfies_missing_angle.diagnostics.len() == 1
assert satisfies_missing_angle.diagnostics[0].code == "TS1005" and satisfies_missing_angle.diagnostics[0].message == "'>' expected."
assert satisfies_missing_angle.diagnostics[0].span == model.Span(start: 39, end: 45)
let alias_missing_angle = parse("type A = Record<\nexport {};\n")
assert alias_missing_angle.diagnostics[0].code == "TS1005" and alias_missing_angle.diagnostics[0].span == model.Span(start: 17, end: 23)
let tuple_reserved_element = parse("type A = [export];\nexport {};\n")
assert tuple_reserved_element.diagnostics[0].code == "TS1110" and tuple_reserved_element.diagnostics[0].message == "Type expected."
assert tuple_reserved_element.diagnostics[0].span == model.Span(start: 10, end: 16)
assert parse("type A = [x: export];\nexport {};\n").diagnostics.is_empty()
assert parse("type B = Foo<keyof T, typeof x, new () => void, readonly string[], \"a\" | 1, { a: 1 }, [1, 2], true, -1>;\nexport {};\n").diagnostics.is_empty()

## Ambient declarations do not report strict-mode reserved word diagnostics for their names or type references, as tsc reports none there.
for declare_text in [
  "declare var yield: number;\nexport {};\n",
  "declare class yield {}\nexport {};\n",
  "declare function f(await: number): void;\nexport {};\n",
  "declare function amb(x: number): yield;\nexport {};\n",
  "declare interface yield {}\nexport {};\n",
  "declare type yield = number;\nexport {};\n",
] {
  let ambient = parse(declare_text)
  assert ambient.diagnostics.is_empty() and ambient.checks.is_empty(), declare_text
}
let interface_yield_reference = parse("interface I { m(): yield; }\nexport {};\n")
assert interface_yield_reference.diagnostics[0].code == "TS1214" and interface_yield_reference.diagnostics[0].span == model.Span(start: 19, end: 24)
let namespace_yield_reference = parse("namespace N { type A = yield; }\nexport {};\n")
assert namespace_yield_reference.diagnostics[0].code == "TS1214" and namespace_yield_reference.diagnostics[0].span == model.Span(start: 23, end: 28)

## An implements clause whose element starts with an object literal is parsed as an expression, as tsc parses it: malformed literals report the inner comma error first.
let implements_object = parse("class C implements { Named\n  name(): string { return \"c\"; }\n}\nexport {};\n")
assert implements_object.statements.is_empty() and implements_object.diagnostics.len() == 1
assert implements_object.diagnostics[0].code == "TS1005" and implements_object.diagnostics[0].message == "',' expected."
assert implements_object.diagnostics[0].span == model.Span(start: 29, end: 33)
let implements_object_then_more = parse("class C implements { a }\nexport {};\n")
assert implements_object_then_more.statements.is_empty() and implements_object_then_more.diagnostics[0].code == "TS1005"
assert implements_object_then_more.diagnostics[0].span == model.Span(start: 25, end: 31)
let implements_extra = parse("class C implements A B {}\nexport {};\n")
assert implements_extra.diagnostics[0].code == "TS1005" and implements_extra.diagnostics[0].span == model.Span(start: 21, end: 22)
let implements_well_formed_object = parser.parse(model.Source(id: model.FileId(0), name: "o.ts", text: "class C implements { Named } {}\nexport {};\n"), checking: true)
assert implements_well_formed_object.diagnostics.is_empty() and implements_well_formed_object.checks.len() == 1
assert implements_well_formed_object.checks[0].code == "TS2500" and implements_well_formed_object.checks[0].span == model.Span(start: 19, end: 28)

## An async function whose return type names an unknown type reports the unresolved name instead of TS1064, and an empty type argument list on it stays hidden behind that name, as tsc does.
let unresolved_async = parser.parse_checked(model.Source(id: model.FileId(0), name: "async.ts", text: "async function f(): NotPromise {}\nexport {};\n"))
assert unresolved_async.parsed.checks.is_empty() and unresolved_async.entry[0].code == "TS2304"
assert unresolved_async.entry[0].span == model.Span(start: 20, end: 30)
let unresolved_generic_async = parser.parse_checked(model.Source(id: model.FileId(0), name: "async.ts", text: "async function f(): Promisenumber<> {}\nexport {};\n"))
assert unresolved_generic_async.parsed.checks.is_empty() and unresolved_generic_async.entry[0].code == "TS2304"
assert unresolved_generic_async.entry[0].span == model.Span(start: 20, end: 33)
let known_async = parser.parse_checked(model.Source(id: model.FileId(0), name: "async.ts", text: "interface T { then(): void; }\nasync function f(): T {}\nexport {};\n"))
assert known_async.parsed.checks.len() == 1 and known_async.parsed.checks[0].code == "TS1064"

## In modular code an await in a type parameter constraint parses as an await expression, reporting TS1109 at the token that cannot start its operand, as tsc reports it.
let await_constraint_module = parse("interface Shape<T extends await = {}> {}\nexport {};\n")
assert await_constraint_module.statements.is_empty() and await_constraint_module.diagnostics.len() == 1
assert await_constraint_module.diagnostics[0].code == "TS1109" and await_constraint_module.diagnostics[0].span == model.Span(start: 32, end: 33)
let await_constraint_type = parse("type S<T extends await = {}> = T;\nexport {};\n")
assert await_constraint_type.diagnostics[0].code == "TS1109" and await_constraint_type.diagnostics[0].span == model.Span(start: 23, end: 24)
let await_constraint_class = parse("class C<T extends await = {}> {}\nexport {};\n")
assert await_constraint_class.diagnostics[0].code == "TS1109" and await_constraint_class.diagnostics[0].span == model.Span(start: 24, end: 25)
assert parse("interface S<T extends await = {}> {}\n").diagnostics.is_empty()


## An unclosed JSX element reports TS17008 at its opening tag name when a same-tag opening before the children's closing tag claims that tag; a self-closing sibling does not, and a malformed inner tag keeps its own diagnostic first.
type JsxUnclosed = {source: Str, codes: List[Str], starts: List[Int]}
for row in [
  JsxUnclosed(source: "const b = <div><span>t</div>;\n", codes: ["TS17008"], starts: [16]),
  JsxUnclosed(source: "const a = <div><span>t<</div>;\n", codes: ["TS17008", "TS1003"], starts: [16, 23]),
  JsxUnclosed(source: "const g = <div><span>t<</div>;\n", codes: ["TS17008", "TS1003"], starts: [16, 23]),
  JsxUnclosed(source: "const j = <div><div id=\"x\" className=\"y\">hi<</div>;\n", codes: ["TS17008", "TS1003"], starts: [11, 44]),
  JsxUnclosed(source: "const k = <div><span>t</div>\nconst z = 1;\n", codes: ["TS17008"], starts: [16]),
] {
  let parsed_jsx = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: row.source))
  assert parsed_jsx.statements.is_empty() and parsed_jsx.diagnostics.len() == row.codes.len(), row.source
  for index in range(row.codes.len()) {
    assert parsed_jsx.diagnostics[index].code == row.codes[index] and parsed_jsx.diagnostics[index].span.start == row.starts[index], row.source
  }
}
for row in [
  JsxUnclosed(source: "const a = <div><span>t</span</div>;\n", codes: ["TS1005"], starts: [28]),
  JsxUnclosed(source: "const b = <div><>t</\n</div>;\n", codes: ["TS17015"], starts: [21]),
] {
  let parsed_jsx = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: row.source))
  assert parsed_jsx.statements.is_empty() and parsed_jsx.diagnostics.len() == row.codes.len(), row.source
  for index in range(row.codes.len()) {
    assert parsed_jsx.diagnostics[index].code == row.codes[index] and parsed_jsx.diagnostics[index].span.start == row.starts[index], row.source
  }
}
let jsx_self_closing_only = parser.parse(model.Source(id: model.FileId(0), name: "test.tsx", text: "const m = <div><span /><span /></div>;\n"))
assert jsx_self_closing_only.diagnostics.is_empty(), "self-closing same-tag children never make an element unclosed"

## A class or enum named `unknown` reports tsc's name restriction checks at the declared name; other names stay clean.
let enum_unknown_name = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "enum unknown { A }\nexport {};\n"), checking: true)
assert enum_unknown_name.statements.len() == 2 and enum_unknown_name.diagnostics.is_empty() and enum_unknown_name.checks.len() == 1
assert enum_unknown_name.checks[0].code == "TS2431" and enum_unknown_name.checks[0].message == "Enum name cannot be 'unknown'."
assert enum_unknown_name.checks[0].span == model.Span(start: 5, end: 12)
let class_unknown_name = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "class unknown {}\nexport {};\n"), checking: true)
assert class_unknown_name.statements.len() == 2 and class_unknown_name.diagnostics.is_empty() and class_unknown_name.checks.len() == 1
assert class_unknown_name.checks[0].code == "TS2414" and class_unknown_name.checks[0].message == "Class name cannot be 'unknown'."
assert class_unknown_name.checks[0].span == model.Span(start: 6, end: 13)
let enum_known_name = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "enum Known { A }\nexport {};\n"), checking: true)
assert enum_known_name.diagnostics.is_empty() and enum_known_name.checks.is_empty()
let class_known_name = parser.parse(model.Source(id: model.FileId(0), name: "test.ts", text: "class Known {}\nexport {};\n"), checking: true)
assert class_known_name.diagnostics.is_empty() and class_known_name.checks.is_empty()

## A repeated declaration modifier defers TS1030 at the repeated token, and an abstract modifier on a non-class declaration reports TS1242, as tsc reports them.
let repeated_abstract_class = parser.parse(model.Source(id: model.FileId(0), name: "parser.ts", text: "abstract abstract class C { abstract m(): void; }\nexport {};\n"), checking: true)
assert repeated_abstract_class.diagnostics.is_empty() and repeated_abstract_class.checks.len() == 1
assert repeated_abstract_class.checks[0].code == "TS1030" and repeated_abstract_class.checks[0].span == model.Span(start: 9, end: 17)
let repeated_declare_class = parser.parse(model.Source(id: model.FileId(0), name: "parser.ts", text: "declare declare class C {}\nexport {};\n"), checking: true)
assert repeated_declare_class.diagnostics.is_empty() and repeated_declare_class.checks.len() == 1
assert repeated_declare_class.checks[0].code == "TS1030" and repeated_declare_class.checks[0].span == model.Span(start: 8, end: 15)
let misordered_abstract_declare = parse("abstract declare declare class C {}\nexport {};\n")
assert misordered_abstract_declare.diagnostics[0].code == "TS1029" and misordered_abstract_declare.diagnostics[0].span == model.Span(start: 9, end: 16)
let abstract_interface_duplicate = parse("abstract abstract interface I {}\nexport {};\n")
assert abstract_interface_duplicate.diagnostics[0].code == "TS1242" and abstract_interface_duplicate.diagnostics[0].span == model.Span(start: 0, end: 8)

## A declare followed by a phase modifier name on the same line reports TS1146 at the end of declare, as tsc reports it.
let phase_declaration = parse("declare defer AmbientEnum {}\nexport {};\n")
assert phase_declaration.statements.is_empty() and phase_declaration.diagnostics.len() == 1
assert phase_declaration.diagnostics[0].code == "TS1146" and phase_declaration.diagnostics[0].message == "Declaration expected."
assert phase_declaration.diagnostics[0].span == model.Span(start: 7, end: 7)
let exported_phase_declaration = parse("export declare defer X {}\nexport {};\n")
assert exported_phase_declaration.diagnostics[0].code == "TS1146" and exported_phase_declaration.diagnostics[0].span == model.Span(start: 14, end: 14)
assert parse("declare defer class C {}\nexport {};\n").diagnostics[0].code == "TS1434"
assert parse("declare defer\nX {}\nexport {};\n").diagnostics[0].code == "TS1434"

## In a module a top-level statement whose missing semicolon would land on `await` on the same line ends before it so await starts its own statement, while a variable declaration keeps its separator error, as tsc recovers them.
type AwaitRecovery = {source: Str, code: Str, start: Int, end: Int}
for row in [
  AwaitRecovery(source: "type A = number await\nexport {};\n", code: "TS1109", start: 22, end: 28),
  AwaitRecovery(source: "type A = number await;\nexport {};\n", code: "TS1109", start: 21, end: 22),
  AwaitRecovery(source: "interface I {} await\nexport {};\n", code: "TS1109", start: 21, end: 27),
  AwaitRecovery(source: "const x = 1 await\nexport {};\n", code: "TS1005", start: 12, end: 17),
  AwaitRecovery(source: "type A = number await 1\nexport {};\n", code: "TS1005", start: 16, end: 21),
] {
  let failure = parse(row.source)
  assert failure.statements.is_empty() and !failure.diagnostics.is_empty(), row.source
  assert failure.diagnostics[0].code == row.code and failure.diagnostics[0].span == model.Span(start: row.start, end: row.end), row.source
}
let awaited_statement = parse("type A = number await\nfoo();\nexport {};\n")
assert awaited_statement.diagnostics.is_empty() and awaited_statement.module_await, "awaited statement"
