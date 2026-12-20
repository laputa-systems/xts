use src.checker.graph

exit 2 unless args.len() == 1 and args[0] in ["1000", "10000", "100000", "1000000"]
let size = args[0] as Int
var edges: List[Int] = []
var visited: List[Bool] = []
var published: List[graph.Block] = []
var zeros: List[Int] = []
for i in range(100) { zeros += [0] }
for chunk in range(size / 100) {
  let base = chunk * 100
  var block = graph.Block(generation: 1, base:, values: zeros)
  let snapshot = block
  for slot in range(100) {
    let index = base + slot
    edges += [(index + 1) % size]
    visited += [false]
    block = graph.update(block, graph.Handle(generation: 1, index: index), index + 1)
  }
  exit 1 unless snapshot.values[0] == 0 and block.values[0] == base + 1
  let stale = graph.Handle(generation: 0, index: base)
  exit 1 unless graph.update(block, stale, 0) == block and stale != graph.Handle(generation: 1, index: base)
  published += [block]
}
var cursor = 0
var count = 0
while !visited[cursor] {
  visited[cursor] = true
  exit 1 unless published[cursor / 100].values[cursor % 100] == cursor + 1
  cursor = edges[cursor]
  count += 1
}
exit 1 unless count == size and cursor == 0
print $count
