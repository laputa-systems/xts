use src.resolve.resolver

let config = """{"compilerOptions":{"moduleResolution":"bundler","noLib":true}}"""
let files: Map[Str] = {
  "tsconfig.json": config,
  "main.ts": "",
  "lib.ts": "",
  "ambient.d.ts": "",
  "package.json": """{"imports":{"#x":"./ambient.d.ts"}}""",
  "node_modules/pkg/package.json": """{"exports":{".":{"import":"./index.ts"}}}""",
  "node_modules/pkg/index.ts": ""
}
let relative = resolver.resolve(files, "main.ts", "./lib")
exit 1 unless relative.status == resolver.Found and relative.name == "lib.ts" and relative.trace == ["lib.ts"]
let missing = resolver.resolve(files, "main.ts", "./missing")
exit 2 unless missing.status == resolver.Missing and missing.name == "" and missing.trace == ["missing.ts"]
let internal = resolver.resolve(files, "main.ts", "#x")
exit 3 unless internal.status == resolver.Found and internal.name == "ambient.d.ts" and internal.trace == ["package.json", "ambient.d.ts"]
let package = resolver.resolve(files, "main.ts", "pkg")
exit 4 unless package.status == resolver.Found and package.name == "node_modules/pkg/index.ts" and package.trace == ["node_modules/pkg/package.json", "node_modules/pkg/index.ts"]
var unsupported = files
unsupported["node_modules/pkg/package.json"] = """{"exports":{".":{"default":"./index.ts","import":"./index.ts"}}}"""
exit 5 unless resolver.resolve(unsupported, "main.ts", "pkg").status == resolver.Unsupported
unsupported["tsconfig.json"] = """{"compilerOptions":{"moduleResolution":"node","noLib":true}}"""
exit 6 unless resolver.resolve(unsupported, "main.ts", "./lib").status == resolver.Unsupported
exit 7 unless resolver.resolve(files, "main.ts", "#missing").status == resolver.Missing
exit 8 unless resolver.resolve(files, "main.ts", "absent").status == resolver.Missing
exit 10 unless resolver.resolve(files, "main.ts", "./../lib").status == resolver.Unsupported
var alternative = files
alternative["node_modules/pkg/package.json"] = """{"exports":{".":"./index.ts"}}"""
exit 11 unless resolver.resolve(alternative, "main.ts", "pkg").status == resolver.Found
alternative["node_modules/pkg/package.json"] = """{"exports":{".":{"default":"./index.ts"}}}"""
exit 12 unless resolver.resolve(alternative, "main.ts", "pkg").status == resolver.Found
alternative["node_modules/pkg/package.json"] = """{"exports":{".":"./../lib.ts"}}"""
exit 13 unless resolver.resolve(alternative, "main.ts", "pkg").status == resolver.Unsupported
var count = 0
if args == ["1000"] { count = 1000 }
if args == ["10000"] { count = 10000 }
var index = 0
while index < count {
  let result = resolver.resolve(files, "main.ts", "./lib")
  exit 9 unless result.status == resolver.Found and result.name == "lib.ts"
  index += 1
}
print "resolve tests passed"
