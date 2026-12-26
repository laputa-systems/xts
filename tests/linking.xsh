use src.core.model
use src.project.linking

type Case = {name: Str, files: Map[Str], code: Str}
type Refusal = {name: Str, files: Map[Str], message: Str}

## Each module the entry reaches is emitted without its import and export syntax in dependency order, the entry keeps its own exports, and what it re-exports becomes one clause.
for item in [
  Case(name: "chain", files: {"src/index.ts": "export * from './a';\nexport { b as c } from './b';\nexport { d } from './b';\nexport const own = 1;", "src/a.ts": "import { u } from './u';\nexport function a() { return u(); }\nexport const k = 2;", "src/b.ts": "export const b = 1;\nexport const d = 2;\nexport type T = number;", "src/u.ts": "export function u() { return 1; }"}, code: "function u() { return 1; }\nfunction a() { return u(); }\nconst k = 2;\nconst b = 1;\nconst d = 2;\nexport const own = 1;\nexport { b as c, d, a, k };"),
  Case(name: "package-first", files: {"src/index.ts": "import { x } from './a';\nimport { y } from 'pkg';\nexport const z = [x, y];", "src/a.ts": "import { w } from 'other';\nexport function x() { return w; }"}, code: "import { w } from 'other';\nimport { y } from 'pkg';\nfunction x() { return w; }\nexport const z = [x, y];"),
  Case(name: "alias-reexport", files: {"src/index.ts": "export { x } from './a';", "src/a.ts": "const inner = 1;\nexport { inner as x };"}, code: "const inner = 1;\nexport { inner as x };"),
  Case(name: "async-function", files: {"src/index.ts": "import { f } from './a';\nexport const z = f;", "src/a.ts": "export async function f() { await null; }\nexport const g = async () => { await null; };"}, code: "async function f() { await null; }\nconst g = async () => { await null; };\nexport const z = f;"),
  Case(name: "ambient", files: {"src/index.ts": "import { a } from './a';\ndeclare const self: Worker;\nexport const z = self.x + a;", "src/a.ts": "declare const self: Worker;\nexport const a = self.y;"}, code: "const a = self.y;\nexport const z = self.x + a;"),
  Case(name: "this-module", files: {"src/index.ts": "import { a } from './a';\nexport const z = a;", "src/a.ts": "export const a = typeof this;"}, code: "const a = typeof this;\nexport const z = a;"),
  Case(name: "entry-await", files: {"src/index.ts": "import { a } from './a';\nawait null;\nexport const z = a;", "src/a.ts": "export const a = 1;"}, code: "const a = 1;\nawait null;\nexport const z = a;"),
  Case(name: "same-star", files: {"src/index.ts": "export * from './a';\nexport * from './b';", "src/a.ts": "export const v = 1;", "src/b.ts": "export { v } from './a';"}, code: "const v = 1;\nexport { v };"),
  Case(name: "type-only", files: {"src/index.ts": "import { T } from './t';\nimport type { U } from './missing';\nexport const z: T = 1;\nexport type { U };", "src/t.ts": "export type T = number;"}, code: "export const z = 1;"),
  Case(name: "side-effect", files: {"src/index.ts": "import './a';\nexport const z = 1;", "src/a.ts": "console.log(1);\nexport {};"}, code: "console.log(1);\nexport const z = 1;"),
  Case(name: "imported-export", files: {"src/index.ts": "import { a } from './a';\nexport { a };", "src/a.ts": "export const a = 1;"}, code: "const a = 1;\nexport { a };"),
  Case(name: "nested-dir", files: {"src/index.ts": "export { a } from './lib/a.js';", "src/lib/a.ts": "import { b } from '../b';\nexport const a = b;", "src/b.ts": "export const b = 1;"}, code: "const b = 1;\nconst a = b;\nexport { a };"),
  Case(name: "entry-default", files: {"src/index.ts": "import { a } from './a';\nexport default function main() { return a; }", "src/a.ts": "export const a = 1;"}, code: "const a = 1;\nexport default function main() { return a; }"),
  Case(name: "live", files: {"src/index.ts": "export { count, bump } from './a';", "src/a.ts": "export let count = 0;\nexport function bump() { count++; }"}, code: "let count = 0;\nfunction bump() { count++; }\nexport { count, bump };"),
  Case(name: "import-alias", files: {"src/index.ts": "import { a as b } from './a';\nexport const z = b;", "src/a.ts": "export const a = 1;"}, code: "const a = 1;\nconst b = a;\nexport const z = b;"),
  Case(name: "export-alias-read", files: {"src/index.ts": "import { x } from './a';\nexport const z = x;", "src/a.ts": "const inner = 1;\nexport { inner as x };"}, code: "const inner = 1;\nconst x = inner;\nexport const z = x;"),
  Case(name: "default-class", files: {"src/index.ts": "import D from './d';\nexport const z = new D();", "src/d.ts": "export default class D {}"}, code: "class D { }\nexport const z = new D();"),
  Case(name: "default-function-alias", files: {"src/index.ts": "import f from './d';\nexport const z = f();", "src/d.ts": "export default function g() { return 1; }"}, code: "function g() { return 1; }\nconst f = g;\nexport const z = f();"),
  Case(name: "default-expression", files: {"src/index.ts": "import cfg from './d';\nexport const z = cfg;", "src/d.ts": "export default { a: 1 };"}, code: "const default_0 = { a: 1 };\nconst cfg = default_0;\nexport const z = cfg;"),
  Case(name: "default-through-module", files: {"src/index.ts": "import M from './mid';\nexport const z = new M();", "src/mid.ts": "import M from './m';\nexport default M;", "src/m.ts": "export default class M {}"}, code: "class M { }\nexport const z = new M();"),
  Case(name: "default-local", files: {"src/index.ts": "import w from './a';\nexport const z = w;", "src/a.ts": "const v = 1;\nexport default v;"}, code: "const v = 1;\nconst w = v;\nexport const z = w;"),
  Case(name: "default-export-clause", files: {"src/index.ts": "import w from './a';\nexport const z = w;", "src/a.ts": "const v = 1;\nexport { v as default };"}, code: "const v = 1;\nconst w = v;\nexport const z = w;"),
  Case(name: "default-snapshot", files: {"src/index.ts": "import w from './a';\nexport const z = w;", "src/a.ts": "let v = 1;\nexport default v;"}, code: "let v = 1;\nconst default_0 = v;\nconst w = default_0;\nexport const z = w;"),
  Case(name: "default-snapshot-later", files: {"src/index.ts": "import w from './a';\nexport const z = w;", "src/a.ts": "let v = 1;\nexport default v;\nv = 2;"}, code: "let v = 1;\nconst default_0 = v;\nv = 2;\nconst w = default_0;\nexport const z = w;"),
  Case(name: "default-name-taken", files: {"src/index.ts": "import cfg from './d';\nexport const z = cfg;", "src/d.ts": "const default_0 = 1;\nexport default { a: default_0 };"}, code: "const default_0 = 1;\nconst default_0_ = { a: default_0 };\nconst cfg = default_0_;\nexport const z = cfg;"),
  Case(name: "function-never-assigned", files: {"src/index.ts": "import { f as g } from './a';\nexport const z = g.x = 1;", "src/a.ts": "export function f() { return 1; }\nconst o = { f: 1 };\nf.y = o.f == 1 && f === f;"}, code: "function f() { return 1; }\nconst o = { f: 1 };\nf.y = o.f == 1 && f === f;\nconst g = f;\nexport const z = g.x = 1;"),
  Case(name: "default-reexport", files: {"src/index.ts": "export { default } from './d';", "src/d.ts": "export default class D {}"}, code: "class D { }\nexport { D as default };"),
  Case(name: "default-reexport-renamed", files: {"src/index.ts": "export { default as X } from './d';", "src/d.ts": "export default class D {}"}, code: "class D { }\nexport { D as X };"),
  Case(name: "entry-default-expression", files: {"src/index.ts": "import a from './a';\nexport default { a };", "src/a.ts": "export default 1;"}, code: "const default_0 = 1;\nconst a = default_0;\nexport default { a };"),
  Case(name: "shared-names", files: {"src/index.ts": "import { a } from './a';\nimport { b } from './b';\nexport const z = a + b;", "src/a.ts": "const h = 1;\nexport const a = h;", "src/b.ts": "const h = 2;\nexport const b = h;"}, code: "const h = 1;\nconst a = h;\nconst { b } = (() => {\nconst h = 2;\nconst b = h;\nreturn { b };\n})();\nexport const z = a + b;"),
  Case(name: "shared-names-class", files: {"src/index.ts": "import { A } from './a';\nimport B from './b';\nexport const z = [new A(), new B()];", "src/a.ts": "const h = 1;\nexport class A { h = h; }", "src/b.ts": "const h = 2;\nexport default class B { h = h; }"}, code: "const h = 1;\nclass A { h = h; }\nconst { B } = (() => {\nconst h = 2;\nclass B { h = h; }\nreturn { B };\n})();\nexport const z = [new A(), new B()];"),
  Case(name: "outside-files", files: {"src/index.ts": "import { w } from './glue.js';\nimport m from './m.wasm';\nexport const z = [w, m];", "src/glue.js": "", "src/m.wasm": ""}, code: "import { w } from './src/glue.js';\nimport m from './src/m.wasm';\nexport const z = [w, m];"),
  Case(name: "outside-after-code", files: {"src/index.ts": "import { a } from './a';\nimport { w } from './glue.js';\nexport const z = [a, w];", "src/a.ts": "console.log(1);\nexport const a = 1;", "src/glue.js": ""}, code: "import { w } from './src/glue.js';\nconsole.log(1);\nconst a = 1;\nexport const z = [a, w];"),
  Case(name: "unused-import", files: {"src/index.ts": "import { a } from './a';\nexport const z = 1;", "src/a.ts": "export const a = 1;"}, code: "export const z = 1;"),
] {
  let linked = linking.link(linking.discover(item.files, "src/index.ts"), "src/index.ts", .Esm)
  assert linked.diagnostics.is_empty(), item.name
  assert linked.code == item.code, item.name
}

## Modules that share top-level names are kept apart by functions around them, and no source text is renamed: a binding another module reads leaves its function under a name of its own where the bundle uses its name already. Two modules share the import of one package binding.
for item in [
  Case(name: "collision", files: {"src/index.ts": "import { a } from './a';\nconst helper = 1;\nexport const z = a + helper;", "src/a.ts": "const helper = 2;\nexport const a = helper;"}, code: "const { a } = (() => {\nconst helper = 2;\nconst a = helper;\nreturn { a };\n})();\nconst helper = 1;\nexport const z = a + helper;"),
  Case(name: "capture", files: {"src/index.ts": "import { a } from './a';\nexport const z = a + hidden;", "src/a.ts": "export const a = 1;\nexport const hidden = 2;"}, code: "const { a } = (() => {\nconst a = 1;\nconst hidden = 2;\nreturn { a };\n})();\nexport const z = a + hidden;"),
  Case(name: "alias-capture", files: {"src/index.ts": "import { out } from './mid';\nexport const z = out;", "src/mid.ts": "import { a as b } from './m';\nfunction a() { return 'mid'; }\nexport const out = b() + a();", "src/m.ts": "export function a() { return 'm'; }"}, code: "const { a: a_1 } = (() => {\nfunction a() { return 'm'; }\nreturn { a };\n})();\nconst { out } = (() => {\nconst b = a_1;\nfunction a() { return 'mid'; }\nconst out = b() + a();\nreturn { out };\n})();\nexport const z = out;"),
  Case(name: "default-capture", files: {"src/index.ts": "import { out } from './mid';\nexport const z = out;", "src/mid.ts": "import W from './m';\nclass K {}\nexport const out = [W, K];", "src/m.ts": "export default class K {}"}, code: "const { K: K_1 } = (() => {\nclass K { }\nreturn { K };\n})();\nconst { out } = (() => {\nconst W = K_1;\nclass K { }\nconst out = [W, K];\nreturn { out };\n})();\nexport const z = out;"),
  Case(name: "shared-names-assigned", files: {"src/index.ts": "import { f } from './a';\nimport { g } from './b';\nexport const z = [f, g];", "src/a.ts": "const k = 1;\nexport function f() { return k; }", "src/b.ts": "const k = 2;\nexport function g() { return k; }\ng = () => 3;"}, code: "const { f } = (() => {\nconst k = 1;\nfunction f() { return k; }\nreturn { f };\n})();\nconst k = 2;\nfunction g() { return k; }\ng = () => 3;\nexport const z = [f, g];"),
  Case(name: "shared-exports", files: {"src/index.ts": "import { n } from './a';\nimport './b';\nexport const z = n;", "src/a.ts": "export const n = 1;", "src/b.ts": "export const n = 2;"}, code: "const n = 1;\n(() => {\nconst n = 2;\n})();\nexport const z = n;"),
  Case(name: "export-unused", files: {"src/index.ts": "import { a } from './a';\nconst x = 5;\nexport const z = [x, a];", "src/a.ts": "export const x = 1;\nexport const a = x;"}, code: "const { a } = (() => {\nconst x = 1;\nconst a = x;\nreturn { a };\n})();\nconst x = 5;\nexport const z = [x, a];"),
  Case(name: "export-renamed", files: {"src/index.ts": "import { x as y } from './a';\nconst x = 5;\nexport const z = { x, y };", "src/a.ts": "export const x = 1;"}, code: "const { x: x_1 } = (() => {\nconst x = 1;\nreturn { x };\n})();\nconst y = x_1;\nconst x = 5;\nexport const z = { x, y };"),
  Case(name: "export-renamed-name-taken", files: {"src/index.ts": "import { x as y } from './a';\nconst x = 5;\nconst x_1 = 6;\nexport const z = [x, x_1, y];", "src/a.ts": "export const x = 1;"}, code: "const { x: x_2 } = (() => {\nconst x = 1;\nreturn { x };\n})();\nconst y = x_2;\nconst x = 5;\nconst x_1 = 6;\nexport const z = [x, x_1, y];"),
  Case(name: "export-changes-unread", files: {"src/index.ts": "import { bump } from './a';\nconst count = 5;\nexport const z = bump(count);", "src/a.ts": "export let count = 0;\nexport function bump(by) { count += by; return count; }"}, code: "const { bump } = (() => {\nlet count = 0;\nfunction bump(by) { count += by; return count; }\nreturn { bump };\n})();\nconst count = 5;\nexport const z = bump(count);"),
  Case(name: "global-of-module-in-entry", files: {"src/index.ts": "import { b } from './b';\nconst name = 'mine';\nconsole.log(name, b);", "src/b.ts": "export const b = typeof name;"}, code: "const b = typeof name;\n(() => {\nconst name = 'mine';\nconsole.log(name, b);\n})();\nexport {};"),
  Case(name: "global-of-module-in-exporting-entry", files: {"src/index.ts": "import { b } from './b';\nconst name = b;\nexport { name as title };\nexport default function main() { return name; }", "src/b.ts": "export const b = typeof name;"}, code: "const b = typeof name;\nconst { name: name_1, main } = (() => {\nconst name = b;\nfunction main() { return name; }\nreturn { name, main };\n})();\nexport { name_1 as title, main as default };"),
  Case(name: "entry-reexports-shared-name", files: {"src/index.ts": "export { x as y } from './a';\nexport const x = 5;", "src/a.ts": "export const x = 1;"}, code: "const { x: x_1 } = (() => {\nconst x = 1;\nreturn { x };\n})();\nexport const x = 5;\nexport { x_1 as y };"),
  Case(name: "package-shared", files: {"src/index.ts": "import { w, v as u } from 'pkg';\nimport { x } from './a';\nexport const z = [w, u, x];", "src/a.ts": "import { w } from 'pkg';\nexport function x() { return w; }"}, code: "import { w } from 'pkg';\nimport { v as u } from 'pkg';\nfunction x() { return w; }\nexport const z = [w, u, x];"),
  Case(name: "package-shared-whole", files: {"src/index.ts": "import d, { w } from 'pkg';\nimport * as ns from 'other';\nimport { x } from './a';\nexport const z = [d, w, ns, x];", "src/a.ts": "import d, { w } from 'pkg';\nimport * as ns from 'other';\nexport const x = [d, w, ns];"}, code: "import d, { w } from 'pkg';\nimport * as ns from 'other';\nconst x = [d, w, ns];\nexport const z = [d, w, ns, x];"),
  Case(name: "package-from", files: {"src/index.ts": "import { from } from 'pkg';\nimport { x } from './a';\nexport const z = [from, x];", "src/a.ts": "import { from } from 'pkg';\nexport function x() { return from; }"}, code: "import { from } from 'pkg';\nfunction x() { return from; }\nexport const z = [from, x];"),
  Case(name: "package-from-beside", files: {"src/index.ts": "import { w, from } from 'pkg';\nimport { x } from './a';\nexport const z = [w, from, x];", "src/a.ts": "import { w } from 'pkg';\nexport function x() { return w; }"}, code: "import { w } from 'pkg';\nimport { from } from 'pkg';\nfunction x() { return w; }\nexport const z = [w, from, x];"),
  Case(name: "package-from-kept-first", files: {"src/index.ts": "import { from, w } from 'pkg';\nimport { x } from './a';\nexport const z = [w, from, x];", "src/a.ts": "import { from } from 'pkg';\nexport function x() { return from; }"}, code: "import { from } from 'pkg';\nimport { w } from 'pkg';\nfunction x() { return from; }\nexport const z = [w, from, x];"),
  Case(name: "package-as-from", files: {"src/index.ts": "import { x as from, w } from 'pkg';\nimport { y } from './a';\nexport const z = [from, w, y];", "src/a.ts": "import { x as from } from 'pkg';\nexport function y() { return from; }"}, code: "import { x as from } from 'pkg';\nimport { w } from 'pkg';\nfunction y() { return from; }\nexport const z = [from, w, y];"),
  Case(name: "package-default-from", files: {"src/index.ts": "import from, { w } from 'pkg';\nimport { x } from './a';\nexport const z = [from, w, x];", "src/a.ts": "import from from 'pkg';\nexport function x() { return from; }"}, code: "import from from 'pkg';\nimport { w } from 'pkg';\nfunction x() { return from; }\nexport const z = [from, w, x];"),
  Case(name: "package-namespace-from", files: {"src/index.ts": "import d, * as from from 'pkg';\nimport { x } from './a';\nexport const z = [d, from, x];", "src/a.ts": "import * as from from 'pkg';\nexport function x() { return from; }"}, code: "import * as from from 'pkg';\nimport d from 'pkg';\nfunction x() { return from; }\nexport const z = [d, from, x];"),
  Case(name: "package-as", files: {"src/index.ts": "import { as, x as from, w } from 'pkg';\nimport { y } from './a';\nexport const z = [as, from, w, y];", "src/a.ts": "import { as } from 'pkg';\nexport function y() { return as; }"}, code: "import { as } from 'pkg';\nimport { x as from, w } from 'pkg';\nfunction y() { return as; }\nexport const z = [as, from, w, y];"),
  Case(name: "package-as-as", files: {"src/index.ts": "import { as as as, w as x } from 'pkg';\nimport { y } from './a';\nexport const z = [as, x, y];", "src/a.ts": "import { as } from 'pkg';\nexport function y() { return as; }"}, code: "import { as } from 'pkg';\nimport { w as x } from 'pkg';\nfunction y() { return as; }\nexport const z = [as, x, y];"),
  Case(name: "package-specifier-from", files: {"src/index.ts": "import { w, v } from 'a from b';\nimport { x } from './a';\nexport const z = [w, v, x];", "src/a.ts": "import { w } from 'a from b';\nexport function x() { return w; }"}, code: "import { w } from 'a from b';\nimport { v } from 'a from b';\nfunction x() { return w; }\nexport const z = [w, v, x];"),
  Case(name: "package-attributes-from", files: {"src/index.ts": "import { w, v } from 'pkg' with { type: 'x from y' };\nimport { x } from './a';\nexport const z = [w, v, x];", "src/a.ts": "import { w } from 'pkg' with { type: 'x from y' };\nexport function x() { return w; }"}, code: "import { w } from 'pkg' with { type: 'x from y' };\nimport { v } from 'pkg' with { type: 'x from y' };\nfunction x() { return w; }\nexport const z = [w, v, x];"),
  Case(name: "outside-shared", files: {"src/index.ts": "import { w } from './lib/glue.js';\nimport { x } from './lib/a';\nexport const z = [w, x];", "src/lib/a.ts": "import { w } from './glue.js';\nexport const x = w;", "src/lib/glue.js": ""}, code: "import { w } from './src/lib/glue.js';\nconst x = w;\nexport const z = [w, x];"),
] {
  let linked = linking.link(linking.discover(item.files, "src/index.ts"), "src/index.ts", .Esm)
  assert linked.diagnostics.is_empty(), item.name
  assert linked.code == item.code, item.name
}

let aliased = linking.link(linking.discover({"src/index.ts": "const x = 1;\nexport { x as y };\nimport { z } from './z';\nexport { z };", "src/z.ts": "export const z = 1;"}, "src/index.ts"), "src/index.ts", .Esm)
assert aliased.diagnostics.is_empty()
assert aliased.code == "const z = 1;\nconst x = 1;\nexport { x as y, z };"

## What the linker cannot follow without copying a binding that changes, or cannot order, is Unsupported and names its cause.
for item in [
  Refusal(name: "export-changes", files: {"src/index.ts": "import { count as c } from './a';\nconst count = 5;\nexport const z = () => [count, c];", "src/a.ts": "export let count = 0;\nexport function bump() { count++; }"}, message: "src/index.ts binds count of ./a as c, which src/a.ts declares as count, which is not a const or an unassigned function or class"),
  Refusal(name: "function-assigned-beside-local", files: {"src/index.ts": "import { f, patch } from './a';\nimport { g } from './b';\nexport const z = [f, patch, g];", "src/a.ts": "export let f = 1;\nexport const patch = () => { f = 2; };", "src/b.ts": "export let g = 1;\nlet f = 2;\nexport const h = () => { g = f; };"}, message: "src/b.ts declares names of an earlier module and exports g, which is not a const or an unassigned function or class"),
  Refusal(name: "packages-differ", files: {"src/index.ts": "import { w } from 'pkg';\nimport { x } from './a';\nexport const z = [w, x];", "src/a.ts": "import { w } from 'other';\nexport function x() { return w; }"}, message: "w is declared by both src/a.ts and src/index.ts"),
  Refusal(name: "package-string-name", files: {"src/index.ts": "import { w, 'a, b' as v } from 'pkg';\nimport { x } from './a';\nexport const z = [w, v, x];", "src/a.ts": "import { w } from 'pkg';\nexport function x() { return w; }"}, message: "w is declared by both src/a.ts and src/index.ts"),
  Refusal(name: "package-global", files: {"src/index.ts": "import { x } from './a';\nexport const z = () => [w, x];", "src/a.ts": "import { w } from 'pkg';\nexport function x() { return w; }"}, message: "src/index.ts reads w, which src/a.ts declares and src/index.ts does not import"),
  Refusal(name: "eval", files: {"src/index.ts": "import { a } from './a';\nconst x = 5;\nexport const z = [x, a];", "src/a.ts": "const x = 1;\nexport const a = eval('x');"}, message: "x is declared by both src/a.ts and src/index.ts"),
  Refusal(name: "awaiting-entry", files: {"src/index.ts": "import { b } from './b';\nconst name = await b;\nexport const z = name;", "src/b.ts": "export const b = typeof name;"}, message: "src/b.ts reads name, which src/index.ts declares and src/b.ts does not import"),
  Refusal(name: "cycle", files: {"src/index.ts": "import { a } from './a';\nexport const z = a;", "src/a.ts": "import { z } from './index';\nexport const a = z;"}, message: "src/index.ts is part of an import cycle"),
  Refusal(name: "ambient-export", files: {"src/index.ts": "import { x } from './a';\nexport const z = x;", "src/a.ts": "export declare const x: number;"}, message: "src/a.ts exports x, which it only declares"),
  Refusal(name: "await", files: {"src/index.ts": "import { a } from './a';\nexport const z = a;", "src/a.ts": "console.log(1);\nawait null;\nexport const a = 1;"}, message: "src/a.ts has a top-level await, which the modules beside it do not wait for"),
  Refusal(name: "for-await", files: {"src/index.ts": "import './a';\nexport const z = 1;", "src/a.ts": "for await (const x of []) { console.log(x); }\nexport {};"}, message: "src/a.ts has a top-level await, which the modules beside it do not wait for"),
  Refusal(name: "package-after-code", files: {"src/index.ts": "import { x } from './a';\nimport { y } from 'pkg';\nexport const z = y + x;", "src/a.ts": "export const x = 1;"}, message: "src/index.ts imports a package after an earlier module has run code, and the bundle imports packages first"),
  Refusal(name: "package-effect-after-code", files: {"src/index.ts": "import './a';\nimport 'pkg';\nexport const z = 1;", "src/a.ts": "console.log(1);\nexport {};"}, message: "src/index.ts imports a package after an earlier module has run code, and the bundle imports packages first"),
  Refusal(name: "namespace", files: {"src/index.ts": "import * as ns from './a';\nexport const z = ns.a;", "src/a.ts": "export const a = 1;"}, message: "src/index.ts takes a namespace binding from ./a"),
  Refusal(name: "export-alias-mutable", files: {"src/index.ts": "import { x } from './a';\nexport const z = x;", "src/a.ts": "let inner = 1;\nexport { inner as x };"}, message: "src/index.ts binds x of ./a as x, which src/a.ts declares as inner, which is not a const or an unassigned function or class"),
  Refusal(name: "alias-mutable", files: {"src/index.ts": "import { a as b } from './a';\nexport const z = b;", "src/a.ts": "export let a = 1;"}, message: "src/index.ts binds a of ./a as b, which src/a.ts declares as a, which is not a const or an unassigned function or class"),
  Refusal(name: "alias-function-assigned", files: {"src/index.ts": "import { f as g, patch } from './a';\nexport const z = [g, patch];", "src/a.ts": "export function f() { return 1; }\nexport function patch() { f = () => 2; }"}, message: "src/index.ts binds f of ./a as g, which src/a.ts declares as f, which is not a const or an unassigned function or class"),
  Refusal(name: "alias-function-incremented", files: {"src/index.ts": "import { f as g } from './a';\nexport const z = g;", "src/a.ts": "export function f() {}\nf++;"}, message: "src/index.ts binds f of ./a as g, which src/a.ts declares as f, which is not a const or an unassigned function or class"),
  Refusal(name: "alias-class-looped", files: {"src/index.ts": "import { C as D } from './a';\nexport const z = D;", "src/a.ts": "export class C {}\nfor (C of []) {}"}, message: "src/index.ts binds C of ./a as D, which src/a.ts declares as C, which is not a const or an unassigned function or class"),
  Refusal(name: "outside-json", files: {"src/index.ts": "import d from './d.json';\nexport const z = d;", "src/d.json": "{}"}, message: "src/index.ts imports ./d.json, which is not a module of the project"),
  Refusal(name: "outside-mts", files: {"src/index.ts": "import { d } from './d.mts';\nexport const z = d;", "src/d.mts": ""}, message: "src/index.ts imports ./d.mts, which is not a module of the project"),
  Refusal(name: "default-anonymous-function", files: {"src/index.ts": "import f from './a';\nexport const z = f;", "src/a.ts": "export default () => 1;"}, message: "src/a.ts has a default export that is an anonymous function or class"),
  Refusal(name: "default-anonymous-class", files: {"src/index.ts": "import C from './a';\nexport const z = C;", "src/a.ts": "export default class {}"}, message: "src/a.ts has an anonymous default export"),
  Refusal(name: "default-package", files: {"src/index.ts": "import q from './a';\nexport const z = q;", "src/a.ts": "import q from 'pkg';\nexport default q;"}, message: "src/a.ts declares default in a form the linker cannot follow"),
  Refusal(name: "outside-reexport", files: {"src/index.ts": "export { w } from './glue.js';", "src/glue.js": ""}, message: "src/index.ts re-exports ./glue.js, which stays outside the bundle"),
  Refusal(name: "shared-names-mutable", files: {"src/index.ts": "import { n } from './a';\nimport { m } from './b';\nexport const z = n + m;", "src/a.ts": "const k = 1;\nexport let n = k;", "src/b.ts": "const k = 2;\nexport let m = k;"}, message: "src/b.ts declares names of an earlier module and exports m, which is not a const or an unassigned function or class"),
  Refusal(name: "namespace-reexport", files: {"src/index.ts": "export * as ns from './a';", "src/a.ts": "export const a = 1;"}, message: "src/index.ts takes a namespace binding from ./a"),
  Refusal(name: "ambiguous", files: {"src/index.ts": "export * from './a';\nexport * from './b';", "src/a.ts": "export const v = 1;", "src/b.ts": "export const v = 2;"}, message: "v is declared by both src/a.ts and src/b.ts"),
  Refusal(name: "missing", files: {"src/index.ts": "import { a } from './nowhere';\nexport const z = a;"}, message: "src/index.ts imports ./nowhere, which is not a module of the project"),
  Refusal(name: "script", files: {"src/index.ts": "import { a } from './a';\nexport const z = a;", "src/a.ts": "var a = 1;"}, message: "src/a.ts is a script, not a library module"),
  Refusal(name: "absent-export", files: {"src/index.ts": "import { a } from './a';\nexport const z = a;", "src/a.ts": "export const b = 1;"}, message: "./a does not export a"),
  Refusal(name: "directory", files: {"src/index.ts": "import { a } from '..';\nexport const z = a;"}, message: "src/index.ts imports .., which is not a module of the project"),
  Refusal(name: "attributes", files: {"src/index.ts": "import { a } from './a.json' with { type: 'json' };\nexport const z = a;", "src/a.json.ts": "export const a = 1;"}, message: "src/index.ts imports ./a.json with attributes"),
] {
  let linked = linking.link(linking.discover(item.files, "src/index.ts"), "src/index.ts", .Esm)
  assert linked.code == "", item.name
  assert linked.diagnostics.len() == 1, item.name
  assert linked.diagnostics[0].category == .Unsupported, item.name
  assert linked.diagnostics[0].message == item.message, item.name
}

## An iife bundle is one arrow function called at once, with no exports and no package imports, and its entry may be a script.
for item in [
  Case(name: "iife-chain", files: {"src/index.ts": "import { a } from './a';\nconsole.log(a);", "src/a.ts": "export const a = 1;"}, code: "(() => {\nconst a = 1;\nconsole.log(a);\n})();"),
  Case(name: "iife-marker", files: {"src/index.ts": "import { a } from './a';\ndeclare const self: Worker;\nself.postMessage(a);\nexport {};", "src/a.ts": "export const a = 1;"}, code: "(() => {\nconst a = 1;\nself.postMessage(a);\n})();"),
  Case(name: "iife-script", files: {"src/index.ts": "class C extends Base { run() { return this.x; } }\nregister('c', C);"}, code: "(() => {\nclass C extends Base { run() { return this.x; } }\nregister('c', C);\n})();"),
  Case(name: "iife-script-sloppy", files: {"src/index.ts": "undeclared = 1;\nvar v = typeof arguments;"}, code: "(() => {\nundeclared = 1;\nvar v = typeof arguments;\n})();"),
  Case(name: "iife-script-strict", files: {"src/index.ts": "'use strict';\nvar v = 1;"}, code: "(() => {\n'use strict';\nvar v = 1;\n})();"),
  Case(name: "iife-this-inside", files: {"src/index.ts": "class C { x = this; m() { return this; } }\nfunction f(a = this) { return () => this; }\nconst o = { m() { return this; } };\nconsole.log(new C(), f, o);\nexport {};"}, code: "(() => {\nclass C { x = this; m() { return this; } }\nfunction f(a = this) { return () => this; }\nconst o = { m() { return this; } };\nconsole.log(new C(), f, o);\n})();"),
  Case(name: "iife-async", files: {"src/index.ts": "import { f } from './a';\nf();", "src/a.ts": "export async function f() { await null; }"}, code: "(() => {\nasync function f() { await null; }\nf();\n})();"),
] {
  let linked = linking.link(linking.discover(item.files, "src/index.ts"), "src/index.ts", .Iife)
  assert linked.diagnostics.is_empty(), item.name
  assert linked.code == item.code, item.name
}

for item in [
  Refusal(name: "iife-export", files: {"src/index.ts": "export const z = 1;"}, message: "src/index.ts exports z, which an iife cannot keep"),
  Refusal(name: "iife-reexport", files: {"src/index.ts": "import { a } from './a';\nexport { a };", "src/a.ts": "export const a = 1;"}, message: "src/index.ts exports a, which an iife cannot keep"),
  Refusal(name: "iife-outside", files: {"src/index.ts": "import { w } from './glue.js';\nconsole.log(w);\nexport {};", "src/glue.js": ""}, message: "src/index.ts or a module it reaches imports a package or a file outside the bundle, which an iife cannot hold"),
  Refusal(name: "iife-package", files: {"src/index.ts": "import { y } from 'pkg';\nconsole.log(y);"}, message: "src/index.ts or a module it reaches imports a package or a file outside the bundle, which an iife cannot hold"),
  Refusal(name: "iife-await", files: {"src/index.ts": "await null;\nexport {};"}, message: "src/index.ts has a top-level await, which an iife cannot hold"),
  Refusal(name: "iife-this", files: {"src/index.ts": "import { a } from './a';\nconsole.log(typeof this, a);\nexport {};", "src/a.ts": "export const a = 1;"}, message: "src/index.ts reads this outside any function or class, which an iife would make the global object"),
  Refusal(name: "iife-this-module", files: {"src/index.ts": "import { a } from './a';\nconsole.log(a);\nexport {};", "src/a.ts": "export const a = typeof (() => this)();"}, message: "src/a.ts reads this outside any function or class, which an iife would make the global object"),
  Refusal(name: "iife-this-script", files: {"src/index.ts": "console.log(this);"}, message: "src/index.ts reads this outside any function or class, which an iife would make the global object"),
  Refusal(name: "iife-script-import", files: {"src/index.ts": "import './s';\nexport {};", "src/s.ts": "var a = 1;"}, message: "src/s.ts is a script, not a library module"),
] {
  let linked = linking.link(linking.discover(item.files, "src/index.ts"), "src/index.ts", .Iife)
  assert linked.code == "" and linked.diagnostics.len() == 1 and linked.diagnostics[0].message == item.message, item.name
}

## A script is not a library module in an esm bundle.
let esm_script = linking.link(linking.discover({"src/index.ts": "var a = 1;"}, "src/index.ts"), "src/index.ts", .Esm)
assert esm_script.code == "" and esm_script.diagnostics[0].message == "src/index.ts is a script, not a library module"

## A syntax error in a linked module keeps its own diagnostic and category.
let broken = linking.link(linking.discover({"src/index.ts": "import { a } from './a';\nexport const z = a;", "src/a.ts": "export const = ;"}, "src/index.ts"), "src/index.ts", .Esm)
assert broken.code == "" and broken.diagnostics[0].category == .Syntax

## A module no live import reaches is neither read for errors nor included.
let skipped = linking.link(linking.discover({"src/index.ts": "import { T } from './t';\nexport const z: T = 1;", "src/t.ts": "export const = ;"}, "src/index.ts"), "src/index.ts", .Esm)
assert skipped.diagnostics.is_empty() and skipped.code == "export const z = 1;"
print "linking tests pass"

## An outside file is written relative to the bundle's own directory, and a bundle outside the project root cannot name it.
let above = linking.link(linking.discover({"src/index.ts": "import { w } from './glue.js';\nexport const z = w;", "src/glue.js": ""}, "src/index.ts"), "src/index.ts", .Esm, "../")
assert above.diagnostics.is_empty()
assert above.code == "import { w } from '../src/glue.js';\nexport const z = w;"
let apart = linking.link(linking.discover({"src/index.ts": "import { w } from './glue.js';\nexport const z = w;", "src/glue.js": ""}, "src/index.ts"), "src/index.ts", .Esm, "")
assert apart.code == "" and apart.diagnostics[0].message == "src/index.ts imports a file outside the bundle, which stays an import of the bundle, but the bundle is not written below the project root"
