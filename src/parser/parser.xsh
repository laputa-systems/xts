##! Parse the supported identity program subset.
use src.core.model

pure identifier(name: Str) -> Bool {
  if ! rx"^[A-Za-z_$][A-Za-z0-9_$]*$".matches(name) { return false }
  !(name in ["break", "case", "catch", "class", "const", "continue", "debugger", "default", "delete", "do", "else", "export", "extends", "false", "finally", "for", "function", "if", "import", "in", "instanceof", "new", "null", "return", "super", "switch", "this", "throw", "true", "try", "typeof", "var", "void", "while", "with", "yield", "let", "enum", "await", "implements", "interface", "package", "private", "protected", "public", "static"])
}

## Reject sources outside the supported identity program subset.
export pure parse(source: model.Source) -> model.Parsed {
  var statements: List[model.Statement] = []
  var offset = 0
  let text = source.text
  while offset < text.byte_len() {
    let rest = text.byte_slice(offset, text.byte_len() - offset)
    let ws = rx"^[ \t\r\n]*".find(rest)[0]
    offset += ws.end
    if offset == text.byte_len() { break }
    let input = text.byte_slice(offset, text.byte_len() - offset)
    let function = rx"^export\s+function\s+([A-Za-z_$][A-Za-z0-9_$]*)\s*<\s*([A-Za-z_$][A-Za-z0-9_$]*)\s*>\s*\(\s*([A-Za-z_$][A-Za-z0-9_$]*)\s*:\s*([A-Za-z_$][A-Za-z0-9_$]*)\s*\)\s*:\s*([A-Za-z_$][A-Za-z0-9_$]*)\s*\{\s*return[ \t]+([A-Za-z_$][A-Za-z0-9_$]*)\s*;\s*\}".captures(input)
    let imported = rx"""^import\s*\{\s*([A-Za-z_$][A-Za-z0-9_$]*)\s*\}\s*from\s*('[^'\r\n\x5c]*'|"[^"\r\n\x5c]*")\s*;""".captures(input)
    let constant = rx"""^const\s+([A-Za-z_$][A-Za-z0-9_$]*)\s*:\s*([A-Za-z_$][A-Za-z0-9_$]*)\s*=\s*([A-Za-z_$][A-Za-z0-9_$]*)\s*\(\s*(0|[1-9][0-9]*|'[^'\r\n\x5c]*'|"[^"\r\n\x5c]*")\s*\)\s*;""".captures(input)
    let output = rx"^print\s*\(\s*([A-Za-z_$][A-Za-z0-9_$]*)\s*\)\s*;".captures(input)
    let declaration = rx"^declare\s+function\s+([A-Za-z_$][A-Za-z0-9_$]*)\s*\(\s*([A-Za-z_$][A-Za-z0-9_$]*)\s*:\s*([A-Za-z_$][A-Za-z0-9_$]*)\s*\)\s*:\s*void\s*;".captures(input)
    var kind = ""
    var name = ""
    var annotation = ""
    var value = ""
    var specifier = ""
    var length = 0
    if function.len() > 0 and identifier(function[1]) and identifier(function[2]) and identifier(function[3]) and function[2] == function[4] and function[2] == function[5] and function[3] == function[6] {
      kind = "identity"; name = function[1]; annotation = function[2]; value = function[3]; length = function[0].byte_len()
    } else if imported.len() > 0 and identifier(imported[1]) {
      kind = "import"; name = imported[1]; specifier = imported[2].byte_slice(1, imported[2].byte_len() - 2); length = imported[0].byte_len()
    } else if constant.len() > 0 and identifier(constant[1]) and identifier(constant[2]) and identifier(constant[3]) {
      kind = "const"; name = constant[1]; annotation = constant[2]; specifier = constant[3]; value = constant[4]; length = constant[0].byte_len()
    } else if output.len() > 0 and identifier(output[1]) {
      kind = "print"; name = output[1]; length = output[0].byte_len()
    } else if declaration.len() > 0 and identifier(declaration[1]) and identifier(declaration[2]) and identifier(declaration[3]) {
      kind = "declare"; name = declaration[1]; value = declaration[2]; annotation = declaration[3]; length = declaration[0].byte_len()
    } else {
      return model.Parsed(source:, statements: [], diagnostic: "unsupported syntax")
    }
    let span = model.Span(start: offset, end: offset + length)
    statements += [model.Statement(kind:, span:, name:, annotation:, value:, specifier:)]
    offset += length
  }
  model.Parsed(source:, statements:, diagnostic: "")
}
