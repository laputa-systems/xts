##! Bind entry imports to side-effect-free identity exports.
use src.core.model
use src.emit.printer

## Only declarations reachable by a named entry import become runtime functions.
export pure link(entry: model.Parsed, libraries: Map[model.Parsed]) -> Str {
  var definitions = []
  var functions = []
  var values = []
  var printed = false
  for stmt in entry.statements {
    let name = stmt.name
    if stmt.kind is .Import(_) {
      return "" when name in functions or name in values or name == "print"
      guard let library = libraries.get(stmt.specifier) else { return "" }
      var exported = name
      if stmt.value != "" { exported = stmt.value }
      var selected = library
      selected.statements = []
      var seen = []
      for item in library.statements {
        return "" when item.kind != .Identity or item.name in seen
        seen += [item.name]
        if item.name == exported {
          var binding = item
          binding.name = name
          selected.statements = [binding]
        }
      }
      guard let definition = printer.emit(selected, true) else { return "" }
      return "" when definition.code == ""
      definitions += [definition.code]
      functions += [name]
    } else if stmt.kind is .Generic(_) {
      continue
    } else if stmt.kind is .Ambient(_) {
      return "" when name in values or name in functions or name == "print"
      values += [name]
    } else if let .Constant(call) = stmt.kind {
      return "" when name in values or name in functions or name == "print" or stmt.specifier not in functions
      if let .Access(root, _) = call.argument {
        return "" when root not in values
      }
      values += [name]
    } else if stmt.kind == .Print {
      return "" when name not in values
      printed = true
    } else { return "" }
  }
  return "" unless printed and ! functions.is_empty()
  guard let body = printer.emit(entry, true) else { return "" }
  return "" when body.code == ""
  definitions.join("\n") + "\n" + body.code
}
