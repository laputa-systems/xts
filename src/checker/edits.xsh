##! Adapt tsrs 6afe1493 affectedfileshandler::collect_referencing_files to type edges.
use src.checker.relations
use src.core.model

## Completed top-level assignability decision.
export type Decision = {source: Int, target: Int, accepted: Bool}

## A covariant interface applied to one primitive argument.
export type Instantiation = {declaration: Str, argument: Int}

## Value-bearing statement slot and its resolved annotation, or -1 when absent or unresolved.
export type Annotation = {statement: Int, target: Int}

## Entry declarations and annotation targets are independent of imported identities and ambient output.
export type Arena = {
  entry: model.Parsed,
  nodes: List[relations.Node],
  labels: List[Str],
  ids: Map[Int],
  field_names: Map[List[Str]],
  instances: Map[Instantiation],
  annotations: List[Annotation],
}

## The arena and its decisions travel together across edits.
export type Snapshot = {arena: Arena?, parents: Map[List[Int]], decisions: Map[Decision]}

## Start a new sequence of parsed checks.
export pure empty_snapshot() -> Snapshot {
  Snapshot(arena: null, parents: {}, decisions: {})
}

pure keyed_type(target: model.SignatureType) -> Bool {
  return true when target is .KeyOf(_) or target is .IndexedAccess(_, _)
  if let .ParenthesizedType(inner) = target { return keyed_type(inner) }
  if let .ArrayType(inner) = target { return keyed_type(inner) }
  if let .UnionType(parts) = target {
    for part in parts { return true when keyed_type(part) }
    return false
  }
  if let .FunctionType(_, arguments, result) = target {
    for argument in arguments { return true when keyed_type(argument.target) }
    return keyed_type(result)
  }
  false
}

pure keyed_entry(entry: model.Parsed) -> Bool {
  for stmt in entry.statements {
    if let .TypeAlias(alias) = stmt.kind { return true when keyed_type(alias.target) }
  }
  false
}

## Preserve type slots only when all declaration names and annotation targets stay in place.
export pure changed_interfaces(entry: model.Parsed, prior: Arena) -> List[model.Statement]? {
  let old = prior.entry
  return null unless old.source.id == entry.source.id and old.source.name == entry.source.name
  return null unless old.statements.len() == entry.statements.len()
  collect {
    for i in range(entry.statements.len()) {
      let stmt = entry.statements[i]
      let before = old.statements[i]
      return null unless stmt.name == before.name
      if let .Constant(call) = stmt.kind {
        if let .Constant(previous) = before.kind {
          let literal = call.argument == .QuotedArgument or call.argument == .NumericArgument
          if literal and call.targets == previous.targets and stmt.value != before.value { return null }
        }
      }
      continue when stmt.kind == before.kind
      if stmt.kind is .Interface(_) and before.kind is .Interface(_) {
        return null when keyed_entry(entry)
        yield stmt
      } else if let .Constant(call) = stmt.kind {
        if let .Constant(previous) = before.kind {
          let needs_object = call.argument == .EmptyObject
          continue when call.targets == previous.targets and needs_object == (previous.argument == .EmptyObject)
        }
        return null
      } else {
        return null
      }
    }
  }
}

pure reverse_edges(nodes: List[relations.Node]) -> Map[List[Int]] {
  var parents: Map[List[Int]] = {}
  for index in range(nodes.len()) {
    var edges = []
    if let .Object(properties) = nodes[index] { edges = properties.values() }
    if let .Union(parts) = nodes[index] { edges = parts }
    if let .Optional(read) = nodes[index] { edges = [read] }
    for child in edges {
      continue unless nodes[child] is .Object(_) or nodes[child] is .Union(_) or nodes[child] is .Optional(_)
      let key = f"{child}"
      parents[key] = [@parents.get(key) ?? [], index]
    }
  }
  parents
}

pure references(nodes: List[relations.Node], index: Int) -> List[Int] {
  if let .Object(properties) = nodes[index] {
    return [child for child in properties.values() if nodes[child] is .Object(_) or nodes[child] is .Union(_)]
  }
  []
}

## Revalidate old decisions against changed declarations and retain the complete graph for the next edit.
export pure reusable(previous: Snapshot, current: Arena, changed: List[model.Statement]?) -> Snapshot {
  guard let arena = previous.arena else {
    return Snapshot(arena: current, parents: reverse_edges(current.nodes), decisions: {})
  }
  var affected: Set[Int] = set.empty()
  var queue = []
  var rebuild = changed == null
  if changed != null {
    for stmt in changed {
      guard let index = current.ids.get(stmt.name) else {
        return Snapshot(arena: current, parents: reverse_edges(current.nodes), decisions: {})
      }
      continue when arena.nodes[index] == current.nodes[index]
      affected = affected.add(index)
      queue += [index]
      if ! rebuild and references(arena.nodes, index) != references(current.nodes, index) { rebuild = true }
    }
  } else {
    for index in range(arena.nodes.len()) {
      if index >= current.nodes.len() or arena.labels[index] != current.labels[index] or arena.nodes[index] != current.nodes[index] {
        affected = affected.add(index)
        queue += [index]
      }
    }
  }

  var cursor = 0
  while cursor < queue.len() {
    for parent in previous.parents.get(f"{queue[cursor]}") ?? [] {
      continue when parent in affected
      affected = affected.add(parent)
      queue += [parent]
    }
    cursor += 1
  }

  let parents = if rebuild { reverse_edges(current.nodes) } else { previous.parents }
  let decisions = {
    key: value
    for {key, value} in previous.decisions
    if value.source not in affected and value.target not in affected
  }
  Snapshot(arena: current, parents:, decisions:)
}
