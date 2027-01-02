##! Check assignments and identity calls, including required properties from tsrs 6afe1493 relater_2::report_unmatched_property.
use src.checker.binder
use src.checker.edits
use src.checker.environment
use src.checker.environment_cache
use src.checker.relations
use src.checker.suggest
use src.core.model

# Names that are syntax rather than declarations: a function body's receiver and arguments object.
const body_runtime_names = ["this", "arguments", "undefined"]
# Standard library utility types that transform an object type: Required, Partial, Readonly, ... keep its keys; Pick and Omit select keys; Exclude and Extract rebuild a union.
const object_utility_types = ["Required", "Partial", "Readonly", "Record", "Pick", "Omit", "NonNullable"]
const value_utility_types = ["Required", "Partial", "Readonly", "NonNullable", "Awaited", "ReturnType", "Parameters", "InstanceType", "ThisParameterType", "OmitThisParameter", "Uppercase", "Lowercase", "Capitalize", "Uncapitalize"]
const pair_utility_types = ["Pick", "Omit", "Exclude", "Extract"]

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

  let ordinary = [i for i in [1, 0, 2] if i in parts] + [i for i in parts if i > 4]
  ordinary + [i for i in [4, 3] if i in parts]
}

pure primitive_union(target: model.SignatureType, ids: Map[Int]) -> List[Int] {
  if let .UnionType(types) = target {
    let refs = collect {
      for t in types {
        if let .NamedType(path, parameters) = t {
          return [] unless path.len() == 1 and parameters.is_empty() and path[0] in ["string", "number", "boolean"]
          yield model.TypeRef(name: path[0], argument: "")
        } else { return [] }
      }
    }
    return union_parts(refs, ids)
  }
  []
}

type LiteralSlot = {node: Int, nodes: List[relations.Node], labels: List[Str]}

pure literal_label(value: Str) -> Str {
  return value unless value.byte_len() >= 2
  let quote = value.byte_slice(0, 1)
  return value unless quote == "'" or quote == "\""
  "\"" + value.byte_slice(1, value.byte_len() - 2) + "\""
}

pure literal_display(literal: model.LiteralType) -> Str {
  if let .StringLiteral(raw) = literal { return literal_label(raw) }
  if let .NumberLiteral(text) = literal { return text }
  if let .BooleanLiteral(flag) = literal { return if flag { "true" } else { "false" } }
  "null"
}

type MemberSlot = {node: Int, nodes: List[relations.Node], labels: List[Str]}

# Anchor an interface member type in the relation arena: known names, literals and unions of them resolve; any other type leaves the member unmodeled.
pure member_slot(target: model.SignatureType, ids: Map[Int], nodes0: List[relations.Node], labels0: List[Str], depth: Int) -> MemberSlot {
  let missing = MemberSlot(node: -1, nodes: nodes0, labels: labels0)
  return missing when depth > 8
  if let .ParenthesizedType(inner) = target { return member_slot(inner, ids, nodes0, labels0, depth + 1) }
  if let .NamedType(path, arguments) = target {
    return missing unless path.len() == 1 and arguments.is_empty()
    if let Ok(id) = ids.get(path[0]) { return MemberSlot(node: id, nodes: nodes0, labels: labels0) }
    return missing
  }
  if let .LiteralTypeNode(literal) = target {
    let slot = literal_slot(nodes0, labels0, literal)
    return MemberSlot(...slot)
  }
  if let .UnionType(parts) = target {
    var nodes = nodes0
    var labels = labels0
    var members = []
    for part in parts {
      let slot = member_slot(part, ids, nodes, labels, depth + 1)
      return missing when slot.node < 0
      nodes = slot.nodes
      labels = slot.labels
      if slot.node not in members { members += [slot.node] }
    }
    return missing when members.is_empty()
    return MemberSlot(node: members[0], nodes:, labels:) when members.len() == 1
    let ordered = ordered_members(members)
    let index = nodes.len()
    nodes += [.Union(ordered)]
    labels += [[labels[part] for part in ordered].join(" | ")]
    return MemberSlot(node: index, nodes:, labels:)
  }
  missing
}

pure literal_slot(nodes0: List[relations.Node], labels0: List[Str], literal: model.LiteralType) -> LiteralSlot {
  return LiteralSlot(node: 4, nodes: nodes0, labels: labels0) when literal == .NullLiteral
  var kind = 0
  if literal is .StringLiteral(_) { kind = 1 }
  if literal is .BooleanLiteral(_) { kind = 2 }
  let label = literal_display(literal)
  for i in range(nodes0.len()) {
    if let .Literal(k, v) = nodes0[i] {
      return LiteralSlot(node: i, nodes: nodes0, labels: labels0) when k == kind and v == label
    }
  }
  var nodes = nodes0
  var labels = labels0
  nodes += [.Literal(kind, label)]
  labels += [label]
  LiteralSlot(node: nodes.len() - 1, nodes:, labels:)
}

pure target_literal(name: Str) -> model.LiteralType? {
  if name.byte_len() >= 2 {
    let first = name.byte_slice(0, 1)
    let last = name.byte_slice(name.byte_len() - 1, 1)
    return .StringLiteral(name) when (first == "'" or first == "\"") and last == first
  }
  return .BooleanLiteral(name == "true") when name in ["true", "false"]
  var digits = name
  if digits.starts_with("-") { digits = digits.byte_slice(1, digits.byte_len() - 1) }
  return null when digits == ""
  for i in range(digits.byte_len()) {
    let b = digits.byte_at(i) ?? -1
    return null unless b >= 48 and b <= 57
  }
  .NumberLiteral(name)
}

type TargetParts = {parts: List[Int], nodes: List[relations.Node], labels: List[Str], ids: Map[Int]}

pure target_parts(targets: List[model.TypeRef], ids0: Map[Int], nodes0: List[relations.Node], labels0: List[Str], known: Set[Str] = set.empty()) -> TargetParts {
  var ids = ids0
  var nodes = nodes0
  var labels = labels0
  var parts = []
  for ref in targets {
    if let Ok(index) = ids.get(type_name(ref)) {
      if index not in parts { parts += [index] }
      continue
    }
    if ref.argument == "" and ref.name in known {
      let index = nodes.len()
      nodes += [.Object({})]
      labels += [ref.name]
      ids[ref.name] = index
      if index not in parts { parts += [index] }
      continue
    }
    return TargetParts(parts: [], nodes:, labels:, ids:) when ref.argument != ""
    guard let literal = target_literal(ref.name) else { return TargetParts(parts: [], nodes:, labels:, ids:) }
    let slot = literal_slot(nodes, labels, literal)
    nodes = slot.nodes
    labels = slot.labels
    if slot.node not in parts { parts += [slot.node] }
  }
  TargetParts(parts: ordered_members(parts), nodes:, labels:, ids:)
}

pure find_literal(nodes: List[relations.Node], kind: Int, label: Str) -> Int? {
  for i in range(nodes.len()) {
    if let .Literal(k, v) = nodes[i] {
      return i when k == kind and v == label
    }
  }
  null
}

pure literal_target(nodes: List[relations.Node], index: Int, kind: Int, depth: Int) -> Bool {
  return false when depth > 8 or index < 0 or index >= nodes.len()
  if let .Literal(k, _) = nodes[index] { return k == kind }
  if let .Union(parts) = nodes[index] {
    for part in parts { return true when literal_target(nodes, part, kind, depth + 1) }
    return false
  }
  if let .Optional(inner) = nodes[index] { return literal_target(nodes, inner, kind, depth + 1) }
  false
}

pure interface_node(target: model.SignatureType, ids: Map[Int]) -> Int? {
  if let .ParenthesizedType(inner) = target { return interface_node(inner, ids) }
  if let .NamedType(path, arguments) = target {
    return null unless path.len() == 1 and arguments.is_empty()
    if let Ok(index) = ids.get(path[0]) { return index }
    return null
  }
  null
}

pure object_properties(nodes: List[relations.Node], index: Int) -> Map[Int] {
  if index >= 0 and index < nodes.len() {
    if let .Object(properties) = nodes[index] { return properties }
  }
  {}
}

pure simple_key(value: Str) -> Str? {
  return null unless value.byte_len() >= 2
  let quote = value.byte_slice(0, 1)
  return null unless quote == "'" or quote == "\""
  return null unless value.byte_slice(value.byte_len() - 1, 1) == quote
  value.byte_slice(1, value.byte_len() - 2)
}

pure indexed_keys(index: model.SignatureType, base: Int, ids: Map[Int], nodes: List[relations.Node], depth: Int) -> List[Int]? {
  return null when depth > 8
  if let .ParenthesizedType(inner) = index { return indexed_keys(inner, base, ids, nodes, depth + 1) }
  let properties = object_properties(nodes, base)
  if let .KeyOf(inner) = index {
    return null unless interface_node(inner, ids) == base
    return null when properties.is_empty()
    var members = []
    for {key: _, value} in properties {
      let read = relations.read_type(nodes, value)
      if read not in members { members += [read] }
    }
    return ordered_members(members)
  }
  if let .UnionType(parts) = index {
    var members = []
    for part in parts {
      guard let keys = indexed_keys(part, base, ids, nodes, depth + 1) else { return null }
      for item in keys { if item not in members { members += [item] } }
    }
    return null when members.is_empty()
    return ordered_members(members)
  }
  if let .LiteralTypeNode(literal) = index {
    if let .StringLiteral(raw) = literal {
      let key = simple_key(raw)
      return null when key == null
      guard let value = properties.get(key) else { return null }
      return [relations.read_type(nodes, value)]
    }
    return null
  }
  if let .NamedType(path, arguments) = index {
    return null unless path.len() == 1 and arguments.is_empty()
    guard let slot = ids.get(path[0]) else { return null }
    return null when slot < 0 or slot >= nodes.len()
    if let .Literal(kind, label) = nodes[slot] {
      return null unless kind == 1
      let key = simple_key(label)
      return null when key == null
      guard let value = properties.get(key) else { return null }
      return [relations.read_type(nodes, value)]
    }
    if let .Union(parts) = nodes[slot] {
      var keys = []
      for part in parts {
        return null when part < 0 or part >= nodes.len()
        if let .Literal(kind, label) = nodes[part] {
          return null unless kind == 1
          let key = simple_key(label)
          return null when key == null
          guard let value = properties.get(key) else { return null }
          let read = relations.read_type(nodes, value)
          if read not in keys { keys += [read] }
        } else { return null }
      }
      return null when keys.is_empty()
      return ordered_members(keys)
    }
    return null
  }
  null
}

type AliasSlot = {node: Int, nodes: List[relations.Node], labels: List[Str]}

pure ordered_members(members: List[Int]) -> List[Int] {
  [@[i for i in [1, 0, 2] if i in members], @[i for i in members if i > 4], @[i for i in [4, 3] if i in members]]
}

pure alias_slot(target: model.SignatureType, ids: Map[Int], nodes0: List[relations.Node], labels0: List[Str], name: Str, depth: Int) -> AliasSlot {
  let missing = AliasSlot(node: -1, nodes: nodes0, labels: labels0)
  return missing when depth > 8
  if let .ParenthesizedType(inner) = target { return alias_slot(inner, ids, nodes0, labels0, name, depth + 1) }
  if let .NamedType(path, arguments) = target {
    return missing unless path.len() == 1 and arguments.is_empty()
    if let Ok(id) = ids.get(path[0]) { return AliasSlot(node: id, nodes: nodes0, labels: labels0) }
    return missing
  }
  if let .LiteralTypeNode(literal) = target {
    let slot = literal_slot(nodes0, labels0, literal)
    return AliasSlot(...slot)
  }
  if let .UnionType(parts) = target {
    var nodes = nodes0
    var labels = labels0
    var members = []
    for part in parts {
      let slot = alias_slot(part, ids, nodes, labels, name, depth + 1)
      return missing when slot.node < 0
      nodes = slot.nodes
      labels = slot.labels
      if slot.node not in members { members += [slot.node] }
    }
    return missing when members.is_empty()
    return AliasSlot(node: members[0], nodes:, labels:) when members.len() == 1
    let index = nodes.len()
    nodes += [.Union(ordered_members(members))]
    labels += [name]
    return AliasSlot(node: index, nodes:, labels:)
  }
  if let .KeyOf(inner) = target {
    guard let base = interface_node(inner, ids) else { return missing }
    let properties = object_properties(nodes0, base)
    return missing when properties.is_empty()
    var nodes = nodes0
    var labels = labels0
    var members = []
    for {key, value: _} in properties {
      let slot = literal_slot(nodes, labels, .StringLiteral("\"" + key + "\""))
      nodes = slot.nodes
      labels = slot.labels
      if slot.node not in members { members += [slot.node] }
    }
    return missing when members.is_empty()
    return AliasSlot(node: members[0], nodes:, labels:) when members.len() == 1
    let at = nodes.len()
    nodes += [.Union(ordered_members(members))]
    labels += ["keyof " + labels0[base]]
    return AliasSlot(node: at, nodes:, labels:)
  }
  if let .IndexedAccess(base, key) = target {
    guard let base_index = interface_node(base, ids) else { return missing }
    guard let keys = indexed_keys(key, base_index, ids, nodes0, 0) else { return missing }
    return missing when keys.is_empty()
    return AliasSlot(node: keys[0], nodes: nodes0, labels: labels0) when keys.len() == 1
    var nodes = nodes0
    var labels = labels0
    let at = nodes.len()
    nodes += [.Union(keys)]
    labels += [name]
    return AliasSlot(node: at, nodes:, labels:)
  }
  missing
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

pure detail(arena: edits.Arena, source: Int, target: Int, ancestors: List[relations.Pair] = []) -> Explanation? {
  let {nodes, labels, field_names, instances, ..} = arena
  let message = mismatch(labels[source], labels[target])
  if let Ok(actual) = instances.get(labels[source]) {
    if let Ok(required) = instances.get(labels[target]) {
      if actual.declaration == required.declaration {
        let cause = mismatch(labels[actual.argument], labels[required.argument])
        return Explanation(code: "TS2322", message: message + "\n  " + cause)
      }
    }
  }
  if let .Union(parts) = nodes[source] {
    let ordered = [i for i in [3, 4] if i in parts] + [i for i in parts if i != 3 and i != 4]
    for part in ordered {
      continue when relations.related(nodes, part, target, ancestors)
      var destination = target
      if let .Union(options) = nodes[target] {
        if options.len() == 2 and nodes[options[1]] == .Undefined and nodes[part] != .NullValue {
          destination = options[0]
        }
      }
      guard let cause = detail(arena, part, destination, ancestors) else { return null }
      return Explanation(code: "TS2322", message: message + "\n  " + cause.message.replace("\n", with: "\n  "))
    }
  }

  var left = source
  var right = target
  var seen = ancestors
  var path = []
  var reason = ""
  while left >= 3 and right >= 3 {
    if let .Object(actual) = nodes[left] {
      if let .Object(required) = nodes[right] {
        let pair = relations.Pair(source: left, target: right)
        return null when pair in seen
        seen += [pair]
        guard let names = field_names.get(labels[right]) else { return null }
        let missing = [name for name in names if name not in actual and ! (nodes[required[name]] is .Optional(_))]
        if ! missing.is_empty() {
          let cause = missing_properties(labels[left], labels[right], missing)
          return cause when path.is_empty()
          reason = cause.message
          break
        }
        var changed = false
        for name in names {
          continue unless name in actual
          let from = relations.read_type(nodes, actual[name])
          let to = relations.read_type(nodes, required[name])
          if relations.related(nodes, from, to, seen) {
            if nodes[actual[name]] is .Optional(_) and ! (nodes[required[name]] is .Optional(_)) {
              reason = f"Property '{name}' is optional in type '{labels[left]}' but required in type '{labels[right]}'."
              return Explanation(code: "TS2322", message: message + "\n  " + reason) when path.is_empty()
              break
            }
            continue
          }
          path += [name]
          left = from
          right = to
          changed = true
          break
        }

        break when reason != ""
        if ! changed {
          for name in names { return null when name in actual }
          let cause = f"Type '{labels[left]}' has no properties in common with type '{labels[right]}'."
          return Explanation(code: "TS2559", message: cause) when path.is_empty()
          reason = cause
          break
        }
        continue
      }
    }

    break
  }

  return Explanation(code: "TS2322", message:) when path.is_empty()
  let access = path.join(".")
  var context = f"Types of property '{access}' are incompatible."
  if path.len() > 1 { context = f"The types of '{access}' are incompatible between these types." }
  if reason == "" {
    reason = mismatch(labels[left], labels[right])
    if nodes[left] is .Union(_) {
      guard let cause = detail(arena, left, right, seen) else { return null }
      reason = cause.message.replace("\n", with: "\n    ")
    }
  }
  Explanation(code: "TS2322", message: message + "\n  " + context + "\n    " + reason)
}

## Check the entry module against linked libraries and ambient declarations. Extra entry diagnostics merge with the checker's own before directives apply.
export pure check(entry: model.Parsed, linked: LinkedModules, ambients: List[model.Parsed], extra: List[model.Diagnostic] = [], global_env: environment.Environment = environment.empty(), declarations: environment_cache.Declarations = environment_cache.empty_declarations()) -> List[model.Diagnostic] {
  evaluate(entry, linked, ambients, null, extra, global_env, declarations).diagnostics
}

## Check the entry module and return the complete outcome, including the unresolved resolutions recorded while checking.
export pure audit(entry: model.Parsed, linked: LinkedModules, ambients: List[model.Parsed], extra: List[model.Diagnostic] = [], global_env: environment.Environment = environment.empty(), declarations: environment_cache.Declarations = environment_cache.empty_declarations(), no_implicit_any = true, declaration_roots: List[model.Parsed] = []) -> Checked {
  evaluate(entry, linked, ambients, null, extra, global_env, declarations, no_implicit_any, declaration_roots)
}

## Assignments served by a previous snapshot count as hits.
export type Checked = {diagnostics: List[model.Diagnostic], snapshot: edits.Snapshot, hits: Int, unresolved: List[model.UnresolvedOp] = []}

pure unsupported(file: model.FileId, span: model.Span, message: Str) -> Checked {
  let diagnostic = model.Diagnostic(category: .Unsupported, code: "unsupported", message:, file:, span:)
  Checked(diagnostics: [diagnostic], snapshot: edits.empty_snapshot(), hits: 0, unresolved: [model.UnresolvedOp(kind: "check", span:, reason: message)])
}

## Supply an empty snapshot or an intact prior result. Refresh diagnostic spans and explanations even on hits.
export pure recheck(entry: model.Parsed, linked: LinkedModules, ambients: List[model.Parsed], previous: edits.Snapshot, extra: List[model.Diagnostic] = [], global_env: environment.Environment = environment.empty(), declarations: environment_cache.Declarations = environment_cache.empty_declarations(), no_implicit_any = true, declaration_roots: List[model.Parsed] = []) -> Checked {
  evaluate(entry, linked, ambients, previous, extra, global_env, declarations, no_implicit_any, declaration_roots)
}

pure build_arena(entry: model.Parsed, prior: edits.Arena?, changed: List[model.Statement]?) -> Result[edits.Arena, Checked] {
  let file = entry.source.id
  var nodes: List[relations.Node] = [.Number, .Text, .Boolean, .Undefined, .NullValue, .Symbol]
  var labels = ["number", "string", "boolean", "undefined", "null", "symbol"]
  var ids: Map[Int] = {number: 0, string: 1, boolean: 2, undefined: 3, null: 4, symbol: 5}
  var field_names: Map[List[Str]] = {}
  var instances: Map[edits.Instantiation] = {}
  var annotations = []
  var interfaces = entry.statements
  if changed != null and prior != null {
    nodes = prior.nodes
    labels = prior.labels
    ids = prior.ids
    field_names = prior.field_names
    instances = prior.instances
    annotations = prior.annotations
    interfaces = changed
  } else {
    for stmt in entry.statements {
      if let .Generic(fields) = stmt.kind {
        for primitive in range(3) {
          let label = f"{stmt.name}<{labels[primitive]}>"
          return Err(unsupported(file, stmt.span, "Duplicate interface")) when label in ids
          let index = nodes.len()
          var properties: Map[Int] = {}
          for member in fields.properties {
            properties[member.name] = if member.target.argument == "" { primitive } else { index }
          }
          instances[label] = edits.Instantiation(stmt.name, primitive)
          nodes += [.Object(properties)]
          labels += [label]
          ids[label] = index
          field_names[label] = [member.name for member in fields.properties]
        }
      } else if stmt.kind is .Interface(_) or stmt.kind is .AmbientInterface(_) or stmt.kind is .TemplateInterface(_) {
        return Err(unsupported(file, stmt.span, "Duplicate type")) when stmt.name in ids
        ids[stmt.name] = nodes.len()
        labels += [stmt.name]
        nodes += [.Object({})]
      } else if let .TypeAlias(alias) = stmt.kind {
        let slot = alias_slot(alias.target, ids, nodes, labels, stmt.name, 0)
        if slot.node >= 0 and stmt.name not in ids {
          nodes = slot.nodes
          labels = slot.labels
          ids[stmt.name] = slot.node
        }
      }
    }
  }

  var optional_types: Map[Int] = {}
  for stmt in interfaces {
    var derived = false
    var ambient_like = true
    let shape: model.InterfaceDeclaration = match stmt.kind {
      model.AmbientInterface(declaration) => {
        derived = ! declaration.bases.is_empty()
        declaration
      }
      model.TemplateInterface(template) => {
        if ! template.bases.is_empty() { ambient_like = false }
        model.InterfaceDeclaration(exported: template.exported, bases: [], members: template.members)
      }
      else => {
        ambient_like = false
        model.InterfaceDeclaration(exported: false, bases: [], members: [])
      }
    }
    if ambient_like {
      var members: Map[Int] = {}
      let names = collect {
        for element in shape.members {
          let inner = if let .ReadonlyMember(inner) = element { inner } else { element }
          let undefined_index = ids["undefined"]
          if let .TypedProperty(name, optional, target) = inner {
            return Err(unsupported(file, stmt.span, "Duplicate member")) when name in members
            let parts = primitive_union(target, ids)
            var index = -1
            if !parts.is_empty() {
              if parts.len() > 1 {
                index = nodes.len()
                nodes += [.Union(parts)]
                labels += [[labels[part] for part in parts].join(" | ")]
              } else { index = parts[0] }
            } else {
              let slot = member_slot(target, ids, nodes, labels, 0)
              nodes = slot.nodes
              labels = slot.labels
              index = slot.node
            }
            continue when index < 0
            if optional {
              var value = index
              if index != undefined_index {
                value = nodes.len()
                nodes += [.Union([index, undefined_index])]
                labels += [labels[index] + " | undefined"]
              }
              members[name] = nodes.len()
              nodes += [.Optional(value)]
              labels += [labels[value]]
            } else {
              members[name] = index
            }
            yield name
            continue
          }
          let member = match inner {
            model.RequiredProperty(field) => field
            model.OptionalProperty(field) => field
            else => { continue }
          }
          return Err(unsupported(file, stmt.span, "Duplicate member")) when member.name in members
          var index = ids.get(type_name(member.target)) ?? -1
          if index < 0 {
            let slot = member_slot(typeref_type(member.target), ids, nodes, labels, 0)
            nodes = slot.nodes
            labels = slot.labels
            index = slot.node
          }
          continue when index < 0
          if inner is .OptionalProperty(_) {
            let key = type_name(member.target)
            if key not in optional_types {
              var value = index
              if index != undefined_index {
                value = nodes.len()
                nodes += [.Union([index, undefined_index])]
                labels += [labels[index] + " | undefined"]
              }
              optional_types[key] = nodes.len()
              nodes += [.Optional(value)]
              labels += [labels[value]]
            }
            members[member.name] = optional_types[key]
          } else {
            members[member.name] = index
          }
          yield member.name
        }
      }
      if derived {
        return Err(unsupported(file, stmt.span, "Unsupported empty or derived interface"))
      }
      field_names[stmt.name] = names
      nodes[ids[stmt.name]] = .Object(members)
    }
    if let .Interface(plain) = stmt.kind {
      var members: Map[Int] = {}
      let names = collect {
        for member in plain.properties {
          let key = type_name(member.target)
          guard let target = ids.get(key) else {
            return Err(unsupported(file, stmt.span, "Unknown property type"))
          }
          return Err(unsupported(file, stmt.span, "Duplicate member")) when member.name in members
          members[member.name] = target
          yield member.name
        }
      }
      field_names[stmt.name] = names
      guard let index = ids.get(stmt.name) else {
        return Err(unsupported(file, stmt.span, "Unknown interface"))
      }
      nodes[index] = .Object(members)
    }
  }

  if changed == null {
    var pending = true
    var pass = 0
    while pending and pass <= entry.statements.len() {
      pending = false
      pass += 1
      for stmt in entry.statements {
        if let .TypeAlias(alias) = stmt.kind {
          continue when stmt.name in ids
          let slot = alias_slot(alias.target, ids, nodes, labels, stmt.name, 0)
          if slot.node >= 0 {
            nodes = slot.nodes
            labels = slot.labels
            ids[stmt.name] = slot.node
            pending = true
          }
        }
      }
    }
    for i in range(entry.statements.len()) {
      let stmt = entry.statements[i]
      continue when stmt.kind is .Generic(_) or stmt.kind is .Interface(_) or stmt.kind is .AmbientInterface(_) or stmt.kind is .TemplateInterface(_)
      var targets: List[model.TypeRef] = []
      if let .Ambient(variable) = stmt.kind {
        targets = variable.targets
      }
      if let .Constant(call) = stmt.kind {
        targets = call.targets
        if call.argument == .EmptyObject and "{}" not in ids {
          ids["{}"] = nodes.len()
          nodes += [.Object({})]
          labels += ["{}"]
          field_names["{}"] = []
        }
        if call.argument == .QuotedArgument {
          let slot = literal_slot(nodes, labels, .StringLiteral(stmt.value))
          nodes = slot.nodes
          labels = slot.labels
        } else if call.argument == .NumericArgument {
          let slot = literal_slot(nodes, labels, .NumberLiteral(stmt.value))
          nodes = slot.nodes
          labels = slot.labels
        }
      }
      var target = -1
      if ! targets.is_empty() {
        let resolved = target_parts(targets, ids, nodes, labels)
        nodes = resolved.nodes
        labels = resolved.labels
        ids = resolved.ids
        let parts = resolved.parts
        if ! parts.is_empty() { target = parts[0] }
        if parts.len() > 1 {
          target = nodes.len()
          nodes += [.Union(parts)]
          labels += [[labels[part] for part in parts].join(" | ")]
        }
      }

      annotations += [edits.Annotation(statement: i, target:)]
    }
  }

  Ok(edits.Arena(entry:, nodes:, labels:, ids:, field_names:, instances:, annotations:))
}

pure output_parameter(kind: model.Kind) -> Str? {
  if let .Declare(signature) = kind {
    return null when signature.exported or ! signature.type_parameters.is_empty()
    return null unless signature.parameters.len() == 1 and signature.result == .NamedType(["void"], [])
    let input = signature.parameters[0]
    return null unless input.kind == .RequiredParameter
    return "number" when input.target == .NamedType(["number"], [])
    return "string" when input.target == .NamedType(["string"], [])
  }
  null
}

type DefaultParameter = {name: Str, optional: Bool, rest: Bool, target: model.SignatureType}

type DefaultSignature = {
  type_parameters: List[model.TypeParameter],
  parameters: List[DefaultParameter],
  result: model.SignatureType?,
}

type LibraryTypes = {interfaces: Map[model.InterfaceTemplate], aliases: Map[model.AliasDeclaration]}

type TypeBinding = {name: Str, target: model.SignatureType}

type InterfaceInstance = {declaration: Str, bindings: List[TypeBinding], template: model.InterfaceTemplate, types: LibraryTypes}

type EntryFunction = {parameters: List[DefaultParameter], result: model.SignatureType?, type_parameters: List[model.TypeParameter] = []}

enum ArgumentVerdict { ArgumentOk, ArgumentUnmodeled, ArgumentMismatch(Str) }

enum ConstraintVerdict { ConstraintOk, ConstraintUnmodeled, ConstraintViolated(List[Str]) }

type EntryCall = {
  handled: Bool,
  diagnostics: List[model.Diagnostic],
  reason: Str,
  instance: InterfaceInstance? = null,
  target: Int = -1,
}

type ResultBinding = {instance: InterfaceInstance? = null, target: Int = -1, reason: Str = ""}

pure signature_parameters(parameters: List[model.Parameter]) -> List[DefaultParameter] {
  collect {
    for parameter in parameters {
      continue when parameter.kind == .ThisParameter
      let optional = parameter.kind == .OptionalParameter or parameter.kind == .RestParameter
      yield DefaultParameter(name: parameter.name, optional:, rest: parameter.kind == .RestParameter, target: parameter.target)
    }
  }
}

pure binding_parameters(parameters: List[model.ParameterBinding]) -> List[DefaultParameter] {
  collect {
    for parameter in parameters {
      continue when parameter.kind == .ThisParameter
      var name = ""
      if let .NamePattern(written_raw) = parameter.target { let written = model.plain_name(written_raw); name = written }
      var target: model.SignatureType = .NamedType(["any"], [])
      if let annotation = parameter.annotation { target = annotation }
      let optional = parameter.kind == .OptionalParameter or parameter.kind == .RestParameter or parameter.fallback != null
      yield DefaultParameter(name:, optional:, rest: parameter.kind == .RestParameter, target:)
    }
  }
}

pure type_text(target: model.SignatureType) -> Str {
  if let .NamedType(path, arguments) = target {
    let name = path.join(".")
    return name when arguments.is_empty()
    return name + "<" + [type_text(argument) for argument in arguments].join(", ") + ">"
  }
  if let .UnionType(parts) = target { return [type_text(part) for part in parts].join(" | ") }
  if let .IntersectionType(parts) = target { return [type_text(part) for part in parts].join(" & ") }
  if let .ParenthesizedType(inner) = target { return "(" + type_text(inner) + ")" }
  if let .ArrayType(inner) = target { return type_text(inner) + "[]" }
  if let .TupleType(elements) = target { return "[" + [type_text(element.target) for element in elements].join(", ") + "]" }
  if let .TypePredicate(name, narrowed) = target { return name + " is " + type_text(narrowed) }
  if let .Assertion(name, asserted) = target {
    if let inner = asserted { return "asserts " + name + " is " + type_text(inner) }
    return "asserts " + name
  }
  if let .LiteralTypeNode(literal) = target {
    if let .StringLiteral(raw) = literal { return raw }
    if let .NumberLiteral(raw) = literal { return raw }
    if let .BooleanLiteral(flag) = literal { return if flag { "true" } else { "false" } }
    return "null"
  }
  if let .KeyOf(inner) = target { return "keyof " + type_text(inner) }
  if let .IndexedAccess(base, index) = target { return type_text(base) + "[" + type_text(index) + "]" }
  if let .FunctionType(_, arguments, result) = target {
    return "(" + [type_text(argument.target) for argument in arguments].join(", ") + ") => " + type_text(result)
  }
  if let .ConstructorType(_, arguments, result, _) = target {
    return "new (" + [type_text(argument.target) for argument in arguments].join(", ") + ") => " + type_text(result)
  }
  if let .MappedType(mapping) = target {
    var text = "{ [K in " + type_text(mapping.keys) + "]"
    if let value = mapping.target { text += ": " + type_text(value) }
    return text + " }"
  }
  if let .ConditionalType(scrutinee, restricted, when_true, when_false) = target {
    return type_text(scrutinee) + " extends " + type_text(restricted) + " ? " + type_text(when_true) + " : " + type_text(when_false)
  }
  if let .InferType(name, _) = target { return "infer " + name }
  if let .ObjectType(members) = target {
    let fields: List[Str] = collect {
      for member in members {
        if let .TypedProperty(name, optional, field) = member {
          var marker = ": "
          if optional { marker = "?: " }
          yield name + marker + type_text(field) + ";"
        } else if let .RequiredProperty(property) = member {
          yield property.name + ": " + property.target.name + ";"
        } else if let .OptionalProperty(property) = member {
          yield property.name + "?: " + property.target.name + ";"
        } else if let .TypedIndex(_, key_type, field) = member {
          yield "[x: " + type_text(key_type) + "]: " + type_text(field) + ";"
        }
      }
    }
    return "{}" when fields.is_empty()
    return "{ " + fields.join(" ") + " }"
  }
  "type"
}

pure argument_text(target: model.SignatureType) -> Str {
  if let .LiteralTypeNode(literal) = target {
    if let .StringLiteral(_) = literal { return "string" }
    if let .NumberLiteral(_) = literal { return "number" }
    if let .BooleanLiteral(_) = literal { return "boolean" }
    return "null"
  }
  if let .UnionType(parts) = target {
    var texts = []
    for part in parts {
      let text = argument_text(part)
      if text not in texts { texts += [text] }
    }
    return texts.join(" | ")
  }
  type_text(target)
}

pure substitute_bindings(target: model.SignatureType, bindings: List[TypeBinding]) -> model.SignatureType {
  if let .NamedType(path, arguments) = target {
    if path.len() == 1 and arguments.is_empty() {
      for binding in bindings {
        return binding.target when binding.name == path[0]
      }
    }
    return .NamedType(path, [substitute_bindings(argument, bindings) for argument in arguments])
  }
  if let .UnionType(parts) = target { return .UnionType([substitute_bindings(part, bindings) for part in parts]) }
  if let .ArrayType(inner) = target { return .ArrayType(substitute_bindings(inner, bindings)) }
  if let .ReadonlyType(inner) = target { return .ReadonlyType(substitute_bindings(inner, bindings)) }
  if let .ParenthesizedType(inner) = target { return .ParenthesizedType(substitute_bindings(inner, bindings)) }
  if let .KeyOf(inner) = target { return .KeyOf(substitute_bindings(inner, bindings)) }
  if let .IndexedAccess(base, index) = target { return .IndexedAccess(substitute_bindings(base, bindings), substitute_bindings(index, bindings)) }
  if let .FunctionType(type_parameters, parameters, result) = target {
    let inner = [binding for binding in bindings if binding.name not in [parameter.name for parameter in type_parameters]]
    let replaced = [model.Parameter(parameter.name, parameter.kind, substitute_bindings(parameter.target, inner)) for parameter in parameters]
    return .FunctionType(type_parameters, replaced, substitute_bindings(result, inner))
  }
  if let .ConstructorType(type_parameters, parameters, result, abstract) = target {
    let inner = [binding for binding in bindings if binding.name not in [parameter.name for parameter in type_parameters]]
    let replaced = [model.Parameter(parameter.name, parameter.kind, substitute_bindings(parameter.target, inner)) for parameter in parameters]
    return .ConstructorType(type_parameters, replaced, substitute_bindings(result, inner), abstract)
  }
  if let .TupleType(elements) = target {
    return .TupleType([model.TupleElement(label: element.label, marker: element.marker, target: substitute_bindings(element.target, bindings)) for element in elements])
  }
  target
}

pure resolve_head(target: model.SignatureType, aliases: Map[model.AliasDeclaration], depth: Int) -> model.SignatureType {
  return target when depth > 8
  if let .ParenthesizedType(inner) = target { return resolve_head(inner, aliases, depth + 1) }
  if let .NamedType(path, arguments) = target {
    return target unless path.len() == 1
    guard let declaration = aliases.get(path[0]) else { return target }
    let bindings: List[TypeBinding] = collect {
      for i in range(arguments.len()) {
        break when i >= declaration.type_parameters.len()
        yield TypeBinding(declaration.type_parameters[i].name, arguments[i])
      }
    }
    return resolve_head(substitute_bindings(declaration.target, bindings), aliases, depth + 1)
  }
  target
}

pure key_kinds(target: model.SignatureType, aliases: Map[model.AliasDeclaration], depth: Int) -> List[Str]? {
  return null when depth > 8
  let head = resolve_head(target, aliases, depth)
  if let .UnionType(parts) = head {
    let lists = collect {
      for part in parts {
        guard let inner = key_kinds(part, aliases, depth + 1) else { return null }
        yield inner
      }
    }
    var kinds = []
    for inner in lists {
      for kind in inner {
        if kind not in kinds { kinds += [kind] }
      }
    }
    return kinds
  }
  if let .NamedType(path, arguments) = head {
    return null unless path.len() == 1 and arguments.is_empty()
    return [path[0]] when path[0] in ["string", "number", "symbol"]
  }
  null
}

pure primitive_kinds(target: model.SignatureType, aliases: Map[model.AliasDeclaration], depth: Int) -> List[Str]? {
  return null when depth > 8
  let head = resolve_head(target, aliases, depth)
  if let .UnionType(parts) = head {
    let lists = collect {
      for part in parts {
        guard let inner = primitive_kinds(part, aliases, depth + 1) else { return null }
        yield inner
      }
    }
    var kinds = []
    for inner in lists {
      for kind in inner {
        if kind not in kinds { kinds += [kind] }
      }
    }
    return kinds
  }
  if let .NamedType(path, arguments) = head {
    return null unless path.len() == 1 and arguments.is_empty()
    return [path[0]] when path[0] in ["string", "number", "boolean", "symbol", "bigint", "undefined", "null", "void", "unknown", "any", "object"]
    return null
  }
  return ["object"] when head is .ObjectType(_) or head is .ArrayType(_) or head is .TupleType(_) or head is .FunctionType(_, _, _)
  null
}

pure literal_primitive(literal: model.LiteralType) -> Str {
  if let .StringLiteral(_) = literal { return "string" }
  if let .NumberLiteral(_) = literal { return "number" }
  if let .BooleanLiteral(_) = literal { return "boolean" }
  "null"
}

pure index_signature_kinds(template: model.InterfaceTemplate) -> List[Str] {
  var kinds = []
  for member in template.members {
    if let .IndexMember(signature) = member {
      if signature.key.name not in kinds { kinds += [signature.key.name] }
    }
    if let .TypedIndex(_, key, _) = member {
      if let .NamedType(path, arguments) = key {
        if path.len() == 1 and arguments.is_empty() and path[0] not in kinds { kinds += [path[0]] }
      }
    }
  }
  kinds
}

pure record_constraint(
  argument: model.SignatureType,
  constraint: model.SignatureType,
  kinds: List[Str],
  argument_types: LibraryTypes,
  constraint_aliases: Map[model.AliasDeclaration],
) -> ConstraintVerdict {
  let head = resolve_head(argument, argument_types.aliases, 0)
  let display = argument_text(head)
  if let .ObjectType(_) = head { return ConstraintOk }
  if let .UnionType(parts) = head {
    for part in parts {
      let one = constraint_check(part, constraint, argument_types, constraint_aliases)
      return ConstraintUnmodeled when one is .ConstraintUnmodeled
      if let .ConstraintViolated(_) = one {
        let part_text = argument_text(resolve_head(part, argument_types.aliases, 0))
        return .ConstraintViolated([f"Type '{part_text}' is not assignable to type '{type_text(constraint)}'."])
      }
    }
    return ConstraintOk
  }
  if let .NamedType(type_path, type_arguments) = head {
    return .ConstraintViolated([]) when type_path.len() == 1 and type_arguments.is_empty() and type_path[0] in ["unknown", "number", "string", "boolean", "symbol", "bigint", "undefined", "null", "void"]
    return .ConstraintViolated([f"Index signature for type '{kinds[0]}' is missing in type '{{}}'."]) when type_path.len() == 1 and type_arguments.is_empty() and type_path[0] == "object"
    if type_path.len() == 1 and type_arguments.is_empty() {
      let name = type_path[0]
      var index_kinds = []
      if let Ok(template) = argument_types.interfaces.get(name) {
        index_kinds = index_signature_kinds(template)
      }
      for kind in kinds {
        if kind not in index_kinds { return .ConstraintViolated([f"Index signature for type '{kind}' is missing in type '{display}'."]) }
      }
      return ConstraintOk
    }
    return .ConstraintViolated([f"Index signature for type '{kinds[0]}' is missing in type '{display}'."])
  }
  return .ConstraintViolated([]) when head is .LiteralTypeNode(_)
  if head is .ArrayType(_) or head is .TupleType(_) or head is .FunctionType(_, _, _) {
    return .ConstraintViolated([f"Index signature for type '{kinds[0]}' is missing in type '{display}'."])
  }
  ConstraintUnmodeled
}

pure constraint_check(
  argument: model.SignatureType,
  constraint: model.SignatureType,
  argument_types: LibraryTypes,
  constraint_aliases: Map[model.AliasDeclaration],
) -> ConstraintVerdict {
  return ConstraintOk when argument == .NamedType(["any"], [])
  let rule = resolve_head(constraint, constraint_aliases, 0)
  if let .NamedType(path, arguments) = rule {
    if path.len() == 1 and path[0] == "Record" and arguments.len() == 2 {
      guard let kinds = key_kinds(arguments[0], constraint_aliases, 0) else { return ConstraintUnmodeled }
      return ConstraintUnmodeled when kinds.is_empty()
      let value_type = arguments[1]
      return ConstraintUnmodeled when value_type != .NamedType(["unknown"], []) and value_type != .NamedType(["any"], [])
      return record_constraint(argument, constraint, kinds, argument_types, constraint_aliases)
    }
  }
  guard let kinds = primitive_kinds(rule, constraint_aliases, 0) else { return ConstraintUnmodeled }
  return ConstraintOk when "any" in kinds
  let head = resolve_head(argument, argument_types.aliases, 0)
  if let .UnionType(parts) = head {
    for part in parts {
      let one = constraint_check(part, constraint, argument_types, constraint_aliases)
      return ConstraintUnmodeled when one is .ConstraintUnmodeled
      if let .ConstraintViolated(notes) = one {
        let part_text = argument_text(resolve_head(part, argument_types.aliases, 0))
        return .ConstraintViolated([f"Type '{part_text}' is not assignable to type '{type_text(constraint)}'.", @notes])
      }
    }
    return ConstraintOk
  }
  if let .LiteralTypeNode(literal) = head {
    return ConstraintOk when literal_primitive(literal) in kinds
    return .ConstraintViolated([])
  }
  if let .NamedType(type_path, type_arguments) = head {
    if type_path.len() == 1 and type_arguments.is_empty() {
      let name = type_path[0]
      return ConstraintOk when name in kinds or name == "unknown"
      return ConstraintUnmodeled when "unknown" in kinds and name != "never"
      return .ConstraintViolated([])
    }
  }
  if head is .ObjectType(_) or head is .ArrayType(_) or head is .FunctionType(_, _, _) {
    return ConstraintOk when "object" in kinds
    return .ConstraintViolated([])
  }
  ConstraintUnmodeled
}

pure type_includes_undefined(target: model.SignatureType) -> Bool {
  return true when target == .NamedType(["undefined"], [])
  if let .UnionType(parts) = target {
    for part in parts { return true when type_includes_undefined(part) }
  }
  false
}

pure expands_alias(target: model.SignatureType, aliases: Map[model.AliasDeclaration]) -> Bool {
  if let .NamedType(path, _) = target {
    if path.len() == 1 {
      if let Ok(declaration) = aliases.get(path[0]) { return ! declaration.type_parameters.is_empty() }
    }
  }
  false
}

pure simple_names(head: model.SignatureType) -> List[Str]? {
  if let .NamedType(path, _) = head {
    return null unless path.len() == 1
    return [path[0]]
  }
  if let .LiteralTypeNode(literal) = head { return [literal_primitive(literal)] }
  if let .UnionType(parts) = head {
    let lists = collect {
      for part in parts {
        guard let inner = simple_names(part) else { return null }
        yield inner
      }
    }
    var names = []
    for inner in lists {
      for name in inner {
        if name not in names { names += [name] }
      }
    }
    return names
  }
  null
}

pure argument_check(
  value: model.ValueExpression,
  target: model.SignatureType,
  optional: Bool,
  library_types: LibraryTypes,
  argument_types: LibraryTypes,
) -> ArgumentVerdict {
  if let .ParenthesizedValue(inner) = value { return argument_check(inner, target, optional, library_types, argument_types) }
  let head = resolve_head(target, library_types.aliases, 0)
  if value is .Scalar(.NullLiteral) {
    return ArgumentOk when head == .NamedType(["any"], []) or head == .NamedType(["unknown"], [])
    return ArgumentOk when head is .LiteralTypeNode(.NullLiteral)
    if let .UnionType(parts) = head {
      for part in parts {
        if part == .NamedType(["null"], []) or part == .NamedType(["any"], []) or part == .NamedType(["unknown"], []) or part is .LiteralTypeNode(.NullLiteral) { return ArgumentOk }
      }
    }
    var text = type_text(target)
    if optional and ! type_includes_undefined(head) { text += " | undefined" }
    return .ArgumentMismatch(f"Argument of type 'null' is not assignable to parameter of type '{text}'.")
  }
  if value == .ReadName("undefined") {
    return ArgumentOk when optional or type_includes_undefined(head)
    return .ArgumentMismatch(f"Argument of type 'undefined' is not assignable to parameter of type '{type_text(target)}'.")
  }
  if let .Construct(callee, arguments) = value {
    var wanted = ""
    if callee == .ReadName("Map") { wanted = "Map" }
    if callee == .ReadName("Set") { wanted = "Set" }
    return ArgumentUnmodeled when wanted == ""
    if let .NamedType(path, _) = head {
      if path.len() == 1 and path[0] == wanted {
        let args = arguments ?? []
        return ArgumentOk when args.is_empty()
      }
    }
    return ArgumentUnmodeled
  }
  let primitive = match value {
    model.Scalar(.StringLiteral(_)) => "string"
    model.Scalar(.NumberLiteral(_)) => "number"
    model.Scalar(.BooleanLiteral(_)) => "boolean"
    else => { return ArgumentUnmodeled }
  }
  return ArgumentOk when head == .NamedType(["any"], []) or head == .NamedType(["unknown"], [])
  return ArgumentUnmodeled when expands_alias(target, library_types.aliases)
  guard let names = simple_names(head) else { return ArgumentUnmodeled }
  let message = f"Argument of type '{primitive}' is not assignable to parameter of type '{type_text(target)}'."
  return .ArgumentMismatch(message) when !(primitive in names or "unknown" in names)
  ArgumentOk
}

pure result_binding(
  result: model.SignatureType?,
  bindings: List[TypeBinding],
  types: LibraryTypes,
  ids: Map[Int],
  depth: Int,
) -> ResultBinding {
  return ResultBinding() when depth > 8
  var raw: model.SignatureType = .NamedType(["any"], [])
  if let value = result { raw = substitute_bindings(value, bindings) }
  if let .ParenthesizedType(inner) = raw { return result_binding(inner, bindings, types, ids, depth + 1) }
  if let .NamedType(path, arguments) = raw {
    return ResultBinding() unless path.len() == 1
    let name = path[0]
    if let Ok(template) = types.interfaces.get(name) {
      return ResultBinding(reason: f"generic type reference '{name}'") when arguments.len() > template.parameters.len()
      let instance_bindings: List[TypeBinding] = collect {
        for i in range(arguments.len()) {
          yield TypeBinding(template.parameters[i].name, arguments[i])
        }
      }
      return ResultBinding(InterfaceInstance(name, instance_bindings, template:, types:))
    }
    if let Ok(index) = ids.get(name) { return ResultBinding(target: index) }
    return ResultBinding()
  }
  ResultBinding()
}

pure entry_call_site(entry: model.Parsed, stmt: model.Statement, callee_span: model.Span) -> model.CallSite? {
  var chosen: model.CallSite? = null
  for site in [@entry.calls, @entry.body_calls] {
    continue unless site.start >= callee_span.end and site.end <= stmt.span.end
    if chosen == null { chosen = site }
  }
  chosen
}

pure entry_default_call(
  file: model.FileId,
  entry: model.Parsed,
  stmt: model.Statement,
  callee: Str,
  arguments: List[model.ValueExpression],
  signature: DefaultSignature,
  types: LibraryTypes,
  argument_types: LibraryTypes,
  ids: Map[Int],
) -> EntryCall {
  let text = entry.source.text
  var callee_span = stmt.span
  if let found = name_token(text, stmt.span, stmt.name, callee, false) { callee_span = found }
  let site = entry_call_site(entry, stmt, callee_span)
  entry_signature_call(file, stmt.span, callee_span, arguments, site, signature, types, argument_types, ids)
}

# Check a call to a callable with a single modeled signature: type arguments, arity, argument types and the result binding.
pure entry_signature_call(
  file: model.FileId,
  span: model.Span,
  callee_span: model.Span,
  arguments: List[model.ValueExpression],
  site: model.CallSite?,
  signature: DefaultSignature,
  types: LibraryTypes,
  argument_types: LibraryTypes,
  ids: Map[Int],
) -> EntryCall {
  var supplied: List[model.CallTypeArgument] = []
  var argument_spans: List[model.Span] = []
  if let found = site {
    supplied = found.type_arguments
    argument_spans = found.arguments
  }
  var diagnostics: List[model.Diagnostic] = []
  let type_count = signature.type_parameters.len()
  if supplied.len() > type_count {
    diagnostics += [problem(file, supplied[0].span, "TS2558", f"Expected {type_count} type arguments, but got {supplied.len()}.")]
    return EntryCall(handled: true, diagnostics:, reason: "")
  }
  var bindings: List[TypeBinding] = [TypeBinding(signature.type_parameters[i].name, supplied[i].target) for i in range(supplied.len())]
  for i in range(supplied.len(), type_count) {
    let parameter = signature.type_parameters[i]
    if let fallback = parameter.fallback {
      bindings += [TypeBinding(parameter.name, substitute_bindings(fallback, bindings))]
    }
  }
  for i in range(supplied.len()) {
    let parameter = signature.type_parameters[i]
    if let constraint = parameter.constraint {
      let written = substitute_bindings(constraint, bindings)
      let verdict = constraint_check(supplied[i].target, written, argument_types, types.aliases)
      return EntryCall(handled: true, diagnostics:, reason: "Unsupported type argument constraint") when verdict is .ConstraintUnmodeled
      if let .ConstraintViolated(notes) = verdict {
        let display = argument_text(resolve_head(supplied[i].target, argument_types.aliases, 0))
        var message = f"Type '{display}' does not satisfy the constraint '{type_text(constraint)}'."
        for note in notes { message += "\n  " + note }
        diagnostics += [problem(file, supplied[i].span, "TS2344", message)]
        return EntryCall(handled: true, diagnostics:, reason: "")
      }
    }
  }
  let parameters = signature.parameters
  var minimum = 0
  var has_rest = false
  for parameter in parameters {
    if parameter.rest { has_rest = true }
    if ! parameter.optional { minimum += 1 }
  }
  var maximum = parameters.len()
  if has_rest { maximum = -1 }
  let got = arguments.len()
  if got < minimum {
    var message = f"Expected {minimum}-{maximum} arguments, but got {got}."
    if has_rest { message = f"Expected at least {minimum} arguments, but got {got}." }
    if !has_rest and minimum == maximum { message = f"Expected {minimum} arguments, but got {got}." }
    diagnostics += [problem(file, callee_span, "TS2554", message)]
    return EntryCall(handled: true, diagnostics:, reason: "")
  }
  if maximum >= 0 and got > maximum {
    var at = callee_span
    if maximum < argument_spans.len() { at = argument_spans[maximum] }
    var message = f"Expected {minimum}-{maximum} arguments, but got {got}."
    if minimum == maximum { message = f"Expected {minimum} arguments, but got {got}." }
    diagnostics += [problem(file, at, "TS2554", message)]
    return EntryCall(handled: true, diagnostics:, reason: "")
  }
  for i in range(got) {
    break when parameters.is_empty()
    var index = i
    if index >= parameters.len() { index = parameters.len() - 1 }
    let parameter = parameters[index]
    let target = substitute_bindings(parameter.target, bindings)
    let verdict = argument_check(arguments[i], target, parameter.optional, types, argument_types)
    return EntryCall(handled: true, diagnostics:, reason: "Unsupported default export argument") when verdict is .ArgumentUnmodeled
    if let .ArgumentMismatch(message) = verdict {
      var at = span
      if i < argument_spans.len() { at = argument_spans[i] }
      diagnostics += [problem(file, at, "TS2345", message)]
    }
  }
  let binding = result_binding(signature.result, bindings, types, ids, 0)
  return EntryCall(handled: true, diagnostics:, reason: binding.reason) when binding.reason != ""
  EntryCall(handled: true, diagnostics:, reason: "", instance: binding.instance, target: binding.target)
}

# A call to a locally declared function with an arrow initializer: the arity and argument types check against the handler's parameters.
pure entry_handler_call(
  file: model.FileId,
  entry: model.Parsed,
  stmt: model.Statement,
  callee: Str,
  arguments: List[model.ValueExpression],
  handler: EntryFunction,
  entry_types: LibraryTypes,
) -> EntryCall {
  let text = entry.source.text
  var callee_span = stmt.span
  if let found = name_token(text, stmt.span, stmt.name, callee, true) { callee_span = found }
  var argument_spans: List[model.Span] = []
  if let site = entry_call_site(entry, stmt, callee_span) { argument_spans = site.arguments }
  var diagnostics: List[model.Diagnostic] = []
  let parameters = handler.parameters
  var minimum = 0
  var has_rest = false
  for parameter in parameters {
    if parameter.rest { has_rest = true }
    if ! parameter.optional { minimum += 1 }
  }
  var maximum = parameters.len()
  if has_rest { maximum = -1 }
  let got = arguments.len()
  if got < minimum {
    var message = f"Expected {minimum}-{maximum} arguments, but got {got}."
    if has_rest { message = f"Expected at least {minimum} arguments, but got {got}." }
    if !has_rest and minimum == maximum { message = f"Expected {minimum} arguments, but got {got}." }
    diagnostics += [problem(file, callee_span, "TS2554", message)]
    return EntryCall(handled: true, diagnostics:, reason: "")
  }
  if maximum >= 0 and got > maximum {
    var span = callee_span
    if maximum < argument_spans.len() { span = argument_spans[maximum] }
    var message = f"Expected {minimum}-{maximum} arguments, but got {got}."
    if minimum == maximum { message = f"Expected {minimum} arguments, but got {got}." }
    diagnostics += [problem(file, span, "TS2554", message)]
    return EntryCall(handled: true, diagnostics:, reason: "")
  }
  let argument_types = LibraryTypes(interfaces: {}, aliases: {})
  for i in range(got) {
    break when parameters.is_empty()
    var index = i
    if index >= parameters.len() { index = parameters.len() - 1 }
    let parameter = parameters[index]
    let verdict = argument_check(arguments[i], parameter.target, parameter.optional, argument_types, entry_types)
    return EntryCall(handled: true, diagnostics:, reason: "Unsupported handler call argument") when verdict is .ArgumentUnmodeled
    if let .ArgumentMismatch(message) = verdict {
      var span = stmt.span
      if i < argument_spans.len() { span = argument_spans[i] }
      diagnostics += [problem(file, span, "TS2345", message)]
    }
  }
  EntryCall(handled: true, diagnostics:, reason: "")
}

type Shapes = Map[model.Shape]

type MethodOutcome = {diagnostics: List[model.Diagnostic], reason: Str}

type CandidateCheck = {
  status: Str,
  index: Int,
  argument_type: model.SignatureType,
  parameter_type: model.SignatureType,
}

pure unquoted_literal(raw: Str) -> Str {
  return raw unless raw.byte_len() >= 2
  let first = raw.byte_slice(0, 1)
  return raw unless first == "'" or first == "\""
  let last = raw.byte_slice(raw.byte_len() - 1, 1)
  return raw unless last == first
  raw.byte_slice(1, raw.byte_len() - 2)
}

pure literal_value(literal: model.LiteralType) -> Str {
  if let .StringLiteral(raw) = literal { return "s:" + unquoted_literal(raw) }
  if let .NumberLiteral(raw) = literal { return "n:" + raw }
  if let .BooleanLiteral(flag) = literal { return if flag { "b:true" } else { "b:false" } }
  "null"
}

pure literal_kind(literal: model.LiteralType) -> Str {
  if let .StringLiteral(_) = literal { return "string" }
  if let .NumberLiteral(_) = literal { return "number" }
  if let .BooleanLiteral(_) = literal { return "boolean" }
  "null"
}

pure primitive_name(name: Str) -> Bool {
  name in ["string", "number", "boolean", "symbol", "bigint", "undefined", "null", "void", "unknown", "any", "never"]
}

pure type_display(target: model.SignatureType, drop_undefined: Bool, depth: Int) -> Str {
  return "type" when depth > 8
  if let .NamedType(path, arguments) = target {
    let name = path.join(".")
    return name when arguments.is_empty()
    return name + "<" + [type_display(argument, false, depth + 1) for argument in arguments].join(", ") + ">"
  }
  if let .LiteralTypeNode(literal) = target {
    if let .StringLiteral(raw) = literal { return "\"" + unquoted_literal(raw) + "\"" }
    if let .NumberLiteral(raw) = literal { return raw }
    if let .BooleanLiteral(flag) = literal { return if flag { "true" } else { "false" } }
    return "null"
  }
  if let .UnionType(parts) = target {
    let kept = collect {
      for part in parts {
        continue when drop_undefined and part == .NamedType(["undefined"], [])
        let shown = type_display(part, false, depth + 1)
        yield "(" + shown + ")" when part is .FunctionType(_, _, _) or part is .ConstructorType(_, _, _, _) or callable_object(part)
        yield shown
      }
    }
    return kept.join(" | ")
  }
  if let .FunctionType(_, parameters, result) = target {
    return "(" + parameter_list_display(parameters, depth + 1) + ") => " + type_display(result, false, depth + 1)
  }
  if let .ConstructorType(_, parameters, result, _) = target {
    return "new (" + parameter_list_display(parameters, depth + 1) + ") => " + type_display(result, false, depth + 1)
  }
  if let .ObjectType(members) = target {
    var signature = ""
    for member in members {
      if let .CallSignature(signature_member) = member {
        signature = "(" + parameter_list_display(signature_member.parameters, depth + 1) + ") => " + type_display(signature_member.result, false, depth + 1)
      } else if let .ConstructSignature(signature_member) = member {
        signature = "new (" + parameter_list_display(signature_member.parameters, depth + 1) + ") => " + type_display(signature_member.result, false, depth + 1)
      }
    }
    return signature when signature != ""
    let fields = collect {
      for member in members {
        if let .TypedProperty(name, optional, field) = member {
          var marker = ": "
          if optional { marker = "?: " }
          yield name + marker + type_display(field, false, depth + 1) + ";"
        } else if let .RequiredProperty(property) = member {
          yield property.name + ": " + type_display(typeref_type(property.target), false, depth + 1) + ";"
        } else if let .OptionalProperty(property) = member {
          yield property.name + "?: " + type_display(typeref_type(property.target), false, depth + 1) + ";"
        } else if let .TypedIndex(_, key_type, field) = member {
          yield "[x: " + type_display(key_type, false, depth + 1) + "]: " + type_display(field, false, depth + 1) + ";"
        }
      }
    }
    return "{}" when fields.is_empty()
    return "{ " + fields.join(" ") + " }"
  }
  if let .ReadonlyType(inner) = target { return "readonly " + type_display(inner, false, depth + 1) }
  if let .ArrayType(inner) = target {
    let shown = type_display(inner, false, depth + 1)
    return "(" + shown + ")[]" when inner is .UnionType(_) or inner is .IntersectionType(_) or inner is .FunctionType(_, _, _) or inner is .ConstructorType(_, _, _, _)
    return shown + "[]"
  }
  if let .TupleType(elements) = target {
    let items = collect {
      for element in elements {
        var prefix = ""
        if let label = element.label { prefix = label + ": " }
        if element.marker == .RestElement { prefix = "..." + prefix }
        if element.marker == .OptionalElement { prefix += "?" }
        yield prefix + type_display(element.target, false, depth + 1)
      }
    }
    return "[" + items.join(", ") + "]"
  }
  if let .ConstructorType(_, parameters, result, _) = target {
    let inputs = [parameter.name + ": " + type_display(parameter.target, false, depth + 1) for parameter in parameters]
    return "new (" + inputs.join(", ") + ") => " + type_display(result, false, depth + 1)
  }
  "type"
}

pure callable_object(target: model.SignatureType) -> Bool {
  if let .ObjectType(members) = target {
    for member in members {
      return true when member is .CallSignature(_) or member is .ConstructSignature(_)
    }
  }
  false
}

pure parameter_list_display(parameters: List[model.Parameter], depth: Int) -> Str {
  let inputs = collect {
    for parameter in parameters {
      continue when parameter.kind == .ThisParameter
      var prefix = ""
      var marker = ": "
      if parameter.kind == .RestParameter { prefix = "..."; marker = ": " }
      if parameter.kind == .OptionalParameter { marker = "?: " }
      yield prefix + parameter.name + marker + type_display(parameter.target, false, depth + 1)
    }
  }
  inputs.join(", ")
}

pure flatten_union(parts: List[model.SignatureType]) -> List[model.SignatureType] {
  collect {
    for part in parts {
      if let .UnionType(inner) = part {
        for item in inner { yield item }
      } else {
        yield part
      }
    }
  }
}

pure make_union(parts: List[model.SignatureType]) -> model.SignatureType {
  let never: model.SignatureType = .NamedType(["never"], [])
  var items: List[model.SignatureType] = []
  for part in flatten_union(parts) {
    continue when part == never
    # any absorbs a union, as tsc simplifies it.
    return part when part == .NamedType(["any"], [])
    if part not in items { items += [part] }
  }
  let true_literal: model.SignatureType = .LiteralTypeNode(.BooleanLiteral(true))
  let false_literal: model.SignatureType = .LiteralTypeNode(.BooleanLiteral(false))
  if true_literal in items and false_literal in items {
    let kept = [item for item in items if item != true_literal and item != false_literal]
    let boolean: model.SignatureType = .NamedType(["boolean"], [])
    items = if boolean in kept { kept } else { [@kept, boolean] }
  }
  return never when items.is_empty()
  return items[0] when items.len() == 1
  let union: model.SignatureType = .UnionType(items)
  union
}

pure shape_of(shapes: Shapes, name: Str) -> model.Shape? {
  if let Ok(shape) = shapes.get(name) { return shape }
  null
}

pure number_property_name(name: Str) -> Bool {
  return false when name == ""
  guard let number = name.parse_int() else { return false }
  f"{number}" == name
}

pure object_key_types(value: model.SignatureType, shapes: Shapes) -> List[model.SignatureType]? {
  if let .ObjectType(members) = value {
    let keys: List[model.SignatureType] = collect {
      for member in members {
        if let .TypedProperty(name, _, _) = member {
          if number_property_name(name) {
            yield .LiteralTypeNode(.NumberLiteral(name))
          } else {
            yield .LiteralTypeNode(.StringLiteral("\"" + name + "\""))
          }
        } else if let .RequiredProperty(property) = member {
          yield .LiteralTypeNode(.StringLiteral("\"" + property.name + "\""))
        } else if let .OptionalProperty(property) = member {
          yield .LiteralTypeNode(.StringLiteral("\"" + property.name + "\""))
        } else if let .TypedIndex(_, key, _) = member {
          if let .NamedType(path, arguments) = key {
            guard path.len() == 1 and arguments.is_empty() else { return null }
            if path[0] == "string" {
              for kind in ["string", "number"] { yield .NamedType([kind], []) }
            } else if path[0] == "number" or path[0] == "symbol" {
              yield .NamedType([path[0]], [])
            } else {
              return null
            }
          } else {
            return null
          }
        } else {
          return null
        }
      }
    }
    return keys
  }
  if let .NamedType(path, arguments) = value {
    if path.len() == 1 and arguments.is_empty() {
      guard let shape = shape_of(shapes, path[0]) else { return null }
      let literals: List[model.SignatureType] = [.LiteralTypeNode(.StringLiteral("\"" + property.name + "\"")) for property in shape.properties]
      return literals
    }
  }
  null
}

pure indexed_lookup(base: model.SignatureType, key: Str, shapes: Shapes) -> model.SignatureType? {
  if let .ObjectType(members) = base {
    for member in members {
      if let .TypedProperty(name, optional, field) = member {
        if name == key {
          return make_union([field, .NamedType(["undefined"], [])]) when optional
          return field
        }
      } else if let .RequiredProperty(property) = member {
        return typeref_type(property.target) when property.name == key
      } else if let .OptionalProperty(property) = member {
        if property.name == key { return make_union([typeref_type(property.target), .NamedType(["undefined"], [])]) }
      } else if member is .TypedIndex(_, _, _) {
        continue
      } else { return null }
    }
    return null
  }
  if let .NamedType(path, arguments) = base {
    if path.len() == 1 and arguments.is_empty() {
      guard let shape = shape_of(shapes, path[0]) else { return null }
      for property in shape.properties {
        return typeref_type(property.target) when property.name == key
      }
      return null
    }
  }
  null
}

pure indexed_type(base: model.SignatureType, index: model.SignatureType, shapes: Shapes) -> model.SignatureType? {
  return .NamedType(["any"], []) when base == .NamedType(["any"], [])
  return .NamedType(["never"], []) when index == .NamedType(["never"], [])
  if let .ArrayType(item) = base {
    return item when index == .NamedType(["number"], [])
    if let .LiteralTypeNode(.NumberLiteral(raw)) = index {
      return item when raw.parse_int() is Ok(_)
    }
  }
  if let .TupleType(elements) = base {
    if let .LiteralTypeNode(.NumberLiteral(raw)) = index {
      if let Ok(position) = raw.parse_int() {
        return elements[position].target when position >= 0 and position < elements.len()
        return .NamedType(["undefined"], [])
      }
    }
    if index == .NamedType(["number"], []) {
      let parts: List[model.SignatureType] = collect {
        for element in elements {
          if element.marker == .RestElement {
            if let .ArrayType(inner) = element.target { yield inner }
          } else { yield element.target }
        }
      }
      return make_union(parts)
    }
  }
  if index is .LiteralTypeNode(.StringLiteral(_)) {
    if let .LiteralTypeNode(.StringLiteral(raw)) = index {
      if let found = indexed_lookup(base, unquoted_literal(raw), shapes) { return found }
      return index_signature_value(base, index)
    }
  }
  if let .LiteralTypeNode(.NumberLiteral(raw)) = index {
    if let found = indexed_lookup(base, raw, shapes) { return found }
  }
  if let .UnionType(parts) = index {
    let collected = collect {
      for part in parts {
        guard let value = indexed_type(base, part, shapes) else { return null }
        yield value
      }
    }
    return make_union(collected)
  }
  if let found = index_signature_value(base, index) { return found }
  null
}

pure index_signature_value(base: model.SignatureType, index: model.SignatureType) -> model.SignatureType? {
  if let .ObjectType(members) = base {
    for member in members {
      if let .TypedIndex(_, key, field) = member {
        if let .NamedType(path, arguments) = key {
          if path.len() == 1 and arguments.is_empty() {
            let kind = path[0]
            if kind == "string" {
              if index is .LiteralTypeNode(.StringLiteral(_)) or index is .LiteralTypeNode(.NumberLiteral(_)) or index == .NamedType(["string"], []) or index == .NamedType(["number"], []) {
                return field
              }
            } else if kind == "number" {
              if index is .LiteralTypeNode(.NumberLiteral(_)) or index == .NamedType(["number"], []) { return field }
            } else if kind == "symbol" {
              return field when index == .NamedType(["symbol"], [])
            }
          }
        }
      }
    }
  }
  null
}

pure primitive_key_kinds(value: model.SignatureType) -> List[Str]? {
  if let .NamedType(path, arguments) = value {
    if path.len() == 1 and arguments.is_empty() and path[0] in ["string", "number", "symbol"] { return [path[0]] }
    return null
  }
  if let .UnionType(parts) = value {
    var kinds = []
    for part in parts {
      guard let inner = primitive_key_kinds(part) else { return null }
      for kind in inner {
        if kind not in kinds { kinds += [kind] }
      }
    }
    return kinds when !kinds.is_empty()
  }
  null
}

pure key_literals(value: model.SignatureType) -> List[model.LiteralType]? {
  return [] when value == .NamedType(["never"], [])
  if let .LiteralTypeNode(literal) = value {
    return [literal] when literal is .StringLiteral(_) or literal is .NumberLiteral(_)
    return null
  }
  if let .UnionType(parts) = value {
    return collect {
      for part in parts {
        guard let inner = key_literals(part) else { return null }
        for item in inner { yield item }
      }
    }
  }
  null
}

pure normalize_members(members: List[model.InterfaceMember]) -> List[model.InterfaceMember]? {
  let normalized: List[model.InterfaceMember] = collect {
    for member in members {
      if let .TypedProperty(name, optional, field) = member {
        yield .TypedProperty(name, optional, field)
      } else if let .RequiredProperty(property) = member {
        yield .TypedProperty(property.name, false, typeref_type(property.target))
      } else if let .OptionalProperty(property) = member {
        yield .TypedProperty(property.name, true, typeref_type(property.target))
      } else if let .MethodSignature(name, signature) = member {
        yield .TypedProperty(name, false, .FunctionType(signature.type_parameters, signature.parameters, signature.result))
      } else if let .OptionalMethod(name, signature) = member {
        yield .TypedProperty(name, true, .FunctionType(signature.type_parameters, signature.parameters, signature.result))
      } else if let .LiteralProperty(name, optional, literal) = member {
        yield .TypedProperty(name, optional, .LiteralTypeNode(literal))
      } else if let .ReadonlyMember(inner) = member {
        guard let unwrapped = normalize_members([inner]) else { return null }
        for item in unwrapped { yield item }
      } else if let .TypedIndex(name, key, field) = member {
        yield .TypedIndex(name, key, field)
      } else if let .IndexMember(_) = member {
        continue
      } else if member is .ComputedProperty(_, _, _) {
        continue
      } else if member is .ComputedMethod(_, _, _) {
        continue
      } else if let .Accessor(field, getter, signature) = member {
        yield .TypedProperty(field, false, signature.result) when getter
      } else {
        return null
      }
    }
  }
  normalized
}

pure strip_undefined(value: model.SignatureType) -> model.SignatureType {
  if let .UnionType(parts) = value {
    let kept: List[model.SignatureType] = [part for part in parts if part != .NamedType(["undefined"], [])]
    return make_union(kept) when !kept.is_empty()
  }
  value
}

pure non_nullable(value: model.SignatureType) -> model.SignatureType {
  let parts: List[model.SignatureType] = if let .UnionType(inner) = value { inner } else { [value] }
  let kept = [part for part in parts if part != .NamedType(["undefined"], []) and part != .NamedType(["null"], [])]
  return value when kept.is_empty()
  make_union(kept)
}

pure adjust_members(members: List[model.InterfaceMember], partial: Bool) -> model.SignatureType? {
  guard let normalized = normalize_members(members) else { return null }
  let adjusted: List[model.InterfaceMember] = collect {
    for member in normalized {
      if let .TypedProperty(name, _, field) = member {
        var value = strip_undefined(field)
        if partial { value = make_union([field, .NamedType(["undefined"], [])]) }
        yield .TypedProperty(name, partial, value)
      } else if let .TypedIndex(name, key, field) = member {
        var value = strip_undefined(field)
        if partial { value = make_union([field, .NamedType(["undefined"], [])]) }
        yield .TypedIndex(name, key, value)
      }
    }
  }
  let object: model.SignatureType = .ObjectType(adjusted)
  object
}

pure interface_object_of(template: model.InterfaceTemplate, arguments: List[model.SignatureType], types: LibraryTypes, depth: Int) -> model.SignatureType? {
  return null when depth > 8
  var bindings: List[TypeBinding] = collect {
    for i in range(template.parameters.len()) {
      continue when i >= arguments.len()
      yield TypeBinding(template.parameters[i].name, arguments[i])
    }
  }
  for i in range(bindings.len(), template.parameters.len()) {
    if let fallback = template.parameters[i].fallback {
      bindings += [TypeBinding(template.parameters[i].name, substitute_bindings(fallback, bindings))]
    } else {
      bindings += [TypeBinding(template.parameters[i].name, .NamedType(["unknown"], []))]
    }
  }
  let inherited: List[model.InterfaceMember] = collect {
    for base in template.bases {
      if let .NamedType(path, base_arguments) = base {
        guard path.len() == 1 else { return null }
        guard let parent = types.interfaces.get(path[0]) else { return null }
        let substituted = [substitute_bindings(argument, bindings) for argument in base_arguments]
        guard let extended = interface_object_of(parent, substituted, types, depth + 1) else { return null }
        if let .ObjectType(extended_members) = extended {
          for member in extended_members { yield member }
        }
      } else {
        return null
      }
    }
  }
  guard let normalized = normalize_members(template.members) else { return null }
  let own: List[model.InterfaceMember] = collect {
    for member in normalized {
      if let .TypedProperty(name, optional, field) = member {
        yield .TypedProperty(name, optional, substitute_bindings(field, bindings))
      } else if let .TypedIndex(name, key, field) = member {
        yield .TypedIndex(name, substitute_bindings(key, bindings), substitute_bindings(field, bindings))
      }
    }
  }
  (.ObjectType([@own, @inherited]))
}

pure interface_object_value(value: model.SignatureType, types: LibraryTypes, depth: Int) -> model.SignatureType? {
  return null when depth > 8
  if let .ParenthesizedType(inner) = value { return interface_object_value(inner, types, depth + 1) }
  if let .NamedType(path, arguments) = value {
    return value unless path.len() == 1
    if let Ok(template) = types.interfaces.get(path[0]) {
      return interface_object_of(template, arguments, types, depth + 1)
    }
    return value
  }
  value
}

# Interface templates expanded to object members through unions, arrays and object member fields.
pure deep_interface_object(value: model.SignatureType, types: LibraryTypes, depth: Int) -> model.SignatureType {
  return value when depth > 6
  if let .UnionType(parts) = value {
    return make_union([deep_interface_object(part, types, depth + 1) for part in parts])
  }
  if let .ArrayType(item) = value { return .ArrayType(deep_interface_object(item, types, depth + 1)) }
  if let .ReadonlyType(item) = value { return .ReadonlyType(deep_interface_object(item, types, depth + 1)) }
  if let .ParenthesizedType(inner) = value { return deep_interface_object(inner, types, depth + 1) }
  if let expanded = interface_object_value(value, types, depth + 1) {
    if let .ObjectType(members) = expanded {
      let mapped: List[model.InterfaceMember] = collect {
        for member in members {
          if let .TypedProperty(name, optional, field) = member {
            yield .TypedProperty(name, optional, deep_interface_object(field, types, depth + 1))
          } else if let .TypedIndex(name, key, field) = member {
            yield .TypedIndex(name, deep_interface_object(key, types, depth + 1), deep_interface_object(field, types, depth + 1))
          } else {
            yield member
          }
        }
      }
      return .ObjectType(mapped)
    }
  }
  value
}

pure eval_signature(signature: model.Signature, bindings: List[TypeBinding], types: LibraryTypes, shapes: Shapes, depth: Int) -> model.Signature? {
  let parameters: List[model.Parameter] = collect {
    for parameter in signature.parameters {
      guard let value = eval_type(parameter.target, bindings, types, shapes, depth + 1) else { return null }
      yield model.Parameter(parameter.name, parameter.kind, value)
    }
  }
  guard let result = eval_type(signature.result, bindings, types, shapes, depth + 1) else { return null }
  model.Signature(exported: signature.exported, type_parameters: signature.type_parameters, parameters:, result:, default_export: signature.default_export)
}

pure any_infer(found0: List[TypeBinding], target: model.SignatureType, value: model.SignatureType) -> List[TypeBinding] {
  if let .InferType(name, _) = target {
    for binding in found0 {
      return found0 when binding.name == name
    }
    return [TypeBinding(name, value), @found0]
  }
  if let .ParenthesizedType(inner) = target { return any_infer(found0, inner, value) }
  if let .ArrayType(inner) = target { return any_infer(found0, inner, value) }
  if let .TupleType(elements) = target {
    var found = found0
    for element in elements { found = any_infer(found, element.target, .NamedType(["unknown"], [])) }
    return found
  }
  if let .FunctionType(_, parameters, result) = target {
    var found = found0
    for parameter in parameters {
      var item: model.SignatureType = .NamedType(["unknown"], [])
      if parameter.kind == .RestParameter { item = .ArrayType(.NamedType(["unknown"], [])) }
      found = any_infer(found, parameter.target, item)
    }
    return any_infer(found, result, .NamedType(["unknown"], []))
  }
  if let .ConstructorType(_, parameters, result, _) = target {
    var found = found0
    for parameter in parameters {
      var item: model.SignatureType = .NamedType(["unknown"], [])
      if parameter.kind == .RestParameter { item = .ArrayType(.NamedType(["unknown"], [])) }
      found = any_infer(found, parameter.target, item)
    }
    return any_infer(found, result, .NamedType(["unknown"], []))
  }
  if let .UnionType(parts) = target {
    var found = found0
    for part in parts { found = any_infer(found, part, value) }
    return found
  }
  found0
}

# A declared method signature with its type-parameter defaults substituted from the receiver's bindings.
pure substitute_signature_defaults(signature: model.Signature, bindings: List[TypeBinding]) -> model.Signature {
  var inner = bindings
  for parameter in signature.type_parameters {
    if let fallback = parameter.fallback {
      inner += [TypeBinding(parameter.name, substitute_bindings(fallback, inner))]
    } else {
      inner += [TypeBinding(parameter.name, .NamedType(["any"], []))]
    }
  }
  let parameters = [model.Parameter(item.name, item.kind, substitute_bindings(item.target, inner)) for item in signature.parameters]
  model.Signature(exported: signature.exported, type_parameters: [], parameters:, result: substitute_bindings(signature.result, inner))
}

pure match_infer(pattern: model.SignatureType, value: model.SignatureType, found: List[TypeBinding], types: LibraryTypes, shapes: Shapes, depth: Int) -> List[TypeBinding]? {
  return null when depth > 32
  if let .ParenthesizedType(inner) = pattern { return match_infer(inner, value, found, types, shapes, depth + 1) }
  if value == .NamedType(["any"], []) { return any_infer(found, pattern, .NamedType(["unknown"], [])) }
  if pattern == .NamedType(["any"], []) or pattern == .NamedType(["unknown"], []) { return found }
  if let .IntersectionType(parts) = pattern {
    var updated = found
    for part in parts {
      guard let next = match_infer(part, value, updated, types, shapes, depth + 1) else { return null }
      updated = next
    }
    return updated
  }
  if pattern == .NamedType(["object"], []) {
    if let .NamedType(path, _) = value {
      if path.len() == 1 and path[0] in ["string", "number", "boolean", "symbol", "bigint", "undefined", "null", "void"] { return null }
    }
    if let .LiteralTypeNode(_) = value { return null }
    if let .UnionType(_) = value { return null }
    return found
  }
  # An object type pattern matches a declared interface instance through the interface's members instantiated with its type arguments, including generic method type-parameter defaults.
  if let .ObjectType(members) = pattern {
    var updated = found
    var template_members: List[model.InterfaceMember]? = null
    if let .NamedType(path, arguments) = value {
      if path.len() == 1 {
        if let Ok(template) = types.interfaces.get(path[0]) {
          var instance_bindings: List[TypeBinding] = []
          for i in range(template.parameters.len()) {
            if i < arguments.len() {
              instance_bindings += [TypeBinding(template.parameters[i].name, arguments[i])]
            } else if let fallback = template.parameters[i].fallback {
              instance_bindings += [TypeBinding(template.parameters[i].name, substitute_bindings(fallback, instance_bindings))]
            } else {
              instance_bindings += [TypeBinding(template.parameters[i].name, .NamedType(["unknown"], []))]
            }
          }
          let resolved: List[model.InterfaceMember] = collect {
            for item in template.members {
              let plain = plain_member(item)
              if let .TypedProperty(name, optional, field) = plain {
                yield .TypedProperty(name, optional, substitute_bindings(field, instance_bindings))
              } else if let .MethodSignature(name, signature) = plain {
                let inner = substitute_signature_defaults(signature, instance_bindings)
                yield .MethodSignature(name, inner)
              } else if let .OptionalMethod(name, signature) = plain {
                let inner = substitute_signature_defaults(signature, instance_bindings)
                yield .OptionalMethod(name, inner)
              } else if let .CallSignature(signature) = plain {
                yield .CallSignature(substitute_signature_defaults(signature, instance_bindings))
              } else if let .ConstructSignature(signature) = plain {
                yield .ConstructSignature(substitute_signature_defaults(signature, instance_bindings))
              }
            }
          }
          template_members = resolved
          updated = [@found, @instance_bindings]
        }
      }
    }
    guard let available = template_members else { return null }
    for member in members {
      var wanted_name = ""
      var wanted_signature: model.Signature? = null
      var wanted_type: model.SignatureType? = null
      if let .MethodSignature(name, signature) = member {
        wanted_name = name
        wanted_signature = signature
      } else if let .OptionalMethod(name, signature) = member {
        wanted_name = name
        wanted_signature = signature
      } else if let .TypedProperty(name, _, target) = member {
        wanted_name = name
        wanted_type = target
      } else if let .RequiredProperty(property) = member {
        wanted_name = property.name
        wanted_type = typeref_type(property.target)
      } else if let .OptionalProperty(property) = member {
        wanted_name = property.name
        wanted_type = typeref_type(property.target)
      } else {
        return null
      }
      var matched = false
      for item in available {
        if let .MethodSignature(name, signature) = item {
          if let pattern_sig = wanted_signature {
            if name == wanted_name {
              guard let next = match_parameters(pattern_sig.parameters, signature.parameters, updated, types, shapes, depth + 1) else { return null }
              guard let final = match_infer(pattern_sig.result, signature.result, next, types, shapes, depth + 1) else { return null }
              updated = final
              matched = true
            }
          }
        } else if let .OptionalMethod(name, signature) = item {
          if let pattern_sig = wanted_signature {
            if name == wanted_name {
              guard let next = match_parameters(pattern_sig.parameters, signature.parameters, updated, types, shapes, depth + 1) else { return null }
              guard let final = match_infer(pattern_sig.result, signature.result, next, types, shapes, depth + 1) else { return null }
              updated = final
              matched = true
            }
          }
        } else if let .TypedProperty(name, _, target) = item {
          if let pattern_type = wanted_type {
            if name == wanted_name {
              guard let final = match_infer(pattern_type, target, updated, types, shapes, depth + 1) else { return null }
              updated = final
              matched = true
            }
          }
        }
      }
      return null unless matched
    }
    return updated
  }
  if let .InferType(name, bound) = pattern {
    for binding in found {
      if binding.name == name {
        guard let ok = is_assignable(value, binding.target, shapes, depth + 1) else { return null }
        return found when ok
        return null
      }
    }
    if let limit = bound {
      guard let expected = eval_type(limit, found, types, shapes, depth + 1) else { return null }
      guard let ok = is_assignable(value, expected, shapes, depth + 1) else { return null }
      return null when !ok
    }
    return [TypeBinding(name, value), @found]
  }
  if let .FunctionType(_, parameters, result) = pattern {
    if let .FunctionType(_, value_parameters, value_result) = value {
      guard let updated = match_parameters(parameters, value_parameters, found, types, shapes, depth + 1) else { return null }
      return match_infer(result, value_result, updated, types, shapes, depth + 1)
    }
    return null
  }
  if let .ConstructorType(_, parameters, result, _) = pattern {
    if let .ConstructorType(_, value_parameters, value_result, _) = value {
      guard let updated = match_parameters(parameters, value_parameters, found, types, shapes, depth + 1) else { return null }
      return match_infer(result, value_result, updated, types, shapes, depth + 1)
    }
    return null
  }
  if let .TupleType(elements) = pattern {
    if let .TupleType(value_elements) = value {
      return null when elements.len() != value_elements.len()
      var updated = found
      for i in range(elements.len()) {
        guard let next = match_infer(elements[i].target, value_elements[i].target, updated, types, shapes, depth + 1) else { return null }
        updated = next
      }
      return updated
    }
    return null
  }
  if let .ArrayType(inner) = pattern {
    if let .ArrayType(value_inner) = value { return match_infer(inner, value_inner, found, types, shapes, depth + 1) }
    return null
  }
  if let .NamedType(path, arguments) = pattern {
    if path.len() == 1 and arguments.is_empty() {
      for binding in found {
        if binding.name == path[0] {
          guard let ok = is_assignable(value, binding.target, shapes, depth + 1) else { return null }
          return found when ok
          return null
        }
      }
    }
    if path.len() == 1 and !arguments.is_empty() {
      if let .NamedType(value_path, value_arguments) = value {
        if value_path.len() == 1 and value_arguments.len() == arguments.len() {
          var updated = found
          for i in range(arguments.len()) {
            guard let next = match_infer(arguments[i], value_arguments[i], updated, types, shapes, depth + 1) else { return null }
            updated = next
          }
          return updated
        }
      }
      return null
    }
    return null
  }
  null
}

pure match_parameters(parameters: List[model.Parameter], value_parameters: List[model.Parameter], found: List[TypeBinding], types: LibraryTypes, shapes: Shapes, depth: Int) -> List[TypeBinding]? {
  if parameters.len() == 1 and parameters[0].kind == .RestParameter {
    return match_infer(parameters[0].target, parameter_tuple(value_parameters), found, types, shapes, depth + 1)
  }
  var fixed = parameters.len()
  var trailing_rest = false
  if !parameters.is_empty() and parameters[-1].kind == .RestParameter { trailing_rest = true; fixed = parameters.len() - 1 }
  if trailing_rest {
    return null when fixed > value_parameters.len()
  } else {
    return null when parameters.len() != value_parameters.len()
  }
  var updated = found
  for i in range(fixed) {
    guard let next = match_infer(parameters[i].target, value_parameters[i].target, updated, types, shapes, depth + 1) else { return null }
    updated = next
  }
  if trailing_rest {
    let rest: List[model.Parameter] = if fixed < value_parameters.len() { value_parameters[fixed..value_parameters.len()] } else { [] }
    guard let next = match_infer(parameters[-1].target, parameter_tuple(rest), updated, types, shapes, depth + 1) else { return null }
    updated = next
  }
  updated
}

pure eval_type(target: model.SignatureType, bindings: List[TypeBinding], types: LibraryTypes, shapes: Shapes, depth: Int) -> model.SignatureType? {
  return null when depth > 32
  if let .ParenthesizedType(inner) = target { return eval_type(inner, bindings, types, shapes, depth + 1) }
  if let .NamedType(path, arguments) = target {
    return target unless path.len() == 1
    let name = path[0]
    if arguments.is_empty() {
      for i in range(bindings.len()) {
        if bindings[i].name == name {
          let rest = [@bindings[..i], @bindings[i + 1..bindings.len()]]
          return eval_type(bindings[i].target, rest, types, shapes, depth + 1)
        }
      }
    }
    if let Ok(alias) = types.aliases.get(name) {
      var alias_bindings: List[TypeBinding] = collect {
        for i in range(arguments.len()) {
          break when i >= alias.type_parameters.len()
          yield TypeBinding(alias.type_parameters[i].name, arguments[i])
        }
      }
      for i in range(alias_bindings.len(), alias.type_parameters.len()) {
        if let fallback = alias.type_parameters[i].fallback {
          alias_bindings += [TypeBinding(alias.type_parameters[i].name, substitute_bindings(fallback, alias_bindings))]
        }
      }
      return eval_type(alias.target, [@alias_bindings, @bindings], types, shapes, depth + 1)
    }
    if arguments.len() == 2 and name in ["Exclude", "Extract"] {
      guard let subject = eval_type(arguments[0], bindings, types, shapes, depth + 1) else { return null }
      guard let against = eval_type(arguments[1], bindings, types, shapes, depth + 1) else { return null }
      let parts: List[model.SignatureType] = if let .UnionType(items) = subject { items } else { [subject] }
      let kept: List[model.SignatureType] = collect {
        for part in parts {
          let holds = is_assignable(part, against, shapes, depth + 1)
          if name == "Exclude" {
            yield part when holds == false or holds == null
          } else if holds == true {
            yield part
          }
        }
      }
      return make_union(kept)
    }
    if arguments.len() == 1 and name in ["Required", "Partial", "Readonly", "NonNullable"] {
      guard let inner = eval_type(arguments[0], bindings, types, shapes, depth + 1) else { return null }
      let expanded = interface_object_value(inner, types, depth + 1) ?? inner
      return expanded when expanded == .NamedType(["any"], [])
      return expanded when name == "Readonly"
      if let .ObjectType(members) = expanded {
        if name == "Required" or name == "Partial" { return adjust_members(members, name == "Partial") }
      }
      return non_nullable(expanded) when name == "NonNullable"
      return null
    }
    # `intrinsic` names a compiler built-in: BuiltinIteratorReturn, its only parameterless alias, is tsc's undefined.
    return .NamedType(["undefined"], []) when name == "intrinsic" and arguments.is_empty()
    let evaluated = collect {
      for argument in arguments {
        guard let value = eval_type(argument, bindings, types, shapes, depth + 1) else { return null }
        yield value
      }
    }
    return .NamedType(path, evaluated)
  }
  if let .UnionType(parts) = target {
    let evaluated = collect {
      for part in parts {
        guard let value = eval_type(part, bindings, types, shapes, depth + 1) else { return null }
        yield value
      }
    }
    return make_union(evaluated)
  }
  if let .ArrayType(inner) = target {
    guard let value = eval_type(inner, bindings, types, shapes, depth + 1) else { return null }
    return .ArrayType(value)
  }
  if let .ReadonlyType(inner) = target {
    guard let value = eval_type(inner, bindings, types, shapes, depth + 1) else { return null }
    return .ReadonlyType(value)
  }
  if let .KeyOf(inner) = target {
    guard let value = eval_type(inner, bindings, types, shapes, depth + 1) else { return null }
    return .UnionType([.NamedType(["string"], []), .NamedType(["number"], []), .NamedType(["symbol"], [])]) when value == .NamedType(["any"], [])
    if let keys = object_key_types(value, shapes) { return make_union(keys) }
    # A declaration-backed interface named by the value keys through its members, inherited bases included.
    if let .NamedType(path, arguments) = value {
      if path.len() == 1 and arguments.is_empty() {
        if let Ok(_) = types.interfaces.get(path[0]) {
          if let object = interface_object_value(value, types, 0) {
            if let keys = object_key_types(object, shapes) { return make_union(keys) }
          }
        }
      }
    }
    return null
  }
  if let .IndexedAccess(base, index) = target {
    guard let base_raw = eval_type(base, bindings, types, shapes, depth + 1) else { return null }
    guard let index_value = eval_type(index, bindings, types, shapes, depth + 1) else { return null }
    let base_value = interface_object_value(base_raw, types, depth + 1) ?? base_raw
    return indexed_type(base_value, index_value, shapes)
  }
  if let .ConditionalType(subject, against, when_true, when_false) = target {
    guard let check_value = eval_type(subject, bindings, types, shapes, depth + 1) else { return null }
    # A conditional whose subject is a bound type parameter distributes over a union subject before matching.
    if let .NamedType(subject_path, subject_arguments) = subject {
      if subject_path.len() == 1 and subject_arguments.is_empty() {
        var bound = false
        for binding in bindings {
          if binding.name == subject_path[0] { bound = true }
        }
        if bound {
          if let .UnionType(parts) = check_value {
            let distributed = collect {
              for part in parts {
                guard let value = eval_type(target, [TypeBinding(subject_path[0], part), @bindings], types, shapes, depth + 1) else { return null }
                yield value
              }
            }
            return make_union(distributed)
          }
        }
      }
    }
    let inferred_names = infer_names(against)
    if inferred_names.is_empty() {
      # A conditional whose subject evaluates to any yields both branches, as tsc distributes any over a conditional.
      if check_value == .NamedType(["any"], []) {
        guard let true_branch = eval_type(when_true, bindings, types, shapes, depth + 1) else { return null }
        guard let false_branch = eval_type(when_false, bindings, types, shapes, depth + 1) else { return null }
        return make_union([true_branch, false_branch])
      }
      guard let against_value = eval_type(against, bindings, types, shapes, depth + 1) else { return null }
      guard let holds = is_assignable(check_value, against_value, shapes, depth + 1) else { return null }
      return eval_type(when_true, bindings, types, shapes, depth + 1) when holds
      return eval_type(when_false, bindings, types, shapes, depth + 1)
    }
    let outer = [binding for binding in bindings if binding.name not in inferred_names]
    if let found = match_infer(against, check_value, outer, types, shapes, depth + 1) {
      return eval_type(when_true, found, types, shapes, depth + 1)
    }
    return eval_type(when_false, bindings, types, shapes, depth + 1)
  }
  if let .IntersectionType(parts) = target {
    let evaluated = collect {
      for part in parts {
        guard let value = eval_type(part, bindings, types, shapes, depth + 1) else { return null }
        yield value
      }
    }
    return .IntersectionType(evaluated)
  }
  if let .TupleType(elements) = target {
    let evaluated: List[model.TupleElement] = collect {
      for element in elements {
        guard let value = eval_type(element.target, bindings, types, shapes, depth + 1) else { return null }
        yield model.TupleElement(label: element.label, marker: element.marker, target: value)
      }
    }
    return .TupleType(evaluated)
  }
  if let .ConstructorType(type_parameters, parameters, result, abstract) = target {
    let evaluated = collect {
      for parameter in parameters {
        guard let value = eval_type(parameter.target, bindings, types, shapes, depth + 1) else { return null }
        yield model.Parameter(parameter.name, parameter.kind, value)
      }
    }
    guard let outcome = eval_type(result, bindings, types, shapes, depth + 1) else { return null }
    return .ConstructorType(type_parameters, evaluated, outcome, abstract)
  }
  if let .MappedType(mapping) = target {
    return null unless mapping.rename == null
    if let .KeyOf(inner) = mapping.keys {
      guard let key_base = eval_type(inner, bindings, types, shapes, depth + 1) else { return null }
      if let .ArrayType(_) = key_base {
        let scoped = [TypeBinding(mapping.name, .NamedType(["number"], [])), @bindings]
        var element: model.SignatureType = .NamedType(["any"], [])
        if let body = mapping.target {
          guard let value = eval_type(body, scoped, types, shapes, depth + 1) else { return null }
          element = value
        }
        return .ArrayType(element)
      }
      if let .TupleType(elements) = key_base {
        let mapped: List[model.TupleElement] = collect {
          for i in range(elements.len()) {
            let scoped = [TypeBinding(mapping.name, .LiteralTypeNode(.NumberLiteral(f"{i}"))), @bindings]
            var field: model.SignatureType = elements[i].target
            if let body = mapping.target {
              guard let value = eval_type(body, scoped, types, shapes, depth + 1) else { return null }
              field = value
            }
            yield model.TupleElement(label: elements[i].label, marker: elements[i].marker, target: field)
          }
        }
        return .TupleType(mapped)
      }
    }
    guard let key_value = eval_type(mapping.keys, bindings, types, shapes, depth + 1) else { return null }
    let optional = mapping.optional == "?" or mapping.optional == "+?"
    if let kinds = primitive_key_kinds(key_value) {
      let indexed: List[model.InterfaceMember] = collect {
        for kind in kinds {
          let scoped = [TypeBinding(mapping.name, .NamedType([kind], [])), @bindings]
          var field: model.SignatureType = .NamedType(["any"], [])
          if let body = mapping.target {
            guard let value = eval_type(body, scoped, types, shapes, depth + 1) else { return null }
            field = value
          }
          if optional { field = make_union([field, .NamedType(["undefined"], [])]) }
          yield .TypedIndex("__index", .NamedType([kind], []), field)
        }
      }
      return .ObjectType(indexed)
    }
    guard let keys = key_literals(key_value) else {
      return .NamedType(["any"], []) when key_value == .NamedType(["any"], []) or key_value is .UnionType(_)
      return null
    }
    let members: List[model.InterfaceMember] = collect {
      for key in keys {
        let scoped = [TypeBinding(mapping.name, .LiteralTypeNode(key)), @bindings]
        var field: model.SignatureType = .NamedType(["any"], [])
        if let body = mapping.target {
          guard let value = eval_type(body, scoped, types, shapes, depth + 1) else { return null }
          field = value
        }
        let literal = match key {
          model.StringLiteral(raw) => unquoted_literal(raw)
          model.NumberLiteral(raw) => raw
          else => ""
        }
        yield .TypedProperty(literal, optional, field)
      }
    }
    return .ObjectType(members)
  }
  if let .FunctionType(type_parameters, parameters, result) = target {
    let evaluated = collect {
      for parameter in parameters {
        guard let value = eval_type(parameter.target, bindings, types, shapes, depth + 1) else { return null }
        yield model.Parameter(parameter.name, parameter.kind, value)
      }
    }
    guard let outcome = eval_type(result, bindings, types, shapes, depth + 1) else { return null }
    return .FunctionType(type_parameters, evaluated, outcome)
  }
  if let .ObjectType(members) = target {
    let evaluated: List[model.InterfaceMember] = collect {
      for item in members {
        let member = plain_member(item)
        if let .LiteralProperty(name, optional, literal) = member {
          yield .TypedProperty(name, optional, .LiteralTypeNode(literal))
        } else if let .TypedProperty(name, optional, field) = member {
          guard let value = eval_type(field, bindings, types, shapes, depth + 1) else { return null }
          yield .TypedProperty(name, optional, value)
        } else if let .RequiredProperty(property) = member {
          guard let value = eval_type(typeref_type(property.target), bindings, types, shapes, depth + 1) else { return null }
          yield .TypedProperty(property.name, false, value)
        } else if let .OptionalProperty(property) = member {
          guard let value = eval_type(typeref_type(property.target), bindings, types, shapes, depth + 1) else { return null }
          yield .TypedProperty(property.name, true, value)
        } else if let .CallSignature(signature) = member {
          guard let evaluated = eval_signature(signature, bindings, types, shapes, depth + 1) else { return null }
          yield .CallSignature(evaluated)
        } else if let .ConstructSignature(signature) = member {
          guard let evaluated = eval_signature(signature, bindings, types, shapes, depth + 1) else { return null }
          yield .ConstructSignature(evaluated)
        } else if let .MethodSignature(name, signature) = member {
          guard let evaluated = eval_signature(signature, bindings, types, shapes, depth + 1) else { return null }
          yield .MethodSignature(name, evaluated)
        } else if let .OptionalMethod(name, signature) = member {
          guard let evaluated = eval_signature(signature, bindings, types, shapes, depth + 1) else { return null }
          yield .OptionalMethod(name, evaluated)
        } else if let .TypedIndex(name, key, field) = member {
          guard let evaluated_key = eval_type(key, bindings, types, shapes, depth + 1) else { return null }
          guard let evaluated_field = eval_type(field, bindings, types, shapes, depth + 1) else { return null }
          yield .TypedIndex(name, evaluated_key, evaluated_field)
        } else {
          return null
        }
      }
    }
    return .ObjectType(evaluated)
  }
  target
}

pure is_assignable(source: model.SignatureType, target: model.SignatureType, shapes: Shapes, depth: Int) -> Bool? {
  return null when depth > 16
  return true when source == target
  if let .ReadonlyType(inner) = target { return is_assignable(source, inner, shapes, depth + 1) }
  if let .ReadonlyType(inner) = source { return is_assignable(inner, target, shapes, depth + 1) }
  if let .ParenthesizedType(inner) = target { return is_assignable(source, inner, shapes, depth + 1) }
  if let .ParenthesizedType(inner) = source { return is_assignable(inner, target, shapes, depth + 1) }
  if let .TemplateType(_, _) = source { return is_assignable(.NamedType(["string"], []), target, shapes, depth + 1) }
  if let .TemplateType(_, _) = target { return is_assignable(source, .NamedType(["string"], []), shapes, depth + 1) }
  return true when target == .NamedType(["any"], []) or target == .NamedType(["unknown"], [])
  return true when source == .NamedType(["any"], [])
  return false when target == .NamedType(["never"], [])
  return true when source == .NamedType(["never"], [])
  if let .UnionType(parts) = source {
    for part in parts {
      let one = is_assignable(part, target, shapes, depth + 1)
      return false when one == false
      return null when one == null
    }
    return true
  }
  if let .UnionType(parts) = target {
    var incomplete = false
    for part in parts {
      let one = is_assignable(source, part, shapes, depth + 1)
      return true when one == true
      if one == null { incomplete = true }
    }
    return null when incomplete
    return false
  }
  if let .IntersectionType(parts) = target {
    var incomplete = false
    for part in parts {
      let one = is_assignable(source, part, shapes, depth + 1)
      return false when one == false
      if one == null { incomplete = true }
    }
    return null when incomplete
    return true
  }
  if let .IntersectionType(parts) = source {
    var incomplete = false
    for part in parts {
      let one = is_assignable(part, target, shapes, depth + 1)
      return true when one == true
      if one == null { incomplete = true }
    }
    return null when incomplete
    return false
  }
  if target == .NamedType(["object"], []) {
    if let .LiteralTypeNode(_) = source { return false }
    if let .NamedType(path, arguments) = source {
      if path.len() == 1 and arguments.is_empty() {
        return false when path[0] in ["string", "number", "boolean", "symbol", "bigint", "undefined", "null", "void"]
      }
    }
    return true
  }
  if let .LiteralTypeNode(literal) = source {
    let value = literal_value(literal)
    if let .LiteralTypeNode(other) = target { return literal_value(other) == value }
    if let .NamedType(path, arguments) = target {
      return path[0] == literal_kind(literal) when path.len() == 1 and arguments.is_empty()
    }
    return false
  }
  if let .NamedType(path, arguments) = source {
    if path.len() == 1 and arguments.is_empty() {
      let name = path[0]
      return target == .NamedType(["null"], []) when name == "null"
      if name == "undefined" {
        if target == .NamedType(["undefined"], []) or target == .NamedType(["void"], []) { return true }
        return false
      }
    }
    let source_named = path.len() == 1 and arguments.is_empty()
    if let .NamedType(target_path, target_arguments) = target {
      return true when path == target_path and arguments == target_arguments
      if path == target_path {
        # A bare generic reference fills the arguments it omits with any.
        var count = arguments.len()
        if target_arguments.len() > count { count = target_arguments.len() }
        let any: model.SignatureType = .NamedType(["any"], [])
        var incomplete = false
        for i in range(count) {
          var left = any
          if i < arguments.len() { left = arguments[i] }
          var right = any
          if i < target_arguments.len() { right = target_arguments[i] }
          let one = is_assignable(left, right, shapes, depth + 1)
          return false when one == false
          if one == null { incomplete = true }
        }
        return null when incomplete
        return true
      }
      let target_named = target_path.len() == 1 and target_arguments.is_empty()
      return false when target_named and primitive_name(target_path[0])
      return false when source_named and primitive_name(path[0])
      if source_named and target_named {
        let source_shape = shape_of(shapes, path[0])
        let target_shape = shape_of(shapes, target_path[0])
        if source_shape != null and target_shape != null {
          return shape_assignable(source, target, shapes, depth + 1)
        }
        return null
      }
      return null
    }
    if target is .ObjectType(_) and source_named {
      return false when primitive_name(path[0])
      return shape_assignable(source, target, shapes, depth + 1) when shape_of(shapes, path[0]) != null
      return null
    }
    return false
  }
  if let .NamedType(record_path, record_arguments) = target {
    if record_path.len() == 1 and record_path[0] == "Record" and record_arguments.len() == 2 {
      let kinds = key_kinds(record_arguments[0], {}, 0) ?? []
      if "string" in kinds {
        if let .ObjectType(record_members) = source {
          var incomplete = false
          for member in record_members {
            if let .TypedProperty(_, _, field) = member {
              let one = is_assignable(field, record_arguments[1], shapes, depth + 1)
              return false when one == false
              if one == null { incomplete = true }
            }
          }
          return null when incomplete
          return true
        }
      }
    }
  }
  if let .ObjectType(_) = source {
    if let .NamedType(target_path, target_arguments) = target {
      if target_path.len() == 1 and target_arguments.is_empty() {
        return shape_assignable(source, target, shapes, depth + 1) when shape_of(shapes, target_path[0]) != null
        return null
      }
      return null
    }
    if let .ObjectType(_) = target { return shape_assignable(source, target, shapes, depth + 1) }
    return false
  }
  if let .ArrayType(source_item) = source {
    if let .ArrayType(target_item) = target { return is_assignable(source_item, target_item, shapes, depth + 1) }
    return false
  }
  if let .TupleType(elements) = source {
    if let .ArrayType(item) = target {
      var incomplete = false
      for element in elements {
        let one = is_assignable(element.target, item, shapes, depth + 1)
        return false when one == false
        if one == null { incomplete = true }
      }
      return null when incomplete
      return true
    }
    if let .TupleType(targets) = target {
      return false when elements.len() != targets.len()
      var incomplete = false
      for i in range(elements.len()) {
        let one = is_assignable(elements[i].target, targets[i].target, shapes, depth + 1)
        return false when one == false
        if one == null { incomplete = true }
      }
      return null when incomplete
      return true
    }
    return false
  }
  return false when target is .ArrayType(_) or target is .TupleType(_)
  if let .FunctionType(_, source_params, source_result) = source {
    if let .FunctionType(_, target_params, target_result) = target {
      guard let accepted = parameters_assignable(source_params, target_params, shapes, depth + 1) else { return null }
      return false when !accepted
      return true when target_result == .NamedType(["void"], [])
      return is_assignable(source_result, target_result, shapes, depth + 1)
    }
    return false when target is .ConstructorType(_, _, _, _)
    if let .NamedType(target_path, target_arguments) = target {
      if target_path.len() == 1 and target_arguments.is_empty() and primitive_name(target_path[0]) { return false }
    }
    return null
  }
  if let .ConstructorType(_, source_params, source_result, _) = source {
    if let .ConstructorType(_, target_params, target_result, _) = target {
      guard let accepted = parameters_assignable(source_params, target_params, shapes, depth + 1) else { return null }
      return false when !accepted
      return true when target_result == .NamedType(["void"], [])
      return is_assignable(source_result, target_result, shapes, depth + 1)
    }
    return false
  }
  return false when target is .ConstructorType(_, _, _, _)
  null
}

# Assignability extended with the declaration library: a function or constructor value is assignable to a library interface instance whose call signatures accept it or whose required members are the function's apparent members.
pure library_assignable(source: model.SignatureType, target: model.SignatureType, types: LibraryTypes, shapes: Shapes, depth: Int) -> Bool? {
  return null when depth > 16
  let direct = is_assignable(source, target, shapes, depth)
  return direct when direct != null
  if !(source is .FunctionType(_, _, _) or source is .ConstructorType(_, _, _, _)) { return null }
  if let .UnionType(parts) = target {
    var incomplete = false
    for part in parts {
      let one = library_assignable(source, part, types, shapes, depth + 1)
      return true when one == true
      if one == null { incomplete = true }
    }
    return null when incomplete
    return false
  }
  if let .NamedType(path, type_arguments) = target {
    return null unless path.len() == 1
    if let Ok(template) = types.interfaces.get(path[0]) {
      let bindings: List[TypeBinding] = collect {
        for i in range(type_arguments.len()) {
          break when i >= template.parameters.len()
          yield TypeBinding(template.parameters[i].name, type_arguments[i])
        }
      }
      return library_interface_assignable(source, template, bindings, types, shapes, depth + 1)
    }
  }
  null
}

# Whether a function value satisfies a library interface template: a call signature that accepts it, otherwise its apparent members cover every required property and method.
pure library_interface_assignable(source: model.SignatureType, template: model.InterfaceTemplate, bindings: List[TypeBinding], types: LibraryTypes, shapes: Shapes, depth: Int) -> Bool? {
  var call_signatures = 0
  for member in template.members {
    if let .CallSignature(signature) = member {
      call_signatures += 1
      guard let evaluated = eval_signature(signature, bindings, types, shapes, depth + 1) else { return null }
      let target_call: model.SignatureType = .FunctionType(evaluated.type_parameters, evaluated.parameters, evaluated.result)
      let one = is_assignable(source, target_call, shapes, depth + 1)
      return true when one == true
    }
  }
  return false when call_signatures > 0
  var members = 0
  for member in template.members {
    let plain = plain_member(member)
    if let .TypedProperty(name, optional, field) = plain {
      continue when optional
      guard let apparent = function_member_type(name) else { return null }
      let one = is_assignable(apparent, substitute_bindings(field, bindings), shapes, depth + 1)
      return false when one == false
      return null when one == null
      members += 1
    } else if let .RequiredProperty(property) = plain {
      guard let apparent = function_member_type(property.name) else { return null }
      let one = is_assignable(apparent, typeref_type(property.target), shapes, depth + 1)
      return false when one == false
      return null when one == null
      members += 1
    } else if let .OptionalProperty(_) = plain {
      members += 1
    } else if let .OptionalMethod(_, _) = plain {
      members += 1
    } else if let .MethodSignature(name, signature) = plain {
      guard let apparent = function_member_type(name) else { return null }
      guard let evaluated = eval_signature(signature, bindings, types, shapes, depth + 1) else { return null }
      let method_type: model.SignatureType = .FunctionType(evaluated.type_parameters, evaluated.parameters, evaluated.result)
      let one = is_assignable(apparent, method_type, shapes, depth + 1)
      return false when one == false
      return null when one == null
      members += 1
    } else if let .ComputedMethod(paths, _, _) = plain {
      # ECMAScript defines Symbol.hasInstance on Function.prototype, so every function value inherits it.
      continue when paths.len() == 2 and paths[0] == "Symbol" and paths[1] == "hasInstance"
      return null
    } else {
      return null
    }
  }
  return true when members > 0 or template.members.is_empty()
  null
}

pure parameters_assignable(source_params: List[model.Parameter], target_params: List[model.Parameter], shapes: Shapes, depth: Int) -> Bool? {
  return null when depth > 16
  # A this parameter is erased for assignability: a function without one accepts a target that declares it.
  let sources = [item for item in source_params if item.kind != .ThisParameter]
  let targets = [item for item in target_params if item.kind != .ThisParameter]
  var fixed = targets.len()
  var rest: model.Parameter? = null
  if !targets.is_empty() and targets[-1].kind == .RestParameter {
    fixed -= 1
    rest = targets[-1]
  }
  for i in range(fixed) {
    break when i >= sources.len()
    let source = sources[i]
    var source_type = source.target
    if source.kind == .RestParameter {
      if let .ArrayType(inner) = source_type { source_type = inner } else { return null }
    }
    if source.kind == .OptionalParameter or source.kind == .RestParameter {
      source_type = make_union([source_type, .NamedType(["undefined"], [])])
    }
    var target_type = targets[i].target
    if targets[i].kind == .OptionalParameter or targets[i].kind == .RestParameter {
      target_type = make_union([target_type, .NamedType(["undefined"], [])])
    }
    guard let ok = is_assignable(target_type, source_type, shapes, depth + 1) else { return null }
    return false when !ok
  }
  if let item = rest {
    guard let rest_ok = rest_accepts(item.target, sources, fixed, shapes, depth + 1) else { return null }
    return false when !rest_ok
    return true
  }
  if sources.len() > fixed {
    for i in range(fixed, sources.len()) {
      return false when sources[i].kind == .RequiredParameter
    }
  }
  true
}

pure rest_accepts(rest_type: model.SignatureType, source_params: List[model.Parameter], offset: Int, shapes: Shapes, depth: Int) -> Bool? {
  return null when depth > 16
  if let .ArrayType(item) = rest_type {
    for i in range(offset, source_params.len()) {
      let source = source_params[i]
      var source_type = source.target
      if source.kind == .RestParameter {
        if let .ArrayType(inner) = source.target { source_type = inner } else { return null }
      }
      if source.kind == .OptionalParameter { source_type = make_union([source_type, .NamedType(["undefined"], [])]) }
      guard let ok = is_assignable(item, source_type, shapes, depth + 1) else { return null }
      return false when !ok
    }
    return true
  }
  if let .TupleType(elements) = rest_type {
    let count = source_params.len() - offset
    if count > elements.len() {
      for i in range(elements.len(), count) {
        return false when source_params[offset + i].kind == .RequiredParameter
      }
    }
    var limit = count
    if elements.len() < limit { limit = elements.len() }
    for i in range(limit) {
      let source = source_params[offset + i]
      var source_type = source.target
      if source.kind == .OptionalParameter { source_type = make_union([source_type, .NamedType(["undefined"], [])]) }
      guard let ok = is_assignable(elements[i].target, source_type, shapes, depth + 1) else { return null }
      return false when !ok
    }
    return true
  }
  if let .UnionType(parts) = rest_type {
    var incomplete = false
    for part in parts {
      let one = rest_accepts(part, source_params, offset, shapes, depth + 1)
      return true when one == true
      if one == null { incomplete = true }
    }
    return null when incomplete
    return false
  }
  null
}

pure shape_assignable(source: model.SignatureType, target: model.SignatureType, shapes: Shapes, depth: Int) -> Bool? {
  var target_properties: List[model.Property] = []
  if let .NamedType(path, arguments) = target {
    if path.len() == 1 and arguments.is_empty() {
      guard let shape = shape_of(shapes, path[0]) else { return null }
      target_properties = shape.properties
    }
  }
  if let .ObjectType(members) = source {
    for property in target_properties {
      var found = false
      var value_type = model.NamedType(["any"], [])
      for member in members {
        if let .TypedProperty(name, _, field) = member {
          if name == property.name {
            found = true
            value_type = field
          }
        }
      }
      return false when !found
      guard let ok = is_assignable(value_type, typeref_type(property.target), shapes, depth + 1) else { return null }
      return false when !ok
    }
    if let .ObjectType(target_members) = target {
      for member in target_members {
        if let .TypedProperty(name, optional, field) = member {
          continue when optional
          var found = false
          var value_type = model.NamedType(["any"], [])
          for source_member in members {
            if let .TypedProperty(source_name, _, source_field) = source_member {
              if source_name == name {
                found = true
                value_type = source_field
              }
            }
          }
          return false when !found
          guard let ok = is_assignable(value_type, field, shapes, depth + 1) else { return null }
          return false when !ok
        }
      }
    }
    return true
  }
  if let .NamedType(path, arguments) = source {
    if path.len() == 1 and arguments.is_empty() {
      guard let source_shape = shape_of(shapes, path[0]) else { return null }
      for property in target_properties {
        var found = false
        for source_property in source_shape.properties {
          if source_property.name == property.name {
            found = true
            guard let ok = is_assignable(typeref_type(source_property.target), typeref_type(property.target), shapes, depth + 1) else { return null }
            return false when !ok
          }
        }
        return false when !found
      }
      if let .ObjectType(target_members) = target {
        for member in target_members {
          if let .TypedProperty(name, optional, field) = member {
            continue when optional
            var found = false
            for source_property in source_shape.properties {
              if source_property.name == name {
                found = true
                guard let ok = is_assignable(typeref_type(source_property.target), field, shapes, depth + 1) else { return null }
                return false when !ok
              }
            }
            return false when !found
          }
        }
      }
      return true
    }
  }
  null
}

pure handler_parameter_kind(parameter: DefaultParameter) -> model.ParameterKind {
  return .RestParameter when parameter.rest
  return .OptionalParameter when parameter.optional
  let required: model.ParameterKind = .RequiredParameter
  required
}

pure handler_type(handler: EntryFunction) -> model.SignatureType {
  let parameters = [model.Parameter(parameter.name, handler_parameter_kind(parameter), parameter.target) for parameter in handler.parameters]
  var result: model.SignatureType = .NamedType(["void"], [])
  if let value = handler.result { result = value }
  let signature: model.SignatureType = .FunctionType(handler.type_parameters, parameters, result)
  signature
}

pure expression_type(value: model.ValueExpression, handlers: Map[EntryFunction], depth: Int) -> model.SignatureType? {
  return null when depth > 8
  if let .ParenthesizedValue(inner) = value { return expression_type(inner, handlers, depth + 1) }
  if let .Scalar(.StringLiteral(raw)) = value { return .LiteralTypeNode(.StringLiteral(raw)) }
  if let .Scalar(.NumberLiteral(raw)) = value { return .LiteralTypeNode(.NumberLiteral(raw)) }
  if let .Scalar(.BooleanLiteral(flag)) = value { return .LiteralTypeNode(.BooleanLiteral(flag)) }
  return .NamedType(["null"], []) when value is .Scalar(.NullLiteral)
  return .NamedType(["undefined"], []) when value == .ReadName("undefined")
  if let .ReadName(name_raw) = value {
    let name = model.plain_name(name_raw)
    if let Ok(handler) = handlers.get(name) { return handler_type(handler) }
    return null
  }
  if let .ObjectLiteral(elements, _) = value {
    let members: List[model.InterfaceMember] = collect {
      for element in elements {
        return null when element.name == "" or element.computed != null
        guard let initializer = element.initializer else { return null }
        guard let computed = expression_type(initializer, handlers, depth + 1) else { return null }
        yield .TypedProperty(unquoted_literal(element.name), false, computed)
      }
    }
    return .ObjectType(members)
  }
  null
}

pure infer_named(parameter: model.SignatureType, argument: model.SignatureType, type_parameters: List[Str], bindings: List[TypeBinding], types: LibraryTypes, depth: Int) -> List[TypeBinding] {
  return bindings when depth > 8
  if let .ParenthesizedType(inner) = parameter { return infer_named(inner, argument, type_parameters, bindings, types, depth + 1) }
  if let .NamedType(path, arguments) = parameter {
    if path.len() == 1 and arguments.is_empty() {
      let name = path[0]
      if name in type_parameters {
        for binding in bindings {
          return bindings when binding.name == name
        }
        return [@bindings, TypeBinding(name, argument)]
      }
    }
    if let Ok(alias) = types.aliases.get(path[0]) {
      let alias_bindings = collect {
        for i in range(arguments.len()) {
          break when i >= alias.type_parameters.len()
          yield TypeBinding(alias.type_parameters[i].name, arguments[i])
        }
      }
      return infer_named(alias.target, argument, type_parameters, [@bindings, @alias_bindings], types, depth + 1)
    }
    return bindings
  }
  if let .ConditionalType(_, _, when_true, _) = parameter {
    return infer_named(when_true, argument, type_parameters, bindings, types, depth + 1)
  }
  if let .ObjectType(members) = parameter {
    if let .ObjectType(argument_members) = argument {
      var updated = bindings
      for member in members {
        var field_name = ""
        var pattern: model.SignatureType? = null
        if let .TypedProperty(name, _, target) = member { field_name = name; pattern = target }
        if let .RequiredProperty(property) = member { field_name = property.name; pattern = typeref_type(property.target) }
        if let .OptionalProperty(property) = member { field_name = property.name; pattern = typeref_type(property.target) }
        continue when field_name == ""
        guard let inner = pattern else { continue }
        for other in argument_members {
          if let .TypedProperty(arg_name, _, arg_target) = other {
            if arg_name == field_name { updated = infer_named(inner, arg_target, type_parameters, updated, types, depth + 1) }
          }
        }
      }
      return updated
    }
    return bindings
  }
  if let .FunctionType(_, parameters, result) = parameter {
    if let .FunctionType(_, argument_parameters, argument_result) = argument {
      var updated = bindings
      if parameters.len() == 1 and parameters[0].kind == .RestParameter {
        updated = infer_named(parameters[0].target, parameter_tuple(argument_parameters), type_parameters, updated, types, depth + 1)
      } else {
        # A callback with fewer parameters than the signature still infers from the parameters it accepts and from its result.
        var count = parameters.len()
        if argument_parameters.len() < count { count = argument_parameters.len() }
        for i in range(count) {
          updated = infer_named(parameters[i].target, argument_parameters[i].target, type_parameters, updated, types, depth + 1)
        }
      }
      return infer_named(result, argument_result, type_parameters, updated, types, depth + 1)
    }
    return bindings
  }
  if let .ArrayType(inner) = parameter {
    if let .ArrayType(argument_inner) = argument { return infer_named(inner, argument_inner, type_parameters, bindings, types, depth + 1) }
    # An array type parameter inferred from an any argument binds any, as a callback returning any does through map.
    if argument == .NamedType(["any"], []) { return infer_named(inner, argument, type_parameters, bindings, types, depth + 1) }
    return bindings
  }
  if let .UnionType(parts) = parameter {
    for part in parts {
      let unwrapped = if let .ParenthesizedType(inner) = part { inner } else { part }
      if unwrapped is .FunctionType(_, _, _) and argument is .FunctionType(_, _, _) {
        return infer_named(unwrapped, argument, type_parameters, bindings, types, depth + 1)
      }
      if unwrapped is .ConstructorType(_, _, _, _) and argument is .ConstructorType(_, _, _, _) {
        return infer_named(unwrapped, argument, type_parameters, bindings, types, depth + 1)
      }
      if let .NamedType(path, arguments) = unwrapped {
        if path.len() == 1 and arguments.is_empty() and path[0] in type_parameters {
          return infer_named(unwrapped, argument, type_parameters, bindings, types, depth + 1)
        }
      }
    }
    return bindings
  }
  bindings
}

pure parameter_tuple(parameters: List[model.Parameter]) -> model.SignatureType {
  let elements: List[model.TupleElement] = collect {
    for parameter in parameters {
      var label = null
      if parameter.name != "" { label = parameter.name }
      let marker = if parameter.kind == .OptionalParameter { model.OptionalElement } else if parameter.kind == .RestParameter { model.RestElement } else { model.FixedElement }
      yield model.TupleElement(label:, marker:, target: parameter.target)
    }
  }
  let tuple: model.SignatureType = .TupleType(elements)
  tuple
}

type OverloadCandidate = {
  status: Str,
  index: Int,
  argument_type: model.SignatureType,
  parameter_type: model.SignatureType,
  bindings: List[TypeBinding] = [],
}

type OverloadOutcome = {
  reason: Str,
  at: model.Span? = null,
  diagnostics: List[model.Diagnostic],
  type: model.SignatureType? = null,
  instance: InterfaceInstance? = null,
  target: Int = -1,
}

# Resolve one call against one signature: check arity, infer type arguments from the argument types, check their constraints, then each argument against its parameter type.
# A target type with declaration-library alias names expanded through those declarations, so an alias like BufferSource compares as its union.
pure expand_declared_aliases(view: EntryEnv, target: model.SignatureType, depth: Int) -> model.SignatureType {
  return target when depth > 8 or view.declarations.files.is_empty()
  if let .UnionType(parts) = target {
    return make_union([expand_declared_aliases(view, part, depth + 1) for part in parts])
  }
  if let .ArrayType(item) = target { return .ArrayType(expand_declared_aliases(view, item, depth + 1)) }
  if let .ReadonlyType(inner) = target { return .ReadonlyType(expand_declared_aliases(view, inner, depth + 1)) }
  if let .ParenthesizedType(inner) = target { return expand_declared_aliases(view, inner, depth + 1) }
  if let .NamedType(path, arguments) = target {
    if path.len() == 1 {
      if let _ = environment_cache.alias_named(view.declarations, path[0]) {
        var roots = [path[0]]
        for argument in arguments { roots = heads_in_type(argument, roots) }
        let types = global_library(view.declarations, roots)
        if let evaluated = eval_type(target, [], types, view.shapes, 0) {
          return expand_declared_aliases(view, evaluated, depth + 1) when evaluated != target
        }
      }
    }
  }
  target
}

# An interface-vs-interface comparison the shapes table leaves unmodeled: every member of the target interface's declaration is a member of the source's declaration.
pure declared_member_assignable(source: model.SignatureType, target: model.SignatureType, env: environment.Environment) -> Bool? {
  return true when source == target
  if let .UnionType(parts) = source {
    var incomplete = false
    for part in parts {
      let one = declared_member_assignable(part, target, env)
      return false when one == false
      if one == null { incomplete = true }
    }
    return null when incomplete
    return true
  }
  if let .UnionType(parts) = target {
    var incomplete = false
    for part in parts {
      let one = declared_member_assignable(source, part, env)
      return true when one == true
      if one == null { incomplete = true }
    }
    return null when incomplete
    return false
  }
  if let .ArrayType(source_item) = source {
    if let .ArrayType(target_item) = target { return declared_member_assignable(source_item, target_item, env) }
    return null
  }
  return null when target is .ArrayType(_)
  # A constructor value satisfies a constructor target when the instance it builds satisfies the target instance.
  if let .ConstructorType(_, _, source_result, _) = source {
    if let .ConstructorType(_, _, target_result, _) = target {
      return declared_member_assignable(source_result, target_result, env)
    }
    return null
  }
  return null when target is .ConstructorType(_, _, _, _)
  if let .NamedType(path, _) = target {
    return null unless path.len() == 1
    guard let needed = environment.complete_members(env, path[0]) else { return null }
    var available = []
    if let .NamedType(source_path, _) = source {
      guard source_path.len() == 1 else { return null }
      guard let found = environment.complete_members(env, source_path[0]) else { return null }
      available = found
    } else if let .ObjectType(members) = source {
      for member in members {
        if let .TypedProperty(field, _, _) = member { available += [field] } else if let .RequiredProperty(property) = member { available += [property.name] } else if let .OptionalProperty(property) = member { available += [property.name] } else if let .LiteralProperty(field, _, _) = member { available += [field] }
      }
    } else {
      return null
    }
    for name in needed {
      return null when name not in available
    }
    return true
  }
  null
}

# Every member of a declaration interface template, inherited bases included, with its written member types.
pure template_members_with_bases(template: model.InterfaceTemplate, types: LibraryTypes, depth: Int) -> List[model.InterfaceMember] {
  return [] when depth > 8
  var members: List[model.InterfaceMember] = []
  for base in template.bases {
    if let .NamedType(path, _) = base {
      if path.len() == 1 {
        if let Ok(parent) = types.interfaces.get(path[0]) {
          members += template_members_with_bases(parent, types, depth + 1)
        }
      }
    }
  }
  if let normalized = normalize_members(template.members) { members += normalized }
  members
}

# Whether an object-shaped source satisfies a declared interface template: every required member must exist and compare assignable, while optional members may be absent.
pure template_assignable(view: EntryEnv, source: model.SignatureType, template: model.InterfaceTemplate, types: LibraryTypes, depth: Int) -> Bool? {
  return null when depth > 4
  var present: List[model.InterfaceMember] = []
  if let .ObjectType(items) = source {
    present = normalize_members(items) ?? []
  } else if let .NamedType(path, _) = source {
    if path.len() == 1 {
      if let Ok(found) = types.interfaces.get(path[0]) {
        present = template_members_with_bases(found, types, depth + 1)
      } else if let found = environment_cache.interface_named(view.declarations, path[0]) {
        present = template_members_with_bases(plain_template(found), global_library(view.declarations, [path[0]]), depth + 1)
      }
    }
  } else {
    return null
  }
  var incomplete = false
  for member in template_members_with_bases(template, types, depth + 1) {
    if let .TypedProperty(name, optional, field) = member {
      continue when optional
      var found = false
      var given: model.SignatureType = .NamedType(["any"], [])
      for item in present {
        if let .TypedProperty(source_name, source_optional, source_field) = item {
          if source_name == name {
            found = true
            given = if source_optional { make_union([source_field, .NamedType(["undefined"], [])]) } else { source_field }
          }
        }
      }
      return false when !found
      let expected = eval_type(field, [], types, view.shapes, 0) ?? field
      let value = eval_type(given, [], types, view.shapes, 0) ?? given
      var verdict = is_assignable(value, expected, view.shapes, 0)
      if verdict == null { verdict = declared_member_assignable(value, expand_declared_aliases(view, expected, 0), view.env) }
      return false when verdict == false
      if verdict == null { incomplete = true }
    }
  }
  return null when incomplete
  true
}

# The structural comparison against a declaration interface the shapes table cannot name: a union target needs one satisfied part.
pure declared_structural(view: EntryEnv, source: model.SignatureType, target: model.SignatureType, depth: Int) -> Bool? {
  return null when depth > 8 or view.declarations.files.is_empty()
  if let .UnionType(parts) = target {
    var incomplete = false
    for part in parts {
      let one = declared_structural(view, source, part, depth + 1)
      return true when one == true
      if one == null { incomplete = true }
    }
    return null when incomplete
    return false
  }
  if let .IntersectionType(parts) = target {
    var incomplete = false
    for part in parts {
      let one = declared_structural(view, source, part, depth + 1)
      return false when one == false
      if one == null { incomplete = true }
    }
    return null when incomplete
    return true
  }
  if let .NamedType(path, arguments) = target {
    if path.len() == 1 and arguments.is_empty() {
      if let template = environment_cache.interface_named(view.declarations, path[0]) {
        let types = global_library(view.declarations, [path[0]])
        return template_assignable(view, source, plain_template(template), types, depth + 1)
      }
    }
  }
  null
}

# A type with interface templates expanded to object members and aliases evaluated through the same library models, so both sides of a comparison share one shape.
pure deep_expand(value: model.SignatureType, types: LibraryTypes, shapes: Shapes, depth: Int) -> model.SignatureType {
  let aliased = eval_type(value, [], types, shapes, depth) ?? value
  let expanded = deep_interface_object(aliased, types, depth)
  eval_type(expanded, [], types, shapes, depth) ?? expanded
}

# Whether a declared interface name extends another through the scanned declaration bases.
pure environment_derives(known: environment.Environment, source: Str, target: Str, depth: Int) -> Bool {
  return false when depth > 16
  return true when source == target
  for base in known.type_bases.get(source) ?? [] {
    return true when environment_derives(known, base, target, depth + 1)
  }
  false
}

# Assignability with declaration-library aliases expanded on both sides: a union alias the shapes table cannot compare resolves through the closure of names the types mention.
pure declared_compare(view: EntryEnv, source: model.SignatureType, target: model.SignatureType) -> Bool? {
  let left_direct = deep_expand(source, view.entry_types, view.shapes, 0)
  let right_direct = deep_expand(target, view.entry_types, view.shapes, 0)
  if left_direct != source or right_direct != target {
    let expanded = is_assignable(left_direct, right_direct, view.shapes, 0)
    return expanded when expanded != null
  }
  let direct = is_assignable(source, target, view.shapes, 0)
  return direct when direct != null
  let left_entry = deep_interface_object(source, view.entry_types, 0)
  let right_entry = deep_interface_object(target, view.entry_types, 0)
  if left_entry != source or right_entry != target {
    let entry_verdict = is_assignable(left_entry, right_entry, view.shapes, 0)
    return entry_verdict when entry_verdict != null
  }
  let left_deep = deep_expand(left_entry, view.entry_types, view.shapes, 0)
  let right_deep = deep_expand(right_entry, view.entry_types, view.shapes, 0)
  if left_deep != left_entry or right_deep != right_entry {
    let deep_verdict = is_assignable(left_deep, right_deep, view.shapes, 0)
    return deep_verdict when deep_verdict != null
  }
  if !view.declarations.files.is_empty() {
    var roots = heads_in_type(right_entry, [])
    roots = heads_in_type(left_entry, roots)
    if !roots.is_empty() {
      let types = global_library(view.declarations, roots)
      let left = eval_type(left_entry, [], types, view.shapes, 0) ?? left_entry
      let right = eval_type(right_entry, [], types, view.shapes, 0) ?? right_entry
      if let .NamedType(source_path, source_arguments) = left {
        if let .NamedType(target_path, target_arguments) = right {
          if source_path.len() == 1 and target_path.len() == 1 and source_arguments.is_empty() and target_arguments.is_empty() {
            return true when environment_derives(view.env, source_path[0], target_path[0], 0)
          }
        }
      }
      let again = is_assignable(left, right, view.shapes, 0)
      return again when again != null
      let expanded_left = deep_interface_object(left, types, 0)
      let expanded_right = deep_interface_object(right, types, 0)
      if expanded_left != left or expanded_right != right {
        # Expanded object forms confirm assignability; a failed comparison falls through to the declaration checks below.
        let expanded_verdict = is_assignable(expanded_left, expanded_right, view.shapes, 0)
        return true when expanded_verdict == true
      }
      let structural = declared_structural(view, left, right, 0)
      return structural when structural != null
      let declared = declared_member_assignable(left, right, view.env)
      return declared when declared != null
    }
    let structural = declared_structural(view, left_entry, right_entry, 0)
    return structural when structural != null
  }
  let fallback = declared_member_assignable(left_entry, right_entry, view.env)
  return fallback when fallback != null
  declared_member_assignable(source, expand_declared_aliases(view, target, 0), view.env)
}

pure overload_candidate(
  signature: DefaultSignature,
  argument_types: List[model.SignatureType],
  supplied: List[model.CallTypeArgument],
  types: LibraryTypes,
  shapes: Shapes,
  env: environment.Environment,
) -> OverloadCandidate? {
  let none: model.SignatureType = .NamedType(["any"], [])
  let parameters = signature.parameters
  var minimum = 0
  var has_rest = false
  var rest_bounded = false
  var rest_open = false
  var rest_count = 0
  for parameter in parameters {
    if parameter.rest {
      has_rest = true
      if let .TupleType(elements) = parameter.target {
        rest_bounded = true
        rest_count = elements.len()
        for element in elements {
          if element.marker == .RestElement { rest_open = true } else if element.marker != .OptionalElement { minimum += 1 }
        }
      }
      continue
    }
    if ! parameter.optional { minimum += 1 }
  }
  var maximum = parameters.len()
  if has_rest { maximum = -1 }
  if has_rest and rest_bounded and !rest_open { maximum = parameters.len() - 1 + rest_count }
  let got = argument_types.len()
  if got < minimum or (maximum >= 0 and got > maximum) {
    return OverloadCandidate(status: "count", index: -1, argument_type: none, parameter_type: none)
  }
  let names = [parameter.name for parameter in signature.type_parameters]
  var bindings: List[TypeBinding] = collect {
    for i in range(supplied.len()) {
      break when i >= signature.type_parameters.len()
      yield TypeBinding(signature.type_parameters[i].name, supplied[i].target)
    }
  }
  var inferred_at: Map[Int] = {}
  if supplied.len() < signature.type_parameters.len() {
    for i in range(got) {
      break when has_rest or parameters.is_empty()
      var index = i
      if index >= parameters.len() { index = parameters.len() - 1 }
      let before = bindings.len()
      bindings = infer_named(parameters[index].target, argument_types[i], names, bindings, types, 0)
      for binding in bindings[before..bindings.len()] { inferred_at[binding.name] = i }
    }
    for parameter in signature.type_parameters {
      continue unless parameter.constraint == null
      for i in range(bindings.len()) {
        if bindings[i].name == parameter.name { bindings[i] = TypeBinding(parameter.name, widened_type(bindings[i].target)) }
      }
    }
  }
  var completed = bindings
  for parameter in signature.type_parameters {
    var bound = false
    for binding in completed {
      if binding.name == parameter.name { bound = true }
    }
    continue when bound
    if let constraint = parameter.constraint {
      guard let evaluated = eval_type(constraint, completed, types, shapes, 0) else { return null }
      completed += [TypeBinding(parameter.name, evaluated)]
    } else if let fallback = parameter.fallback {
      completed += [TypeBinding(parameter.name, substitute_bindings(fallback, completed))]
    } else {
      completed += [TypeBinding(parameter.name, .NamedType(["unknown"], []))]
    }
  }
  for parameter in signature.type_parameters {
    guard let constraint = parameter.constraint else { continue }
    var target: model.SignatureType? = null
    for binding in completed {
      if binding.name == parameter.name { target = binding.target }
    }
    guard let value = target else { continue }
    guard let expected = eval_type(constraint, completed, types, shapes, 0) else { return null }
    var verdict = is_assignable(value, expected, shapes, 0)
    if verdict == null { verdict = declared_member_assignable(value, expected, env) }
    guard let ok = verdict else { return null }
    if ! ok {
      var index = 0
      if let Ok(at) = inferred_at.get(parameter.name) { index = at }
      return OverloadCandidate(status: "argument", index:, argument_type: value, parameter_type: expected, bindings: completed)
    }
  }
  for i in range(got) {
    break when parameters.is_empty()
    var index = i
    if index >= parameters.len() { index = parameters.len() - 1 }
    let parameter = parameters[index]
    var target = parameter.target
    var optional = parameter.optional
    if parameter.rest {
      let offset = i - (parameters.len() - 1)
      if let .TupleType(elements) = target {
        if offset < elements.len() {
          target = elements[offset].target
          optional = elements[offset].marker == .OptionalElement
          if elements[offset].marker == .RestElement {
            if let .ArrayType(inner) = target { target = inner; optional = true } else { return null }
          }
        } else {
          var rest_item: model.SignatureType? = null
          for element in elements {
            if element.marker == .RestElement {
              if let .ArrayType(inner) = element.target { rest_item = inner } else { return null }
            }
          }
          guard let found = rest_item else { return null }
          target = found
          optional = true
        }
      } else if let .ArrayType(item) = target {
        target = item
        optional = true
      }
    }
    guard let evaluated = eval_type(target, completed, types, shapes, 0) else { return null }
    var parameter_type = evaluated
    if optional { parameter_type = make_union([parameter_type, .NamedType(["undefined"], [])]) }
    # Compare through whichever side names an interface template in this library model.
    let comparable = normalize_object_type(interface_object_value(parameter_type, types, 0) ?? parameter_type)
    # The argument's written type expands through the same declaration closure as the parameter so a library alias on either side compares as its union.
    let evaluated_argument = eval_type(argument_types[i], [], types, shapes, 0) ?? argument_types[i]
    let source_type = normalize_object_type(interface_object_value(evaluated_argument, types, 0) ?? evaluated_argument)
    var verdict = library_assignable(source_type, comparable, types, shapes, 0)
    if verdict != true {
      # Expand entry and imported aliases through both sides' members before refusing the comparison.
      let deep_argument = deep_expand(evaluated_argument, types, shapes, 0)
      let deep_parameter = deep_expand(comparable, types, shapes, 0)
      var deep_verdict = is_assignable(deep_argument, deep_parameter, shapes, 0)
      if deep_verdict == null { deep_verdict = library_assignable(deep_argument, deep_parameter, types, shapes, 0) }
      # The expanded comparison only confirms assignability; an unproven or failed one still falls back to the declaration checks below.
      if deep_verdict == true { verdict = true }
    }
    if verdict == null { verdict = declared_member_assignable(evaluated_argument, comparable, env) }
    if verdict == null { verdict = declared_member_assignable(argument_types[i], comparable, env) }
    guard let ok = verdict else { return null }
    if ! ok { return OverloadCandidate(status: "argument", index: i, argument_type: argument_types[i], parameter_type:, bindings: completed) }
  }
  OverloadCandidate(status: "applicable", index: -1, argument_type: none, parameter_type: none, bindings: completed)
}

pure binding_of_type(evaluated: model.SignatureType, types: LibraryTypes, ids: Map[Int], depth: Int) -> ResultBinding {
  return ResultBinding() when depth > 8
  if let .ParenthesizedType(inner) = evaluated { return binding_of_type(inner, types, ids, depth + 1) }
  if let .NamedType(path, arguments) = evaluated {
    return ResultBinding() unless path.len() == 1
    let name = path[0]
    if let Ok(template) = types.interfaces.get(name) {
      return ResultBinding(reason: f"generic type reference '{name}'") when arguments.len() > template.parameters.len()
      let instance_bindings: List[TypeBinding] = collect {
        for i in range(arguments.len()) {
          yield TypeBinding(template.parameters[i].name, arguments[i])
        }
      }
      return ResultBinding(InterfaceInstance(name, instance_bindings, template:, types:))
    }
    if arguments.is_empty() {
      if let Ok(index) = ids.get(name) { return ResultBinding(target: index) }
    }
    return ResultBinding()
  }
  ResultBinding()
}

# An explicit type argument that violates its parameter's constraint reports TS2344 at the type argument, matching tsc before any parameter comparison.
pure supplied_constraint_diagnostic(view: EntryEnv, type_parameters: List[model.TypeParameter], supplied: List[model.CallTypeArgument], types: LibraryTypes) -> model.Diagnostic? {
  let bindings: List[TypeBinding] = collect {
    for i in range(supplied.len()) {
      break when i >= type_parameters.len()
      yield TypeBinding(type_parameters[i].name, supplied[i].target)
    }
  }
  for i in range(supplied.len()) {
    break when i >= type_parameters.len()
    let parameter = type_parameters[i]
    guard let constraint = parameter.constraint else { continue }
    guard let expected = eval_type(constraint, bindings, types, view.shapes, 0) else { continue }
    let argument = supplied[i].target
    var verdict = is_assignable(argument, expected, view.shapes, 0)
    if verdict == null { verdict = declared_member_assignable(argument, expected, view.env) }
    if verdict == false {
      let message = f"Type '{type_display(argument, false, 0)}' does not satisfy the constraint '{type_display(constraint, false, 0)}'."
      return problem(view.file, supplied[i].span, "TS2344", message)
    }
  }
  null
}

# Check a call against a library function's overload set: the first applicable signature wins; with none applicable, report tsc's arity or overload diagnostic.
pure entry_overload_call(
  view: EntryEnv,
  callee_span: model.Span,
  signatures: List[DefaultSignature],
  types: LibraryTypes,
  arguments: List[model.ValueExpression],
  argument_spans: List[model.Span],
  supplied: List[model.CallTypeArgument],
  span: model.Span,
  depth: Int,
) -> OverloadOutcome {
  return OverloadOutcome(reason: "Unsupported call to imported function", at: callee_span, diagnostics: []) when signatures.is_empty()
  var diagnostics: List[model.Diagnostic] = []
  let argument_types: List[model.SignatureType] = collect {
    for argument in arguments {
      let outcome = entry_expression(view, argument, span, depth + 1)
      diagnostics = [@diagnostics, @outcome.diagnostics]
      if outcome.reason != "" {
        var at = span
        if let given = outcome.at { at = given }
        return OverloadOutcome(reason: outcome.reason, at:, diagnostics:)
      }
      if let known = assignable_value_type(outcome) {
        yield known
      } else if let instance = outcome.instance {
        let targets = [binding.target for binding in instance.bindings]
        yield .NamedType([instance.declaration], targets)
      } else {
        yield .NamedType(["any"], [])
      }
    }
  }
  let candidates = if supplied.is_empty() { signatures } else { [signature for signature in signatures if signature.type_parameters.len() == supplied.len()] }
  if candidates.is_empty() {
    let count = signatures[0].type_parameters.len()
    let diagnostic = problem(view.file, supplied[0].span, "TS2558", f"Expected {count} type arguments, but got {supplied.len()}.")
    return OverloadOutcome(reason: "", diagnostics: [@diagnostics, diagnostic])
  }
  if !supplied.is_empty() {
    var failure: model.Diagnostic? = null
    var satisfied = false
    for signature in candidates {
      let one = supplied_constraint_diagnostic(view, signature.type_parameters, supplied, types)
      if one == null {
        satisfied = true
        break
      }
      if failure == null { failure = one }
    }
    if let failed = failure {
      guard satisfied else { return OverloadOutcome(reason: "", diagnostics: [@diagnostics, failed]) }
    }
  }
  var argument_index = -1
  var argument_type: model.SignatureType = .NamedType(["any"], [])
  var argument_parameter: model.SignatureType = .NamedType(["any"], [])
  var unmodeled = 0
  for signature in candidates {
    guard let result = overload_candidate(signature, argument_types, supplied, types, view.shapes, view.env) else {
      unmodeled += 1
      continue
    }
    if result.status == "applicable" {
      var evaluated: model.SignatureType = .NamedType(["any"], [])
      if let declared = signature.result {
        guard let resolved = eval_type(declared, result.bindings, types, view.shapes, 0) else {
          return OverloadOutcome(reason: "Unsupported call to imported function", at: callee_span, diagnostics:)
        }
        evaluated = resolved
      }
      let binding = binding_of_type(evaluated, types, view.ids, 0)
      return OverloadOutcome(reason: binding.reason, at: callee_span, diagnostics:) when binding.reason != ""
      return OverloadOutcome(reason: "", diagnostics:, type: evaluated, instance: binding.instance, target: binding.target)
    }
    if result.status == "argument" and argument_index < 0 {
      argument_index = result.index
      argument_type = result.argument_type
      argument_parameter = result.parameter_type
    }
  }
  if argument_index < 0 and unmodeled == candidates.len() {
    # A call whose declaration-interface parameters the shapes table cannot compare still checks its arguments as expressions and yields the single plain signature's result.
    if candidates.len() == 1 and candidates[0].type_parameters.is_empty() {
      if let declared = candidates[0].result {
        if let resolved = eval_type(declared, [], types, view.shapes, 0) {
          return OverloadOutcome(reason: "", diagnostics:, type: resolved)
        }
      }
    }
    return OverloadOutcome(reason: "Unsupported call to imported function", at: callee_span, diagnostics:)
  }
  if argument_index < 0 {
    let got = argument_types.len()
    let ranges: List[ArityRange] = collect {
      for signature in candidates {
        let range = entry_parameter_arity(signature.parameters)
        let excludes = got < range.minimum or (range.maximum >= 0 and got > range.maximum)
        yield range when excludes
      }
    }
    var minimum = ranges[0].minimum
    var maximum = ranges[0].maximum
    for range in ranges {
      if range.minimum < minimum { minimum = range.minimum }
      if range.maximum < 0 or maximum < 0 { maximum = -1 } else if range.maximum > maximum { maximum = range.maximum }
    }
    var message = f"Expected {minimum}-{maximum} arguments, but got {got}."
    if maximum < 0 { message = f"Expected at least {minimum} arguments, but got {got}." }
    if maximum >= 0 and minimum == maximum { message = f"Expected {minimum} arguments, but got {got}." }
    var at = callee_span
    if maximum >= 0 and got > maximum and maximum < argument_spans.len() { at = argument_spans[maximum] }
    let diagnostic = problem(view.file, at, "TS2554", message)
    return OverloadOutcome(reason: "", diagnostics: [@diagnostics, diagnostic])
  }
  var at = callee_span
  if argument_index >= 0 and argument_index < argument_spans.len() { at = argument_spans[argument_index] }
  if candidates.len() == 1 {
    var drop = true
    if argument_type == .NamedType(["null"], []) or argument_type == .NamedType(["undefined"], []) { drop = false }
    let message = f"Argument of type '{argument_display(argument_type, argument_parameter)}' is not assignable to parameter of type '{type_display(argument_parameter, drop, 0)}'."
    return OverloadOutcome(reason: "", diagnostics: [@diagnostics, problem(view.file, at, "TS2345", message)])
  }
  OverloadOutcome(reason: "", diagnostics: [@diagnostics, problem(view.file, at, "TS2769", "No overload matches this call.")])
}

pure check_candidate(signature: model.Signature, arguments: List[model.SignatureType], instance: InterfaceInstance, shapes: Shapes) -> CandidateCheck? {
  let none = model.NamedType(["any"], [])
  let parameters = [parameter for parameter in signature.parameters if parameter.kind != .ThisParameter]
  var minimum = 0
  var has_rest = false
  for parameter in parameters {
    if parameter.kind == .RestParameter { has_rest = true }
    if parameter.kind == .RequiredParameter { minimum += 1 }
  }
  var maximum = parameters.len()
  if has_rest { maximum = -1 }
  let got = arguments.len()
  if got < minimum or (maximum >= 0 and got > maximum) {
    return CandidateCheck(status: "count", index: -1, argument_type: none, parameter_type: none)
  }
  let type_parameter_names = [parameter.name for parameter in signature.type_parameters]
  var bindings: List[TypeBinding] = instance.bindings
  var inferred_at: Map[Int] = {}
  if !has_rest {
    for i in range(got) {
      let before = bindings.len()
      bindings = infer_named(parameters[i].target, arguments[i], type_parameter_names, bindings, instance.types, 0)
      for binding in bindings[before..bindings.len()] { inferred_at[binding.name] = i }
    }
  }
  for parameter in signature.type_parameters {
    if let constraint = parameter.constraint {
      guard let expected = eval_type(constraint, bindings, instance.types, shapes, 0) else { return null }
      for binding in bindings {
        if binding.name == parameter.name {
          guard let ok = is_assignable(binding.target, expected, shapes, 0) else { return null }
          if !ok {
            var index = 0
            if let Ok(at) = inferred_at.get(parameter.name) { index = at }
            return CandidateCheck(status: "argument", index:, argument_type: binding.target, parameter_type: expected)
          }
        }
      }
    }
  }
  for i in range(got) {
    break when parameters.is_empty()
    var index = i
    if index >= parameters.len() { index = parameters.len() - 1 }
    let parameter = parameters[index]
    guard let evaluated = eval_type(parameter.target, bindings, instance.types, shapes, 0) else { return null }
    var parameter_type = evaluated
    if parameter.kind == .OptionalParameter { parameter_type = make_union([parameter_type, .NamedType(["undefined"], [])]) }
    let comparable = normalize_object_type(interface_object_value(parameter_type, instance.types, 0) ?? parameter_type)
    let source_type = normalize_object_type(interface_object_value(arguments[i], instance.types, 0) ?? arguments[i])
    guard let ok = library_assignable(source_type, comparable, instance.types, shapes, 0) else { return null }
    if !ok { return CandidateCheck(status: "argument", index: i, argument_type: arguments[i], parameter_type:) }
  }
  CandidateCheck(status: "applicable", index: -1, argument_type: none, parameter_type: none)
}

pure argument_display(argument: model.SignatureType, parameter: model.SignatureType) -> Str {
  if let .LiteralTypeNode(literal) = argument {
    return type_display(argument, false, 0) when parameter == .NamedType(["never"], [])
    return literal_kind(literal)
  }
  type_display(argument, false, 0)
}

pure method_call(
  file: model.FileId,
  instance: InterfaceInstance,
  method: Str,
  arguments: List[model.ValueExpression],
  argument_spans: List[model.Span],
  handlers: Map[EntryFunction],
  shapes: Shapes,
) -> MethodOutcome {
  let signatures = collect {
    for member in instance.template.members {
      if let .MethodSignature(name, signature) = member {
        yield signature when name == method
      } else if let .OptionalMethod(name, signature) = member {
        yield signature when name == method
      }
    }
  }
  return MethodOutcome([], "unknown interface method") when signatures.is_empty()
  let argument_types = collect {
    for value in arguments {
      guard let kind = expression_type(value, handlers, 0) else { return MethodOutcome([], "unmodeled method call") }
      yield kind
    }
  }
  let candidates: List[CandidateCheck] = collect {
    for signature in signatures {
      guard let result = check_candidate(signature, argument_types, instance, shapes) else {
        return MethodOutcome([], "unmodeled method call")
      }
      return MethodOutcome([], "") when result.status == "applicable"
      yield result
    }
  }
  let failing = [candidate for candidate in candidates if candidate.status == "argument"]
  return MethodOutcome([], "unmodeled method call") when failing.is_empty()
  if let [candidate] = failing {
    return MethodOutcome([], "unmodeled method call") when candidate.index >= argument_spans.len()
    let {argument_type, parameter_type, ..} = candidate
    var drop = true
    if argument_type == .NamedType(["null"], []) or argument_type == .NamedType(["undefined"], []) { drop = false }
    let message = f"Argument of type '{argument_display(argument_type, parameter_type)}' is not assignable to parameter of type '{type_display(parameter_type, drop, 0)}'."
    return MethodOutcome([problem(file, argument_spans[candidate.index], "TS2345", message)], "")
  }
  let first = failing[0]
  return MethodOutcome([], "unmodeled method call") when first.index >= argument_spans.len()
  MethodOutcome([problem(file, argument_spans[first.index], "TS2769", "No overload matches this call.")], "")
}

pure entry_block(
  file: model.FileId,
  entry: model.Parsed,
  stmt: model.Statement,
  suite: model.Suite,
  instances: Map[InterfaceInstance],
  handlers: Map[EntryFunction],
  shapes: Shapes,
) -> MethodOutcome {
  let sites = [site for site in entry.calls if site.start >= stmt.span.start and site.end <= stmt.span.end]
  var next = 0
  var diagnostics: List[model.Diagnostic] = []
  for statement in suite.statements {
    if let .Evaluate(expression) = statement {
      if let .Apply(.PropertyAccess(.ReadName(binding_raw), method), call_arguments) = expression {
        let binding = model.plain_name(binding_raw)
        if let Ok(instance) = instances.get(binding) {
          return MethodOutcome(diagnostics, "unmodeled method call") when next >= sites.len()
          let site = sites[next]
          next += 1
          let outcome = method_call(file, instance, method, call_arguments, site.arguments, handlers, shapes)
          return MethodOutcome(diagnostics, outcome.reason) when outcome.reason != ""
          diagnostics += outcome.diagnostics
          continue
        }
      }
    }
    return MethodOutcome(diagnostics, "Unsupported statement in entry module")
  }
  MethodOutcome(diagnostics, "")
}

type AmbientCallableSet = {calls: List[DefaultSignature], members: Map[List[DefaultSignature]]}

enum ExportBinding { IdentityFunction, DefaultFunction(DefaultSignature), PrimitiveValue(Int), AmbientCallable(List[DefaultSignature]), AmbientObject(AmbientCallableSet), AmbientClass(model.ClassDeclaration), AmbientTyped(model.SignatureType), AmbientValue, TypeOnly }

# The entry check's view of its imports, library models and local bindings while a function body is walked.
type EntryEnv = {
  file: model.FileId,
  entry: model.Parsed,
  text: Str,
  objects: Map[AmbientCallableSet],
  overloads: Map[List[DefaultSignature]],
  functions: Map[Str],
  export_names: Map[Str],
  exports: Map[Map[ExportBinding]],
  types: Map[LibraryTypes],
  entry_types: LibraryTypes,
  scope: ModelScope,
  ids: Map[Int],
  shapes: Shapes,
  handlers: Map[EntryFunction],
  locals: Map[LocalBinding],
  ambient_values: List[Str] = [],
  ambient_typed: Map[model.SignatureType] = {},
  classes: Map[model.ClassDeclaration] = {},
  no_implicit_any: Bool = true,
  env: environment.Environment,
  declarations: environment_cache.Declarations,
}

type LocalBinding = {type: model.SignatureType, instance: InterfaceInstance? = null, wide: model.SignatureType? = null}

type ExprOutcome = {
  reason: Str,
  at: model.Span? = null,
  diagnostics: List[model.Diagnostic],
  type: model.SignatureType? = null,
  instance: InterfaceInstance? = null,
  ambient: AmbientCallableSet? = null,
  types: LibraryTypes? = null,
}

type BodyOutcome = {reason: Str, at: model.Span? = null, diagnostics: List[model.Diagnostic], env: EntryEnv}

type ArityRange = {minimum: Int, maximum: Int}

pure expr_type(target: model.SignatureType) -> ExprOutcome {
  ExprOutcome(reason: "", diagnostics: [], type: target)
}

pure with_locals(view: EntryEnv, locals: Map[LocalBinding]) -> EntryEnv {
  EntryEnv(
    file: view.file, entry: view.entry, text: view.text, objects: view.objects, overloads: view.overloads,
    functions: view.functions, export_names: view.export_names, exports: view.exports, types: view.types,
    entry_types: view.entry_types, scope: view.scope, ids: view.ids, shapes: view.shapes, handlers: view.handlers, locals:, ambient_values: view.ambient_values, ambient_typed: view.ambient_typed, classes: view.classes, env: view.env,
    declarations: view.declarations, no_implicit_any: view.no_implicit_any,
  )
}

# The call site recorded for a call whose arguments sit inside the given span after the callee token.
pure entry_span_site(entry: model.Parsed, span: model.Span, callee_span: model.Span) -> model.CallSite? {
  var chosen: model.CallSite? = null
  for site in [@entry.calls, @entry.body_calls] {
    continue unless site.start >= callee_span.end and site.end <= span.end
    if let current = chosen {
      if site.start < current.start { chosen = site }
    } else {
      chosen = site
    }
  }
  chosen
}

pure call_argument_spans(view: EntryEnv, span: model.Span, callee_span: model.Span) -> List[model.Span] {
  if let site = entry_span_site(view.entry, span, callee_span) { return site.arguments }
  []
}

pure function_value_type(function: model.FunctionValue) -> model.SignatureType {
  handler_type(EntryFunction(parameters: binding_parameters(function.parameters), result: function.result))
}

pure target_has_literal_kind(target: model.SignatureType, kind: Str) -> Bool {
  if let .LiteralTypeNode(literal) = target { return literal_kind(literal) == kind }
  if let .UnionType(parts) = target {
    for part in parts {
      return true when target_has_literal_kind(part, kind)
    }
  }
  false
}

pure assignment_display(value: model.SignatureType, target: model.SignatureType) -> Str {
  if let .LiteralTypeNode(literal) = value {
    if target == .NamedType(["never"], []) or target_has_literal_kind(target, literal_kind(literal)) { return type_display(value, false, 0) }
    return literal_kind(literal)
  }
  type_display(value, false, 0)
}

pure widen_stored(value: model.SignatureType) -> model.SignatureType {
  if let .LiteralTypeNode(literal) = value { return .NamedType([literal_kind(literal)], []) }
  if let .UnionType(parts) = value { return make_union([widen_stored(part) for part in parts]) }
  if let .ArrayType(inner) = value { return .ArrayType(widen_stored(inner)) }
  if let .ObjectType(members) = value {
    let mapped: List[model.InterfaceMember] = collect {
      for member in members {
        if let .TypedProperty(name, optional, field) = member { yield .TypedProperty(name, optional, widen_stored(field)) }
        if let .TypedIndex(name, key, field) = member { yield .TypedIndex(name, key, widen_stored(field)) }
      }
    }
    return .ObjectType(mapped)
  }
  value
}

pure widened_type(value: model.SignatureType) -> model.SignatureType {
  if let .LiteralTypeNode(literal) = value { return .NamedType([literal_kind(literal)], []) }
  if let .UnionType(parts) = value {
    var items: List[model.SignatureType] = []
    for part in parts {
      let widened = widened_type(part)
      if widened not in items { items += [widened] }
    }
    return make_union(items)
  }
  value
}

pure entry_parameter_arity(parameters: List[DefaultParameter]) -> ArityRange {
  var minimum = 0
  var has_rest = false
  var rest_bounded = false
  var rest_open = false
  var rest_count = 0
  for parameter in parameters {
    if parameter.rest {
      has_rest = true
      if let .TupleType(elements) = parameter.target {
        rest_bounded = true
        rest_count = elements.len()
        for element in elements {
          if element.marker == .RestElement { rest_open = true } else if element.marker != .OptionalElement { minimum += 1 }
        }
      }
      continue
    }
    if ! parameter.optional { minimum += 1 }
  }
  var maximum = parameters.len()
  if has_rest { maximum = -1 }
  if has_rest and rest_bounded and !rest_open { maximum = parameters.len() - 1 + rest_count }
  ArityRange(minimum:, maximum:)
}

pure arity_problem(file: model.FileId, callee_at: model.Span, argument_spans: List[model.Span], bounds: ArityRange, got: Int) -> model.Diagnostic {
  var span = callee_at
  if bounds.maximum >= 0 and got > bounds.maximum and bounds.maximum < argument_spans.len() { span = argument_spans[bounds.maximum] }
  var message = f"Expected {bounds.minimum}-{bounds.maximum} arguments, but got {got}."
  if bounds.maximum < 0 { message = f"Expected at least {bounds.minimum} arguments, but got {got}." }
  if bounds.maximum >= 0 and bounds.minimum == bounds.maximum { message = f"Expected {bounds.minimum} arguments, but got {got}." }
  problem(file, span, "TS2554", message)
}

# The type of one interface member under the instance's bindings, through inherited bases with their own parameters bound from the base arguments.
pure interface_member_type(instance: InterfaceInstance, name: Str, depth: Int) -> model.SignatureType? {
  return null when depth > 8
  for member in instance.template.members {
    if let .TypedProperty(field, optional, target) = member {
      if field == name {
        let value = substitute_bindings(target, instance.bindings)
        return make_union([value, .NamedType(["undefined"], [])]) when optional
        return value
      }
    } else if let .RequiredProperty(property) = member {
      return substitute_bindings(typeref_type(property.target), instance.bindings) when property.name == name
    } else if let .OptionalProperty(property) = member {
      if property.name == name {
        return make_union([substitute_bindings(typeref_type(property.target), instance.bindings), .NamedType(["undefined"], [])])
      }
    } else if let .MethodSignature(method, signature) = member {
      return method_function_type(signature, instance) when method == name
    } else if let .OptionalMethod(method, signature) = member {
      if method == name {
        return make_union([method_function_type(signature, instance), .NamedType(["undefined"], [])])
      }
    } else if let .Accessor(field, getter, signature) = member {
      if field == name {
        return substitute_bindings(signature.result, instance.bindings) when getter
        if !signature.parameters.is_empty() {
          return substitute_bindings(signature.parameters[0].target, instance.bindings)
        }
      }
    }
  }
  for base in instance.template.bases {
    if let .NamedType(path, arguments) = base {
      continue unless path.len() == 1
      if let Ok(parent) = instance.types.interfaces.get(path[0]) {
        var bindings: List[TypeBinding] = []
        for i in range(parent.parameters.len()) {
          if i < arguments.len() {
            bindings += [TypeBinding(parent.parameters[i].name, substitute_bindings(arguments[i], instance.bindings))]
          } else if let fallback = parent.parameters[i].fallback {
            bindings += [TypeBinding(parent.parameters[i].name, substitute_bindings(fallback, bindings))]
          } else {
            bindings += [TypeBinding(parent.parameters[i].name, .NamedType(["unknown"], []))]
          }
        }
        let inherited = InterfaceInstance(declaration: path[0], bindings:, template: parent, types: instance.types)
        let found = interface_member_type(inherited, name, depth + 1)
        return found when found != null
      }
    }
  }
  null
}

pure ambient_display(shape: AmbientCallableSet) -> Str {
  let parts: List[Str] = collect {
    for signature in shape.calls {
      let inputs = [f"{parameter.name}: {type_display(parameter.target, false, 0)}" for parameter in signature.parameters]
      var result = "any"
      if let known = signature.result { result = type_display(known, false, 0) }
      yield f"({inputs.join(", ")}): {result}"
    }
    for {key: name, value: signatures} in shape.members {
      for signature in signatures {
        let inputs = [f"{parameter.name}: {type_display(parameter.target, false, 0)}" for parameter in signature.parameters]
        var result = "any"
        if let known = signature.result { result = type_display(known, false, 0) }
        yield f"{name}({inputs.join(", ")}): {result}"
      }
    }
  }
  "{ " + parts.join("; ") + "; }"
}

pure instance_display(instance: InterfaceInstance) -> Str {
  return instance.declaration when instance.bindings.is_empty()
  let parts = [type_display(binding.target, false, 0) for binding in instance.bindings]
  instance.declaration + "<" + parts.join(", ") + ">"
}

# The call signatures of same-named methods on an interface instance, including inherited ones, as DefaultSignatures for overload resolution.
pure instance_method_signatures(instance: InterfaceInstance, name: Str, depth: Int) -> List[DefaultSignature] {
  return [] when depth > 8
  var found: List[DefaultSignature] = []
  for member in instance.template.members {
    if let .MethodSignature(method, signature) = member {
      if method == name { found += [instance_signature(signature, instance.bindings)] }
    } else if let .OptionalMethod(method, signature) = member {
      if method == name { found += [instance_signature(signature, instance.bindings)] }
    }
  }
  for base in instance.template.bases {
    if let .NamedType(path, arguments) = base {
      continue unless path.len() == 1
      if let Ok(parent) = instance.types.interfaces.get(path[0]) {
        let bindings = collect {
          for i in range(arguments.len()) {
            break when i >= parent.parameters.len()
            yield TypeBinding(parent.parameters[i].name, substitute_bindings(arguments[i], instance.bindings))
          }
        }
        let inherited = InterfaceInstance(declaration: path[0], bindings:, template: parent, types: instance.types)
        found += instance_method_signatures(inherited, name, depth + 1)
      }
    }
  }
  found
}

pure method_function_type(signature: model.Signature, instance: InterfaceInstance) -> model.SignatureType {
  let parameters: List[model.Parameter] = collect {
    for parameter in signature.parameters {
      continue when parameter.kind == .ThisParameter
      yield model.Parameter(parameter.name, parameter.kind, substitute_bindings(parameter.target, instance.bindings))
    }
  }
  var result = substitute_bindings(signature.result, instance.bindings)
  if result is .ThisType {
    let targets = [binding.target for binding in instance.bindings]
    let self: model.SignatureType = .NamedType([instance.declaration], targets)
    result = self
  }
  let type_parameters: List[model.TypeParameter] = collect {
    for parameter in signature.type_parameters {
      var constraint: model.SignatureType? = null
      if let bound = parameter.constraint { constraint = substitute_bindings(bound, instance.bindings) }
      var fallback: model.SignatureType? = null
      if let given = parameter.fallback { fallback = substitute_bindings(given, instance.bindings) }
      yield model.TypeParameter(name: parameter.name, constraint:, fallback:, modifiers: parameter.modifiers)
    }
  }
  (.FunctionType(type_parameters, parameters, result))
}

pure chained_instance(types: LibraryTypes, ids: Map[Int], result: model.SignatureType?) -> InterfaceInstance? {
  guard let known = result else { return null }
  let binding = binding_of_type(known, types, ids, 0)
  return null when binding.reason != ""
  binding.instance
}

pure instance_signature(signature: model.Signature, bindings: List[TypeBinding]) -> DefaultSignature {
  let parameters: List[DefaultParameter] = collect {
    for parameter in signature.parameters {
      continue when parameter.kind == .ThisParameter
      let optional = parameter.kind == .OptionalParameter or parameter.kind == .RestParameter
      yield DefaultParameter(name: parameter.name, optional:, rest: parameter.kind == .RestParameter, target: substitute_bindings(parameter.target, bindings))
    }
  }
  DefaultSignature(type_parameters: signature.type_parameters, parameters:, result: substitute_bindings(signature.result, bindings))
}

# The call signatures of an interface instance, including those inherited from its bases with the instance's bindings substituted.
pure instance_call_signatures(instance: InterfaceInstance, depth: Int) -> List[DefaultSignature] {
  return [] when depth > 8
  var found: List[DefaultSignature] = []
  for member in instance.template.members {
    if let .CallSignature(signature) = member {
      found += [instance_signature(signature, instance.bindings)]
    }
  }
  for base in instance.template.bases {
    if let .NamedType(path, arguments) = base {
      continue unless path.len() == 1
      if let Ok(parent) = instance.types.interfaces.get(path[0]) {
        let bindings = collect {
          for i in range(arguments.len()) {
            break when i >= parent.parameters.len()
            yield TypeBinding(parent.parameters[i].name, substitute_bindings(arguments[i], instance.bindings))
          }
        }
        let inherited = InterfaceInstance(declaration: path[0], bindings:, template: parent, types: instance.types)
        found += instance_call_signatures(inherited, depth + 1)
      }
    }
  }
  found
}

pure missing_property(file: model.FileId, at: model.Span, member: Str, shown: Str) -> model.Diagnostic {
  problem(file, at, "TS2339", f"Property '{member}' does not exist on type '{shown}'.")
}

# The members of an array type the checker models: `length` and the mutating and searching methods over its element type.
pure array_member_type(item: model.SignatureType, member: Str) -> model.SignatureType? {
  return .NamedType(["number"], []) when member == "length"
  let rest = model.Parameter("items", .RestParameter, .ArrayType(item))
  let value = model.Parameter("value", .RequiredParameter, item)
  let from = model.Parameter("fromIndex", .OptionalParameter, .NamedType(["number"], []))
  let number: model.SignatureType = .NamedType(["number"], [])
  let boolean: model.SignatureType = .NamedType(["boolean"], [])
  let string: model.SignatureType = .NamedType(["string"], [])
  return .FunctionType([], [rest], number) when member == "push" or member == "unshift"
  if member == "pop" or member == "shift" { return .FunctionType([], [], make_union([item, .NamedType(["undefined"], [])])) }
  if member == "indexOf" or member == "lastIndexOf" { return .FunctionType([], [value, from], number) }
  return .FunctionType([], [value, from], boolean) when member == "includes"
  if member == "join" {
    let separator = model.Parameter("separator", .OptionalParameter, string)
    return .FunctionType([], [separator], string)
  }
  return .FunctionType([], [rest], .ArrayType(item)) when member == "concat"
  if member == "slice" {
    let start = model.Parameter("start", .OptionalParameter, number)
    let end = model.Parameter("end", .OptionalParameter, number)
    return .FunctionType([], [start, end], .ArrayType(item))
  }
  let any: model.SignatureType = .NamedType(["any"], [])
  let index = model.Parameter("index", .OptionalParameter, number)
  let array = model.Parameter("array", .OptionalParameter, .ArrayType(item))
  let this_arg = model.Parameter("thisArg", .OptionalParameter, any)
  if member == "map" {
    let callback = model.Parameter("callbackfn", .RequiredParameter, .FunctionType([], [value, index, array], any))
    return .FunctionType([], [callback, this_arg], .ArrayType(any))
  }
  if member == "some" or member == "every" {
    let callback = model.Parameter("predicate", .RequiredParameter, .FunctionType([], [value, index, array], boolean))
    return .FunctionType([], [callback, this_arg], boolean)
  }
  null
}

# The names of types a signature type mentions, for collecting the templates a global member lookup can reach.
pure heads_in_type(target: model.SignatureType, names0: List[Str]) -> List[Str] {
  var names = names0
  if let .NamedType(path, arguments) = target {
    if path.len() == 1 and path[0] not in names { names += [path[0]] }
    for argument in arguments { names = heads_in_type(argument, names) }
    return names
  }
  if let .UnionType(parts) = target {
    for part in parts { names = heads_in_type(part, names) }
    return names
  }
  if let .IntersectionType(parts) = target {
    for part in parts { names = heads_in_type(part, names) }
    return names
  }
  if let .ParenthesizedType(inner) = target { return heads_in_type(inner, names) }
  if let .ArrayType(inner) = target { return heads_in_type(inner, names) }
  if let .ReadonlyType(inner) = target { return heads_in_type(inner, names) }
  if let .KeyOf(inner) = target { return heads_in_type(inner, names) }
  if let .IndexedAccess(base, index) = target {
    names = heads_in_type(base, names)
    return heads_in_type(index, names)
  }
  if let .FunctionType(_, parameters, result) = target {
    for parameter in parameters { names = heads_in_type(parameter.target, names) }
    return heads_in_type(result, names)
  }
  if let .ConstructorType(_, parameters, result, _) = target {
    for parameter in parameters { names = heads_in_type(parameter.target, names) }
    return heads_in_type(result, names)
  }
  if let .ObjectType(members) = target { return heads_in_members(members, names) }
  if let .TupleType(elements) = target {
    for element in elements { names = heads_in_type(element.target, names) }
    return names
  }
  if let .ConditionalType(subject, against, yes, no) = target {
    names = heads_in_type(subject, names)
    names = heads_in_type(against, names)
    names = heads_in_type(yes, names)
    return heads_in_type(no, names)
  }
  if let .MappedType(mapping) = target {
    names = heads_in_type(mapping.keys, names)
    if let body = mapping.target { names = heads_in_type(body, names) }
    if let rename = mapping.rename { names = heads_in_type(rename, names) }
    return names
  }
  if let .TemplateType(_, spans) = target {
    for span in spans { names = heads_in_type(span.target, names) }
    return names
  }
  if let .TypeQuery(_, arguments) = target {
    for argument in arguments { names = heads_in_type(argument, names) }
    return names
  }
  if let .TypeOfImport(_, _, arguments) = target {
    for argument in arguments { names = heads_in_type(argument, names) }
    return names
  }
  if let .ImportedType(_, _, arguments) = target {
    for argument in arguments { names = heads_in_type(argument, names) }
    return names
  }
  if let .InferType(_, constraint) = target { if let bound = constraint { return heads_in_type(bound, names) } return names }
  if let .TypePredicate(_, inner) = target { return heads_in_type(inner, names) }
  if let .Assertion(_, inner) = target { if let bound = inner { return heads_in_type(bound, names) } return names }
  names
}

pure heads_in_signature(signature: model.Signature, names0: List[Str]) -> List[Str] {
  var names = names0
  for parameter in signature.type_parameters {
    if let constraint = parameter.constraint { names = heads_in_type(constraint, names) }
    if let fallback = parameter.fallback { names = heads_in_type(fallback, names) }
  }
  for parameter in signature.parameters { names = heads_in_type(parameter.target, names) }
  heads_in_type(signature.result, names)
}

pure heads_in_members(members: List[model.InterfaceMember], names0: List[Str]) -> List[Str] {
  var names = names0
  for member in members {
    if let .RequiredProperty(property) = member { names = heads_in_type(typeref_type(property.target), names); continue }
    if let .OptionalProperty(property) = member { names = heads_in_type(typeref_type(property.target), names); continue }
    if let .TypedProperty(_, _, target) = member { names = heads_in_type(target, names); continue }
    if let .MethodSignature(_, signature) = member { names = heads_in_signature(signature, names); continue }
    if let .OptionalMethod(_, signature) = member { names = heads_in_signature(signature, names); continue }
    if let .CallSignature(signature) = member { names = heads_in_signature(signature, names); continue }
    if let .ConstructSignature(signature) = member { names = heads_in_signature(signature, names); continue }
    if let .Accessor(_, _, signature) = member { names = heads_in_signature(signature, names); continue }
    if let .ComputedMethod(_, _, signature) = member { names = heads_in_signature(signature, names); continue }
    if let .ComputedProperty(_, _, target) = member { names = heads_in_type(target, names); continue }
    if let .TypedIndex(_, key, target) = member {
      names = heads_in_type(key, names)
      names = heads_in_type(target, names)
      continue
    }
    if let .IndexMember(_) = member { continue }
    if let .LiteralProperty(_, _, _) = member { continue }
    if let .ReadonlyMember(inner) = member { names = heads_in_members([inner], names); continue }
  }
  names
}

# A declared member with its readonly modifier stripped, since member lookup resolves plain properties.
pure plain_member(member: model.InterfaceMember) -> model.InterfaceMember {
  if let .ReadonlyMember(inner) = member { return inner }
  member
}

# A root declaration interface merges with a library interface of the same name, keeping the library parameters, bases and members.
pure merged_root_template(decls: environment_cache.Declarations, name: Str, addition: model.InterfaceTemplate) -> model.InterfaceTemplate {
  if let existing = environment_cache.interface_named(decls, name) {
    let base = plain_template(existing)
    return model.InterfaceTemplate(exported: base.exported, parameters: base.parameters, bases: base.bases, members: [@base.members, @addition.members])
  }
  addition
}

pure plain_template(template: model.InterfaceTemplate) -> model.InterfaceTemplate {
  model.InterfaceTemplate(exported: template.exported, parameters: template.parameters, bases: template.bases, members: [plain_member(member) for member in template.members])
}

# The declaration library reachable from these global names: their templates and aliases decoded from the declarations index, following base interfaces and the names their members mention.
pure global_library(decls: environment_cache.Declarations, roots: List[Str]) -> LibraryTypes {
  return LibraryTypes(interfaces: {}, aliases: {}) when decls.files.is_empty()
  var interfaces: Map[model.InterfaceTemplate] = {}
  var aliases: Map[model.AliasDeclaration] = {}
  var seen: Set[Str] = set.empty()
  var pending = roots
  while !pending.is_empty() and seen.len() < 192 {
    let name = pending[0]
    pending = pending[1..]
    continue when name in seen
    seen = seen.add(name)
    if let template = environment_cache.interface_named(decls, name) {
      interfaces[name] = plain_template(template)
      var next = []
      for base in template.bases { next = heads_in_type(base, next) }
      next = heads_in_members(template.members, next)
      for head in next { if head not in seen and head not in pending { pending += [head] } }
      continue
    }
    if let alias = environment_cache.alias_named(decls, name) {
      aliases[name] = alias
      var next = []
      for parameter in alias.type_parameters {
        if let constraint = parameter.constraint { next = heads_in_type(constraint, next) }
        if let fallback = parameter.fallback { next = heads_in_type(fallback, next) }
      }
      next = heads_in_type(alias.target, next)
      for head in next { if head not in seen and head not in pending { pending += [head] } }
    }
  }
  LibraryTypes(interfaces:, aliases:)
}

# The interface instance of a global declared type under a name with its type arguments bound; null when the declarations do not name it or too many arguments are given.
pure global_instance(view: EntryEnv, name: Str, arguments: List[model.SignatureType]) -> InterfaceInstance? {
  return null when view.declarations.files.is_empty()
  guard let template = environment_cache.interface_named(view.declarations, name) else { return null }
  return null when arguments.len() > template.parameters.len()
  let flattened = plain_template(template)
  let bindings: List[TypeBinding] = collect {
    for i in range(template.parameters.len()) {
      guard i >= arguments.len() else {
        yield TypeBinding(template.parameters[i].name, arguments[i])
        continue
      }
      if let fallback = template.parameters[i].fallback {
        yield TypeBinding(template.parameters[i].name, fallback)
        continue
      }
      yield TypeBinding(template.parameters[i].name, .NamedType(["unknown"], []))
    }
  }
  InterfaceInstance(declaration: name, bindings:, template: flattened, types: global_library(view.declarations, [name]))
}

# The interface that declares the members of a primitive type: its wrapper interface name, or the name itself when it is not a primitive.
pure global_type_name(name: Str, arguments: List[model.SignatureType]) -> Str {
  return "String" when name == "string" and arguments.is_empty()
  return "Number" when name == "number" and arguments.is_empty()
  return "Boolean" when name == "boolean" and arguments.is_empty()
  return "Symbol" when name == "symbol" and arguments.is_empty()
  return "BigInt" when name == "bigint" and arguments.is_empty()
  name
}

# The members of a declaration-backed global interface: resolution through the template, else a missing-property diagnostic naming the receiver type as written.
pure global_member(view: EntryEnv, receiver: ExprOutcome, instance: InterfaceInstance, member: Str, span: model.Span, shown: model.SignatureType) -> ExprOutcome {
  if let value = interface_member_type(instance, member, 0) {
    # A member whose written type names a library alias resolves through the instance's declaration closure.
    let resolved = eval_type(value, [], instance.types, view.shapes, 0) ?? value
    return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: resolved, types: instance.types)
  }
  if callable_instance(instance, 0) {
    if let known = function_member_type(member) {
      return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: known, types: instance.types)
    }
  }
  let at = name_token(view.text, span, "", member, false) ?? span
  let diagnostic = missing_property(view.file, at, member, type_display(shown, false, 0))
  ExprOutcome(reason: "", diagnostics: [@receiver.diagnostics, diagnostic], type: .NamedType(["any"], []))
}

# Whether the declarations name the interface backing a primitive's or array's members.
pure global_instance_or_none(view: EntryEnv, name: Str, arguments: List[model.SignatureType]) -> InterfaceInstance? {
  global_instance(view, name, arguments)
}

# The declaration-backed interface instance for a receiver type whose members come from a global template: arrays, wrapper primitives, literals and declared global interfaces.
pure global_receiver_instance(view: EntryEnv, target_type: model.SignatureType?) -> InterfaceInstance? {
  guard let target = target_type else { return null }
  if let .ArrayType(item) = target { return global_instance_or_none(view, "Array", [item]) }
  if let .IntersectionType(parts) = target {
    for part in parts {
      if let found = global_receiver_instance(view, part) { return found }
    }
    return null
  }
  if let .NamedType(path, arguments) = target {
    if path.len() == 1 { return global_instance_or_none(view, global_type_name(path[0], arguments), arguments) }
  }
  if let .LiteralTypeNode(literal) = target {
    return global_instance_or_none(view, global_type_name(literal_kind(literal), []), [])
  }
  null
}

# The interface instance of a declared global value under a name: its declared type when that is a named interface, with any type arguments bound.
pure declared_instance(view: EntryEnv, name: Str) -> InterfaceInstance? {
  guard let target = environment_cache.value_named(view.declarations, name) else { return null }
  if let .NamedType(path, arguments) = target {
    return null unless path.len() == 1
    return global_instance(view, path[0], arguments)
  }
  null
}

# The call signatures of a global function declared in the declaration library, in declaration order; empty for other names.
pure declared_function_signatures(view: EntryEnv, name: Str) -> List[DefaultSignature] {
  collect {
    for target in environment_cache.value_types(view.declarations, name) {
      if let .FunctionType(type_parameters, parameters, result) = target {
        let mapped = collect {
          for parameter in parameters {
            continue when parameter.kind == .ThisParameter
            let optional = parameter.kind == .OptionalParameter or parameter.kind == .RestParameter
            yield DefaultParameter(name: parameter.name, optional:, rest: parameter.kind == .RestParameter, target: parameter.target)
          }
        }
        yield DefaultSignature(type_parameters:, parameters: mapped, result:)
      }
    }
  }
}

# The declaration library reachable from declared function signatures: the templates and aliases their type parameters, parameters and results name.
pure declared_function_types(view: EntryEnv, signatures: List[DefaultSignature]) -> LibraryTypes {
  var roots = []
  for signature in signatures {
    for parameter in signature.type_parameters {
      if let constraint = parameter.constraint { roots = heads_in_type(constraint, roots) }
      if let fallback = parameter.fallback { roots = heads_in_type(fallback, roots) }
    }
    for parameter in signature.parameters { roots = heads_in_type(parameter.target, roots) }
    if let result = signature.result { roots = heads_in_type(result, roots) }
  }
  global_library(view.declarations, roots)
}

# The construct signatures of an interface instance, including those inherited from its bases.
pure instance_construct_signatures(instance: InterfaceInstance, depth: Int) -> List[DefaultSignature] {
  return [] when depth > 8
  var found: List[DefaultSignature] = []
  for member in instance.template.members {
    if let .ConstructSignature(signature) = member {
      found += [instance_signature(signature, instance.bindings)]
    }
  }
  for base in instance.template.bases {
    if let .NamedType(path, arguments) = base {
      continue unless path.len() == 1
      if let Ok(parent) = instance.types.interfaces.get(path[0]) {
        let bindings = collect {
          for i in range(arguments.len()) {
            break when i >= parent.parameters.len()
            yield TypeBinding(parent.parameters[i].name, substitute_bindings(arguments[i], instance.bindings))
          }
        }
        let inherited = InterfaceInstance(declaration: path[0], bindings:, template: parent, types: instance.types)
        found += instance_construct_signatures(inherited, depth + 1)
      }
    }
  }
  found
}

# Check a call to a function type: generic signatures resolve through the overload path with type arguments inferred from the arguments, plain signatures check arity and arguments directly.
pure entry_function_call(view: EntryEnv, function_type: model.SignatureType, callee_at: model.Span, arguments: List[model.ValueExpression], argument_spans: List[model.Span], span: model.Span, depth: Int) -> ExprOutcome {
  if let .FunctionType(type_parameters, parameters, result) = function_type {
    if !type_parameters.is_empty() and !view.declarations.files.is_empty() {
      let signature = DefaultSignature(type_parameters:, parameters: signature_parameters(parameters), result:)
      let outcome = entry_overload_call(view, callee_at, [signature], LibraryTypes(interfaces: {}, aliases: {}), arguments, argument_spans, [], span, depth + 1)
      if outcome.reason != "" {
        var at = callee_at
        if let given = outcome.at { at = given }
        return ExprOutcome(reason: outcome.reason, at:, diagnostics: outcome.diagnostics)
      }
      return ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: outcome.type, instance: outcome.instance)
    }
  }
  entry_function_check(view, function_type, callee_at, arguments, argument_spans, span, depth + 1)
}

# The outcome of reading one property of an expression: a member's type, a missing-member diagnostic, or an unmodeled receiver.
pure entry_member(view: EntryEnv, receiver: ExprOutcome, member: Str, span: model.Span) -> ExprOutcome {
  return receiver when receiver.reason != ""
  if let instance = receiver.instance {
    if let value = interface_member_type(instance, member, 0) {
      return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: value, types: instance.types)
    }
    if callable_instance(instance, 0) {
      if let known = function_member_type(member) {
        return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: known, types: instance.types)
      }
    }
    let at = name_token(view.text, span, "", member, false) ?? span
    let diagnostic = missing_property(view.file, at, member, instance_display(instance))
    return ExprOutcome(reason: "", diagnostics: [@receiver.diagnostics, diagnostic], type: .NamedType(["any"], []))
  }
  if let target = receiver.type {
    # A template literal type is a string subtype: its members are the string members.
    if let .TemplateType(_, _) = target {
      return entry_member(view, ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: .NamedType(["string"], [])), member, span)
    }
    if let .ObjectType(members) = normalize_object_type(target) {
      for item in members {
        if let .LiteralProperty(name, optional, literal) = item {
          if name == member {
            let field: model.SignatureType = .LiteralTypeNode(literal)
            var value = field
            if optional { value = make_union([field, .NamedType(["undefined"], [])]) }
            return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: value)
          }
        }
        if let .TypedProperty(name, optional, field) = item {
          if name == member {
            var value = field
            if optional { value = make_union([field, .NamedType(["undefined"], [])]) }
            return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: value)
          }
        }
        if let .RequiredProperty(property) = item {
          if property.name == member { return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: typeref_type(property.target)) }
        }
        if let .OptionalProperty(property) = item {
          if property.name == member {
            return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: make_union([typeref_type(property.target), .NamedType(["undefined"], [])]))
          }
        }
        if let .MethodSignature(name, signature) = item {
          if name == member {
            return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: .FunctionType(signature.type_parameters, signature.parameters, signature.result))
          }
        }
        if let .OptionalMethod(name, signature) = item {
          if name == member {
            let method: model.SignatureType = .FunctionType(signature.type_parameters, signature.parameters, signature.result)
            return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: make_union([method, .NamedType(["undefined"], [])]))
          }
        }
      }
      for item in members {
        if let .TypedIndex(_, key_type, field) = item {
          if signature_word(key_type) == "string" {
            return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: field)
          }
        }
      }
      let at = name_token(view.text, span, "", member, false) ?? span
      let diagnostic = missing_property(view.file, at, member, type_display(target, false, 0))
      return ExprOutcome(reason: "", diagnostics: [@receiver.diagnostics, diagnostic], type: .NamedType(["any"], []))
    }
    if target == .NamedType(["any"], []) { return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: target) }
    if let .LiteralTypeNode(literal) = target {
      if !view.declarations.files.is_empty() {
        if let instance = global_instance_or_none(view, global_type_name(literal_kind(literal), []), []) {
          return global_member(view, receiver, instance, member, span, target)
        }
      }
    }
    if let .ArrayType(item) = target {
      if let instance = global_instance_or_none(view, "Array", [item]) {
        return global_member(view, receiver, instance, member, span, target)
      }
      if let known = array_member_type(item, member) {
        return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: known)
      }
      return ExprOutcome(reason: "entry expression", at: receiver.at, diagnostics: receiver.diagnostics)
    }
    if let .FunctionType(_, _, _) = target {
      if let known = function_member_type(member) {
        return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: known)
      }
      let at = name_token(view.text, span, "", member, false) ?? span
      let diagnostic = missing_property(view.file, at, member, type_display(target, false, 0))
      return ExprOutcome(reason: "", diagnostics: [@receiver.diagnostics, diagnostic], type: .NamedType(["any"], []))
    }
    if let .NamedType(path, arguments) = target {
      if path.len() == 1 {
        let expanded_member = expand_annotation(view, target)
        if expanded_member != target {
          return entry_member(view, ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: expanded_member, types: receiver.types), member, span)
        }
      }
      if path.len() == 1 and path[0] == "never" and arguments.is_empty() {
        return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: target)
      }
      if path.len() == 1 {
        let declared = global_type_name(path[0], arguments)
        if let instance = global_instance_or_none(view, declared, arguments) {
          return global_member(view, receiver, instance, member, span, target)
        }
      }
      if path.len() == 1 and arguments.is_empty() {
        if let known = primitive_member_type(path[0], member) {
          return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: known)
        }
        if path[0] in ["number", "string", "boolean", "symbol", "bigint"] {
          let at = name_token(view.text, span, "", member, false) ?? span
          let diagnostic = missing_property(view.file, at, member, path[0])
          return ExprOutcome(reason: "", diagnostics: [@receiver.diagnostics, diagnostic], type: .NamedType(["any"], []))
        }
      }
      if path.len() == 1 and path[0] == "Promise" {
        let any: model.SignatureType = .NamedType(["any"], [])
        let promise: model.SignatureType = .NamedType(["Promise"], [any])
        let callback = model.Parameter("onfulfilled", .OptionalParameter, .FunctionType([], [model.Parameter("value", .RequiredParameter, any)], any))
        let rejected = model.Parameter("onrejected", .OptionalParameter, .FunctionType([], [model.Parameter("reason", .RequiredParameter, any)], any))
        if member == "then" { return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: .FunctionType([], [callback, rejected], promise)) }
        if member == "catch" { return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: .FunctionType([], [rejected], promise)) }
        if member == "finally" {
          let callback_finally = model.Parameter("onfinally", .OptionalParameter, .FunctionType([], [], any))
          return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: .FunctionType([], [callback_finally], promise))
        }
      }
      if path.len() == 1 {
        for {key: _, value: types} in view.types {
          if let Ok(template) = types.interfaces.get(path[0]) {
            let instance = InterfaceInstance(declaration: path[0], bindings: [], template: plain_template(template), types:)
            return global_member(view, receiver, instance, member, span, target)
          }
          if let Ok(alias) = types.aliases.get(path[0]) {
            if alias.type_parameters.is_empty() {
              if let evaluated = eval_type(alias.target, [], types, view.shapes, 0) {
                return entry_member(view, ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: evaluated, types:), member, span) when evaluated != target
              }
              let at = name_token(view.text, span, "", member, false) ?? span
              return ExprOutcome(reason: f"unresolved alias '{path[0]}'", at:, diagnostics: receiver.diagnostics)
            }
          }
        }
      }
      if path.len() == 1 and !view.declarations.files.is_empty() {
        if let _ = environment_cache.alias_named(view.declarations, path[0]) {
          var roots = [path[0]]
          for argument in arguments { roots = heads_in_type(argument, roots) }
          let types = global_library(view.declarations, roots)
          if let evaluated = eval_type(target, [], types, view.shapes, 0) {
            return entry_member(view, ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: evaluated, types:), member, span) when evaluated != target
          }
          let at = name_token(view.text, span, "", member, false) ?? span
          return ExprOutcome(reason: f"unresolved global type alias '{path[0]}'", at:, diagnostics: receiver.diagnostics)
        }
        if environment.type_known(view.env, path[0]) {
          let at = name_token(view.text, span, "", member, false) ?? span
          return ExprOutcome(reason: f"unresolved global type '{path[0]}'", at:, diagnostics: receiver.diagnostics)
        }
      }
      if path.len() == 1 and environment.type_known(view.env, path[0]) {
        # Without a declaration index the declared global types are opaque names (the no-lib fixture declares them without members).
        return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: .NamedType(["any"], []))
      }
    }
    if let .UnionType(parts) = target {
      let found: List[model.SignatureType] = collect {
        for part in parts {
          if part == .NamedType(["any"], []) { return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: part) }
          continue when nullable_part(part)
          let one = entry_member(view, ExprOutcome(reason: "", diagnostics: [], type: part), member, span)
          if one.reason != "" { return ExprOutcome(reason: "entry expression", at: receiver.at, diagnostics: receiver.diagnostics) }
          guard let value = one.type else { return ExprOutcome(reason: "entry expression", at: receiver.at, diagnostics: receiver.diagnostics) }
          yield value
        }
      }
      return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: make_union(found))
    }
    if let .IntersectionType(parts) = target {
      for part in parts {
        let one = entry_member(view, ExprOutcome(reason: "", diagnostics: [], type: part), member, span)
        if one.reason == "" and one.diagnostics.is_empty() {
          if let value = one.type { return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: value) }
        }
      }
    }
  }
  ExprOutcome(reason: "entry expression", at: receiver.at, diagnostics: receiver.diagnostics)
}

# The members of a primitive type the checker models: the shared Object members plus the string and number APIs the fixture uses.
pure primitive_member_type(primitive: Str, member: Str) -> model.SignatureType? {
  let number: model.SignatureType = .NamedType(["number"], [])
  let string: model.SignatureType = .NamedType(["string"], [])
  let boolean: model.SignatureType = .NamedType(["boolean"], [])
  let any: model.SignatureType = .NamedType(["any"], [])
  return .FunctionType([], [], string) when member == "toString"
  if member == "valueOf" {
    let value = if primitive == "string" { string } else if primitive == "number" { number } else if primitive == "boolean" { boolean } else { any }
    return .FunctionType([], [], value)
  }
  if primitive == "number" {
    return .FunctionType([], [model.Parameter("digits", .OptionalParameter, number)], string) when member == "toFixed"
    return null
  }
  return null unless primitive == "string"
  return number when member == "length"
  let optional = model.Parameter("searchString", .RequiredParameter, string)
  let optionalAt = model.Parameter("position", .OptionalParameter, number)
  if member == "charAt" or member == "charCodeAt" { return .FunctionType([], [model.Parameter("pos", .RequiredParameter, number)], string) }
  if member == "indexOf" or member == "lastIndexOf" { return .FunctionType([], [optional, optionalAt], number) }
  if member == "includes" or member == "startsWith" or member == "endsWith" {
    return .FunctionType([], [optional, optionalAt], boolean)
  }
  if member == "slice" or member == "substring" or member == "substr" {
    let start = model.Parameter("start", .OptionalParameter, number)
    let end = model.Parameter("end", .OptionalParameter, number)
    return .FunctionType([], [start, end], string)
  }
  if member == "toUpperCase" or member == "toLowerCase" or member == "trim" { return .FunctionType([], [], string) }
  if member == "split" { return .FunctionType([], [model.Parameter("separator", .RequiredParameter, string)], .ArrayType(string)) }
  if member == "concat" { return .FunctionType([], [model.Parameter("strings", .RestParameter, string)], string) }
  if member == "replace" {
    let search = model.Parameter("searchValue", .RequiredParameter, any)
    let replacement = model.Parameter("replaceValue", .RequiredParameter, any)
    return .FunctionType([], [search, replacement], string)
  }
  null
}

# Check one argument expression against a parameter type: object literal targets accept scalars, function targets check arrow bodies, and unknown or any accept any modeled expression.
pure entry_argument(view: EntryEnv, argument: model.ValueExpression, target: model.SignatureType, optional: Bool, at: model.Span, span: model.Span, depth: Int) -> ExprOutcome {
  return ExprOutcome(reason: "entry argument", at: span, diagnostics: []) when depth > 48
  var wanted = target
  if let .ParenthesizedType(inner) = wanted { wanted = inner }
  var checked_wanted = wanted
  if let expanded = eval_type(wanted, [], view.entry_types, view.shapes, 0) { checked_wanted = expanded }
  if let .FunctionExpression(function) = argument {
    if function.type_parameters.is_empty() {
      var matches = false
      if let .FunctionType(_, _, _) = wanted { matches = true }
      if wanted == .NamedType(["any"], []) or wanted == .NamedType(["unknown"], []) { matches = true }
      if matches {
        let body = entry_function_body(view, function, span, depth + 1)
        return ExprOutcome(reason: body.reason, at: body.at, diagnostics: body.diagnostics)
      }
    }
  }
  let permissive = wanted == .NamedType(["any"], []) or wanted == .NamedType(["unknown"], [])
  if permissive {
    let outcome = entry_expression(view, argument, span, depth + 1)
    return ExprOutcome(reason: outcome.reason, at: outcome.at, diagnostics: outcome.diagnostics, type: wanted)
  }
  let verdict = argument_check(argument, wanted, optional, view.entry_types, view.entry_types)
  if let .ArgumentMismatch(message) = verdict {
    return ExprOutcome(reason: "", diagnostics: [problem(view.file, at, "TS2345", message)])
  }
  return ExprOutcome(reason: "", diagnostics: []) when verdict is .ArgumentOk
  let outcome = entry_expression(view, argument, span, depth + 1)
  return outcome when outcome.reason != ""
  var inferred = model.NamedType(["any"], [])
  if let known = assignable_value_type(outcome) { inferred = known }
  # Named interface values and parameters compare through their object forms so optional members and nested literals participate, while the diagnostic keeps the written names.
  var wanted_type = checked_wanted
  if optional { wanted_type = make_union([wanted_type, .NamedType(["undefined"], [])]) }
  var comparable = wanted_type
  if let expanded = interface_object_value(wanted_type, view.entry_types, 0) { comparable = expanded }
  comparable = normalize_object_type(comparable)
  var source = inferred
  if let expanded = interface_object_value(inferred, view.entry_types, 0) { source = expanded }
  source = normalize_object_type(source)
  var verdict_ok = declared_compare(view, source, comparable)
  if verdict_ok == null { verdict_ok = declared_member_assignable(inferred, expand_declared_aliases(view, comparable, 0), view.env) }
  guard let ok = verdict_ok else {
    return ExprOutcome(reason: "entry argument", at: span, diagnostics: outcome.diagnostics)
  }
  if ! ok {
    let message = f"Argument of type '{argument_display(inferred, wanted)}' is not assignable to parameter of type '{type_display(wanted, false, 0)}'."
    return ExprOutcome(reason: "", diagnostics: [@outcome.diagnostics, problem(view.file, at, "TS2345", message)])
  }
  ExprOutcome(reason: "", diagnostics: outcome.diagnostics)
}

# Check a call against a function type: arity, then each argument against its parameter.
# A model scope with extra type parameters bound alongside the existing ones.
pure with_type_parameters(scope: ModelScope, parameters: List[model.TypeParameter]) -> ModelScope {
  ModelScope(names: scope.names, interfaces: scope.interfaces, aliases: scope.aliases, parameters: scope.parameters + parameters, values: scope.values, env: scope.env)
}

pure entry_function_check(
  view: EntryEnv,
  function_type: model.SignatureType,
  callee_at: model.Span,
  arguments: List[model.ValueExpression],
  argument_spans: List[model.Span],
  span: model.Span,
  depth: Int,
  supplied: List[model.CallTypeArgument] = [],
) -> ExprOutcome {
  return ExprOutcome(reason: "entry expression", at: span, diagnostics: []) when depth > 48
  if let .ParenthesizedType(inner) = function_type { return entry_function_check(view, inner, callee_at, arguments, argument_spans, span, depth + 1) }
  if function_type == .NamedType(["any"], []) or function_type == .NamedType(["unknown"], []) {
    var diagnostics: List[model.Diagnostic] = []
    for argument in arguments {
      let outcome = entry_expression(view, argument, span, depth + 1)
      diagnostics = [@diagnostics, @outcome.diagnostics]
      if outcome.reason != "" { return ExprOutcome(reason: outcome.reason, at: outcome.at, diagnostics:) }
    }
    return ExprOutcome(reason: "", diagnostics:, type: .NamedType(["any"], []))
  }
  if let .FunctionType(type_parameters, parameters, result) = function_type {
    return entry_parameter_call(view, parameters, result, callee_at, arguments, argument_spans, span, depth + 1) when type_parameters.is_empty()
    if !supplied.is_empty() {
      if let failed = supplied_constraint_diagnostic(view, type_parameters, supplied, view.entry_types) {
        return ExprOutcome(reason: "", diagnostics: [failed])
      }
    }
    var bindings: List[TypeBinding] = []
    for i in range(type_parameters.len()) {
      let parameter = type_parameters[i]
      if i < supplied.len() {
        bindings += [TypeBinding(parameter.name, supplied[i].target)]
        continue
      }
      if let constraint = parameter.constraint {
        bindings += [TypeBinding(parameter.name, substitute_bindings(constraint, bindings))]
        continue
      }
      bindings += [TypeBinding(parameter.name, .NamedType(["any"], []))]
    }
    let bound = [model.Parameter(item.name, item.kind, substitute_bindings(item.target, bindings)) for item in parameters]
    return entry_parameter_call(view, bound, substitute_bindings(result, bindings), callee_at, arguments, argument_spans, span, depth + 1)
  }
  ExprOutcome(reason: "entry expression", at: span, diagnostics: [])
}

pure entry_parameter_call(
  view: EntryEnv,
  parameters: List[model.Parameter],
  result: model.SignatureType,
  callee_at: model.Span,
  arguments: List[model.ValueExpression],
  argument_spans: List[model.Span],
  span: model.Span,
  depth: Int,
) -> ExprOutcome {
  var minimum = 0
  var rest = false
  for parameter in parameters {
    if parameter.kind == .RestParameter { rest = true }
    if parameter.kind == .RequiredParameter { minimum += 1 }
  }
  let maximum = if rest { parameters.len() - 1 } else { parameters.len() }
  let got = arguments.len()
  let expected = if !rest and maximum > minimum { f"{minimum}-{maximum}" } else { f"{minimum}" }
  if got < minimum {
    let message = f"Expected {expected} arguments, but got {got}."
    return ExprOutcome(reason: "", diagnostics: [problem(view.file, callee_at, "TS2554", message)])
  }
  if !rest and got > maximum {
    var at = callee_at
    if maximum < argument_spans.len() { at = argument_spans[maximum] }
    let message = f"Expected {expected} arguments, but got {got}."
    return ExprOutcome(reason: "", diagnostics: [problem(view.file, at, "TS2554", message)])
  }
  var diagnostics: List[model.Diagnostic] = []
  for i in range(got) {
    var parameter = parameters[i]
    var optional = parameter.kind == .OptionalParameter
    if rest and i >= maximum {
      parameter = parameters[-1]
      optional = true
    }
    var target = parameter.target
    if parameter.kind == .RestParameter {
      if let .ArrayType(item) = target { target = item } else { return ExprOutcome(reason: "entry expression", at: span, diagnostics: []) }
    }
    var at = span
    if i < argument_spans.len() { at = argument_spans[i] }
    let outcome = entry_argument(view, arguments[i], target, optional, at, span, depth + 1)
    diagnostics = [@diagnostics, @outcome.diagnostics]
    if outcome.reason != "" {
      var failed = span
      if let given = outcome.at { failed = given }
      return ExprOutcome(reason: outcome.reason, at: failed, diagnostics:)
    }
  }
  ExprOutcome(reason: "", diagnostics:, type: result)
}

# Check a call to an imported ambient callable against its call signatures.
pure entry_ambient_call(view: EntryEnv, callee_span: model.Span, arguments: List[model.ValueExpression], signatures: List[DefaultSignature], span: model.Span, depth: Int) -> ExprOutcome {
  let site = entry_span_site(view.entry, span, callee_span)
  var supplied: List[model.CallTypeArgument] = []
  var argument_spans: List[model.Span] = []
  if let found = site {
    supplied = found.type_arguments
    argument_spans = found.arguments
  }
  let got = arguments.len()
  var chosen: DefaultSignature? = null
  var fallback = ArityRange(minimum: 0, maximum: 0)
  var first = true
  for signature in signatures {
    let bounds = entry_parameter_arity(signature.parameters)
    if first { fallback = bounds; first = false }
    if got >= bounds.minimum and (bounds.maximum < 0 or got <= bounds.maximum) {
      if chosen == null { chosen = signature }
    }
  }
  guard let picked = chosen else {
    let diagnostic = arity_problem(view.file, callee_span, argument_spans, fallback, got)
    return ExprOutcome(reason: "", diagnostics: [diagnostic], type: .NamedType(["any"], []))
  }
  if !supplied.is_empty() and picked.type_parameters.is_empty() {
    let message = f"Expected 0 type arguments, but got {supplied.len()}."
    return ExprOutcome(reason: "", diagnostics: [problem(view.file, supplied[0].span, "TS2558", message)], type: .NamedType(["any"], []))
  }
  var diagnostics: List[model.Diagnostic] = []
  if !picked.parameters.is_empty() {
    for i in range(got) {
      var index = i
      if index >= picked.parameters.len() { index = picked.parameters.len() - 1 }
      let parameter = picked.parameters[index]
      var at = span
      if i < argument_spans.len() { at = argument_spans[i] }
      let outcome = entry_argument(view, arguments[i], parameter.target, parameter.optional, at, span, depth + 1)
      diagnostics = [@diagnostics, @outcome.diagnostics]
      if outcome.reason != "" {
        var failed = span
        if let given = outcome.at { failed = given }
        return ExprOutcome(reason: outcome.reason, at: failed, diagnostics:)
      }
    }
  }
  var result = model.NamedType(["any"], [])
  if let value = picked.result { result = value }
  ExprOutcome(reason: "", diagnostics:, type: result)
}

# Check one entry expression: an imported function call, a member chain, an object or array literal, a local name, or a scalar.
# The source span of each object literal member: it starts at the member's key identifier and runs to the next member's key, so a call written inside one member resolves its own call site.
pure object_member_spans(text: Str, span: model.Span, elements: List[model.ObjectElement]) -> List[model.Span] {
  var cursor = span.start
  let starts = collect {
    for element in elements {
      var start = -1
      if element.computed == null and element.name != "" {
        for token in binder.identifiers(text, cursor, span.end) {
          let written = text.byte_slice(token.start, token.end - token.start)
          if written == element.name {
            start = token.start
            cursor = token.end
            break
          }
        }
      }
      if start < 0 {
        if element.at > 0 { start = element.at } else { start = cursor }
      }
      yield start
    }
  }
  collect {
    for i in range(starts.len()) {
      var end = span.end
      if i + 1 < starts.len() { end = starts[i + 1] }
      yield model.Span(start: starts[i], end:)
    }
  }
}

pure entry_expression(view: EntryEnv, expression: model.ValueExpression, span: model.Span, depth: Int) -> ExprOutcome {
  return ExprOutcome(reason: "entry expression", at: span, diagnostics: []) when depth > 48
  if let .ParenthesizedValue(inner) = expression { return entry_expression(view, inner, span, depth + 1) }
  if let .NonNull(inner) = expression {
    if inner is .Scalar(.NullLiteral) or inner is .ReadName("undefined") { return expr_type(.NamedType(["never"], [])) }
    return entry_expression(view, inner, span, depth + 1)
  }
  if let .Scalar(literal) = expression { return expr_type(.LiteralTypeNode(literal)) }
  if let .Scalar(literal) = expression { return expr_type(.LiteralTypeNode(literal)) }
  if let .AwaitValue(inner) = expression { return entry_await(view, inner, span, depth + 1) }
  if let .TemplateValue(_, _) = expression { return expr_type(.NamedType(["string"], [])) }
  if let .TypeOfValue(_) = expression { return expr_type(.NamedType(["string"], [])) }
  if let .Unary(operator, inner) = expression {
    let outcome = entry_expression(view, inner, span, depth + 1)
    return outcome when outcome.reason != ""
    guard let result = unary_result(operator, outcome.type) else { return ExprOutcome(reason: "entry expression", at: span, diagnostics: outcome.diagnostics) }
    return ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: result)
  }
  # A regular expression literal has the declared RegExp interface type when the declaration environment names it; without that declaration the expression stays unmodeled.
  if let .RegularExpression(_) = expression {
    return expr_type(.NamedType(["RegExp"], [])) when environment.type_known(view.env, "RegExp")
    return ExprOutcome(reason: "entry expression", at: span, diagnostics: [])
  }
  if let .Negate(inner) = expression {
    let outcome = entry_expression(view, inner, span, depth + 1)
    if outcome.reason != "" { return ExprOutcome(reason: outcome.reason, at: outcome.at, diagnostics: outcome.diagnostics, type: .NamedType(["boolean"], [])) }
    return ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: .NamedType(["boolean"], []))
  }
  if let .Indexed(base, index) = expression { return entry_index(view, base, index, span, depth + 1) }
  if let .OptionalAccess(inner, member) = expression { return entry_optional_access(view, inner, member, span, depth + 1) }
  if let .OptionalIndex(inner, key) = expression {
    let receiver = entry_expression(view, inner, span, depth + 1)
    return receiver when receiver.reason != ""
    let index = entry_expression(view, key, span, depth + 1)
    return index when index.reason != ""
    let diagnostics = [@receiver.diagnostics, @index.diagnostics]
    guard let value = receiver.type else { return ExprOutcome(reason: "entry expression", at: span, diagnostics:) }
    let stripped = strip_nullable(value)
    var key_type: model.SignatureType = .NamedType(["any"], [])
    if let known = index.type { key_type = known }
    var expanded = stripped
    if let context = receiver.types {
      if let evaluated = eval_type(stripped, [], context, view.shapes, 0) { expanded = evaluated }
    }
    if let indexed = indexed_value(expanded, key_type) {
      return ExprOutcome(reason: "", diagnostics:, type: indexed, types: receiver.types)
    }
    return ExprOutcome(reason: "entry expression", at: span, diagnostics:)
  }
  if let .OptionalCall(callee, arguments) = expression {
    return entry_optional_call(view, callee, arguments, span, depth + 1)
  }
  if let .Ternary(condition, when_true, when_false) = expression {
    let checked = entry_expression(view, condition, span, depth + 1)
    return checked when checked.reason != ""
    let yes = entry_expression(narrowed_condition(view, condition, true), when_true, span, depth + 1)
    return yes when yes.reason != ""
    let no = entry_expression(narrowed_condition(view, condition, false), when_false, span, depth + 1)
    return no when no.reason != ""
    let parts: List[model.SignatureType] = collect {
      if let known = yes.type { yield known }
      if let known = no.type { yield known }
    }
    return ExprOutcome(reason: "", diagnostics: [@checked.diagnostics, @yes.diagnostics, @no.diagnostics], type: make_union(parts))
  }
  if let .Sequence(_, right) = expression { return entry_expression(view, right, span, depth + 1) }
  if let .ReadName(name_raw) = expression {
    let name = model.plain_name(name_raw)
    return expr_type(.NamedType(["undefined"], [])) when name == "undefined"
    if let Ok(local) = view.locals.get(name) {
      guard let instance = local.instance else { return ExprOutcome(reason: "", diagnostics: [], type: local.type) }
      return ExprOutcome(reason: "", diagnostics: [], type: local.type, instance:, types: instance.types)
    }
    if let Ok(handler) = view.handlers.get(name) { return expr_type(handler_type(handler)) }
    if let Ok(shape) = view.objects.get(name) { return ExprOutcome(reason: "", diagnostics: [], ambient: shape) }
    let at = name_token(view.text, span, "", name, false) ?? span
    if let Ok(target) = view.ambient_typed.get(name) {
      return expr_type(expand_annotation(view, target))
    }
    # An ambient module value whose binding carries no modeled type stays any.
    return expr_type(.NamedType(["any"], [])) when name in view.ambient_values
    if environment.value_known(view.env, name) {
      if let declared = environment_cache.value_named(view.declarations, name) { return expr_type(declared) }
      if let known = global_value_type(name) { return expr_type(known) }
      # Without a declaration index the environment's names are opaque (the no-lib fixture declares globals as any); with one, an unresolved global is refused.
      return expr_type(.NamedType(["any"], [])) when view.declarations.files.is_empty()
      return ExprOutcome(reason: f"unresolved global value '{name}'", at:, diagnostics: [])
    }
    return ExprOutcome(reason: f"unknown value '{name}'", at:, diagnostics: [])
  }
  if let .ObjectLiteral(elements, _) = expression {
    var members: List[model.InterfaceMember] = []
    var fields = []
    var diagnostics: List[model.Diagnostic] = []
    let member_spans = object_member_spans(view.text, span, elements)
    for order in range(elements.len()) {
      let element = elements[order]
      var member_span = span
      if order < member_spans.len() { member_span = member_spans[order] }
      var field = ""
      var index_kind = ""
      if let computed = element.computed {
        let key = entry_expression(view, computed, member_span, depth + 1)
        diagnostics = [@diagnostics, @key.diagnostics]
        return ExprOutcome(reason: key.reason, at: key.at, diagnostics:) when key.reason != ""
        let key_type = key.type ?? .NamedType(["any"], [])
        if let .LiteralTypeNode(.StringLiteral(raw)) = key_type {
          field = unquoted_literal(raw)
        } else if let .LiteralTypeNode(.NumberLiteral(raw)) = key_type {
          field = raw
        } else {
          let word = signature_word(key_type)
          if word == "string" {
            index_kind = "string"
          } else if word == "number" or word == "any" {
            index_kind = "number"
          } else if word == "symbol" {
            index_kind = "symbol"
          } else {
            return ExprOutcome(reason: "entry computed key", at: span, diagnostics:)
          }
        }
      } else {
        return ExprOutcome(reason: "entry object literal", at: span, diagnostics:) when element.name == ""
        field = unquoted_literal(element.name)
      }
      var value: model.SignatureType? = null
      var getter = false
      if let initializer = element.initializer {
        if let .FunctionExpression(function) = initializer {
          return ExprOutcome(reason: "entry object literal", at: span, diagnostics: []) unless function.type_parameters.is_empty()
          if function.form == .GetterForm or function.form == .SetterForm or function.form == .MethodForm {
            let walked = entry_function_result(view, function, member_span, depth + 1, .ObjectType(members))
            diagnostics = [@diagnostics, @walked.diagnostics]
            if walked.reason != "" {
              var at = span
              if let given = walked.at { at = given }
              return ExprOutcome(reason: walked.reason, at:, diagnostics:)
            }
            if function.form == .GetterForm {
              getter = true
              value = .NamedType(["void"], [])
              if ! walked.types.is_empty() { value = make_union(walked.types) }
            } else if function.form == .SetterForm {
              value = .NamedType(["any"], [])
              if ! function.parameters.is_empty() {
                if let annotation = function.parameters[0].annotation { value = annotation }
              }
            } else {
              var result: model.SignatureType = .NamedType(["void"], [])
              if ! walked.types.is_empty() { result = make_union(walked.types) }
              if let annotated = function.result { result = annotated }
              if function.asynchronous { result = .NamedType(["Promise"], [result]) }
              value = handler_type(EntryFunction(parameters: binding_parameters(function.parameters), result:))
            }
          } else {
            value = function_value_type(function)
          }
        } else {
          let outcome = entry_expression(view, initializer, member_span, depth + 1)
          return outcome when outcome.reason != ""
          diagnostics = [@diagnostics, @outcome.diagnostics]
          value = outcome.type
          if value == null { return ExprOutcome(reason: "entry object literal", at: span, diagnostics:) }
        }
      } else if index_kind == "" {
        if let Ok(local) = view.locals.get(field) { value = local.type }
      }
      guard let known = value else { return ExprOutcome(reason: "entry object literal", at: span, diagnostics:) }
      if index_kind != "" {
        var replaced = false
        for i in range(members.len()) {
          if let .TypedIndex(_, key_type, old) = members[i] {
            if signature_word(key_type) == index_kind {
              members[i] = .TypedIndex("__index", .NamedType([index_kind], []), make_union([old, known]))
              replaced = true
              break
            }
          }
        }
        if !replaced { members += [.TypedIndex("__index", .NamedType([index_kind], []), known)] }
        continue
      }
      var previous = -1
      for i in range(fields.len()) {
        if fields[i] == field { previous = i }
      }
      if previous < 0 {
        fields += [field]
        members += [.TypedProperty(field, false, known)]
      } else if getter {
        members[previous] = .TypedProperty(field, false, known)
      }
    }
    return ExprOutcome(reason: "", diagnostics:, type: .ObjectType(members))
  }
  if let .FunctionExpression(function) = expression {
    return ExprOutcome(reason: "entry expression", at: span, diagnostics: []) unless function.type_parameters.is_empty()
    if let annotated = function.result { return expr_type(handler_type(EntryFunction(parameters: binding_parameters(function.parameters), result: annotated))) }
    let walked = entry_function_result(view, function, span, depth + 1)
    if walked.reason != "" {
      var at = span
      if let given = walked.at { at = given }
      return ExprOutcome(reason: walked.reason, at:, diagnostics: walked.diagnostics)
    }
    var result: model.SignatureType = .NamedType(["void"], [])
    if ! walked.types.is_empty() { result = make_union(walked.types) }
    if function.asynchronous { result = .NamedType(["Promise"], [result]) }
    return ExprOutcome(reason: "", diagnostics: walked.diagnostics, type: handler_type(EntryFunction(parameters: binding_parameters(function.parameters), result:)))
  }
  if let .ArrayLiteral(elements, _) = expression {
    return expr_type(.ArrayType(.NamedType(["any"], []))) when elements.is_empty()
    var parts: List[model.SignatureType] = []
    var diagnostics: List[model.Diagnostic] = []
    for element in elements {
      if let .SpreadValue(inner) = element {
        let spread = entry_expression(view, inner, span, depth + 1)
        diagnostics = [@diagnostics, @spread.diagnostics]
        if spread.reason != "" { return ExprOutcome(reason: spread.reason, at: spread.at, diagnostics:) }
        var item: model.SignatureType = .NamedType(["any"], [])
        if let known = spread.type { item = spread_item_type(known) }
        if item not in parts { parts += [item] }
        continue
      }
      let outcome = entry_expression(view, element, span, depth + 1)
      diagnostics = [@diagnostics, @outcome.diagnostics]
      if outcome.reason != "" { return ExprOutcome(reason: outcome.reason, at: outcome.at, diagnostics:) }
      guard let known = outcome.type else {
        # An element that already reported its diagnostics recovers as the any tsc infers rather than refusing.
        return ExprOutcome(reason: "", diagnostics:, type: .NamedType(["any"], [])) when !outcome.diagnostics.is_empty()
        return ExprOutcome(reason: "entry expression", at: span, diagnostics:)
      }
      if known not in parts { parts += [known] }
    }
    return ExprOutcome(reason: "", diagnostics:, type: .ArrayType(make_union(parts)))
  }
  if let .PropertyAccess(inner, member) = expression {
    let receiver = entry_expression(view, inner, span, depth + 1)
    return receiver when receiver.reason != ""
    if let shape = receiver.ambient {
      let member_at = name_token(view.text, span, "", member, false) ?? span
      if let Ok(signatures) = shape.members.get(member) {
        if signatures.len() == 1 and signatures[0].type_parameters.is_empty() {
          let signature = signatures[0]
          let parameters = [model.Parameter(parameter.name, handler_parameter_kind(parameter), parameter.target) for parameter in signature.parameters]
          var result: model.SignatureType = .NamedType(["any"], [])
          if let known = signature.result { result = known }
          return ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: .FunctionType([], parameters, result))
        }
      }
      let diagnostic = missing_property(view.file, member_at, member, ambient_display(shape))
      return ExprOutcome(reason: "", diagnostics: [@receiver.diagnostics, diagnostic], type: .NamedType(["any"], []))
    }
    let accessed = entry_member(view, receiver, member, span)
    var carried = receiver.types
    if let given = accessed.types { carried = given }
    return ExprOutcome(reason: accessed.reason, at: accessed.at, diagnostics: [@receiver.diagnostics, @accessed.diagnostics], type: accessed.type, instance: accessed.instance, types: carried)
  }
  if let .Apply(callee, arguments) = expression {
    if let .ReadName(name_raw) = callee { let name = model.plain_name(name_raw); return entry_named_call(view, name, arguments, span, depth + 1) }
    if let .OptionalAccess(_, _) = callee { return entry_optional_call(view, callee, arguments, span, depth + 1) }
    if let .PropertyAccess(receiver_expression, member) = callee {
      let receiver = entry_expression(view, receiver_expression, span, depth + 1)
      return receiver when receiver.reason != ""
      if let shape = receiver.ambient {
        let member_at = name_token(view.text, span, "", member, false) ?? span
        if let Ok(signatures) = shape.members.get(member) {
          let call = entry_ambient_call(view, member_at, arguments, signatures, span, depth + 1)
          return ExprOutcome(reason: call.reason, at: call.at, diagnostics: [@receiver.diagnostics, @call.diagnostics], type: call.type)
        }
        let diagnostic = missing_property(view.file, member_at, member, ambient_display(shape))
        return ExprOutcome(reason: "", diagnostics: [@receiver.diagnostics, diagnostic], type: .NamedType(["any"], []))
      }
      if let instance = receiver.instance {
        let method_signatures = instance_method_signatures(instance, member, 0)
        if !method_signatures.is_empty() {
          var generic = method_signatures.len() > 1
          for signature in method_signatures { if !signature.type_parameters.is_empty() { generic = true } }
          if generic {
            let callee_span = name_token(view.text, span, "", member, false) ?? span
            let spans = call_argument_spans(view, span, callee_span)
            let outcome = entry_overload_call(view, callee_span, method_signatures, instance.types, arguments, spans, [], span, depth + 1)
            if outcome.reason != "" {
              var failed = callee_span
              if let given = outcome.at { failed = given }
              return ExprOutcome(reason: outcome.reason, at: failed, diagnostics: [@receiver.diagnostics, @outcome.diagnostics])
            }
            let chained = if outcome.instance != null { outcome.instance } else { chained_instance(instance.types, view.ids, outcome.type) }
            return ExprOutcome(reason: "", diagnostics: [@receiver.diagnostics, @outcome.diagnostics], type: outcome.type, instance: chained)
          }
        }
        if let value = interface_member_type(instance, member, 0) {
          let callee_span = name_token(view.text, span, "", member, false) ?? span
          let spans = call_argument_spans(view, span, callee_span)
          let call = entry_function_check(view, value, callee_span, arguments, spans, span, depth + 1)
          return ExprOutcome(reason: call.reason, at: call.at, diagnostics: [@receiver.diagnostics, @call.diagnostics]) when call.reason != ""
          let chained = chained_instance(instance.types, view.ids, call.type)
          return ExprOutcome(reason: "", diagnostics: [@receiver.diagnostics, @call.diagnostics], type: call.type, instance: chained)
        }
        let at = name_token(view.text, span, "", member, false) ?? span
        let diagnostic = missing_property(view.file, at, member, instance_display(instance))
        return ExprOutcome(reason: "", diagnostics: [@receiver.diagnostics, diagnostic], type: .NamedType(["any"], []))
      }
      if receiver.type != null {
        if let declared = global_receiver_instance(view, receiver.type) {
          let method_signatures = instance_method_signatures(declared, member, 0)
          if !method_signatures.is_empty() {
            let callee_span = name_token(view.text, span, "", member, false) ?? span
            let spans = call_argument_spans(view, span, callee_span)
            let outcome = entry_overload_call(view, callee_span, method_signatures, declared.types, arguments, spans, [], span, depth + 1)
            if outcome.reason != "" {
              var failed = callee_span
              if let given = outcome.at { failed = given }
              return ExprOutcome(reason: outcome.reason, at: failed, diagnostics: [@receiver.diagnostics, @outcome.diagnostics])
            }
            let chained = if outcome.instance != null { outcome.instance } else { chained_instance(declared.types, view.ids, outcome.type) }
            return ExprOutcome(reason: "", diagnostics: [@receiver.diagnostics, @outcome.diagnostics], type: outcome.type, instance: chained)
          }
        }
        let accessed = entry_member(view, receiver, member, span)
        return accessed when accessed.reason != ""
        if let member_type = accessed.type {
          if member_type == .NamedType(["any"], []) {
            var diagnostics = accessed.diagnostics
            for argument in arguments {
              let outcome = entry_expression(view, argument, span, depth + 1)
              diagnostics = [@diagnostics, @outcome.diagnostics]
              if outcome.reason != "" { return ExprOutcome(reason: outcome.reason, at: outcome.at, diagnostics:) }
            }
            return ExprOutcome(reason: "", diagnostics:, type: member_type)
          }
          if let .FunctionType(_, _, _) = member_type {
            let callee_span = name_token(view.text, span, "", member, false) ?? span
            let spans = call_argument_spans(view, span, callee_span)
            let call = entry_function_call(view, member_type, callee_span, arguments, spans, span, depth + 1)
            return ExprOutcome(reason: call.reason, at: call.at, diagnostics: [@accessed.diagnostics, @call.diagnostics], type: call.type)
          }
        }
        return ExprOutcome(reason: "entry expression", at: span, diagnostics: accessed.diagnostics)
      }
      return ExprOutcome(reason: "entry expression", at: span, diagnostics: receiver.diagnostics)
    }
    let callee_value = entry_expression(view, callee, span, depth + 1)
    if callee_value.reason != "" { return ExprOutcome(reason: callee_value.reason, at: callee_value.at, diagnostics: callee_value.diagnostics) }
    let anchor = expression_anchor(callee)
    let callee_at = if anchor == "" { span } else { name_token(view.text, span, "", anchor, false) ?? span }
    if let instance = callee_value.instance {
      let call_signatures = instance_call_signatures(instance, 0)
      if !call_signatures.is_empty() {
        let spans = call_argument_spans(view, span, callee_at)
        let call = entry_overload_call(view, callee_at, call_signatures, instance.types, arguments, spans, [], span, depth + 1)
        if call.reason != "" {
          var at = callee_at
          if let given = call.at { at = given }
          return ExprOutcome(reason: call.reason, at:, diagnostics: [@callee_value.diagnostics, @call.diagnostics])
        }
        let chained = chained_instance(instance.types, view.ids, call.type)
        return ExprOutcome(reason: "", diagnostics: [@callee_value.diagnostics, @call.diagnostics], type: call.type, instance: chained)
      }
    }
    if let member = callee_value.type {
      let callable = strip_nullable(member)
      if callable == .NamedType(["any"], []) {
        var diagnostics = callee_value.diagnostics
        for argument in arguments {
          let outcome = entry_expression(view, argument, span, depth + 1)
          diagnostics = [@diagnostics, @outcome.diagnostics]
          if outcome.reason != "" { return ExprOutcome(reason: outcome.reason, at: outcome.at, diagnostics:) }
        }
        return ExprOutcome(reason: "", diagnostics:, type: callable)
      }
      if let .FunctionType(_, _, _) = callable {
        let spans = call_argument_spans(view, span, callee_at)
        var supplied: List[model.CallTypeArgument] = []
        if let site = entry_span_site(view.entry, span, callee_at) { supplied = site.type_arguments }
        let call = entry_function_check(view, callable, callee_at, arguments, spans, span, depth + 1, supplied)
        return ExprOutcome(reason: call.reason, at: call.at, diagnostics: [@callee_value.diagnostics, @call.diagnostics], type: call.type)
      }
    }
    return ExprOutcome(reason: "entry expression", at: span, diagnostics: callee_value.diagnostics)
  }
  if let .Construct(callee, arguments) = expression {
    return entry_construct(view, callee, arguments, span, depth + 1)
  }
  if let .AsExpression(inner, asserted) = expression {
    return entry_assertion(view, inner, asserted, span, depth + 1)
  }
  if let .PrefixUpdate(_, inner) = expression { return numeric_update(view, inner, span, depth + 1) }
  if let .Update(inner, _) = expression { return numeric_update(view, inner, span, depth + 1) }
  if let .Binary(left, operator, right) = expression {
    let first = entry_expression(view, left, span, depth + 1)
    return first when first.reason != ""
    # The right operand of a logical operator runs under the guard its left operand proves.
    var right_view = view
    if operator == .LogicalAnd { right_view = narrowed_condition(view, left, true) }
    if operator == .LogicalOr { right_view = narrowed_condition(view, left, false) }
    let second = entry_expression(right_view, right, span, depth + 1)
    return second when second.reason != ""
    let diagnostics = [@first.diagnostics, @second.diagnostics]
    guard let result = binary_result(first.type, operator, second.type) else {
      return ExprOutcome(reason: "entry expression", at: span, diagnostics:)
    }
    return ExprOutcome(reason: "", diagnostics:, type: result)
  }
  if let .Assignment(left, operator, right) = expression {
    return entry_assignment(view, left, operator, right, span, depth + 1)
  }
  ExprOutcome(reason: "entry expression", at: span, diagnostics: [])
}

# `await` on a promise type yields the awaited type; on any other modeled value it stays that value's type.
pure entry_await(view: EntryEnv, inner: model.ValueExpression, span: model.Span, depth: Int) -> ExprOutcome {
  let outcome = entry_expression(view, inner, span, depth + 1)
  return outcome when outcome.reason != ""
  guard let known = outcome.type else {
    # An awaited expression that already reported its diagnostics recovers as the any tsc infers rather than refusing.
    return ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: .NamedType(["any"], [])) when !outcome.diagnostics.is_empty()
    return ExprOutcome(reason: "entry expression", at: span, diagnostics: outcome.diagnostics)
  }
  if let .NamedType(path, arguments) = known {
    if path.len() == 1 and path[0] == "Promise" and arguments.len() == 1 {
      return ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: normalize_object_type(arguments[0]))
    }
  }
  if let .UnionType(parts) = known {
    let awaited = collect {
      for part in parts {
        if let .NamedType(path, arguments) = part {
          if path.len() == 1 and path[0] == "Promise" and arguments.len() == 1 { yield arguments[0] } else { yield part }
        } else { yield part }
      }
    }
    return ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: make_union(awaited))
  }
  ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: known)
}

# The single written type name a signature type is, or empty for unions, literals and other forms.
pure signature_word(target: model.SignatureType) -> Str {
  if let .NamedType(path, arguments) = target {
    return path[0] when path.len() == 1 and arguments.is_empty()
  }
  ""
}

pure object_index_signature(members: List[model.InterfaceMember], index: model.SignatureType) -> model.SignatureType? {
  let iword = signature_word(index)
  for member in members {
    if let .TypedIndex(_, key_type, value_type) = member {
      let kword = signature_word(key_type)
      return value_type when kword == iword or iword == "any" or iword == "unknown"
      return value_type when kword == "string" and iword == "symbol"
    }
  }
  null
}

pure indexed_value(base: model.SignatureType, index: model.SignatureType) -> model.SignatureType? {
  if let .UnionType(parts) = index {
    let kept: List[model.SignatureType] = collect {
      for part in parts {
        guard let one = indexed_value(base, part) else { return null }
        yield one
      }
    }
    return null when kept.is_empty()
    return make_union(kept)
  }
  if let .NamedType(path, arguments) = base {
    if path.len() == 1 and arguments.is_empty() {
      return .NamedType(["any"], []) when path[0] == "any" or path[0] == "unknown"
      return .NamedType(["never"], []) when path[0] == "never"
      return .NamedType(["string"], []) when path[0] == "string"
    }
    if path.len() == 1 and path[0] == "Record" and arguments.len() == 2 { return arguments[1] }
  }
  if let .ArrayType(item) = base { return item }
  if let .TupleType(elements) = base {
    if let .LiteralTypeNode(.NumberLiteral(raw)) = index {
      if let Ok(position) = raw.parse_int() {
        return elements[position].target when position >= 0 and position < elements.len()
        return .NamedType(["undefined"], [])
      }
    }
    let parts: List[model.SignatureType] = collect {
      for element in elements {
        if element.marker == .RestElement {
          if let .ArrayType(inner) = element.target { yield inner }
        } else { yield element.target }
      }
    }
    return make_union(parts)
  }
  if let .UnionType(parts) = base {
    let kept: List[model.SignatureType] = collect {
      for part in parts {
        continue when nullable_part(part)
        guard let one = indexed_value(part, index) else { return null }
        yield one
      }
    }
    return null when kept.is_empty()
    return make_union(kept)
  }
  if let .ObjectType(members) = base {
    if let .LiteralTypeNode(.StringLiteral(raw)) = index {
      let key = unquoted_literal(raw)
      for member in members {
        if let .TypedProperty(name, optional, field) = member {
          if name == key {
            return make_union([field, .NamedType(["undefined"], [])]) when optional
            return field
          }
        }
      }
      if let found = object_index_signature(members, index) { return found }
      return .NamedType(["any"], [])
    }
    if let .LiteralTypeNode(.NumberLiteral(raw)) = index {
      for member in members {
        if let .TypedProperty(name, optional, field) = member {
          if name == raw {
            return make_union([field, .NamedType(["undefined"], [])]) when optional
            return field
          }
        }
      }
      if let found = object_index_signature(members, index) { return found }
      return .NamedType(["any"], [])
    }
    if let found = object_index_signature(members, index) { return found }
    # A string, number, boolean or other non-literal key on an object without an index signature is TS7053/TS2538 with an any result.
    let iword = signature_word(index)
    return null when iword == ""
    return .NamedType(["any"], [])
  }
  null
}

# The element type a spread copy contributes to an array literal: arrays, tuples and strings spread their items, and other values spread as any.
pure spread_item_type(known: model.SignatureType) -> model.SignatureType {
  if let .ParenthesizedType(inner) = known { return spread_item_type(inner) }
  if let .ReadonlyType(inner) = known { return spread_item_type(inner) }
  if let .ArrayType(item) = known { return item }
  if let .TupleType(elements) = known {
    let parts: List[model.SignatureType] = collect {
      for element in elements {
        if element.marker == .RestElement {
          if let .ArrayType(inner) = element.target { yield inner }
        } else { yield element.target }
      }
    }
    return make_union(parts)
  }
  if let .UnionType(parts) = known { return make_union([spread_item_type(part) for part in parts]) }
  let text: model.SignatureType = .NamedType(["string"], [])
  let any: model.SignatureType = .NamedType(["any"], [])
  return any unless known == text
  text
}

# The value type an interface instance's index signature names for a key type, or null when no index signature accepts the key.
pure instance_index_type(instance: InterfaceInstance, key: model.SignatureType, shapes: Shapes, depth: Int) -> model.SignatureType? {
  return null when depth > 8
  for member in instance.template.members {
    let plain = plain_member(member)
    if let .TypedIndex(_, key_type, value_type) = plain {
      let expected = substitute_bindings(key_type, instance.bindings)
      if let ok = is_assignable(key, expected, shapes, 0) {
        return substitute_bindings(value_type, instance.bindings) when ok
      }
    } else if let .IndexMember(signature) = plain {
      let expected = substitute_bindings(typeref_type(signature.key), instance.bindings)
      if let ok = is_assignable(key, expected, shapes, 0) {
        if ok {
          if let first = signature.targets.get(0) ?? null { return substitute_bindings(typeref_type(first), instance.bindings) }
        }
      }
    }
  }
  for base in instance.template.bases {
    if let .NamedType(path, arguments) = base {
      continue unless path.len() == 1
      if let Ok(parent) = instance.types.interfaces.get(path[0]) {
        let bindings = collect {
          for i in range(arguments.len()) {
            break when i >= parent.parameters.len()
            yield TypeBinding(parent.parameters[i].name, substitute_bindings(arguments[i], instance.bindings))
          }
        }
        let inherited = InterfaceInstance(declaration: path[0], bindings:, template: parent, types: instance.types)
        let found = instance_index_type(inherited, key, shapes, depth + 1)
        return found when found != null
      }
    }
  }
  null
}

# The value type indexing one non-nullable part of a receiver type yields: modeled array, tuple, record and object forms first, then a declared interface index signature.
pure index_type_of(view: EntryEnv, part: model.SignatureType, key_type: model.SignatureType) -> model.SignatureType? {
  if let indexed = indexed_value(part, key_type) { return indexed }
  if let .NamedType(path, arguments) = part {
    if path.len() == 1 {
      let declared = global_type_name(path[0], arguments)
      if let instance = global_instance_or_none(view, declared, arguments) {
        return instance_index_type(instance, key_type, view.shapes, 0)
      }
    }
  }
  null
}

pure entry_index(view: EntryEnv, base: model.ValueExpression, index: model.ValueExpression, span: model.Span, depth: Int) -> ExprOutcome {
  let receiver = entry_expression(view, base, span, depth + 1)
  return receiver when receiver.reason != ""
  let key = entry_expression(view, index, span, depth + 1)
  return key when key.reason != ""
  var key_type: model.SignatureType = .NamedType(["any"], [])
  if let known = key.type { key_type = known }
  let diagnostics = [@receiver.diagnostics, @key.diagnostics]
  guard let value = receiver.type else { return ExprOutcome(reason: "entry expression", at: span, diagnostics:) }
  var expanded = value
  if let context = receiver.types {
    if let evaluated = eval_type(value, [], context, view.shapes, 0) { expanded = evaluated }
  }
  if let indexed = indexed_value(expanded, key_type) {
    return ExprOutcome(reason: "", diagnostics:, type: indexed, types: receiver.types)
  }
  if let instance = receiver.instance {
    if let indexed = instance_index_type(instance, key_type, view.shapes, 0) {
      return ExprOutcome(reason: "", diagnostics:, type: indexed, types: receiver.types)
    }
  }
  if let .NamedType(path, arguments) = expanded {
    if path.len() == 1 {
      let declared = global_type_name(path[0], arguments)
      if let instance = global_instance_or_none(view, declared, arguments) {
        if let indexed = instance_index_type(instance, key_type, view.shapes, 0) {
          return ExprOutcome(reason: "", diagnostics:, type: indexed, types: instance.types)
        }
      }
    }
  }
  if let .UnionType(parts) = expanded {
    var complete = true
    let kept: List[model.SignatureType] = collect {
      for part in parts {
        continue when nullable_part(part)
        if let one = index_type_of(view, part, key_type) { yield one } else { complete = false; break }
      }
    }
    if complete and !kept.is_empty() { return ExprOutcome(reason: "", diagnostics:, type: make_union(kept)) }
  }
  ExprOutcome(reason: "entry expression", at: span, diagnostics:)
}

# The element type an indexed read or write targets on a receiver outcome.
pure indexed_target(view: EntryEnv, receiver: ExprOutcome, key_type: model.SignatureType) -> model.SignatureType? {
  guard let value = receiver.type else { return null }
  var expanded = value
  if let context = receiver.types {
    if let evaluated = eval_type(value, [], context, view.shapes, 0) { expanded = evaluated }
  }
  if let indexed = indexed_value(expanded, key_type) { return indexed }
  if let instance = receiver.instance {
    if let indexed = instance_index_type(instance, key_type, view.shapes, 0) { return indexed }
  }
  if let .NamedType(path, arguments) = expanded {
    if path.len() == 1 {
      let declared = global_type_name(path[0], arguments)
      if let instance = global_instance_or_none(view, declared, arguments) {
        if let indexed = instance_index_type(instance, key_type, view.shapes, 0) { return indexed }
      }
    }
  }
  if let .UnionType(parts) = expanded {
    var complete = true
    let kept: List[model.SignatureType] = collect {
      for part in parts {
        continue when nullable_part(part)
        if let one = index_type_of(view, part, key_type) { yield one } else { complete = false; break }
      }
    }
    return make_union(kept) when complete and !kept.is_empty()
  }
  null
}

pure nullable_part(part: model.SignatureType) -> Bool {
  return true when part == .NamedType(["null"], []) or part == .NamedType(["undefined"], [])
  if let .LiteralTypeNode(.NullLiteral) = part { return true }
  false
}

pure strip_nullable(target: model.SignatureType) -> model.SignatureType {
  if let .UnionType(parts) = target {
    let kept = collect {
      for part in parts {
        continue when nullable_part(part)
        yield part
      }
    }
    return make_union(kept)
  }
  target
}

# An optional call: `any` accepts arguments and yields any, a callable type checks its arguments, and a nullable callable strips the nullable before the call.
pure entry_optional_call(view: EntryEnv, callee: model.ValueExpression, arguments: List[model.ValueExpression], span: model.Span, depth: Int) -> ExprOutcome {
  # An optional call through a member of a declared or known interface resolves against the method's overload set, with nullability stripped first.
  var member_receiver: model.ValueExpression? = null
  var member_name = ""
  if let .PropertyAccess(inner, member) = callee { member_receiver = inner; member_name = member }
  if let .OptionalAccess(inner, member) = callee { member_receiver = inner; member_name = member }
  if let receiver_expression = member_receiver {
    let member = member_name
    let receiver = entry_expression(view, receiver_expression, span, depth + 1)
    return receiver when receiver.reason != ""
    let callee_at = name_token(view.text, span, "", member, false) ?? span
    var target_instance: InterfaceInstance? = receiver.instance
    if target_instance == null {
      if let known = receiver.type {
        let stripped = strip_nullable(known)
        if let declared = global_receiver_instance(view, stripped) { target_instance = declared }
      }
    }
    if let instance = target_instance {
      let method_signatures = instance_method_signatures(instance, member, 0)
      if !method_signatures.is_empty() {
        let spans = call_argument_spans(view, span, callee_at)
        let outcome = entry_overload_call(view, callee_at, method_signatures, instance.types, arguments, spans, [], span, depth + 1)
        if outcome.reason != "" {
          var failed = callee_at
          if let given = outcome.at { failed = given }
          return ExprOutcome(reason: outcome.reason, at: failed, diagnostics: [@receiver.diagnostics, @outcome.diagnostics])
        }
        let chained = if outcome.instance != null { outcome.instance } else { chained_instance(instance.types, view.ids, outcome.type) }
        return ExprOutcome(reason: "", diagnostics: [@receiver.diagnostics, @outcome.diagnostics], type: outcome.type, instance: chained)
      }
    }
  }
  let callee_value = entry_expression(view, callee, span, depth + 1)
  if callee_value.reason != "" { return ExprOutcome(reason: callee_value.reason, at: callee_value.at, diagnostics: callee_value.diagnostics) }
  let anchor = expression_anchor(callee)
  let callee_at = if anchor == "" { span } else { name_token(view.text, span, "", anchor, false) ?? span }
  if let instance = callee_value.instance {
    let call_signatures = instance_call_signatures(instance, 0)
    if !call_signatures.is_empty() {
      let spans = call_argument_spans(view, span, callee_at)
      let call = entry_overload_call(view, callee_at, call_signatures, instance.types, arguments, spans, [], span, depth + 1)
      if call.reason != "" {
        var at = callee_at
        if let given = call.at { at = given }
        return ExprOutcome(reason: call.reason, at:, diagnostics: [@callee_value.diagnostics, @call.diagnostics])
      }
      return ExprOutcome(reason: "", diagnostics: [@callee_value.diagnostics, @call.diagnostics], type: call.type, instance: chained_instance(instance.types, view.ids, call.type))
    }
  }
  guard let member = callee_value.type else { return ExprOutcome(reason: "entry expression", at: span, diagnostics: callee_value.diagnostics) }
  let stripped = strip_nullable(member)
  if stripped == .NamedType(["any"], []) or stripped == .NamedType(["unknown"], []) {
    var diagnostics = callee_value.diagnostics
    for argument in arguments {
      let outcome = entry_expression(view, argument, span, depth + 1)
      diagnostics = [@diagnostics, @outcome.diagnostics]
      if outcome.reason != "" { return ExprOutcome(reason: outcome.reason, at: outcome.at, diagnostics:) }
    }
    return ExprOutcome(reason: "", diagnostics:, type: .NamedType(["any"], []))
  }
  if let .FunctionType(_, _, _) = stripped {
    let spans = call_argument_spans(view, span, callee_at)
    let call = entry_function_check(view, stripped, callee_at, arguments, spans, span, depth + 1)
    return ExprOutcome(reason: call.reason, at: call.at, diagnostics: [@callee_value.diagnostics, @call.diagnostics], type: call.type)
  }
  ExprOutcome(reason: "entry expression", at: span, diagnostics: callee_value.diagnostics)
}

pure entry_optional_access(view: EntryEnv, inner: model.ValueExpression, member: Str, span: model.Span, depth: Int) -> ExprOutcome {
  let receiver = entry_expression(view, inner, span, depth + 1)
  return receiver when receiver.reason != ""
  guard let known = receiver.type else { return ExprOutcome(reason: "entry expression", at: span, diagnostics: receiver.diagnostics) }
  let stripped = strip_nullable(known)
  let accessed = entry_member(view, ExprOutcome(reason: "", diagnostics: receiver.diagnostics, type: stripped), member, span)
  return ExprOutcome(reason: accessed.reason, at: accessed.at, diagnostics: accessed.diagnostics) when accessed.reason != ""
  guard let value = accessed.type else { return ExprOutcome(reason: "entry expression", at: span, diagnostics: accessed.diagnostics) }
  ExprOutcome(reason: "", diagnostics: accessed.diagnostics, type: make_union([value, .NamedType(["undefined"], [])]))
}

# An `as` assertion keeps the asserted type when the expression's type and the asserted type are comparable in either direction.
# Object type literals parse simple members as required, optional or literal properties; normalized types carry them as typed properties.
pure normalize_member_type(member: model.InterfaceMember) -> model.InterfaceMember {
  if let .ReadonlyMember(inner) = member { return normalize_member_type(inner) }
  if let .TypedProperty(name, optional, field) = member { return .TypedProperty(name, optional, normalize_object_type(field)) }
  if let .RequiredProperty(property) = member { return .TypedProperty(property.name, false, normalize_object_type(typeref_type(property.target))) }
  if let .OptionalProperty(property) = member { return .TypedProperty(property.name, true, normalize_object_type(typeref_type(property.target))) }
  if let .LiteralProperty(name, optional, literal) = member { return .TypedProperty(name, optional, .LiteralTypeNode(literal)) }
  if let .TypedIndex(name, key, field) = member { return .TypedIndex(name, normalize_object_type(key), normalize_object_type(field)) }
  member
}

pure normalize_object_type(target: model.SignatureType) -> model.SignatureType {
  if let .ObjectType(members) = target { return .ObjectType([normalize_member_type(member) for member in members]) }
  if let .UnionType(parts) = target { return make_union([normalize_object_type(part) for part in parts]) }
  if let .ArrayType(inner) = target { return .ArrayType(normalize_object_type(inner)) }
  target
}

pure entry_assertion(view: EntryEnv, inner: model.ValueExpression, written: model.SignatureType, span: model.Span, depth: Int) -> ExprOutcome {
  let outcome = entry_expression(view, inner, span, depth + 1)
  return outcome when outcome.reason != ""
  return outcome when written == .NamedType(["const"], [])
  if annotation_problem(written, view.scope, 0) != null {
    return ExprOutcome(reason: "entry expression", at: span, diagnostics: outcome.diagnostics)
  }
  let asserted = normalize_object_type(expand_annotation(view, written))
  let known = outcome.type ?? .NamedType(["any"], [])
  guard let to_asserted = declared_compare(view, known, asserted) else {
    return ExprOutcome(reason: "entry expression", at: span, diagnostics: outcome.diagnostics)
  }
  if ! to_asserted {
    guard let from_asserted = declared_compare(view, asserted, known) else {
      return ExprOutcome(reason: "entry expression", at: span, diagnostics: outcome.diagnostics)
    }
    if ! from_asserted {
      return ExprOutcome(reason: "entry expression", at: span, diagnostics: outcome.diagnostics)
    }
  }
  ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: asserted)
}

# A prefix or postfix increment or decrement has numeric type after its operand checks.
pure numeric_update(view: EntryEnv, target: model.ValueExpression, span: model.Span, depth: Int) -> ExprOutcome {
  let operand = entry_expression(view, target, span, depth + 1)
  return ExprOutcome(reason: operand.reason, at: operand.at, diagnostics: operand.diagnostics) when operand.reason != ""
  ExprOutcome(reason: "", diagnostics: operand.diagnostics, type: .NamedType(["number"], []))
}

pure numeric_type(target: model.SignatureType?) -> Bool {
  return false when target == null
  let known = target ?? .NamedType(["any"], [])
  return true when known == .NamedType(["number"], [])
  if let .LiteralTypeNode(.NumberLiteral(_)) = known { return true }
  false
}

pure string_type(target: model.SignatureType?) -> Bool {
  return false when target == null
  let known = target ?? .NamedType(["any"], [])
  return true when known == .NamedType(["string"], [])
  if let .LiteralTypeNode(.StringLiteral(_)) = known { return true }
  false
}

pure any_type(target: model.SignatureType?) -> Bool {
  return true when target == null
  target == .NamedType(["any"], [])
}

# The result type of a unary operator: numeric operators over numbers, strings or any yield number, and `void` discards its operand.
pure unary_result(operator: model.UnaryOperator, operand: model.SignatureType?) -> model.SignatureType? {
  let number: model.SignatureType = .NamedType(["number"], [])
  return .NamedType(["undefined"], []) when operator == .VoidOperator
  return number when numeric_type(operand) or string_type(operand) or any_type(operand)
  null
}

pure binary_result(left: model.SignatureType?, operator: model.BinaryOperator, right: model.SignatureType?) -> model.SignatureType? {
  let number: model.SignatureType = .NamedType(["number"], [])
  let string: model.SignatureType = .NamedType(["string"], [])
  let boolean: model.SignatureType = .NamedType(["boolean"], [])
  if operator == .Add {
    return string when string_type(left) or string_type(right)
    return number when numeric_type(left) and numeric_type(right)
    return .NamedType(["any"], []) when any_type(left) or any_type(right)
    return null
  }
  if operator in [model.Subtract, model.Multiply, model.Divide, model.Remainder, model.Exponent] {
    return number when numeric_type(left) and numeric_type(right)
    return .NamedType(["any"], []) when any_type(left) or any_type(right)
    return null
  }
  if operator in [model.StrictEqual, model.NotEqual, model.StrictNotEqual, model.Less, model.Greater, model.LessEqual, model.GreaterEqual, model.LooseEqual, model.InstanceOf, model.InOperator] {
    return boolean
  }
  if operator in [model.BitwiseAnd, model.BitwiseOr, model.BitwiseXor, model.ShiftLeft, model.ShiftRight, model.UnsignedShiftRight] {
    return number when numeric_type(left) and numeric_type(right)
    return number when any_type(left) or any_type(right)
    return null
  }
  if operator in [model.LogicalOr, model.NullishCoalescing] {
    return .NamedType(["any"], []) when any_type(left) or any_type(right)
    guard let lhs = left else { return null }
    guard let rhs = right else { return null }
    return make_union([strip_nullable(lhs), rhs])
  }
  if operator == .LogicalAnd {
    return .NamedType(["any"], []) when any_type(left) or any_type(right)
    guard let lhs = left else { return null }
    guard let rhs = right else { return null }
    return make_union([lhs, rhs])
  }
  return .NamedType(["any"], []) when any_type(left) or any_type(right)
  null
}

# Contextual typing for literals under a declared target: a fresh array literal against an array or tuple target and a ternary keeps the branch shapes the target expects, so tuple elements check as tuples instead of widened arrays.
pure contextual_plain_type(view: EntryEnv, expression: model.ValueExpression, span: model.Span, depth: Int) -> model.SignatureType? {
  let outcome = entry_expression(view, expression, span, depth + 1)
  outcome.type
}

pure contextual_or_plain(view: EntryEnv, expression: model.ValueExpression, target: model.SignatureType, span: model.Span, depth: Int) -> model.SignatureType? {
  if let refined = contextual_type(view, expression, target, span, depth + 1) { return refined }
  contextual_plain_type(view, expression, span, depth + 1)
}

pure contextual_type(view: EntryEnv, expression: model.ValueExpression, target: model.SignatureType, span: model.Span, depth: Int) -> model.SignatureType? {
  return null when depth > 32
  if let .ParenthesizedValue(inner) = expression { return contextual_type(view, inner, target, span, depth + 1) }
  if let .AsExpression(inner, asserted) = expression {
    if asserted == .NamedType(["const"], []) { return contextual_type(view, inner, target, span, depth + 1) }
  }
  var wanted = target
  if let .ParenthesizedType(inner) = wanted { wanted = inner }
  if let .ReadonlyType(inner) = wanted { wanted = inner }
  if let .Ternary(condition, yes, no) = expression {
    guard let first = contextual_or_plain(narrowed_condition(view, condition, true), yes, wanted, span, depth + 1) else { return null }
    guard let second = contextual_or_plain(narrowed_condition(view, condition, false), no, wanted, span, depth + 1) else { return null }
    return make_union([first, second])
  }
  if let .ArrayLiteral(elements, _) = expression {
    if let .ArrayType(item) = wanted {
      return .ArrayType(.NamedType(["any"], [])) when elements.is_empty()
      let parts: List[model.SignatureType] = collect {
        for element in elements {
          return null when element == .Omitted
          if let .SpreadValue(inner) = element {
            guard let spread = contextual_plain_type(view, inner, span, depth + 1) else { return null }
            yield spread_item_type(spread)
            continue
          }
          guard let known = contextual_or_plain(view, element, item, span, depth + 1) else { return null }
          yield known
        }
      }
      return .ArrayType(make_union(parts))
    }
    if let .TupleType(target_elements) = wanted {
      guard elements.len() == target_elements.len() else { return null }
      let mapped: List[model.TupleElement] = collect {
        for i in range(elements.len()) {
          return null when elements[i] == .Omitted or elements[i] is .SpreadValue(_)
          let expected = target_elements[i].target
          guard let known = contextual_or_plain(view, elements[i], expected, span, depth + 1) else { return null }
          yield model.TupleElement(label: target_elements[i].label, marker: target_elements[i].marker, target: known)
        }
      }
      return .TupleType(mapped)
    }
    return null
  }
  if let .ObjectLiteral(elements, _) = expression {
    if let .ObjectType(target_members) = normalize_object_type(wanted) {
      let members: List[model.InterfaceMember] = collect {
        for element in elements {
          return null when element.computed != null or element.name == ""
          let field = unquoted_literal(element.name)
          var expected: model.SignatureType? = null
          for member in target_members {
            if let .TypedProperty(name, _, field_type) = member {
              if name == field { expected = field_type }
            }
          }
          if let initializer = element.initializer {
            var typed: model.SignatureType? = null
            if let found_type = expected { typed = contextual_type(view, initializer, found_type, span, depth + 1) }
            if typed == null { typed = contextual_plain_type(view, initializer, span, depth + 1) }
            guard let known = typed else { return null }
            yield .TypedProperty(field, false, known)
          } else if let Ok(local) = view.locals.get(field) {
            yield .TypedProperty(field, false, local.type)
          } else {
            return null
          }
        }
      }
      return .ObjectType(members)
    }
    return null
  }
  contextual_plain_type(view, expression, span, depth + 1)
}

# An assignment expression evaluates its right side and checks the left side accepts it; the expression's type is the assigned value's.
pure entry_assignment(view: EntryEnv, left: model.ValueExpression, operator: model.AssignmentOperator, right: model.ValueExpression, span: model.Span, depth: Int) -> ExprOutcome {
  let outcome = entry_expression(view, right, span, depth + 1)
  return outcome when outcome.reason != ""
  guard let known = assignable_value_type(outcome) else {
    # An assigned expression that already reported its diagnostics recovers as the any tsc infers rather than refusing.
    return ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: .NamedType(["any"], [])) when !outcome.diagnostics.is_empty()
    return ExprOutcome(reason: "entry expression", at: span, diagnostics: outcome.diagnostics)
  }
  if operator != .Assign {
    # A compound assignment combines the target's current type with the right side, so numeric and string targets keep their type.
    let combine = if operator == .AddAssign { model.Add } else { model.Subtract }
    var current: model.SignatureType? = null
    if let .ReadName(name_raw) = left {
      let name = model.plain_name(name_raw)
      if let Ok(local) = view.locals.get(name) { current = local.type }
    } else if let .PropertyAccess(inner, member) = left {
      let receiver = entry_expression(view, inner, span, depth + 1)
      return receiver when receiver.reason != ""
      let accessed = entry_member(view, receiver, member, span)
      return accessed when accessed.reason != ""
      current = accessed.type
    } else if let .Indexed(base, index) = left {
      let receiver = entry_expression(view, base, span, depth + 1)
      return receiver when receiver.reason != ""
      let key = entry_expression(view, index, span, depth + 1)
      return key when key.reason != ""
      var key_type: model.SignatureType = .NamedType(["any"], [])
      if let known_key = key.type { key_type = known_key }
      current = indexed_target(view, receiver, key_type)
    }
    var computed: model.SignatureType? = null
    if let existing = current { computed = binary_result(existing, combine, known) }
    if computed == null { computed = binary_result(null, combine, null) }
    guard let result = computed else { return ExprOutcome(reason: "entry expression", at: span, diagnostics: outcome.diagnostics) }
    return ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: result)
  }
  if let .ReadName(name_raw) = left {
    let name = model.plain_name(name_raw)
    guard let current = view.locals.get(name) else { return ExprOutcome(reason: f"unknown value '{name}'", at: span, diagnostics: outcome.diagnostics) }
    var assigned = known
    var ok = declared_compare(view, assigned, current.type)
    if ok != true {
      if let contextual = contextual_type(view, right, current.type, span, depth + 1) {
        if declared_compare(view, contextual, current.type) == true {
          assigned = contextual
          ok = true
        }
      }
    }
    guard let accepted = ok else {
      return ExprOutcome(reason: "entry expression", at: span, diagnostics: outcome.diagnostics)
    }
    if ! accepted {
      let at = name_token(view.text, span, "", name, false) ?? span
      let message = f"Type '{assignment_display(known, current.type)}' is not assignable to type '{type_display(current.type, false, 0)}'."
      return ExprOutcome(reason: "", diagnostics: [@outcome.diagnostics, problem(view.file, at, "TS2322", message)], type: known)
    }
    return ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: assigned)
  }
  if let .PropertyAccess(inner, member) = left {
    let receiver = entry_expression(view, inner, span, depth + 1)
    return receiver when receiver.reason != ""
    let accessed = entry_member(view, receiver, member, span)
    return accessed when accessed.reason != ""
    let diagnostics = [@outcome.diagnostics, @receiver.diagnostics, @accessed.diagnostics]
    guard let current = accessed.type else { return ExprOutcome(reason: "entry expression", at: span, diagnostics:) }
    var assigned = known
    var ok = declared_compare(view, assigned, current)
    if ok != true {
      if let contextual = contextual_type(view, right, current, span, depth + 1) {
        if declared_compare(view, contextual, current) == true {
          assigned = contextual
          ok = true
        }
      }
    }
    guard let accepted = ok else {
      return ExprOutcome(reason: "entry expression", at: span, diagnostics:)
    }
    if ! accepted {
      let at = name_token(view.text, span, "", member, false) ?? span
      let message = f"Type '{assignment_display(known, current)}' is not assignable to type '{type_display(current, false, 0)}'."
      return ExprOutcome(reason: "", diagnostics: [@diagnostics, problem(view.file, at, "TS2322", message)], type: known)
    }
    return ExprOutcome(reason: "", diagnostics:, type: assigned)
  }
  if let .Indexed(base_expression, index_expression) = left {
    let receiver = entry_expression(view, base_expression, span, depth + 1)
    return receiver when receiver.reason != ""
    let key = entry_expression(view, index_expression, span, depth + 1)
    return key when key.reason != ""
    let diagnostics = [@outcome.diagnostics, @receiver.diagnostics, @key.diagnostics]
    var key_type: model.SignatureType = .NamedType(["any"], [])
    if let known_key = key.type { key_type = known_key }
    guard let current = indexed_target(view, receiver, key_type) else {
      return ExprOutcome(reason: "entry expression", at: span, diagnostics:)
    }
    var assigned = known
    var ok = declared_compare(view, assigned, current)
    if ok != true {
      if let contextual = contextual_type(view, right, current, span, depth + 1) {
        if declared_compare(view, contextual, current) == true {
          assigned = contextual
          ok = true
        }
      }
    }
    guard let accepted = ok else {
      return ExprOutcome(reason: "entry expression", at: span, diagnostics:)
    }
    if ! accepted {
      let at = expression_anchor(base_expression)
      var located = span
      if at != "" { if let found = name_token(view.text, span, "", at, false) { located = found } }
      let message = f"Type '{assignment_display(known, current)}' is not assignable to type '{type_display(current, false, 0)}'."
      return ExprOutcome(reason: "", diagnostics: [@diagnostics, problem(view.file, located, "TS2322", message)], type: known)
    }
    return ExprOutcome(reason: "", diagnostics:, type: assigned)
  }
  ExprOutcome(reason: "entry expression", at: span, diagnostics: outcome.diagnostics)
}

# The standard library objects and constructors whose members the entry checker models. Callers gate these shapes on the declaration environment.
pure object_constructor_type() -> model.SignatureType {
  let any: model.SignatureType = .NamedType(["any"], [])
  let object: model.SignatureType = .NamedType(["object"], [])
  let proto: model.SignatureType = make_union([object, .NamedType(["null"], [])])
  let key: model.SignatureType = make_union([.NamedType(["string"], []), .NamedType(["number"], []), .NamedType(["symbol"], [])])
  let members: List[model.InterfaceMember] = [
    .TypedProperty("create", false, .FunctionType([], [model.Parameter("o", .RequiredParameter, proto)], any)),
    .TypedProperty("setPrototypeOf", false, .FunctionType([], [model.Parameter("o", .RequiredParameter, any), model.Parameter("proto", .RequiredParameter, proto)], any)),
    .TypedProperty("getPrototypeOf", false, .FunctionType([], [model.Parameter("o", .RequiredParameter, any)], any)),
    .TypedProperty("getOwnPropertyDescriptor", false, .FunctionType([], [model.Parameter("o", .RequiredParameter, any), model.Parameter("p", .RequiredParameter, key)], make_union([property_descriptor_type(), .NamedType(["undefined"], [])]))),
    .TypedProperty("defineProperty", false, .FunctionType([], [model.Parameter("o", .RequiredParameter, any), model.Parameter("p", .RequiredParameter, key), model.Parameter("attributes", .RequiredParameter, property_descriptor_type())], any)),
  ]
  (.ObjectType(members))
}

pure property_descriptor_type() -> model.SignatureType {
  let any: model.SignatureType = .NamedType(["any"], [])
  let boolean: model.SignatureType = .NamedType(["boolean"], [])
  let void_type: model.SignatureType = .NamedType(["void"], [])
  let members: List[model.InterfaceMember] = [
    .TypedProperty("configurable", true, boolean),
    .TypedProperty("enumerable", true, boolean),
    .TypedProperty("value", true, any),
    .TypedProperty("writable", true, boolean),
    .TypedProperty("get", true, .FunctionType([], [], any)),
    .TypedProperty("set", true, .FunctionType([], [model.Parameter("value", .RequiredParameter, any)], void_type)),
  ]
  (.ObjectType(members))
}

pure promise_constructor_type() -> model.SignatureType {
  let any: model.SignatureType = .NamedType(["any"], [])
  let promise: model.SignatureType = .NamedType(["Promise"], [any])
  let members: List[model.InterfaceMember] = [
    .TypedProperty("resolve", false, .FunctionType([], [model.Parameter("value", .OptionalParameter, any)], promise)),
    .TypedProperty("reject", false, .FunctionType([], [model.Parameter("reason", .OptionalParameter, any)], promise)),
    .TypedProperty("all", false, .FunctionType([], [model.Parameter("values", .RequiredParameter, any)], .NamedType(["Promise"], [.ArrayType(any)]))),
    .TypedProperty("allSettled", false, .FunctionType([], [model.Parameter("values", .RequiredParameter, any)], .NamedType(["Promise"], [.ArrayType(any)]))),
    .TypedProperty("race", false, .FunctionType([], [model.Parameter("values", .RequiredParameter, any)], .NamedType(["Promise"], [any]))),
  ]
  (.ObjectType(members))
}

pure symbol_constructor_type() -> model.SignatureType {
  let text: model.SignatureType = make_union([.NamedType(["string"], []), .NamedType(["number"], [])])
  (.FunctionType([], [model.Parameter("description", .OptionalParameter, text)], .NamedType(["symbol"], [])))
}

pure global_value_type(name: Str) -> model.SignatureType? {
  return object_constructor_type() when name == "Object"
  return promise_constructor_type() when name == "Promise"
  return symbol_constructor_type() when name == "Symbol"
  let value = model.Parameter("value", .OptionalParameter, .NamedType(["any"], []))
  return .FunctionType([], [value], .NamedType(["string"], [])) when name == "String"
  return .FunctionType([], [value], .NamedType(["number"], [])) when name == "Number"
  return .FunctionType([], [value], .NamedType(["boolean"], [])) when name == "Boolean"
  return .NamedType(["any"], []) when error_constructor(name)
  null
}

pure error_constructor(name: Str) -> Bool {
  name in ["Error", "EvalError", "RangeError", "ReferenceError", "SyntaxError", "TypeError", "URIError"]
}

pure error_instance_type() -> model.SignatureType {
  let members: List[model.InterfaceMember] = [
    .TypedProperty("name", false, .NamedType(["string"], [])),
    .TypedProperty("message", false, .NamedType(["string"], [])),
    .TypedProperty("stack", false, .NamedType(["string"], [])),
  ]
  (.ObjectType(members))
}

# A constructed standard error object carries its usual string `name`, `message` and `stack` members; the optional message argument checks as a string.
# The instance members an ambient class shape declares as fields and methods; its constructor is the default zero-argument one class_shape retains.
pure ambient_class_members(shape: model.ClassDeclaration) -> List[model.InterfaceMember] {
  let members: List[model.InterfaceMember] = collect {
    for member in shape.members {
      continue when member.static or member.private
      if let .Field(annotation) = member.kind {
        var target: model.SignatureType = .NamedType(["any"], [])
        if let written = annotation { target = written }
        yield .TypedProperty(member.name, false, target)
      } else if let .Method(signature) = member.kind {
        let parameters = [model.Parameter(parameter.name, parameter.kind, parameter.target) for parameter in signature.parameters]
        yield .TypedProperty(member.name, false, .FunctionType(signature.type_parameters, parameters, signature.result))
      }
    }
  }
  members
}

# The written type of an ambient callable object for a diagnostic that names the constructed value.
pure ambient_object_type(shape: AmbientCallableSet) -> model.SignatureType {
  let members: List[model.InterfaceMember] = collect {
    for name in shape.members.keys() {
      if let Ok(signatures) = shape.members.get(name) {
        if signatures.is_empty() {
          yield .TypedProperty(name, false, .NamedType(["any"], []))
        } else {
          let first = signatures[0]
          let parameters = [model.Parameter(parameter.name, handler_parameter_kind(parameter), parameter.target) for parameter in first.parameters]
          var result: model.SignatureType = .NamedType(["any"], [])
          if let found = first.result { result = found }
          yield .TypedProperty(name, false, .FunctionType(first.type_parameters, parameters, result))
        }
      }
    }
  }
  (.ObjectType(members))
}

pure entry_construct(view: EntryEnv, callee: model.ValueExpression, arguments: List[model.ValueExpression]?, span: model.Span, depth: Int) -> ExprOutcome {
  if let .ReadName(name_raw) = callee {
    let name = model.plain_name(name_raw)
    if let Ok(local) = view.locals.get(name) {
      if let .ConstructorType(type_parameters, parameters, result, _) = local.type {
        return ExprOutcome(reason: "entry expression", at: span, diagnostics: []) unless type_parameters.is_empty()
        let items = arguments ?? []
        let at = name_token(view.text, span, "", name, false) ?? span
        let spans = call_argument_spans(view, span, at)
        return entry_parameter_call(view, parameters, result, at, items, spans, span, depth + 1)
      }
    }
    if let instance = declared_instance(view, name) {
      let constructors = instance_construct_signatures(instance, 0)
      if !constructors.is_empty() {
        let items = arguments ?? []
        let at = name_token(view.text, span, "", name, false) ?? span
        let site = entry_span_site(view.entry, span, at)
        var argument_spans: List[model.Span] = []
        var supplied: List[model.CallTypeArgument] = []
        if let found = site {
          argument_spans = found.arguments
          supplied = found.type_arguments
        }
        let outcome = entry_overload_call(view, at, constructors, instance.types, items, argument_spans, supplied, span, depth + 1)
        if outcome.reason != "" {
          var failed = at
          if let given = outcome.at { failed = given }
          return ExprOutcome(reason: outcome.reason, at: failed, diagnostics: outcome.diagnostics)
        }
        return ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: outcome.type, instance: outcome.instance)
      }
    }
    if name == "Promise" and environment.value_known(view.env, name) {
      let items = arguments ?? []
      let at = name_token(view.text, span, "", name, false) ?? span
      var element: model.SignatureType = .NamedType(["unknown"], [])
      if let site = entry_span_site(view.entry, span, at) {
        if !site.type_arguments.is_empty() { element = site.type_arguments[0].target }
      }
      return ExprOutcome(reason: "Unsupported constructor argument", at: span, diagnostics: []) when items.len() > 1
      var diagnostics: List[model.Diagnostic] = []
      if items.len() == 1 {
        let any: model.SignatureType = .NamedType(["any"], [])
        let unknown: model.SignatureType = .NamedType(["unknown"], [])
        let void_type: model.SignatureType = .NamedType(["void"], [])
        let resolve = model.Parameter("resolve", .RequiredParameter, .FunctionType([], [model.Parameter("value", .RequiredParameter, unknown)], void_type))
        let reject = model.Parameter("reject", .RequiredParameter, .FunctionType([], [model.Parameter("reason", .OptionalParameter, any)], void_type))
        let executor: model.SignatureType = .FunctionType([], [resolve, reject], void_type)
        var argument_spans: List[model.Span] = []
        if let site = entry_span_site(view.entry, span, at) { argument_spans = site.arguments }
        var argument_at = span
        if !argument_spans.is_empty() { argument_at = argument_spans[0] }
        let outcome = entry_argument(view, items[0], executor, false, argument_at, span, depth + 1)
        diagnostics = [@diagnostics, @outcome.diagnostics]
        if outcome.reason != "" { return ExprOutcome(reason: outcome.reason, at: outcome.at, diagnostics:) }
      }
      return ExprOutcome(reason: "", diagnostics:, type: .NamedType(["Promise"], [element]))
    }
    if error_constructor(name) and environment.value_known(view.env, name) {
      let items = arguments ?? []
      var diagnostics: List[model.Diagnostic] = []
      for i in range(items.len()) {
        return ExprOutcome(reason: "Unsupported constructor argument", at: span, diagnostics: []) when i > 0
        let outcome = entry_argument(view, items[i], .NamedType(["string"], []), true, span, span, depth + 1)
        diagnostics = [@diagnostics, @outcome.diagnostics]
        if outcome.reason != "" { return ExprOutcome(reason: outcome.reason, at: outcome.at, diagnostics:) }
      }
      return ExprOutcome(reason: "", diagnostics:, type: error_instance_type())
    }
    if let Ok(local) = view.locals.get(name) {
      if local.type is .FunctionType(_, _, _) or local.instance != null {
        return constructed_without_signature(view, arguments ?? [], span, depth + 1, [])
      }
    }
    if let Ok(shape) = view.classes.get(name) {
      let items = arguments ?? []
      let at = name_token(view.text, span, "", name, false) ?? span
      let spans = call_argument_spans(view, span, at)
      return entry_parameter_call(view, [], .ObjectType(ambient_class_members(shape)), at, items, spans, span, depth + 1)
    }
    if let Ok(shape) = view.objects.get(name) {
      let items = arguments ?? []
      if !shape.calls.is_empty() { return constructed_without_signature(view, items, span, depth + 1, []) }
      let at = name_token(view.text, span, "", name, false) ?? span
      let shown = type_display(ambient_object_type(shape), false, 0)
      return constructed_nonconstructable(view, at, shown, items, span, depth + 1, [])
    }
  }
  let outcome = entry_expression(view, callee, span, depth + 1)
  if outcome.reason != "" { return ExprOutcome(reason: outcome.reason, at: outcome.at, diagnostics: outcome.diagnostics) }
  if let known = outcome.type {
    if known == .NamedType(["any"], []) or known == .NamedType(["unknown"], []) {
      return constructed_arguments(view, arguments ?? [], span, depth + 1, outcome.diagnostics)
    }
    if known is .FunctionType(_, _, _) {
      return constructed_without_signature(view, arguments ?? [], span, depth + 1, outcome.diagnostics)
    }
    if let .ConstructorType(type_parameters, _, result, _) = known {
      return ExprOutcome(reason: "Unsupported constructor", at: span, diagnostics: outcome.diagnostics) unless type_parameters.is_empty()
      return constructed_unchecked(view, arguments ?? [], result, span, depth + 1, outcome.diagnostics)
    }
    if let .ObjectType(members) = known {
      for member in members {
        if let .ConstructSignature(signature) = member {
          return ExprOutcome(reason: "Unsupported constructor", at: span, diagnostics: outcome.diagnostics) unless signature.type_parameters.is_empty()
          return constructed_unchecked(view, arguments ?? [], signature.result, span, depth + 1, outcome.diagnostics)
        }
      }
    }
  }
  if outcome.type != null or outcome.instance != null or outcome.ambient != null {
    var shown = ""
    if let instance = outcome.instance { shown = instance.declaration }
    if shown == "" {
      var fallback = "any"
      if let known = outcome.type { fallback = constructable_display(known) }
      shown = fallback
    }
    let at = name_token(view.text, span, "", expression_anchor(callee), false) ?? span
    return constructed_nonconstructable(view, at, shown, arguments ?? [], span, depth + 1, outcome.diagnostics)
  }
  ExprOutcome(reason: "Unsupported constructor", at: span, diagnostics: [])
}

# A constructor type from the declaration library yields its result type after its arguments check as expressions; parameter assignability against declaration-only interfaces stays unmodeled.
pure constructed_unchecked(view: EntryEnv, arguments: List[model.ValueExpression], result: model.SignatureType, span: model.Span, depth: Int, carried: List[model.Diagnostic]) -> ExprOutcome {
  let checked = constructed_arguments(view, arguments, span, depth, carried)
  return checked when checked.reason != ""
  ExprOutcome(reason: "", diagnostics: checked.diagnostics, type: result)
}

# Constructing a function-typed target with no construct signature reports TS7009 and yields the any tsc infers, after checking the arguments as expressions.
pure constructed_without_signature(view: EntryEnv, arguments: List[model.ValueExpression], span: model.Span, depth: Int, carried: List[model.Diagnostic]) -> ExprOutcome {
  let checked = constructed_arguments(view, arguments, span, depth, carried)
  return checked when checked.reason != ""
  return checked when !view.no_implicit_any
  let diagnostic = problem(view.file, span, "TS7009", "'new' expression, whose target lacks a construct signature, implicitly has an 'any' type.")
  ExprOutcome(reason: "", diagnostics: [@checked.diagnostics, diagnostic], type: checked.type)
}

# Constructing a non-function value reports TS2351 naming its written type and yields the any tsc infers, after checking the arguments as expressions.
pure constructed_nonconstructable(view: EntryEnv, callee_at: model.Span, shown: Str, arguments: List[model.ValueExpression], span: model.Span, depth: Int, carried: List[model.Diagnostic]) -> ExprOutcome {
  let checked = constructed_arguments(view, arguments, span, depth, carried)
  return checked when checked.reason != ""
  let diagnostic = problem(view.file, callee_at, "TS2351", f"This expression is not constructable.\n  Type '{shown}' has no construct signatures.")
  ExprOutcome(reason: "", diagnostics: [@checked.diagnostics, diagnostic], type: checked.type)
}

# The type name TS2351 prints: primitives name their wrapper object, as tsc writes them.
pure constructable_display(value: model.SignatureType) -> Str {
  let shown = type_display(value, false, 0)
  return "String" when shown == "string"
  return "Number" when shown == "number"
  return "Boolean" when shown == "boolean"
  return "Symbol" when shown == "symbol"
  return "BigInt" when shown == "bigint"
  shown
}

# The any a failed `new` yields after its arguments check as expressions (post-error recovery after TS7009/TS2351).
pure constructed_arguments(view: EntryEnv, arguments: List[model.ValueExpression], span: model.Span, depth: Int, carried: List[model.Diagnostic]) -> ExprOutcome {
  var diagnostics = carried
  for argument in arguments {
    let outcome = entry_expression(view, argument, span, depth + 1)
    diagnostics = [@diagnostics, @outcome.diagnostics]
    if outcome.reason != "" { return ExprOutcome(reason: outcome.reason, at: outcome.at, diagnostics:) }
  }
  ExprOutcome(reason: "", diagnostics:, type: .NamedType(["any"], []))
}

pure entry_named_call(view: EntryEnv, name: Str, arguments: List[model.ValueExpression], span: model.Span, depth: Int) -> ExprOutcome {
  let at = name_token(view.text, span, "", name, false) ?? span
  if let Ok(shape) = view.objects.get(name) {
    if shape.calls.is_empty() { return ExprOutcome(reason: "Unsupported call to imported function", at:, diagnostics: []) }
    return entry_ambient_call(view, at, arguments, shape.calls, span, depth + 1)
  }
  var signatures: List[DefaultSignature] = []
  var linked_name = ""
  if let Ok(list) = view.overloads.get(name) {
    signatures = list
    if let Ok(linked) = view.functions.get(name) { linked_name = linked }
  } else if let Ok(linked) = view.functions.get(name) {
    var export_name = name
    if let Ok(written) = view.export_names.get(name) { export_name = written }
    let members = view.exports.get(linked) ?? {}
    if let Ok(binding) = members.get(export_name) {
      if let .DefaultFunction(signature) = binding {
        signatures = [signature]
        linked_name = linked
      }
    }
  }
  if !signatures.is_empty() {
    # The called module's own interfaces and aliases plus the entry's imported and root ones: a parameter typed by an imported interface compares through both.
    var types = view.entry_types
    if linked_name != "" {
      if let Ok(found) = view.types.get(linked_name) {
        for {key: k, value: v} in found.interfaces { types.interfaces[k] = v }
        for {key: k, value: v} in found.aliases { types.aliases[k] = v }
      }
    }
    let site = entry_span_site(view.entry, span, at)
    var argument_spans: List[model.Span] = []
    var supplied: List[model.CallTypeArgument] = []
    if let found = site {
      argument_spans = found.arguments
      supplied = found.type_arguments
    }
    let outcome = entry_overload_call(view, at, signatures, types, arguments, argument_spans, supplied, span, depth + 1)
    if outcome.reason != "" {
      var failed = at
      if let given = outcome.at { failed = given }
      return ExprOutcome(reason: outcome.reason, at: failed, diagnostics: outcome.diagnostics)
    }
    return ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: outcome.type, instance: outcome.instance)
  }
  if let Ok(local) = view.locals.get(name) {
    if let instance = local.instance {
      let call_signatures = instance_call_signatures(instance, 0)
      if !call_signatures.is_empty() {
        let site = entry_span_site(view.entry, span, at)
        var argument_spans: List[model.Span] = []
        if let found = site { argument_spans = found.arguments }
        let outcome = entry_overload_call(view, at, call_signatures, instance.types, arguments, argument_spans, [], span, depth + 1)
        if outcome.reason != "" {
          var failed = at
          if let given = outcome.at { failed = given }
          return ExprOutcome(reason: outcome.reason, at: failed, diagnostics: outcome.diagnostics)
        }
        let chained = chained_instance(instance.types, view.ids, outcome.type)
        return ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: outcome.type, instance: chained)
      }
    }
    if let .FunctionType(_, _, _) = local.type {
      let spans = call_argument_spans(view, span, at)
      var supplied: List[model.CallTypeArgument] = []
      if let site = entry_span_site(view.entry, span, at) { supplied = site.type_arguments }
      return entry_function_check(view, local.type, at, arguments, spans, span, depth + 1, supplied)
    }
    if local.type == .NamedType(["any"], []) or local.type == .NamedType(["unknown"], []) {
      var diagnostics: List[model.Diagnostic] = []
      for argument in arguments {
        let outcome = entry_expression(view, argument, span, depth + 1)
        diagnostics = [@diagnostics, @outcome.diagnostics]
        if outcome.reason != "" { return ExprOutcome(reason: outcome.reason, at: outcome.at, diagnostics:) }
      }
      return ExprOutcome(reason: "", diagnostics:, type: .NamedType(["any"], []))
    }
  }
  if let Ok(handler) = view.handlers.get(name) {
    let spans = call_argument_spans(view, span, at)
    var supplied: List[model.CallTypeArgument] = []
    if let site = entry_span_site(view.entry, span, at) { supplied = site.type_arguments }
    return entry_function_check(view, handler_type(handler), at, arguments, spans, span, depth + 1, supplied)
  }
  if let declared = declared_instance(view, name) {
    let call_signatures = instance_call_signatures(declared, 0)
    if !call_signatures.is_empty() {
      let site = entry_span_site(view.entry, span, at)
      var argument_spans: List[model.Span] = []
      var supplied: List[model.CallTypeArgument] = []
      if let found = site {
        argument_spans = found.arguments
        supplied = found.type_arguments
      }
      let outcome = entry_overload_call(view, at, call_signatures, declared.types, arguments, argument_spans, supplied, span, depth + 1)
      if outcome.reason != "" {
        var failed = at
        if let given = outcome.at { failed = given }
        return ExprOutcome(reason: outcome.reason, at: failed, diagnostics: outcome.diagnostics)
      }
      let chained = chained_instance(declared.types, view.ids, outcome.type)
      return ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: outcome.type, instance: chained)
    }
  }
  let declared_functions = declared_function_signatures(view, name)
  if !declared_functions.is_empty() {
    let site = entry_span_site(view.entry, span, at)
    var argument_spans: List[model.Span] = []
    var supplied: List[model.CallTypeArgument] = []
    if let found = site {
      argument_spans = found.arguments
      supplied = found.type_arguments
    }
    let types = declared_function_types(view, declared_functions)
    let outcome = entry_overload_call(view, at, declared_functions, types, arguments, argument_spans, supplied, span, depth + 1)
    if outcome.reason != "" {
      var failed = at
      if let given = outcome.at { failed = given }
      return ExprOutcome(reason: outcome.reason, at: failed, diagnostics: outcome.diagnostics)
    }
    let chained = chained_instance(types, view.ids, outcome.type)
    return ExprOutcome(reason: "", diagnostics: outcome.diagnostics, type: outcome.type, instance: chained)
  }
  if environment.value_known(view.env, name) {
    if let known = global_value_type(name) {
      if let .FunctionType(_, _, _) = known {
        let spans = call_argument_spans(view, span, at)
        return entry_function_check(view, known, at, arguments, spans, span, depth + 1)
      }
      if known == .NamedType(["any"], []) {
        var diagnostics: List[model.Diagnostic] = []
        for argument in arguments {
          let outcome = entry_expression(view, argument, span, depth + 1)
          diagnostics = [@diagnostics, @outcome.diagnostics]
          if outcome.reason != "" { return ExprOutcome(reason: outcome.reason, at: outcome.at, diagnostics:) }
        }
        return ExprOutcome(reason: "", diagnostics:, type: known)
      }
    }
    return ExprOutcome(reason: f"Unsupported global value '{name}'", at:, diagnostics: [])
  }
  ExprOutcome(reason: f"unknown value '{name}'", at:, diagnostics: [])
}

# The first identifier an expression mentions, used to locate a body statement in the source text.
pure expression_anchor(expression: model.ValueExpression) -> Str {
  if let .ReadName(name_raw) = expression { let name = model.plain_name(name_raw); return name }
  if let .Apply(callee, _) = expression { return expression_anchor(callee) }
  if let .OptionalCall(callee, _) = expression { return expression_anchor(callee) }
  if let .PropertyAccess(inner, _) = expression { return expression_anchor(inner) }
  if let .OptionalAccess(inner, _) = expression { return expression_anchor(inner) }
  if let .Indexed(inner, _) = expression { return expression_anchor(inner) }
  if let .OptionalIndex(inner, _) = expression { return expression_anchor(inner) }
  if let .NonNull(inner) = expression { return expression_anchor(inner) }
  if let .ParenthesizedValue(inner) = expression { return expression_anchor(inner) }
  if let .AsExpression(inner, _) = expression { return expression_anchor(inner) }
  if let .AwaitValue(inner) = expression { return expression_anchor(inner) }
  if let .Assignment(left, _, _) = expression { return expression_anchor(left) }
  if let .Binary(left, _, _) = expression { return expression_anchor(left) }
  if let .Ternary(condition, _, _) = expression { return expression_anchor(condition) }
  if let .Construct(callee, _) = expression { return expression_anchor(callee) }
  if let .Update(inner, _) = expression { return expression_anchor(inner) }
  if let .PrefixUpdate(_, inner) = expression { return expression_anchor(inner) }
  if let .Unary(_, inner) = expression { return expression_anchor(inner) }
  if let .Negate(inner) = expression { return expression_anchor(inner) }
  if let .TypeOfValue(inner) = expression { return expression_anchor(inner) }
  if let .SpreadValue(inner) = expression { return expression_anchor(inner) }
  if let .Sequence(left, _) = expression { return expression_anchor(left) }
  ""
}

pure statement_anchor(statement: model.FunctionStatement) -> Str {
  if let .Evaluate(expression) = statement { return expression_anchor(expression) }
  if let .Declaration(_, declarators) = statement {
    for declarator in declarators {
      if let .NamePattern(name_raw) = declarator.target { let name = model.plain_name(name_raw); return name }
    }
    return ""
  }
  if let .Reassign(name, _) = statement { return model.plain_name(name) }
  if let .LocalFunction(function) = statement { return function.name }
  if let .ReturnValue(expression) = statement { return expression_anchor(expression) }
  if let .ThrowValue(expression) = statement { return expression_anchor(expression) }
  if let .IfElse(condition, _, _) = statement { return expression_anchor(condition) }
  if let .Conditional(condition, _) = statement { return expression_anchor(condition) }
  if let .While(condition, _) = statement { return expression_anchor(condition) }
  if let .DoWhile(_, condition) = statement { return expression_anchor(condition) }
  if let .ForEach(_, _, iterable, _) = statement { return expression_anchor(iterable) }
  if let .ForLoop(init, _, _, _) = statement {
    if let start = init {
      if let .InitDeclaration(_, declarators) = start {
        for declarator in declarators {
          if let .NamePattern(name_raw) = declarator.target { let name = model.plain_name(name_raw); return name }
        }
        return ""
      }
      if let .InitExpression(expression) = start { return expression_anchor(expression) }
    }
  }
  if let .Try(tried, _, _) = statement {
    guard !tried.statements.is_empty() else { return "" }
    return statement_anchor(tried.statements[0])
  }
  if let .NestedBlock(suite) = statement {
    guard !suite.statements.is_empty() else { return "" }
    return statement_anchor(suite.statements[0])
  }
  ""
}

# The source spans of a body's statements, located in order by their anchor identifiers inside the enclosing statement.
pure body_spans(text: Str, start: Int, limit: Int, statements: List[model.FunctionStatement]) -> List[model.Span] {
  var cursor = start
  let starts: List[Int] = collect {
    for statement in statements {
      let anchor = statement_anchor(statement)
      var found = cursor
      if anchor != "" {
        var located = false
        for token in binder.identifiers(text, cursor, limit) {
          let word = text.byte_slice(token.start, token.end - token.start)
          if word == anchor and !located {
            found = token.start
            cursor = token.end
            located = true
          }
        }
      }
      yield found
    }
  }
  let tightened: List[model.Span] = collect {
    for i in range(starts.len()) {
      var end = limit
      if i + 1 < starts.len() { end = starts[i + 1] }
      var began = starts[i]
      if end < began { end = began }
      yield model.Span(start: began, end:)
    }
  }
  tightened
}

# A parameter binding walk's result: the locals extended by the pattern's names and any member diagnostics.
type BindingOutcome = {reason: Str, at: model.Span? = null, locals: Map[LocalBinding], diagnostics: List[model.Diagnostic]}

# The object type left after a destructuring pattern takes the named properties, for a rest binding.
pure object_without_members(source: model.SignatureType, names: List[Str]) -> model.SignatureType {
  if let .ObjectType(members) = source {
    return .ObjectType(collect {
      for member in members {
        if let .TypedProperty(name, _, _) = member {
          continue when name in names
        } else if let .RequiredProperty(property) = member {
          continue when property.name in names
        } else if let .OptionalProperty(property) = member {
          continue when property.name in names
        }
        yield member
      }
    })
  }
  .NamedType(["any"], [])
}

# Bind the names a destructuring pattern declares from the pattern's annotation type: object properties read their declared member type, array elements their element type.
pure bind_pattern(view: EntryEnv, locals0: Map[LocalBinding], pattern: model.Pattern, annotation: model.SignatureType?, span: model.Span, depth: Int) -> BindingOutcome {
  return BindingOutcome(reason: "nested pattern", at: span, locals: locals0, diagnostics: []) when depth > 16
  if let .NamePattern(name_raw) = pattern {
    let name = model.plain_name(name_raw)
    var locals = locals0
    if name != "" and name not in locals {
      var target: model.SignatureType = .NamedType(["any"], [])
      if let written = annotation { target = expand_annotation(view, written) }
      locals[name] = LocalBinding(target)
    }
    return BindingOutcome(reason: "", locals:, diagnostics: [])
  }
  var source: model.SignatureType = .NamedType(["any"], [])
  if let written = annotation { source = expand_annotation(view, written) }
  if let .ObjectPattern(properties, _) = pattern {
    var locals = locals0
    var diagnostics: List[model.Diagnostic] = []
    var destructured = []
    for property in properties {
      let at = property.span ?? span
      if property.rest {
        let bound = bind_pattern(view, locals, property.target, object_without_members(source, destructured), at, depth + 1)
        if bound.reason != "" { return BindingOutcome(reason: bound.reason, at: bound.at, locals:, diagnostics: [@diagnostics, @bound.diagnostics]) }
        locals = bound.locals
        diagnostics = [@diagnostics, @bound.diagnostics]
        continue
      }
      let key = unquoted_literal(property.key)
      if property.computed != null or key == "" {
        let bound = bind_pattern(view, locals, property.target, null, at, depth + 1)
        if bound.reason != "" { return BindingOutcome(reason: bound.reason, at: bound.at, locals:, diagnostics: [@diagnostics, @bound.diagnostics]) }
        locals = bound.locals
        diagnostics = [@diagnostics, @bound.diagnostics]
        continue
      }
      if key not in destructured { destructured += [key] }
      let member = entry_member(view, ExprOutcome(reason: "", diagnostics: [], type: source), key, at)
      if member.reason != "" { return BindingOutcome(reason: member.reason, at: member.at, locals: locals0, diagnostics: [@diagnostics, @member.diagnostics]) }
      var value: model.SignatureType = .NamedType(["any"], [])
      if let known = member.type { value = known }
      let bound = bind_pattern(view, locals, property.target, value, at, depth + 1)
      if bound.reason != "" { return BindingOutcome(reason: bound.reason, at: bound.at, locals:, diagnostics: [@diagnostics, @member.diagnostics, @bound.diagnostics]) }
      locals = bound.locals
      diagnostics = [@diagnostics, @member.diagnostics, @bound.diagnostics]
    }
    return BindingOutcome(reason: "", locals:, diagnostics:)
  }
  if let .ArrayPattern(elements, _) = pattern {
    var locals = locals0
    var diagnostics: List[model.Diagnostic] = []
    for i in range(elements.len()) {
      let element = elements[i]
      guard let target = element.target else { continue }
      var item = destructured_type(source, i)
      if element.rest { item = .ArrayType(item) }
      let bound = bind_pattern(view, locals, target, item, span, depth + 1)
      if bound.reason != "" { return BindingOutcome(reason: bound.reason, at: bound.at, locals:, diagnostics: [@diagnostics, @bound.diagnostics]) }
      locals = bound.locals
      diagnostics = [@diagnostics, @bound.diagnostics]
    }
    return BindingOutcome(reason: "", locals:, diagnostics:)
  }
  BindingOutcome(reason: "", locals: locals0, diagnostics: [])
}

pure bind_parameters(view: EntryEnv, locals0: Map[LocalBinding], parameters: List[model.ParameterBinding], span: model.Span) -> BindingOutcome {
  var locals = locals0
  var diagnostics: List[model.Diagnostic] = []
  for parameter in parameters {
    continue when parameter.kind == .ThisParameter
    # Pattern nesting counts from zero so a function expression reached deep in an expression walk keeps its own budget.
    let bound = bind_pattern(view, locals, parameter.target, parameter.annotation, span, 0)
    if bound.reason != "" { return BindingOutcome(reason: bound.reason, at: bound.at, locals:, diagnostics: [@diagnostics, @bound.diagnostics]) }
    locals = bound.locals
    diagnostics = [@diagnostics, @bound.diagnostics]
  }
  BindingOutcome(reason: "", locals:, diagnostics:)
}

# Walk an arrow function body: bind annotated parameters, then check each statement in order.
pure entry_function_body(view: EntryEnv, function: model.FunctionValue, span: model.Span, depth: Int) -> BodyOutcome {
  return BodyOutcome(reason: "nested function body", at: span, diagnostics: [], env: view) when depth > 64
  var locals = view.locals
  if "this" not in locals { locals["this"] = LocalBinding(.NamedType(["any"], [])) }
  let bound = bind_parameters(view, locals, function.parameters, span)
  if bound.reason != "" { return BodyOutcome(reason: bound.reason, at: bound.at, diagnostics: bound.diagnostics, env: view) }
  let inner = with_locals(view, bound.locals)
  if let .ArrowBlock(suite) = function.body {
    let walked = entry_suite(inner, suite, span, depth + 1)
    return BodyOutcome(reason: walked.reason, at: walked.at, diagnostics: [@bound.diagnostics, @walked.diagnostics], env: walked.env)
  }
  if let .Concise(expression) = function.body {
    let outcome = entry_expression(inner, expression, span, depth + 1)
    return BodyOutcome(reason: outcome.reason, at: outcome.at, diagnostics: [@bound.diagnostics, @outcome.diagnostics], env: inner)
  }
  BodyOutcome(reason: "entry function body", at: span, diagnostics: bound.diagnostics, env: inner)
}

pure entry_suite(view: EntryEnv, suite: model.Suite, span: model.Span, depth: Int) -> BodyOutcome {
  return BodyOutcome(reason: "nested statements", at: span, diagnostics: [], env: view) when depth > 64
  let spans = body_spans(view.text, span.start, span.end, suite.statements)
  var state = view
  var diagnostics: List[model.Diagnostic] = []
  for i in range(suite.statements.len()) {
    var at = span
    if i < spans.len() { at = spans[i] }
    let part = entry_statement(state, suite.statements[i], at, depth + 1)
    diagnostics = [@diagnostics, @part.diagnostics]
    if part.reason != "" {
      var failed = at
      if let given = part.at { failed = given }
      return BodyOutcome(reason: part.reason, at: failed, diagnostics:, env: state)
    }
    state = part.env
  }
  BodyOutcome(reason: "", diagnostics:, env: state)
}

# Walking a body for its result type: the returned expression types so far, diagnostics and the environment after the statement.
type ReturnOutcome = {
  reason: Str,
  at: model.Span? = null,
  diagnostics: List[model.Diagnostic],
  types: List[model.SignatureType],
  env: EntryEnv,
}

pure entry_returns(view: EntryEnv, statement: model.FunctionStatement, span: model.Span, depth: Int, found: List[model.SignatureType]) -> ReturnOutcome {
  if let .ReturnValue(expression) = statement {
    let outcome = entry_expression(view, expression, span, depth + 1)
    if outcome.reason != "" {
      var at = span
      if let given = outcome.at { at = given }
      return ReturnOutcome(reason: outcome.reason, at:, diagnostics: outcome.diagnostics, types: found, env: view)
    }
    let types = if let known = outcome.type { [@found, known] } else { found }
    return ReturnOutcome(reason: "", diagnostics: outcome.diagnostics, types:, env: view)
  }
  if let .IfElse(condition, then_suite, else_suite) = statement {
    let checked = entry_expression(view, condition, span, depth + 1)
    if checked.reason != "" {
      var at = span
      if let given = checked.at { at = given }
      return ReturnOutcome(reason: checked.reason, at:, diagnostics: checked.diagnostics, types: found, env: view)
    }
    let yes = entry_suite_returns(narrowed_condition(view, condition, true), then_suite, span, depth + 1, found)
    if yes.reason != "" {
      return ReturnOutcome(reason: yes.reason, at: yes.at, diagnostics: [@checked.diagnostics, @yes.diagnostics], types: yes.types, env: view)
    }
    let narrowed_no = narrowed_condition(view, condition, false)
    let no = entry_suite_returns(narrowed_no, else_suite, span, depth + 1, yes.types)
    if no.reason != "" {
      return ReturnOutcome(reason: no.reason, at: no.at, diagnostics: [@checked.diagnostics, @yes.diagnostics, @no.diagnostics], types: no.types, env: view)
    }
    let diagnostics = [@checked.diagnostics, @yes.diagnostics, @no.diagnostics]
    if else_suite.statements.is_empty() and suite_exits(then_suite) { return ReturnOutcome(reason: "", diagnostics:, types: no.types, env: narrowed_no) }
    if then_suite.statements.is_empty() and suite_exits(else_suite) { return ReturnOutcome(reason: "", diagnostics:, types: no.types, env: narrowed_condition(view, condition, true)) }
    return ReturnOutcome(reason: "", diagnostics:, types: no.types, env: no.env)
  }
  if let .Conditional(condition, body) = statement {
    let checked = entry_expression(view, condition, span, depth + 1)
    if checked.reason != "" {
      var at = span
      if let given = checked.at { at = given }
      return ReturnOutcome(reason: checked.reason, at:, diagnostics: checked.diagnostics, types: found, env: view)
    }
    let narrowed_yes = narrowed_condition(view, condition, true)
    let walked = entry_suite_returns(narrowed_yes, body, span, depth + 1, found)
    if walked.reason != "" { return ReturnOutcome(reason: walked.reason, at: walked.at, diagnostics: [@checked.diagnostics, @walked.diagnostics], types: walked.types, env: walked.env) }
    if suite_exits(body) { return ReturnOutcome(reason: "", diagnostics: [@checked.diagnostics, @walked.diagnostics], types: walked.types, env: narrowed_condition(view, condition, false)) }
    return ReturnOutcome(reason: "", diagnostics: [@checked.diagnostics, @walked.diagnostics], types: walked.types, env: settle_branch_env(view, narrowed_yes, walked.env))
  }
  if let .While(condition, body) = statement {
    let checked = entry_expression(view, condition, span, depth + 1)
    if checked.reason != "" { return ReturnOutcome(reason: checked.reason, at: checked.at, diagnostics: checked.diagnostics, types: found, env: view) }
    let walked = entry_suite_returns(view, body, span, depth + 1, found)
    return ReturnOutcome(reason: walked.reason, at: walked.at, diagnostics: [@checked.diagnostics, @walked.diagnostics], types: walked.types, env: walked.env)
  }
  if let .ForLoop(init, condition, update, body) = statement {
    let started = entry_loop_init(view, init, span, depth + 1)
    if started.reason != "" { return ReturnOutcome(reason: started.reason, at: started.at, diagnostics: started.diagnostics, types: found, env: started.env) }
    var diagnostics = started.diagnostics
    if let test = condition {
      let checked = entry_expression(started.env, test, span, depth + 1)
      diagnostics = [@diagnostics, @checked.diagnostics]
      if checked.reason != "" { return ReturnOutcome(reason: checked.reason, at: checked.at, diagnostics:, types: found, env: started.env) }
    }
    if let step = update {
      let checked = entry_expression(started.env, step, span, depth + 1)
      diagnostics = [@diagnostics, @checked.diagnostics]
      if checked.reason != "" { return ReturnOutcome(reason: checked.reason, at: checked.at, diagnostics:, types: found, env: started.env) }
    }
    let walked = entry_suite_returns(started.env, body, span, depth + 1, found)
    return ReturnOutcome(reason: walked.reason, at: walked.at, diagnostics: [@diagnostics, @walked.diagnostics], types: walked.types, env: walked.env)
  }
  if let .ForEach(_, target, iterable, body) = statement {
    let source = entry_expression(view, iterable, span, depth + 1)
    if source.reason != "" { return ReturnOutcome(reason: source.reason, at: source.at, diagnostics: source.diagnostics, types: found, env: view) }
    let item = destructured_type(source.type ?? .NamedType(["any"], []), 0)
    let bound = entry_loop_target(view, target, item, span, depth + 1)
    if bound.reason != "" { return ReturnOutcome(reason: bound.reason, at: bound.at, diagnostics: [@source.diagnostics, @bound.diagnostics], types: found, env: view) }
    let walked = entry_suite_returns(bound.env, body, span, depth + 1, found)
    return ReturnOutcome(reason: walked.reason, at: walked.at, diagnostics: [@source.diagnostics, @bound.diagnostics, @walked.diagnostics], types: walked.types, env: walked.env)
  }
  if let .Switch(subject, clauses) = statement {
    let checked = entry_expression(view, subject, span, depth + 1)
    if checked.reason != "" { return ReturnOutcome(reason: checked.reason, at: checked.at, diagnostics: checked.diagnostics, types: found, env: view) }
    var state = view
    var clause_view = view
    var types = found
    var diagnostics = checked.diagnostics
    for clause in clauses {
      if let .Case(test) = clause {
        let outcome = entry_expression(state, test, span, depth + 1)
        diagnostics = [@diagnostics, @outcome.diagnostics]
        if outcome.reason != "" { return ReturnOutcome(reason: outcome.reason, at: outcome.at, diagnostics:, types:, env: view) }
        if let narrowed = narrowed_switch_clause(view, subject, test) { clause_view = narrowed } else { clause_view = state }
        continue
      }
      continue when clause == .DefaultCase
      let walked = entry_returns(clause_view, clause, span, depth + 1, types)
      diagnostics = [@diagnostics, @walked.diagnostics]
      if walked.reason != "" { return ReturnOutcome(reason: walked.reason, at: walked.at, diagnostics:, types: walked.types, env: walked.env) }
      types = walked.types
      state = walked.env
      clause_view = state
    }
    return ReturnOutcome(reason: "", diagnostics:, types:, env: state)
  }
  if let .NestedBlock(suite) = statement { return entry_suite_returns(view, suite, span, depth + 1, found) }
  let part = entry_statement(view, statement, span, depth + 1)
  if part.reason != "" { return ReturnOutcome(reason: part.reason, at: part.at, diagnostics: part.diagnostics, types: found, env: view) }
  ReturnOutcome(reason: "", diagnostics: part.diagnostics, types: found, env: part.env)
}

pure entry_suite_returns(view: EntryEnv, suite: model.Suite, span: model.Span, depth: Int, found0: List[model.SignatureType]) -> ReturnOutcome {
  return ReturnOutcome(reason: "nested statements", at: span, diagnostics: [], types: found0, env: view) when depth > 64
  let spans = body_spans(view.text, span.start, span.end, suite.statements)
  var state = view
  var types = found0
  var diagnostics: List[model.Diagnostic] = []
  for i in range(suite.statements.len()) {
    var at = span
    if i < spans.len() { at = spans[i] }
    let part = entry_returns(state, suite.statements[i], at, depth + 1, types)
    diagnostics = [@diagnostics, @part.diagnostics]
    types = part.types
    if part.reason != "" {
      var failed = at
      if let given = part.at { failed = given }
      return ReturnOutcome(reason: part.reason, at: failed, diagnostics:, types:, env: state)
    }
    state = part.env
  }
  ReturnOutcome(reason: "", diagnostics:, types:, env: state)
}

# Walk a function's body and give its result type: an annotation wins, otherwise the union of the returned expression types (void when nothing returns).
pure entry_function_result(view: EntryEnv, function: model.FunctionValue, span: model.Span, depth: Int, receiver: model.SignatureType? = null) -> ReturnOutcome {
  return ReturnOutcome(reason: "nested function body", at: span, diagnostics: [], types: [], env: view) when depth > 64
  var locals = view.locals
  if let known = receiver {
    locals["this"] = LocalBinding(known)
  } else if "this" not in locals {
    locals["this"] = LocalBinding(.NamedType(["any"], []))
  }
  let bound = bind_parameters(view, locals, function.parameters, span)
  if bound.reason != "" { return ReturnOutcome(reason: bound.reason, at: bound.at, diagnostics: bound.diagnostics, types: [], env: view) }
  let inner = with_locals(view, bound.locals)
  var walked = ReturnOutcome(reason: "", diagnostics: [], types: [], env: inner)
  if let .ArrowBlock(suite) = function.body {
    walked = entry_suite_returns(inner, suite, span, depth + 1, [])
  } else if let .Concise(expression) = function.body {
    let outcome = entry_expression(inner, expression, span, depth + 1)
    if outcome.reason != "" {
      var at = span
      if let given = outcome.at { at = given }
      return ReturnOutcome(reason: outcome.reason, at:, diagnostics: [@bound.diagnostics, @outcome.diagnostics], types: [], env: inner)
    }
    let types: List[model.SignatureType] = if let known = outcome.type { [known] } else { [] }
    walked = ReturnOutcome(reason: "", diagnostics: outcome.diagnostics, types:, env: inner)
  }
  let diagnostics = [@bound.diagnostics, @walked.diagnostics]
  if walked.reason != "" {
    return ReturnOutcome(reason: walked.reason, at: walked.at, diagnostics:, types: [], env: inner)
  }
  if let annotated = function.result {
    return ReturnOutcome(reason: "", diagnostics:, types: [annotated], env: inner)
  }
  let widened = [widened_type(item) for item in walked.types]
  ReturnOutcome(reason: "", diagnostics:, types: widened, env: inner)
}

pure entry_declarator(view: EntryEnv, kind: model.VariableKind, declarator: model.Declarator, span: model.Span, depth: Int) -> BodyOutcome {
  if let .ArrayPattern(elements, _) = declarator.target {
    return BodyOutcome(reason: "entry declaration", at: span, diagnostics: [], env: view) when declarator.annotation != null
    guard let initializer = declarator.initializer else { return BodyOutcome(reason: "entry declaration", at: span, diagnostics: [], env: view) }
    let outcome = entry_expression(view, initializer, span, depth + 1)
    if outcome.reason != "" { return BodyOutcome(reason: outcome.reason, at: outcome.at, diagnostics: outcome.diagnostics, env: view) }
    let source = outcome.type ?? .NamedType(["any"], [])
    var locals = view.locals
    for i in range(elements.len()) {
      let element = elements[i]
      guard let target = element.target else { continue }
      if let .NamePattern(name_raw) = target {
        let name = model.plain_name(name_raw)
        locals[name] = LocalBinding(destructured_type(source, i))
      } else {
        return BodyOutcome(reason: "entry declaration", at: span, diagnostics: outcome.diagnostics, env: view)
      }
    }
    return BodyOutcome(reason: "", diagnostics: outcome.diagnostics, env: with_locals(view, locals))
  }
  var name = ""
  if let .NamePattern(written_raw) = declarator.target { let written = model.plain_name(written_raw); name = written }
  if name == "" { return BodyOutcome(reason: "entry declaration", at: span, diagnostics: [], env: view) }
    if let written = declarator.annotation {
      guard annotation_problem(written, view.scope, 0) == null else {
        return BodyOutcome(reason: "entry declaration", at: span, diagnostics: [], env: view)
      }
      let annotation = resolve_annotation(view, written)
      let checked = normalize_object_type(expand_annotation(view, written))
      if let initializer = declarator.initializer {
        let declared = if annotation == .ArrayType(.NamedType(["any"], [])) { true } else { false }
        if !declared {
          # The declared name is in scope inside its own initializer with the annotated type, so an arrow member may refer back to the object.
          var init_view = view
          if name != "" and name not in view.locals {
            var locals = view.locals
            locals[name] = LocalBinding(type: checked, wide: checked)
            init_view = with_locals(view, locals)
          }
          let outcome = entry_expression(init_view, initializer, span, depth + 1)
          if outcome.reason != "" { return BodyOutcome(reason: outcome.reason, at: outcome.at, diagnostics: outcome.diagnostics, env: view) }
          guard let known = outcome.type else {
            var locals = view.locals
            locals[name] = LocalBinding(annotation)
            return BodyOutcome(reason: "", diagnostics: outcome.diagnostics, env: with_locals(view, locals))
          }
          var assigned = known
          var ok = declared_compare(view, assigned, checked)
          if ok != true {
            if let contextual = contextual_type(view, initializer, checked, span, depth + 1) {
              if declared_compare(view, contextual, checked) == true {
                assigned = contextual
                ok = true
              }
            }
          }
          guard let accepted = ok else {
            return BodyOutcome(reason: "entry declaration", at: span, diagnostics: outcome.diagnostics, env: view)
          }
          if ! accepted {
            let at = name_token(view.text, span, "", name, false) ?? span
            let message = f"Type '{assignment_display(known, annotation)}' is not assignable to type '{type_display(annotation, false, 0)}'."
            return BodyOutcome(reason: "", diagnostics: [@outcome.diagnostics, problem(view.file, at, "TS2322", message)], env: view)
          }
          var locals = view.locals
          locals[name] = LocalBinding(type: checked, wide: checked)
          return BodyOutcome(reason: "", diagnostics: outcome.diagnostics, env: with_locals(view, locals))
        }
      }
      var locals = view.locals
      locals[name] = LocalBinding(type: checked, wide: checked)
      return BodyOutcome(reason: "", diagnostics: [], env: with_locals(view, locals))
    }
    if let initializer = declarator.initializer {
      if let .ArrayLiteral(elements, _) = initializer {
        if elements.is_empty() {
          var locals = view.locals
          locals[name] = LocalBinding(.ArrayType(.NamedType(["any"], [])))
          return BodyOutcome(reason: "", diagnostics: [], env: with_locals(view, locals))
        }
      }
      let outcome = entry_expression(view, initializer, span, depth + 1)
      if outcome.reason != "" { return BodyOutcome(reason: outcome.reason, at: outcome.at, diagnostics: outcome.diagnostics, env: view) }
      guard let inferred = outcome.type else {
        return BodyOutcome(reason: "entry declaration", at: span, diagnostics: outcome.diagnostics, env: view) when outcome.diagnostics.is_empty()
        var locals = view.locals
        locals[name] = LocalBinding(.NamedType(["any"], []))
        return BodyOutcome(reason: "", diagnostics: outcome.diagnostics, env: with_locals(view, locals))
      }
      var known = inferred
      if kind != .Const { known = widened_type(inferred) }
      if initializer is .ObjectLiteral(_, _) or initializer is .ArrayLiteral(_, _) { known = widen_stored(known) }
      var locals = view.locals
      locals[name] = LocalBinding(type: known, instance: outcome.instance)
      return BodyOutcome(reason: "", diagnostics: outcome.diagnostics, env: with_locals(view, locals))
    }
  BodyOutcome(reason: "entry declaration", at: span, diagnostics: [], env: view)
}

# The bound type of one element of an array or tuple pattern over a source type; opaque and any sources bind any.
pure destructured_type(source: model.SignatureType, index: Int) -> model.SignatureType {
  if let .ArrayType(item) = source { return item }
  if let .TupleType(elements) = source {
    return elements[index].target when index >= 0 and index < elements.len()
    return .NamedType(["undefined"], [])
  }
  if let .UnionType(parts) = source {
    let found: List[model.SignatureType] = collect {
      for part in parts {
        continue when nullable_part(part)
        yield destructured_type(part, index)
      }
    }
    return make_union(found) when !found.is_empty()
  }
  .NamedType(["any"], [])
}

# The initializer part of a `for` loop: a declaration binds its names for the condition, update and body; an expression evaluates.
pure entry_loop_init(view: EntryEnv, init: model.ForInit?, span: model.Span, depth: Int) -> BodyOutcome {
  if let start = init {
    if let .InitDeclaration(kind, declarators) = start {
      var state = view
      var diagnostics: List[model.Diagnostic] = []
      for declarator in declarators {
        let outcome = entry_declarator(state, kind, declarator, span, depth + 1)
        diagnostics = [@diagnostics, @outcome.diagnostics]
        if outcome.reason != "" { return BodyOutcome(reason: outcome.reason, at: outcome.at, diagnostics:, env: state) }
        state = outcome.env
      }
      return BodyOutcome(reason: "", diagnostics:, env: state)
    }
    if let .InitExpression(expression) = start {
      let outcome = entry_expression(view, expression, span, depth + 1)
      return BodyOutcome(reason: outcome.reason, at: outcome.at, diagnostics: outcome.diagnostics, env: view)
    }
  }
  BodyOutcome(reason: "", diagnostics: [], env: view)
}

# Bind a loop target pattern to the iterated element type: names bind directly and array patterns destructure.
pure entry_loop_target(view: EntryEnv, target: model.ForEachTarget, item: model.SignatureType, span: model.Span, depth: Int) -> BodyOutcome {
  if let .Declared(_, declarators) = target {
    var locals = view.locals
    for declarator in declarators {
      if let .NamePattern(name_raw) = declarator.target {
        let name = model.plain_name(name_raw)
        locals[name] = LocalBinding(item)
      } else if let .ArrayPattern(elements, _) = declarator.target {
        for i in range(elements.len()) {
          let element = elements[i]
          if let inner = element.target {
            if let .NamePattern(name_raw) = inner {
              let name = model.plain_name(name_raw)
              locals[name] = LocalBinding(destructured_type(item, i))
            } else {
              return BodyOutcome(reason: "entry declaration", at: span, diagnostics: [], env: view)
            }
          }
        }
      } else {
        return BodyOutcome(reason: "entry declaration", at: span, diagnostics: [], env: view)
      }
    }
    return BodyOutcome(reason: "", diagnostics: [], env: with_locals(view, locals))
  }
  if let .Existing(expression) = target {
    let outcome = entry_expression(view, expression, span, depth + 1)
    return BodyOutcome(reason: outcome.reason, at: outcome.at, diagnostics: outcome.diagnostics, env: view)
  }
  BodyOutcome(reason: "entry declaration", at: span, diagnostics: [], env: view)
}

# Check one statement of an entry function body: expression statements, const and let declarations, reassignments, returns, throws, conditionals and blocks.
# The type after a truthiness or nullish guard proves a value present: null and undefined leave the union.
pure strip_nullish(target: model.SignatureType) -> model.SignatureType {
  if let .UnionType(parts) = target {
    let kept = [part for part in parts if !nullable_part(part)]
    return make_union(kept) when !kept.is_empty()
    return target
  }
  return .NamedType(["never"], []) when nullable_part(target)
  target
}

pure typeof_kind(kind: Str) -> Bool {
  kind in ["string", "number", "boolean", "symbol", "bigint", "undefined", "null", "function", "object"]
}

pure matches_typeof(kind: Str, part: model.SignatureType) -> Bool {
  if kind == "string" { return part == .NamedType(["string"], []) or part is .LiteralTypeNode(.StringLiteral(_)) or part is .TemplateType(_, _) }
  if kind == "number" { return part == .NamedType(["number"], []) or part is .LiteralTypeNode(.NumberLiteral(_)) }
  if kind == "boolean" { return part == .NamedType(["boolean"], []) or part is .LiteralTypeNode(.BooleanLiteral(_)) }
  return part == .NamedType(["symbol"], []) or part is .UniqueSymbol when kind == "symbol"
  return part == .NamedType(["bigint"], []) when kind == "bigint"
  if kind == "undefined" { return part == .NamedType(["undefined"], []) or part == .NamedType(["void"], []) }
  return part == .NamedType(["null"], []) when kind == "null"
  if kind == "function" { return part is .FunctionType(_, _, _) or part is .ConstructorType(_, _, _, _) }
  if part is .ObjectType(_) or part is .ArrayType(_) or part is .TupleType(_) or part == .NamedType(["null"], []) { return true }
  if let .NamedType(path, arguments) = part {
    if path.len() == 1 and arguments.is_empty() {
      return path[0] not in ["string", "number", "boolean", "symbol", "bigint", "undefined", "void", "never", "any", "unknown", "null"]
    }
    return true
  }
  false
}

pure narrowed_like(kind: Str, current: model.SignatureType) -> model.SignatureType {
  if typeof_kind(kind) {
    if let .UnionType(parts) = current {
      let matched = [part for part in parts if matches_typeof(kind, part)]
      return make_union(matched) when !matched.is_empty()
      return .NamedType([kind], [])
    }
    return current when matches_typeof(kind, current)
    return .NamedType([kind], [])
  }
  strip_nullish(current)
}

# The type remaining after a typeof guard proves the value is not that kind.
pure excluded_like(kind: Str, current: model.SignatureType) -> model.SignatureType {
  if let .UnionType(parts) = current {
    let kept = [part for part in parts if !matches_typeof(kind, part)]
    return make_union(kept)
  }
  return .NamedType(["never"], []) when matches_typeof(kind, current)
  current
}

# Every member of a declaration-backed interface instance with its parameters bound, inherited bases included, as normalized object members.
pure instance_object_members(instance: InterfaceInstance, depth: Int) -> List[model.InterfaceMember] {
  return [] when depth > 8
  var members: List[model.InterfaceMember] = []
  for base in instance.template.bases {
    if let .NamedType(path, arguments) = base {
      if path.len() == 1 {
        if let Ok(parent) = instance.types.interfaces.get(path[0]) {
          var bindings: List[TypeBinding] = []
          for i in range(parent.parameters.len()) {
            if i < arguments.len() {
              bindings += [TypeBinding(parent.parameters[i].name, substitute_bindings(arguments[i], instance.bindings))]
            } else if let fallback = parent.parameters[i].fallback {
              bindings += [TypeBinding(parent.parameters[i].name, substitute_bindings(fallback, instance.bindings))]
            } else {
              bindings += [TypeBinding(parent.parameters[i].name, .NamedType(["unknown"], []))]
            }
          }
          members += instance_object_members(InterfaceInstance(declaration: path[0], bindings:, template: parent, types: instance.types), depth + 1)
        }
      }
    }
  }
  if let normalized = normalize_members(instance.template.members) {
    for member in normalized {
      if let .TypedProperty(field, optional, target) = member {
        var value = substitute_bindings(target, instance.bindings)
        if optional { value = make_union([value, .NamedType(["undefined"], [])]) }
        members += [.TypedProperty(field, false, value)]
      } else if let .TypedIndex(field, key, target) = member {
        members += [.TypedIndex(field, substitute_bindings(key, instance.bindings), substitute_bindings(target, instance.bindings))]
      }
    }
  }
  members
}

# Narrow a local variable or one of its object properties after a guard condition; exclude removes the guarded kind instead of selecting it.
pure narrow_target(view: EntryEnv, locals: Map[LocalBinding], target: model.ValueExpression, kind: Str, exclude = false) -> Map[LocalBinding] {
  if let .ParenthesizedValue(inner) = target { return narrow_target(view, locals, inner, kind, exclude:) }
  if let .ReadName(name_raw) = target {
    let name = model.plain_name(name_raw)
    if let Ok(local) = locals.get(name) {
      var next = locals
      let narrowed = if exclude { excluded_like(kind, local.type) } else { narrowed_like(kind, local.type) }
      next[name] = LocalBinding(type: narrowed, instance: local.instance, wide: local.wide ?? local.type)
      return next
    }
    return locals
  }
  if let .PropertyAccess(inner, member) = target {
    if let .ReadName(name_raw) = inner {
      let name = model.plain_name(name_raw)
      if let Ok(local) = locals.get(name) {
        var local_type = normalize_object_type(interface_object_value(local.type, view.entry_types, 0) ?? local.type)
        if !(local_type is .ObjectType(_)) and local.type is .NamedType(_, _) {
          # A declaration-backed named interface narrows through its template members materialized as an object type.
          if let instance = global_receiver_instance(view, local.type) {
            local_type = normalize_object_type(.ObjectType(instance_object_members(instance, 0)))
          }
        }
        if let .ObjectType(members) = local_type {
          var changed = false
          let updated: List[model.InterfaceMember] = collect {
            for item in members {
              if let .TypedProperty(field, optional, field_type) = item {
                if field == member {
                  let narrowed = if exclude { excluded_like(kind, field_type) } else { narrowed_like(kind, field_type) }
                  # Dropping the optional marker is itself a narrowing a truthy guard performed.
                  if optional or narrowed != field_type { changed = true }
                  yield .TypedProperty(field, false, narrowed)
                } else { yield item }
              } else if let .RequiredProperty(property) = item {
                if property.name == member {
                  let original = typeref_type(property.target)
                  let narrowed = if exclude { excluded_like(kind, original) } else { narrowed_like(kind, original) }
                  if narrowed != original { changed = true }
                  yield .TypedProperty(property.name, false, narrowed)
                } else { yield item }
              } else if let .OptionalProperty(property) = item {
                if property.name == member {
                  let original = typeref_type(property.target)
                  let narrowed = if exclude { excluded_like(kind, original) } else { narrowed_like(kind, original) }
                  changed = true
                  yield .TypedProperty(property.name, false, narrowed)
                } else { yield item }
              } else {
                yield item
              }
            }
          }
          # A guard that leaves the member unchanged must not replace the holder's named type with its expanded object form.
          return locals unless changed
          var next = locals
          next[name] = LocalBinding(type: .ObjectType(updated), wide: local.wide ?? local.type)
          return next
        }
      }
    }
    return locals
  }
  locals
}

# Narrow the compared operand when the other side is null, undefined or a typeof string literal; `equal` says whether this flow knows the two operands equal.
pure narrow_compared(view: EntryEnv, locals: Map[LocalBinding], operand: model.ValueExpression, other: model.ValueExpression, equal: Bool) -> Map[LocalBinding] {
  if other == .ReadName("undefined") or other is .Scalar(.NullLiteral) {
    return locals when equal
    return narrow_target(view, locals, operand, "nonnull")
  }
  if let .Scalar(.StringLiteral(raw)) = other {
    if let .TypeOfValue(inner) = operand {
      return narrow_target(view, locals, inner, unquoted_literal(raw), exclude: !equal)
    }
  }
  locals
}

# Whether a union part's member at the discriminant name holds one of the case literal's values.
pure switch_member_matches(view: EntryEnv, part: model.SignatureType, member: Str, test: model.LiteralType) -> Bool {
  if let .ObjectType(members) = normalize_object_type(deep_interface_object(part, view.entry_types, 0)) {
    for item in members {
      if let .TypedProperty(name, _, field) = item {
        if name == member {
          if let .LiteralTypeNode(literal) = field { return literal_value(literal) == literal_value(test) }
          if let .UnionType(options) = field {
            for option in options {
              if let .LiteralTypeNode(literal) = option {
                return true when literal_value(literal) == literal_value(test)
              }
            }
          }
          return false
        }
      }
    }
  }
  false
}

pure switch_literal_matches(part: model.SignatureType, test: model.LiteralType) -> Bool {
  if let .LiteralTypeNode(literal) = part { return literal_value(literal) == literal_value(test) }
  if let .UnionType(options) = part {
    for option in options {
      if let .LiteralTypeNode(literal) = option {
        return true when literal_value(literal) == literal_value(test)
      }
    }
  }
  false
}

# The environment a switch clause body sees: a union subject keeps only the parts whose discriminant member holds the case literal.
pure narrowed_switch_clause(view: EntryEnv, subject: model.ValueExpression, test: model.ValueExpression) -> EntryEnv? {
  var wanted: model.LiteralType? = null
  if let .Scalar(.StringLiteral(raw)) = test { wanted = .StringLiteral(raw) }
  if let .Scalar(.NumberLiteral(raw)) = test { wanted = .NumberLiteral(raw) }
  guard let literal = wanted else { return null }
  if let .ReadName(name_raw) = subject {
    let name = model.plain_name(name_raw)
    if let Ok(local) = view.locals.get(name) {
      if let .UnionType(parts) = expand_annotation(view, local.type) {
        let kept = [part for part in parts if switch_literal_matches(part, literal)]
        if !kept.is_empty() and kept.len() < parts.len() {
          var locals = view.locals
          locals[name] = LocalBinding(type: make_union(kept), instance: local.instance, wide: local.wide ?? local.type)
          return with_locals(view, locals)
        }
      }
    }
    return null
  }
  if let .PropertyAccess(inner, member) = subject {
    if let .ReadName(name_raw) = inner {
      let name = model.plain_name(name_raw)
      if let Ok(local) = view.locals.get(name) {
        if let .UnionType(parts) = expand_annotation(view, local.type) {
          let kept = [part for part in parts if switch_member_matches(view, part, member, literal)]
          if !kept.is_empty() and kept.len() < parts.len() {
            var locals = view.locals
            locals[name] = LocalBinding(type: make_union(kept), instance: local.instance, wide: local.wide ?? local.type)
            return with_locals(view, locals)
          }
        }
      }
    }
  }
  null
}

# Narrow a local union by a discriminant comparison: `name.member === literal` keeps matching parts and `!==` drops them, matching tsc's narrowing on a literal-typed member.
pure narrow_discriminant(view: EntryEnv, locals: Map[LocalBinding], left: model.ValueExpression, right: model.ValueExpression, equal: Bool) -> Map[LocalBinding] {
  var bound_name = ""
  var member_name = ""
  var wanted: model.LiteralType? = null
  if let .PropertyAccess(inner, member) = left {
    if let .ReadName(name_raw) = inner {
      let name = model.plain_name(name_raw)
      bound_name = name
      member_name = member
      if let .Scalar(.StringLiteral(raw)) = right { wanted = .StringLiteral(raw) }
      if let .Scalar(.NumberLiteral(raw)) = right { wanted = .NumberLiteral(raw) }
    }
  }
  if wanted == null {
    if let .PropertyAccess(inner, member) = right {
      if let .ReadName(name_raw) = inner {
        let name = model.plain_name(name_raw)
        bound_name = name
        member_name = member
        if let .Scalar(.StringLiteral(raw)) = left { wanted = .StringLiteral(raw) }
        if let .Scalar(.NumberLiteral(raw)) = left { wanted = .NumberLiteral(raw) }
      }
    }
  }
  return locals when bound_name == "" or member_name == ""
  if let found = wanted {
    if let Ok(local) = locals.get(bound_name) {
      let expanded = expand_annotation(view, local.type)
      if let .UnionType(parts) = expanded {
        let kept = if equal {
          [part for part in parts if switch_member_matches(view, part, member_name, found)]
        } else {
          [part for part in parts if !switch_member_matches(view, part, member_name, found)]
        }
        if !kept.is_empty() and kept.len() < parts.len() {
          var next = locals
          next[bound_name] = LocalBinding(type: make_union(kept), instance: local.instance, wide: local.wide ?? local.type)
          return next
        }
      }
    }
  }
  locals
}

# Narrow the locals a guard condition proves in its truthy or falsy direction; nullable guards, typeof strings and conjunctions are followed.
pure narrowed_condition(view: EntryEnv, condition: model.ValueExpression, truthy: Bool) -> EntryEnv {
  with_locals(view, narrowed_locals(view, view.locals, condition, truthy))
}

pure narrowed_locals(view: EntryEnv, locals: Map[LocalBinding], condition: model.ValueExpression, truthy: Bool) -> Map[LocalBinding] {
  if let .ParenthesizedValue(inner) = condition { return narrowed_locals(view, locals, inner, truthy) }
  if let .Negate(inner) = condition { return narrowed_locals(view, locals, inner, !truthy) }
  if condition is .ReadName(_) or condition is .PropertyAccess(_, _) {
    return narrow_target(view, locals, condition, "nonnull") when truthy
    return locals
  }
  # A truthy optional chain proves its receiver present.
  if let .OptionalCall(inner, _) = condition {
    return narrow_target(view, locals, inner, "nonnull") when truthy
    return locals
  }
  if let .Apply(.OptionalAccess(inner, _), _) = condition {
    return narrow_target(view, locals, inner, "nonnull") when truthy
    return locals
  }
  if let .Apply(.OptionalCall(inner, _), _) = condition {
    return narrow_target(view, locals, inner, "nonnull") when truthy
    return locals
  }
  if let .Binary(left, operator, right) = condition {
    if operator == .LogicalAnd {
      return narrowed_locals(view, narrowed_locals(view, locals, left, truthy), right, truthy) when truthy
      return locals
    }
    if operator == .LogicalOr {
      return narrowed_locals(view, narrowed_locals(view, locals, left, truthy), right, truthy) when !truthy
      return locals
    }
    let not_equal = operator == .StrictNotEqual or operator == .NotEqual
    let strict_equal = operator == .StrictEqual or operator == .LooseEqual
    return locals unless not_equal or strict_equal
    let equal_now = if not_equal { !truthy } else { truthy }
    let first = narrow_compared(view, locals, left, right, equal_now)
    let second = narrow_compared(view, first, right, left, equal_now)
    return narrow_discriminant(view, second, left, right, equal_now)
  }
  locals
}

# Whether a statement always exits its enclosing function through a return or throw.
pure statement_exits(statement: model.FunctionStatement) -> Bool {
  if statement is .ReturnValue(_) or statement is .ThrowValue(_) or statement is .ReturnVoid { return true }
  if statement is .Break or statement is .Continue or statement is .BreakTo(_) or statement is .ContinueTo(_) { return true }
  if let .NestedBlock(suite) = statement { return !suite.statements.is_empty() and statement_exits(suite.statements[-1]) }
  if let .Conditional(_, body) = statement { return !body.statements.is_empty() and statement_exits(body.statements[-1]) }
  if let .IfElse(_, yes, no) = statement {
    return !yes.statements.is_empty() and !no.statements.is_empty() and statement_exits(yes.statements[-1]) and statement_exits(no.statements[-1])
  }
  false
}

# Whether a suite always exits through its last statement.
pure suite_exits(suite: model.Suite) -> Bool {
  return false when suite.statements.is_empty()
  statement_exits(suite.statements[-1])
}

# Drop the condition narrowing from a branch whose guard does not persist: locals the branch left as narrowed revert to the guard's outer view.
pure settle_branch_env(view: EntryEnv, narrowed: EntryEnv, walked: EntryEnv) -> EntryEnv {
  var locals = walked.locals
  for {key: name, value: original} in view.locals {
    if let Ok(after) = walked.locals.get(name) {
      if let Ok(shifted) = narrowed.locals.get(name) {
        if after == shifted and shifted != original { locals[name] = original }
      }
    }
  }
  with_locals(walked, locals)
}

pure entry_statement(view: EntryEnv, statement: model.FunctionStatement, span: model.Span, depth: Int) -> BodyOutcome {
  if let .Evaluate(expression) = statement {
    let outcome = entry_expression(view, expression, span, depth + 1)
    return BodyOutcome(reason: outcome.reason, at: outcome.at, diagnostics: outcome.diagnostics, env: view)
  }
  if let .Declaration(kind, declarators) = statement {
    var state = view
    var diagnostics: List[model.Diagnostic] = []
    for declarator in declarators {
      let outcome = entry_declarator(state, kind, declarator, span, depth + 1)
      diagnostics = [@diagnostics, @outcome.diagnostics]
      if outcome.reason != "" {
        return BodyOutcome(reason: outcome.reason, at: outcome.at, diagnostics:, env: outcome.env)
      }
      state = outcome.env
    }
    return BodyOutcome(reason: "", diagnostics:, env: state)
  }
  if let .Reassign(name_raw, expression) = statement {
    let name = model.plain_name(name_raw)
    guard let current = view.locals.get(name) else { return BodyOutcome(reason: "entry assignment", at: span, diagnostics: [], env: view) }
    let outcome = entry_expression(view, expression, span, depth + 1)
    if outcome.reason != "" { return BodyOutcome(reason: outcome.reason, at: outcome.at, diagnostics: outcome.diagnostics, env: view) }
    guard let known = outcome.type else { return BodyOutcome(reason: "entry assignment", at: span, diagnostics: outcome.diagnostics, env: view) }
    let declared_type = current.wide ?? current.type
    var assigned = known
    var ok = declared_compare(view, assigned, declared_type)
    if ok != true {
      if let contextual = contextual_type(view, expression, declared_type, span, depth + 1) {
        if declared_compare(view, contextual, declared_type) == true {
          assigned = contextual
          ok = true
        }
      }
    }
    guard let accepted = ok else {
      return BodyOutcome(reason: "entry assignment", at: span, diagnostics: outcome.diagnostics, env: view)
    }
    if ! accepted {
      let at = name_token(view.text, span, "", name, false) ?? span
      let message = f"Type '{assignment_display(known, declared_type)}' is not assignable to type '{type_display(declared_type, false, 0)}'."
      return BodyOutcome(reason: "", diagnostics: [@outcome.diagnostics, problem(view.file, at, "TS2322", message)], env: view)
    }
    # Assigning a narrower value narrows the local for the rest of the flow while the declared type stays the assignment target.
    var next = view.locals
    var kept_instance = current.instance
    if let given = outcome.instance { kept_instance = given }
    next[name] = LocalBinding(type: assigned, instance: kept_instance, wide: current.wide ?? current.type)
    return BodyOutcome(reason: "", diagnostics: outcome.diagnostics, env: with_locals(view, next))
  }
  if let .ReturnValue(expression) = statement {
    let outcome = entry_expression(view, expression, span, depth + 1)
    return BodyOutcome(reason: outcome.reason, at: outcome.at, diagnostics: outcome.diagnostics, env: view)
  }
  if let .ThrowValue(expression) = statement {
    let outcome = entry_expression(view, expression, span, depth + 1)
    return BodyOutcome(reason: outcome.reason, at: outcome.at, diagnostics: outcome.diagnostics, env: view)
  }
  if let .IfElse(condition, then_suite, else_suite) = statement {
    let checked = entry_expression(view, condition, span, depth + 1)
    if checked.reason != "" { return BodyOutcome(reason: checked.reason, at: checked.at, diagnostics: checked.diagnostics, env: view) }
    let narrowed_yes = narrowed_condition(view, condition, true)
    let yes = entry_suite(narrowed_yes, then_suite, span, depth + 1)
    if yes.reason != "" { return BodyOutcome(reason: yes.reason, at: yes.at, diagnostics: [@checked.diagnostics, @yes.diagnostics], env: view) }
    let narrowed_no = narrowed_condition(view, condition, false)
    let no = entry_suite(narrowed_no, else_suite, span, depth + 1)
    if no.reason != "" { return BodyOutcome(reason: no.reason, at: no.at, diagnostics: [@checked.diagnostics, @yes.diagnostics, @no.diagnostics], env: view) }
    let diagnostics = [@checked.diagnostics, @yes.diagnostics, @no.diagnostics]
    # An if whose branch exits narrows the flow after it by the opposite direction of the guard.
    if else_suite.statements.is_empty() and suite_exits(then_suite) { return BodyOutcome(reason: "", diagnostics:, env: narrowed_no) }
    if then_suite.statements.is_empty() and suite_exits(else_suite) { return BodyOutcome(reason: "", diagnostics:, env: narrowed_yes) }
    return BodyOutcome(reason: "", diagnostics:, env: settle_branch_env(view, narrowed_no, no.env))
  }
  if let .Conditional(condition, body) = statement {
    let checked = entry_expression(view, condition, span, depth + 1)
    if checked.reason != "" { return BodyOutcome(reason: checked.reason, at: checked.at, diagnostics: checked.diagnostics, env: view) }
    let narrowed_yes = narrowed_condition(view, condition, true)
    let walked = entry_suite(narrowed_yes, body, span, depth + 1)
    if walked.reason != "" { return BodyOutcome(reason: walked.reason, at: walked.at, diagnostics: [@checked.diagnostics, @walked.diagnostics], env: walked.env) }
    if suite_exits(body) { return BodyOutcome(reason: "", diagnostics: [@checked.diagnostics, @walked.diagnostics], env: narrowed_condition(view, condition, false)) }
    return BodyOutcome(reason: "", diagnostics: [@checked.diagnostics, @walked.diagnostics], env: settle_branch_env(view, narrowed_yes, walked.env))
  }
  if let .While(condition, body) = statement {
    let checked = entry_expression(view, condition, span, depth + 1)
    if checked.reason != "" { return BodyOutcome(reason: checked.reason, at: checked.at, diagnostics: checked.diagnostics, env: view) }
    let walked = entry_suite(view, body, span, depth + 1)
    if walked.reason != "" { return BodyOutcome(reason: walked.reason, at: walked.at, diagnostics: [@checked.diagnostics, @walked.diagnostics], env: view) }
    return BodyOutcome(reason: "", diagnostics: [@checked.diagnostics, @walked.diagnostics], env: walked.env)
  }
  if let .DoWhile(body, condition) = statement {
    let walked = entry_suite(view, body, span, depth + 1)
    if walked.reason != "" { return BodyOutcome(reason: walked.reason, at: walked.at, diagnostics: walked.diagnostics, env: view) }
    let checked = entry_expression(walked.env, condition, span, depth + 1)
    if checked.reason != "" { return BodyOutcome(reason: checked.reason, at: checked.at, diagnostics: [@walked.diagnostics, @checked.diagnostics], env: view) }
    return BodyOutcome(reason: "", diagnostics: [@walked.diagnostics, @checked.diagnostics], env: walked.env)
  }
  if let .ForLoop(init, condition, update, body) = statement {
    let started = entry_loop_init(view, init, span, depth + 1)
    return started when started.reason != ""
    var diagnostics = started.diagnostics
    var state = started.env
    if let test = condition {
      let checked = entry_expression(state, test, span, depth + 1)
      diagnostics = [@diagnostics, @checked.diagnostics]
      if checked.reason != "" { return BodyOutcome(reason: checked.reason, at: checked.at, diagnostics:, env: state) }
    }
    if let step = update {
      let checked = entry_expression(state, step, span, depth + 1)
      diagnostics = [@diagnostics, @checked.diagnostics]
      if checked.reason != "" { return BodyOutcome(reason: checked.reason, at: checked.at, diagnostics:, env: state) }
    }
    let walked = entry_suite(state, body, span, depth + 1)
    diagnostics = [@diagnostics, @walked.diagnostics]
    if walked.reason != "" { return BodyOutcome(reason: walked.reason, at: walked.at, diagnostics:, env: state) }
    return BodyOutcome(reason: "", diagnostics:, env: walked.env)
  }
  if let .ForEach(_, target, iterable, body) = statement {
    let source = entry_expression(view, iterable, span, depth + 1)
    if source.reason != "" { return BodyOutcome(reason: source.reason, at: source.at, diagnostics: source.diagnostics, env: view) }
    let item = destructured_type(source.type ?? .NamedType(["any"], []), 0)
    let bound = entry_loop_target(view, target, item, span, depth + 1)
    if bound.reason != "" { return BodyOutcome(reason: bound.reason, at: bound.at, diagnostics: [@source.diagnostics, @bound.diagnostics], env: view) }
    let walked = entry_suite(bound.env, body, span, depth + 1)
    if walked.reason != "" { return BodyOutcome(reason: walked.reason, at: walked.at, diagnostics: [@source.diagnostics, @bound.diagnostics, @walked.diagnostics], env: walked.env) }
    return BodyOutcome(reason: "", diagnostics: [@source.diagnostics, @bound.diagnostics, @walked.diagnostics], env: walked.env)
  }
  if statement is .Break or statement is .Continue { return BodyOutcome(reason: "", diagnostics: [], env: view) }
  if let .Switch(subject, clauses) = statement {
    let checked = entry_expression(view, subject, span, depth + 1)
    if checked.reason != "" { return BodyOutcome(reason: checked.reason, at: checked.at, diagnostics: checked.diagnostics, env: view) }
    var state = view
    var clause_view = view
    var diagnostics = checked.diagnostics
    var cursor = span.start
    for clause in clauses {
      if let .Case(test) = clause {
        let outcome = entry_expression(state, test, span, depth + 1)
        diagnostics = [@diagnostics, @outcome.diagnostics]
        if outcome.reason != "" { return BodyOutcome(reason: outcome.reason, at: outcome.at, diagnostics:, env: view) }
        if let narrowed = narrowed_switch_clause(view, subject, test) { clause_view = narrowed } else { clause_view = state }
        continue
      }
      continue when clause == .DefaultCase
      let anchor = statement_anchor(clause)
      var at = span
      if anchor != "" {
        var located = false
        for token in binder.identifiers(view.text, cursor, span.end) {
          if !located and view.text.byte_slice(token.start, token.end - token.start) == anchor {
            at = model.Span(start: token.start, end: span.end)
            cursor = token.end
            located = true
          }
        }
      }
      let walked = entry_statement(clause_view, clause, at, depth + 1)
      diagnostics = [@diagnostics, @walked.diagnostics]
      if walked.reason != "" { return BodyOutcome(reason: walked.reason, at: walked.at, diagnostics:, env: view) }
      state = walked.env
      clause_view = state
    }
    return BodyOutcome(reason: "", diagnostics:, env: state)
  }
  if let .NestedBlock(suite) = statement { return entry_suite(view, suite, span, depth + 1) }
  if let .LocalClass(name, implementation) = statement { return entry_local_class(view, name, implementation, span, depth + 1) }
  if let .LocalFunction(function) = statement { return entry_local_function(view, function, span, depth + 1) }
  if let .Try(try_suite, catch_clause, finally_suite) = statement { return entry_try(view, try_suite, catch_clause, finally_suite, span, depth + 1) }
  if statement is .EmptyStatement or statement is .ReturnVoid { return BodyOutcome(reason: "", diagnostics: [], env: view) }
  BodyOutcome(reason: "Unsupported statement in entry module", at: span, diagnostics: [], env: view)
}

# A local class declaration: its instance fields, methods and accessors build an object type whose members resolve, and the class name binds a construct signature whose result is that instance type.
pure entry_local_class(view: EntryEnv, name: Str, implementation: model.ClassImplementation, span: model.Span, depth: Int) -> BodyOutcome {
  return BodyOutcome(reason: "local class", at: span, diagnostics: [], env: view) when !implementation.type_parameters.is_empty()
  var members: List[model.InterfaceMember] = []
  var base_parameters: List[model.Parameter] = []
  if let base = implementation.base {
    if let .ReadName(base_name_raw) = base {
      let base_name = model.plain_name(base_name_raw)
      if error_constructor(base_name) and environment.value_known(view.env, base_name) {
        if let .ObjectType(items) = error_instance_type() { members = items }
        base_parameters = [model.Parameter("message", .OptionalParameter, .NamedType(["string"], []))]
      } else if let Ok(shape) = view.classes.get(base_name) {
        members = ambient_class_members(shape)
      } else if let declared_members = environment.complete_members(view.env, base_name) {
        for declared_member in declared_members { members += [.TypedProperty(declared_member, false, .NamedType(["any"], []))] }
      } else {
        return BodyOutcome(reason: "local class", at: span, diagnostics: [], env: view)
      }
    } else {
      return BodyOutcome(reason: "local class", at: span, diagnostics: [], env: view)
    }
  }
  var diagnostics: List[model.Diagnostic] = []
  var methods: List[model.ClassElement] = []
  var constructor: model.FunctionValue? = null
  for element in implementation.elements {
    continue when element.static
    if let .InitializedField(initial) = element.kind {
      if let .WrittenName(label) = element.name {
        continue when label == "" or label.starts_with("#")
        var value: model.SignatureType = .NamedType(["any"], [])
        if let annotation = element.field_type {
          value = annotation
        } else if let expression = initial {
          var field_locals = view.locals
          field_locals["this"] = LocalBinding(.ObjectType(members))
          let outcome = entry_expression(with_locals(view, field_locals), expression, span, depth + 1)
          diagnostics = [@diagnostics, @outcome.diagnostics]
          if outcome.reason != "" {
            var at = span
            if let given = outcome.at { at = given }
            return BodyOutcome(reason: outcome.reason, at:, diagnostics:, env: view)
          }
          if let known = outcome.type { value = widened_type(known) }
        }
        members += [.TypedProperty(label, false, value)]
      }
      continue
    }
    if element.kind is .InstanceMethod(_) or element.kind is .GetAccessor(_) or element.kind is .SetAccessor(_) {
      methods += [element]
      continue
    }
    if let .ConstructorBody(function) = element.kind {
      if constructor == null { constructor = function }
      continue
    }
    continue when element.kind is .EmptyMember
    return BodyOutcome(reason: "local class member", at: span, diagnostics:, env: view)
  }
  var receiver_members = members
  for element in methods {
    return BodyOutcome(reason: "local class member", at: span, diagnostics:, env: view) unless element.name is .WrittenName(_)
    let written = if let .WrittenName(label) = element.name { label } else { "" }
    continue when written == "" or written.starts_with("#")
    var present = false
    for item in receiver_members {
      if let .TypedProperty(field, _, _) = item {
        if field == written { present = true }
      }
    }
    receiver_members += [.TypedProperty(written, false, .NamedType(["any"], []))] unless present
  }
  let receiver: model.SignatureType = .ObjectType(receiver_members)
  for element in methods {
    let label = if let .WrittenName(written) = element.name { written } else { "" }
    continue when label == "" or label.starts_with("#")
    var value: model.SignatureType = .NamedType(["any"], [])
    if let .GetAccessor(function) = element.kind {
      let walked = entry_function_result(view, function, span, depth + 1, receiver)
      diagnostics = [@diagnostics, @walked.diagnostics]
      if walked.reason != "" {
        var at = span
        if let given = walked.at { at = given }
        return BodyOutcome(reason: walked.reason, at:, diagnostics:, env: view)
      }
      value = .NamedType(["void"], [])
      if ! walked.types.is_empty() { value = make_union(walked.types) }
    } else if let .SetAccessor(function) = element.kind {
      let walked = entry_function_result(view, function, span, depth + 1, receiver)
      diagnostics = [@diagnostics, @walked.diagnostics]
      if walked.reason != "" {
        var at = span
        if let given = walked.at { at = given }
        return BodyOutcome(reason: walked.reason, at:, diagnostics:, env: view)
      }
      if ! function.parameters.is_empty() {
        if let annotation = function.parameters[0].annotation { value = annotation }
      }
    } else if let .InstanceMethod(function) = element.kind {
      let walked = entry_function_result(view, function, span, depth + 1, receiver)
      diagnostics = [@diagnostics, @walked.diagnostics]
      if walked.reason != "" {
        var at = span
        if let given = walked.at { at = given }
        return BodyOutcome(reason: walked.reason, at:, diagnostics:, env: view)
      }
      var result: model.SignatureType = .NamedType(["void"], [])
      if let annotation = function.result { result = annotation } else if ! walked.types.is_empty() { result = make_union(walked.types) }
      if function.asynchronous { result = .NamedType(["Promise"], [result]) }
      value = handler_type(EntryFunction(parameters: binding_parameters(function.parameters), result:))
    }
    var previous = -1
    for i in range(members.len()) {
      if let .TypedProperty(field, _, _) = members[i] {
        if field == label { previous = i }
      }
    }
    if previous < 0 { members += [.TypedProperty(label, false, value)] } else { members[previous] = .TypedProperty(label, false, value) }
  }
  let instance: model.SignatureType = .ObjectType(members)
  var parameters: List[model.Parameter] = base_parameters
  if let function = constructor {
    parameters = [model.Parameter(parameter.name, handler_parameter_kind(parameter), parameter.target) for parameter in binding_parameters(function.parameters)]
  }
  var locals = view.locals
  locals[name] = LocalBinding(.ConstructorType([], parameters, instance, false))
  if let function = constructor {
    var inner = locals
    inner["this"] = LocalBinding(instance)
    if implementation.base != null { inner["super"] = LocalBinding(.FunctionType([], [], .NamedType(["void"], []))) }
    let walked = entry_function_body(with_locals(view, inner), function, span, depth + 1)
    diagnostics = [@diagnostics, @walked.diagnostics]
    if walked.reason != "" {
      var at = span
      if let given = walked.at { at = given }
      return BodyOutcome(reason: walked.reason, at:, diagnostics:, env: view)
    }
  }
  BodyOutcome(reason: "", diagnostics:, env: with_locals(view, locals))
}

# A callable interface instance used as a value carries the function type of its call signature.
pure assignable_value_type(outcome: ExprOutcome) -> model.SignatureType? {
  if let instance = outcome.instance {
    if let known = outcome.type {
      if known is .NamedType(_, _) {
        let signatures = instance_call_signatures(instance, 0)
        if signatures.len() == 1 {
          let signature = signatures[0]
          let parameters = [model.Parameter(parameter.name, handler_parameter_kind(parameter), parameter.target) for parameter in signature.parameters]
          var result: model.SignatureType = .NamedType(["any"], [])
          if let found = signature.result { result = found }
          return .FunctionType([], parameters, result)
        }
      }
    }
  }
  outcome.type
}

# Replace named built-in error types in an annotation with the modeled error instance shape.
pure resolve_annotation(view: EntryEnv, target: model.SignatureType) -> model.SignatureType {
  if let .NamedType(path, arguments) = target {
    if path.len() == 1 and arguments.is_empty() and error_constructor(path[0]) and environment.value_known(view.env, path[0]) {
      return error_instance_type()
    }
    if path.len() == 1 and arguments.is_empty() {
      if let Ok(binding) = view.locals.get(path[0]) {
        if let .ConstructorType(_, _, instance, _) = binding.type { return instance }
      }
    }
    if !arguments.is_empty() {
      return .NamedType(path, [resolve_annotation(view, argument) for argument in arguments])
    }
    return target
  }
  if let .UnionType(parts) = target { return make_union([resolve_annotation(view, part) for part in parts]) }
  if let .ArrayType(inner) = target { return .ArrayType(resolve_annotation(view, inner)) }
  if let .ParenthesizedType(inner) = target { return .ParenthesizedType(resolve_annotation(view, inner)) }
  target
}

# Resolve an entry annotation against the entry's own and imported type models: error constructors, interfaces and aliases expand to the modeled types the expression checks use.
pure expand_annotation(view: EntryEnv, written: model.SignatureType) -> model.SignatureType {
  let resolved = resolve_annotation(view, written)
  var evaluated = resolved
  if let found = eval_type(resolved, [], view.entry_types, view.shapes, 0) { evaluated = found }
  if let object = interface_object_value(evaluated, view.entry_types, 0) { return object }
  evaluated
}

# The apparent members of a callable value: `name`, `length`, the call and apply helpers, `bind` and `toString`.
pure function_member_type(member: Str) -> model.SignatureType? {
  let any: model.SignatureType = .NamedType(["any"], [])
  let string: model.SignatureType = .NamedType(["string"], [])
  let number: model.SignatureType = .NamedType(["number"], [])
  return string when member == "name"
  return number when member == "length"
  if member == "bind" or member == "call" or member == "apply" {
    let this_arg = model.Parameter("thisArg", .RequiredParameter, any)
    let rest = model.Parameter("args", .RestParameter, .ArrayType(any))
    return .FunctionType([], [this_arg, rest], any)
  }
  return .FunctionType([], [], string) when member == "toString"
  return any when member == "prototype" or member == "arguments" or member == "caller"
  null
}

# Whether an interface instance carries a call signature, directly or through a base.
pure callable_instance(instance: InterfaceInstance, depth: Int) -> Bool {
  return false when depth > 8
  for member in instance.template.members {
    return true when member is .CallSignature(_)
  }
  for base in instance.template.bases {
    if let .NamedType(path, _) = base {
      if let Ok(parent) = instance.types.interfaces.get(path[0]) {
        return true when callable_instance(InterfaceInstance(declaration: path[0], bindings: [], template: parent, types: instance.types), depth + 1)
      }
    }
  }
  false
}

# A function declaration in an entry body: its result is the annotation or the union of returned types, and its name binds a function type.
pure entry_local_function(view: EntryEnv, function: model.FunctionValue, span: model.Span, depth: Int) -> BodyOutcome {
  let walked = entry_function_result(view, function, span, depth + 1)
  if walked.reason != "" {
    var at = span
    if let given = walked.at { at = given }
    return BodyOutcome(reason: walked.reason, at:, diagnostics: walked.diagnostics, env: view)
  }
  var result: model.SignatureType = .NamedType(["void"], [])
  if let annotation = function.result {
    result = annotation
  } else {
    if ! walked.types.is_empty() { result = make_union(walked.types) }
    if function.asynchronous { result = .NamedType(["Promise"], [result]) }
  }
  let value = handler_type(EntryFunction(parameters: binding_parameters(function.parameters), result:, type_parameters: function.type_parameters))
  var locals = view.locals
  if function.name != "" { locals[function.name] = LocalBinding(value) }
  BodyOutcome(reason: "", diagnostics: walked.diagnostics, env: with_locals(view, locals))
}

# The callable binding a local function's value type describes, for handler bookkeeping at the entry's top level.
pure entry_handler_of(target: model.SignatureType) -> EntryFunction? {
  if let .FunctionType(type_parameters, parameters, result) = target {
    let args = [DefaultParameter(name: p.name, optional: p.kind == .OptionalParameter, rest: p.kind == .RestParameter, target: p.target) for p in parameters]
    return EntryFunction(parameters: args, result:, type_parameters:)
  }
  null
}

# A try statement walks the try block, then the catch block with its binding typed any, then finally; a failure inside keeps the outer environment.
pure entry_try(view: EntryEnv, try_suite: model.Suite, catch_clause: model.CatchClause?, finally_suite: model.Suite?, span: model.Span, depth: Int) -> BodyOutcome {
  let tried = entry_suite(view, try_suite, span, depth + 1)
  if tried.reason != "" { return BodyOutcome(reason: tried.reason, at: tried.at, diagnostics: tried.diagnostics, env: view) }
  var diagnostics = tried.diagnostics
  if let clause = catch_clause {
    var locals = view.locals
    if let binding = clause.binding {
      if let .NamePattern(name_raw) = binding { let name = model.plain_name(name_raw); locals[name] = LocalBinding(.NamedType(["any"], [])) }
    }
    let caught = entry_suite(with_locals(view, locals), clause.body, span, depth + 1)
    diagnostics = [@diagnostics, @caught.diagnostics]
    if caught.reason != "" {
      var at = span
      if let given = caught.at { at = given }
      return BodyOutcome(reason: caught.reason, at:, diagnostics:, env: view)
    }
  }
  if let final = finally_suite {
    let cleaned = entry_suite(view, final, span, depth + 1)
    diagnostics = [@diagnostics, @cleaned.diagnostics]
    if cleaned.reason != "" {
      var at = span
      if let given = cleaned.at { at = given }
      return BodyOutcome(reason: cleaned.reason, at:, diagnostics:, env: view)
    }
  }
  BodyOutcome(reason: "", diagnostics:, env: view)
}

type AmbientModuleDecl = {record: model.AmbientModuleRecord, file: model.FileId}

## A library module linked into a check: its parsed source and the module name each written specifier resolves to.
export type LibraryModule = {parsed: model.Parsed, links: Map[Str]}

## The library modules of a check by canonical module name, and the module each entry specifier names (absent for ambient modules).
export type LinkedModules = {entry: Map[Str], libraries: Map[LibraryModule]}

enum ReexportKind { ReexportStar, ReexportNamed, ReexportTypeStar, ReexportTypeNamed }

# One re-export directive of a linked module: what it exports, the original name in the target, and the target module name.
type ReexportDir = {kind: ReexportKind, exported: Str, original: Str, target: Str, specifier: Str, span: model.Span, file: model.FileId}

# The export surface and type models of linked modules while re-exports resolve, the modules already resolved, the target chain being resolved and the semantic diagnostics re-exports found.
type ReexportState = {exports: Map[Map[ExportBinding]], models: Map[LibraryTypes], done: List[Str], path: List[Str], diagnostics: Map[List[model.Diagnostic]]}

type ReexportFailure = {module: Str, diagnostics: List[model.Diagnostic]}

type ModelScope = {
  names: Map[Bool],
  interfaces: Map[Int],
  aliases: Map[model.AliasDeclaration],
  parameters: List[model.TypeParameter],
  values: List[Str] = [],
  env: environment.Environment,
}

# Collect the names bound by `infer` declarations in the extends clause of a conditional type.
pure infer_into(names: List[Str], target: model.SignatureType) -> List[Str] {
  if let .InferType(name, bound) = target {
    var out = if name in names { names } else { [@names, name] }
    if let inner = bound { return infer_into(out, inner) }
    return out
  }
  if let .ParenthesizedType(inner) = target { return infer_into(names, inner) }
  if let .ArrayType(inner) = target { return infer_into(names, inner) }
  if let .KeyOf(inner) = target { return infer_into(names, inner) }
  if let .FunctionType(_, parameters, result) = target {
    var out = names
    for parameter in parameters { out = infer_into(out, parameter.target) }
    return infer_into(out, result)
  }
  if let .ConstructorType(_, parameters, result, _) = target {
    var out = names
    for parameter in parameters { out = infer_into(out, parameter.target) }
    return infer_into(out, result)
  }
  if let .UnionType(parts) = target {
    var out = names
    for part in parts { out = infer_into(out, part) }
    return out
  }
  if let .IntersectionType(parts) = target {
    var out = names
    for part in parts { out = infer_into(out, part) }
    return out
  }
  if let .TupleType(elements) = target {
    var out = names
    for element in elements { out = infer_into(out, element.target) }
    return out
  }
  if let .NamedType(_, arguments) = target {
    var out = names
    for argument in arguments { out = infer_into(out, argument) }
    return out
  }
  if let .IndexedAccess(base, key) = target {
    var out = infer_into(names, base)
    return infer_into(out, key)
  }
  if let .ConditionalType(scrutinee, restricted, when_true, when_false) = target {
    var out = infer_into(names, scrutinee)
    out = infer_into(out, restricted)
    out = infer_into(out, when_true)
    return infer_into(out, when_false)
  }
  if let .MappedType(mapping) = target {
    var out = infer_into(names, mapping.keys)
    if let value = mapping.target { out = infer_into(out, value) }
    if let rename = mapping.rename { out = infer_into(out, rename) }
    return out
  }
  if let .ObjectType(members) = target {
    var out = names
    for member in members {
      if let .TypedProperty(_, _, field) = member {
        out = infer_into(out, field)
      } else if let .RequiredProperty(property) = member {
        out = infer_into(out, typeref_type(property.target))
      } else if let .OptionalProperty(property) = member {
        out = infer_into(out, typeref_type(property.target))
      } else if let .MethodSignature(_, signature) = member {
        out = infer_into_signature(out, signature)
      } else if let .OptionalMethod(_, signature) = member {
        out = infer_into_signature(out, signature)
      } else if let .CallSignature(signature) = member {
        out = infer_into_signature(out, signature)
      } else if let .ConstructSignature(signature) = member {
        out = infer_into_signature(out, signature)
      } else if let .Accessor(_, _, signature) = member {
        out = infer_into_signature(out, signature)
      }
    }
    return out
  }
  names
}

pure infer_into_signature(names: List[Str], signature: model.Signature) -> List[Str] {
  var out = names
  for parameter in signature.parameters { out = infer_into(out, parameter.target) }
  infer_into(out, signature.result)
}

pure infer_names(target: model.SignatureType) -> List[Str] {
  infer_into([], target)
}

pure key_base_ok(target: model.SignatureType, scope: ModelScope) -> Bool {
  if let .ParenthesizedType(inner) = target { return key_base_ok(inner, scope) }
  if let .MappedType(_) = target { return true }
  if let .KeyOf(inner) = target { return key_base_ok(inner, scope) }
  if let .NamedType(path, arguments) = target {
    return false unless path.len() == 1
    let name = path[0]
    if arguments.is_empty() {
      return true when is_parameter(scope, name)
      if let Ok(_) = scope.interfaces.get(name) { return true }
      if let Ok(alias) = scope.aliases.get(name) { return key_base_ok(alias.target, scope) }
      return false
    }
    return true when name in object_utility_types
    if let Ok(alias) = scope.aliases.get(name) { return key_base_ok(alias.target, scope) }
    return false
  }
  false
}

pure typeref_type(ref: model.TypeRef) -> model.SignatureType {
  guard ref.argument == "" else {
    let inner = model.NamedType([ref.argument], [])
    return .NamedType([ref.name], [inner])
  }
  .NamedType([ref.name], [])
}

pure is_parameter(scope: ModelScope, name: Str) -> Bool {
  for parameter in scope.parameters { return true when parameter.name == name }
  false
}

pure parameter_constraint(scope: ModelScope, name: Str) -> model.SignatureType? {
  var i = scope.parameters.len()
  while i > 0 {
    i -= 1
    let parameter = scope.parameters[i]
    return parameter.constraint when parameter.name == name
  }
  null
}

pure key_like(target: model.SignatureType, scope: ModelScope, depth: Int) -> Bool {
  return false when depth > 16
  if let .ParenthesizedType(inner) = target { return key_like(inner, scope, depth + 1) }
  if let .LiteralTypeNode(literal) = target {
    return ! (literal is .BooleanLiteral(_)) and ! (literal is .NullLiteral)
  }
  if let .KeyOf(inner) = target { return key_base_ok(inner, scope) }
  if let .UnionType(parts) = target {
    return false when parts.is_empty()
    for part in parts { return false unless key_like(part, scope, depth + 1) }
    return true
  }
  if let .ConditionalType(_, _, when_true, when_false) = target {
    return key_like(when_true, scope, depth + 1) and key_like(when_false, scope, depth + 1)
  }
  if let .IndexedAccess(base, _) = target {
    if let .MappedType(mapping) = base {
      guard let value = mapping.target else { return false }
      let key_parameter = model.TypeParameter(name: mapping.name, constraint: mapping.keys, fallback: null, modifiers: [])
      let inner = ModelScope(names: scope.names, interfaces: scope.interfaces, aliases: scope.aliases, parameters: scope.parameters + [key_parameter], values: scope.values, env: scope.env)
      return key_like(value, inner, depth + 1)
    }
    if let .NamedType(path, _) = base {
      if path.len() == 1 {
        if let Ok(alias) = scope.aliases.get(path[0]) {
          let inner = ModelScope(names: scope.names, interfaces: scope.interfaces, aliases: scope.aliases, parameters: scope.parameters + alias.type_parameters, values: scope.values, env: scope.env)
          return key_like(alias.target, inner, depth + 1)
        }
      }
    }
    return false
  }
  if let .NamedType(path, arguments) = target {
    return false unless path.len() == 1
    let name = path[0]
    if arguments.is_empty() {
      return true when name in ["string", "number", "symbol", "any", "never"]
      if let Ok(alias) = scope.aliases.get(name) { return key_like(alias.target, scope, depth + 1) }
      return false unless is_parameter(scope, name)
      guard let constraint = parameter_constraint(scope, name) else { return false }
      return key_like(constraint, scope, depth + 1)
    }
    if let Ok(alias) = scope.aliases.get(name) {
      let inner = ModelScope(names: scope.names, interfaces: scope.interfaces, aliases: scope.aliases, parameters: scope.parameters + alias.type_parameters, values: scope.values, env: scope.env)
      return key_like(alias.target, inner, depth + 1)
    }
    return key_like(arguments[0], scope, depth + 1) when name in ["Required", "Partial", "Readonly", "NonNullable"]
    return false
  }
  false
}

pure generic_parameter_problem(parameters: List[model.TypeParameter], scope: ModelScope, depth: Int) -> Str? {
  for parameter in parameters {
    if let constraint = parameter.constraint {
      if let reason = alias_target_problem(constraint, scope, depth + 1) { return reason }
    }
    if let fallback = parameter.fallback {
      if let reason = alias_target_problem(fallback, scope, depth + 1) { return reason }
    }
  }
  null
}

pure generic_reference_problem(name: Str, arguments: List[model.SignatureType], scope: ModelScope, depth: Int) -> Str? {
  if let Ok(alias) = scope.aliases.get(name) {
    return f"generic type reference '{name}'" when arguments.len() > alias.type_parameters.len()
    for argument in arguments {
      if let reason = annotation_problem(argument, scope, depth + 1) { return reason }
    }
    return null
  }
  if let Ok(arity) = scope.interfaces.get(name) {
    return f"generic type reference '{name}'" when arguments.len() > arity
    for argument in arguments {
      if let reason = annotation_problem(argument, scope, depth + 1) { return reason }
    }
    return null
  }
  container_problem(name, arguments, scope, depth)
}

pure container_problem(name: Str, arguments: List[model.SignatureType], scope: ModelScope, depth: Int) -> Str? {
  if name in value_utility_types {
    return f"generic type reference '{name}'" unless arguments.len() == 1
    return annotation_problem(arguments[0], scope, depth + 1)
  }
  if name in pair_utility_types {
    return f"generic type reference '{name}'" unless arguments.len() == 2
    return "utility key type" when name in ["Pick", "Omit"] and !key_like(arguments[1], scope, depth + 1)
    for argument in arguments {
      if let reason = annotation_problem(argument, scope, depth + 1) { return reason }
    }
    return null
  }
  if name in ["Array", "ReadonlyArray", "Set", "ReadonlySet"] {
    return f"generic type reference '{name}'" unless arguments.len() == 1
    return annotation_problem(arguments[0], scope, depth + 1)
  }
  if name == "Promise" {
    return f"generic type reference '{name}'" unless arguments.len() == 1
    return annotation_problem(arguments[0], scope, depth + 1)
  }
  if name in ["Map", "ReadonlyMap"] {
    return f"generic type reference '{name}'" unless arguments.len() == 2
    for argument in arguments {
      if let reason = annotation_problem(argument, scope, depth + 1) { return reason }
    }
    return null
  }
  if name == "Record" {
    return f"generic type reference '{name}'" unless arguments.len() == 2
    return "Record key type" unless key_like(arguments[0], scope, depth + 1)
    if let reason = annotation_problem(arguments[0], scope, depth + 1) { return reason }
    return annotation_problem(arguments[1], scope, depth + 1)
  }
  guard environment.type_known(scope.env, name) else { return f"generic type reference '{name}'" }
  for argument in arguments {
    if let reason = annotation_problem(argument, scope, depth + 1) { return reason }
  }
  null
}

pure alias_target_problem(target: model.SignatureType, scope: ModelScope, depth: Int) -> Str? {
  return "recursive type alias" when depth > 12
  if let .ParenthesizedType(inner) = target { return alias_target_problem(inner, scope, depth + 1) }
  if let .ArrayType(inner) = target { return alias_target_problem(inner, scope, depth + 1) }
  if let .ReadonlyType(inner) = target { return alias_target_problem(inner, scope, depth + 1) }
  return null when target is .LiteralTypeNode(_) or target is .UniqueSymbol or target is .ThisType
  if let .NamedType(path, arguments) = target {
    guard path.len() == 1 else {
      let root = path[0]
      return null when root in scope.names or environment.type_known(scope.env, root) or environment.value_known(scope.env, root)
      return f"named type reference '{root}'"
    }
    let name = path[0]
    return null when name in ["number", "string", "boolean", "symbol", "undefined", "null", "void", "never", "any", "unknown", "object", "bigint"]
    return null when is_parameter(scope, name)
    if arguments.is_empty() {
      if let Ok(_) = scope.names.get(name) { return null }
      return null when environment.type_known(scope.env, name)
      return f"named type reference '{name}'"
    }
    return generic_reference_problem(name, arguments, scope, depth)
  }
  if let .UnionType(parts) = target {
    for part in parts {
      if let reason = alias_target_problem(part, scope, depth + 1) { return reason }
    }
    return null
  }
  if let .FunctionType(parameters, arguments, result) = target {
    let inner = ModelScope(names: scope.names, interfaces: scope.interfaces, aliases: scope.aliases, parameters: scope.parameters + parameters, values: scope.values, env: scope.env)
    if let reason = generic_parameter_problem(parameters, inner, depth) { return reason }
    for argument in arguments {
      if let reason = alias_target_problem(argument.target, inner, depth + 1) { return reason }
    }
    return alias_target_problem(result, inner, depth + 1)
  }
  if let .KeyOf(inner) = target {
    return "keyed access" unless key_base_ok(inner, scope)
    return null
  }
  if let .IndexedAccess(base, key) = target {
    return "indexed access" unless key_base_ok(base, scope)
    return "indexed access" unless keyed_index_ok(key, scope, depth + 1)
    if let reason = alias_target_problem(base, scope, depth + 1) { return reason }
    return alias_target_problem(key, scope, depth + 1)
  }
  if let .ConditionalType(scrutinee, restricted, when_true, when_false) = target {
    if let reason = alias_target_problem(scrutinee, scope, depth + 1) { return reason }
    let bound = [model.TypeParameter(name:, constraint: null, fallback: null, modifiers: []) for name in infer_names(restricted)]
    let inner = ModelScope(names: scope.names, interfaces: scope.interfaces, aliases: scope.aliases, parameters: scope.parameters + bound, values: scope.values, env: scope.env)
    if let reason = alias_target_problem(restricted, inner, depth + 1) { return reason }
    if let reason = alias_target_problem(when_true, inner, depth + 1) { return reason }
    return alias_target_problem(when_false, inner, depth + 1)
  }
  if let .ConstructorType(parameters, arguments, result, _) = target {
    let inner = ModelScope(names: scope.names, interfaces: scope.interfaces, aliases: scope.aliases, parameters: scope.parameters + parameters, values: scope.values, env: scope.env)
    if let reason = generic_parameter_problem(parameters, inner, depth) { return reason }
    for argument in arguments {
      if let reason = alias_target_problem(argument.target, inner, depth + 1) { return reason }
    }
    return alias_target_problem(result, inner, depth + 1)
  }
  if let .InferType(_, bound) = target {
    if let inner = bound { return alias_target_problem(inner, scope, depth + 1) }
    return null
  }
  if let .MappedType(mapping) = target {
    return "mapped key type" unless key_like(mapping.keys, scope, depth + 1)
    if let reason = alias_target_problem(mapping.keys, scope, depth + 1) { return reason }
    let key_parameter = model.TypeParameter(name: mapping.name, constraint: mapping.keys, fallback: null, modifiers: [])
    let inner = ModelScope(names: scope.names, interfaces: scope.interfaces, aliases: scope.aliases, parameters: scope.parameters + [key_parameter], values: scope.values, env: scope.env)
    if let value = mapping.target {
      if let reason = alias_target_problem(value, inner, depth + 1) { return reason }
    }
    if let rename = mapping.rename {
      if let reason = alias_target_problem(rename, inner, depth + 1) { return reason }
    }
    return null
  }
  if let .IntersectionType(parts) = target {
    for part in parts {
      if let reason = alias_target_problem(part, scope, depth + 1) { return reason }
    }
    return null
  }
  return "object type" when target is .ObjectType(_)
  if let .TupleType(elements) = target {
    for element in elements {
      if let reason = alias_target_problem(element.target, scope, depth + 1) { return reason }
    }
    return null
  }
  if let .TypePredicate(_, narrowed) = target { return alias_target_problem(narrowed, scope, depth + 1) }
  if let .Assertion(_, asserted) = target {
    if let inner = asserted { return alias_target_problem(inner, scope, depth + 1) }
    return null
  }
  if let .TypeQuery(path, arguments) = target {
    guard path.len() == 1 else { return "type query" }
    let name = path[0]
    if ! environment.value_known(scope.env, name) and name not in scope.names and name not in scope.values { return f"unknown value '{name}'" }
    for argument in arguments {
      if let reason = alias_target_problem(argument, scope, depth + 1) { return reason }
    }
    return null
  }
  return "template literal type" when target is .TemplateType(_, _)
  "type expression"
}

pure keyed_index_ok(index: model.SignatureType, scope: ModelScope, depth: Int) -> Bool {
  return false when depth > 16
  if let .ParenthesizedType(inner) = index { return keyed_index_ok(inner, scope, depth + 1) }
  if let .KeyOf(inner) = index { return key_base_ok(inner, scope) }
  if let .UnionType(parts) = index {
    return false when parts.is_empty()
    for part in parts { return false unless keyed_index_ok(part, scope, depth + 1) }
    return true
  }
  key_like(index, scope, depth + 1)
}

pure alias_problem(alias: model.AliasDeclaration, modeled: Map[Bool], interfaces: Map[Int], aliases: Map[model.AliasDeclaration], global_env: environment.Environment, values: List[Str] = []) -> Str? {
  let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: alias.type_parameters, values:, env: global_env)
  if let reason = generic_parameter_problem(alias.type_parameters, scope, 0) { return reason }
  object_alias_problem(alias.target, scope, 0)
}

# A type alias target may be an object type literal, an array or tuple of them, or an intersection or union of modeled types and object type literals; each literal's members validate recursively.
pure object_alias_problem(target: model.SignatureType, scope: ModelScope, depth: Int) -> Str? {
  return "recursive type alias" when depth > 12
  if let .ParenthesizedType(inner) = target { return object_alias_problem(inner, scope, depth + 1) }
  if let .ArrayType(inner) = target { return object_alias_problem(inner, scope, depth + 1) }
  if let .ReadonlyType(inner) = target { return object_alias_problem(inner, scope, depth + 1) }
  if let .ObjectType(members) = target {
    for member in members {
      if let reason = member_problem(member, scope, depth + 1) { return reason }
    }
    return null
  }
  if let .IntersectionType(parts) = target {
    for part in parts {
      if let reason = object_alias_problem(part, scope, depth + 1) { return reason }
    }
    return null
  }
  if let .UnionType(parts) = target {
    for part in parts {
      if let reason = object_alias_problem(part, scope, depth + 1) { return reason }
    }
    return null
  }
  if let .TupleType(elements) = target {
    for element in elements {
      if let reason = object_alias_problem(element.target, scope, depth + 1) { return reason }
    }
    return null
  }
  alias_target_problem(target, scope, depth)
}

# Parameter annotations accept object type literals whose members all validate, including inside unions.
pure annotation_problem(target: model.SignatureType, scope: ModelScope, depth: Int) -> Str? {
  return "nested annotation" when depth > 12
  if let .ParenthesizedType(inner) = target { return annotation_problem(inner, scope, depth + 1) }
  if let .ArrayType(inner) = target { return annotation_problem(inner, scope, depth + 1) }
  if let .ReadonlyType(inner) = target { return annotation_problem(inner, scope, depth + 1) }
  if let .UnionType(parts) = target {
    for part in parts {
      if let reason = annotation_problem(part, scope, depth + 1) { return reason }
    }
    return null
  }
  if let .IntersectionType(parts) = target {
    for part in parts {
      if let reason = annotation_problem(part, scope, depth + 1) { return reason }
    }
    return null
  }
  if let .ObjectType(members) = target {
    for member in members {
      if let reason = member_problem(member, scope, depth + 1) { return reason }
    }
    return null
  }
  alias_target_problem(target, scope, depth)
}

# Entry type aliases outside the relation arena validate their named references like library alias targets; constructor types stay unsupported there.
pure entry_alias_problem(target: model.SignatureType, scope: ModelScope, depth: Int) -> Str? {
  return "type expression" when target is .ConstructorType(_, _, _, _)
  object_alias_problem(target, scope, depth)
}

pure signature_problem(signature: model.Signature, scope: ModelScope, depth: Int) -> Str? {
  let inner = ModelScope(names: scope.names, interfaces: scope.interfaces, aliases: scope.aliases, parameters: scope.parameters + signature.type_parameters, values: scope.values, env: scope.env)
  if let reason = generic_parameter_problem(signature.type_parameters, inner, depth) { return reason }
  for parameter in signature.parameters {
    if let reason = annotation_problem(parameter.target, inner, depth + 1) { return reason }
  }
  annotation_problem(signature.result, inner, depth + 1)
}

pure member_problem(member: model.InterfaceMember, scope: ModelScope, depth: Int) -> Str? {
  return "nested interface member" when depth > 8
  if let .RequiredProperty(field) = member { return object_alias_problem(typeref_type(field.target), scope, depth + 1) }
  if let .OptionalProperty(field) = member { return object_alias_problem(typeref_type(field.target), scope, depth + 1) }
  if let .TypedProperty(_, _, target) = member { return object_alias_problem(target, scope, depth + 1) }
  if let .LiteralProperty(_, _, _) = member { return null }
  if let .MethodSignature(_, signature) = member { return signature_problem(signature, scope, depth + 1) }
  if let .OptionalMethod(_, signature) = member { return signature_problem(signature, scope, depth + 1) }
  if let .Accessor(_, _, signature) = member { return signature_problem(signature, scope, depth + 1) }
  if let .CallSignature(signature) = member { return signature_problem(signature, scope, depth + 1) }
  if let .ConstructSignature(signature) = member { return signature_problem(signature, scope, depth + 1) }
  if let .TypedIndex(_, key, value) = member {
    if let reason = alias_target_problem(key, scope, depth + 1) { return reason }
    return alias_target_problem(value, scope, depth + 1)
  }
  if let .IndexMember(signature) = member {
    if let reason = alias_target_problem(typeref_type(signature.key), scope, depth + 1) { return reason }
    for target in signature.targets {
      if let reason = alias_target_problem(typeref_type(target), scope, depth + 1) { return reason }
    }
    return null
  }
  if let .ReadonlyMember(inner) = member { return member_problem(inner, scope, depth + 1) }
  if let .ComputedProperty(_, _, target) = member { return alias_target_problem(target, scope, depth + 1) }
  if let .ComputedMethod(_, _, signature) = member { return signature_problem(signature, scope, depth + 1) }
  "interface member"
}

pure template_problem(template: model.InterfaceTemplate, scope: ModelScope, depth: Int) -> Str? {
  return "nested interface" when depth > 8
  let inner = ModelScope(names: scope.names, interfaces: scope.interfaces, aliases: scope.aliases, parameters: scope.parameters + template.parameters, values: scope.values, env: scope.env)
  if let reason = generic_parameter_problem(template.parameters, inner, 0) { return reason }
  for base in template.bases {
    if let reason = alias_target_problem(base, inner, depth + 1) { return reason }
  }
  for member in template.members {
    if let reason = member_problem(member, inner, 0) { return reason }
  }
  null
}

pure ambient_value_problem(target: model.SignatureType, scope: ModelScope, depth: Int) -> Str? {
  return "nested ambient value" when depth > 8
  if let .ParenthesizedType(inner) = target { return ambient_value_problem(inner, scope, depth + 1) }
  if let .ObjectType(members) = target {
    for member in members {
      if let reason = member_problem(member, scope, depth + 1) { return reason }
    }
    return null
  }
  alias_target_problem(target, scope, depth)
}

pure ambient_shape_problem(shape: model.ClassDeclaration, scope: ModelScope, depth: Int) -> Str? {
  return "nested ambient class" when depth > 8
  let inner = ModelScope(names: scope.names, interfaces: scope.interfaces, aliases: scope.aliases, parameters: scope.parameters + shape.type_parameters, values: scope.values, env: scope.env)
  if let reason = generic_parameter_problem(shape.type_parameters, inner, 0) { return reason }
  for member in shape.members {
    if let .Field(target) = member.kind {
      if let field_type = target {
        if let reason = alias_target_problem(field_type, inner, depth + 1) { return reason }
      }
      continue
    }
    if let .Method(signature) = member.kind {
      if let reason = signature_problem(signature, inner, depth + 1) { return reason }
      continue
    }
    return "class member"
  }
  null
}

pure ambient_binding_of(target: model.SignatureType) -> ExportBinding {
  if let .ParenthesizedType(inner) = target { return ambient_binding_of(inner) }
  if let .NamedType(path, arguments) = target {
    if path.len() == 1 and arguments.is_empty() {
      return .PrimitiveValue(0) when path[0] == "number"
      return .PrimitiveValue(1) when path[0] == "string"
      return .PrimitiveValue(2) when path[0] == "boolean"
      return .PrimitiveValue(3) when path[0] == "undefined"
      return .PrimitiveValue(4) when path[0] == "null"
      return .PrimitiveValue(5) when path[0] == "symbol"
    }
    return .AmbientTyped(target)
  }
  if let .FunctionType(type_parameters, parameters, result) = target {
    return .AmbientCallable([DefaultSignature(type_parameters:, parameters: signature_parameters(parameters), result:)])
  }
  if let .ObjectType(members) = target {
    let calls = collect {
      for member in members {
        if let .CallSignature(signature) = member {
          yield DefaultSignature(type_parameters: signature.type_parameters, parameters: signature_parameters(signature.parameters), result: signature.result)
        }
      }
    }
    var named: Map[List[DefaultSignature]] = {}
    for member in members {
      var entry_name = ""
      var entry_signature: model.Signature? = null
      if let .MethodSignature(name, signature) = member { entry_name = name; entry_signature = signature }
      if let .OptionalMethod(name, signature) = member { entry_name = name; entry_signature = signature }
      if let .TypedProperty(name, _, .FunctionType(type_parameters, parameters, result)) = member {
        entry_name = name
        entry_signature = model.Signature(exported: false, type_parameters:, parameters:, result:)
      }
      continue when entry_name == ""
      guard let signature = entry_signature else { continue }
      let converted = DefaultSignature(type_parameters: signature.type_parameters, parameters: signature_parameters(signature.parameters), result: signature.result)
      var list: List[DefaultSignature] = []
      if let Ok(existing) = named.get(entry_name) { list = existing }
      list += [converted]
      named[entry_name] = list
    }
    if ! calls.is_empty() { return .AmbientObject(AmbientCallableSet(calls:, members: named)) }
    return .AmbientValue
  }
  if let .LiteralTypeNode(literal) = target {
    if let .StringLiteral(_) = literal { return .PrimitiveValue(1) }
    if let .NumberLiteral(_) = literal { return .PrimitiveValue(0) }
    if let .BooleanLiteral(_) = literal { return .PrimitiveValue(2) }
    return .AmbientValue
  }
  .AmbientValue
}

# The module a written specifier names: its linked target when the project resolved one, else the specifier itself (an ambient module name).
# The exported interface or type alias a linked module binds under a written name, for an entry import to register in its type models.
type ImportedType = {template: model.InterfaceTemplate? = null, alias: model.AliasDeclaration? = null}

pure imported_type(linked: Str, exported: Str, type_models: Map[LibraryTypes]) -> ImportedType {
  guard let models = type_models.get(linked) else { return ImportedType() }
  if let Ok(template) = models.interfaces.get(exported) { return ImportedType(template:) }
  if let Ok(alias) = models.aliases.get(exported) { return ImportedType(alias:) }
  ImportedType()
}

pure linked_target(links: Map[Str], specifier: Str) -> Str {
  if let Ok(target) = links.get(specifier) { return target }
  specifier
}

# The key of the module a written specifier names: the linked module when the project resolved one, an exact ambient module, or the matching ambient module wildcard with the longest prefix.
pure module_key(exports: Map[Map[ExportBinding]], links: Map[Str], specifier: Str) -> Str {
  let linked = linked_target(links, specifier)
  return linked when linked in exports
  return specifier when specifier in exports
  var best = ""
  var best_prefix = -1
  for {key: name, value: _} in exports {
    continue unless "*" in name and model.ambient_module_match(name, specifier)
    let prefix = name.find("*") ?? 0
    if prefix > best_prefix {
      best_prefix = prefix
      best = name
    }
  }
  best
}

pure module_members(exports: Map[Map[ExportBinding]], links: Map[Str], specifier: Str) -> Map[ExportBinding] {
  let key = module_key(exports, links, specifier)
  if let Ok(members) = exports.get(key) { return members }
  {}
}

# The interface template a declaration-file interface declares: its bases and member list carry into the shared type model unchanged.
pure ambient_template(declaration: model.InterfaceDeclaration) -> model.InterfaceTemplate {
  model.InterfaceTemplate(exported: declaration.exported, parameters: [], bases: [typeref_type(base) for base in declaration.bases], members: declaration.members)
}

# The signature an ambient function declaration of a declaration module records, matched by name and the statement's span.
pure ambient_function_signature(library: model.Parsed, name: Str, at: model.Span) -> model.Signature? {
  for record in library.ambient_functions {
    if record.name == name and record.span.start >= at.start and record.span.end <= at.end { return record.signature }
  }
  null
}

pure merge_library_types(into: LibraryTypes, from: LibraryTypes) -> LibraryTypes {
  var interfaces = into.interfaces
  for {key: name, value: template} in from.interfaces {
    continue when name in interfaces
    interfaces[name] = template
  }
  var aliases = into.aliases
  for {key: name, value: alias} in from.aliases {
    continue when name in aliases
    aliases[name] = alias
  }
  LibraryTypes(interfaces:, aliases:)
}

pure module_text(libraries: Map[LibraryModule], name: Str) -> Str {
  if let Ok(module) = libraries.get(name) { return module.parsed.source.text }
  ""
}

pure record_diagnostic(by_module: Map[List[model.Diagnostic]], module: Str, diagnostic: model.Diagnostic) -> Map[List[model.Diagnostic]] {
  var by = by_module
  var items: List[model.Diagnostic] = []
  if let Ok(found) = by.get(module) { items = found }
  items += [diagnostic]
  by[module] = items
  by
}

pure reexport_cycle(failure_module: Str, dir: ReexportDir) -> ReexportFailure {
  let diagnostic = model.Diagnostic(category: .Unsupported, code: "unsupported", message: "Re-export cycle", file: dir.file, span: dir.span)
  ReexportFailure(module: failure_module, diagnostics: [diagnostic])
}

# Resolve the re-exports of one linked module after its targets: named re-exports copy the target binding (or mark it type-only), and star re-exports add every non-default target export the module does not already export.
pure resolve_reexports(name: Str, libraries: Map[LibraryModule], reexports: Map[List[ReexportDir]], state0: ReexportState) -> Result[ReexportState, ReexportFailure] {
  return Ok(state0) when name in state0.done
  let dirs = reexports.get(name) ?? []
  if name in state0.path {
    return Err(reexport_cycle(name, dirs[0])) when ! dirs.is_empty()
    let unreachable = model.Diagnostic(category: .Unsupported, code: "unsupported", message: "Re-export cycle", file: model.FileId(index: 0), span: model.Span(start: 0, end: 0))
    return Err(ReexportFailure(module: name, diagnostics: [unreachable]))
  }
  var state = state0
  state.path += [name]
  let text = module_text(libraries, name)
  for dir in dirs {
    continue unless dir.kind == .ReexportNamed or dir.kind == .ReexportTypeNamed
    return Err(reexport_cycle(name, dir)) when dir.target in state.path
    state = resolve_reexports(dir.target, libraries, reexports, state)?
    var names = state.exports.get(name) ?? {}
    let target_exports = state.exports.get(dir.target) ?? {}
    if ! (dir.original in target_exports) {
      let at = name_token(text, dir.span, "", dir.original, false) ?? dir.span
      let message = f"Module '\"{dir.specifier}\"' has no exported member '{dir.original}'."
      state.diagnostics = record_diagnostic(state.diagnostics, name, problem(dir.file, at, "TS2305", message))
      continue
    }
    if dir.exported in names {
      let diagnostic = model.Diagnostic(category: .Unsupported, code: "unsupported", message: "Duplicate export", file: dir.file, span: dir.span)
      return Err(ReexportFailure(module: name, diagnostics: [diagnostic]))
    }
    if dir.kind == .ReexportNamed {
      if let Ok(binding) = target_exports.get(dir.original) {
        names[dir.exported] = binding
        if let .DefaultFunction(_) = binding {
          let models = state.models.get(name) ?? LibraryTypes(interfaces: {}, aliases: {})
          let target_models = state.models.get(dir.target) ?? LibraryTypes(interfaces: {}, aliases: {})
          state.models[name] = merge_library_types(models, target_models)
        }
      }
    } else {
      names[dir.exported] = .TypeOnly
    }
    state.exports[name] = names
  }
  var star_sources: Map[Str] = {}
  var star_specifiers: Map[Str] = {}
  for dir in dirs {
    continue unless dir.kind == .ReexportStar or dir.kind == .ReexportTypeStar
    return Err(reexport_cycle(name, dir)) when dir.target in state.path
    state = resolve_reexports(dir.target, libraries, reexports, state)?
    var names = state.exports.get(name) ?? {}
    var models = state.models.get(name) ?? LibraryTypes(interfaces: {}, aliases: {})
    let target_exports = state.exports.get(dir.target) ?? {}
    let target_models = state.models.get(dir.target) ?? LibraryTypes(interfaces: {}, aliases: {})
    let ambiguous = collect {
      for {key: exported, value: binding} in target_exports {
        continue when exported == "default"
        if exported in names {
          continue unless exported in star_sources
          if let Ok(earlier_target) = star_sources.get(exported) {
            continue when earlier_target == dir.target
          }
          let earlier = star_specifiers.get(exported) ?? dir.specifier
          let message = f"Module \"{earlier}\" has already exported a member named '{exported}'. Consider explicitly re-exporting to resolve the ambiguity."
          yield problem(dir.file, dir.span, "TS2308", message)
          continue
        }
        if dir.kind == .ReexportTypeStar { names[exported] = .TypeOnly } else { names[exported] = binding }
        star_sources[exported] = dir.target
        star_specifiers[exported] = dir.specifier
      }
    }
    for item in ambiguous { state.diagnostics = record_diagnostic(state.diagnostics, name, item) }
    if dir.kind == .ReexportStar { models = merge_library_types(models, target_models) }
    state.exports[name] = names
    state.models[name] = models
  }
  state.path = state.path[..state.path.len() - 1]
  state.done += [name]
  Ok(state)
}

# A top-level statement of a library module that is not an export: imports, re-exports and local declarations.
pure library_local_statement(kind: model.Kind) -> Bool {
  if kind is .Import(_) or kind == .DefaultImport or kind == .NamespaceImport or kind == .SideEffectImport { return true }
  if kind == .Reexport or kind == .ExportAll or kind is .TypeOnly(_) or kind == .ModuleMarker or kind == .LocalExport { return true }
  return true when kind is .Constant(_) or kind is .Print or kind is .PrintInteger(_)
  false
}

# The re-export directives of one linked module in declaration order, with each specifier resolved to its linked module name.
pure module_reexports(module: LibraryModule, file: model.FileId) -> List[ReexportDir] {
  collect {
    for stmt in module.parsed.statements {
      let target = linked_target(module.links, stmt.specifier)
      if stmt.kind == .ExportAll {
        yield ReexportDir(kind: .ReexportStar, exported: "", original: "", target:, specifier: stmt.specifier, span: stmt.span, file:) when stmt.name == ""
        continue
      }
      if stmt.kind == .Reexport {
        let original = if stmt.value != "" { stmt.value } else { stmt.name }
        yield ReexportDir(kind: .ReexportNamed, exported: stmt.name, original:, target:, specifier: stmt.specifier, span: stmt.span, file:)
        continue
      }
      if let .TypeOnly(clause) = stmt.kind {
        if clause == .StarExport {
          yield ReexportDir(kind: .ReexportTypeStar, exported: "", original: "", target:, specifier: stmt.specifier, span: stmt.span, file:)
        } else if clause == .NamedExport {
          let original = if stmt.value != "" { stmt.value } else { stmt.name }
          yield ReexportDir(kind: .ReexportTypeNamed, exported: stmt.name, original:, target:, specifier: stmt.specifier, span: stmt.span, file:)
        }
      }
    }
  }
}

# A class declaration of a library module: generic parameters, base and heritage expressions, and every member's annotation and body must be modeled.
pure class_export_problem(declaration: model.ClassImplementation, scope: ModelScope, values: List[Str], depth: Int) -> Str? {
  return "nested class" when depth > 8
  let inner = ModelScope(names: scope.names, interfaces: scope.interfaces, aliases: scope.aliases, parameters: scope.parameters + declaration.type_parameters, values: scope.values, env: scope.env)
  if let reason = generic_parameter_problem(declaration.type_parameters, inner, 0) { return reason }
  if let base = declaration.base {
    if let reason = value_problem(base, values, inner, depth + 1) { return reason }
  }
  for part in declaration.heritage {
    if let reason = value_problem(part.value, values, inner, depth + 1) { return reason }
  }
  for element in declaration.elements {
    if let annotation = element.annotation {
      if let reason = annotation_problem(annotation, inner, 0) { return reason }
    }
    if let .InitializedField(field_initializer) = element.kind {
      if let value = field_initializer {
        if let reason = value_problem(value, values, inner, depth + 1) { return reason }
      }
      continue
    }
    if let .AccessorField(accessor_initializer) = element.kind {
      if let value = accessor_initializer {
        if let reason = value_problem(value, values, inner, depth + 1) { return reason }
      }
      continue
    }
    if let .InstanceMethod(function) = element.kind {
      if let reason = function_value_problem(function, values, inner, depth + 1) { return reason }
      continue
    }
    if let .GetAccessor(function) = element.kind {
      if let reason = function_value_problem(function, values, inner, depth + 1) { return reason }
      continue
    }
    if let .SetAccessor(function) = element.kind {
      if let reason = function_value_problem(function, values, inner, depth + 1) { return reason }
      continue
    }
    if let .ConstructorBody(function) = element.kind {
      if let reason = function_value_problem(function, values, inner, depth + 1) { return reason }
      continue
    }
    if let .StaticBlock(suite) = element.kind {
      if let reason = suite_problem(suite, values, inner, depth + 1) { return reason }
      continue
    }
    continue when element.kind == .EmptyMember
    return "class member"
  }
  null
}

# Names bound at the top level of a library module: imports and value declarations, which function bodies and initializers in the module can reference.
pure library_value_names(library: model.Parsed) -> List[Str] {
  collect {
    for stmt in library.statements {
      if stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport {
        yield stmt.name
        continue
      }
      if let .ModuleStatement(_, .Declaration(_, declarators)) = stmt.kind {
        for declarator in declarators {
          if let .NamePattern(name_raw) = declarator.target { let name = model.plain_name(name_raw); yield name }
        }
        continue
      }
      if let .ModuleStatement(_, .LocalFunction(function)) = stmt.kind { yield function.name; continue }
      if let .ModuleStatement(_, .LocalClass(name, _)) = stmt.kind { yield name; continue }
      if let .ModuleStatement(_, .EnumDeclaration(name, _, _)) = stmt.kind { yield name; continue }
      if let .ModuleStatement(_, .NamespaceDeclaration(name, _, _)) = stmt.kind { yield name; continue }
      if stmt.kind is .ArrowLet(_) or stmt.kind is .Implementation(_) or stmt.kind is .ExportFunction(_, _) or stmt.kind is .ExportProcedure(_) or stmt.kind is .ClassDeclared(_) or stmt.kind is .ExportConstruction(_, _) or stmt.kind is .ExportInteger(_) or stmt.kind is .ExportString(_) or stmt.kind is .ExportLet(_) or stmt.kind is .ExportMemberCall(_, _) or stmt.kind is .Constant(_) or stmt.kind == .Identity or stmt.kind is .DefaultFunction(_) or stmt.kind is .AmbientInitializer(_, _) or stmt.kind is .Ambient(_) or stmt.kind is .AmbientVariable(_, _, _) or stmt.kind is .AmbientLiteral(_, _, _) or stmt.kind is .AmbientTyped(_, _, _) or stmt.kind is .Declare(_) or stmt.kind is .AmbientClass(_) or stmt.kind is .AmbientInterface(_) or stmt.kind is .AmbientNamespace(_) {
        yield stmt.name
      }
    }
  }
}

# What a constructor call names: a modeled container or a type in scope, with its arguments checked.
pure construction_problem(path: List[Str], arguments: List[model.SignatureType], scope: ModelScope) -> Str? {
  return "qualified constructor name" when path.len() != 1
  let name = path[0]
  if arguments.is_empty() {
    if name in ["Set", "Map", "WeakSet", "WeakMap", "Array", "ReadonlySet", "ReadonlyMap", "ReadonlyArray", "Promise"] { return null }
    if let Ok(_) = scope.names.get(name) { return null }
    return f"named type reference '{name}'"
  }
  generic_reference_problem(name, arguments, scope, 0)
}

type ExportInference = {binding: ExportBinding?, reason: Str}

# The result type of a concise arrow body when its expression is a scalar, template or simple update; other bodies stay any so callers do not reject valid code.
pure concise_return_type(expression: model.ValueExpression, depth: Int) -> model.SignatureType {
  let any: model.SignatureType = .NamedType(["any"], [])
  return any when depth > 8
  if let .ParenthesizedValue(inner) = expression { return concise_return_type(inner, depth + 1) }
  if let .Scalar(literal) = expression { return widened_type(.LiteralTypeNode(literal)) }
  if let .TemplateValue(_, _) = expression { return .NamedType(["string"], []) }
  if let .Unary(_, _) = expression { return .NamedType(["number"], []) }
  if let .Binary(left, operator, right) = expression {
    if operator == .Add {
      let lhs = concise_return_type(left, depth + 1)
      let rhs = concise_return_type(right, depth + 1)
      if lhs == .NamedType(["string"], []) or rhs == .NamedType(["string"], []) { return .NamedType(["string"], []) }
      if lhs == .NamedType(["number"], []) and rhs == .NamedType(["number"], []) { return .NamedType(["number"], []) }
      return any
    }
    return any
  }
  if let .Ternary(_, yes, no) = expression {
    let first = concise_return_type(yes, depth + 1)
    let second = concise_return_type(no, depth + 1)
    return first when first == second
    return any
  }
  any
}

# The signature type of a literal object, array or scalar expression: scalar members widen unless the initializer is a const assertion, arrows keep parameter annotations and infer simple returns, and any unsupported member form gives null so the export stays an untyped value.
pure const_literal_type(expression: model.ValueExpression, depth: Int, asserted: Bool) -> model.SignatureType? {
  return null when depth > 8
  if let .ParenthesizedValue(inner) = expression { return const_literal_type(inner, depth + 1, asserted) }
  if let .AsExpression(inner, target) = expression {
    if target == .NamedType(["const"], []) { return const_literal_type(inner, depth + 1, true) }
    return null
  }
  if let .Scalar(literal) = expression {
    let node: model.SignatureType = .LiteralTypeNode(literal)
    return node when asserted
    return widened_type(node)
  }
  if let .TemplateValue(_, _) = expression { return .NamedType(["string"], []) }
  if let .Unary(_, _) = expression { return .NamedType(["number"], []) }
  if let .FunctionExpression(function) = expression {
    guard function.type_parameters.is_empty() else { return null }
    var result: model.SignatureType = .NamedType(["void"], [])
    if let annotated = function.result {
      result = annotated
    } else if let .Concise(body) = function.body {
      result = concise_return_type(body, depth + 1)
    } else if !function.asynchronous {
      result = .NamedType(["any"], [])
    }
    if function.asynchronous {
      if function.result != null {
        result = function.result ?? .NamedType(["any"], [])
      } else {
        result = .NamedType(["Promise"], [.NamedType(["any"], [])])
      }
    }
    return handler_type(EntryFunction(parameters: binding_parameters(function.parameters), result:))
  }
  if let .ObjectLiteral(elements, _) = expression {
    let members: List[model.InterfaceMember] = collect {
      for element in elements {
        return null when element.computed != null or element.name == ""
        guard let initializer = element.initializer else { return null }
        guard let value = const_literal_type(initializer, depth + 1, asserted) else { return null }
        yield .TypedProperty(unquoted_literal(element.name), false, value)
      }
    }
    return .ObjectType(members)
  }
  if let .ArrayLiteral(elements, _) = expression {
    return .ArrayType(.NamedType(["any"], [])) when elements.is_empty()
    let parts: List[model.SignatureType] = collect {
      for element in elements {
        return null when element == .Omitted
        guard let item = const_literal_type(element, depth + 1, asserted) else { return null }
        yield item
      }
    }
    return .ArrayType(make_union(parts))
  }
  null
}

# The export binding of a variable initializer: literals, function expressions, object and array literals and constructor calls have a modeled binding; other expressions report the construct that stops the check.
pure export_inference(expression: model.ValueExpression, scope: ModelScope, values: List[Str], depth: Int) -> ExportInference {
  return ExportInference(null, "nested initializer") when depth > 8
  if let .ParenthesizedValue(inner) = expression { return export_inference(inner, scope, values, depth + 1) }
  if let .AsExpression(inner, target) = expression {
    if target == .NamedType(["const"], []) {
      let base = export_inference(inner, scope, values, depth + 1)
      return base when base.reason != ""
      if base.binding == .AmbientValue {
        if let typed = const_literal_type(inner, depth + 1, true) { return ExportInference(.AmbientTyped(typed), "") }
      }
      return base
    }
    if let reason = alias_target_problem(target, scope, 0) { return ExportInference(null, reason) }
    return export_inference(inner, scope, values, depth + 1)
  }
  if let .Scalar(literal) = expression {
    let index = match literal {
      model.NumberLiteral(_) => { 0 }
      model.StringLiteral(_) => { 1 }
      model.BooleanLiteral(_) => { 2 }
      model.NullLiteral => { 4 }
    }
    return ExportInference(.PrimitiveValue(index), "")
  }
  if let .TemplateValue(_, spans) = expression {
    return ExportInference(.PrimitiveValue(1), "") when spans.is_empty()
  }
  if let .FunctionExpression(function) = expression {
    if let reason = function_value_problem(function, values, scope, depth + 1) { return ExportInference(null, reason) }
    let signature = DefaultSignature(type_parameters: function.type_parameters, parameters: binding_parameters(function.parameters), result: function.result)
    return ExportInference(.AmbientCallable([signature]), "")
  }
  if let .ObjectLiteral(_, _) = expression {
    if let reason = value_problem(expression, values, scope, depth + 1) { return ExportInference(null, reason) }
    if let typed = const_literal_type(expression, depth + 1, false) { return ExportInference(.AmbientTyped(typed), "") }
    return ExportInference(.AmbientValue, "")
  }
  if let .ArrayLiteral(_, _) = expression {
    if let reason = value_problem(expression, values, scope, depth + 1) { return ExportInference(null, reason) }
    if let typed = const_literal_type(expression, depth + 1, false) { return ExportInference(.AmbientTyped(typed), "") }
    return ExportInference(.AmbientValue, "")
  }
  if let .Construct(_, _) = expression {
    if let reason = value_problem(expression, values, scope, depth + 1) { return ExportInference(null, reason) }
    return ExportInference(.AmbientValue, "")
  }
  if let .Apply(_, _) = expression {
    if let reason = value_problem(expression, values, scope, depth + 1) { return ExportInference(null, reason) }
    return ExportInference(.AmbientValue, "")
  }
  if let reason = value_problem(expression, values, scope, depth + 1) { return ExportInference(null, reason) }
  ExportInference(null, "unmodeled initializer")
}

# A function body of call actions and a final returned binding: each call and the returned name must be modeled names.
pure function_body_problem(body: model.FunctionBody, values0: List[Str], scope: ModelScope, depth: Int) -> Str? {
  return "nested function body" when depth > 8
  var values = values0
  for action in body.actions {
    if let reason = value_problem(action.call, values, scope, depth + 1) { return reason }
    if let binding = action.binding {
      if binding not in values { values += [binding] }
    }
  }
  return f"unknown value '{body.returned}'" unless value_known(body.returned, values, scope.env)
  if let assertion = body.assertion {
    if let reason = annotation_problem(assertion, scope, 0) { return reason }
  }
  null
}

# A procedure body of method calls and for-of loops: each called receiver and iterated name must be modeled names.
pure procedure_problem(statements: List[model.BodyStatement], values0: List[Str], global_env: environment.Environment, depth: Int) -> Str? {
  return "nested procedure body" when depth > 8
  var values = values0
  for statement in statements {
    if let .MethodCall(receiver, _) = statement {
      return f"unknown value '{receiver}'" unless value_known(receiver, values, global_env)
      continue
    }
    if let .ForOf(iteration, inner) = statement {
      return f"unknown value '{iteration.iterable}'" unless value_known(iteration.iterable, values, global_env)
      var inner_values = values
      if iteration.name not in inner_values { inner_values += [iteration.name] }
      if let reason = procedure_problem(inner, inner_values, global_env, depth + 1) { return reason }
      continue
    }
    return "procedure statement"
  }
  null
}

pure value_known(name: Str, values: List[Str], global_env: environment.Environment) -> Bool {
  return true when name in values or name in body_runtime_names or environment.value_known(global_env, name)
  false
}

pure statement_construct(statement: model.FunctionStatement) -> Str {
  return "try statement" when statement is .Try(_, _, _)
  return "while loop" when statement is .While(_, _)
  return "do-while loop" when statement is .DoWhile(_, _)
  return "with statement" when statement is .With(_, _)
  return "for loop" when statement is .ForLoop(_, _, _, _)
  return "for-in or for-of loop" when statement is .ForEach(_, _, _, _)
  return "switch statement" when statement is .Switch(_, _)
  return "debugger statement" when statement == .Debugger
  return "enum declaration" when statement is .EnumDeclaration(_, _, _)
  return "namespace declaration" when statement is .NamespaceDeclaration(_, _, _)
  return "import equals declaration" when statement is .EntityImport(_, _)
  return "ambient declaration" when statement is .Erased(_, _)
  return "class declaration" when statement is .LocalClass(_, _)
  return "default function declaration" when statement is .ExportDefaultFunction(_)
  return "default class declaration" when statement is .AnonymousDefaultClass(_)
  return "export assignment" when statement is .ExportDefaultValue(_) or statement is .ExportAssignment(_)
  return "overload signature" when statement is .OverloadSignature(_)
  return "labeled jump statement" when statement is .BreakTo(_) or statement is .ContinueTo(_)
  return "jump statement" when statement == .Break or statement == .Continue
  return "labeled statement" when statement is .Labeled(_, _)
  return "case clause" when statement is .Case(_)
  return "default clause" when statement == .DefaultCase
  return "ambient module" when statement is .AmbientGlobal(_) or statement is .AmbientModule(_, _)
  return "prefixed statement" when statement is .Prefixed(_, _)
  return "exported statement" when statement is .Exported(_)
  return "export clause" when statement is .ExportClause(_)
  return "misplaced import" when statement is .MisplacedImport(_)
  return "misplaced export" when statement is .MisplacedExport(_)
  return "misplaced import equals" when statement is .MisplacedImportEquals(_, _)
  "statement"
}

pure argument_list_problem(arguments: List[model.ValueExpression], values: List[Str], scope: ModelScope, depth: Int) -> Str? {
  for argument in arguments {
    if let reason = value_problem(argument, values, scope, depth + 1) { return reason }
  }
  null
}

pure value_problem(expression: model.ValueExpression, values: List[Str], scope: ModelScope, depth: Int) -> Str? {
  return "deep expression" when depth > 64
  if let .ReadName(name_raw) = expression {
    let name = model.plain_name(name_raw)
    return null when value_known(name, values, scope.env)
    return f"unknown value '{name}'"
  }
  return null when expression is .Scalar(_) or expression is .RegularExpression(_) or expression is .NewTarget
  if let .ParenthesizedValue(inner) = expression { return value_problem(inner, values, scope, depth + 1) }
  if let .NonNull(inner) = expression { return value_problem(inner, values, scope, depth + 1) }
  if let .Negate(inner) = expression { return value_problem(inner, values, scope, depth + 1) }
  if let .TypeOfValue(inner) = expression { return value_problem(inner, values, scope, depth + 1) }
  if let .Unary(_, inner) = expression { return value_problem(inner, values, scope, depth + 1) }
  if let .PrefixUpdate(_, inner) = expression { return value_problem(inner, values, scope, depth + 1) }
  if let .Update(inner, _) = expression { return value_problem(inner, values, scope, depth + 1) }
  if let .DeleteValue(inner) = expression { return value_problem(inner, values, scope, depth + 1) }
  if let .SpreadValue(inner) = expression { return value_problem(inner, values, scope, depth + 1) }
  if let .AwaitValue(inner) = expression { return value_problem(inner, values, scope, depth + 1) }
  if let .AsExpression(inner, target) = expression {
    if target != .NamedType(["const"], []) {
      if let reason = annotation_problem(target, scope, 0) { return reason }
    }
    return value_problem(inner, values, scope, depth + 1)
  }
  if let .PropertyAccess(inner, _) = expression { return value_problem(inner, values, scope, depth + 1) }
  if let .OptionalAccess(inner, _) = expression { return value_problem(inner, values, scope, depth + 1) }
  if let .Indexed(inner, key) = expression {
    if let reason = value_problem(inner, values, scope, depth + 1) { return reason }
    return value_problem(key, values, scope, depth + 1)
  }
  if let .OptionalIndex(inner, key) = expression {
    if let reason = value_problem(inner, values, scope, depth + 1) { return reason }
    return value_problem(key, values, scope, depth + 1)
  }
  if let .Binary(left, _, right) = expression { return binary_value_problem(left, right, values, scope, depth) }
  if let .Sequence(left, right) = expression { return binary_value_problem(left, right, values, scope, depth) }
  if let .Assignment(left, _, right) = expression { return binary_value_problem(left, right, values, scope, depth) }
  if let .Ternary(condition, then_value, else_value) = expression {
    if let reason = value_problem(condition, values, scope, depth + 1) { return reason }
    if let reason = value_problem(then_value, values, scope, depth + 1) { return reason }
    return value_problem(else_value, values, scope, depth + 1)
  }
  if let .Apply(callee, arguments) = expression {
    if let reason = value_problem(callee, values, scope, depth + 1) { return reason }
    return argument_list_problem(arguments, values, scope, depth)
  }
  if let .OptionalCall(callee, arguments) = expression {
    if let reason = value_problem(callee, values, scope, depth + 1) { return reason }
    return argument_list_problem(arguments, values, scope, depth)
  }
  if let .Construct(callee, arguments) = expression {
    if let reason = value_problem(callee, values, scope, depth + 1) { return reason }
    if let items = arguments { return argument_list_problem(items, values, scope, depth) }
    return null
  }
  if let .ArrayLiteral(elements, _) = expression { return argument_list_problem(elements, values, scope, depth) }
  if let .ObjectLiteral(elements, _) = expression {
    for element in elements {
      if let computed = element.computed {
        if let reason = value_problem(computed, values, scope, depth + 1) { return reason }
      }
      if let initializer = element.initializer {
        if let reason = value_problem(initializer, values, scope, depth + 1) { return reason }
      } else if ! value_known(element.name, values, scope.env) {
        return f"unknown value '{element.name}'"
      }
    }
    return null
  }
  if let .FunctionExpression(function) = expression { return function_value_problem(function, values, scope, depth + 1) }
  if let .TemplateValue(_, spans) = expression {
    for span in spans {
      if let reason = value_problem(span.value, values, scope, depth + 1) { return reason }
    }
    return null
  }
  "expression"
}

pure binary_value_problem(left: model.ValueExpression, right: model.ValueExpression, values: List[Str], scope: ModelScope, depth: Int) -> Str? {
  if let reason = value_problem(left, values, scope, depth + 1) { return reason }
  value_problem(right, values, scope, depth + 1)
}

pure function_value_problem(function: model.FunctionValue, values: List[Str], scope: ModelScope, depth: Int) -> Str? {
  return "nested function body" when depth > 32
  let inner = ModelScope(names: scope.names, interfaces: scope.interfaces, aliases: scope.aliases, parameters: scope.parameters + function.type_parameters, values: scope.values, env: scope.env)
  if let reason = generic_parameter_problem(function.type_parameters, inner, 0) { return reason }
  var locals = values
  for parameter in function.parameters {
    if let annotation = parameter.annotation {
      if let reason = annotation_problem(annotation, inner, 0) { return reason }
    }
    if let fallback = parameter.fallback {
      if let reason = value_problem(fallback, locals, inner, depth + 1) { return reason }
    }
    if let reason = pattern_problem(parameter.target, locals, inner, 0) { return reason }
    for name in pattern_values(parameter.target) {
      if name not in locals { locals += [name] }
    }
  }
  if let result = function.result {
    if let reason = annotation_problem(result, inner, 0) { return reason }
  }
  if let .ArrowBlock(body) = function.body { return suite_problem(body, locals, inner, depth + 1) }
  if let .Concise(expression) = function.body { return value_problem(expression, locals, inner, depth + 1) }
  null
}

# The names a binding pattern binds, in source order.
pure pattern_values(pattern: model.Pattern) -> List[Str] {
  if let .NamePattern(name_raw) = pattern { let name = model.plain_name(name_raw); return [name] }
  if let .ArrayPattern(elements, _) = pattern {
    return collect {
      for element in elements {
        if let target = element.target {
          for name in pattern_values(target) { yield name }
        }
      }
    }
  }
  if let .ObjectPattern(properties, _) = pattern {
    return collect {
      for property in properties {
        for name in pattern_values(property.target) { yield name }
      }
    }
  }
  []
}

# Defaults and computed keys of a binding pattern must be modeled values.
pure pattern_problem(pattern: model.Pattern, values: List[Str], scope: ModelScope, depth: Int) -> Str? {
  return "nested binding pattern" when depth > 8
  if let .ArrayPattern(elements, _) = pattern {
    for element in elements {
      if let fallback = element.fallback {
        if let reason = value_problem(fallback, values, scope, depth + 1) { return reason }
      }
      if let target = element.target {
        if let reason = pattern_problem(target, values, scope, depth + 1) { return reason }
      }
    }
    return null
  }
  if let .ObjectPattern(properties, _) = pattern {
    for property in properties {
      if let computed = property.computed {
        if let reason = value_problem(computed, values, scope, depth + 1) { return reason }
      }
      if let fallback = property.fallback {
        if let reason = value_problem(fallback, values, scope, depth + 1) { return reason }
      }
      if let reason = pattern_problem(property.target, values, scope, depth + 1) { return reason }
    }
    return null
  }
  null
}

# A variable is in scope in its own function-expression initializer, as in `let fn = function () { return fn }`.
pure function_initializer(expression: model.ValueExpression) -> Bool {
  if let .ParenthesizedValue(inner) = expression { return function_initializer(inner) }
  if let .AsExpression(inner, _) = expression { return function_initializer(inner) }
  expression is .FunctionExpression(_)
}

pure suite_problem(suite: model.Suite, values0: List[Str], scope0: ModelScope, depth: Int, loop_depth = 0) -> Str? {
  return "nested statements" when depth > 32
  var values = values0
  var scope = scope0
  # Function declarations hoist within their enclosing function body, so later declarations are callable from earlier statements.
  for statement in suite.statements {
    if let .LocalFunction(function) = statement {
      if function.name != "" and function.name not in values { values += [function.name] }
    }
  }
  for statement in suite.statements {
    if let .LocalType(name, alias) = statement {
      let inner = ModelScope(names: scope.names, interfaces: scope.interfaces, aliases: scope.aliases, parameters: scope.parameters + alias.type_parameters, values: scope.values, env: scope.env)
      if let reason = generic_parameter_problem(alias.type_parameters, inner, 0) { return reason }
      if let reason = alias_target_problem(alias.target, inner, 0) { return reason }
      var aliases = scope.aliases
      aliases[name] = alias
      var names = scope.names
      names[name] = true
      scope = ModelScope(names:, interfaces: scope.interfaces, aliases:, parameters: scope.parameters, values: scope.values, env: scope.env)
      continue
    }
    if let .LocalInterface(name, template) = statement {
      if let reason = template_problem(template, scope, depth + 1) { return reason }
      var interfaces = scope.interfaces
      interfaces[name] = template.parameters.len()
      scope = ModelScope(names: scope.names, interfaces:, aliases: scope.aliases, parameters: scope.parameters, values: scope.values, env: scope.env)
      continue
    }
    if let .Declaration(_, declarators) = statement {
      for declarator in declarators {
        if let annotation = declarator.annotation {
          if let reason = annotation_problem(annotation, scope, 0) { return reason }
        }
        if let initializer = declarator.initializer {
          if let .NamePattern(name_raw) = declarator.target {
            let name = model.plain_name(name_raw)
            if function_initializer(initializer) and name not in values { values += [name] }
          }
          if let reason = value_problem(initializer, values, scope, depth + 1) { return reason }
        }
        if let reason = pattern_problem(declarator.target, values, scope, 0) { return reason }
        for name in pattern_values(declarator.target) {
          if name not in values { values += [name] }
        }
      }
      continue
    }
    continue when statement is .ReturnVoid or statement == .EmptyStatement
    if let .ReturnValue(expression) = statement {
      if let reason = value_problem(expression, values, scope, depth + 1) { return reason }
      continue
    }
    if let .ThrowValue(expression) = statement {
      if let reason = value_problem(expression, values, scope, depth + 1) { return reason }
      continue
    }
    if let .Evaluate(expression) = statement {
      if let reason = value_problem(expression, values, scope, depth + 1) { return reason }
      continue
    }
    if let .Reassign(name_raw, expression) = statement {
      let name = model.plain_name(name_raw)
      guard value_known(name, values, scope.env) else { return f"unknown value '{name}'" }
      if let reason = value_problem(expression, values, scope, depth + 1) { return reason }
      continue
    }
    if let .IfElse(condition, then_suite, else_suite) = statement {
      if let reason = value_problem(condition, values, scope, depth + 1) { return reason }
      if let reason = suite_problem(then_suite, values, scope, depth + 1, loop_depth) { return reason }
      if let reason = suite_problem(else_suite, values, scope, depth + 1, loop_depth) { return reason }
      continue
    }
    if let .Try(body, handler, finalizer) = statement {
      if let reason = suite_problem(body, values, scope, depth + 1, loop_depth) { return reason }
      if let catch_clause = handler {
        var catch_values = values
        if let binding = catch_clause.binding {
          if let reason = pattern_problem(binding, values, scope, 0) { return reason }
          for name in pattern_values(binding) {
            if name not in catch_values { catch_values += [name] }
          }
        }
        if let fallback = catch_clause.fallback {
          if let reason = value_problem(fallback, values, scope, depth + 1) { return reason }
        }
        if let reason = suite_problem(catch_clause.body, catch_values, scope, depth + 1, loop_depth) { return reason }
      }
      if let finally_block = finalizer {
        if let reason = suite_problem(finally_block, values, scope, depth + 1, loop_depth) { return reason }
      }
      continue
    }
    if let .Conditional(condition, body) = statement {
      if let reason = value_problem(condition, values, scope, depth + 1) { return reason }
      if let reason = suite_problem(body, values, scope, depth + 1, loop_depth) { return reason }
      continue
    }
    if let .NestedBlock(inner) = statement {
      if let reason = suite_problem(inner, values, scope, depth + 1, loop_depth) { return reason }
      continue
    }
    if let .While(condition, body) = statement {
      if let reason = value_problem(condition, values, scope, depth + 1) { return reason }
      if let reason = suite_problem(body, values, scope, depth + 1, loop_depth + 1) { return reason }
      continue
    }
    if let .DoWhile(body, condition) = statement {
      if let reason = suite_problem(body, values, scope, depth + 1, loop_depth + 1) { return reason }
      if let reason = value_problem(condition, values, scope, depth + 1) { return reason }
      continue
    }
    if let .ForLoop(init, condition, update, body) = statement {
      var inner_values = values
      if let start = init {
        if let .InitDeclaration(_, declarators) = start {
          for declarator in declarators {
            if let annotation = declarator.annotation {
              if let reason = annotation_problem(annotation, scope, 0) { return reason }
            }
            if let initializer = declarator.initializer {
              if let reason = value_problem(initializer, inner_values, scope, depth + 1) { return reason }
            }
            if let reason = pattern_problem(declarator.target, inner_values, scope, 0) { return reason }
            for name in pattern_values(declarator.target) {
              if name not in inner_values { inner_values += [name] }
            }
          }
        } else if let .InitExpression(expression) = start {
          if let reason = value_problem(expression, inner_values, scope, depth + 1) { return reason }
        }
      }
      if let test = condition {
        if let reason = value_problem(test, inner_values, scope, depth + 1) { return reason }
      }
      if let step = update {
        if let reason = value_problem(step, inner_values, scope, depth + 1) { return reason }
      }
      if let reason = suite_problem(body, inner_values, scope, depth + 1, loop_depth + 1) { return reason }
      continue
    }
    if let .ForEach(_, target, iterable, body) = statement {
      if let reason = value_problem(iterable, values, scope, depth + 1) { return reason }
      var inner_values = values
      if let .Declared(_, declarators) = target {
        for declarator in declarators {
          if let annotation = declarator.annotation {
            if let reason = annotation_problem(annotation, scope, 0) { return reason }
          }
          if let reason = pattern_problem(declarator.target, inner_values, scope, 0) { return reason }
          for name in pattern_values(declarator.target) {
            if name not in inner_values { inner_values += [name] }
          }
        }
      } else if let .Existing(expression) = target {
        if let reason = value_problem(expression, inner_values, scope, depth + 1) { return reason }
      }
      if let reason = suite_problem(body, inner_values, scope, depth + 1, loop_depth + 1) { return reason }
      continue
    }
    if let .Switch(subject, clauses) = statement {
      if let reason = value_problem(subject, values, scope, depth + 1) { return reason }
      var group: List[model.FunctionStatement] = []
      for clause in clauses {
        if let .Case(test) = clause {
          if !group.is_empty() {
            if let reason = suite_problem(model.Suite(statements: group, bare: false, multiline: false), values, scope, depth + 1, loop_depth + 1) { return reason }
            group = []
          }
          if let reason = value_problem(test, values, scope, depth + 1) { return reason }
          continue
        }
        if clause == .DefaultCase {
          if !group.is_empty() {
            if let reason = suite_problem(model.Suite(statements: group, bare: false, multiline: false), values, scope, depth + 1, loop_depth + 1) { return reason }
            group = []
          }
          continue
        }
        group += [clause]
      }
      if !group.is_empty() {
        if let reason = suite_problem(model.Suite(statements: group, bare: false, multiline: false), values, scope, depth + 1, loop_depth + 1) { return reason }
      }
      continue
    }
    continue when loop_depth > 0 and (statement == .Break or statement == .Continue)
    if let .LocalFunction(function) = statement {
      if let reason = function_value_problem(function, values, scope, depth + 1) { return reason }
      if function.name != "" and function.name not in values { values += [function.name] }
      continue
    }
    return statement_construct(statement)
  }
  null
}

type PrimitiveExport = {site: model.Span, target: Int, error: model.Diagnostic?}

pure primitive_export(file: model.FileId, stmt: model.Statement) -> PrimitiveExport? {
  let site = match stmt.kind {
    model.ExportInteger(binding) => binding
    model.ExportString(binding) => binding
    else => { return null }
  }
  let actual = if stmt.kind is .ExportInteger(_) { "number" } else { "string" }
  let expected = if stmt.annotation == "" { actual } else { stmt.annotation }
  return null unless expected in ["number", "string"]
  let error = if actual == expected { null } else { problem(file, site, "TS2322", mismatch(actual, expected)) }
  PrimitiveExport(site:, target: if expected == "number" { 0 } else { 1 }, error:)
}

pure default_primitive(value: model.ValueExpression) -> Int? {
  if let .Scalar(.NumberLiteral(_)) = value { return 0 }
  if let .Scalar(.StringLiteral(_)) = value { return 1 }
  if let .ParenthesizedValue(inner) = value { return default_primitive(inner) }
  null
}

type Scope = {aliases: Map[Int]}

pure bind(entry: model.Parsed, annotations: List[edits.Annotation]) -> Scope {
  var aliases: Map[Int] = {}
  for item in annotations {
    let stmt = entry.statements[item.statement]
    if stmt.kind is .Import(_) or stmt.kind == .DefaultImport {
      aliases[stmt.name] = (aliases.get(stmt.name) ?? 0) + 1
    }
  }
  Scope(aliases:)
}

pure identity_signature(signature: model.Signature) -> Bool {
  return false when signature.exported or signature.type_parameters.len() != 1 or signature.parameters.len() != 1
  let parameter = signature.type_parameters[0]
  return false when parameter.constraint != null or parameter.fallback != null
  let input = signature.parameters[0]
  let variable = model.NamedType([parameter.name], [])
  input.kind == .RequiredParameter and input.target == variable and signature.result == variable
}

pure merge_diagnostics(first: List[model.Diagnostic], second: List[model.Diagnostic]) -> List[model.Diagnostic] {
  var all: List[model.Diagnostic] = [item for item in first]
  for item in second { all += [item] }
  var sorted: List[model.Diagnostic] = []
  for item in all {
    var at = sorted.len()
    var i = 0
    while i < sorted.len() {
      guard item.span.start >= sorted[i].span.start else {
        at = i
        break
      }
      i += 1
    }
    sorted = sorted[..at] + [item] + sorted[at..sorted.len()]
  }
  sorted
}

pure source_lines(text: Str) -> List[Int] {
  var starts = [0]
  var at = 0
  let limit = text.byte_len()
  while at < limit {
    let b = text.byte_at(at) ?? -1
    if b == 10 or (b == 13 and (text.byte_at(at + 1) ?? -1) != 10) {
      if at + 1 < limit { starts += [at + 1] }
    } else if b == 226 and (text.byte_at(at + 1) ?? -1) == 128 and (text.byte_at(at + 2) ?? -1) in [168, 169] {
      if at + 3 < limit { starts += [at + 3] }
      at += 2
    }
    at += 1
  }
  starts
}

pure line_index(starts: List[Int], offset: Int) -> Int {
  var low = 0
  var high = starts.len()
  while low + 1 < high {
    let mid = (low + high) / 2
    if starts[mid] <= offset { low = mid } else { high = mid }
  }
  low
}

pure line_slice(text: Str, starts: List[Int], line: Int) -> Str {
  let start = starts[line]
  let end = if line + 1 < starts.len() { starts[line + 1] } else { text.byte_len() }
  text.byte_slice(start, end - start)
}

pure blank_or_line_comment(line: Str) -> Bool {
  var at = 0
  let limit = line.byte_len()
  while at < limit {
    let b = line.byte_at(at) ?? -1
    break unless b in [9, 10, 11, 12, 13, 32]
    at += 1
  }
  return true when at >= limit
  let first = line.byte_at(at) ?? -1
  first == 47 and (line.byte_at(at + 1) ?? -1) == 47
}

pure covered_line(text: Str, starts: List[Int], directive: model.Directive) -> Int {
  var line = line_index(starts, directive.span.start) + 1
  while line < starts.len() {
    return line unless blank_or_line_comment(line_slice(text, starts, line))
    line += 1
  }
  -1
}

pure apply_directives(entry: model.Parsed, diagnostics: List[model.Diagnostic]) -> List[model.Diagnostic] {
  return diagnostics when entry.directives.is_empty()
  let text = entry.source.text
  let starts = source_lines(text)
  let covered = [covered_line(text, starts, directive) for directive in entry.directives]
  var used = [false for _ in entry.directives]
  let kept: List[model.Diagnostic] = collect {
    for item in diagnostics {
      var suppressed = false
      if item.category in [model.Semantic, model.Syntax] {
        let line = line_index(starts, item.span.start)
        var matched = -1
        for i in range(entry.directives.len()) {
          if covered[i] == line and covered[i] >= 0 { matched = i }
        }
        if matched >= 0 {
          used[matched] = true
          suppressed = true
        }
      }
      yield item when ! suppressed
    }
  }
  let reported: List[model.Diagnostic] = [
    problem(entry.source.id, entry.directives[i].span, "TS2578", "Unused '@ts-expect-error' directive.")
    for i in range(entry.directives.len())
    if ! used[i] and entry.directives[i].kind == .ExpectError
  ]
  merge_diagnostics(kept, reported)
}

pure simple_type_alias(alias: model.AliasDeclaration) -> Bool {
  guard alias.type_parameters.is_empty() else { return false }
  if let .NamedType(path, arguments) = alias.target {
    return path.len() == 1 and arguments.is_empty() and path[0] in ["number", "string", "boolean", "any", "unknown", "never", "void", "undefined", "null", "object", "symbol", "bigint"]
  }
  alias.target is .LiteralTypeNode(_)
}

type ResolvedDecl = {decided: Bool, diagnostics: List[model.Diagnostic]}

pure name_token(text: Str, span: model.Span, declared: Str, name: Str, last: Bool) -> model.Span? {
  var skipped = declared == ""
  let found: List[model.Span] = collect {
    for token in binder.identifiers(text, span.start, span.end) {
      let word = text.byte_slice(token.start, token.end - token.start)
      if !skipped and word == declared {
        skipped = true
        continue
      }
      yield token when word == name
    }
  }
  return null when found.is_empty()
  return found[-1] when last
  found[0]
}

pure missing_name(file: model.FileId, span: model.Span, name: Str, candidates: List[Str]) -> model.Diagnostic {
  let suggestion = suggest.closest(name, candidates)
  return problem(file, span, "TS2304", f"Cannot find name '{name}'.") when suggestion == null
  problem(file, span, "TS2552", f"Cannot find name '{name}'. Did you mean '{suggestion}'?")
}

pure extra_covers(extra: List[model.Diagnostic], file: model.FileId, span: model.Span) -> Bool {
  for item in extra {
    return true when item.file == file and item.span.start >= span.start and item.span.end <= span.end
  }
  false
}

pure diagnostic_key(item: model.Diagnostic) -> Str {
  f"{item.file.index}:{item.span.start}"
}

pure extra_unreported(bound: List[model.Diagnostic], diagnostics: List[model.Diagnostic], extra: List[model.Diagnostic]) -> List[model.Diagnostic] {
  var known: Set[Str] = set.empty()
  for item in bound { known = known.add(diagnostic_key(item)) }
  for item in diagnostics { known = known.add(diagnostic_key(item)) }
  collect {
    for item in extra {
      continue when diagnostic_key(item) in known
      yield item
    }
  }
}

pure initializer_unresolved(initializer: model.ValueExpression?, unresolved: List[Str]) -> Bool {
  if let given = initializer {
    if let .ReadName(name_raw) = given { let name = model.plain_name(name_raw); return name in unresolved }
  }
  false
}

pure resolve_declaration(
  file: model.FileId,
  text: Str,
  stmt: model.Statement,
  known_types: Set[Str],
  type_candidates: List[Str],
  value_candidates: List[Str],
  unresolved: List[Str],
) -> ResolvedDecl {
  if let .ModuleStatement(_, inner) = stmt.kind {
    if let .Declaration(_, declarators) = inner {
      if declarators.len() == 1 {
        if let .NamePattern(__raw) = declarators[0].target {
          let _ = model.plain_name(__raw)
          let decl = declarators[0]
          var safe = true
          let unresolved_use = initializer_unresolved(decl.initializer, unresolved)
          let missing: List[model.Diagnostic] = collect {
            if let annotation = decl.annotation {
              if let .NamedType(path, arguments) = annotation {
                if path.len() == 1 and arguments.is_empty() {
                  let name = path[0]
                  if name not in known_types {
                    if let at = name_token(text, stmt.span, stmt.name, name, false) {
                      yield missing_name(file, at, name, type_candidates)
                    } else { safe = false }
                  }
                } else { safe = false }
              } else { safe = false }
            }
            if let initializer = decl.initializer {
              if let .ReadName(name_raw) = initializer {
                let name = model.plain_name(name_raw)
                if name not in unresolved {
                  if name not in value_candidates {
                    if let at = name_token(text, stmt.span, stmt.name, name, true) {
                      yield missing_name(file, at, name, value_candidates)
                    } else { safe = false }
                  } else { safe = false }
                }
              } else if !(initializer is .Scalar(_)) { safe = false }
            }
          }
          return ResolvedDecl(true, missing) when safe and (! missing.is_empty() or unresolved_use)
        }
      }
    }
  }
  ResolvedDecl(false, [])
}

pure evaluate(entry: model.Parsed, linked: LinkedModules, ambients: List[model.Parsed], previous: edits.Snapshot?, extra: List[model.Diagnostic] = [], global_env: environment.Environment = environment.empty(), declarations: environment_cache.Declarations = environment_cache.empty_declarations(), no_implicit_any = true, declaration_roots: List[model.Parsed] = []) -> Checked {
  let {libraries, entry: entry_links, ..} = linked
  let file = entry.source.id
  let start = model.Span(start: 0, end: 0)
  var print_type = ""
  var output_declarations = 0
  var ambient_modules: List[AmbientModuleDecl] = []
  for ambient in ambients {
    for stmt in ambient.statements {
      if let .ModuleStatement(_, .AmbientModule(name, _)) = stmt.kind {
        for record in ambient.ambient_modules {
          if record.name == name and record.span.start >= stmt.span.start and record.span.end <= stmt.span.end {
            ambient_modules += [AmbientModuleDecl(record:, file: ambient.source.id)]
          }
        }
        continue
      }
      output_declarations += 1
      if output_declarations > 1 {
        return unsupported(file, start, "Expected one ambient output declaration")
      }
      guard let parameter = output_parameter(stmt.kind) else {
        return unsupported(ambient.source.id, stmt.span, "Unsupported ambient declaration")
      }
      if stmt.name == "print" { print_type = parameter }
    }
  }

  var by_file: Map[List[model.Diagnostic]] = {}
  var exports: Map[Map[ExportBinding]] = {}
  var type_models: Map[LibraryTypes] = {}
  var reexports: Map[List[ReexportDir]] = {}
  for {key, value: module} in libraries {
    let library = module.parsed
    var templates: Map[model.InterfaceTemplate] = {}
    var aliases: Map[model.AliasDeclaration] = {}
    for stmt in library.statements {
      if let .Interface(shape) = stmt.kind {
        if shape.exported {
          templates[stmt.name] = model.InterfaceTemplate(exported: shape.exported, parameters: [], bases: [], members: [.RequiredProperty(property) for property in shape.properties])
        }
      } else if let .AmbientInterface(declaration) = stmt.kind {
        if declaration.exported { templates[stmt.name] = ambient_template(declaration) }
      } else if let .TemplateInterface(template) = stmt.kind {
        if template.exported { templates[stmt.name] = template }
      } else if let .TypeAlias(alias) = stmt.kind {
        if alias.exported { aliases[stmt.name] = alias }
      }
    }
    type_models[key] = LibraryTypes(interfaces: templates, aliases:)
  }
  for {key, value: module} in libraries {
    let library = module.parsed
    var names: Map[ExportBinding] = {}
    var modeled: Map[Bool] = {}
    var interfaces: Map[Int] = {}
    var templates: Map[model.InterfaceTemplate] = {}
    var aliases: Map[model.AliasDeclaration] = {}
    for stmt in library.statements {
      if let .Interface(shape) = stmt.kind {
        interfaces[stmt.name] = 0
        modeled[stmt.name] = true
        templates[stmt.name] = model.InterfaceTemplate(exported: shape.exported, parameters: [], bases: [], members: [.RequiredProperty(property) for property in shape.properties])
      } else if let .TemplateInterface(template) = stmt.kind {
        interfaces[stmt.name] = template.parameters.len()
        modeled[stmt.name] = true
        templates[stmt.name] = template
      } else if let .Generic(_) = stmt.kind {
        interfaces[stmt.name] = 1
        modeled[stmt.name] = true
      } else if let .AmbientInterface(declaration) = stmt.kind {
        interfaces[stmt.name] = 0
        modeled[stmt.name] = true
        templates[stmt.name] = ambient_template(declaration)
      } else if let .GenericInterface(_) = stmt.kind {
        interfaces[stmt.name] = 1
        modeled[stmt.name] = true
      } else if let .TypeAlias(alias) = stmt.kind {
        modeled[stmt.name] = true
        aliases[stmt.name] = alias
      }
    }
    for stmt in library.statements {
      continue unless stmt.kind is .Import(_) or stmt.kind is .TypeOnly(_) or stmt.kind is .DefaultImport
      guard let target = module.links.get(stmt.specifier) else { continue }
      guard let models = type_models.get(target) else { continue }
      continue when stmt.name == "" and stmt.kind != .DefaultImport
      let original = if stmt.kind == .DefaultImport or stmt.value == "default" { "default" } else if stmt.value != "" { stmt.value } else { stmt.name }
      if let Ok(template) = models.interfaces.get(original) {
        if stmt.name != "" and stmt.name not in templates { templates[stmt.name] = template }
        if stmt.name != "" { modeled[stmt.name] = true; interfaces[stmt.name] = template.parameters.len() }
      } else if let Ok(alias) = models.aliases.get(original) {
        if stmt.name != "" and stmt.name not in aliases { aliases[stmt.name] = alias }
        if stmt.name != "" { modeled[stmt.name] = true }
      } else if stmt.name != "" and stmt.name not in templates and stmt.name not in aliases {
        # An import naming no export is reported as TS2305; modeling the missing binding as any lets the module's own type declarations validate instead of refusing.
        aliases[stmt.name] = model.AliasDeclaration(exported: false, type_parameters: [], target: .NamedType(["any"], []))
        modeled[stmt.name] = true
      }
    }
    let module_values = library_value_names(library)
    reexports[key] = module_reexports(module, library.source.id)
    var overloads: Map[List[DefaultSignature]] = {}
    let errors = collect {
      for stmt in library.statements {
        continue when library_local_statement(stmt.kind)
        if let .Interface(shape) = stmt.kind { continue unless shape.exported }
        if let .Generic(shape) = stmt.kind { continue unless shape.exported }
        if let .TemplateInterface(template) = stmt.kind { continue unless template.exported }
        if let .TypeAlias(alias) = stmt.kind {
          if let reason = alias_problem(alias, modeled, interfaces, aliases, global_env, module_values) {
            let prefix = if alias.exported { "Unsupported exported type alias" } else { "Unsupported type alias" }
            return unsupported(library.source.id, stmt.span, f"{prefix}: {reason}")
          }
          continue unless alias.exported
          names[stmt.name] = .TypeOnly
          modeled[stmt.name] = true
          aliases[stmt.name] = alias
          continue
        }
        if let .AmbientInterface(declaration) = stmt.kind { continue unless declaration.exported }
        if let .GenericInterface(declaration) = stmt.kind { continue unless declaration.exported }
        if let .ArrowLet(arrow) = stmt.kind { continue unless arrow.exported }
        if let .ClassDeclared(declaration) = stmt.kind { continue unless declaration.exported }
        if let .ModuleStatement(exported, _) = stmt.kind { continue unless exported }
        let overloading = stmt.kind is .Overload(_) or stmt.kind is .Declare(_) or (stmt.kind is .Implementation(_) and stmt.name in overloads)
        return unsupported(library.source.id, stmt.span, "Duplicate export") when stmt.name in names and !overloading
        if stmt.kind == .Identity {
          names[stmt.name] = .IdentityFunction
          continue
        }
        if let .Overload(signature) = stmt.kind {
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          if let reason = signature_problem(signature, scope, 0) {
            return unsupported(library.source.id, stmt.span, f"Unsupported exported function: {reason}")
          }
          let overloaded = DefaultSignature(type_parameters: signature.type_parameters, parameters: signature_parameters(signature.parameters), result: signature.result)
          var list: List[DefaultSignature] = []
          if let Ok(found) = overloads.get(stmt.name) { list = found }
          list += [overloaded]
          overloads[stmt.name] = list
          names[stmt.name] = .AmbientCallable(list)
          continue
        }
        if let .Interface(shape) = stmt.kind {
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          var fields = []
          for field in shape.properties {
            if field.name in fields { return unsupported(library.source.id, stmt.span, "Unsupported exported interface") }
            if let reason = alias_target_problem(typeref_type(field.target), scope, 0) {
              return unsupported(library.source.id, stmt.span, f"Unsupported exported interface: {reason}")
            }
            fields += [field.name]
          }
          names[stmt.name] = .TypeOnly
          modeled[stmt.name] = true
          templates[stmt.name] = model.InterfaceTemplate(exported: shape.exported, parameters: [], bases: [], members: [.RequiredProperty(property) for property in shape.properties])
          continue
        }
        if let .Generic(shape) = stmt.kind {
          let parameter = model.TypeParameter(name: stmt.annotation, constraint: null, fallback: null, modifiers: [])
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [parameter], values: module_values, env: global_env)
          for field in shape.properties {
            if let reason = alias_target_problem(typeref_type(field.target), scope, 0) {
              return unsupported(library.source.id, stmt.span, f"Unsupported exported interface: {reason}")
            }
          }
          names[stmt.name] = .TypeOnly
          modeled[stmt.name] = true
          continue
        }
        if let .TemplateInterface(template) = stmt.kind {
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          if let reason = template_problem(template, scope, 0) {
            return unsupported(library.source.id, stmt.span, f"Unsupported exported interface: {reason}")
          }
          names[stmt.name] = .TypeOnly
          modeled[stmt.name] = true
          templates[stmt.name] = template
          continue
        }
        if let .ExportDefault(value) = stmt.kind {
          guard let index = default_primitive(value) else {
            return unsupported(library.source.id, stmt.span, "Unsupported default export")
          }
          names["default"] = .PrimitiveValue(index)
          continue
        }
        if let .Implementation(implementation) = stmt.kind {
          let prefix = if implementation.default_export { "Unsupported default export" } else { "Unsupported exported function" }
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: implementation.type_parameters, values: module_values, env: global_env)
          if let reason = generic_parameter_problem(implementation.type_parameters, scope, 0) {
            return unsupported(library.source.id, stmt.span, f"{prefix}: {reason}")
          }
          for parameter in implementation.parameters {
            if let reason = annotation_problem(parameter.target, scope, 0) {
              return unsupported(library.source.id, stmt.span, f"{prefix}: {reason}")
            }
          }
          if let result = implementation.result {
            if let reason = alias_target_problem(result, scope, 0) {
              return unsupported(library.source.id, stmt.span, f"{prefix}: {reason}")
            }
          }
          let values = [parameter.name for parameter in implementation.parameters] + module_values
          if let reason = suite_problem(implementation.body, values, scope, 0) {
            return unsupported(library.source.id, stmt.span, f"{prefix}: {reason}")
          }
          let signature = DefaultSignature(type_parameters: implementation.type_parameters, parameters: signature_parameters(implementation.parameters), result: implementation.result)
          if implementation.default_export {
            names["default"] = .DefaultFunction(signature)
          } else if stmt.name in overloads {
            names[stmt.name] = .AmbientCallable(overloads[stmt.name])
          } else {
            names[stmt.name] = .DefaultFunction(signature)
          }
          continue
        }
        if let .DefaultFunction(function) = stmt.kind {
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          if let reason = function_value_problem(function, module_values, scope, 0) {
            return unsupported(library.source.id, stmt.span, f"Unsupported default export: {reason}")
          }
          names["default"] = .DefaultFunction(DefaultSignature(type_parameters: function.type_parameters, parameters: binding_parameters(function.parameters), result: function.result))
          continue
        }
        if let .ExportConstruction(path, arguments) = stmt.kind {
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          if let reason = construction_problem(path, arguments, scope) {
            return unsupported(library.source.id, stmt.span, f"Unsupported exported variable: {reason}")
          }
          names[stmt.name] = .AmbientValue
          continue
        }
        if let .ExportLet(_) = stmt.kind {
          names[stmt.name] = .PrimitiveValue(0)
          continue
        }
        if let .ExportMemberCall(path, literals) = stmt.kind {
          let callee = path.join(".")
          if callee == "Symbol.for" and literals.len() == 1 {
            names[stmt.name] = .PrimitiveValue(5)
            continue
          }
          return unsupported(library.source.id, stmt.span, f"Unsupported exported variable: member call '{callee}'")
        }
        if let .ArrowLet(arrow) = stmt.kind {
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          if let target = arrow.target {
            if let reason = alias_target_problem(target, scope, 0) {
              return unsupported(library.source.id, stmt.span, f"Unsupported exported function: {reason}")
            }
          }
          for parameter in arrow.parameters {
            if let target = parameter.target {
              if let reason = annotation_problem(target, scope, 0) {
                return unsupported(library.source.id, stmt.span, f"Unsupported exported function: {reason}")
              }
            }
          }
          if let result = arrow.result {
            if let reason = alias_target_problem(result, scope, 0) {
              return unsupported(library.source.id, stmt.span, f"Unsupported exported function: {reason}")
            }
          }
          let values = [parameter.name for parameter in arrow.parameters] + module_values
          if let .ArrowBlock(suite) = arrow.body {
            if let reason = suite_problem(suite, values, scope, 0) {
              return unsupported(library.source.id, stmt.span, f"Unsupported exported function: {reason}")
            }
          } else if let .Concise(expression) = arrow.body {
            if let reason = value_problem(expression, values, scope, 0) {
              return unsupported(library.source.id, stmt.span, f"Unsupported exported function: {reason}")
            }
          }
          let parameters = collect {
            for parameter in arrow.parameters {
              var target: model.SignatureType = .NamedType(["any"], [])
              if let annotated = parameter.target { target = annotated }
              yield DefaultParameter(name: parameter.name, optional: false, rest: false, target:)
            }
          }
          let signature = DefaultSignature(type_parameters: [], parameters:, result: arrow.result)
          names[stmt.name] = .AmbientCallable([signature])
          continue
        }
        if let .ModuleStatement(_, .Declaration(_, declarators)) = stmt.kind {
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          for declarator in declarators {
            var exported_name = ""
            if let .NamePattern(name_raw) = declarator.target {
              let name = model.plain_name(name_raw)
              exported_name = name
            } else {
              return unsupported(library.source.id, stmt.span, "Unsupported exported variable: binding pattern")
            }
            return unsupported(library.source.id, stmt.span, "Duplicate export") when exported_name in names
            if let annotation = declarator.annotation {
              if let reason = alias_target_problem(annotation, scope, 0) {
                return unsupported(library.source.id, stmt.span, f"Unsupported exported variable: {reason}")
              }
            }
            guard let initializer = declarator.initializer else {
              return unsupported(library.source.id, stmt.span, "Unsupported exported variable: no initializer")
            }
            let inferred = export_inference(initializer, scope, [@module_values, exported_name], 0)
            if inferred.reason != "" {
              return unsupported(library.source.id, stmt.span, f"Unsupported exported variable: {inferred.reason}")
            }
            guard let binding = inferred.binding else {
              return unsupported(library.source.id, stmt.span, "Unsupported exported variable: unmodeled initializer")
            }
            names[exported_name] = binding
          }
          continue
        }
        if let .ModuleStatement(_, .Erased(erased_names, .Function)) = stmt.kind {
          continue when erased_names.len() != 1
          guard let signature = ambient_function_signature(library, erased_names[0], stmt.span) else {
            return unsupported(library.source.id, stmt.span, "Unsupported exported function: missing signature")
          }
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          if let reason = signature_problem(signature, scope, 0) {
            return unsupported(library.source.id, stmt.span, f"Unsupported exported function: {reason}")
          }
          names[stmt.name] = .DefaultFunction(DefaultSignature(type_parameters: signature.type_parameters, parameters: signature_parameters(signature.parameters), result: signature.result))
          continue
        }
        if let .Declare(signature) = stmt.kind {
          continue unless signature.exported
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          if let reason = signature_problem(signature, scope, 0) {
            return unsupported(library.source.id, stmt.span, f"Unsupported exported function: {reason}")
          }
          let overloaded = DefaultSignature(type_parameters: signature.type_parameters, parameters: signature_parameters(signature.parameters), result: signature.result)
          var list: List[DefaultSignature] = []
          if let Ok(found) = overloads.get(stmt.name) {
            list = found
          } else if let Ok(existing) = names.get(stmt.name) {
            if let .DefaultFunction(first) = existing { list = [first] }
            if let .AmbientCallable(found) = existing { list = found }
          }
          list += [overloaded]
          overloads[stmt.name] = list
          names[stmt.name] = if list.len() == 1 { .DefaultFunction(overloaded) } else { .AmbientCallable(list) }
          continue
        }
        if let .AmbientInitializer(exported, literal) = stmt.kind {
          continue unless exported
          names[stmt.name] = ambient_binding_of(.LiteralTypeNode(literal))
          continue
        }
        if let .AmbientLiteral(_, exported, literal) = stmt.kind {
          continue unless exported
          names[stmt.name] = ambient_binding_of(.LiteralTypeNode(literal))
          continue
        }
        if let .Ambient(variable) = stmt.kind {
          continue unless variable.exported
          var binding: ExportBinding = .AmbientValue
          if variable.targets.len() == 1 {
            let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
            let target = typeref_type(variable.targets[0])
            if let reason = ambient_value_problem(target, scope, 0) {
              return unsupported(library.source.id, stmt.span, f"Unsupported exported variable: {reason}")
            }
            binding = ambient_binding_of(target)
          }
          names[stmt.name] = binding
          continue
        }
        if let .AmbientVariable(_, exported, target) = stmt.kind {
          continue unless exported
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          if let reason = ambient_value_problem(target, scope, 0) {
            return unsupported(library.source.id, stmt.span, f"Unsupported exported variable: {reason}")
          }
          names[stmt.name] = ambient_binding_of(target)
          continue
        }
        if let .ClassDeclared(declaration) = stmt.kind {
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          let values = [@module_values, stmt.name]
          if let reason = class_export_problem(declaration, scope, values, 0) {
            return unsupported(library.source.id, stmt.span, f"Unsupported exported class: {reason}")
          }
          if declaration.default_export { names["default"] = .AmbientValue }
          if stmt.name != "" { names[stmt.name] = .AmbientValue }
          continue
        }
        if let .ExportFunction(signature, body) = stmt.kind {
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          if let reason = signature_problem(signature, scope, 0) {
            return unsupported(library.source.id, stmt.span, f"Unsupported exported function: {reason}")
          }
          let values = [parameter.name for parameter in signature.parameters] + module_values
          if let reason = function_body_problem(body, values, scope, 0) {
            return unsupported(library.source.id, stmt.span, f"Unsupported exported function: {reason}")
          }
          names[stmt.name] = .DefaultFunction(DefaultSignature(type_parameters: signature.type_parameters, parameters: signature_parameters(signature.parameters), result: signature.result))
          continue
        }
        if let .ExportProcedure(statements) = stmt.kind {
          if let reason = procedure_problem(statements, module_values, global_env, 0) {
            return unsupported(library.source.id, stmt.span, f"Unsupported exported function: {reason}")
          }
          names[stmt.name] = .DefaultFunction(DefaultSignature(type_parameters: [], parameters: [], result: null))
          continue
        }
        if let .ModuleStatement(_, .LocalFunction(function)) = stmt.kind {
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          if let reason = function_value_problem(function, module_values, scope, 0) {
            return unsupported(library.source.id, stmt.span, f"Unsupported exported function: {reason}")
          }
          names[stmt.name] = .DefaultFunction(DefaultSignature(type_parameters: function.type_parameters, parameters: binding_parameters(function.parameters), result: function.result))
          continue
        }
        if let .ModuleStatement(_, .Evaluate(expression)) = stmt.kind {
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          if let reason = value_problem(expression, module_values, scope, 0) {
            return unsupported(library.source.id, stmt.span, f"Unsupported module statement: {reason}")
          }
          continue
        }
        if let .Invoke(_) = stmt.kind {
          guard value_known(stmt.name, module_values, global_env) else {
            return unsupported(library.source.id, stmt.span, f"Unsupported module statement: unknown value '{stmt.name}'")
          }
          continue
        }
        if let .AmbientInterface(declaration) = stmt.kind {
          let template = ambient_template(declaration)
          let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], values: module_values, env: global_env)
          if let reason = template_problem(template, scope, 0) {
            return unsupported(library.source.id, stmt.span, f"Unsupported exported interface: {reason}")
          }
          names[stmt.name] = .TypeOnly
          modeled[stmt.name] = true
          interfaces[stmt.name] = 0
          templates[stmt.name] = template
          continue
        }
        if stmt.kind is .GenericInterface(_) or stmt.kind is .AmbientInterface(_) {
          return unsupported(library.source.id, stmt.span, "Unsupported exported generic type")
        }
        guard let primitive = primitive_export(library.source.id, stmt) else {
          return unsupported(library.source.id, stmt.span, "Unsupported exported declaration")
        }
        yield primitive.error when primitive.error != null
        names[stmt.name] = .PrimitiveValue(primitive.target)
      }
    }

    exports[key] = names
    type_models[key] = LibraryTypes(interfaces: templates, aliases:)
    if ! errors.is_empty() { by_file[library.source.name] = errors }
  }

  for decl in ambient_modules {
    let record = decl.record
    var names = exports.get(record.name) ?? {}
    let previous_models = type_models.get(record.name) ?? LibraryTypes(interfaces: {}, aliases: {})
    var modeled: Map[Bool] = {}
    var interfaces: Map[Int] = {}
    var templates = previous_models.interfaces
    var aliases = previous_models.aliases
    for {key: name, value: _} in names { modeled[name] = true }
    for {key: name, value: template} in templates { interfaces[name] = template.parameters.len() }
    for item in record.exports {
      if let .AmbientTemplate(template) = item.kind {
        return unsupported(decl.file, item.span, "Duplicate export") when item.name in names
        let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], env: global_env)
        if let reason = template_problem(template, scope, 0) {
          return unsupported(decl.file, item.span, f"Unsupported ambient module: {reason}")
        }
        names[item.name] = .TypeOnly
        modeled[item.name] = true
        interfaces[item.name] = template.parameters.len()
        templates[item.name] = template
      } else if let .AmbientAlias(alias) = item.kind {
        return unsupported(decl.file, item.span, "Duplicate export") when item.name in names
        if let reason = alias_problem(alias, modeled, interfaces, aliases, global_env) {
          return unsupported(decl.file, item.span, f"Unsupported ambient module: {reason}")
        }
        names[item.name] = .TypeOnly
        modeled[item.name] = true
        aliases[item.name] = alias
      }
    }
    for item in record.exports {
      continue when item.kind is .AmbientTemplate(_) or item.kind is .AmbientAlias(_)
      return unsupported(decl.file, item.span, "Duplicate export") when item.name in names
      let scope = ModelScope(names: modeled, interfaces:, aliases:, parameters: [], env: global_env)
      if let .AmbientCall(signature) = item.kind {
        if let reason = signature_problem(signature, scope, 0) {
          return unsupported(decl.file, item.span, f"Unsupported ambient module: {reason}")
        }
        names[item.name] = .AmbientCallable([DefaultSignature(type_parameters: signature.type_parameters, parameters: signature_parameters(signature.parameters), result: signature.result)])
        continue
      }
      if let .AmbientBinding(_, target) = item.kind {
        if let reason = ambient_value_problem(target, scope, 0) {
          return unsupported(decl.file, item.span, f"Unsupported ambient module: {reason}")
        }
        names[item.name] = ambient_binding_of(target)
        continue
      }
      if let .AmbientShape(shape) = item.kind {
        if let reason = ambient_shape_problem(shape, scope, 0) {
          return unsupported(decl.file, item.span, f"Unsupported ambient module: {reason}")
        }
        names[item.name] = .AmbientClass(shape)
        continue
      }
      return unsupported(decl.file, item.span, "Unsupported ambient module export")
    }
    exports[record.name] = names
    type_models[record.name] = LibraryTypes(interfaces: templates, aliases:)
  }

  var reexport_state = ReexportState(exports:, models: type_models, done: [], path: [], diagnostics: {})
  for {key: name, value: _} in libraries {
    match resolve_reexports(name, libraries, reexports, reexport_state) {
      Ok(next) => { reexport_state = next }
      Err(failure) => { return Checked(failure.diagnostics, edits.empty_snapshot(), 0) }
    }
  }
  exports = reexport_state.exports
  type_models = reexport_state.models
  for {key: module_name, value: items} in reexport_state.diagnostics {
    var existing: List[model.Diagnostic] = []
    if let Ok(found) = by_file.get(module_name) { existing = found }
    by_file[module_name] = existing + items
  }

  # A linked module's imports must name exports of their target modules; a missing name reports TS2305 (or TS1192 for a default import) at the import name.
  for {key: module_name, value: module} in libraries {
    let library = module.parsed
    for stmt in library.statements {
      continue unless stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind is .TypeOnly(.NamedImport)
      guard let target = module.links.get(stmt.specifier) else { continue }
      guard let members = exports.get(target) else { continue }
      var exported = stmt.name
      if stmt.kind == .DefaultImport { exported = "default" } else if stmt.value != "" { exported = stmt.value }
      continue when exported in members
      var at = stmt.name_span ?? stmt.span
      if let .Import(site) = stmt.kind {
        at = site.member
      } else if stmt.kind != .DefaultImport and stmt.value != "" {
        for token in binder.identifiers(library.source.text, stmt.span.start, stmt.span.end) {
          if library.source.text.byte_slice(token.start, token.end - token.start) == exported { at = token; break }
        }
      }
      let diagnostic = if stmt.kind == .DefaultImport {
        problem(library.source.id, at, "TS1192", f"Module '\"{stmt.specifier}\"' has no default export.")
      } else {
        problem(library.source.id, at, "TS2305", f"Module '\"{stmt.specifier}\"' has no exported member '{exported}'.")
      }
      var existing: List[model.Diagnostic] = []
      if let Ok(found) = by_file.get(module_name) { existing = found }
      by_file[module_name] = existing + [diagnostic]
    }
  }

  var diagnostics: List[model.Diagnostic] = []
  var unresolved = []
  var imports = []
  var default_functions: Map[Str] = {}
  var function_exports: Map[Str] = {}
  var ambient_imports = []
  var ambient_values = []
  var ambient_typed: Map[model.SignatureType] = {}
  var ambient_objects: Map[AmbientCallableSet] = {}
  var ambient_classes: Map[model.ClassDeclaration] = {}
  var library_overloads: Map[List[DefaultSignature]] = {}
  var library_functions: Map[Str] = {}
  var library_export_names: Map[Str] = {}
  var interface_values: Map[InterfaceInstance] = {}
  var handlers: Map[EntryFunction] = {}
  var returned_handlers: Map[EntryFunction] = {}
  var entry_locals: Map[LocalBinding] = {}
  var locals: Map[Int] = {}
  let prior = previous?.arena
  var retained = edits.empty_snapshot()
  let current = if prior != null and prior.entry.source == entry.source {
    if previous != null { retained = previous }
    prior
  } else {
    let changed = if prior != null { edits.changed_interfaces(entry, prior) } else { null }
    match build_arena(entry, prior, changed) {
      Err(failure) => { return failure }
      Ok(built) => {
        if previous != null { retained = edits.reusable(previous, built, changed) }
        built
      }
    }
  }
  var nodes = current.nodes
  var labels = current.labels
  var ids = current.ids
  var annotations = current.annotations
  if !global_env.types.is_empty() {
    var known: Set[Str] = set.empty()
    for known_name in global_env.types.keys() { known = known.add(known_name) }
    var patched: List[edits.Annotation] = []
    for annotation in annotations {
      var target = annotation.target
      if target < 0 {
        let stmt = entry.statements[annotation.statement]
        var refs: List[model.TypeRef] = []
        if let .Ambient(variable) = stmt.kind { refs = variable.targets }
        if let .Constant(call) = stmt.kind { refs = call.targets }
        if !refs.is_empty() {
          let resolved = target_parts(refs, ids, nodes, labels, known)
          nodes = resolved.nodes
          labels = resolved.labels
          ids = resolved.ids
          if resolved.parts.len() == 1 { target = resolved.parts[0] }
          if resolved.parts.len() > 1 {
            target = nodes.len()
            nodes += [.Union(resolved.parts)]
            labels += [[labels[part] for part in resolved.parts].join(" | ")]
          }
        }
      }
      patched += [edits.Annotation(statement: annotation.statement, target:)]
    }
    annotations = patched
  }
  let scope = bind(entry, annotations)
  let bound = binder.bind(entry)
  let text = entry.source.text
  var entry_interfaces: Map[Int] = {}
  var entry_templates: Map[model.InterfaceTemplate] = {}
  var entry_aliases: Map[model.AliasDeclaration] = {}
  var entry_names: Map[Bool] = {}
  var entry_shapes: Shapes = {}
  # Root declaration files (tsconfig files roots) contribute their ambient classes and type templates to the entry's own model; an interface augmenting a library interface keeps the library members.
  for declaration_root in declaration_roots {
    for stmt in declaration_root.statements {
      continue when stmt.name == ""
      if let .AmbientClass(shape) = stmt.kind {
        ambient_classes[stmt.name] = shape
      } else if let .AmbientInterface(declaration) = stmt.kind {
        let merged = merged_root_template(declarations, stmt.name, ambient_template(declaration))
        entry_interfaces[stmt.name] = merged.parameters.len()
        entry_templates[stmt.name] = merged
        entry_names[stmt.name] = true
      } else if let .TemplateInterface(template) = stmt.kind {
        let merged = merged_root_template(declarations, stmt.name, template)
        entry_interfaces[stmt.name] = merged.parameters.len()
        entry_templates[stmt.name] = merged
        entry_names[stmt.name] = true
      } else if let .TypeAlias(alias) = stmt.kind {
        entry_aliases[stmt.name] = alias
        entry_names[stmt.name] = true
      } else if let .Interface(shape) = stmt.kind {
        let addition = model.InterfaceTemplate(exported: shape.exported, parameters: [], bases: [], members: [.RequiredProperty(property) for property in shape.properties])
        let merged = merged_root_template(declarations, stmt.name, addition)
        entry_interfaces[stmt.name] = merged.parameters.len()
        entry_templates[stmt.name] = merged
        entry_names[stmt.name] = true
      } else if let .Declare(signature) = stmt.kind {
        # A root declaration function joins the entry's overload set so calls to globals such as registerProcessor check their arguments.
        let item = DefaultSignature(type_parameters: signature.type_parameters, parameters: signature_parameters(signature.parameters), result: signature.result)
        var existing: List[DefaultSignature] = []
        if let Ok(found) = library_overloads.get(stmt.name) { existing = found }
        library_overloads[stmt.name] = [@existing, item]
      } else if let .AmbientTyped(_, _, target) = stmt.kind {
        ambient_typed[stmt.name] = target
      } else if let .AmbientVariable(_, _, target) = stmt.kind {
        ambient_typed[stmt.name] = target
      } else if let .Ambient(variable) = stmt.kind {
        if !variable.targets.is_empty() {
          var declared = typeref_type(variable.targets[0])
          if variable.targets.len() > 1 { declared = .UnionType([typeref_type(ref) for ref in variable.targets]) }
          ambient_typed[stmt.name] = declared
        }
      }
    }
  }
  # Library base interfaces of merged root declaration interfaces resolve inherited members through the entry's own templates.
  for {key: _, value: template} in entry_templates {
    var pending: List[model.SignatureType] = template.bases
    while !pending.is_empty() {
      let base = pending[0]
      pending = pending[1..]
      if let .NamedType(path, _) = base {
        if path.len() == 1 and path[0] not in entry_templates {
          if let found = environment_cache.interface_named(declarations, path[0]) {
            let plain = plain_template(found)
            entry_templates[path[0]] = plain
            pending = [@pending, @plain.bases]
          }
        }
      }
    }
  }
  for stmt in entry.statements {
    if let .Interface(shape) = stmt.kind {
      entry_interfaces[stmt.name] = 0
      entry_names[stmt.name] = true
      entry_shapes[stmt.name] = shape
      entry_templates[stmt.name] = model.InterfaceTemplate(exported: shape.exported, parameters: [], bases: [], members: [.RequiredProperty(property) for property in shape.properties])
    } else if let .TemplateInterface(template) = stmt.kind {
      entry_interfaces[stmt.name] = template.parameters.len()
      entry_templates[stmt.name] = template
      entry_names[stmt.name] = true
    } else if let .AmbientInterface(declaration) = stmt.kind {
      entry_interfaces[stmt.name] = 0
      entry_templates[stmt.name] = ambient_template(declaration)
      entry_names[stmt.name] = true
    } else if let .Generic(shape) = stmt.kind {
      entry_interfaces[stmt.name] = 1
      entry_names[stmt.name] = true
      # A one-parameter interface parses as Generic; give it a template so its members expand like any other entry interface.
      let parameter = model.TypeParameter(name: stmt.annotation, constraint: null, fallback: null, modifiers: [])
      entry_templates[stmt.name] = model.InterfaceTemplate(exported: shape.exported, parameters: [parameter], bases: [], members: [.RequiredProperty(property) for property in shape.properties])
    } else if let .ClassDeclared(_) = stmt.kind {
      entry_names[stmt.name] = true
    } else if let .TypeAlias(alias) = stmt.kind {
      entry_names[stmt.name] = true
      entry_aliases[stmt.name] = alias
    }
  }
  var value_candidates = bound.values
  var type_candidates = bound.types
  for name in global_env.values.keys() { value_candidates += [name] }
  for name in global_env.types.keys() { type_candidates += [name] }
  value_candidates += ["undefined"]
  var known_types: Set[Str] = set.empty()
  for name in type_candidates { known_types = known_types.add(name) }
  for name in ["number", "string", "boolean", "any", "unknown", "never", "void", "undefined", "null", "object", "symbol", "bigint"] {
    known_types = known_types.add(name)
    type_candidates += [name]
  }
  for ambient in ambients {
    for stmt in ambient.statements {
      continue when stmt.name == ""
      if stmt.kind is .Interface(_) or stmt.kind is .Generic(_) or stmt.kind is .AmbientInterface(_) or stmt.kind is .TypeAlias(_) {
        known_types = known_types.add(stmt.name)
        type_candidates += [stmt.name]
      } else if let .AmbientClass(shape) = stmt.kind {
        known_types = known_types.add(stmt.name)
        type_candidates += [stmt.name]
        value_candidates += [stmt.name]
        ambient_classes[stmt.name] = shape
      } else if stmt.kind is .ClassDeclared(_) {
        known_types = known_types.add(stmt.name)
        type_candidates += [stmt.name]
        value_candidates += [stmt.name]
      } else if stmt.kind is .Declare(_) or stmt.kind is .AmbientVariable(_, _, _) or stmt.kind is .Ambient(_) or stmt.kind is .AmbientTyped(_, _, _) or stmt.kind is .AmbientLiteral(_, _, _) or stmt.kind is .AmbientInitializer(_, _) {
        value_candidates += [stmt.name]
      }
    }
  }
  for stmt in entry.statements {
    if stmt.kind is .Import(_) or stmt.kind == .DefaultImport {
      var exported = stmt.name
      if stmt.kind == .DefaultImport { exported = "default" }
      if stmt.kind is .Import(_) and stmt.value != "" { exported = stmt.value }
      let resolved_module = module_key(exports, entry_links, stmt.specifier)
      let members = exports.get(resolved_module) ?? {}
      if let Ok(binding) = members.get(exported) {
        if binding == .TypeOnly {
          type_candidates += [stmt.name]
          known_types = known_types.add(stmt.name)
          let found = imported_type(resolved_module, exported, type_models)
          if let template = found.template {
            entry_interfaces[stmt.name] = template.parameters.len()
            entry_templates[stmt.name] = template
            entry_names[stmt.name] = true
          } else if let alias = found.alias {
            entry_aliases[stmt.name] = alias
            entry_names[stmt.name] = true
          }
          # The imported module's own type models join the entry's expansion tables so nested named types in an imported alias resolve, without making them nameable in annotations.
          if let Ok(models) = type_models.get(resolved_module) {
            for {key: k, value: v} in models.interfaces { if k not in entry_templates { entry_templates[k] = v } }
            for {key: k, value: v} in models.aliases { if k not in entry_aliases { entry_aliases[k] = v } }
          }
        } else {
          value_candidates += [stmt.name]
        }
      } else if stmt.name != "" {
        # A missing import binding still binds the local name as any, as tsc does after TS2305.
        entry_aliases[stmt.name] = model.AliasDeclaration(exported: false, type_parameters: [], target: .NamedType(["any"], []))
        entry_names[stmt.name] = true
        known_types = known_types.add(stmt.name)
      }
    }
    if let .TypeOnly(.NamedImport) = stmt.kind {
      continue when stmt.name == "" and stmt.value == ""
      type_candidates += [stmt.name]
      known_types = known_types.add(stmt.name)
      entry_names[stmt.name] = true
      let resolved_module = linked_target(entry_links, stmt.specifier)
      var original = stmt.name
      if stmt.value != "" { original = stmt.value }
      let found = imported_type(resolved_module, original, type_models)
      if let template = found.template {
        entry_interfaces[stmt.name] = template.parameters.len()
        entry_templates[stmt.name] = template
        entry_names[stmt.name] = true
      } else if let alias = found.alias {
        entry_aliases[stmt.name] = alias
        entry_names[stmt.name] = true
      } else if resolved_module in type_models {
        let members = exports.get(resolved_module) ?? {}
        if original in members {
          return unsupported(file, stmt.span, f"Imported value '{original}' has no type meaning")
        }
        entry_aliases[stmt.name] = model.AliasDeclaration(exported: false, type_parameters: [], target: .NamedType(["any"], []))
        entry_names[stmt.name] = true
      }
      if let Ok(models) = type_models.get(resolved_module) {
        for {key: k, value: v} in models.interfaces { if k not in entry_templates { entry_templates[k] = v } }
        for {key: k, value: v} in models.aliases { if k not in entry_aliases { entry_aliases[k] = v } }
      }
    }
  }
  let entry_scope = ModelScope(names: entry_names, interfaces: entry_interfaces, aliases: entry_aliases, parameters: [], env: global_env)
  let entry_types = LibraryTypes(interfaces: entry_templates, aliases: entry_aliases)
  # Top-level function declarations are hoisted: register each annotated signature before walking bodies so calls may precede the declaration.
  for stmt in entry.statements {
    if let .ModuleStatement(_, .LocalFunction(function)) = stmt.kind {
      let generic_scope = with_type_parameters(entry_scope, function.type_parameters)
      var valid = true
      for parameter in function.parameters {
        if let annotation = parameter.annotation {
          if annotation_problem(annotation, generic_scope, 0) != null { valid = false }
        }
      }
      if let annotation = function.result {
        if annotation_problem(annotation, generic_scope, 0) != null { valid = false }
      }
      continue when !valid
      var declared_result: model.SignatureType = .NamedType(["any"], [])
      if let annotation = function.result {
        declared_result = annotation
      } else if function.asynchronous {
        declared_result = .NamedType(["Promise"], [.NamedType(["any"], [])])
      }
      handlers[stmt.name] = EntryFunction(parameters: binding_parameters(function.parameters), result: declared_result, type_parameters: function.type_parameters)
    }
  }
  # Top-level variables are visible to functions declared before them: bind each declaration's annotated or inferred type before walking bodies.
  for stmt in entry.statements {
    if let .ModuleStatement(_, .Declaration(kind, declarators)) = stmt.kind {
      var pre_locals = entry_locals
      var pre = EntryEnv(
        file:, entry:, text:, objects: ambient_objects, overloads: library_overloads, functions: library_functions,
        export_names: library_export_names, exports:, types: type_models, entry_types:, scope: entry_scope, ids:, shapes: entry_shapes,
        handlers:, locals: pre_locals, ambient_values:, ambient_typed:, classes: ambient_classes, env: global_env, declarations:, no_implicit_any:,
      )
      for declarator in declarators {
        if let .NamePattern(name_raw) = declarator.target {
          let name = model.plain_name(name_raw)
          if let annotation = declarator.annotation {
            pre_locals[name] = LocalBinding(expand_annotation(pre, annotation))
            pre = with_locals(pre, pre_locals)
          } else if let initializer = declarator.initializer {
            let outcome = entry_expression(pre, initializer, stmt.span, 0)
            if let known = outcome.type {
              var stored = known
              if kind != .Const { stored = widened_type(known) }
              if initializer is .ObjectLiteral(_, _) or initializer is .ArrayLiteral(_, _) { stored = widen_stored(stored) }
              pre_locals[name] = LocalBinding(type: stored, instance: outcome.instance)
              pre = with_locals(pre, pre_locals)
            }
          }
        }
      }
      entry_locals = pre_locals
    } else if let .Constant(call) = stmt.kind {
      if stmt.name not in entry_locals {
        var constant_type: model.SignatureType = .NamedType(["any"], [])
        if call.argument == .QuotedArgument {
          constant_type = .LiteralTypeNode(.StringLiteral(stmt.value))
        } else if call.argument == .NumericArgument {
          constant_type = .LiteralTypeNode(.NumberLiteral(stmt.value))
        } else if call.argument == .EmptyObject {
          constant_type = .ObjectType([])
        }
        entry_locals[stmt.name] = LocalBinding(constant_type)
      }
    }
  }
  var decisions: Map[edits.Decision] = {}
  var hits = 0
  for annotation in annotations {
    let i = annotation.statement
    var target = annotation.target
    let stmt = entry.statements[i]
    let {name, span, ..} = stmt
    let covered = extra_covers(extra, file, span)
    if let .Constant(call) = stmt.kind {
      if call.targets.is_empty() and call.argument == .NumericArgument { target = 0 }
    }
    if let .Ambient(variable) = stmt.kind {
      if variable.exported or variable.binding != .Const {
        return unsupported(file, span, "Unsupported ambient variable binding")
      }
    }
    if target < 0 and (stmt.kind is .Ambient(_) or stmt.kind is .Constant(_)) {
      return unsupported(file, span, "Unknown type")
    }
    if stmt.kind is .Import(_) or stmt.kind == .DefaultImport {
      var exported = name
      var member_at = span
      var local_at = span
      if let .Import(site) = stmt.kind {
        if stmt.value != "" { exported = stmt.value }
        member_at = site.member
        local_at = site.local
      } else {
        exported = "default"
        local_at = stmt.name_span ?? span
        member_at = local_at
      }
      let members = module_members(exports, entry_links, stmt.specifier)
      if exported not in members {
        unresolved += [name]
        if stmt.kind == .DefaultImport {
          diagnostics += [problem(file, local_at, "TS1192", f"Module '\"{stmt.specifier}\"' has no default export.")]
        } else {
          diagnostics += [
            problem(file, member_at, "TS2305", f"Module '\"{stmt.specifier}\"' has no exported member '{exported}'."),
          ]
        }
        continue
      }
      let type_only = members[exported] == .TypeOnly
      let local_flag = bound.local_flags.get(f"{local_at.start}") ?? 0
      let conflict = if type_only { local_flag.bit_and(788968) != 0 } else { local_flag.bit_and(111551) != 0 }
      if conflict {
        let specifier = model.Span(start: member_at.start, end: local_at.end)
        diagnostics += [problem(file, specifier, "TS2440", f"Import declaration conflicts with local declaration of '{name}'.")]
      } else if type_only {
        continue
      } else if name in imports or name in locals {
        return unsupported(file, span, "Duplicate binding") unless scope.aliases[name] > 1
        continue
      } else if let .PrimitiveValue(index) = members[exported] {
        locals[name] = index
        # An imported literal constant is a value the entry expressions may name: its primitive type is the kind the module recorded.
        var primitive: model.SignatureType = .NamedType(["any"], [])
        if index == 0 { primitive = .NamedType(["number"], []) }
        if index == 1 { primitive = .NamedType(["string"], []) }
        if index == 2 { primitive = .NamedType(["boolean"], []) }
        if index == 4 { primitive = .NamedType(["null"], []) }
        entry_locals[name] = LocalBinding(primitive)
      } else if let .DefaultFunction(_) = members[exported] {
        default_functions[name] = stmt.specifier
        function_exports[name] = exported
        library_functions[name] = linked_target(entry_links, stmt.specifier)
        library_export_names[name] = exported
      } else if let .AmbientCallable(signatures) = members[exported] {
        ambient_imports += [name]
        if let Err(_) = entry_links.get(stmt.specifier) {
          ambient_objects[name] = AmbientCallableSet(calls: signatures, members: {})
        } else {
          library_overloads[name] = signatures
          library_functions[name] = linked_target(entry_links, stmt.specifier)
          library_export_names[name] = exported
        }
      } else if let .AmbientObject(shape) = members[exported] {
        ambient_imports += [name]
        if let Err(_) = entry_links.get(stmt.specifier) {
          ambient_objects[name] = shape
        } else {
          library_overloads[name] = shape.calls
          library_functions[name] = linked_target(entry_links, stmt.specifier)
          library_export_names[name] = exported
        }
      } else if let .AmbientClass(shape) = members[exported] {
        ambient_imports += [name]
        ambient_objects[name] = AmbientCallableSet(calls: [], members: {})
        ambient_classes[name] = shape
      } else if let .AmbientTyped(declared_typed) = members[exported] {
        ambient_imports += [name]
        ambient_typed[name] = declared_typed
      } else if members[exported] == .AmbientValue {
        ambient_imports += [name]
        ambient_values += [name]
      } else {
        imports += [name]
      }
    } else if let .TypeOnly(.NamedImport) = stmt.kind {
      continue when stmt.name == "" and stmt.value == ""
      let members = module_members(exports, entry_links, stmt.specifier)
      var exported = name
      if stmt.value != "" { exported = stmt.value }
      if exported not in members {
        unresolved += [name]
        var at = stmt.name_span ?? span
        if stmt.value != "" {
          for token in binder.identifiers(text, span.start, span.end) {
            if text.byte_slice(token.start, token.end - token.start) == exported { at = token; break }
          }
        }
        diagnostics += [problem(file, at, "TS2305", f"Module '\"{stmt.specifier}\"' has no exported member '{exported}'.")]
      }
      continue
    } else if let .Declare(signature) = stmt.kind {
      if ! identity_signature(signature) or name in imports or name in locals {
        return unsupported(file, span, "Unsupported function declaration")
      }
      imports += [name]
    } else if let .Ambient(variable) = stmt.kind {
      if name in locals or name in imports { return unsupported(file, span, "Duplicate binding") }
      locals[name] = target
      if !variable.targets.is_empty() {
        var declared = typeref_type(variable.targets[0])
        if variable.targets.len() > 1 { declared = .UnionType([typeref_type(ref) for ref in variable.targets]) }
        let ambient_view = EntryEnv(
          file:, entry:, text:, objects: ambient_objects, overloads: library_overloads, functions: library_functions,
          export_names: library_export_names, exports:, types: type_models, entry_types:, scope: entry_scope, ids:, shapes: entry_shapes,
          handlers:, locals: entry_locals, ambient_values:, ambient_typed:, classes: ambient_classes, env: global_env, declarations:, no_implicit_any:,
        )
        entry_locals[name] = LocalBinding(expand_annotation(ambient_view, declared))
      }
    } else if let .Constant(call) = stmt.kind {
      if let Ok(_) = default_functions.get(stmt.specifier) {
        return unsupported(file, span, "Unsupported call to imported function")
      }
      if stmt.specifier in ambient_imports {
        return unsupported(file, span, "Unsupported call to imported function")
      }
      if stmt.specifier == "" or stmt.specifier in imports {
        var argument = 0
        var access_errors: List[model.Diagnostic] = []
        if let .Access(binding, members) = call.argument {
          continue when binding in unresolved
          guard let root = locals.get(binding) else {
            return unsupported(file, span, "Unknown value")
          }
          argument = root
          var receiver = binding
          access_errors = collect {
            for member in members {
              if let .Union(parts) = nodes[argument] {
                if parts.len() == 2 and nodes[parts[1]] == .Undefined {
                  if receiver.byte_len() < 100 {
                    yield problem(file, member.receiver, "TS18048", f"'{receiver}' is possibly 'undefined'.")
                  } else {
                    yield problem(file, member.receiver, "TS2532", "Object is possibly 'undefined'.")
                  }
                  argument = parts[0]
                }
              }
              if let .Object(properties) = nodes[argument] {
                guard let index = properties.get(member.name) else {
                  return unsupported(file, span, "Unknown property")
                }
                argument = relations.read_type(nodes, index)
                receiver += "." + member.name
              } else {
                return unsupported(file, span, "Expected object")
              }
            }
          }
        } else if call.argument == .QuotedArgument {
          argument = 1
          if literal_target(nodes, target, 1, 0) {
            if let found = find_literal(nodes, 1, literal_label(stmt.value)) { argument = found }
          }
        } else if call.argument == .NumericArgument {
          if literal_target(nodes, target, 0, 0) {
            if let found = find_literal(nodes, 0, stmt.value) { argument = found }
          }
        } else if call.argument == .EmptyObject {
          argument = ids["{}"]
        }

        var inferred = argument
        if stmt.specifier != "" {
          guard let result = relations.infer(relations.Signature([0], 0), [argument]) else {
            return unsupported(file, span, "Cannot infer type")
          }
          inferred = result
        }

        var accepted = false
        if previous == null {
          accepted = relations.assignable(nodes, inferred, target)
        } else {
          let key = f"{inferred}:{target}"
          if let Ok(decision) = retained.decisions.get(key) {
            accepted = decision.accepted
            hits += 1
          } else {
            accepted = relations.assignable(nodes, inferred, target)
          }
          decisions[key] = edits.Decision(source: inferred, target:, accepted:)
        }
        if ! accepted {
          guard let explanation = detail(current, inferred, target) else {
            return unsupported(file, span, "Unsupported structural diagnostic")
          }
          diagnostics += [problem(file, call.site, explanation.code, explanation.message)]
        }
        diagnostics += access_errors
      } else if stmt.specifier in locals {
        return unsupported(file, span, "Expected a callable binding")
      } else if stmt.specifier not in unresolved {
        diagnostics += [problem(file, span, "TS2304", f"Cannot find name '{stmt.specifier}'.")]
      }

      if name not in locals { locals[name] = target }
      if name not in entry_locals {
        var constant_type: model.SignatureType = .NamedType(["any"], [])
        if call.argument == .QuotedArgument {
          constant_type = .LiteralTypeNode(.StringLiteral(stmt.value))
        } else if call.argument == .NumericArgument {
          constant_type = .LiteralTypeNode(.NumberLiteral(stmt.value))
        } else if call.argument == .EmptyObject {
          constant_type = .ObjectType([])
        } else if let .Access(root, members) = call.argument {
          if members.is_empty() {
            if let Ok(found) = entry_locals.get(root) { constant_type = found.type }
          }
        }
        entry_locals[name] = LocalBinding(constant_type)
      }
    } else if let primitive = primitive_export(file, stmt) {
      if primitive.error != null { diagnostics += [primitive.error] }
      if name not in locals { locals[name] = primitive.target }
    } else if stmt.kind == .Print {
      if print_type == "" {
        let at = name_token(text, span, "", "print", false) ?? span
        diagnostics += [problem(file, at, "TS2304", "Cannot find name 'print'.")]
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
      } else if let Ok(binding) = entry_locals.get(name) {
        let view = EntryEnv(
          file:, entry:, text:, objects: ambient_objects, overloads: library_overloads, functions: library_functions,
          export_names: library_export_names, exports:, types: type_models, entry_types:, scope: entry_scope, ids:, shapes: entry_shapes,
          handlers:, locals: entry_locals, ambient_values:, ambient_typed:, classes: ambient_classes, env: global_env, declarations:, no_implicit_any:,
        )
        guard let accepted = declared_compare(view, binding.wide ?? binding.type, .NamedType([print_type], [])) else {
          return unsupported(file, span, "Unsupported print argument")
        }
        if ! accepted {
          diagnostics += [
            problem(file, span, "TS2345", f"Argument of type '{type_display(binding.wide ?? binding.type, false, 0)}' is not assignable to parameter of type '{print_type}'."),
          ]
        }
      } else if name in ambient_imports {
        return unsupported(file, span, "Unsupported print of imported value")
      } else {
        let at = name_token(text, span, "print", name, true) ?? span
        diagnostics += [missing_name(file, at, name, value_candidates)]
      }
    } else if let .Invoke(argument) = stmt.kind {
      # An entry audit diagnostic on the statement decides it, as an unresolved callee does.
      continue when extra_covers(extra, file, span)
      # A bare top-level `name(...);` statement parses as Invoke; check it like the call it is.
      let view = EntryEnv(
        file:, entry:, text:, objects: ambient_objects, overloads: library_overloads, functions: library_functions,
        export_names: library_export_names, exports:, types: type_models, entry_types:, scope: entry_scope, ids:, shapes: entry_shapes,
        handlers:, locals: entry_locals, ambient_values:, ambient_typed:, classes: ambient_classes, env: global_env, declarations:, no_implicit_any:,
      )
      var call_arguments: List[model.ValueExpression] = []
      if let given = argument { call_arguments = [.Scalar(.NumberLiteral(f"{given}"))] }
      let outcome = entry_named_call(view, stmt.name, call_arguments, span, 0)
      # An unsupported top-level statement keeps the statement span the entry walker always reported.
      return unsupported(file, span, outcome.reason) when outcome.reason != ""
      diagnostics += outcome.diagnostics
    } else if let .TypeAlias(alias) = stmt.kind {
      continue when simple_type_alias(alias) or alias_slot(alias.target, ids, nodes, labels, stmt.name, 0).node >= 0
      continue when entry_alias_problem(alias.target, entry_scope, 0) == null
      return unsupported(file, span, "Unsupported statement in entry module")
    } else if let .LocalExport = stmt.kind {
      let local_name = if stmt.value != "" { stmt.value } else { stmt.name }
      continue when bound.symbols.get(local_name) is Ok(_)
      guard let at = name_token(text, span, "", local_name, false) else {
        return unsupported(file, span, "Unsupported statement in entry module")
      }
      diagnostics += [missing_name(file, at, local_name, value_candidates + type_candidates)]
    } else if stmt.kind == .Reexport or stmt.kind is .TypeOnly(.NamedExport) {
      let original = if stmt.value != "" { stmt.value } else { stmt.name }
      let members = module_members(exports, entry_links, stmt.specifier)
      if original not in members {
        var at = span
        for token in binder.identifiers(text, span.start, span.end) {
          if text.byte_slice(token.start, token.end - token.start) == original { at = token; break }
        }
        diagnostics += [problem(file, at, "TS2305", f"Module '\"{stmt.specifier}\"' has no exported member '{original}'.")]
      }
      continue
    } else if let .ExportDefault(expression) = stmt.kind {
      let view = EntryEnv(
        file:, entry:, text:, objects: ambient_objects, overloads: library_overloads, functions: library_functions,
        export_names: library_export_names, exports:, types: type_models, entry_types:, scope: entry_scope, ids:, shapes: entry_shapes,
        handlers:, locals: entry_locals, ambient_values:, ambient_typed:, classes: ambient_classes, env: global_env, declarations:, no_implicit_any:,
      )
      let outcome = entry_expression(view, expression, span, 0)
      if outcome.reason != "" {
        var at = span
        if let given = outcome.at { at = given }
        return unsupported(file, at, outcome.reason)
      }
      diagnostics += outcome.diagnostics
      continue
    } else {
      if let .ModuleStatement(_, .Evaluate(expression)) = stmt.kind {
        let view = EntryEnv(
          file:, entry:, text:, objects: ambient_objects, overloads: library_overloads, functions: library_functions,
          export_names: library_export_names, exports:, types: type_models, entry_types:, scope: entry_scope, ids:, shapes: entry_shapes,
          handlers:, locals: entry_locals, ambient_values:, ambient_typed:, classes: ambient_classes, env: global_env, declarations:, no_implicit_any:,
        )
        let outcome = entry_expression(view, expression, span, 0)
        if outcome.reason != "" {
          var at = span
          let given = outcome.at
          if given != null { at = given }
          return unsupported(file, at, outcome.reason)
        }
        diagnostics += outcome.diagnostics
        continue
      }
      if let .ModuleStatement(_, .Declaration(_, declarators)) = stmt.kind {
        if declarators.len() == 1 {
          let declarator = declarators[0]
          if declarator.annotation == null {
            if let .NamePattern(__raw) = declarator.target {
              let _ = model.plain_name(__raw)
              if let initializer = declarator.initializer {
                if let .Apply(.ReadName(callee_raw), call_arguments) = initializer {
                  let callee = model.plain_name(callee_raw)
                  if let Ok(specifier) = default_functions.get(callee) {
                    let linked_name = linked_target(entry_links, specifier)
                    let members = exports.get(linked_name) ?? {}
                    let export_name = function_exports.get(callee) ?? "default"
                    if let Ok(binding) = members.get(export_name) {
                      if let .DefaultFunction(signature) = binding {
                        var types = LibraryTypes(interfaces: {}, aliases: {})
                        if let Ok(found) = type_models.get(linked_name) { types = found }
                        let call = entry_default_call(file, entry, stmt, callee, call_arguments, signature, types, entry_types, ids)
                        return unsupported(file, span, call.reason) when call.reason != ""
                        diagnostics += call.diagnostics
                        if let instance = call.instance { interface_values[stmt.name] = instance }
                        if call.target >= 0 { locals[stmt.name] = call.target }
                        continue
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
      if let .ModuleStatement(_, .NestedBlock(suite)) = stmt.kind {
        let outcome = entry_block(file, entry, stmt, suite, interface_values, handlers, entry_shapes)
        return unsupported(file, span, outcome.reason) when outcome.reason != ""
        diagnostics += outcome.diagnostics
        continue
      }
      if let .ModuleStatement(_, .Declaration(_, declarators)) = stmt.kind {
        if declarators.len() == 1 {
          let declarator = declarators[0]
          if declarator.annotation == null {
            if let .NamePattern(__raw) = declarator.target {
              let _ = model.plain_name(__raw)
              if let initializer = declarator.initializer {
                if let .FunctionExpression(function) = initializer {
                  if function.type_parameters.is_empty() and !function.asynchronous {
                    if let reason = function_value_problem(function, [stmt.name, @value_candidates], entry_scope, 0) {
                      return unsupported(file, span, f"Unsupported function declaration: {reason}")
                    }
                    handlers[stmt.name] = EntryFunction(parameters: binding_parameters(function.parameters), result: function.result)
                    if let .Concise(returned_expression) = function.body {
                      if let .FunctionExpression(inner) = returned_expression {
                        returned_handlers[stmt.name] = EntryFunction(parameters: binding_parameters(inner.parameters), result: inner.result)
                      }
                    }
                    continue
                  }
                } else if let .Apply(.ReadName(callee_raw), call_arguments) = initializer {
                  let callee = model.plain_name(callee_raw)
                  if let Ok(handler) = handlers.get(callee) {
                    let call = entry_handler_call(file, entry, stmt, callee, call_arguments, handler, entry_types)
                    return unsupported(file, span, call.reason) when call.reason != ""
                    diagnostics += call.diagnostics
                    if let Ok(returned) = returned_handlers.get(callee) { handlers[stmt.name] = returned }
                    continue
                  }
                }
              }
            }
          }
        }
      }
      if let .Implementation(implementation) = stmt.kind {
        if implementation.default_export { return unsupported(file, span, "Unsupported statement in entry module") }
        let bound_parameters: List[model.ParameterBinding] = collect {
          for parameter in implementation.parameters {
            yield model.ParameterBinding(target: .NamePattern(parameter.name), kind: parameter.kind, annotation: parameter.target, fallback: null)
          }
        }
        let function = model.FunctionValue(form: .DeclarationForm, asynchronous: false, name: stmt.name, type_parameters: implementation.type_parameters, parameters: bound_parameters, result: implementation.result, body: .ArrowBlock(implementation.body), generator: false)
        let generic_scope = with_type_parameters(entry_scope, function.type_parameters)
        for parameter in function.parameters {
          if let parameter_type = parameter.annotation {
            if let reason = annotation_problem(parameter_type, generic_scope, 0) {
              return unsupported(file, span, f"Unsupported function declaration: {reason}")
            }
          }
        }
        if let result = function.result {
          if let reason = annotation_problem(result, generic_scope, 0) {
            return unsupported(file, span, f"Unsupported function declaration: {reason}")
          }
        }
        let view = EntryEnv(
          file:, entry:, text:, objects: ambient_objects, overloads: library_overloads, functions: library_functions,
          export_names: library_export_names, exports:, types: type_models, entry_types:, scope: generic_scope, ids:, shapes: entry_shapes,
          handlers:, locals: entry_locals, ambient_values:, ambient_typed:, classes: ambient_classes, env: global_env, declarations:, no_implicit_any:,
        )
        let walked = entry_local_function(view, function, span, 0)
        if walked.reason != "" {
          var at = span
          if let given = walked.at { at = given }
          return unsupported(file, at, walked.reason)
        }
        diagnostics += walked.diagnostics
        entry_locals = walked.env.locals
        if let Ok(binding) = walked.env.locals.get(stmt.name) {
          if let handler = entry_handler_of(binding.type) { handlers[stmt.name] = handler }
        }
        continue
      }
      if let .ModuleStatement(_, .LocalFunction(function)) = stmt.kind {
        let generic_scope = with_type_parameters(entry_scope, function.type_parameters)
        for parameter in function.parameters {
          if let parameter_type = parameter.annotation {
            if let reason = annotation_problem(parameter_type, generic_scope, 0) {
              return unsupported(file, span, f"Unsupported function declaration: {reason}")
            }
          }
        }
        if let result = function.result {
          if let reason = annotation_problem(result, generic_scope, 0) {
            return unsupported(file, span, f"Unsupported function declaration: {reason}")
          }
        }
        let view = EntryEnv(
          file:, entry:, text:, objects: ambient_objects, overloads: library_overloads, functions: library_functions,
          export_names: library_export_names, exports:, types: type_models, entry_types:, scope: generic_scope, ids:, shapes: entry_shapes,
          handlers:, locals: entry_locals, ambient_values:, ambient_typed:, classes: ambient_classes, env: global_env, declarations:, no_implicit_any:,
        )
        let walked = entry_local_function(view, function, span, 0)
        if walked.reason != "" {
          var at = span
          if let given = walked.at { at = given }
          return unsupported(file, at, walked.reason)
        }
        diagnostics += walked.diagnostics
        entry_locals = walked.env.locals
        if let Ok(binding) = walked.env.locals.get(stmt.name) {
          if let handler = entry_handler_of(binding.type) { handlers[stmt.name] = handler }
        }
        continue
      }
      let resolved = resolve_declaration(file, text, stmt, known_types, type_candidates, value_candidates, unresolved)
      if resolved.decided {
        diagnostics += resolved.diagnostics
        continue
      }
      var diagnosed = false
      for item in bound.diagnostics {
        if item.span.start >= span.start and item.span.end <= span.end { diagnosed = true }
      }
      if diagnosed {
        var decided = false
        if let .ClassDeclared(implementation) = stmt.kind { decided = binder.simple_class(entry.source.text, span, implementation) }
        if let .ExportLet(_) = stmt.kind { decided = true }
        continue when decided
      }
      continue when covered
      if let .ModuleStatement(_, inner) = stmt.kind {
        if let .Declaration(_, _) = inner {
          let view = EntryEnv(
            file:, entry:, text:, objects: ambient_objects, overloads: library_overloads, functions: library_functions,
            export_names: library_export_names, exports:, types: type_models, entry_types:, scope: entry_scope, ids:, shapes: entry_shapes,
            handlers:, locals: entry_locals, ambient_values:, ambient_typed:, classes: ambient_classes, env: global_env, declarations:, no_implicit_any:,
          )
          let outcome = entry_statement(view, inner, span, 0)
          if outcome.reason != "" {
            var at = span
            if let given = outcome.at { at = given }
            return unsupported(file, at, outcome.reason)
          }
          diagnostics += outcome.diagnostics
          entry_locals = outcome.env.locals
          continue
        }
      }
      if let .ClassDeclared(implementation) = stmt.kind {
        let view = EntryEnv(
          file:, entry:, text:, objects: ambient_objects, overloads: library_overloads, functions: library_functions,
          export_names: library_export_names, exports:, types: type_models, entry_types:, scope: entry_scope, ids:, shapes: entry_shapes,
          handlers:, locals: entry_locals, ambient_values:, ambient_typed:, classes: ambient_classes, env: global_env, declarations:, no_implicit_any:,
        )
        let outcome = entry_local_class(view, stmt.name, implementation, span, 0)
        if outcome.reason != "" {
          var at = span
          if let given = outcome.at { at = given }
          return unsupported(file, at, outcome.reason)
        }
        diagnostics += outcome.diagnostics
        entry_locals = outcome.env.locals
        continue
      }
      return unsupported(file, span, "Unsupported statement in entry module")
    }
  }

  let extra_kept = extra_unreported(bound.diagnostics, diagnostics, extra)
  diagnostics = apply_directives(entry, merge_diagnostics(bound.diagnostics, merge_diagnostics(diagnostics, extra_kept)))
  retained.decisions = decisions
  if ! by_file.is_empty() {
    by_file[entry.source.name] = diagnostics
    diagnostics = [item for path in by_file.keys() |> sort for item in by_file[path]]
  }
  Checked(diagnostics, retained, hits)
}
