##! Compile a closed, in-memory noLib project.
use src.build.linker
use src.checker.checker
use src.core.model
use src.emit.printer
use src.parser.parser
use src.resolve.resolver

## Failed checks publish no artifacts.
export type ResultSet = {diagnostics: List[Str], entry: printer.Output, library: printer.Output, bundle: Str}

pure failed(diagnostics: List[Str]) -> ResultSet {
  let empty = printer.Output(code: "", mappings: "")
  ResultSet(diagnostics:, entry: empty, library: empty, bundle: "")
}

pure parse(files: Map[Str], index: Int, name: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(index:), name:, text: files.get(name) ?? ""))
}

## Resolve the sole relative dependency and check the actual ambient declaration.
export pure compile(files: Map[Str]) -> ResultSet {
  return failed(["TS6053"]) when "main.ts" not in files or "ambient.d.ts" not in files
  let entry = parse(files, 0, "main.ts")
  if entry.statements.is_empty() or entry.statements[0].kind != "import" { return failed(["unsupported"]) }
  let resolution = resolver.resolve(files, "main.ts", entry.statements[0].specifier)
  return failed(["TS2307"]) when resolution.status == .Missing
  if resolution.status != .Found or resolution.name != "lib.ts" { return failed(["unsupported"]) }
  let library = parse(files, 1, resolution.name)
  let ambient = parse(files, 2, "ambient.d.ts")
  let diagnostics = checker.check(entry, library, ambient)
  return failed(diagnostics) when ! diagnostics.is_empty()
  let bundle = linker.link(entry, library)
  return failed(["unsupported"]) when bundle == ""
  ResultSet(diagnostics: [], entry: printer.emit(entry, false), library: printer.emit(library, false), bundle:)
}
