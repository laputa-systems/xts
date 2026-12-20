##! Erase identity signatures and emit statement-level source mappings.
use src.core.model

## JavaScript and a source map v3 mappings field for one input.
export type Output = {code: Str, mappings: Str}

pure vlq(delta: Int) -> Str {
  let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  var n = delta * 2
  if n < 0 { n = 1 - n }
  var encoded = ""
  loop {
    var digit = n % 32
    n = n / 32
    if n > 0 { digit += 32 }
    encoded += alphabet[digit..digit + 1]
    if n == 0 { break }
  }
  encoded
}

## Emit one line per statement. Linked modules omit their import/export syntax.
export pure emit(file: model.Parsed, linked: Bool) -> Output {
  var lines: List[Str] = []
  var segments: List[Str] = []
  var offset = 0
  var line = 0
  var column = 0
  var previous_line = 0
  var previous_column = 0
  let empty = Output(code: "", mappings: "")
  if file.diagnostic != "" { return empty }
  for stmt in file.statements {
    if stmt.kind == "declare" or (linked and stmt.kind == "import") { continue }
    let name = stmt.name
    let value = stmt.value
    let spec = stmt.specifier
    var code = ""
    if stmt.kind == "identity" {
      var prefix = "export "
      if linked { prefix = "" }
      code = f"{prefix}function {name}({value}) " + "{ return " + value + "; }"
    } else if stmt.kind == "import" {
      code = "import { " + name + " } from \"" + spec + ".js\";"
    } else if stmt.kind == "const" {
      code = f"const {name} = {spec}({value});"
    } else if stmt.kind == "print" {
      code = f"print({name});"
    } else { return empty }
    if stmt.span.start < offset or stmt.span.end > file.source.text.byte_len() { return empty }
    while offset < stmt.span.start {
      let b = file.source.text.byte_at(offset) ?? -1
      if b == 10 {
        line += 1
        column = 0
      } else if b >= 240 {
        column += 2
      } else if b < 128 or b >= 192 {
        column += 1
      }
      offset += 1
    }
    lines += [code]
    segments += ["AA" + vlq(line - previous_line) + vlq(column - previous_column)]
    previous_line = line
    previous_column = column
  }
  Output(code: lines.join("\n"), mappings: segments.join(";"))
}
