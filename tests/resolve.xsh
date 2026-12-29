use src.resolve.resolver

const config = """{"compilerOptions":{"moduleResolution":"bundler","noLib":true}}"""
const implicit_config = """{"compilerOptions":{"noLib":true},"files":["main.ts","nested/other.ts"]}"""
assert resolver.project_roots(config) == []
assert resolver.project_roots(implicit_config) == ["main.ts", "nested/other.ts"]
assert resolver.project_roots("""{"compilerOptions":{"noLib":true},"files":[]}""") == null
assert resolver.project_roots("""{"compilerOptions":{"noLib":true},"files":[42]}""") == null
assert resolver.project_roots("""{"compilerOptions":{"noLib":true},"files":null}""") == null
assert resolver.project_roots("""{"compilerOptions":{"noLib":true},"files":[],"files":[]}""") == null
assert resolver.project_roots("""{"compilerOptions":{"noLib":true,"noLib":true}}""") == null
assert resolver.project_roots("""{"compilerOptions":{"noLib":true},"extends":"./base.json"}""") == null
assert resolver.project_roots("""{"compilerOptions":{"noLib":false}}""") == []
assert resolver.project_roots("""{"compilerOptions":{"moduleResolution":"bundler","target":"esnext"}}""") == []
assert resolver.project_roots("""{"compilerOptions":{"moduleResolution":"bundler","target":"esnext","lib":["es5"]}}""") == []
assert resolver.project_roots("""{"compilerOptions":{"target":null}}""") == null
assert resolver.project_roots("""{"compilerOptions":{"lib":"es5"}}""") == null
assert resolver.project_roots("""{"compilerOptions":{"moduleResolution":"node","noLib":true}}""") == null
assert resolver.project_roots("""{"compilerOptions":{"noLib":true,"strict":true}}""") == []
if let default_strict = resolver.project_settings("""{"compilerOptions":{"noLib":true}}""") { assert default_strict.no_implicit_any } else { assert false }
if let strict_off = resolver.project_settings("""{"compilerOptions":{"noLib":true,"strict":false}}""") { assert ! strict_off.no_implicit_any } else { assert false }
if let explicit_on = resolver.project_settings("""{"compilerOptions":{"noLib":true,"strict":false,"noImplicitAny":true}}""") { assert explicit_on.no_implicit_any } else { assert false }
if let explicit_off = resolver.project_settings("""{"compilerOptions":{"noLib":true,"noImplicitAny":false}}""") { assert ! explicit_off.no_implicit_any } else { assert false }
assert resolver.project_settings("""{"compilerOptions":{"noLib":true,"strict":"yes"}}""") == null
assert resolver.project_roots("""{"compilerOptions":{"noLib":true,"moduleResolution":null}}""") == null
assert resolver.project_roots("""{"compilerOptions":{"noLib":true},"compilerOptions":{"noLib":true}}""") == null
assert resolver.project_roots("""{/*x*/"compilerOptions":{"noLib":true,},"files":["main.ts",],}""") == ["main.ts"]
assert resolver.project_roots("""{"compilerOptions":{"noLib":true},"files":["main.ts"]""") == null
let files: Map[Str] = {
  "tsconfig.json": config,
  "main.ts": "",
  "lib.ts": "",
  "ambient.d.ts": "",
  "package.json": """{"imports":{"#x":"./ambient.d.ts"}}""",
  "node_modules/pkg/package.json": """{"exports":{".":{"import":"./index.ts"}}}""",
  "node_modules/pkg/index.ts": "",
}
let relative = resolver.resolve(files, "main.ts", "./lib")
exit 1 unless relative.status == .Found and relative.name == "lib.ts" and relative.trace == ["lib.ts"]
var implicit_files = files
implicit_files["tsconfig.json"] = implicit_config
assert resolver.resolve(implicit_files, "main.ts", "./lib") == relative
assert resolver.resolve(implicit_files, "main.ts", "pkg").status == .Unsupported
assert resolver.resolve(implicit_files, "main.ts", "#x").status == .Unsupported
assert resolver.resolve_relatives(implicit_files, [resolver.Request(importer: "main.ts", specifier: "./lib")]) == [relative]
let missing = resolver.resolve(files, "main.ts", "./missing")
exit 2 unless missing.status == .Missing and missing.name == "" and missing.trace == ["missing.ts"]
let internal = resolver.resolve(files, "main.ts", "#x")
exit 3 unless internal.status == .Found and internal.name == "ambient.d.ts" and internal.trace == [
  "package.json",
  "ambient.d.ts",
]
let package = resolver.resolve(files, "main.ts", "pkg")
exit 4 unless package.status == .Found and package.name == "node_modules/pkg/index.ts" and package.trace == [
  "node_modules/pkg/package.json",
  "node_modules/pkg/index.ts",
]
var explicit_roots = files
explicit_roots["tsconfig.json"] = """{"compilerOptions":{"moduleResolution":"bundler","noLib":true},"files":["main.ts"]}"""
assert resolver.resolve(explicit_roots, "main.ts", "pkg") == package
var unsupported = files
unsupported["node_modules/pkg/package.json"] = """{"exports":{".":{"default":"./default.ts","import":"./index.ts"}}}"""
unsupported["node_modules/pkg/default.ts"] = ""
exit 5 unless resolver.resolve(unsupported, "main.ts", "pkg").name == "node_modules/pkg/default.ts"
unsupported["node_modules/pkg/package.json"] = """{"exports":{".":{"import":"./index.ts","default":"./default.ts"}}}"""
exit 17 unless resolver.resolve(unsupported, "main.ts", "pkg").name == "node_modules/pkg/index.ts"
unsupported["node_modules/pkg/package.json"] = """{"exports":{".":{"import":42}}}"""
exit 18 unless resolver.resolve(unsupported, "main.ts", "pkg").status == .Unsupported
unsupported["tsconfig.json"] = """{"compilerOptions":{"moduleResolution":"node","noLib":true}}"""
exit 6 unless resolver.resolve(unsupported, "main.ts", "./lib").status == .Unsupported
exit 7 unless resolver.resolve(files, "main.ts", "#missing").status == .Missing
exit 8 unless resolver.resolve(files, "main.ts", "absent").status == .Missing
exit 10 unless resolver.resolve(files, "main.ts", "./../lib").status == .Unsupported
var alternative = files
alternative["node_modules/pkg/package.json"] = """{"exports":{".":"./index.ts"}}"""
exit 11 unless resolver.resolve(alternative, "main.ts", "pkg").status == .Found
alternative["node_modules/pkg/package.json"] = """{"exports":{".":{"default":"./index.ts"}}}"""
exit 12 unless resolver.resolve(alternative, "main.ts", "pkg").status == .Found
alternative["node_modules/pkg/package.json"] = """{"exports":{".":"./../lib.ts"}}"""
exit 13 unless resolver.resolve(alternative, "main.ts", "pkg").status == .Unsupported
var count = 0

if args == ["1000"] { count = 1000 }

if args == ["10000"] { count = 10000 }

var index = 0

while index < count {
  let result = resolver.resolve(files, "main.ts", "./lib")
  exit 9 unless result.status == .Found and result.name == "lib.ts"
  index += 1
}



let batch = resolver.resolve_relatives(
  files,
  [
    resolver.Request(importer: "main.ts", specifier: "./lib"),
    resolver.Request(importer: "main.ts", specifier: "./missing"),
    resolver.Request(importer: "main.ts", specifier: "../unsafe"),
  ],
)
exit 14 unless batch[0] == relative and batch[1] == missing and batch[2].status == .Unsupported

var jsonc_files = files
jsonc_files["tsconfig.json"] = """{/* config */ "compilerOptions": {"moduleResolution": "bundler", "noLib": true,},}"""
jsonc_files["node_modules/pkg/package.json"] = """{"exports": {".": {"browser": "./bad.ts", // ignored
  "import": "./index.ts", "default": "./other.ts",},},}"""
exit 19 unless resolver.resolve(jsonc_files, "main.ts", "pkg").name == "node_modules/pkg/index.ts"
jsonc_files["node_modules/pkg/package.json"] = """{"exports":{".":{"other":"é","default":"./index.ts"}}}"""
exit 20 unless resolver.resolve(jsonc_files, "main.ts", "pkg").name == "node_modules/pkg/index.ts"
jsonc_files["node_modules/pkg/package.json"] = """{"exports":{".":{"default":"./index.ts"}}} /*"""
exit 21 unless resolver.resolve(jsonc_files, "main.ts", "pkg").status == .Unsupported
jsonc_files["node_modules/pkg/package.json"] = """{"exports":{".":{"default":"./index.ts","default":"./other.ts"}}}"""
exit 22 unless resolver.resolve(jsonc_files, "main.ts", "pkg").status == .Unsupported

let siblings = resolver.siblings(
  p"tests/multiple",
  [
    resolver.Request(importer: "main.ts", specifier: f"./{name}")
    for name in ["left", "left.js", "missing", "missing", "right.js", "../globals"]
  ],
)?
exit 23 unless siblings.probes == ["left.ts", "missing.ts", "right.ts"]
exit 24 unless siblings.files.len() == 2 and "missing.ts" not in siblings.files
exit 25 unless resolver.resolve(files, "main.ts", "./lib.js") == relative

let nested = resolver.siblings(
  p"tests",
  [
    resolver.Request(importer: "multiple/main.ts", specifier: "./left.js"),
    resolver.Request(importer: "multiple/main.ts", specifier: "./left"),
    resolver.Request(importer: "multiple/main.ts", specifier: "./missing"),
  ],
)?
exit 26 unless nested.probes == ["multiple/left.ts", "multiple/missing.ts"]
exit 27 unless "multiple/left.ts" in nested.files and "multiple/missing.ts" not in nested.files

let fixture = fs.tempdir()?
fixture.mkdir(p"real")
fixture.write(p"real/source.ts", "export const x = 1")
fixture.symlink(target: p"real", path: p"alias")
let refused = resolver.siblings(
  fixture.host_path()?,
  [
    resolver.Request(importer: "alias/main.ts", specifier: "./source"),
  ],
)

if let Ok(_) = refused { exit 28 }

fixture.mkdir(p"node_modules/pkg", parents: true)
fixture.write(p"package.json", """{"imports":{"#x":"./real/source.ts"}}""")
fixture.write(p"node_modules/pkg/package.json", """{"exports":{".":{"default":"./first.ts","import":"./second.ts"}}}""")
fixture.write(p"node_modules/pkg/first.ts", "first")
let package_snapshot = resolver.siblings(
  fixture.host_path()?,
  [
    resolver.Request(importer: "main.ts", specifier: "pkg"),
    resolver.Request(importer: "main.ts", specifier: "pkg"),
    resolver.Request(importer: "main.ts", specifier: "#x"),
    resolver.Request(importer: "main.ts", specifier: "absent"),
    resolver.Request(importer: "main.ts", specifier: "absent"),
  ],
)?
exit 29 unless package_snapshot.probes == [
  "node_modules/pkg/package.json",
  "node_modules/pkg/first.ts",
  "package.json",
  "real/source.ts",
  "node_modules/absent/package.json",
]
var package_files = package_snapshot.files
package_files["tsconfig.json"] = config
exit 30 unless resolver.resolve(package_files, "main.ts", "pkg").name == "node_modules/pkg/first.ts"
exit 31 unless resolver.resolve(package_files, "main.ts", "#x").name == "real/source.ts"
fixture.write(p"real/source.ts", "changed")
fixture.write(p"real/new.ts", "new")
let first = resolver.siblings(
  fixture.host_path()?,
  [
    resolver.Request(importer: "real/main.ts", specifier: "./source"),
    resolver.Request(importer: "real/main.ts", specifier: "./later"),
  ],
)?
fixture.write(p"real/source.ts", "changed again")
fixture.write(p"real/later.ts", "later")
let extended = resolver.extend(
  fixture.host_path()?,
  [
    resolver.Request(importer: "real/main.ts", specifier: "./source"),
    resolver.Request(importer: "real/main.ts", specifier: "./later"),
    resolver.Request(importer: "real/main.ts", specifier: "./new"),
  ],
  first,
)?
exit 32 unless extended.probes == ["real/source.ts", "real/later.ts", "real/new.ts"]
exit 33 unless (extended.files.get("real/source.ts") ?? "") == "changed"
exit 34 when "real/later.ts" in extended.files
exit 35 unless (extended.files.get("real/new.ts") ?? "") == "new"
let fresh = resolver.siblings(
  fixture.host_path()?,
  [
    resolver.Request(importer: "real/main.ts", specifier: "./source"),
    resolver.Request(importer: "real/main.ts", specifier: "./later"),
  ],
)?
exit 36 unless (fresh.files.get("real/source.ts") ?? "") == "changed again"
exit 37 unless (fresh.files.get("real/later.ts") ?? "") == "later"
fixture.mkdir(p"node_modules/@scope/pkg", parents: true)
fixture.write(p"node_modules/pkg/other.ts", "plain")
fixture.write(p"node_modules/@scope/pkg/other.ts", "scoped")
let package_siblings = resolver.siblings(
  fixture.host_path()?,
  [
    resolver.Request(importer: "node_modules/pkg/main.ts", specifier: "./other"),
    resolver.Request(importer: "node_modules/@scope/pkg/main.ts", specifier: "./other"),
    resolver.Request(importer: "node_modules/../main.ts", specifier: "./other"),
    resolver.Request(importer: "node_modules/pkg/main.ts", specifier: "./../other"),
  ],
)?
exit 38 unless package_siblings.probes == ["node_modules/pkg/other.ts", "node_modules/@scope/pkg/other.ts"]
exit 39 unless (package_siblings.files.get("node_modules/pkg/other.ts") ?? "") == "plain"
exit 40 unless (package_siblings.files.get("node_modules/@scope/pkg/other.ts") ?? "") == "scoped"
var package_source_files = package_siblings.files
package_source_files["tsconfig.json"] = config
exit 41 unless resolver.resolve(package_source_files, "node_modules/@scope/pkg/main.ts", "./other").name == "node_modules/@scope/pkg/other.ts"
fixture.close()

var subpaths = files
subpaths["node_modules/pkg/package.json"] = """{"exports":{"./feature":{"default":"./first.ts","import":"./index.ts"},"./missing":"./absent.ts","./bad":"./../lib.ts"}}"""
subpaths["node_modules/pkg/first.ts"] = ""
exit 42 unless resolver.resolve(subpaths, "main.ts", "pkg/feature").name == "node_modules/pkg/first.ts"
exit 43 unless resolver.resolve(subpaths, "main.ts", "pkg/nope").status == .Missing
exit 44 unless resolver.resolve(subpaths, "main.ts", "pkg/missing").status == .Missing
exit 45 unless resolver.resolve(subpaths, "main.ts", "pkg/bad").status == .Unsupported
exit 46 unless resolver.resolve(subpaths, "main.ts", "pkg/../feature").status == .Unsupported
exit 49 unless resolver.resolve(subpaths, "main.ts", "pkg/%2e%2e/feature").status == .Unsupported
exit 50 unless resolver.resolve(subpaths, "main.ts", "pkg/\\feature").status == .Unsupported
exit 51 unless resolver.resolve(subpaths, "main.ts", "pkg/*").status == .Unsupported
subpaths["node_modules/@scope/pkg/package.json"] = """{"exports":{"./feature":"./first.ts"}}"""
subpaths["node_modules/@scope/pkg/first.ts"] = ""
exit 47 unless resolver.resolve(subpaths, "main.ts", "@scope/pkg/feature").name == "node_modules/@scope/pkg/first.ts"
let subfixture = fs.tempdir()?
subfixture.mkdir(p"node_modules/pkg", parents: true)
subfixture.write(p"node_modules/pkg/package.json", subpaths.get("node_modules/pkg/package.json") ?? "")
subfixture.write(p"node_modules/pkg/first.ts", "first")
let subsnapshot = resolver.siblings(subfixture.host_path()?, [resolver.Request(importer: "main.ts", specifier: "pkg/feature"), resolver.Request(importer: "main.ts", specifier: "pkg/nope"), resolver.Request(importer: "main.ts", specifier: "pkg/bad")])?
exit 48 unless subsnapshot.probes == ["node_modules/pkg/package.json", "node_modules/pkg/first.ts"]
subfixture.close()
subpaths["100%.ts"] = ""
exit 52 unless resolver.resolve(subpaths, "main.ts", "./100%").name == "100%.ts"
subpaths["node_modules/pkg/package.json"] = """{"exports":{"./feature":"./first.ts","./encoded":"./%2e%2e/escape.ts","./*":"./src/*.ts"}}"""
exit 53 unless resolver.resolve(subpaths, "main.ts", "pkg/feature").status == .Found
exit 54 unless resolver.resolve(subpaths, "main.ts", "pkg/encoded").status == .Unsupported
exit 55 unless resolver.resolve(subpaths, "main.ts", "pkg/pattern").status == .Missing

var roots = files
const manifest = "node_modules/pkg/package.json"
roots[manifest] = """{"exports":"./index.ts"}"""
exit 56 unless resolver.resolve(roots, "main.ts", "pkg") == package
exit 57 unless resolver.resolve(roots, "main.ts", "pkg/private").status == .Missing
roots[manifest] = """{"exports":{"import":{"require":"./not.ts"},"default":"./index.ts"}}"""
exit 58 unless resolver.resolve(roots, "main.ts", "pkg") == package
exit 59 unless resolver.resolve(roots, "main.ts", "pkg/private").status == .Missing
roots[manifest] = """{"exports":{"import":{"default":"./first.ts"},"default":"./index.ts"}}"""
let absent = resolver.resolve(roots, "main.ts", "pkg")
exit 60 unless absent.status == .Missing and absent.trace == [manifest, "node_modules/pkg/first.ts"]
let root_fixture = fs.tempdir()?
root_fixture.mkdir(p"node_modules/pkg", parents: true)
root_fixture.write(p"node_modules/pkg/package.json", roots.get(manifest) ?? "")
root_fixture.write(p"node_modules/pkg/first.ts", "first")
let found = resolver.siblings(root_fixture.host_path()?, [resolver.Request(importer: "main.ts", specifier: "pkg")])?
exit 61 unless found.probes == absent.trace and (found.files.get("node_modules/pkg/first.ts") ?? "") == "first"
root_fixture.close()
roots[manifest] = """{"exports":{"default":"./index.ts","import":"./first.ts"}}"""
exit 62 unless resolver.resolve(roots, "main.ts", "pkg") == package
roots[manifest] = """{"exports":{".":"./index.ts","import":"./first.ts"}}"""
exit 63 unless resolver.resolve(roots, "main.ts", "pkg").status == .Unsupported
roots[manifest] = """{"exports":{".":"./index.ts",".":"./other.ts"}}"""
exit 64 unless resolver.resolve(roots, "main.ts", "pkg").status == .Unsupported
roots[manifest] = """{"exports":{"import":{"default":42},"default":"./index.ts"}}"""
exit 65 unless resolver.resolve(roots, "main.ts", "pkg").status == .Unsupported
var patterns = files
patterns[manifest] = """{"exports":{"./*":"./generic/*.ts","./foo/*":"./foo/*.ts","./foo/*.js":{"import":{"default":"./js/*.ts"}},"./foo/exact.js":"./exact.ts"}}"""
patterns["node_modules/pkg/exact.ts"] = ""
patterns["node_modules/pkg/js/bar.ts"] = ""
patterns["node_modules/pkg/foo/bar"] = ""
exit 66 unless resolver.resolve(patterns, "main.ts", "pkg/foo/exact.js").name == "node_modules/pkg/exact.ts"
exit 67 unless resolver.resolve(patterns, "main.ts", "pkg/foo/bar.js").name == "node_modules/pkg/js/bar.ts"
exit 68 unless resolver.resolve(patterns, "main.ts", "pkg/foo/bar").trace == [manifest, "node_modules/pkg/foo/bar.ts"]
patterns["node_modules/@scope/pkg/package.json"] = """{"exports":{"./*":"./src/*.ts"}}"""
patterns["node_modules/@scope/pkg/src/nested/a.ts"] = ""
let scoped_pattern = resolver.resolve(patterns, "main.ts", "@scope/pkg/nested/a")
exit 69 unless scoped_pattern.name == "node_modules/@scope/pkg/src/nested/a.ts"
patterns[manifest] = """{"exports":{"./*":"./../*.ts"}}"""
exit 70 unless resolver.resolve(patterns, "main.ts", "pkg/a").status == .Unsupported
patterns[manifest] = """{"exports":{"./a":"./*.ts"}}"""
exit 72 unless resolver.resolve(patterns, "main.ts", "pkg/a").status == .Unsupported
let pattern_fixture = fs.tempdir()?
pattern_fixture.mkdir(p"node_modules/@scope/pkg/src/nested", parents: true)
pattern_fixture.write(p"node_modules/@scope/pkg/package.json", patterns.get("node_modules/@scope/pkg/package.json") ?? "")
pattern_fixture.write(p"node_modules/@scope/pkg/src/nested/a.ts", "a")
let pattern_snapshot = resolver.siblings(pattern_fixture.host_path()?, [resolver.Request(importer: "main.ts", specifier: "@scope/pkg/nested/a")])?
exit 71 unless pattern_snapshot.probes == scoped_pattern.trace
pattern_fixture.close()
patterns["package.json"] = """{"imports":{"#*":"./generic/*.ts","#foo/*":"./foo/*.ts","#foo/*.js":{"import":"./js/*.ts"},"#foo/index.js":"./entry.ts"}}"""
patterns["js/deep/x.ts"] = ""
patterns["entry.ts"] = ""
let mapped = resolver.resolve(patterns, "main.ts", "#foo/deep/x.js")
assert mapped.status == .Found and mapped.trace == ["package.json", "js/deep/x.ts"]
assert resolver.resolve(patterns, "main.ts", "#foo/index.js").name == "entry.ts"
for invalid in ["#foo/../x.js", "#foo/%2e%2e/x.js", "#foo/*", "#/bad", "#"] {
  assert resolver.resolve(patterns, "main.ts", invalid).status == .Unsupported
}
let internal_fixture = fs.tempdir()?
internal_fixture.mkdir(p"js/deep", parents: true)
internal_fixture.write(p"package.json", patterns.get("package.json") ?? "")
internal_fixture.write(p"js/deep/x.ts", "selected")
let internal_snapshot = resolver.siblings(internal_fixture.host_path()?, [resolver.Request(importer: "main.ts", specifier: "#foo/deep/x.js")])?
assert internal_snapshot.probes == mapped.trace and internal_snapshot.files.get(mapped.name)? == "selected"
internal_fixture.close()
var modes = files
modes[manifest] = """{"exports":{".":{"require":{"types":"./require.d.ts","default":"./require.js"},"import":{"types":"./import.d.ts","default":"./import.js"},"default":"./fallback.js"}}}"""
modes["node_modules/pkg/require.d.ts"] = ""
modes["node_modules/pkg/require.js"] = ""
modes["node_modules/pkg/import.d.ts"] = ""
modes["node_modules/pkg/import.js"] = ""
exit 80 unless resolver.resolve(modes, "main.ts", "pkg").name == "node_modules/pkg/import.js"
exit 81 unless resolver.resolve(modes, "main.ts", "pkg", mode: .Require).name == "node_modules/pkg/require.js"
exit 82 unless resolver.resolve(modes, "main.ts", "pkg", mode: .TypesImport).name == "node_modules/pkg/import.d.ts"
exit 83 unless resolver.resolve(modes, "main.ts", "pkg", mode: .TypesRequire).name == "node_modules/pkg/require.d.ts"
modes["package.json"] = """{"imports":{"#mode":{"require":"./require.js","import":"./import.js"}}}"""
modes["require.js"] = ""
modes["import.js"] = ""
exit 84 unless resolver.resolve(modes, "main.ts", "#mode", mode: .Require).name == "require.js"
modes["package.json"] = """{"imports":{"#mode":{"types":"./import.d.ts","default":"./import.js"}}}"""
modes["import.d.ts"] = ""
exit 87 unless resolver.resolve(modes, "main.ts", "#mode", mode: .TypesRequire).name == "import.d.ts"
modes[manifest] = """{"exports":{".":{"default":"./import.js","types":"./import.d.ts"}}}"""
exit 88 unless resolver.resolve(modes, "main.ts", "pkg", mode: .TypesImport).name == "node_modules/pkg/import.d.ts"
modes[manifest] = """{"exports":{".":{"require":{"types":"./require.d.ts","default":"./require.js"},"import":{"types":"./import.d.ts","default":"./import.js"}}}}"""
let mode_fixture = fs.tempdir()?
mode_fixture.mkdir(p"node_modules/pkg", parents: true)
mode_fixture.write(p"node_modules/pkg/package.json", modes.get(manifest) ?? "")
mode_fixture.write(p"node_modules/pkg/import.js", "import")
mode_fixture.write(p"node_modules/pkg/require.js", "require")
mode_fixture.write(p"node_modules/pkg/import.d.ts", "types")
let mode_requests = [resolver.Request(importer: "main.ts", specifier: "pkg")]
let import_snapshot = resolver.siblings(mode_fixture.host_path()?, mode_requests)?
let require_snapshot = resolver.extend(mode_fixture.host_path()?, mode_requests, import_snapshot, mode: .Require)?
exit 85 unless import_snapshot.probes == [manifest, "node_modules/pkg/import.js"]
exit 86 unless require_snapshot.probes == [manifest, "node_modules/pkg/import.js", "node_modules/pkg/require.js"]
let types_snapshot = resolver.extend(mode_fixture.host_path()?, mode_requests, require_snapshot, mode: .TypesImport)?
exit 89 unless types_snapshot.probes == [manifest, "node_modules/pkg/import.js", "node_modules/pkg/require.js", "node_modules/pkg/import.d.ts"]
var mode_files = types_snapshot.files
mode_files["tsconfig.json"] = config
exit 90 unless resolver.resolve(mode_files, "main.ts", "pkg", mode: .TypesImport).trace == [manifest, "node_modules/pkg/import.d.ts"]
mode_fixture.close()
var substitutes = files
substitutes[manifest] = """{"exports":{".":"./src/main.js","./esm":"./src/mod.mjs","./cjs":"./src/mod.cjs"}}"""
substitutes["node_modules/pkg/src/main.tsx"] = ""
let js_substitute = resolver.resolve(substitutes, "main.ts", "pkg", mode: .TypesImport)
exit 91 unless js_substitute.name == "node_modules/pkg/src/main.tsx" and js_substitute.trace == [
  manifest, "node_modules/pkg/src/main.ts", "node_modules/pkg/src/main.tsx",
]
substitutes["node_modules/pkg/src/mod.d.mts"] = ""
let mts_substitute = resolver.resolve(substitutes, "main.ts", "pkg/esm", mode: .TypesImport)
exit 92 unless mts_substitute.name == "node_modules/pkg/src/mod.d.mts" and mts_substitute.trace == [
  manifest, "node_modules/pkg/src/mod.mts", "node_modules/pkg/src/mod.d.mts",
]
substitutes["node_modules/pkg/src/mod.cjs"] = ""
let cjs_substitute = resolver.resolve(substitutes, "main.ts", "pkg/cjs", mode: .TypesRequire)
exit 93 unless cjs_substitute.name == "node_modules/pkg/src/mod.cjs" and cjs_substitute.trace == [
  manifest, "node_modules/pkg/src/mod.cts", "node_modules/pkg/src/mod.d.cts", "node_modules/pkg/src/mod.cjs",
]
exit 94 unless resolver.resolve(substitutes, "main.ts", "pkg").trace == [manifest, "node_modules/pkg/src/main.js"]
substitutes["package.json"] = """{"imports":{"#source":"./src/main.js"}}"""
substitutes["src/main.d.ts"] = ""
let import_substitute = resolver.resolve(substitutes, "main.ts", "#source", mode: .TypesRequire)
exit 98 unless import_substitute.name == "src/main.d.ts" and import_substitute.trace == [
  "package.json", "src/main.ts", "src/main.tsx", "src/main.d.ts",
]
let substitution_fixture = fs.tempdir()?
substitution_fixture.mkdir(p"node_modules/pkg/src", parents: true)
substitution_fixture.write(p"node_modules/pkg/package.json", substitutes.get(manifest) ?? "")
substitution_fixture.write(p"node_modules/pkg/src/main.tsx", "source")
let substitution_requests = [resolver.Request(importer: "main.ts", specifier: "pkg")]
let substitution_snapshot = resolver.siblings(substitution_fixture.host_path()?, substitution_requests, mode: .TypesImport)?
exit 95 unless substitution_snapshot.probes == js_substitute.trace
substitution_fixture.write(p"node_modules/pkg/src/main.ts", "new")
let substitution_cached = resolver.extend(substitution_fixture.host_path()?, substitution_requests, substitution_snapshot, mode: .TypesImport)?
exit 96 unless substitution_cached == substitution_snapshot
let substitution_fresh = resolver.siblings(substitution_fixture.host_path()?, substitution_requests, mode: .TypesImport)?
exit 97 unless substitution_fresh.probes == [manifest, "node_modules/pkg/src/main.ts"]
substitution_fixture.close()
var fallthrough = files
fallthrough[manifest] = """{"exports":{".":{"types":"./missing.d.ts","import":{"types":"./first.d.ts","default":"./first.js"},"default":"./fallback.js"}}}"""
fallthrough["node_modules/pkg/first.js"] = ""
fallthrough["node_modules/pkg/fallback.d.ts"] = ""
let declaration_fallback = resolver.resolve(fallthrough, "main.ts", "pkg", mode: .TypesImport)
exit 100 unless declaration_fallback.name == "node_modules/pkg/fallback.d.ts"
exit 101 unless declaration_fallback.trace == [
  manifest, "node_modules/pkg/missing.d.ts", "node_modules/pkg/first.d.ts",
  "node_modules/pkg/first.ts", "node_modules/pkg/first.tsx",
  "node_modules/pkg/fallback.ts", "node_modules/pkg/fallback.tsx", "node_modules/pkg/fallback.d.ts",
]
let runtime_no_fallback = resolver.resolve(fallthrough, "main.ts", "pkg")
exit 102 unless runtime_no_fallback.name == "node_modules/pkg/first.js"
var javascript_fallback = fallthrough
javascript_fallback = javascript_fallback.remove("node_modules/pkg/fallback.d.ts")
let javascript_result = resolver.resolve(javascript_fallback, "main.ts", "pkg", mode: .TypesImport)
exit 107 unless javascript_result.name == "node_modules/pkg/first.js" and javascript_result.trace == [
  manifest, "node_modules/pkg/missing.d.ts", "node_modules/pkg/first.d.ts",
  "node_modules/pkg/first.ts", "node_modules/pkg/first.tsx",
  "node_modules/pkg/fallback.ts", "node_modules/pkg/fallback.tsx", "node_modules/pkg/fallback.d.ts",
  "node_modules/pkg/missing.js", "node_modules/pkg/missing.jsx", "node_modules/pkg/first.js",
]
fallthrough[manifest] = """{"exports":{".":{"types":null,"default":"./fallback.js"}}}"""
exit 103 unless resolver.resolve(fallthrough, "main.ts", "pkg", mode: .TypesImport).status == .Unsupported
fallthrough[manifest] = """{"exports":{"./*":{"types":"./missing/*.d.ts","default":"./fallback/*.js"}}}"""
fallthrough["node_modules/pkg/fallback/a.d.ts"] = ""
exit 108 unless resolver.resolve(fallthrough, "main.ts", "pkg/a", mode: .TypesImport).name == "node_modules/pkg/fallback/a.d.ts"
fallthrough[manifest] = """{"exports":{".":{"types":"./missing.d.ts","default":"./fallback.js"}}}"""
let fallback_fixture = fs.tempdir()?
fallback_fixture.mkdir(p"node_modules/pkg", parents: true)
fallback_fixture.write(p"node_modules/pkg/package.json", fallthrough.get(manifest) ?? "")
fallback_fixture.write(p"node_modules/pkg/fallback.d.ts", "declaration")
let fallback_requests = [resolver.Request(importer: "main.ts", specifier: "pkg")]
let fallback_snapshot = resolver.siblings(fallback_fixture.host_path()?, fallback_requests, mode: .TypesImport)?
exit 104 unless fallback_snapshot.probes == [
  manifest, "node_modules/pkg/missing.d.ts", "node_modules/pkg/fallback.ts",
  "node_modules/pkg/fallback.tsx", "node_modules/pkg/fallback.d.ts",
]
fallback_fixture.write(p"node_modules/pkg/missing.d.ts", "later")
let fallback_cached = resolver.extend(fallback_fixture.host_path()?, fallback_requests, fallback_snapshot, mode: .TypesImport)?
exit 105 unless fallback_cached == fallback_snapshot
var fallback_files = fallback_snapshot.files
fallback_files["tsconfig.json"] = config
exit 106 unless resolver.resolve(fallback_files, "main.ts", "pkg", mode: .TypesImport).trace == fallback_snapshot.probes
fallback_fixture.close()
var relative_types = files
relative_types["alpha.d.ts"] = ""
relative_types["beta.d.mts"] = ""
relative_types["gamma.d.cts"] = ""
relative_types["delta.d.ts"] = ""
let relative_cases = [
  resolver.Request(importer: "main.ts", specifier: "./alpha.js"),
  resolver.Request(importer: "main.ts", specifier: "./beta.mjs"),
  resolver.Request(importer: "main.ts", specifier: "./gamma.cjs"),
  resolver.Request(importer: "main.ts", specifier: "./delta"),
]
let relative_type_results = resolver.resolve_relatives(relative_types, relative_cases, mode: .TypesImport)
assert relative_type_results[0].trace == ["alpha.ts", "alpha.tsx", "alpha.d.ts"] and relative_type_results[0].name == "alpha.d.ts"
assert relative_type_results[1].trace == ["beta.mts", "beta.d.mts"] and relative_type_results[1].name == "beta.d.mts"
assert relative_type_results[2].trace == ["gamma.cts", "gamma.d.cts"] and relative_type_results[2].name == "gamma.d.cts"
assert relative_type_results[3].trace == ["delta.ts", "delta.tsx", "delta.d.ts"] and relative_type_results[3].name == "delta.d.ts"
assert resolver.resolve(relative_types, "main.ts", "./alpha.js", mode: .TypesRequire) == relative_type_results[0]
assert resolver.resolve(relative_types, "main.ts", "./value.json", mode: .TypesImport).status == .Unsupported
assert resolver.resolve(relative_types, "main.ts", "./absent.mjs", mode: .TypesImport).trace == [
  "absent.mts", "absent.d.mts", "absent.mjs",
]
assert resolver.resolve(relative_types, "main.ts", "./alpha.js").trace == ["alpha.ts"]
let relative_fixture = fs.tempdir()?
relative_fixture.write(p"alpha.d.ts", "declaration")
relative_fixture.write(p"beta.d.mts", "declaration")
relative_fixture.write(p"gamma.d.cts", "declaration")
relative_fixture.write(p"delta.d.ts", "declaration")
let relative_snapshot = resolver.siblings(relative_fixture.host_path()?, relative_cases, mode: .TypesImport)?
assert relative_snapshot.probes == [
  "alpha.ts", "alpha.tsx", "alpha.d.ts", "beta.mts", "beta.d.mts",
  "gamma.cts", "gamma.d.cts", "delta.ts", "delta.tsx", "delta.d.ts",
]
relative_fixture.write(p"alpha.ts", "later")
let relative_cached = resolver.extend(relative_fixture.host_path()?, relative_cases, relative_snapshot, mode: .TypesRequire)?
assert relative_cached == relative_snapshot
let rejected_relative = resolver.siblings(relative_fixture.host_path()?, [
  resolver.Request(importer: "main.ts", specifier: "./value.json"),
  resolver.Request(importer: "main.ts", specifier: "./../outside.js"),
], mode: .TypesImport)?
assert rejected_relative.probes == []
let relative_fresh = resolver.siblings(relative_fixture.host_path()?, relative_cases, mode: .TypesImport)?
assert relative_fresh.probes[0] == "alpha.ts" and "alpha.d.ts" not in relative_fresh.probes
relative_fixture.close()
var arrays = files
arrays[manifest] = """{"exports":{".":["./missing.js","./second.js"],"./*":[{"import":"./missing/*.js"},"./src/*.js"]}}"""
arrays["node_modules/pkg/second.d.ts"] = ""
arrays["node_modules/pkg/src/a.d.ts"] = ""
let array_type = resolver.resolve(arrays, "main.ts", "pkg", mode: .TypesImport)
assert array_type.name == "node_modules/pkg/second.d.ts" and array_type.trace == [
  manifest, "node_modules/pkg/missing.ts", "node_modules/pkg/missing.tsx", "node_modules/pkg/missing.d.ts",
  "node_modules/pkg/second.ts", "node_modules/pkg/second.tsx", "node_modules/pkg/second.d.ts",
]
assert resolver.resolve(arrays, "main.ts", "pkg").trace == [manifest, "node_modules/pkg/missing.js"]
assert resolver.resolve(arrays, "main.ts", "pkg/a", mode: .TypesImport).name == "node_modules/pkg/src/a.d.ts"
arrays["package.json"] = """{"imports":{"#a":["./missing.js","./src.js"]}}"""
arrays["src.d.ts"] = ""
assert resolver.resolve(arrays, "main.ts", "#a", mode: .TypesRequire).name == "src.d.ts"
arrays[manifest] = """{"exports":["./missing.js","./second.js"]}"""
assert resolver.resolve(arrays, "main.ts", "pkg", mode: .TypesImport).name == "node_modules/pkg/second.d.ts"
arrays[manifest] = """{"exports":{".":[null,"./second.js"]}}"""
assert resolver.resolve(arrays, "main.ts", "pkg", mode: .TypesImport).status == .Unsupported
arrays[manifest] = """{"exports":{".":[]}}"""
assert resolver.resolve(arrays, "main.ts", "pkg").status == .Unsupported
arrays[manifest] = """{"exports":{".":["./missing.js","./second.js"]}}"""
let array_fixture = fs.tempdir()?
array_fixture.mkdir(p"node_modules/pkg", parents: true)
array_fixture.write(p"node_modules/pkg/package.json", arrays.get(manifest) ?? "")
array_fixture.write(p"node_modules/pkg/second.d.ts", "declaration")
let array_requests = [resolver.Request(importer: "main.ts", specifier: "pkg")]
let array_snapshot = resolver.siblings(array_fixture.host_path()?, array_requests, mode: .TypesImport)?
assert array_snapshot.probes == array_type.trace
array_fixture.write(p"node_modules/pkg/missing.ts", "later")
assert resolver.extend(array_fixture.host_path()?, array_requests, array_snapshot, mode: .TypesImport)? == array_snapshot
array_fixture.close()
let invalidate_fixture = fs.tempdir()?
invalidate_fixture.mkdir(p"node_modules/pkg", parents: true)
invalidate_fixture.write(p"node_modules/pkg/package.json", """{"exports":{".":"./first.ts"}}""")
invalidate_fixture.write(p"node_modules/pkg/first.ts", "first")
invalidate_fixture.write(p"keep.ts", "before")
let invalidate_requests = [
  resolver.Request(importer: "main.ts", specifier: "pkg"),
  resolver.Request(importer: "main.ts", specifier: "./later"),
  resolver.Request(importer: "main.ts", specifier: "./keep"),
]
let old_snapshot = resolver.siblings(invalidate_fixture.host_path()?, invalidate_requests)?
invalidate_fixture.write(p"node_modules/pkg/package.json", """{"exports":{".":"./second.ts"}}""")
invalidate_fixture.write(p"node_modules/pkg/second.ts", "second")
invalidate_fixture.write(p"later.ts", "later")
invalidate_fixture.write(p"keep.ts", "after")
let invalidated = resolver.invalidate(old_snapshot, ["node_modules/pkg/package.json", "later.ts"])
assert old_snapshot.files.get("node_modules/pkg/package.json")? == """{"exports":{".":"./first.ts"}}"""
assert resolver.invalidate(old_snapshot, ["unseen", "unseen"]) == old_snapshot
let refreshed = resolver.extend(invalidate_fixture.host_path()?, invalidate_requests, invalidated)?
assert refreshed.files.get("keep.ts")? == "before"
assert refreshed.files.get("later.ts")? == "later"
assert refreshed.files.get("node_modules/pkg/second.ts")? == "second"
let reloaded = resolver.siblings(invalidate_fixture.host_path()?, invalidate_requests)?
var refreshed_files = refreshed.files
var reloaded_files = reloaded.files
refreshed_files["tsconfig.json"] = config
reloaded_files["tsconfig.json"] = config
assert resolver.resolve(refreshed_files, "main.ts", "pkg") == resolver.resolve(reloaded_files, "main.ts", "pkg")
assert resolver.resolve(refreshed_files, "main.ts", "./later") == resolver.resolve(reloaded_files, "main.ts", "./later")
let keep_refreshed = resolver.extend(invalidate_fixture.host_path()?, invalidate_requests, resolver.invalidate(refreshed, ["keep.ts"]))?
assert keep_refreshed.files.get("keep.ts")? == "after"
fp"{invalidate_fixture.host_path()?}/node_modules/pkg/second.ts".remove()
let deleted = resolver.extend(invalidate_fixture.host_path()?, invalidate_requests, resolver.invalidate(keep_refreshed, ["node_modules/pkg/second.ts"]))?
let deleted_fresh = resolver.siblings(invalidate_fixture.host_path()?, invalidate_requests)?
var deleted_files = deleted.files
var deleted_fresh_files = deleted_fresh.files
deleted_files["tsconfig.json"] = config
deleted_fresh_files["tsconfig.json"] = config
assert resolver.resolve(deleted_files, "main.ts", "pkg").status == .Missing
assert resolver.resolve(deleted_files, "main.ts", "pkg") == resolver.resolve(deleted_fresh_files, "main.ts", "pkg")
invalidate_fixture.close()
var scoped_imports = files
scoped_imports["app/package.json"] = """{"imports":{"#x":{"require":"./require.js","import":"./local.js"}}}"""
scoped_imports["app/local.js"] = ""
scoped_imports["app/require.js"] = ""
scoped_imports["app/local.d.ts"] = ""
scoped_imports["app/require.d.ts"] = ""
let scoped_import = resolver.resolve(scoped_imports, "app/src/main.ts", "#x")
assert scoped_import.name == "app/local.js" and scoped_import.trace == ["app/src/package.json", "app/package.json", "app/local.js"]
assert resolver.resolve(scoped_imports, "app/src/main.ts", "#x", mode: .Require).name == "app/require.js"
assert resolver.resolve(scoped_imports, "app/src/main.ts", "#x", mode: .TypesImport).name == "app/local.d.ts"
assert resolver.resolve(scoped_imports, "app/src/main.ts", "#x", mode: .TypesRequire).name == "app/require.d.ts"
scoped_imports["app/src/package.json"] = """{"imports":{"#other":"./local.js"}}"""
assert resolver.resolve(scoped_imports, "app/src/main.ts", "#x").status == .Missing
assert resolver.resolve(scoped_imports, "node_modules/pkg/main.ts", "#x").status == .Missing
let scope_fixture = fs.tempdir()?
scope_fixture.mkdir(p"app/src", parents: true)
scope_fixture.write(p"app/package.json", """{"imports":{"#x":{"require":"./require.js","import":"./local.js"}}}""")
scope_fixture.write(p"app/local.js", "local")
scope_fixture.write(p"app/require.js", "require")
let scope_requests = [resolver.Request(importer: "app/src/main.ts", specifier: "#x")]
let scope_snapshot = resolver.siblings(scope_fixture.host_path()?, scope_requests)?
assert scope_snapshot.probes == scoped_import.trace
let scope_require = resolver.extend(scope_fixture.host_path()?, scope_requests, scope_snapshot, mode: .Require)?
assert scope_require.probes == ["app/src/package.json", "app/package.json", "app/local.js", "app/require.js"]
scope_fixture.write(p"app/src/package.json", """{"imports":{"#x":"./nested.js"}}""")
scope_fixture.write(p"app/src/nested.js", "nested")
let scope_changed = resolver.extend(scope_fixture.host_path()?, scope_requests, resolver.invalidate(scope_snapshot, ["app/src/package.json"]))?
var scope_files = scope_changed.files
scope_files["tsconfig.json"] = config
assert resolver.resolve(scope_files, "app/src/main.ts", "#x").name == "app/src/nested.js"
scope_fixture.close()
var dependency_scope = files
dependency_scope["node_modules/pkg/package.json"] = """{"imports":{"#x":{"require":"./r.js","import":"./i.js"}}}"""
dependency_scope["node_modules/pkg/i.js"] = ""
dependency_scope["node_modules/pkg/r.js"] = ""
dependency_scope["node_modules/pkg/i.d.ts"] = ""
dependency_scope["node_modules/pkg/r.d.ts"] = ""
const dependency_importer = "node_modules/pkg/src/main.ts"
let dependency_import = resolver.resolve(dependency_scope, dependency_importer, "#x")
assert dependency_import.name == "node_modules/pkg/i.js" and dependency_import.trace == [
  "node_modules/pkg/src/package.json", "node_modules/pkg/package.json", "node_modules/pkg/i.js",
]
assert resolver.resolve(dependency_scope, dependency_importer, "#x", mode: .Require).name == "node_modules/pkg/r.js"
assert resolver.resolve(dependency_scope, dependency_importer, "#x", mode: .TypesImport).name == "node_modules/pkg/i.d.ts"
assert resolver.resolve(dependency_scope, dependency_importer, "#x", mode: .TypesRequire).name == "node_modules/pkg/r.d.ts"
assert resolver.resolve(dependency_scope, "node_modules/pkg/../main.ts", "#x").status == .Unsupported
let ancestor_scope = dependency_scope.remove("node_modules/pkg/package.json")
let ancestor_import = resolver.resolve(ancestor_scope, dependency_importer, "#x")
assert ancestor_import.name == "ambient.d.ts" and ancestor_import.trace == [
  "node_modules/pkg/src/package.json", "node_modules/pkg/package.json", "node_modules/package.json",
  "package.json", "ambient.d.ts",
]
dependency_scope["node_modules/@demo/pkg/package.json"] = """{"imports":{"#x":"./i.js"}}"""
dependency_scope["node_modules/@demo/pkg/i.js"] = ""
assert resolver.resolve(dependency_scope, "node_modules/@demo/pkg/src/main.ts", "#x").name == "node_modules/@demo/pkg/i.js"
let dependency_fixture = fs.tempdir()?
dependency_fixture.mkdir(p"node_modules/pkg/src", parents: true)
dependency_fixture.write(p"node_modules/pkg/package.json", dependency_scope.get("node_modules/pkg/package.json") ?? "")
dependency_fixture.write(p"node_modules/pkg/i.js", "import")
dependency_fixture.write(p"node_modules/pkg/r.js", "require")
dependency_fixture.mkdir(p"node_modules/@demo/pkg/src", parents: true)
dependency_fixture.write(p"node_modules/@demo/pkg/package.json", dependency_scope.get("node_modules/@demo/pkg/package.json") ?? "")
dependency_fixture.write(p"node_modules/@demo/pkg/i.js", "scoped")
let scoped_dependency = resolver.siblings(dependency_fixture.host_path()?, [
  resolver.Request(importer: "node_modules/@demo/pkg/src/main.ts", specifier: "#x"),
])?
assert scoped_dependency.probes == [
  "node_modules/@demo/pkg/src/package.json", "node_modules/@demo/pkg/package.json", "node_modules/@demo/pkg/i.js",
]
let dependency_requests = [resolver.Request(importer: dependency_importer, specifier: "#x")]
let dependency_snapshot = resolver.siblings(dependency_fixture.host_path()?, dependency_requests)?
assert dependency_snapshot.probes == dependency_import.trace
let require_dependency = resolver.extend(dependency_fixture.host_path()?, dependency_requests, dependency_snapshot, mode: .Require)?
assert require_dependency.probes == [
  "node_modules/pkg/src/package.json", "node_modules/pkg/package.json", "node_modules/pkg/i.js", "node_modules/pkg/r.js",
]
dependency_fixture.write(p"node_modules/pkg/src/package.json", """{"imports":{"#x":"./nested.js"}}""")
dependency_fixture.write(p"node_modules/pkg/src/nested.js", "nested")
let nested_dependency = resolver.extend(dependency_fixture.host_path()?, dependency_requests, resolver.invalidate(dependency_snapshot, ["node_modules/pkg/src/package.json"]))?
var dependency_files = nested_dependency.files
dependency_files["tsconfig.json"] = config
assert resolver.resolve(dependency_files, dependency_importer, "#x").name == "node_modules/pkg/src/nested.js"
fp"{dependency_fixture.host_path()?}/node_modules/pkg/src/package.json".remove()
fp"{dependency_fixture.host_path()?}/node_modules/pkg/package.json".remove()
dependency_fixture.write(p"package.json", """{"imports":{"#x":"./root.js"}}""")
dependency_fixture.write(p"root.js", "root")
let ancestor_snapshot = resolver.extend(dependency_fixture.host_path()?, dependency_requests, resolver.invalidate(dependency_snapshot, ["node_modules/pkg/package.json"]))?
var ancestor_files = ancestor_snapshot.files
ancestor_files["tsconfig.json"] = config
assert resolver.resolve(ancestor_files, dependency_importer, "#x").name == "root.js"
dependency_fixture.close()
const deep_importer = "app/node_modules/outer/node_modules/@demo/inner/src/main.ts"
const deep_manifest = "app/node_modules/outer/node_modules/@demo/inner/package.json"
const deep_prefix = "app/node_modules/outer/node_modules/@demo/inner/"
var deep_files = files
deep_files[deep_manifest] = """{"imports":{"#x":{"import":"./i.js","require":"./r.js"}}}"""
deep_files[deep_prefix + "i.js"] = ""
deep_files[deep_prefix + "r.js"] = ""
deep_files[deep_prefix + "i.d.ts"] = ""
deep_files[deep_prefix + "r.d.ts"] = ""
let deep_import = resolver.resolve(deep_files, deep_importer, "#x")
assert deep_import.name == deep_prefix + "i.js" and deep_import.trace == [
  deep_prefix + "src/package.json", deep_manifest, deep_prefix + "i.js",
]
assert resolver.resolve(deep_files, deep_importer, "#x", mode: .Require).name == deep_prefix + "r.js"
assert resolver.resolve(deep_files, deep_importer, "#x", mode: .TypesImport).name == deep_prefix + "i.d.ts"
assert resolver.resolve(deep_files, deep_importer, "#x", mode: .TypesRequire).name == deep_prefix + "r.d.ts"
for invalid in [
  "app/node_modules/", "app/node_modules/pkg", "app/node_modules/@/pkg/main.ts",
  "app/node_modules/@scope/pkg", "app/node_modules/pkg/../main.ts",
  "app/node_modules/pkg/node_modules/main.ts", "app/node_modules/@scope/@pkg/main.ts",
  "app/node_modules/pkg/\\main.ts",
] {
  assert resolver.resolve(deep_files, invalid, "#x").status == .Unsupported, invalid
}
let deep_fixture = fs.tempdir()?
deep_fixture.mkdir(p"app/node_modules/outer/node_modules/@demo/inner/src", parents: true)
deep_fixture.write(fp"{deep_manifest}".require()?, deep_files.get(deep_manifest) ?? "")
deep_fixture.write(fp"{deep_prefix}i.js".require()?, "import")
deep_fixture.write(fp"{deep_prefix}r.js".require()?, "require")
let deep_requests = [resolver.Request(importer: deep_importer, specifier: "#x")]
let deep_snapshot = resolver.siblings(deep_fixture.host_path()?, deep_requests)?
assert deep_snapshot.probes == deep_import.trace
let deep_require = resolver.extend(deep_fixture.host_path()?, deep_requests, deep_snapshot, mode: .Require)?
assert deep_require.probes == [deep_prefix + "src/package.json", deep_manifest, deep_prefix + "i.js", deep_prefix + "r.js"]
deep_fixture.write(fp"{deep_prefix}src/package.json".require()?, """{"imports":{"#x":"./near.js"}}""")
deep_fixture.write(fp"{deep_prefix}src/near.js".require()?, "near")
let deep_changed = resolver.extend(deep_fixture.host_path()?, deep_requests, resolver.invalidate(deep_snapshot, [deep_prefix + "src/package.json"]))?
var deep_changed_files = deep_changed.files
deep_changed_files["tsconfig.json"] = config
assert resolver.resolve(deep_changed_files, deep_importer, "#x").name == deep_prefix + "src/near.js"
deep_fixture.close()

# Library options: a separate reader for target, lib and noLib. Absent options take their defaults, other options and top-level fields are ignored, and a non-map root or a wrong-typed option is null.
guard let absent_options = resolver.library_options("{\"strict\":true,\"files\":[\"a.ts\"]}") else { exit 110 }
assert absent_options.target == "" and absent_options.lib == [] and absent_options.no_lib == false
guard let empty_options = resolver.library_options("{\"compilerOptions\":{}}") else { exit 111 }
assert empty_options.target == "" and empty_options.lib == [] and empty_options.no_lib == false
guard let target_case = resolver.library_options("{\"compilerOptions\":{\"target\":\"ES2022\"}}") else { exit 112 }
assert target_case.target == "ES2022" and target_case.lib == [] and target_case.no_lib == false
guard let listed_options = resolver.library_options("{\"compilerOptions\":{\"lib\":[\"es5\",\"dom\",\"ES2015.Promise\"]}}") else { exit 113 }
assert listed_options.target == "" and listed_options.lib == ["es5", "dom", "ES2015.Promise"] and listed_options.no_lib == false
guard let empty_lib_options = resolver.library_options("{\"compilerOptions\":{\"lib\":[]}}") else { exit 114 }
assert empty_lib_options.lib == []
guard let no_lib_true = resolver.library_options("{\"compilerOptions\":{\"noLib\":true}}") else { exit 115 }
assert no_lib_true.no_lib and no_lib_true.target == "" and no_lib_true.lib == []
guard let no_lib_false = resolver.library_options("{\"compilerOptions\":{\"noLib\":false}}") else { exit 116 }
assert no_lib_false.no_lib == false
guard let ignored_options = resolver.library_options("{\"compilerOptions\":{\"strict\":true,\"module\":\"esnext\",\"target\":\"es5\",\"lib\":[\"es2015\"],\"noLib\":false},\"files\":[\"a.ts\"]}") else { exit 117 }
assert ignored_options.target == "es5" and ignored_options.lib == ["es2015"] and ignored_options.no_lib == false
guard let jsonc_options = resolver.library_options("{/* config */ \"compilerOptions\": {\"target\": \"es5\", \"lib\": [\"es5\",], \"noLib\": true,},}") else { exit 118 }
assert jsonc_options.target == "es5" and jsonc_options.lib == ["es5"] and jsonc_options.no_lib
for invalid_options in [
  "", "{", "{\"compilerOptions\":", "[]", "null", "\"es5\"", "42",
  "{\"compilerOptions\":[]}", "{\"compilerOptions\":null}", "{\"compilerOptions\":\"es5\"}",
  "{\"compilerOptions\":{\"target\":5}}", "{\"compilerOptions\":{\"target\":null}}",
  "{\"compilerOptions\":{\"lib\":\"es5\"}}", "{\"compilerOptions\":{\"lib\":[\"es5\",1]}}", "{\"compilerOptions\":{\"lib\":null}}",
  "{\"compilerOptions\":{\"noLib\":\"true\"}}", "{\"compilerOptions\":{\"noLib\":1}}", "{\"compilerOptions\":{\"noLib\":null}}",
] {
  assert resolver.library_options(invalid_options) == null, invalid_options
}
# Parent-relative specifiers and directory imports in type resolution: `..` climbs from the importer's directory, a directory specifier resolves to its index.ts, a sibling file wins over the directory index, and a specifier leaving the project stays Unsupported.
var nested_types = files
nested_types["lib.ts"] = ""
nested_types["src/index.ts"] = ""
nested_types["src/dir/index.ts"] = ""
nested_types["src/nested/index.ts"] = ""
nested_types["src/thing.ts"] = ""
nested_types["src/thing/index.ts"] = ""
let climbed = resolver.resolve(nested_types, "src/nested/index.ts", "../../lib", mode: .TypesImport)
assert climbed.status == .Found and climbed.name == "lib.ts" and climbed.trace == ["lib.ts"]
let climbed_dir = resolver.resolve(nested_types, "src/nested/index.ts", "../..", mode: .TypesImport)
assert climbed_dir.status == .Found and climbed_dir.name == "src/index.ts"
assert climbed_dir.trace == ["index.ts", "index.tsx", "index.d.ts", "index.js", "index.jsx", "src/index.ts"]
let directory_import = resolver.resolve(nested_types, "main.ts", "./src/dir", mode: .TypesImport)
assert directory_import.status == .Found and directory_import.name == "src/dir/index.ts"
assert directory_import.trace == ["src/dir.ts", "src/dir.tsx", "src/dir.d.ts", "src/dir.js", "src/dir.jsx", "src/dir/index.ts"]
let sibling_first = resolver.resolve(nested_types, "main.ts", "./src/thing", mode: .TypesImport)
assert sibling_first.status == .Found and sibling_first.name == "src/thing.ts" and sibling_first.trace == ["src/thing.ts"]
assert resolver.resolve(nested_types, "main.ts", "../lib", mode: .TypesImport).status == .Unsupported
assert resolver.resolve(nested_types, "main.ts", "./../lib", mode: .TypesImport).status == .Unsupported
assert resolver.resolve(nested_types, "main.ts", "./src/dir", mode: .Import).status == .Missing
assert resolver.resolve_relatives(nested_types, [resolver.Request(importer: "src/nested/index.ts", specifier: "../../lib")], mode: .TypesImport)[0].name == "lib.ts"
# Explicit TypeScript specifiers resolve in typed mode to themselves or to their declaration file, like TypeScript's extension substitution.
var explicit_types = nested_types
explicit_types["src/decl.d.ts"] = ""
explicit_types["src/impl.tsx"] = ""
explicit_types["src/typed.d.mts"] = ""
explicit_types["src/mod.cts"] = ""
let ts_declaration = resolver.resolve(explicit_types, "main.ts", "./src/decl.ts", mode: .TypesImport)
assert ts_declaration.status == .Found and ts_declaration.name == "src/decl.d.ts" and ts_declaration.trace == ["src/decl.ts", "src/decl.tsx", "src/decl.d.ts"]
let ts_source = resolver.resolve(explicit_types, "main.ts", "./src/thing.ts", mode: .TypesImport)
assert ts_source.status == .Found and ts_source.name == "src/thing.ts" and ts_source.trace == ["src/thing.ts"]
let tsx_source = resolver.resolve(explicit_types, "main.ts", "./src/impl.tsx", mode: .TypesImport)
assert tsx_source.status == .Found and tsx_source.name == "src/impl.tsx"
let mts_declaration = resolver.resolve(explicit_types, "main.ts", "./src/typed.mts", mode: .TypesImport)
assert mts_declaration.status == .Found and mts_declaration.name == "src/typed.d.mts" and mts_declaration.trace == ["src/typed.mts", "src/typed.d.mts"]
let cts_source = resolver.resolve(explicit_types, "main.ts", "./src/mod.cts", mode: .TypesImport)
assert cts_source.status == .Found and cts_source.name == "src/mod.cts"

print "resolve tests passed"
