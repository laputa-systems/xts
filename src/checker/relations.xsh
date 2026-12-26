##! Typed fixture subset of tsrs 6afe1493 tsrs_checker relater_1, relater_2 and inference.
## Number of children per assignment page.
export const fanout = 16

## Optional marks an omissible property and points to its read type including undefined. Literal carries a primitive kind (number, string, boolean) and its displayed spelling, so a literal type is assignable to its primitive and never the reverse.
export enum Node { Number, Text, Boolean, Undefined, NullValue, Object(Map[Int]), Union(List[Int]), Optional(Int), Symbol, Literal(Int, Str) }

## Compare the value read from a property independently of its presence.
export pure read_type(nodes: List[Node], slot: Int) -> Int {
  if let Optional(value) = nodes[slot] { return value }
  slot
}

## An object comparison on the current relation path.
export type Pair = {source: Int, target: Int}

## Diagnostic traversal assumes the pending ancestor comparisons. Never cache a result with active assumptions.
export pure related(nodes: List[Node], source: Int, target: Int, active: List[Pair]) -> Bool {
  return false when source < 0 or target < 0 or source >= nodes.len() or target >= nodes.len()
  return true when source == target
  if let Optional(value) = nodes[source] { return related(nodes, value, target, active) }
  if let Optional(value) = nodes[target] { return related(nodes, source, value, active) }
  if let Union(parts) = nodes[source] {
    for part in parts {
      return false unless related(nodes, part, target, active)
    }
    return true
  }
  if let Union(choices) = nodes[target] {
    for choice in choices {
      return true when related(nodes, source, choice, active)
    }
    return false
  }
  if let Literal(kind, value) = nodes[source] {
    if let Literal(other_kind, other_value) = nodes[target] {
      return kind == other_kind and value == other_value
    }
    var primitive: Node = .Symbol
    if kind == 0 { primitive = .Number }
    if kind == 1 { primitive = .Text }
    if kind == 2 { primitive = .Boolean }
    return nodes[target] == primitive
  }
  if let Object(required) = nodes[target] {
    if let Object(properties) = nodes[source] {
      let pair = Pair(source:, target:)
      return true when pair in active
      let stack = [@active, pair]
      var common = false
      for {key, value} in required {
        if let Ok(member) = properties.get(key) {
          common = true
          return false unless related(nodes, member, value, stack)
          return false when nodes[member] is Optional(_) and ! (nodes[value] is Optional(_))
        } else if value < 0 or value >= nodes.len() or ! (nodes[value] is Optional(_)) { return false }
      }
      return common or properties.is_empty() or required.is_empty()
    }
  }
  false
}

## Compare two indices in one immutable arena. Only complete root decisions may escape.
export pure assignable(nodes: List[Node], source: Int, target: Int) -> Bool {
  related(nodes, source, target, [])
}

## A resolved generic signature with bare type parameters and a parameter result.
export type Signature = {parameters: List[Int], result: Int}

## Infer the result from a single distinct covariant candidate. Reject competing candidates.
export pure infer(signature: Signature, arguments: List[Int]) -> Int? {
  return null unless arguments.len() == signature.parameters.len()
  var candidates = []
  for i in range(arguments.len()) {
    if signature.parameters[i] == signature.result and arguments[i] not in candidates {
      candidates = [@candidates, arguments[i]]
    }
  }
  return null unless candidates.len() == 1
  candidates[0]
}

## Cached result belongs to this assignment and is dropped on replacement.
export type Assignment = {argument: Int, target: Int, cached: Bool?}

## Invalid experiment inputs are distinct from semantic rejection.
export enum Failure { UnsupportedInference, SiteCount, InvalidIndex }

## Page zero is the root. Each nonzero page consumes one base-fanout digit after subtracting one.
export enum Pages { Empty, Page(Map[Assignment], Map[Pages]) }

## Immutable type identities belong to the same snapshot as cached decisions.
export enum Arena { Types(List[Node]) }

## Initial pairs have no cached decisions. Edits and cache fills live in pages.
export enum Defaults { Repeated(Pair), Indexed(List[Pair]) }

## Untouched symbols share their original type identities in every snapshot.
export type Program = {arena: Arena, identity: Signature, width: Int, size: Int, initial: Defaults, pages: Pages}

## Initialize a program with size symbols sharing an imported identity signature.
export pure prepare(nodes: List[Node], width: Int, size: Int, argument: Int, target: Int) -> Program {
  Program(arena: .Types(nodes), identity: Signature([0], 0), width:, size:, initial: .Repeated(Pair(source: argument, target:)), pages: .Empty)
}

## Keep the immutable assignment pairs outside the sparse edit pages.
export pure indexed(nodes: List[Node], width: Int, pairs: List[Pair]) -> Program {
  Program(arena: .Types(nodes), identity: Signature([0], 0), width:, size: pairs.len(), initial: .Indexed(pairs), pages: .Empty)
}

pure lookup(tree: Pages, page: Int, slot: Str) -> Assignment? {
  if let Page(slots, children) = tree {
    if page == 0 {
      if let Ok(item) = slots.get(slot) { return item }
      return null
    }
    if let Ok(child) = children.get(f"{(page - 1) % fanout}") {
      return lookup(child, (page - 1) / fanout, slot)
    }
  }
  null
}

## Read a symbol by its index within this snapshot.
export pure read(program: Program, index: Int) -> Result[Assignment, Failure] {
  return Err(InvalidIndex) when index < 0 or index >= program.size or program.width <= 0
  let assignment = lookup(program.pages, index / program.width, f"{index % program.width}")
  return Ok(assignment) when assignment != null
  let pair = match program.initial {
    Repeated(item) => item
    Indexed(items) => {
      guard let item = items.get(index) else { return Err(InvalidIndex) }
      item
    }
  }
  Ok(Assignment(argument: pair.source, target: pair.target, cached: null))
}

pure replace(tree: Pages, page: Int, slot: Str, assignment: Assignment) -> Pages {
  var slots: Map[Assignment] = {}
  var children: Map[Pages] = {}
  if let Page(items, branches) = tree {
    slots = items
    children = branches
  }
  if page == 0 {
    slots[slot] = assignment
  } else {
    let key = f"{(page - 1) % fanout}"
    let child = children.get(key) ?? .Empty
    children[key] = replace(child, (page - 1) / fanout, slot, assignment)
  }
  .Page(slots, children)
}

pure write(program: Program, index: Int, assignment: Assignment) -> Program {
  var updated = program
  updated.pages = replace(program.pages, index / program.width, f"{index % program.width}", assignment)
  updated
}

## Keep independent assignments intact across edits.
export pure edit(program: Program, index: Int, argument: Int, target: Int) -> Result[Program, Failure] {
  return Err(InvalidIndex) when index < 0 or index >= program.size or program.width <= 0
  Ok(write(program, index, Assignment(argument:, target:, cached: null)))
}

## Report actual cache reuse, including cached negative decisions.
export type Lookup = {program: Program, hit: Bool, accepted: Bool}

## Check a resolved identity call against the assignment target.
export pure check(program: Program, index: Int) -> Result[Lookup, Failure] {
  let item = read(program, index)?
  let cached = item.cached
  return Ok(Lookup(program:, hit: true, accepted: cached)) when cached != null
  let inferred = infer(program.identity, [item.argument])
  return Err(UnsupportedInference) when inferred == null
  let accepted = match program.arena {
    Types(nodes) => assignable(nodes, inferred, item.target)
  }
  let filled = Assignment(argument: item.argument, target: item.target, cached: accepted)
  Ok(Lookup(program: write(program, index, filled), hit: false, accepted:))
}

## Byte span of an assignment identifier in source order.
export type Site = {start: Int, length: Int}

## Assignment error with its source span.
export type Diagnostic = {site: Site, code: Int}

## Return all ordered assignment errors or the first experiment failure without partial diagnostics.
export pure diagnostics(program: Program, sites: List[Site]) -> Result[List[Diagnostic], Failure] {
  return Err(SiteCount) unless sites.len() == program.size
  var errors: List[Diagnostic] = []
  for i in range(sites.len()) {
    let result = check(program, i)?
    if !result.accepted { errors = [@errors, Diagnostic(sites[i], 2322)] }
  }
  Ok(errors)
}
