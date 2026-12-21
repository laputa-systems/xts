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
  Case(name: "unused-import", files: {"src/index.ts": "import { a } from './a';\nexport const z = 1;", "src/a.ts": "export const a = 1;"}, code: "export const z = 1;"),
] {
  let linked = linking.link(item.files, "src/index.ts", .Esm)
  assert linked.diagnostics.is_empty(), item.name
  assert linked.code == item.code, item.name
}

let aliased = linking.link({"src/index.ts": "const x = 1;\nexport { x as y };\nimport { z } from './z';\nexport { z };", "src/z.ts": "export const z = 1;"}, "src/index.ts", .Esm)
assert aliased.diagnostics.is_empty()
assert aliased.code == "const z = 1;\nconst x = 1;\nexport { x as y, z };"

## What the linker cannot follow without renaming a binding, or cannot order, is Unsupported and names its cause.
for item in [
  Refusal(name: "cycle", files: {"src/index.ts": "import { a } from './a';\nexport const z = a;", "src/a.ts": "import { z } from './index';\nexport const a = z;"}, message: "src/index.ts is part of an import cycle"),
  Refusal(name: "collision", files: {"src/index.ts": "import { a } from './a';\nconst helper = 1;\nexport const z = a + helper;", "src/a.ts": "const helper = 2;\nexport const a = helper;"}, message: "helper is declared by both src/a.ts and src/index.ts"),
  Refusal(name: "capture", files: {"src/index.ts": "import { a } from './a';\nexport const z = a + hidden;", "src/a.ts": "export const a = 1;\nexport const hidden = 2;"}, message: "src/index.ts reads hidden, which src/a.ts declares and src/index.ts does not import"),
  Refusal(name: "export-alias", files: {"src/index.ts": "import { x } from './a';\nexport const z = x;", "src/a.ts": "const inner = 1;\nexport { inner as x };"}, message: "src/index.ts reads x, which src/a.ts declares as inner"),
  Refusal(name: "ambient-export", files: {"src/index.ts": "import { x } from './a';\nexport const z = x;", "src/a.ts": "export declare const x: number;"}, message: "src/a.ts exports x, which it only declares"),
  Refusal(name: "export-alias-chain", files: {"src/index.ts": "import { x } from './mid';\nexport const z = x;", "src/mid.ts": "export { x } from './a';", "src/a.ts": "const inner = 1;\nexport { inner as x };"}, message: "src/index.ts reads x, which src/a.ts declares as inner"),
  Refusal(name: "export-alias-in-function", files: {"src/index.ts": "import { x } from './a';\nexport function f() { return x; }", "src/a.ts": "const inner = 1;\nexport { inner as x };"}, message: "src/index.ts reads x, which src/a.ts declares as inner"),
  Refusal(name: "await", files: {"src/index.ts": "import { a } from './a';\nexport const z = a;", "src/a.ts": "console.log(1);\nawait null;\nexport const a = 1;"}, message: "src/a.ts has a top-level await, which the modules beside it do not wait for"),
  Refusal(name: "for-await", files: {"src/index.ts": "import './a';\nexport const z = 1;", "src/a.ts": "for await (const x of []) { console.log(x); }\nexport {};"}, message: "src/a.ts has a top-level await, which the modules beside it do not wait for"),
  Refusal(name: "package-after-code", files: {"src/index.ts": "import { x } from './a';\nimport { y } from 'pkg';\nexport const z = y + x;", "src/a.ts": "export const x = 1;"}, message: "src/index.ts imports a package after an earlier module has run code, and the bundle imports packages first"),
  Refusal(name: "package-effect-after-code", files: {"src/index.ts": "import './a';\nimport 'pkg';\nexport const z = 1;", "src/a.ts": "console.log(1);\nexport {};"}, message: "src/index.ts imports a package after an earlier module has run code, and the bundle imports packages first"),
  Refusal(name: "alias", files: {"src/index.ts": "import { a as b } from './a';\nexport const z = b;", "src/a.ts": "export const a = 1;"}, message: "src/index.ts renames the import a as b"),
  Refusal(name: "namespace", files: {"src/index.ts": "import * as ns from './a';\nexport const z = ns.a;", "src/a.ts": "export const a = 1;"}, message: "src/index.ts takes a default or namespace binding from ./a"),
  Refusal(name: "default-import", files: {"src/index.ts": "import a from './a';\nexport const z = a;", "src/a.ts": "export default 1;"}, message: "src/index.ts takes a default or namespace binding from ./a"),
  Refusal(name: "default-export", files: {"src/index.ts": "import { b } from './a';\nexport const z = b;", "src/a.ts": "export default function f() {}\nexport const b = 1;"}, message: "src/a.ts has an unsupported emission"),
  Refusal(name: "namespace-reexport", files: {"src/index.ts": "export * as ns from './a';", "src/a.ts": "export const a = 1;"}, message: "src/index.ts takes a default or namespace binding from ./a"),
  Refusal(name: "ambiguous", files: {"src/index.ts": "export * from './a';\nexport * from './b';", "src/a.ts": "export const v = 1;", "src/b.ts": "export const v = 2;"}, message: "v is declared by both src/a.ts and src/b.ts"),
  Refusal(name: "missing", files: {"src/index.ts": "import { a } from './nowhere';\nexport const z = a;"}, message: "src/index.ts imports ./nowhere, which is not a module of the project"),
  Refusal(name: "script", files: {"src/index.ts": "import { a } from './a';\nexport const z = a;", "src/a.ts": "var a = 1;"}, message: "src/a.ts is a script, not a library module"),
  Refusal(name: "absent-export", files: {"src/index.ts": "import { a } from './a';\nexport const z = a;", "src/a.ts": "export const b = 1;"}, message: "./a does not export a"),
  Refusal(name: "directory", files: {"src/index.ts": "import { a } from '..';\nexport const z = a;"}, message: "src/index.ts imports .., which is not a module of the project"),
  Refusal(name: "attributes", files: {"src/index.ts": "import { a } from './a.json' with { type: 'json' };\nexport const z = a;", "src/a.json.ts": "export const a = 1;"}, message: "src/index.ts imports ./a.json with attributes"),
] {
  let linked = linking.link(item.files, "src/index.ts", .Esm)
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
  let linked = linking.link(item.files, "src/index.ts", .Iife)
  assert linked.diagnostics.is_empty(), item.name
  assert linked.code == item.code, item.name
}

for item in [
  Refusal(name: "iife-export", files: {"src/index.ts": "export const z = 1;"}, message: "src/index.ts exports z, which an iife cannot keep"),
  Refusal(name: "iife-reexport", files: {"src/index.ts": "import { a } from './a';\nexport { a };", "src/a.ts": "export const a = 1;"}, message: "src/index.ts exports a, which an iife cannot keep"),
  Refusal(name: "iife-package", files: {"src/index.ts": "import { y } from 'pkg';\nconsole.log(y);"}, message: "src/index.ts or a module it reaches imports a package, which an iife cannot hold"),
  Refusal(name: "iife-await", files: {"src/index.ts": "await null;\nexport {};"}, message: "src/index.ts has a top-level await, which an iife cannot hold"),
  Refusal(name: "iife-this", files: {"src/index.ts": "import { a } from './a';\nconsole.log(typeof this, a);\nexport {};", "src/a.ts": "export const a = 1;"}, message: "src/index.ts reads this outside any function or class, which an iife would make the global object"),
  Refusal(name: "iife-this-module", files: {"src/index.ts": "import { a } from './a';\nconsole.log(a);\nexport {};", "src/a.ts": "export const a = typeof (() => this)();"}, message: "src/a.ts reads this outside any function or class, which an iife would make the global object"),
  Refusal(name: "iife-this-script", files: {"src/index.ts": "console.log(this);"}, message: "src/index.ts reads this outside any function or class, which an iife would make the global object"),
  Refusal(name: "iife-script-import", files: {"src/index.ts": "import './s';\nexport {};", "src/s.ts": "var a = 1;"}, message: "src/s.ts is a script, not a library module"),
] {
  let linked = linking.link(item.files, "src/index.ts", .Iife)
  assert linked.code == "" and linked.diagnostics.len() == 1 and linked.diagnostics[0].message == item.message, item.name
}

## A script is not a library module in an esm bundle.
let esm_script = linking.link({"src/index.ts": "var a = 1;"}, "src/index.ts", .Esm)
assert esm_script.code == "" and esm_script.diagnostics[0].message == "src/index.ts is a script, not a library module"

## A syntax error in a linked module keeps its own diagnostic and category.
let broken = linking.link({"src/index.ts": "import { a } from './a';\nexport const z = a;", "src/a.ts": "export const = ;"}, "src/index.ts", .Esm)
assert broken.code == "" and broken.diagnostics[0].category == .Syntax

## A module no live import reaches is neither read for errors nor included.
let skipped = linking.link({"src/index.ts": "import { T } from './t';\nexport const z: T = 1;", "src/t.ts": "export const = ;"}, "src/index.ts", .Esm)
assert skipped.diagnostics.is_empty() and skipped.code == "export const z = 1;"
print "linking tests pass"
