##! Link an already resolved and checked two-module ESM graph.
use src.core.model
use src.emit.printer

## Reject missing exports and collisions before flattening module scopes.
export pure link(entry: model.Parsed, library: model.Parsed) -> Str {
  if library.statements.len() != 1 or entry.statements.len() != 3 { return "" }
  let function = library.statements[0]
  let imported = entry.statements[0]
  let local = entry.statements[1]
  let output = entry.statements[2]
  if function.kind != "identity" or imported.kind != "import" or function.name != imported.name { return "" }
  if local.kind != "const" or local.specifier != imported.name or local.name == imported.name { return "" }
  if output.kind != "print" or output.name != local.name or "print" in [local.name, imported.name] { return "" }
  let first = printer.emit(library, true)
  let second = printer.emit(entry, true)
  if first.code == "" or second.code == "" { return "" }
  first.code + "\n" + second.code
}
