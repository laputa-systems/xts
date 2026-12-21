##! Compare ordered diagnostics against the frozen plain-text oracle files.
use src.core.locations
use src.core.model

## Development regressions and independently frozen projects.
export const cases = ["development/valid", "development/invalid", "heldout/cycle", "heldout/union", "development/project", "development/project_invalid", "heldout/malformed", "heldout/property_mismatch", "heldout/missing_property", "heldout/assignment_union", "development/missing_many", "heldout/recursive_graph", "heldout/recursive_order", "imports/alias_valid", "imports/alias_missing", "imports/annotated_invalid"]

## Frozen projects assign main.ts slot zero and the sole imported lib.ts slot one.
export proc render_project(root: Path, diagnostics: List[model.Diagnostic]) -> Result[Str, Error] {
  var rendered = ""
  for item in diagnostics {
    return "invalid diagnostic" unless item.file.index in [0, 1]
    let path = if item.file.index == 0 { fp"{root}/main.ts" } else { fp"{root}/lib.ts" }
    rendered += render(path, path.read_text()?, [item], file: item.file)
  }
  rendered
}

## Render one-based UTF-16 diagnostic positions in source order.
export pure render(filename: Path, source: Str, diagnostics: List[model.Diagnostic], file: model.FileId = model.FileId(0)) -> Str {
  var text = ""
  var previous = locations.origin
  for item in diagnostics {
    return "invalid diagnostic" unless item.file == file and item.category in [model.Syntax, model.Semantic]
    if item.span.start < previous.offset { previous = locations.origin }
    guard let point = locations.locate(source, item.span, previous) else { return "invalid diagnostic" }
    text += f"{filename}({point.line + 1},{point.column + 1}): error {item.code}: {item.message}\n"
    previous = point
  }
  text
}
