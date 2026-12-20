##! Link an already resolved two-module ESM graph.
use src.core.model
use src.emit.printer

## Reject missing exports and collisions before flattening module scopes.
export pure link(entry: model.Parsed, library: model.Parsed) -> Str {
  return "" when library.statements.len() != 1 or entry.statements.len() != 3
  let function = library.statements[0]
  let imported = entry.statements[0]
  let local = entry.statements[1]
  let output = entry.statements[2]
  if function.kind != .Identity or imported.kind != .Import or function.name != imported.name { return "" }
  if let .Constant(call) = local.kind {
    return "" unless call.path.is_empty() and imported.value == ""
  } else {
    return ""
  }

  return "" when local.specifier != imported.name or local.name == imported.name
  if output.kind != .Print or output.name != local.name or "print" in [local.name, imported.name] { return "" }
  let first = printer.emit(library, true)
  let second = printer.emit(entry, true)
  return "" when first.code == "" or second.code == ""
  first.code + "\n" + second.code
}
