use src.project.program

var files: Map[Str] = {}
for name in ["main.ts", "lib.ts", "ambient.d.ts", "tsconfig.json"] {
  files[name] = fp"tests/project/{name}".read_text()?
}
let result = program.compile(files)
exit 1 unless result.diagnostics == [] and result.entry.mappings == "AAAA;AACA;AACA"
exit 1 unless result.library.code == "export function identity(x) { return x; }"
exit 1 unless result.bundle == "function identity(x) { return x; }\nconst result = identity(42);\nprint(result);"
let main = files.get("main.ts")?
let invalid: Map[Str] = {
  TS2307: main.replace("./lib", with: "./missing"),
  TS2305: main.replace("identity", with: "absent"),
  TS2322: main.replace("42", with: "'wrong'"),
  TS2304: main.replace("print(result)", with: "print(other)"),
  unsupported: main + "?"
}
for {key: code, value: text} in invalid {
  var changed = files
  changed["main.ts"] = text
  let rejected = program.compile(changed)
  exit 2 unless rejected.diagnostics == [code] and rejected.bundle == "" and rejected.entry.code == ""
}
files["ambient.d.ts"] = "declare function print(x: string): void;"
exit 3 unless program.compile(files).diagnostics == ["TS2345"]
print "project passed"
