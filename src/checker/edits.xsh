##! Adapt tsrs 6afe1493 affectedfileshandler::collect_referencing_files to type edges.
use src.checker.relations
use src.core.model

## Completed top-level assignability decision.
export type Decision = {source: Int, target: Int, accepted: Bool}

## A covariant interface applied to one primitive argument.
export type Instantiation = {declaration: Str, argument: Int}

## Entry declarations and annotation targets are independent of imported identities and ambient output.
export type Arena = {
  entry: model.Parsed,
  nodes: List[relations.Node],
  labels: List[Str],
  ids: Map[Int],
  field_names: Map[List[Str]],
  instances: Map[Instantiation],
  annotations: List[Int],
}

## The arena and its decisions travel together across edits.
export type Snapshot = {arena: Arena?, decisions: Map[Decision]}

## Start a new sequence of parsed checks.
export pure empty_snapshot() -> Snapshot {
  Snapshot(arena: null, decisions: {})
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
      continue when stmt.kind == before.kind
      if stmt.kind is .Interface(_) and before.kind is .Interface(_) {
        yield stmt
      } else if let .Constant(call) = stmt.kind {
        if let .Constant(previous) = before.kind {
          continue when call.targets == previous.targets
        }
        return null
      } else {
        return null
      }
    }
  }
}

## Revalidate old identities against the new graph before transferring any decisions.
export pure reusable(previous: Snapshot, nodes: List[relations.Node], labels: List[Str]) -> Map[Decision] {
  guard let arena = previous.arena else { return {} }
  var affected: Set[Int] = set.empty()
  var queue = []
  var parents: Map[List[Int]] = {}
  for index in range(arena.nodes.len()) {
    let node = arena.nodes[index]
    if index >= nodes.len() or arena.labels[index] != labels[index] or node != nodes[index] {
      affected = affected.add(index)
      queue += [index]
      continue
    }
    var edges = []
    if let .Object(properties) = node { edges = properties.values() }
    if let .Union(parts) = node { edges = parts }
    for child in edges {
      continue unless arena.nodes[child] is .Object(_) or arena.nodes[child] is .Union(_)
      let key = f"{child}"
      parents[key] = [@parents.get(key) ?? [], index]
    }
  }

  var cursor = 0
  while cursor < queue.len() {
    for parent in parents.get(f"{queue[cursor]}") ?? [] {
      continue when parent in affected
      affected = affected.add(parent)
      queue += [parent]
    }
    cursor += 1
  }

  {
    key: value
    for {key, value} in previous.decisions
    if value.source not in affected and value.target not in affected
  }
}
