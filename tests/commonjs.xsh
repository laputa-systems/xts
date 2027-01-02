use src.core.model
use src.emit.printer
use src.parser.parser

const strict = "\"use strict\";"
const esmodule = "Object.defineProperty(exports, \"__esModule\", { value: true });"

pure parsed(name: Str, text: Str) -> model.Parsed {
  let file = parser.parse(model.Source(id: model.FileId(0), name:, text:), checking: true)
  assert file.diagnostics.is_empty(), text
  file
}

pure emitted(name: Str, text: Str) -> Str {
  printer.emit(parsed(name, text), false)?.code
}

for row in [
  ["const a = 2;\n", strict + "\n" + esmodule + "\nconst a = 2;"],
  ["export {};\n", strict + "\n" + esmodule],
  ["import d from \"./m\";\n", strict + "\n" + esmodule],
  ["import {} from \"./a\";\nimport a = require(\"./a\");\n", strict + "\n" + esmodule],
  ["import type {} from \"./module.mts\";\n", strict + "\n" + esmodule],
  ["export const _ = 0;\n", strict + "\n" + esmodule + "\nexports._ = void 0;\nexports._ = 0;"],
  ["export const a: number = 1;\n", strict + "\n" + esmodule + "\nexports.a = void 0;\nexports.a = 1;"],
  ["export let b = 2;\n", strict + "\n" + esmodule + "\nexports.b = void 0;\nexports.b = 2;"],
  ["export const a = 1, b = 2;\n", strict + "\n" + esmodule + "\nexports.b = exports.a = void 0;\nexports.a = 1, exports.b = 2;"],
  ["export var v = 1;\nv = 2;\n", strict + "\n" + esmodule + "\nexports.v = void 0;\nexports.v = 1;\nexports.v = 2;"],
  ["export default 'string';\n", strict + "\n" + esmodule + "\nexports.default = 'string';"],
  ["export default 0;\n", strict + "\n" + esmodule + "\nexports.default = 0;"],
  ["declare function fun(): void;\nexport default fun;\n", strict + "\n" + esmodule + "\nexports.default = fun;"],
  ["export function getSpecifier() { return \"./target.ts\"; }\n", strict + "\n" + esmodule + "\nexports.getSpecifier = getSpecifier;\nfunction getSpecifier() { return \"./target.ts\"; }"],
  ["export async function foo() { await 0; }\n", strict + "\n" + esmodule + "\nexports.foo = foo;\nasync function foo() { await 0; }"],
  ["export class C { m() { return 1; } }\nnew C();\n", strict + "\n" + esmodule + "\nexports.C = void 0;\nclass C { m() { return 1; } }\nexports.C = C;\nnew C();"],
  ["export default class D { m() {} }\n", strict + "\n" + esmodule + "\nclass D { m() { } }\nexports.default = D;"],
  ["export default class { m() { return 1; } }\n", strict + "\n" + esmodule + "\nclass default_1 { m() { return 1; } }\nexports.default = default_1;"],
  ["export default function g() { return 1; }\ng();\n", strict + "\n" + esmodule + "\nexports.default = g;\nfunction g() { return 1; }\ng();"],
  ["export default function () { return 1; }\n", strict + "\n" + esmodule + "\nexports.default = default_1;\nfunction default_1() { return 1; }"],
  ["const x = 1;\nexport {x};\n", strict + "\n" + esmodule + "\nexports.x = void 0;\nconst x = 1;\nexports.x = x;"],
  ["const x = 1;\nexport { x as y };\n", strict + "\n" + esmodule + "\nexports.y = void 0;\nconst x = 1;\nexports.y = x;"],
  ["export const a = 1;\nexport { a as b };\n", strict + "\n" + esmodule + "\nexports.b = exports.a = void 0;\nexports.a = 1;\nexports.b = exports.a;"],
  ["declare const z: any;\nexport { z };\n", strict + "\n" + esmodule + "\nexports.z = void 0;"],
  ["function f() {}\nexport { f };\n", strict + "\n" + esmodule + "\nexports.f = f;\nfunction f() { }"],
  ["function f() {}\nexport { f as default };\n", strict + "\n" + esmodule + "\nexports.default = f;\nfunction f() { }"],
  ["export const f = () => 1;\nf();\n", strict + "\n" + esmodule + "\nexports.f = void 0;\nconst f = () => 1;\nexports.f = f;\n(0, exports.f)();"],
  ["const x = 1 + 2;\nexport {x};\nconsole.log(x);\n", strict + "\n" + esmodule + "\nexports.x = void 0;\nconst x = 1 + 2;\nexports.x = x;\nconsole.log(x);"],
  ["const x = <T>() => <T><any>(void 0);\nexport {x};\n", strict + "\n" + esmodule + "\nexports.x = void 0;\nconst x = () => (void 0);\nexports.x = x;"],
  ["declare var dec: any\n\n@dec()\nclass B {}\nexport {};\n", strict + "\n" + esmodule + "\n@dec() class B { }"],
  ["import { value } from \"provider\";\nvalue;\n", strict + "\n" + esmodule + "\nconst provider_1 = require(\"provider\");\nprovider_1.value;"],
  ["import { foo } from \"#/foo.js\";\nfoo;\n", strict + "\n" + esmodule + "\nconst foo_js_1 = require(\"#/foo.js\");\nfoo_js_1.foo;"],
  ["import { a as b } from \"./m\";\nb;\n", strict + "\n" + esmodule + "\nconst m_1 = require(\"./m\");\nm_1.a;"],
  ["import \"./m\";\n", strict + "\n" + esmodule + "\nrequire(\"./m\");"],
  ["import foo = require(\"./other.cjs\");\nexport = foo;\n", strict + "\nconst foo = require(\"./other.cjs\");\nmodule.exports = foo;"],
  ["function foo(args) {\n  const { bar, ...extraArgs } = args;\n  return extraArgs;\n}\nexport = foo;\n", strict + "\nfunction foo(args) { const { bar, ...extraArgs } = args; return extraArgs; }\nmodule.exports = foo;"],
] {
  let source = row[0]
  let want = row[1]
  let file = parsed("a.cts", source)
  let got = printer.emit(file, false)?.code
  assert got == want, source + "\ngot: " + got + "\nwant: " + want
}

let enum_basic = emitted("a.cts", "export enum E { A, B }\n").split("\n")
assert enum_basic.len() == 5 and enum_basic[0] == strict and enum_basic[1] == esmodule
assert enum_basic[2] == "exports.E = void 0;" and enum_basic[3] == "var E;"
assert enum_basic[4] == "(function (E) { E[E[\"A\"] = 0] = \"A\"; E[E[\"B\"] = 1] = \"B\"; })(E || (exports.E = E = {}));"

let ns_basic = emitted("a.cts", "export namespace N { export const x = 1; }\nN.x;\n").split("\n")
assert ns_basic.len() == 6 and ns_basic[2] == "exports.N = void 0;" and ns_basic[3] == "var N;"
assert ns_basic[4] == "(function (N) { N.x = 1; })(N || (exports.N = N = {}));" and ns_basic[5] == "N.x;"

let ns_nested = emitted("a.cts", "export namespace N { export enum E { A } }\nN.E.A;\n").split("\n")
assert ns_nested[2] == "exports.N = void 0;" and ns_nested[3] == "var N;"
assert ns_nested[4] == "(function (N) { let E; (function (E) { E[E[\"A\"] = 0] = \"A\"; })(E = N.E || (N.E = {})); })(N || (exports.N = N = {}));"

let const_enum = emitted("a.cts", "export const enum C { A }\nC.A;\n").split("\n")
assert const_enum.len() == 3 and const_enum[2] == "0;"

let ambient_global = emitted("a.cts", "declare global {\n  var x: number;\n}\nexport const a = 1;\n").split("\n")
assert ambient_global.len() == 4 and ambient_global[2] == "exports.a = void 0;" and ambient_global[3] == "exports.a = 1;"

let ambient_module = emitted("a.cts", "declare module \"m\" {\n  const x: number;\n}\nexport {};\n").split("\n")
assert ambient_module.len() == 2 and ambient_module[1] == esmodule

let two_enums = emitted("a.cts", "export enum E { A }\nexport enum F { B }\n").split("\n")
assert two_enums.len() == 7 and two_enums[2] == "exports.F = exports.E = void 0;"
assert two_enums[4] == "(function (E) { E[E[\"A\"] = 0] = \"A\"; })(E || (exports.E = E = {}));"
assert two_enums[6] == "(function (F) { F[F[\"B\"] = 0] = \"B\"; })(F || (exports.F = F = {}));"

let enum_alias = emitted("a.cts", "export enum E { A }\nexport { E as F };\n").split("\n")
assert enum_alias.len() == 5 and enum_alias[2] == "exports.F = exports.E = void 0;"
assert enum_alias[4] == "(function (E) { E[E[\"A\"] = 0] = \"A\"; })(E || (exports.F = exports.E = E = {}));"

let local_alias = emitted("a.cts", "enum E { A }\nexport { E as F };\n").split("\n")
assert local_alias.len() == 5 and local_alias[2] == "exports.F = void 0;"
assert local_alias[4] == "(function (E) { E[E[\"A\"] = 0] = \"A\"; })(E || (exports.F = E = {}));"

let local_enum = emitted("a.cts", "enum E { A }\nexport { E };\n").split("\n")
assert local_enum.len() == 5 and local_enum[2] == "exports.E = void 0;"
assert local_enum[4] == "(function (E) { E[E[\"A\"] = 0] = \"A\"; })(E || (exports.E = E = {}));"

let merged = emitted("a.cts", "export namespace N { export const x = 1; }\nexport namespace N { export const y = 2; }\n").split("\n")
assert merged.len() == 6 and merged[2] == "exports.N = void 0;"
assert merged[4] == "(function (N) { N.x = 1; })(N || (exports.N = N = {}));"
assert merged[5] == "(function (N) { N.y = 2; })(N || (exports.N = N = {}));"

let unexported_first = emitted("a.cts", "namespace N { export const x = 1; }\nexport namespace N { export const y = 2; }\n").split("\n")
assert unexported_first.len() == 5 and unexported_first[2] == "var N;"
assert unexported_first[3] == "(function (N) { N.x = 1; })(N || (N = {}));"
assert !("exports.N" in emitted("a.cts", "namespace N { export const x = 1; }\nexport namespace N { export const y = 2; }\n"))

let mixed_chain = emitted("a.cts", "export const x = 1;\nexport enum E { A }\n").split("\n")
assert mixed_chain[2] == "exports.E = exports.x = void 0;" and mixed_chain[3] == "exports.x = 1;"

let hoisted_enum = emitted("a.cts", "export enum E { A }\nexport function f() {}\n").split("\n")
assert hoisted_enum.len() == 7 and hoisted_enum[2] == "exports.E = void 0;" and hoisted_enum[3] == "exports.f = f;"
assert hoisted_enum[4] == "var E;" and hoisted_enum[6] == "function f() { }"

let hoisted_ns = emitted("a.cts", "export function f() {}\nexport namespace N { export const x = 1; }\n").split("\n")
assert hoisted_ns.len() == 7 and hoisted_ns[2] == "exports.N = void 0;" and hoisted_ns[3] == "exports.f = f;"
assert hoisted_ns[4] == "function f() { }" and hoisted_ns[5] == "var N;"

let default_ns = emitted("a.cts", "export namespace N { export const x = 1; }\nexport default N;\n").split("\n")
assert default_ns.len() == 6 and default_ns[5] == "exports.default = N;"

let erased_enum = emitted("a.cts", "export const enum E { A = 1 }\nexport { E };\n").split("\n")
assert erased_enum.len() == 2 and erased_enum[1] == esmodule

let dyn = emitted("a.cts", "export const a = import(\"./a\");\n").split("\n")
assert dyn.len() == 7 and dyn[3].starts_with("var __importStar = ") and dyn[4] == esmodule
assert dyn[5] == "exports.a = void 0;" and dyn[6] == "exports.a = Promise.resolve().then(() => __importStar(require(\"./a\")));"

let annotated = emitted("a.cts", "import d from \"./m\";\nconst b: T = d;\n").split("\n")
assert annotated.len() == 5 and annotated[3] == "const m_1 = __importDefault(require(\"./m\"));"
assert annotated[4] == "const b = m_1.default;"

let computed = emitted("a.cts", "const v = import(expr);\n").split("\n")
assert computed.len() == 6 and computed[5] == r"""const v = Promise.resolve(`${expr}`).then(s => __importStar(require(s)));"""

let chained = emitted("a.cts", "import(\"./foo\").then(x => x);\n").split("\n")
assert chained.len() == 6 and chained[5] == "Promise.resolve().then(() => __importStar(require(\"./foo\"))).then(x => x);"

let calls = emitted("a.cts", "import { getSpecifier } from \"./specifier.cjs\";\nimport(getSpecifier());\nimport(`./target.ts`);\n").split("\n")
assert calls.len() == 8 and calls[5] == "const specifier_cjs_1 = require(\"./specifier.cjs\");"
assert calls[6] == r"""Promise.resolve(`${(0, specifier_cjs_1.getSpecifier)()}`).then(s => __importStar(require(s)));"""
assert calls[7] == "Promise.resolve().then(() => __importStar(require(`./target.ts`)));"

let source_call = emitted("a.cts", "export const a = import.source(\"./a.ts\");\n").split("\n")
assert source_call.len() == 4 and source_call[1] == esmodule and source_call[2] == "exports.a = void 0;"
assert source_call[3] == "exports.a = import.source(\"./a.ts\");"

let source_import = emitted("a.cts", "import source a from \"./a.wasm\";\nconst b = a;\nconst c = import.source(\"./a.wasm\");\n").split("\n")
assert source_import.len() == 6 and source_import[1].starts_with("var __importDefault = ")
assert source_import[3] == "const a_wasm_1 = __importDefault(require(\"./a.wasm\"));"
assert source_import[4] == "const b = a_wasm_1.default;" and source_import[5] == "const c = import.source(\"./a.wasm\");"

let star = emitted("a.cts", "import * as ns from \"./m\";\nns.a();\n").split("\n")
assert star.len() == 7 and star[0] == strict
assert star[1].starts_with("var __createBinding = (this && this.__createBinding) || ")
assert star[2].starts_with("var __setModuleDefault = (this && this.__setModuleDefault) || ")
assert star[3].starts_with("var __importStar = (this && this.__importStar) || ")
assert star[4] == esmodule and star[5] == "const ns = __importStar(require(\"./m\"));" and star[6] == "ns.a();"

let def = emitted("a.cts", "import d from \"./m\";\nd();\n").split("\n")
assert def.len() == 5 and def[0] == strict
assert def[1].starts_with("var __importDefault = (this && this.__importDefault) || ")
assert def[2] == esmodule and def[3] == "const m_1 = __importDefault(require(\"./m\"));" and def[4] == "(0, m_1.default)();"

let mixed = emitted("a.cts", "import d, { a } from \"./m\";\nd();\na();\n").split("\n")
assert mixed.len() == 8 and mixed[0] == strict and mixed[1].starts_with("var __createBinding = ")
assert mixed[3].starts_with("var __importStar = ")
assert mixed[5] == "const m_1 = __importStar(require(\"./m\"));"
assert mixed[6] == "(0, m_1.default)();" and mixed[7] == "(0, m_1.a)();"

let both = emitted("a.cts", "import d, * as ns from \"./m\";\nd();\nns.a();\n").split("\n")
assert both[3].starts_with("var __importStar = ") and both[5] == "const m_1 = __importStar(require(\"./m\")), ns = m_1;"
assert both[6] == "(0, m_1.default)();" and both[7] == "ns.a();"

let rule = emitted("a.cts", "export { a } from \"./m\";\n").split("\n")
assert rule.len() == 5 and rule[0] == strict and rule[1] == esmodule and rule[2] == "exports.a = void 0;"
assert rule[3] == "var m_1 = require(\"./m\");"
assert rule[4] == "Object.defineProperty(exports, \"a\", { enumerable: true, get: function () { return m_1.a; } });"

let stars = emitted("a.cts", "export * from \"./m\";\n").split("\n")
assert stars.len() == 5 and stars[0] == strict
assert stars[1].starts_with("var __createBinding = ") and stars[2].starts_with("var __exportStar = ")
assert stars[3] == esmodule and stars[4] == "__exportStar(require(\"./m\"), exports);"

let alias = emitted("a.cts", "export * as ns from \"./m\";\n").split("\n")
assert alias.len() == 7 and alias[3].starts_with("var __importStar = ")
assert alias[4] == esmodule and alias[5] == "exports.ns = void 0;" and alias[6] == "exports.ns = __importStar(require(\"./m\"));"

let re_default = emitted("a.cts", "export { default as x } from \"./m\";\n").split("\n")
assert re_default.len() == 6 and re_default[0] == strict and re_default[1].starts_with("var __importDefault = ")
assert re_default[2] == esmodule and re_default[3] == "exports.x = void 0;" and re_default[4] == "var m_1 = require(\"./m\");"
assert re_default[5] == "Object.defineProperty(exports, \"x\", { enumerable: true, get: function () { return __importDefault(m_1).default; } });"

let re_default_name = emitted("a.cts", "export { a as default } from \"./m\";\n").split("\n")
assert re_default_name.len() == 5 and re_default_name[1] == esmodule and re_default_name[2] == "exports.default = void 0;"
assert re_default_name[3] == "var m_1 = require(\"./m\");"
assert re_default_name[4] == "Object.defineProperty(exports, \"default\", { enumerable: true, get: function () { return m_1.a; } });"

let re_mixed = emitted("a.cts", "export { default as x, a } from \"./m\";\n").split("\n")
assert re_mixed.len() == 7 and re_mixed[1].starts_with("var __importDefault = ") and re_mixed[3] == "exports.a = exports.x = void 0;"
assert re_mixed[5] == "Object.defineProperty(exports, \"x\", { enumerable: true, get: function () { return __importDefault(m_1).default; } });"
assert re_mixed[6] == "Object.defineProperty(exports, \"a\", { enumerable: true, get: function () { return m_1.a; } });"

let named_default = emitted("a.cts", "import { default as d } from \"./m\";\nd();\n").split("\n")
assert named_default.len() == 5 and named_default[1].starts_with("var __importDefault = ")
assert named_default[3] == "const m_1 = __importDefault(require(\"./m\"));" and named_default[4] == "(0, m_1.default)();"

let named_default_unused = emitted("a.cts", "import { default as d } from \"./m\";\n").split("\n")
assert named_default_unused.len() == 2 and named_default_unused[1] == esmodule

let named_default_mixed = emitted("a.cts", "import { default as d, a } from \"./m\";\nd();\na();\n").split("\n")
assert named_default_mixed.len() == 8 and named_default_mixed[1].starts_with("var __createBinding = ")
assert named_default_mixed[5] == "const m_1 = __importStar(require(\"./m\"));"
assert named_default_mixed[6] == "(0, m_1.default)();" and named_default_mixed[7] == "(0, m_1.a)();"

let pat_obj = emitted("a.cts", "export const { a, b } = obj;\nconsole.log(a, b);\n").split("\n")
assert pat_obj.len() == 5 and pat_obj[2] == "exports.b = exports.a = void 0;"
assert pat_obj[3] == "({ a: exports.a, b: exports.b } = obj);" and pat_obj[4] == "console.log(exports.a, exports.b);"

let pat_arr = emitted("a.cts", "export var [x, y] = arr;\n").split("\n")
assert pat_arr.len() == 4 and pat_arr[2] == "exports.y = exports.x = void 0;" and pat_arr[3] == "[exports.x, exports.y] = arr;"

let pat_rename = emitted("a.cts", "export const { a: y = 1 } = obj;\nconsole.log(y);\n").split("\n")
assert pat_rename[2] == "exports.y = void 0;" and pat_rename[3] == "({ a: exports.y = 1 } = obj);" and pat_rename[4] == "console.log(exports.y);"

let pat_rest = emitted("a.cts", "export let { a, ...rest } = obj;\n").split("\n")
assert pat_rest[2] == "exports.rest = exports.a = void 0;" and pat_rest[3] == "({ a: exports.a, ...exports.rest } = obj);"

let pat_nested = emitted("a.cts", "export const { a: { b } } = obj;\nexport const { [k]: v } = obj;\n").split("\n")
assert pat_nested.len() == 5 and pat_nested[2] == "exports.v = exports.b = void 0;"
assert pat_nested[3] == "({ a: { b: exports.b } } = obj);" and pat_nested[4] == "({ [k]: exports.v } = obj);"

let pat_multi = emitted("a.cts", "export const { a } = obj, b = 2;\n").split("\n")
assert pat_multi[2] == "exports.b = exports.a = void 0;" and pat_multi[3] == "({ a: exports.a } = obj, exports.b = 2);"

let pat_arr_rest = emitted("a.cts", "export const [a = 1, ...r] = arr;\n").split("\n")
assert pat_arr_rest[2] == "exports.r = exports.a = void 0;" and pat_arr_rest[3] == "[exports.a = 1, ...exports.r] = arr;"

let uninit = emitted("a.cts", "export let a;\nexport var b;\n").split("\n")
assert uninit.len() == 3 and uninit[2] == "exports.b = exports.a = void 0;"

let meta = emitted("a.cts", "export const u = import.meta.url;\n").split("\n")
assert meta.len() == 4 and meta[2] == "exports.u = void 0;" and meta[3] == "exports.u = import.meta.url;"

let import_default = emitted("a.cts", "import d from \"./m\";\nexport { d };\n").split("\n")
assert import_default.len() == 6 and import_default[0] == strict
assert import_default[1].starts_with("var __importDefault = ") and import_default[2] == esmodule
assert import_default[3] == "exports.d = void 0;" and import_default[4] == "const m_1 = __importDefault(require(\"./m\"));"
assert import_default[5] == "exports.d = m_1.default;"

let import_named = emitted("a.cts", "import { a } from \"./m\";\nexport { a };\n").split("\n")
assert import_named.len() == 5 and import_named[2] == "exports.a = void 0;"
assert import_named[3] == "const m_1 = require(\"./m\");"
assert import_named[4] == "Object.defineProperty(exports, \"a\", { enumerable: true, get: function () { return m_1.a; } });"

let import_alias = emitted("a.cts", "import { a as b } from \"./m\";\nexport { b as c };\n").split("\n")
assert import_alias.len() == 5 and import_alias[2] == "exports.c = void 0;"
assert import_alias[4] == "Object.defineProperty(exports, \"c\", { enumerable: true, get: function () { return m_1.a; } });"

let ns_export = emitted("a.cts", "import * as ns from \"./m\";\nexport { ns };\n").split("\n")
assert ns_export.len() == 8 and ns_export[3].starts_with("var __importStar = ")
assert ns_export[4] == esmodule and ns_export[5] == "exports.ns = void 0;"
assert ns_export[6] == "const ns = __importStar(require(\"./m\"));" and ns_export[7] == "exports.ns = ns;"

let ns_alias = emitted("a.cts", "import * as ns from \"./m\";\nexport { ns as n };\n").split("\n")
assert ns_alias.len() == 8 and ns_alias[5] == "exports.n = void 0;" and ns_alias[7] == "exports.n = ns;"

let both_export = emitted("a.cts", "import d, * as ns from \"./m\";\nd();\nns.a();\nexport { ns, d };\n").split("\n")
assert both_export.len() == 11 and both_export[4] == esmodule and both_export[5] == "exports.d = exports.ns = void 0;"
assert both_export[6] == "const m_1 = __importStar(require(\"./m\")), ns = m_1;"
assert both_export[7] == "exports.d = m_1.default;" and both_export[8] == "exports.ns = ns;"
assert both_export[9] == "(0, m_1.default)();" and both_export[10] == "ns.a();"

let mixed_exports = emitted("a.cts", "import d, { a } from \"./m\";\nexport { a, d };\n").split("\n")
assert mixed_exports.len() == 9 and mixed_exports[4] == esmodule and mixed_exports[5] == "exports.d = exports.a = void 0;"
assert mixed_exports[6] == "const m_1 = __importStar(require(\"./m\"));"
assert mixed_exports[7] == "exports.d = m_1.default;"
assert mixed_exports[8] == "Object.defineProperty(exports, \"a\", { enumerable: true, get: function () { return m_1.a; } });"

let named_default_export = emitted("a.cts", "import { default as d } from \"./m\";\nexport { d };\n").split("\n")
assert named_default_export.len() == 6 and named_default_export[1].starts_with("var __importDefault = ")
assert named_default_export[3] == "exports.d = void 0;" and named_default_export[4] == "const m_1 = __importDefault(require(\"./m\"));"
assert named_default_export[5] == "Object.defineProperty(exports, \"d\", { enumerable: true, get: function () { return m_1.default; } });"

let imported_use = emitted("a.cts", "import { a } from \"./m\";\na();\nexport { a };\n").split("\n")
assert imported_use.len() == 6 and imported_use[2] == "exports.a = void 0;"
assert imported_use[3] == "const m_1 = require(\"./m\");"
assert imported_use[4] == "Object.defineProperty(exports, \"a\", { enumerable: true, get: function () { return m_1.a; } });"
assert imported_use[5] == "(0, m_1.a)();"

let import_as_default = emitted("a.cts", "import d from \"./m\";\nexport { d as default };\n").split("\n")
assert import_as_default.len() == 6 and import_as_default[3] == "exports.default = void 0;"
assert import_as_default[5] == "exports.default = m_1.default;"

let export_first = emitted("a.cts", "export { a };\nimport { a } from \"./m\";\n").split("\n")
assert export_first.len() == 5 and export_first[2] == "exports.a = void 0;"
assert export_first[4] == "Object.defineProperty(exports, \"a\", { enumerable: true, get: function () { return m_1.a; } });"

let checks = parsed("a.cts", "import foo = require(\"./other.cjs\");\nexport = foo;\n").checks
assert checks.len() == 1 and checks[0].code == "TS1202" and checks[0].span.start == 0
assert parsed("a.cts", "export = foo;\n").checks.is_empty()
let unused = parsed("a.cts", "import {} from \"./a\";\nimport a = require(\"./a\");\n").checks
assert unused.len() == 1 and unused[0].code == "TS1202" and unused[0].span.start == 22
assert emitted("a.ts", "export const a = 1;\n") == "export const a = 1;"
print "commonjs tests passed"
