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

pure problem(file: model.FileId, span: model.Span, code: Str, message: Str) -> model.Diagnostic {
  if code == "unsupported" {
    return model.Diagnostic(category: .Unsupported, code:, message:, file:, span:)
  }

  model.Diagnostic(category: .Semantic, code:, message:, file:, span:)
}

## Check a sequence of identity calls and ambient output expressions in source order.
export pure check(entry: model.Parsed, library: model.Parsed, ambient: model.Parsed) -> List[model.Diagnostic] {
  let file = entry.source.id
  let start = model.Span(start: 0, end: 0)
  if library.statements.is_empty() or ambient.statements.len() != 1 {
    return [problem(file, start, "unsupported", "Expected identity exports and one ambient declaration")]
  }

  let declaration = ambient.statements[0]
  if declaration.kind != .Declare or declaration.annotation not in ["number", "string"] {
    return [problem(ambient.source.id, declaration.span, "unsupported", "Unsupported ambient declaration")]
  }

  var exports: Map[Str] = {}
  for stmt in library.statements {
    if stmt.kind != .Identity or stmt.name in exports {
      return [problem(library.source.id, stmt.span, "unsupported", "Expected distinct identity exports")]
    }

    exports[stmt.name] = stmt.annotation
  }

  var unresolved = []
  var imports: Map[Str] = {}
  var locals: Map[Str] = {}
  var diagnostics: List[model.Diagnostic] = []
  for stmt in entry.statements {
    let {name, span, ..} = stmt
    if stmt.kind == .Import {
      if name not in exports {
        unresolved += [name]
        diagnostics += [problem(file, span, "TS2305", f"Module '{stmt.specifier}' has no exported member '{name}'.")]
      } else if name in imports or name in locals {
        diagnostics += [problem(file, span, "TS2300", f"Duplicate identifier '{name}'.")]
      } else {
        imports[name] = exports.get(name) ?? ""
      }
    } else if stmt.kind == .Constant {
      if name in imports {
        diagnostics += [
          problem(file, span, "TS2440", f"Import declaration conflicts with local declaration of '{name}'."),
        ]
      } else if name in locals {
        diagnostics += [problem(file, span, "TS2451", f"Cannot redeclare block-scoped variable '{name}'.")]
      }

      if stmt.annotation not in ["number", "string"] {
        return [problem(file, span, "unsupported", "Unsupported type annotation")]
      }

      locals[name] = stmt.annotation
      if let Ok(parameter) = imports.get(stmt.specifier) {
        var primitive = "number"
        if stmt.value.starts_with("\"") or stmt.value.starts_with("'") { primitive = "string" }
        let inferred = infer(parameter, primitive)
        if relation(inferred, [stmt.annotation]) == 0 {
          diagnostics += [
            problem(file, span, "TS2322", f"Type '{inferred}' is not assignable to type '{stmt.annotation}'."),
          ]
        }
      } else if stmt.specifier not in unresolved {
        diagnostics += [problem(file, span, "TS2304", f"Cannot find name '{stmt.specifier}'.")]
      }
    } else if stmt.kind == .Print {
      if declaration.name != "print" {
        diagnostics += [problem(file, span, "TS2304", "Cannot find name 'print'.")]
      } else if let Ok(argument) = locals.get(name) {
        if relation(argument, [declaration.annotation]) == 0 {
          diagnostics += [
            problem(
              file,
              span,
              "TS2345",
              f"Argument of type '{argument}' is not assignable to parameter of type '{declaration.annotation}'.",
            ),
          ]
        }
      } else {
        diagnostics += [problem(file, span, "TS2304", f"Cannot find name '{name}'.")]
      }
    } else {
      return [problem(file, span, "unsupported", "Unsupported statement in entry module")]
    }
  }

  diagnostics
}
