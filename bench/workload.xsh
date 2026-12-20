use src.core.model
use src.emit.printer
use src.parser.parser
use src.resolve.resolver

exit 2 unless args.len() == 2
let size = args[1] as Int

if args[0] == "resolve" {
  exit 2 unless size in [1000, 10000]
  var files: Map[Str] = {"tsconfig.json": p"tests/project/tsconfig.json".read_text()?}
  for i in range(size) {
    files[f"m{i}.ts"] = f"./m{(i + 1) % size}"
  }

  let requests = [resolver.Request(importer: f"m{i}.ts", specifier: files.get(f"m{i}.ts")?) for i in range(size)]
  let resolutions = resolver.resolve_relatives(files, requests)
  exit 1 unless resolutions.len() == size
  var current = "m0.ts"
  for i in range(size) {
    exit 1 unless requests[i].importer == current
    let found = resolutions[i]
    exit 1 unless found.status == .Found and found.name == f"m{(i + 1) % size}.ts"
    current = found.name
  }

  exit 1 unless current == "m0.ts"
} else if args[0] == "intern" {
  exit 2 unless size in [100000, 1000000]
  var symbols: Map[model.SymbolId] = {}
  let nodes: List[model.NodeId] = collect {
    for i in range(size) {
      let key = f"symbol{i}"
      symbols[key] = model.SymbolId(generation: 1, index: i)
      yield model.NodeId(model.FileId(i / 100), i % 100)
    }
  }
  for i in range(size) {
    let id = symbols.get(f"symbol{i}")?
    exit 1 unless nodes[id.index].file.index * 100 + nodes[id.index].index == i
  }
} else if args[0] == "frontend" {
  exit 2 unless size in [1, 10, 100]
  let source = p"tests/project/main.ts".read_text()?
  var total = 0
  var files = 0
  while total < size * 1048576 {
    let parsed = parser.parse(model.Source(id: model.FileId(files), name: "main.ts", text: source))
    exit 1 unless parsed.statements.len() == 3
    let result = printer.emit(parsed, false)?
    exit 1 unless result.mappings == "AAAA;AACA;AACA" and result.code.ends_with("print(result);")
    total += source.byte_len()
    files += 1
  }

  print f"{files} files {total} bytes"
} else {
  exit 2
}

print f"{args[0]} {size}"
