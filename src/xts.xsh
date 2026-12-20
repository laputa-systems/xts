use src.core.model
use src.project.program

if args.len() < 2 or args.len() > 3 or args[0] not in ["check", "emit", "bundle"] {
  print "usage: xts (check|emit|bundle) [--check] PROJECT"
  exit 2
}

let checked = args.len() == 3
exit 2 when checked and (args[0] == "check" or args[1] != "--check")
let root = fp"{args[-1]}"
var operation = program.Check

if args[0] == "emit" {
  operation = .Emit
  if checked { operation = .CheckedEmit }
} else if args[0] == "bundle" {
  operation = .Bundle
  if checked { operation = .CheckedBundle }
}

var files: Map[Str] = {}

for input in root.glob("*.ts")? {
  let name = input.basename()
  continue when name.ends_with(".d.ts")
  exit 2 when input.is_symlink() or ! input.is_file()
  files[name] = input.read_text()?
}

for name in ["ambient.d.ts", "tsconfig.json"] {
  continue when name == "ambient.d.ts" and ! program.checks(operation)
  continue when name == "tsconfig.json" and operation == .Emit
  let input = fp"{root}/{name}"
  if input.exists() { files[name] = input.read_text()? }
}

let result = program.compile(files, operation)

if ! result.diagnostics.is_empty() {
  for item in result.diagnostics { print $item.code }
  exit 2 when result.diagnostics[0].category == .Unsupported
  exit 3 when result.diagnostics[0].category == .Internal
  exit 1
}

if args[0] == "bundle" {
  print $result.bundle
} else if args[0] == "emit" {
  let names: List[Str] = []
  for artifact in result.artifacts {
    let {name, output: js, ..} = artifact
    let map_text = json.encode(
      {version: 3, file: f"{name}.js", sources: [f"{name}.ts"], names: names, mappings: js.mappings},
    )?
    print (json.encode(
      {name: name, code: js.code, sourceMap: map_text, sha256: bytes.from_text(js.code).sha256().hex()},
    )?)
  }
}
