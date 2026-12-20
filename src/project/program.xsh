##! Compile a closed, in-memory noLib project.
use src.core.model
use src.parser.parser
use src.checker.checker
use src.resolve.resolver
use src.emit.printer
use src.build.linker

## Failed checks publish no artifacts.
export type ResultSet = {diagnostics: List[Str], entry: printer.Output, library: printer.Output, bundle: Str}

pure failed(diagnostics: List[Str]) -> ResultSet {
  let empty = printer.Output(code: "", mappings: "")
  ResultSet(diagnostics:, entry: empty, library: empty, bundle: "")
}

pure parse(files: Map[Str], index: Int, name: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(index: index), name:, text: files.get(name) ?? ""))
}

## Resolve the sole relative dependency and check the actual ambient declaration.
export pure compile(files: Map[Str]) -> ResultSet {
  if "main.ts" not in files or "ambient.d.ts" not in files { return failed(["TS6053"]) }
  let entry = parse(files, 0, "main.ts")
  if entry.statements.len() == 0 or entry.statements[0].kind != "import" { return failed(["unsupported"]) }
  let resolution = resolver.resolve(files, "main.ts", entry.statements[0].specifier)
  if resolution.status == resolver.Missing { return failed(["TS2307"]) }
  if resolution.status != resolver.Found or resolution.name != "lib.ts" { return failed(["unsupported"]) }
  let library = parse(files, 1, resolution.name)
  let ambient = parse(files, 2, "ambient.d.ts")
  let diagnostics = checker.check(entry, library, ambient)
  if diagnostics.len() > 0 { return failed(diagnostics) }
  let bundle = linker.link(entry, library)
  if bundle == "" { return failed(["unsupported"]) }
  ResultSet(diagnostics: [], entry: printer.emit(entry, false), library: printer.emit(library, false), bundle:)
}
