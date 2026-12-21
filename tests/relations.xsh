use src.checker.relations

let nodes: List[relations.Node] = [
  .Number,
  .Text,
  .Boolean,
  .Object({next: 4, value: 0}),
  .Object({next: 3, value: 0}),
  .Object({next: 6, value: 0}),
  .Object({next: 5, value: 0}),
  .Object({next: 8, value: 0}),
  .Object({next: 7, value: 1}),
  .Union([0, 1]),
  .Union([2, 1, 0]),
  .Union([0, 2]),
  .Union([7, 5]),
  .Object({next: 13}),
  .Object({value: 0, next: 14}),
  .Object({value: 0, next: 15}),
]
exit 19 when relations.assignable(nodes, -1, -1) or relations.assignable(nodes, 16, 16)
exit 1 unless relations.assignable(nodes, 3, 5)
exit 2 when relations.assignable(nodes, 3, 7)
exit 3 unless relations.assignable(nodes, 3, 12)
exit 4 unless relations.assignable(nodes, 9, 10)
exit 5 when relations.assignable(nodes, 9, 11)
exit 6 when relations.assignable(nodes, 13, 3)
exit 7 unless relations.assignable(nodes, 3, 13)

let pick = relations.Signature([1, 0, 1], 1)
exit 8 unless relations.infer(pick, [3, 1, 3]) == 3
exit 9 unless relations.infer(pick, [3, 1, 4]) == null
exit 10 unless relations.infer(pick, [3]) == null

let initial = relations.prepare(nodes, 2, 5, 3, 5)
let cold = relations.check(initial, 0)?
exit 11 unless !cold.hit and cold.accepted
let snapshot = relations.check(cold.program, 4)?
let edited = relations.edit(snapshot.program, 0, 3, 7)?
let rejected = relations.check(edited, 0)?
exit 12 when rejected.hit or rejected.accepted
let warm = relations.check(rejected.program, 0)?
exit 13 unless warm.hit and !warm.accepted
let sibling = relations.check(warm.program, 4)?
exit 14 unless sibling.hit and sibling.accepted
let previous = relations.check(snapshot.program, 0)?
exit 15 unless previous.hit and previous.accepted
exit 16 unless (relations.read(initial, 0)?).cached == null

var assignments = relations.prepare(nodes, 2, 4, 1, 0)
assignments = relations.edit(assignments, 0, 14, 15)?
assignments = relations.edit(assignments, 1, 0, 9)?
let sites = [
  relations.Site(start: 186, length: 10),
  relations.Site(start: 233, length: 6),
  relations.Site(start: 292, length: 5),
  relations.Site(start: 325, length: 6),
]
let errors = relations.diagnostics(assignments, sites)?
exit 17 unless errors == [relations.Diagnostic(sites[2], 2322), relations.Diagnostic(sites[3], 2322)]
let source = p"tests/relation.ts".read_text()?
const identifiers = ["compatible", "either", "first", "second"]
for i in range(sites.len()) {
  let site = sites[i]
  exit 18 unless source[site.start..site.start + site.length] == identifiers[i]
}
exit 20 unless relations.diagnostics(assignments, []) is Err(.SiteCount)
exit 21 unless relations.check(assignments, 4) is Err(.InvalidIndex)
var invalid = assignments
invalid.identity = relations.Signature([0], 1)
exit 22 unless relations.diagnostics(invalid, sites) is Err(.UnsupportedInference)
exit 23 unless relations.read(initial, -1) is Err(.InvalidIndex)
exit 24 unless relations.edit(initial, 5, 3, 5) is Err(.InvalidIndex)
exit 25 unless relations.check(initial, 5) is Err(.InvalidIndex)

let original = relations.prepare(nodes, 2, 547, 3, 5)
let changed = relations.edit(original, 546, 3, 7)?
const neighbors = [0, 2, 3, 34, 35, 32, 544]
let negative = relations.check(changed, 546)?
var branch = negative.program
for index in neighbors {
  branch = relations.edit(branch, index, 0, 9)?
  let filled = relations.check(branch, index)?
  exit 26 unless !filled.hit and filled.accepted
  branch = filled.program
}
let reset = relations.edit(branch, 546, 3, 7)?
let fork = relations.edit(negative.program, 546, 0, 9)?
exit 27 unless !(relations.check(reset, 546)?).hit
exit 28 unless (relations.check(fork, 546)?).accepted
exit 29 unless relations.read(branch, 546)? == relations.Assignment(argument: 3, target: 7, cached: false)
exit 30 unless relations.read(negative.program, 546)? == relations.Assignment(argument: 3, target: 7, cached: false)
exit 31 unless relations.read(original, 546)? == relations.Assignment(argument: 3, target: 5, cached: null)
for index in neighbors {
  exit 32 unless relations.read(reset, index)? == relations.Assignment(argument: 0, target: 9, cached: true)
  exit 33 unless relations.read(fork, index)? == relations.Assignment(argument: 3, target: 5, cached: null)
}
var revised = nodes
revised[6] = .Object({next: 5, value: 1})
let replacement = relations.prepare(revised, 2, 5, 3, 5)
let recomputed = relations.check(replacement, 0)?
exit 34 unless !recomputed.hit and !recomputed.accepted
let retained = relations.check(cold.program, 0)?
exit 35 unless retained.hit and retained.accepted
let invalid_width = relations.prepare(nodes, 0, 5, 3, 5)
exit 36 unless relations.edit(invalid_width, 0, 3, 5) is Err(.InvalidIndex)
exit 37 unless relations.check(invalid_width, 0) is Err(.InvalidIndex)
let pairs = [
  relations.Pair(source: 3, target: 5),
  relations.Pair(source: 3, target: 7),
  relations.Pair(source: 3, target: 12),
]
let indexed = relations.indexed(nodes, 1, pairs)
assert relations.read(indexed, 3) is Err(.InvalidIndex)
let indexed_failure = relations.check(indexed, 1)?
assert !indexed_failure.accepted and !indexed_failure.hit
let repeat = relations.check(indexed_failure.program, 1)?
assert repeat.hit and !repeat.accepted
let revised_pair = relations.edit(indexed_failure.program, 1, 3, 5)?
let positive = relations.check(revised_pair, 1)?
assert positive.accepted and !positive.hit
assert (relations.read(indexed, 1)?).cached == null
assert (relations.read(indexed_failure.program, 1)?).cached == false
assert relations.read(positive.program, 2)? == relations.read(indexed, 2)?
assert (relations.check(positive.program, 2)?).accepted
print "relations passed"
