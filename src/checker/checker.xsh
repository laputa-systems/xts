##! Bind and check a resolved identity call and ambient output function.
use src.checker.relations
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

pure type_name(ref: model.TypeRef) -> Str {
  return ref.name when ref.argument == ""
  f"{ref.name}<{ref.argument}>"
}

## Check a sequence of identity calls and ambient output expressions in source order.
export pure check(entry: model.Parsed, libraries: Map[model.Parsed], ambient: model.Parsed) -> List[model.Diagnostic] {
  let file = entry.source.id
  let start = model.Span(start: 0, end: 0)
  if ambient.statements.len() != 1 {
    return [problem(file, start, "unsupported", "Expected identity exports and one ambient declaration")]
  }

  let declaration = ambient.statements[0]
  if declaration.kind != .Declare or declaration.annotation not in ["number", "string"] {
    return [problem(ambient.source.id, declaration.span, "unsupported", "Unsupported ambient declaration")]
  }

  var exports: Map[List[Str]] = {}
  for {key, value: library} in libraries {
    var names = []
    for stmt in library.statements {
      if stmt.kind != .Identity or stmt.name in names {
        return [problem(library.source.id, stmt.span, "unsupported", "Expected distinct identity exports")]
      }
      names += [stmt.name]
    }
    exports[key] = names
  }

  var unresolved = []
  var imports = []
  var locals: Map[Int] = {}
  var nodes: List[relations.Node] = [.Number, .Text]
  var labels = ["number", "string"]
  var ids: Map[Int] = {number: 0, string: 1}
  for stmt in entry.statements {
    if let .Generic(fields) = stmt.kind {
      for primitive in range(2) {
        let label = f"{stmt.name}<{labels[primitive]}>"
        if label in ids { return [problem(file, stmt.span, "unsupported", "Duplicate interface")] }
        let index = nodes.len()
        var properties: Map[Int] = {}
        properties[fields.payload] = primitive
        properties[fields.recursive] = index
        nodes += [.Object(properties)]
        labels += [label]
        ids[label] = index
      }
    }
  }

  var diagnostics: List[model.Diagnostic] = []
  for stmt in entry.statements {
    let {name, span, ..} = stmt
    if stmt.kind == .Import {
      var exported = name
      if stmt.value != "" { exported = stmt.value }
      if exported not in (exports.get(stmt.specifier) ?? []) {
        unresolved += [name]
        diagnostics += [
          problem(file, span, "TS2305", f"Module '{stmt.specifier}' has no exported member '{exported}'."),
        ]
      } else if name in imports or name in locals {
        diagnostics += [problem(file, span, "TS2300", f"Duplicate identifier '{name}'.")]
      } else {
        imports += [name]
      }
    } else if stmt.kind is .Generic(_) {
      continue
    } else if let .Ambient(ref) = stmt.kind {
      guard let index = ids.get(type_name(ref)) else { return [problem(file, span, "unsupported", "Unknown type")] }
      if name in locals or name in imports { return [problem(file, span, "unsupported", "Duplicate binding")] }
      locals[name] = index
    } else if let .Constant(call) = stmt.kind {
      if name in imports {
        diagnostics += [
          problem(file, span, "TS2440", f"Import declaration conflicts with local declaration of '{name}'."),
        ]
      } else if name in locals {
        diagnostics += [problem(file, span, "TS2451", f"Cannot redeclare block-scoped variable '{name}'.")]
      }

      var parts = []
      for ref in call.targets {
        guard let index = ids.get(type_name(ref)) else { return [problem(file, span, "unsupported", "Unknown type")] }
        if index not in parts { parts += [index] }
      }

      var target = parts[0]
      if parts.len() > 1 {
        target = nodes.len()
        nodes += [.Union(parts)]
        labels += [[labels[i] for i in parts].join(" | ")]
      }

      if stmt.specifier in imports {
        var argument = 0
        if ! call.path.is_empty() {
          guard let root = locals.get(call.path[0]) else {
            return [problem(file, span, "unsupported", "Unknown value")]
          }
          argument = root
          for member in call.path[1..] {
            if let .Object(properties) = nodes[argument] {
              guard let index = properties.get(member) else {
                return [problem(file, span, "unsupported", "Unknown property")]
              }
              argument = index
            } else {
              return [problem(file, span, "unsupported", "Expected object")]
            }
          }
        } else if stmt.value.starts_with("\"") or stmt.value.starts_with("'") {
          argument = 1
        }

        guard let inferred = relations.infer(relations.Signature([0], 0), [argument]) else {
          return [problem(file, span, "unsupported", "Cannot infer type")]
        }
        if ! relations.assignable(nodes, inferred, target) {
          diagnostics += [
            problem(
              file,
              call.site,
              "TS2322",
              f"Type '{labels[inferred]}' is not assignable to type '{labels[target]}'.",
            ),
          ]
        }
      } else if stmt.specifier not in unresolved {
        diagnostics += [problem(file, span, "TS2304", f"Cannot find name '{stmt.specifier}'.")]
      }

      locals[name] = target
    } else if stmt.kind == .Print {
      if declaration.name != "print" {
        diagnostics += [problem(file, span, "TS2304", "Cannot find name 'print'.")]
      } else if let Ok(argument) = locals.get(name) {
        if ! relations.assignable(nodes, argument, ids.get(declaration.annotation) ?? -1) {
          diagnostics += [
            problem(
              file,
              span,
              "TS2345",
              f"Argument of type '{labels[argument]}' is not assignable to parameter of type '{declaration.annotation}'.",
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
