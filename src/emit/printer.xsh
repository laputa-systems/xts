##! Erase identity signatures and emit statement-level source mappings.
use src.core.model

## JavaScript and a source map v3 mappings field for one input.
export type Output = {code: Str, mappings: Str}

## Input errors never return a partial script or map.
export enum Failure { ParseErrors, InvalidSpan, Unsupported }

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
    break when n == 0
  }

  encoded
}

pure procedure_body(statements: List[model.BodyStatement]) -> Str {
  var code = "{ "
  for statement in statements {
    if let .MethodCall(receiver, method) = statement {
      code += f"{receiver}.{method}(); "
    } else if let .ForOf(iteration, body) = statement {
      let keyword = match iteration.binding {
        model.Var => "var"
        model.Let => "let"
        model.Const => "const"
      }
      code += f"for ({keyword} {iteration.name} of {iteration.iterable}) " + procedure_body(body) + " "
    }
  }
  code + "}"
}

## Emit one line per statement. Linked modules omit their import/export syntax.
export pure emit(file: model.Parsed, linked: Bool) -> Result[Output, Failure] {
  var lines = []
  var segments = []
  var offset = 0
  var line = 0
  var column = 0
  var previous_line = 0
  var previous_column = 0
  return Err(ParseErrors) when ! file.diagnostics.is_empty()
  for stmt in file.statements {
    continue when stmt.kind is .Declare(_) or (linked and stmt.kind is .Import(_))
    continue when stmt.kind is .Generic(_) or stmt.kind is .Interface(_)
    continue when stmt.kind is .Ambient(_) or stmt.kind is .TypeOnly(_)
    continue when stmt.kind is .TypeAlias(_) and !file.source.name.ends_with(".d.ts")
    let {name, value, specifier: spec, ..} = stmt
    var code = ""
    if stmt.kind == .Identity {
      var prefix = "export "
      if linked { prefix = "" }
      code = f"{prefix}function {name}({value}) " + "{ return " + value + "; }"
    } else if let .ExportProcedure(statements) = stmt.kind {
      return Err(Unsupported) when linked
      code = f"export function {name}() " + procedure_body(statements)
    } else if stmt.kind is .ExportInteger(_) or stmt.kind is .ExportString(_) {
      return Err(Unsupported) when linked
      code = f"export const {name} = {value};"
    } else if let .ExportConstruction(path, _) = stmt.kind {
      return Err(Unsupported) when linked
      code = f"export let {name} = new " + path.join(".") + "();"
    } else if let .ExportMemberCall(path, literals) = stmt.kind {
      return Err(Unsupported) when linked
      code = f"export const {name} = " + path.join(".") + "(" + literals.join(", ") + ");"
    } else if stmt.kind == .ModuleMarker {
      return Err(Unsupported) when linked
      code = "export {};"
    } else if stmt.kind == .SideEffectImport {
      return Err(Unsupported) when linked
      code = f"import \"{spec}\";"
    } else if stmt.kind is .Import(_) or stmt.kind in [model.Reexport, model.ExportAll] {
      return Err(Unsupported) when linked
      let keyword = if stmt.kind is .Import(_) { "import" } else { "export" }
      var binding = name
      if value != "" and value != name { binding = f"{value} as {name}" }
      var clause = "{ " + binding + " }"
      if stmt.kind == .ExportAll { clause = if name == "" { "*" } else { f"* as {name}" } }
      var target = spec
      if spec.starts_with("./") and ! spec.ends_with(".js") { target += ".js" }
      code = keyword + " " + clause + " from \"" + target + "\";"
    } else if stmt.kind is .Constant(_) {
      let expression = if spec == "" { value } else { f"{spec}({value})" }
      code = f"const {name} = {expression};"
    } else if let .PrintInteger(number) = stmt.kind {
      code = f"print({number});"
    } else if stmt.kind == .Print {
      code = f"print({name});"
    } else {
      return Err(Unsupported)
    }

    if stmt.span.start < offset or stmt.span.end < stmt.span.start or stmt.span.end > file.source.text.byte_len() {
      return Err(InvalidSpan)
    }

    let first = file.source.text.byte_at(stmt.span.start) ?? -1
    return Err(InvalidSpan) when first >= 128 and first < 192
    while offset < stmt.span.start {
      let b = file.source.text.byte_at(offset) ?? -1
      if b == 13 {
        line += 1
        column = 0
      } else if b == 10 {
        if offset == 0 or file.source.text.byte_at(offset - 1) != 13 { line += 1 }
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

  Ok(Output(code: lines.join("\n"), mappings: segments.join(";")))
}
