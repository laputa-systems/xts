##! Bind and check a resolved identity call and ambient output function.
use src.core.model

## Infer T for a signature whose argument and result share T.
export pure infer(parameter: Str, argument: Str) -> Str {
  var substitutions: Map[Str] = {}
  substitutions[parameter] = argument
  substitutions.get(parameter) ?? ""
}

## Count the alternatives examined up to and including the first match.
export pure relation(source: Str, targets: List[Str]) -> Int {
  for i in range(targets.len()) {
    return i + 1 when source == targets[i]
  }

  0
}

## Produce diagnostics in statement order for the supported program shape.
export pure check(entry: model.Parsed, library: model.Parsed, ambient: model.Parsed) -> List[Str] {
  if ! entry.diagnostics.is_empty() or ! library.diagnostics.is_empty() or ! ambient.diagnostics.is_empty() { return ["unsupported"] }
  if entry.statements.len() != 3 or library.statements.len() != 1 or ambient.statements.len() != 1 {
    return ["unsupported"]
  }

  let imported = entry.statements[0]
  let local = entry.statements[1]
  let call = entry.statements[2]
  let function = library.statements[0]
  let declaration = ambient.statements[0]
  if imported.kind != .Import or local.kind != .Constant or call.kind != .Print or function.kind != .Identity or declaration.kind != .Declare {
    return ["unsupported"]
  }

  return ["TS2305"] when imported.name != function.name
  return ["TS2440"] when imported.name == local.name
  return ["unsupported"] when declaration.name in [imported.name, local.name]
  return ["TS2304"] when local.specifier != imported.name
  let primitives = ["number", "string"]
  if local.annotation not in primitives or declaration.annotation not in primitives { return ["unsupported"] }
  var primitive = "number"
  if local.value.starts_with("\"") or local.value.starts_with("'") { primitive = "string" }
  let inferred = infer(function.annotation, primitive)
  let diagnostics: List[Str] = collect {
    yield "TS2322" when relation(inferred, [local.annotation]) == 0
    if declaration.name != "print" or call.name != local.name {
      yield "TS2304"
    } else if relation(local.annotation, [declaration.annotation]) == 0 {
      yield "TS2345"
    }
  }
  diagnostics
}
