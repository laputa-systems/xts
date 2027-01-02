use src.build.modules
use src.core.model
use src.project.program

let config = p"tests/project/tsconfig.json".read_text()?
const ambient = "declare function print(x: number): void;"

pure project(files: Map[Str]) -> Map[Str] {
  var out = files
  out["tsconfig.json"] = config
  out["ambient.d.ts"] = ambient
  out
}

## A general function that writes a module binding links with the binding renamed, and the entry runs the function between its reads.
let state: Map[Str] = project({
  "main.ts": "import { value as n, change } from './right'; print(n); change(); print(n);",
  "right.ts": "export let value = 1;\nexport function change() { value += 2; value -= 1; }",
})
let bundled = program.compile(state, .Bundle)
assert bundled.diagnostics.is_empty()
assert bundled.bundle == "let m1_0 = 1;\nfunction m1_1() { m1_0 += 2; m1_0 -= 1; }\nprint(m1_0);\nm1_1();\nprint(m1_0);\n"

## Module-level statements in a dependency and in the entry link in dependency order.
let statements: Map[Str] = project({
  "main.ts": "import { answer } from './left'; console.log(answer); export { answer as result };",
  "left.ts": "const base = 1;\nexport { base as answer };",
})
let linked = program.compile(statements, .Bundle)
assert linked.diagnostics.is_empty()
assert linked.bundle == "const m1_0 = 1;\nconsole.log(m1_0);\nexport { m1_0 as result };\n"

## A default export of a value and a default import link through a renamed snapshot binding.
let defaults: Map[Str] = project({
  "main.ts": "import item from './supplier'; console.log(item);",
  "supplier.ts": "const a = 1;\nexport default a;",
})
let default_bundle = program.compile(defaults, .Bundle)
assert default_bundle.diagnostics.is_empty()
assert default_bundle.bundle == "const m1_0 = 1;\nconst m1_1 = m1_0;\nconsole.log(m1_1);\n"

## The checker accepts a local export of a declared binding, and checked bundling links it the same way.
let local: Map[Str] = project({"main.ts": "const a = 1;\nexport { a };"})
assert program.compile(local, .Check).diagnostics.is_empty()
assert program.compile(local, .CheckedEmit).artifacts[0].output.code == "const a = 1;\nexport { a };"
for operation in [program.Bundle, program.CheckedBundle] {
  let result = program.compile(local, operation)
  assert result.diagnostics.is_empty() and result.bundle == "const m0_0 = 1;\nexport { m0_0 as a };\n"
}

## A checked entry that declares a general binding and a general writer checks clean and bundles the same.
let checked: Map[Str] = project({
  "main.ts": "export let value = 1.5;\nexport function change() { value += 2; value -= 1; }\nprint(value);",
})
let checked_check = program.compile(checked, .Check)
assert checked_check.diagnostics.is_empty()
let checked_bundle = program.compile(checked, .CheckedBundle)
assert checked_bundle.diagnostics.is_empty()
assert checked_bundle.bundle == program.compile(checked, .Bundle).bundle
assert checked_bundle.bundle == "function m0_1() { m0_0 += 2; m0_0 -= 1; }\nlet m0_0 = 1.5;\nprint(m0_0);\nexport { m0_0 as value };\nexport { m0_1 as change };\n"

## A general function that writes a binding the module does not declare or a const binding stays Unsupported.
for source in [
  "export function change() { missing = 9; }",
  "export const value = 1;\nexport function change() { value = 2; value = 3; }",
] {
  let files: Map[Str] = project({"main.ts": source})
  assert program.compile(files, .Bundle).bundle == "", source
  assert program.compile(files, .Bundle).diagnostics[0].category == .Unsupported, source
}

## A writer called before its binding is initialized stays Unsupported.
let early: Map[Str] = project({
  "main.ts": "import { change } from './left'; change();",
  "left.ts": "export function change() { value = 2; value = 3; }\nchange();\nexport let value = 1;",
})
assert program.compile(early, .Bundle).bundle == ""
assert program.compile(early, .Bundle).diagnostics[0].category == .Unsupported

## The linker keeps failing closed on forms it does not model: a namespace import, a call with type arguments, an async function, a regex literal and a local interface in a function body.
for source in [
  "import * as ns from './supplier';\nconsole.log(ns);",
  "declare const f: any;\nexport const x = f<number>(1);",
  "export async function f() { return 1; }",
  "export const r = /a/g;",
  "export function f() { interface L { a: number } return 1; }",
] {
  let files: Map[Str] = project({"main.ts": source, "supplier.ts": "export const a = 1;"})
  let result = program.compile(files, .Bundle)
  assert result.bundle == "" and result.diagnostics[0].category == .Unsupported, source
}

## A binding whose name collides with a bundle symbol fails closed instead of renaming the wrong name.
let collision: Map[Str] = project({
  "main.ts": "import { value } from './right'; print(value);",
  "right.ts": "export let value = 1;\nexport function change(m1_0: number) { value = 9; value = 10; }",
})
assert program.compile(collision, .Bundle).bundle == ""
assert program.compile(collision, .Bundle).diagnostics[0].category == .Unsupported

## A general print call with a non-integer literal links as the call it is.
let spelled: Map[Str] = project({"main.ts": "print(1.5);"})
assert program.compile(spelled, .Bundle).bundle == "print(1.5);\n"

print "bundle tests passed"
