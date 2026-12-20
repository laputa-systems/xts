##! Check assignments and identity calls, including required properties from tsrs 6afe1493 relater_2::report_unmatched_property.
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

pure union_parts(targets: List[model.TypeRef], ids: Map[Int]) -> List[Int] {
  var parts = []
  for ref in targets {
    guard let index = ids.get(type_name(ref)) else { return [] }
    if index not in parts { parts += [index] }
  }

  [i for i in [1, 0, 2] if i in parts] + [i for i in parts if i > 2]
}

pure mismatch(source: Str, target: Str) -> Str {
  f"Type '{source}' is not assignable to type '{target}'."
}

type Explanation = {code: Str, message: Str}

pure missing_properties(source: Str, target: Str, missing: List[Str]) -> Explanation {
  if missing.len() == 1 {
    return Explanation(code: "TS2741", message: f"Property '{missing[0]}' is missing in type '{source}' but required in type '{target}'.")
  }
  let prefix = f"Type '{source}' is missing the following properties from type '{target}': "
  if missing.len() > 5 {
    let first = missing[..4].join(", ")
    return Explanation(code: "TS2740", message: prefix + f"{first}, and {missing.len() - 4} more.")
  }
  Explanation(code: "TS2739", message: prefix + missing.join(", "))
}

pure detail(nodes: List[relations.Node], labels: List[Str], fields: Map[List[Str]], source: Int, target: Int) -> Explanation? {
  let message = mismatch(labels[source], labels[target])
  if let .Union(parts) = nodes[source] {
    for part in parts {
      guard relations.assignable(nodes, part, target) else {
        guard let cause = detail(nodes, labels, fields, part, target) else { return null }
        return Explanation(code: "TS2322", message: message + "\n  " + cause.message.replace("\n", with: "\n  "))
      }
    }
  }

  var left = source
  var right = target
  var seen = []
  var path = []
  var reason = ""
  while left >= 3 and right >= 3 {
    if let .Object(actual) = nodes[left] {
      if let .Object(required) = nodes[right] {
        let pair = f"{left}:{right}"
        return null when pair in seen
        seen += [pair]
        guard let names = fields.get(labels[right]) else { return null }
        let missing = [name for name in names if name not in actual]
        if ! missing.is_empty() {
          let cause = missing_properties(labels[left], labels[right], missing)
          return cause when path.is_empty()
          reason = cause.message
          break
        }
        var changed = false
        for name in names {
          guard let from = actual.get(name) else { return null }
          guard let to = required.get(name) else { return null }
          continue when f"{from}:{to}" in seen or relations.assignable(nodes, from, to)
          path += [name]
          left = from
          right = to
          changed = true
          break
        }

        return null unless changed
        continue
      }
    }

    break
  }

  return Explanation(code: "TS2322", message:) when path.is_empty()
  let access = path.join(".")
  var context = f"Types of property '{access}' are incompatible."
  if path.len() > 1 { context = f"The types of '{access}' are incompatible between these types." }
  if reason == "" { reason = mismatch(labels[left], labels[right]) }
  Explanation(code: "TS2322", message: message + "\n  " + context + "\n    " + reason)
}

## Check a sequence of identity calls and ambient output expressions in source order.
export pure check(entry: model.Parsed, libraries: Map[model.Parsed], ambient: model.Parsed) -> List[model.Diagnostic] {
  let file = entry.source.id
  let start = model.Span(start: 0, end: 0)
  var print_type = ""
  if ambient.statements.len() > 1 {
    return [problem(file, start, "unsupported", "Expected one ambient output declaration")]
  }

  if ! ambient.statements.is_empty() {
    let declaration = ambient.statements[0]
    if declaration.kind != .Declare or declaration.annotation not in ["number", "string"] {
      return [problem(ambient.source.id, declaration.span, "unsupported", "Unsupported ambient declaration")]
    }

    if declaration.name == "print" { print_type = declaration.annotation }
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
  var nodes: List[relations.Node] = [.Number, .Text, .Boolean]
  var labels = ["number", "string", "boolean"]
  var ids: Map[Int] = {number: 0, string: 1, boolean: 2}
  var field_names: Map[List[Str]] = {}
  for stmt in entry.statements {
    if let .Generic(fields) = stmt.kind {
      for primitive in range(3) {
        let label = f"{stmt.name}<{labels[primitive]}>"
        if label in ids { return [problem(file, stmt.span, "unsupported", "Duplicate interface")] }
        let index = nodes.len()
        var properties: Map[Int] = {}
        properties[fields.payload] = primitive
        properties[fields.recursive] = index
        nodes += [.Object(properties)]
        labels += [label]
        ids[label] = index
        field_names[label] = [fields.payload, fields.recursive]
      }
    } else if stmt.kind is .Interface(_) {
      return [problem(file, stmt.span, "unsupported", "Duplicate type")] when stmt.name in ids
      ids[stmt.name] = nodes.len()
      labels += [stmt.name]
      nodes += [.Object({})]
    }
  }

  for stmt in entry.statements {
    if let .Interface(properties) = stmt.kind {
      var members: Map[Int] = {}
      let names = collect {
        for member in properties {
          let key = type_name(member.target)
          guard let target = ids.get(key) else {
            return [problem(file, stmt.span, "unsupported", "Unknown property type")]
          }
          if member.name in members { return [problem(file, stmt.span, "unsupported", "Duplicate member")] }
          members[member.name] = target
          yield member.name
        }
      }
      field_names[stmt.name] = names
      guard let index = ids.get(stmt.name) else {
        return [problem(file, stmt.span, "unsupported", "Unknown interface")]
      }
      nodes[index] = .Object(members)
    }
  }

  var diagnostics: List[model.Diagnostic] = []
  for stmt in entry.statements {
    let {name, span, ..} = stmt
    var targets: List[model.TypeRef] = []
    if let .Ambient(variable) = stmt.kind {
      if variable.exported or variable.binding != .Const {
        return [problem(file, span, "unsupported", "Unsupported ambient variable binding")]
      }
      targets = variable.targets
    }
    if let .Constant(call) = stmt.kind { targets = call.targets }
    var target = -1
    if ! targets.is_empty() {
      let parts = union_parts(targets, ids)
      return [problem(file, span, "unsupported", "Unknown type")] when parts.is_empty()
      target = parts[0]
      if parts.len() > 1 {
        target = nodes.len()
        nodes += [.Union(parts)]
        labels += [[labels[i] for i in parts].join(" | ")]
      }
    }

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
    } else if stmt.kind is .Generic(_) or stmt.kind is .Interface(_) {
      continue
    } else if stmt.kind is .Ambient(_) {
      if name in locals or name in imports { return [problem(file, span, "unsupported", "Duplicate binding")] }
      locals[name] = target
    } else if let .Constant(call) = stmt.kind {
      if name in imports {
        diagnostics += [
          problem(file, span, "TS2440", f"Import declaration conflicts with local declaration of '{name}'."),
        ]
      } else if name in locals {
        diagnostics += [problem(file, span, "TS2451", f"Cannot redeclare block-scoped variable '{name}'.")]
      }

      if stmt.specifier == "" or stmt.specifier in imports {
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

        var inferred = argument
        if stmt.specifier != "" {
          guard let result = relations.infer(relations.Signature([0], 0), [argument]) else {
            return [problem(file, span, "unsupported", "Cannot infer type")]
          }
          inferred = result
        }

        if ! relations.assignable(nodes, inferred, target) {
          guard let explanation = detail(nodes, labels, field_names, inferred, target) else {
            return [problem(file, span, "unsupported", "Unsupported structural diagnostic")]
          }
          diagnostics += [problem(file, call.site, explanation.code, explanation.message)]
        }
      } else if stmt.specifier not in unresolved {
        diagnostics += [problem(file, span, "TS2304", f"Cannot find name '{stmt.specifier}'.")]
      }

      locals[name] = target
    } else if stmt.kind == .Print {
      if print_type == "" {
        diagnostics += [problem(file, span, "TS2304", "Cannot find name 'print'.")]
      } else if let Ok(argument) = locals.get(name) {
        if ! relations.assignable(nodes, argument, ids.get(print_type) ?? -1) {
          diagnostics += [
            problem(
              file,
              span,
              "TS2345",
              f"Argument of type '{labels[argument]}' is not assignable to parameter of type '{print_type}'.",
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
