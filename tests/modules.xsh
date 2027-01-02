use src.build.modules
use src.core.model
use src.emit.printer
use src.parser.parser

const shadow_code = "let m1_0 = 1;\nfunction m1_1(arg) { arg = 7; }\nm1_1(4);\nprint(m1_0);\n"

pure parsed(index: Int, name: Str, text: Str) -> model.Parsed {
  let file = parser.parse(model.Source(id: model.FileId(index), name:, text:))
  assert file.diagnostics.is_empty()
  file
}

let graph = [
  modules.GraphModule(name: "main", values: [modules.Value("same", .Fixed(1))], imports: [modules.Import(local: "left", module: "barrel", name: "answer"), modules.Import(local: "right", module: "other", name: "answer")], exports: [], stars: [], prints: ["left", "right", "same"], unsupported_effect: false),
  modules.GraphModule(name: "barrel", values: [], imports: [modules.Import(local: "reexport", module: "other", name: "answer")], exports: [modules.Export(name: "answer", local: "reexport")], stars: [], prints: [], unsupported_effect: false),
  modules.GraphModule(name: "other", values: [modules.Value("same", .Fixed(42))], imports: [modules.Import(local: "cycle", module: "main", name: "local")], exports: [modules.Export(name: "answer", local: "same")], stars: [], prints: [], unsupported_effect: false),
]
var cycle = graph
cycle[0].exports = [modules.Export(name: "local", local: "same")]
let result = modules.link(cycle, "main")
exit 1 unless result.status == .Linked
if args == ["emit"] {
  print $result.code
  exit 0
}
exit 2 unless result.code == "const m0_0 = 1;\nconst m2_0 = 42;\nconsole.log(m2_0);\nconsole.log(m2_0);\nconsole.log(m0_0);\n"
exit 3 unless modules.link(cycle, "main") == result
var effect = cycle
effect[1].unsupported_effect = true
exit 4 unless modules.link(effect, "main").status == .Unsupported
var missing = cycle
missing[1].imports[0].name = "absent"
exit 5 unless modules.link(missing, "main").status == .Invalid
var ambiguous = cycle
ambiguous[2].exports += [modules.Export(name: "answer", local: "same")]
exit 6 unless modules.link(ambiguous, "main").status == .Invalid
var recursive = cycle
recursive[1].imports[0].module = "barrel"
exit 7 unless modules.link(recursive, "main").status == .Invalid
var collision = cycle
collision[1].imports[0].local = "right"
collision[1].exports[0].local = "right"
collision[0].imports[1] = modules.Import(local: "right", module: "main", name: "local")
exit 8 unless modules.link(collision, "main").code == "const m0_0 = 1;\nconst m2_0 = 42;\nconsole.log(m2_0);\nconsole.log(m0_0);\nconsole.log(m0_0);\n"
let main = parsed(0, "main.ts", "import { answer as m1_0 } from \"./left\"; import { same } from \"./left\"; print(m1_0); print(same);")
let left = parsed(1, "left.ts", "export const same = 1; export { same as answer } from \"./right\";")
let right = parsed(2, "right.ts", "import { same as answer } from \"./left\"; export const same = 42;")
var edges: Map[Str] = {}
edges[modules.edge_key("main.ts", "./left")] = "left.ts"
edges[modules.edge_key("left.ts", "./right")] = "right.ts"
assert modules.bundle([main, left, right], edges).status == .Invalid
edges[modules.edge_key("right.ts", "./left")] = "left.ts"
let linked = modules.bundle([main, left, right], edges)
let literal_main = parsed(0, "main.ts", "import { same } from './left'; print(0); print(same);")
let literal_left = parsed(1, "left.ts", "print(31);\nexport const same = 32;\nprint(same);")
assert literal_left.statements[0].kind == model.PrintInteger(31)
assert literal_left.statements[0].span == model.Span(start: 0, end: 10)
let printed = printer.emit(literal_left, false)?
assert printed.code == literal_left.source.text and printed.mappings == "AAAA;AACA;AACA"
assert modules.bundle([literal_main, literal_left], edges) == modules.LinkResult(.Linked, "const m1_0 = 32;\nprint(31);\nprint(m1_0);\nprint(0);\nprint(m1_0);\n")
let hidden = parsed(1, "left.ts", "print(31); export const print = 1; export const same = 32;")
assert modules.bundle([literal_main, hidden], edges) == modules.LinkResult(.Unsupported, "")
let octal = parser.parse(model.Source(id: model.FileId(0), name: "main.ts", text: "print(01);"))
assert octal.statements.is_empty() and octal.diagnostics.len() == 1
assert octal.diagnostics[0].span.start == 6 and octal.diagnostics[0].category == .Syntax and octal.diagnostics[0].code == "TS1121"
for spelling in ["-1", "1.0", "0x1", "1_0", "9223372036854775808"] {
  let general = parsed(0, "main.ts", f"print({spelling});")
  assert general.statements.len() == 1 and general.statements[0].kind is .ModuleStatement(false, _), spelling
  assert modules.bundle([general], {}) == modules.LinkResult(.Linked, f"print({spelling});\n"), spelling
}
assert linked.status == .Linked
assert linked.code == "const m1_0 = 1;\nconst m2_0 = 42;\nprint(m2_0);\nprint(m1_0);\n"
let circular = parsed(2, "right.ts", "export { answer as same } from \"./left\";")
assert modules.bundle([main, left, circular], edges).status == .Invalid
let duplicate = parsed(1, "left.ts", left.source.text + "export { same as answer } from \"./right\";")
assert modules.bundle([main, duplicate, right], edges).status == .Invalid
let shadow = parsed(1, "left.ts", left.source.text + "import { same as answer } from \"./right\";")
assert modules.bundle([main, shadow, right], edges) == linked
let effectful = parsed(2, "right.ts", right.source.text + "print(same);")
assert modules.bundle([main, left, effectful], edges) == modules.LinkResult(.Linked, "const m1_0 = 1;\nconst m2_0 = 42;\nprint(m2_0);\nprint(m2_0);\nprint(m1_0);\n")
let too_early = parsed(2, "right.ts", right.source.text + "print(answer);")
assert modules.bundle([main, left, too_early], edges) == modules.LinkResult(.Unsupported, "")
let local_read = parsed(2, "right.ts", "print(same);" + right.source.text)
assert modules.bundle([main, left, local_read], edges) == modules.LinkResult(.Unsupported, "")
let shadowed = parsed(2, "right.ts", effectful.source.text + "export const print = 3;")
assert modules.bundle([main, left, shadowed], edges) == modules.LinkResult(.Unsupported, "")
let ordered = parsed(0, "main.ts", "import { a } from './left'; print(a); import { b } from './right'; print(b);")
let first = parsed(1, "left.ts", "export * from './shared'; export const a = 1; print(a);")
let second = parsed(2, "right.ts", "export { c } from './shared'; export const b = 2; print(b);")
let shared = parsed(3, "shared.ts", "export const c = 3; print(c);")
edges[modules.edge_key("main.ts", "./right")] = "right.ts"
edges[modules.edge_key("left.ts", "./shared")] = "shared.ts"
edges[modules.edge_key("right.ts", "./shared")] = "shared.ts"
let diamond = modules.bundle([ordered, second, first, shared], edges)
assert diamond.status == .Linked
assert diamond.code == "const m1_0 = 2;\nconst m2_0 = 1;\nconst m3_0 = 3;\nprint(m3_0);\nprint(m2_0);\nprint(m1_0);\nprint(m2_0);\nprint(m1_0);\n"
let unused = parsed(0, "main.ts", "import { a } from './left'; import { b } from './right'; print(b);")
assert modules.bundle([unused, second, first, shared], edges).code.ends_with("print(m3_0);\nprint(m1_0);\nprint(m1_0);\n")
if args == ["effects"] {
  print $diamond.code
  exit 0
}
assert modules.bundle([right, left], edges) == modules.LinkResult(.Linked, "const m0_0 = 42;\nconst m1_0 = 1;\nexport { m0_0 as same };\n")
let root_namespace = parsed(0, "main.ts", "export * as ns from './left';")
assert modules.bundle([root_namespace, left, right], edges) == modules.LinkResult(.Unsupported, "")
let root_stars = parsed(0, "main.ts", "export * from './left'; export * from './right';")
let one = parsed(1, "left.ts", "export const count = 1;")
let two = parsed(2, "right.ts", "export const count = 1;")
assert modules.bundle([root_stars, one, two], edges) == modules.LinkResult(.Linked, "const m1_0 = 1;\nconst m2_0 = 1;\nexport {};\n")
let prefer_right = parsed(0, "main.ts", root_stars.source.text + "export { count } from './right';")
assert modules.bundle([prefer_right, one, two], edges).code == "const m1_0 = 1;\nconst m2_0 = 1;\nexport { m2_0 as count };\n"
let broken_star = parsed(1, "left.ts", "export { absent } from './right';")
assert modules.bundle([root_stars, broken_star, two], edges) == modules.LinkResult(.Invalid, "")
let default_alias = parsed(1, "left.ts", "export { count as default } from './right';")
assert modules.bundle([root_stars, default_alias, two], edges).code == "const m2_0 = 1;\nexport { m2_0 as count };\n"
let through_default = parsed(0, "main.ts", "export { default as item } from './left';")
assert modules.bundle([through_default, default_alias, two], edges).code == "const m2_0 = 1;\nexport { m2_0 as item };\n"
let root_duplicate = parsed(0, "main.ts", "export const current = 1; export { same as current } from './left';")
assert modules.bundle([root_duplicate, left, right], edges) == modules.LinkResult(.Invalid, "")
let captured = parsed(0, "main.ts", "import { same as print } from \"./left\"; print(print);")
assert modules.bundle([captured, left, right], edges).status == .Unsupported
let large = parsed(2, "right.ts", "export const same = 99999999999999999999999999999;")
assert modules.bundle([main, left, large], edges) == modules.LinkResult(.Unsupported, "")
assert modules.edge_key("x:y", "z") != modules.edge_key("x", "y:z")
let mutable_entry = parsed(0, "main.ts", "import { value as first } from './right'; import { current as second, set as update } from './left'; print(first); update(); print(second); print(first);")
let bridge = parsed(1, "left.ts", "export { value as current, change as set } from './right';")
let state = parsed(2, "right.ts", "export function change() { value = 9; } export let value = 4;")
let public_entry = parsed(0, "main.ts", "export { current as count, set } from './left';")
assert modules.bundle([public_entry, bridge, state], edges) == modules.LinkResult(.Linked, "function m2_0() { m2_1 = 9; }\nlet m2_1 = 4;\nexport { m2_1 as count };\nexport { m2_0 as set };\n")
let live = modules.bundle([mutable_entry, bridge, state], edges)
assert live == modules.LinkResult(.Linked, "function m2_0() { m2_1 = 9; }\nlet m2_1 = 4;\nprint(m2_1);\nm2_0();\nprint(m2_1);\nprint(m2_1);\n")
if args == ["mutable"] {
  print $live.code
  exit 0
}
let compound_main = parsed(0, "main.ts", "import { n as first, add } from './left'; import { current as second, reduce } from './right'; print(first); add(); print(second); reduce(); reduce(); print(first);")
let compound_left = parsed(1, "left.ts", "import { marker } from './right'; print(marker); export let n = 3; export function add() { n += 2; } export function sub() { n-=4 }")
let compound_right = parsed(2, "right.ts", "export { n as current, sub as reduce } from './left'; export const marker = 11;")
assert compound_left.statements[3].kind == model.ExportSetter(model.Setter(null, "n", .AddAssign, 2))
assert compound_left.statements[4].kind == model.ExportSetter(model.Setter(null, "n", .SubtractAssign, 4))
let compound = modules.bundle([compound_main, compound_left, compound_right], edges)
assert compound == modules.LinkResult(.Linked, "let m1_0 = 3;\nfunction m1_1() { m1_0 += 2; }\nfunction m1_2() { m1_0 -= 4; }\nconst m2_0 = 11;\nprint(m2_0);\nprint(m1_0);\nm1_1();\nprint(m1_0);\nm1_2();\nm1_2();\nprint(m1_0);\n")
if args == ["compound"] {
  print $compound.code
  exit 0
}
for bad_state in [
  "export const value = 4; export function change() { value += 9; }",
  "export function change() { value -= 9; } change(); export let value = 4;",
  "export const value = 4; export function change() { value = 9; }",
  "export let value = 4; export function change() { missing = 9; }",
  "export function change() { value = 9; } change(); export let value = 4;",
] {
  let invalid_state = parsed(2, "right.ts", bad_state)
  assert modules.bundle([mutable_entry, bridge, invalid_state], edges) == modules.LinkResult(.Unsupported, "")
}
let wrong_call = parsed(0, "main.ts", "import { value } from './right'; value();")
assert modules.bundle([wrong_call, state], edges) == modules.LinkResult(.Unsupported, "")
let setter_only = parsed(0, "main.ts", "import { change } from './right'; change();")
assert modules.bundle([setter_only, state], edges).code.ends_with("m1_0();\n")
let integer_call = parsed(0, "main.ts", "import { change as update, value } from './right'; update(4); print(value);")
assert integer_call.statements[2].kind == .Invoke(4)
assert printer.emit(integer_call, false)?.code.ends_with("update(4);\nprint(value);")
let shadow_setter = parsed(1, "right.ts", "export let value = 1; export function change(value: number) { value = 7; }")
if let .ExportSetter(setter) = shadow_setter.statements[1].kind {
  assert setter.parameter == model.Parameter("value", .RequiredParameter, .NamedType(["number"], []))
  assert setter.target == "value" and setter.operation == .Assign and setter.value == 7
} else { exit 1 }
assert printer.emit(shadow_setter, false)?.code == "export let value = 1;\nexport function change(value) { value = 7; }"
assert modules.bundle([integer_call, shadow_setter], edges) == modules.LinkResult(.Linked, shadow_code)
let collision_setter = parsed(1, "right.ts", "export let value = 1; export function change(m1_0: number) { value += 7; }")
assert modules.bundle([integer_call, collision_setter], edges).code == shadow_code.replace("arg = 7", with: "m1_0 += 7")
assert modules.bundle([setter_only, shadow_setter], edges) == modules.LinkResult(.Unsupported, "")
assert modules.bundle([integer_call, state], edges) == modules.LinkResult(.Unsupported, "")
let local_first = parsed(1, "right.ts", "export function change(value: number) { value -= 1; } change(2); export let value = 1;")
assert modules.bundle([integer_call, local_first], edges).status == .Linked
let outer_first = parsed(1, "right.ts", "export function change(other: number) { value -= 1; } change(2); export let value = 1;")
assert modules.bundle([integer_call, outer_first], edges) == modules.LinkResult(.Unsupported, "")
for invalid in [
  "export function change() { value + = 2; }", "export function change() { value -/**/= 2; }",
  "export function change(eval: number) { eval = 1; }",
] {
  let failed = parser.parse(model.Source(id: model.FileId(0), name: "bad.ts", text: invalid))
  assert failed.statements.is_empty() and !failed.diagnostics.is_empty()
}
type General = {source: Str, code: Str}
for row in [
  General(source: "export let value = 1.5;", code: "let m0_0 = 1.5;\nexport { m0_0 as value };\n"),
  General(source: "export let value = 9223372036854775808;", code: "let m0_0 = 9223372036854775808;\nexport { m0_0 as value };\n"),
  General(source: "export function change(n: number, m: number) { n = 1; }", code: "function m0_0(n, m) { n = 1; }\nexport { m0_0 as change };\n"),
  General(source: "export function change(n?: number) { n = 1; }", code: "function m0_0(n) { n = 1; }\nexport { m0_0 as change };\n"),
  General(source: "export function change(n: string) { n = 1; }", code: "function m0_0(n) { n = 1; }\nexport { m0_0 as change };\n"),
  General(source: "export function change(...n: number) { n = 1; }", code: "function m0_0(...n) { n = 1; }\nexport { m0_0 as change };\n"),
  General(source: "export function f(a: any) { a = 1 }", code: "function m0_0(a) { a = 1; }\nexport { m0_0 as f };\n"),
] {
  let accepted = parser.parse(model.Source(id: model.FileId(0), name: "main.ts", text: row.source))
  assert accepted.diagnostics.is_empty() and accepted.statements.len() == 1, row.source
  assert accepted.statements[0].kind is .ModuleStatement(_, _), row.source
  assert modules.bundle([accepted], {}) == modules.LinkResult(.Linked, row.code), row.source
}
for general in [
  "export function change() { value += other; }", "export function change() { value -= 0.5; }",
  "export function change() { value += 1; value -= 1; }",
  "export function change(n) { value = 9; }", "export function change() { value = other; }",
  "export function change() { value = 9; value = 8; }",
] {
  let accepted = parser.parse(model.Source(id: model.FileId(0), name: "main.ts", text: general))
  assert accepted.diagnostics.is_empty() and accepted.statements.len() == 1, general
  assert accepted.statements[0].kind is .ModuleStatement(_, _), general
  assert modules.bundle([accepted], {}) == modules.LinkResult(.Unsupported, ""), general
}
## A general call statement links as the call it is.
for call in ["change(1, 2);", "change(other);", "change(-1);"] {
  let accepted = parser.parse(model.Source(id: model.FileId(0), name: "main.ts", text: call))
  assert accepted.diagnostics.is_empty() and accepted.statements.len() == 1, call
  assert accepted.statements[0].kind is .ModuleStatement(_, _), call
  assert modules.bundle([accepted], {}) == modules.LinkResult(.Linked, call + "\n"), call
}
let incremented = parsed(1, "right.ts", "export let value = 1; export function change() { value++; } change();")
assert modules.bundle([integer_call, incremented], edges) == modules.LinkResult(.Linked, "let m1_0 = 1;\nfunction m1_1() { m1_0++; }\nm1_1();\nm1_1(4);\nprint(m1_0);\n")
for operator in ["*=", "/=", "%=", "**=", "<<=", "&=", "||="] {
  let compounded = parsed(1, "right.ts", f"export let value = 1; export function change() " + "{ " + f"value {operator} 2; " + "} change();")
  let expected = "let m1_0 = 1;\nfunction m1_1() { m1_0 " + operator + " 2; }\nm1_1();\nm1_1(4);\nprint(m1_0);\n"
  assert modules.bundle([integer_call, compounded], edges) == modules.LinkResult(.Linked, expected), operator
}
let bare_entry = parsed(0, "main.ts", "import './left'; import './right'; import './left'; print(3);")
let bare_left = parsed(1, "left.ts", "print(1);")
let bare_right = parsed(2, "right.ts", "print(2);")
assert modules.bundle([bare_entry, bare_left, bare_right], edges) == modules.LinkResult(.Linked, "print(1);\nprint(2);\nprint(3);\n")
assert modules.bundle([bare_entry, bare_left], edges) == modules.LinkResult(.Invalid, "")
let bare_bridge = parsed(1, "left.ts", "import './right';")
assert modules.bundle([mutable_entry, bare_bridge, state], edges) == modules.LinkResult(.Invalid, "")
let early_call = parsed(2, "right.ts", "import { change } from './left'; change();")
let delayed = parsed(1, "left.ts", "import './right'; export let value = 1; export function change() { value += 1; }")
assert modules.bundle([bare_entry, delayed, early_call], edges) == modules.LinkResult(.Unsupported, "")
let late_bare = parsed(0, "main.ts", "print(3); import './right'; import './left'; import './right';")
let marked = parsed(1, "left.ts", "export {}; print(1);")
assert modules.bundle([late_bare, marked, bare_right], edges) == modules.LinkResult(.Linked, "print(2);\nprint(1);\nprint(3);\n")
let missing_export = parsed(0, "main.ts", "print(x); import { x } from './left';")
assert modules.bundle([missing_export, marked], edges) == modules.LinkResult(.Invalid, "")
let snapshots = parsed(0, "main.ts", "import { value as n, change } from './right'; const before: number = n; change(); const after: number = n; const saved: number = before; print(saved); print(after);")
let captured_values = modules.bundle([snapshots, state], edges)
assert captured_values.status == .Linked
assert captured_values.code.ends_with("const m0_0 = m1_1;\nm1_0();\nconst m0_1 = m1_1;\nconst m0_2 = m0_0;\nprint(m0_2);\nprint(m0_1);\n")
for invalid_read in ["value.missing", "change", "change(value)", "before"] {
  let invalid_capture = parsed(0, "main.ts", "import { value, change } from './right'; const before: number = " + invalid_read + "; print(before);")
  assert modules.bundle([invalid_capture, state], edges) == modules.LinkResult(.Unsupported, "")
}
let unknown_capture = parsed(0, "main.ts", "import { value } from './right'; const saved: number = missing; print(saved);")
assert modules.bundle([unknown_capture, state], edges) == modules.LinkResult(.Invalid, "")
print "module graph tests passed"
