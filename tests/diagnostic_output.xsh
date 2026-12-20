##! Compare ordered diagnostics against the frozen plain-text oracle files.
use src.core.model

## Development regressions and independently frozen projects.
export const cases = ["development/valid", "development/invalid", "heldout/cycle", "heldout/union", "development/project", "development/project_invalid", "heldout/malformed", "heldout/property_mismatch", "heldout/missing_property", "heldout/assignment_union", "development/missing_many", "heldout/recursive_graph", "heldout/recursive_order"]

## Render the known single-source LF fixtures using UTF-16 columns.
export pure render(filename: Path, source: Str, diagnostics: List[model.Diagnostic]) -> Str {
  var text = ""
  for item in diagnostics {
    return "invalid diagnostic" unless item.file == model.FileId(0) and item.category in [model.Syntax, model.Semantic]
    return "invalid diagnostic" unless item.span.start >= 0 and item.span.end >= item.span.start and item.span.end <= source.byte_len()
    let before = source.byte_slice(0, item.span.start)
    let lines = before.split("\n")
    var column = 1
    for index in range(lines[-1].byte_len()) {
      let b = lines[-1].byte_at(index) ?? -1
      if b >= 240 { column += 2 } else if b < 128 or b >= 192 { column += 1 }
    }
    text += f"{filename}({lines.len()},{column}): error {item.code}: {item.message}\n"
  }
  text
}
