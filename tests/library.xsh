use src.core.model
use src.project.library

const files: Map[Str] = {
  "src/index.ts": "export default function mitt(all?: Map<string, number>): void { all = all || new Map(); }",
  "test/index_test.ts": "import mitt from '..';\nimport { spy } from 'sinon';\nconst a = spy();\nmitt(new Map());\na.calledOnce;",
  "src/broken.ts": "const = ;",
  "src/local.ts": "import { x } from './other';\nexport const y = x + 1;",
  "src/script.ts": "this.y = 2;\nvar x = 1;",
  "../escape.ts": "export const z = 1;",
}

let both = library.transpile(files, ["src/index.ts", "test/index_test.ts"])
assert both.diagnostics.is_empty()
assert [item.name for item in both.units] == ["src/index", "test/index_test"]
assert both.units[0].output.code == "export default function mitt(all) { all = all || new Map(); }"
assert both.units[1].output.code == "import mitt from '..';\nimport { spy } from 'sinon';\nconst a = spy();\nmitt(new Map());\na.calledOnce;"

let bundled = library.bundle(files, "test/index_test.ts")
assert bundled.diagnostics.is_empty() == false
assert bundled.diagnostics[0].category == .Unsupported
let alone = library.bundle(files, "src/index.ts")
assert alone.diagnostics.is_empty() and alone.units[0].output.code == both.units[0].output.code
let linked = library.bundle(files, "src/local.ts")
assert linked.diagnostics[0].category == .Unsupported and linked.units == []

let broken = library.transpile(files, ["src/index.ts", "src/broken.ts"])
assert broken.units == [] and broken.diagnostics[0].category == .Syntax
let script = library.bundle(files, "src/script.ts")
assert script.units == [] and script.diagnostics[0].category == .Unsupported
assert library.transpile(files, ["src/script.ts"]).diagnostics[0].category == .Unsupported
for name in ["../escape.ts", "/etc/x.ts", "src/../src/index.ts", "./src/index.ts", "src\\index.ts", ""] {
  assert library.contained(name) == false, name
}
assert library.contained("src/index.ts") and library.contained("a..b/c.ts")
let escaping = library.transpile(files, ["../escape.ts"])
assert escaping.units == [] and escaping.diagnostics[0].category == .Unsupported
for names in [["src/index.d.ts"], ["src/index.js"], ["missing.ts"]] {
  let rejected = library.transpile(files, names)
  assert rejected.units == [] and rejected.diagnostics[0].category == .Unsupported, names[0]
}

let workspace = fs.tempdir_in(p".work/tmp")?
let out = workspace.host_path()?
let written = library.write_units(out, both.units)?
assert written == 2
assert fp"{out}/src/index.js".read_text()? == both.units[0].output.code
assert fp"{out}/test/index_test.js".read_text()? == both.units[1].output.code
let target = fp"{out}/dist/mitt.mjs"
assert library.write_bundle(target, alone)? == 1
assert target.read_text()? == both.units[0].output.code
workspace.close()
print "library tests pass"
