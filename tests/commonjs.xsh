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

pure refused(name: Str, text: Str) -> Bool {
  printer.emit(parsed(name, text), false) is Err(.Unsupported)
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

for source in [
  "export enum E { A, B }\n",
  "import * as ns from \"./m\";\nns;\n",
  "import d from \"./m\";\nd;\n",
  "export const a = import(\"./a\");\n",
  "export { a } from \"./m\";\n",
  "export * from \"./m\";\n",
] {
  assert refused("a.cts", source), source
}

let checks = parsed("a.cts", "import foo = require(\"./other.cjs\");\nexport = foo;\n").checks
assert checks.len() == 1 and checks[0].code == "TS1202" and checks[0].span.start == 0
assert parsed("a.cts", "export = foo;\n").checks.is_empty()
let unused = parsed("a.cts", "import {} from \"./a\";\nimport a = require(\"./a\");\n").checks
assert unused.len() == 1 and unused[0].code == "TS1202" and unused[0].span.start == 22
assert emitted("a.ts", "export const a = 1;\n") == "export const a = 1;"
print "commonjs tests passed"
