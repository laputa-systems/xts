use src.checker.relations

enum Pattern: Str { Random = "random", Clustered = "clustered" }
enum Initialization: Str { Uniform = "uniform", Dense = "dense", Graph = "graph" }

const first_object = 13

pure seed_assignment(index: Int, setup: Initialization) -> relations.Assignment {
  if setup == Graph { return relations.Assignment(argument: first_object + index, target: 9 + index % 4, cached: null) }
  relations.Assignment(argument: 3 + index % 2, target: 5 + 2 * (index % 2), cached: null)
}

pure populate(size: Int, width: Int, page: Int, stride: Int, setup: Initialization) -> relations.Pages {
  var slots: Map[relations.Assignment] = {}
  for slot in range(width) {
    let index = page * width + slot
    break when index >= size
    slots[f"{slot}"] = seed_assignment(index, setup)
  }
  var children: Map[relations.Pages] = {}
  for digit in range(relations.fanout) {
    let child = page + stride * (digit + 1)
    break when child * width >= size
    children[f"{digit}"] = populate(size, width, child, stride * relations.fanout, setup)
  }
  .Page(slots, children)
}

exit 2 unless args.len() in [4, 5] or (args.len() == 6 and args[4] == "graph" and args[5] == "indexed")
let setup = if args.len() >= 5 { args[4].require(Initialization)? } else { .Uniform }
let size = args[0].parse_int() ?? -1
let width = args[1].parse_int() ?? -1
let mode = args[2].require(Pattern)?
let steps = args[3].parse_int() ?? -1
exit 2 unless width > 0 and width < size and steps >= 0

var nodes: List[relations.Node] = [
  .Number,
  .Text,
  .Object({next: 3, value: 0}),
  .Object({next: 2, value: 0}),
  .Object({next: 5, value: 0}),
  .Object({next: 4, value: 0}),
  .Object({next: 7, value: 0}),
  .Object({next: 6, value: 1}),
]
if setup == Graph {
  exit 2 unless size % 2 == 0
  nodes += [.Boolean, .Union([1, 4]), .Union([1, 6]), .Union([8, 1, 4]), .Union([8, 1, 6])]
  exit 1 unless nodes.len() == first_object
  nodes += collect {
    for i in range(size) {
      let pair = if i % 2 == 0 { i + 1 } else { i - 1 }
      yield .Object({next: first_object + pair, value: 0, peer: first_object + (i + width) % size})
    }
  }
}
let initial = if args.len() == 6 {
  let pairs = [relations.Pair(source: first_object + i, target: 9 + i % 4) for i in range(size)]
  relations.indexed(nodes, width, pairs)
} else {
  var prepared = relations.prepare(nodes, width, size, 2, 4)
  if setup != Uniform { prepared.pages = populate(size, width, 0, 1, setup) }
  prepared
}
var current = initial
var hits = 0
var misses = 0
var errors = 0
var checksum = 0
var seed = 17
var base = 0
for step in range(steps) {
  seed = seed * 48271 % 2147483647
  if step % 8 == 0 { base = seed % size }
  let index = if mode == Random { seed % size } else { (base + step % 8) % size }
  let sibling = if index < width { size - 1 } else { index % width }
  let snapshot = current
  let prior = relations.read(snapshot, index)?
  let independent = relations.read(snapshot, sibling)?
  let target = if setup == Graph { 9 + step % 4 } else if step % 2 == 0 { 4 } else { 6 }
  let source = if setup == Graph { first_object + index } else { 2 }
  current = relations.edit(current, index, source, target)?
  for attempt in range(2) {
    let result = relations.check(current, index)?
    exit 1 unless result.hit == (attempt == 1) and result.accepted == (step % 2 == 0)
    if result.hit {
      hits += 1
    } else {
      misses += 1
      if !result.accepted {
        errors += 1
        checksum = (checksum * 31 + index) % 1000000007
      }
    }
    current = result.program
  }
  exit 1 unless prior == relations.read(snapshot, index)?
  exit 1 unless independent == relations.read(current, sibling)?
  let expected = if setup != Uniform { seed_assignment(index, setup) } else { relations.Assignment(argument: 2, target: 4, cached: null) }
  exit 1 unless relations.read(initial, index)? == expected
}

exit 1 unless initial.size == size and initial.width == width
let last = if setup != Uniform { seed_assignment(size - 1, setup) } else { relations.Assignment(argument: 2, target: 4, cached: null) }
exit 1 unless relations.read(initial, size - 1)? == last
print f"{size} {width} {args[2]} {steps} {hits} {misses} {errors} {checksum}"
