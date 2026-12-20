use src.project.program

if args.len() != 2 or args[0] not in ["check", "emit", "bundle"] {
  print "usage: xts (check|emit|bundle) PROJECT"
  exit 2
}

let root = fp"{args[1]}"
var files: Map[Str] = {}

for name in ["main.ts", "lib.ts", "ambient.d.ts", "tsconfig.json"] {
  let input = fp"{root}/{name}"
  if input.exists() { files[name] = input.read_text()? }
}

let result = program.compile(files)

if ! result.diagnostics.is_empty() {
  print result.diagnostics.join("\n")
  exit 2 when "unsupported" in result.diagnostics
  exit 1
}

if args[0] == "bundle" {
  print $result.bundle
} else if args[0] == "emit" {
  let names: List[Str] = []
  let outputs = [result.entry, result.library]
  let modules = ["main", "lib"]
  for i in range(2) {
    let name = modules[i]
    let js = outputs[i]
    let map_text = json.encode(
      {version: 3, file: f"{name}.js", sources: [f"{name}.ts"], names: names, mappings: js.mappings},
    )?
    print (json.encode(
      {name: name, code: js.code, sourceMap: map_text, sha256: bytes.from_text(js.code).sha256().hex()},
    )?)
  }
}
