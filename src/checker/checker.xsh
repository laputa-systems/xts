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
    if source == targets[i] { return i + 1 }
  }
  0
}

## Produce diagnostics in statement order for the supported program shape.
export pure check(entry: model.Parsed, library: model.Parsed, ambient: model.Parsed) -> List[Str] {
  if entry.diagnostic != "" or library.diagnostic != "" or ambient.diagnostic != "" { return ["unsupported"] }
  if entry.statements.len() != 3 or library.statements.len() != 1 or ambient.statements.len() != 1 { return ["unsupported"] }
  let imported = entry.statements[0]
  let local = entry.statements[1]
  let call = entry.statements[2]
  let function = library.statements[0]
  let declaration = ambient.statements[0]
  if imported.kind != "import" or local.kind != "const" or call.kind != "print" or function.kind != "identity" or declaration.kind != "declare" { return ["unsupported"] }
  if imported.name != function.name { return ["TS2305"] }
  if imported.name == local.name { return ["TS2440"] }
  if declaration.name in [imported.name, local.name] { return ["unsupported"] }
  if local.specifier != imported.name { return ["TS2304"] }
  let primitives = ["number", "string"]
  if local.annotation not in primitives or declaration.annotation not in primitives { return ["unsupported"] }
  var primitive = "number"
  if local.value.starts_with("\"") or local.value.starts_with("'") { primitive = "string" }
  let inferred = infer(function.annotation, primitive)
  var diagnostics: List[Str] = []
  if relation(inferred, [local.annotation]) == 0 { diagnostics += ["TS2322"] }
  if declaration.name != "print" or call.name != local.name {
    diagnostics += ["TS2304"]
  } else if relation(local.annotation, [declaration.annotation]) == 0 {
    diagnostics += ["TS2345"]
  }
  diagnostics
}
