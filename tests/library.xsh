use src.core.model
use src.project.library
use src.project.linking
use src.resolve.resolver

type MapFile = {version: Int, file: Str, sources: List[Str], names: List[Str], mappings: Str}

const files: Map[Str] = {
  "src/index.ts": "export default function mitt(all?: Map<string, number>): void { all = all || new Map(); }",
  "test/index_test.ts": "import mitt from '..';\nimport { spy } from 'sinon';\nconst a = spy();\nmitt(new Map());\na.calledOnce;",
  "src/broken.ts": "const = ;",
  "src/local.ts": "import { x } from './other';\nexport const y = x + 1;",
  "src/script.ts": "this.y = 2;\nvar x = 1;",
  "src/importer.ts": "importer();\nthis.y = 1;",
  "src/imported.ts": "importX.y;\nthis.y = 1;",
  "../escape.ts": "export const z = 1;",
}

let both = library.transpile(files, ["src/index.ts", "test/index_test.ts"])
assert both.diagnostics.is_empty()
assert [item.name for item in both.units] == ["src/index", "test/index_test"]
assert both.units[0].output.code == "export default function mitt(all) { all = all || new Map(); }"
assert both.units[1].output.code == "import mitt from '..';\nimport { spy } from 'sinon';\nconst a = spy();\nmitt(new Map());\na.calledOnce;"

let bundled = library.bundle(linking.discover(files, "test/index_test.ts"), "test/index_test.ts", .Esm)
assert bundled.diagnostics.is_empty() == false
assert bundled.diagnostics[0].category == .Unsupported
let alone = library.bundle(linking.discover(files, "src/index.ts"), "src/index.ts", .Esm)
assert alone.diagnostics.is_empty() and alone.units[0].output.code == both.units[0].output.code
let linked = library.bundle(linking.discover(files, "src/local.ts"), "src/local.ts", .Esm)
assert linked.diagnostics[0].category == .Unsupported and linked.units == []
let joined = library.bundle(linking.discover({"src/index.ts": "import { x } from './other';\nexport const y = x + 1;", "src/other.ts": "export const x = 1;"}, "src/index.ts"), "src/index.ts", .Esm)
assert joined.diagnostics.is_empty() and joined.units.len() == 1
assert joined.units[0].name == "src/index" and joined.units[0].output.code == "const x = 1;\nexport const y = x + 1;"
let wrapped = library.bundle(linking.discover({"src/index.ts": "console.log(1);\nexport {};"}, "src/index.ts"), "src/index.ts", .Iife)
assert wrapped.diagnostics.is_empty() and wrapped.units[0].name == "src/index" and wrapped.units[0].output.code == "(() => {\nconsole.log(1);\n})();"
let outside = library.bundle(linking.discover({"index.d.ts": "import { x } from './other';\nexport const y = x;", "other.ts": "export const x = 1;"}, "index.d.ts"), "index.d.ts", .Esm)
assert outside.units == [] and outside.diagnostics[0].category == .Unsupported

let broken = library.transpile(files, ["src/index.ts", "src/broken.ts"])
assert broken.units == [] and broken.diagnostics[0].category == .Syntax
let script = library.bundle(linking.discover(files, "src/script.ts"), "src/script.ts", .Esm)
assert script.units == [] and script.diagnostics[0].category == .Unsupported
assert library.transpile(files, ["src/script.ts"]).diagnostics[0].category == .Unsupported
for name in ["src/importer.ts", "src/imported.ts"] {
  assert library.transpile(files, [name]).units == [] and library.transpile(files, [name]).diagnostics[0].category == .Unsupported, name
}

## A classic script is emitted file by file when asked for, and a module is not a script.
let scripted = library.transpile(files, ["src/script.ts", "src/importer.ts", "src/imported.ts"], true)
assert scripted.diagnostics.is_empty() and [item.name for item in scripted.units] == ["src/script", "src/importer", "src/imported"]
assert scripted.units[0].output.code == "\"use strict\";\nthis.y = 2;\nvar x = 1;"
let modular = library.transpile(files, ["src/index.ts"], true)
assert modular.units == [] and modular.diagnostics[0].message == "A module is not a script"
let mixed = library.transpile(files, ["src/script.ts", "src/index.ts"], true)
assert mixed.units == [] and mixed.diagnostics[0].category == .Unsupported
assert library.bundle(linking.discover(files, "src/script.ts"), "src/script.ts", .Esm).units == []

## Specifiers are kept as written, as tsc does, unless rewriteRelativeImportExtensions is mirrored: then a relative one that names a TypeScript source is written as its emit, a declaration file is untouched, and .tsx is Unsupported because jsx decides its emit.
const specifier_source = "import './a.ts';\nimport '../b.ts';\nimport './c.mts';\nimport './d.cts';\nimport './f.d.ts';\nimport './g.d.mts';\nimport './h.d.cts';\nimport './i.d.css.ts';\nimport './j';\nimport '../k';\nimport 'pkg/l.ts';"
let verbatim = library.transpile({"src/s.ts": specifier_source}, ["src/s.ts"])
assert verbatim.diagnostics.is_empty() and verbatim.units[0].output.code == specifier_source
let rewritten = library.transpile({"src/s.ts": specifier_source}, ["src/s.ts"], rewrite: true)
assert rewritten.diagnostics.is_empty()
assert rewritten.units[0].output.code == "import './a.js';\nimport '../b.js';\nimport './c.mjs';\nimport './d.cjs';\nimport './f.d.ts';\nimport './g.d.mts';\nimport './h.d.cts';\nimport './i.d.css.ts';\nimport './j';\nimport '../k';\nimport 'pkg/l.ts';"
const named_source = "import { q } from './data.ts';\nexport { q };\nexport { r } from './more.ts';"
assert library.transpile({"src/n.ts": named_source, "src/data.ts": "export const q = 1;", "src/more.ts": "export const r = 2;"}, ["src/n.ts", "src/data.ts", "src/more.ts"]).units[0].output.code == named_source
## A re-export whose module the transpile does not hold keeps its names, as tsc emits an unresolved module.
assert library.transpile({"src/s.ts": "export { T } from 'pkg';\nexport { x } from './absent.ts';\n"}, ["src/s.ts"]).units[0].output.code == "export { T } from 'pkg';\nexport { x } from './absent.ts';"

## An import attribute keeps the rewrite, and the declaration rule reads the whole name: .d. anywhere before .ts, but only .d.mts and .d.cts for the others.
const attributed_source = "import { q } from './data.ts' with { type: 'x' };\nimport d from './b.mts' with { type: 'x' };\nexport * from './more.ts' with { type: 'x' };\nexport { r } from './more.ts' with { type: 'x' };\nimport './x.d.css.mts';\nimport './x.d.a.b.ts';\nimport './x.d..ts';\nconsole.log(q, d);"
let attributed = library.transpile({"src/n.ts": attributed_source, "src/data.ts": "export const q = 1;", "src/b.mts": "export default 1;", "src/more.ts": "export const r = 2;"}, ["src/n.ts", "src/data.ts", "src/more.ts"], rewrite: true)
assert attributed.units[0].output.code == "import { q } from './data.js' with { type: 'x' };\nimport d from './b.mjs' with { type: 'x' };\nexport * from './more.js' with { type: 'x' };\nexport { r } from './more.js' with { type: 'x' };\nimport './x.d.css.mjs';\nimport './x.d.a.b.ts';\nimport './x.d..ts';\nconsole.log(q, d);", attributed.units[0].output.code
assert library.transpile({"src/n.ts": named_source, "src/data.ts": "export const q = 1;", "src/more.ts": "export const r = 2;"}, ["src/n.ts", "src/data.ts", "src/more.ts"], rewrite: true).units[0].output.code == "import { q } from './data.js';\nexport { q };\nexport { r } from './more.js';"
for source in ["import './e.tsx';", "export * from './e.tsx';"] {
  let tsx = library.transpile({"src/t.ts": source, "src/e.tsx": "export const e = 1;"}, ["src/t.ts"], rewrite: true)
  assert tsx.units == [] and tsx.diagnostics[0].category == .Unsupported, source
  assert library.transpile({"src/t.ts": source, "src/e.tsx": "export const e = 1;"}, ["src/t.ts"]).units[0].output.code == source, source
}

## A script under moduleDetection force is a module, which transpile does not make of it.
let forced_script = library.transpile(files, ["src/script.ts"], true, forced: true)
assert forced_script.units == [] and forced_script.diagnostics[0].message == "A script is a module under moduleDetection force"
for name in ["src/importer.ts", "src/imported.ts"] {
  assert library.bundle(linking.discover(files, name), name, .Esm).units == [] and library.bundle(linking.discover(files, name), name, .Esm).diagnostics[0].category == .Unsupported, name
}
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

p".work/tmp".mkdir()
let workspace = fs.tempdir_in(p".work/tmp")?
let out = workspace.host_path()?
let written = library.write_units(out, both.units, out)?
assert written == 2
assert fp"{out}/src/index.js".read_text()? == both.units[0].output.code + "\n//# sourceMappingURL=index.js.map"
assert fp"{out}/test/index_test.js".read_text()? == both.units[1].output.code + "\n//# sourceMappingURL=index_test.js.map"
let index_map = json.decode(fp"{out}/src/index.js.map".read_text()?)?.require(MapFile)?
assert index_map.version == 3 and index_map.file == "index.js" and index_map.sources == ["index.ts"]
assert index_map.names == [] and index_map.mappings == both.units[0].output.mappings
let test_map = json.decode(fp"{out}/test/index_test.js.map".read_text()?)?.require(MapFile)?
assert test_map.file == "index_test.js" and test_map.sources == ["index_test.ts"]
assert test_map.mappings == both.units[1].output.mappings
let target = fp"{out}/dist/mitt.mjs"
assert library.write_bundle(target, alone, out)? == 1
assert target.read_text()? == both.units[0].output.code + "\n//# sourceMappingURL=mitt.mjs.map"
let bundle_map = json.decode(fp"{out}/dist/mitt.mjs.map".read_text()?)?.require(MapFile)?
assert bundle_map.version == 3 and bundle_map.file == "mitt.mjs" and bundle_map.sources == ["../src/index.ts"]
assert bundle_map.names == [] and bundle_map.mappings == alone.units[0].output.mappings
workspace.close()

let generated = fs.tempdir_in(p".work/tmp")?
let generated_root = generated.host_path()?
fp"{generated_root}/src/build".mkdir()
fp"{generated_root}/src/index.ts".write("import { w } from './build/glue.js';\nimport m from './build/m.wasm';\nimport { s } from './sib.js';\nexport const z = [w, m, s];\n")
fp"{generated_root}/src/sib.ts".write("export const s = 1;\n")
fp"{generated_root}/src/sib.js".write("export const s = 2;\n")
fp"{generated_root}/src/build/glue.js".write("export const w = 1;\n")
fp"{generated_root}/src/build/m.wasm".write("\n")
fp"{generated_root}/src/build/d.json".write("{}\n")
let reached = library.reachable(generated_root, "src/index.ts")?
assert reached.outside.keys() == ["src/build/glue.js", "src/build/m.wasm"]
assert reached.sources.keys() == ["src/index.ts", "src/sib.ts"]
assert reached.sources["src/index.ts"].source.id == model.FileId(0)
let absent = library.bundle(library.reachable(generated_root, "src/absent.ts")?, "src/absent.ts", .Iife)
assert absent.units == [] and absent.diagnostics[0].message == "Expected a TypeScript source inside the project"
let kept = library.bundle(reached, "src/index.ts", .Esm)
assert kept.diagnostics.is_empty()
assert kept.units[0].output.code == "import { w } from './src/build/glue.js';\nimport m from './src/build/m.wasm';\nconst s = 1;\nexport const z = [w, m, s];"
fp"{generated_root}/src/refused.ts".write("import d from './build/d.json';\nexport const z = d;\n")
let refused = library.bundle(library.reachable(generated_root, "src/refused.ts")?, "src/refused.ts", .Esm)
assert refused.units == [] and refused.diagnostics[0].message == "src/refused.ts imports ./build/d.json, which is not a module of the project"
generated.close()

let tree = fs.tempdir_in(p".work/tmp")?
let tree_root = tree.host_path()?
for name in ["src/a.ts", "src/sub/b.ts", "test/c.ts", "node_modules/x/d.ts", ".hidden/f.ts", "lib/g.d.ts", "src/e.js", "docs/readme.md"] {
  fp"{tree_root}/{name}".parent().mkdir()
  fp"{tree_root}/{name}".write("export {};\n")
}
fp"{tree_root}/empty".mkdir()

## A row is a configuration, the exit status of Microsoft 7.1.2 for it over this tree and whether XTS finds a root file. XTS finds one only where tsc does.
var rows = 0
for line in fp"tests/config-inputs.tsv".lines()? {
  continue when line == ""
  let cells = line.split("\t")
  let found = library.inputs_found(tree_root, resolver.file_lists(cells[0]))?
  assert found == (cells[2] == "1"), cells[0]
  assert !found or cells[1] == "0", cells[0]
  rows += 1
}
assert rows > 150
assert library.inputs_found(tree_root, resolver.file_lists("{\"include\": [\"src/../src\"]}"))? == false
assert library.inputs_found(tree_root, resolver.file_lists("{\"include\": [\"/src\"]}"))? == false
assert library.inputs_found(tree_root, resolver.file_lists("{\"include\": [\"s?c\"]}"))? == false
assert library.inputs_found(tree_root, resolver.file_lists("{\"files\": [\"../x.ts\"]}"))? == false
tree.close()
print "library tests pass"
