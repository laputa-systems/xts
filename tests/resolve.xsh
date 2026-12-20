use src.resolve.resolver

const config = """{"compilerOptions":{"moduleResolution":"bundler","noLib":true}}"""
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

print "resolve tests passed"

let batch = resolver.resolve_relatives(files, [
  resolver.Request(importer: "main.ts", specifier: "./lib"),
  resolver.Request(importer: "main.ts", specifier: "./missing"),
  resolver.Request(importer: "main.ts", specifier: "../unsafe"),
])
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

let siblings = resolver.siblings(p"tests/multiple", [
  resolver.Request(importer: "main.ts", specifier: f"./{name}")
  for name in ["left", "left.js", "missing", "missing", "right.js", "../globals"]
])?
exit 23 unless siblings.probes == ["left.ts", "missing.ts", "right.ts"]
exit 24 unless siblings.files.len() == 2 and "missing.ts" not in siblings.files
exit 25 unless resolver.resolve(files, "main.ts", "./lib.js") == relative
