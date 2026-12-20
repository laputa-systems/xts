use src.checker.checker
use src.checker.graph

type RecursiveType = {member: Str, next: Int}

pure relate(types: List[RecursiveType], left: Int, right: Int, visited: List[Str]) -> Int {
  let pair = f"{left}/{right}"
  if pair in visited { return visited.len() + 1 }
  if types[left].member != types[right].member { return 0 }
  relate(types, types[left].next, types[right].next, visited + [pair])
}

exit 2 unless args.len() == 1 and args[0] in ["1000", "10000", "100000", "1000000"]
let size = args[0] as Int
let imports: Map[Str] = {id: "identity"}
let symbols: Map[Str] = {identity: "T"}
let union = ["number", "string"]
var aliases = 0
var inferences = 0
var alternatives = 0
var visits = 0
var misses = 0
var hits = 0
var diagnostics = 0
var checksum = 0
var zeros: List[Int] = []
for slot in range(100) { zeros += [0] }
var published: List[graph.Block] = []
for chunk in range(size / 100) {
  let base = chunk * 100
  var cache = graph.Block(generation: 1, base:, values: zeros)
  for slot in range(100) {
    let i = base + slot
    let name = imports.get("id")?
    let parameter = symbols.get(name)?
    aliases += 1
    let inferred = checker.infer(parameter, union[i % 2])
    inferences += 1
    let member = checker.relation(inferred, union)
    exit 1 when member == 0
    alternatives += member
    for read in range(2) {
      if cache.values[slot] == 0 {
        cache = graph.update(cache, graph.Handle(generation: 1, index: i), member)
        misses += 1
      } else { hits += 1 }
    }
    let types = [RecursiveType(member: union[cache.values[slot] - 1], next: 0), RecursiveType(member: inferred, next: 1)]
    let depth = relate(types, 0, 1, [])
    exit 1 unless depth == 2
    visits += depth
    if checker.relation(inferred, ["number"]) == 0 {
      diagnostics += 1
      checksum = (checksum * 31 + i) % 1000000007
    }
  }
  published += [cache]
}
exit 1 unless published.len() * 100 == size and published[0].values[99] == 2
print f"{size} {aliases} {inferences} {alternatives} {visits} {misses} {hits} {diagnostics} {checksum}"
