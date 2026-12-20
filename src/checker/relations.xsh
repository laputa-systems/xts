##! Typed fixture subset of tsrs 6afe1493 tsrs_checker relater_1, relater_2 and inference.
## Interned primitive identities, required properties and normalized union constituents.
export enum Node { Number, Text, Boolean, Object(Map[Int]), Union(List[Int]) }

type Pair = {source: Int, target: Int}

pure related(nodes: List[Node], source: Int, target: Int, active: List[Pair]) -> Bool {
  return false when source < 0 or target < 0 or source >= nodes.len() or target >= nodes.len()
  return true when source == target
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
  if let Object(required) = nodes[target] {
    if let Object(properties) = nodes[source] {
      let pair = Pair(source:, target:)
      return true when pair in active
      let stack = [@active, pair]
      for {key, value} in required {
        if let Ok(member) = properties.get(key) {
          return false unless related(nodes, member, value, stack)
        } else { return false }
      }
      return true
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

## A single program snapshot with stable shared types and paged symbol assignments.
export type Program = {nodes: List[Node], identity: Signature, width: Int, pages: List[List[Assignment]]}

## Initialize a program with size symbols sharing an imported identity signature.
export pure prepare(nodes: List[Node], width: Int, size: Int, argument: Int, target: Int) -> Program {
  let initial = Assignment(argument:, target:, cached: null)
  let pages: List[List[Assignment]] = collect {
    for page in range((size + width - 1) / width) {
      yield [initial for i in range(width) if page * width + i < size]
    }
  }
  Program(nodes:, identity: Signature([0], 0), width:, pages:)
}

## Read a symbol by its index within this snapshot.
export pure read(program: Program, index: Int) -> Assignment {
  program.pages[index / program.width][index % program.width]
}

pure write(program: Program, index: Int, assignment: Assignment) -> Program {
  var updated = program
  updated.pages[index / program.width][index % program.width] = assignment
  updated
}

## Keep independent assignments intact across edits.
export pure edit(program: Program, index: Int, argument: Int, target: Int) -> Program {
  write(program, index, Assignment(argument:, target:, cached: null))
}

## Report actual cache reuse, including cached negative decisions.
export type Lookup = {program: Program, hit: Bool, accepted: Bool}

## Check a resolved identity call against the assignment target.
export proc check(program: Program, index: Int) {
  let item = read(program, index)
  let cached = item.cached
  return Lookup(program:, hit: true, accepted: cached) when cached != null
  let inferred = infer(program.identity, [item.argument])
  fail "unsupported generic inference" when inferred == null
  let accepted = assignable(program.nodes, inferred, item.target)
  let filled = Assignment(argument: item.argument, target: item.target, cached: accepted)
  Lookup(program: write(program, index, filled), hit: false, accepted:)
}

## Byte span of an assignment identifier in source order.
export type Site = {start: Int, length: Int}

## Assignment error with its source span.
export type Diagnostic = {site: Site, code: Int}

## Each site corresponds to the assignment with the same ordinal.
export proc diagnostics(program: Program, sites: List[Site]) {
  let last = program.pages.len() - 1
  let count = if last < 0 { 0 } else { last * program.width + program.pages[last].len() }
  fail "assignment count mismatch" unless sites.len() == count
  var errors: List[Diagnostic] = []
  for i in range(sites.len()) {
    let result = check(program, i)?
    if !result.accepted { errors = [@errors, Diagnostic(sites[i], 2322)] }
  }
  errors
}
