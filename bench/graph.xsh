use src.checker.graph

var size = 1000
if args == ["10000"] { size = 10000 }
if args == ["100000"] { size = 100000 }
if args == ["build"] or args == ["update"] { size = 10000 }
var edges: List[Int] = []
var values: List[List[Int]] = []
var block: List[Int] = []
var i = 0
while i < size {
  edges += [(i + 1) % size]
  block += [0]
  if block.len() == 1000 { values += [block]; block = [] }
  i += 1
}
var state = graph.State(generation: 1, edges:, values:, length: size)
if args == ["build"] { print "built"; exit 0 }
let snapshot = state
i = 0
while i < size {
  state = graph.update(state, graph.Handle(generation: 1, index: i), i + 1)
  i += 1
}
exit 1 unless snapshot.values[0][0] == 0 and state.values[0][0] == 1
let stale = graph.update(state, graph.Handle(generation: 0, index: 0), 7)
exit 2 unless stale.values[0][0] == 1
if args == ["update"] { print "updated"; exit 0 }
var visited: List[Int] = []
i = 0
while i < size { visited += [0]; i += 1 }
var index = 0
var count = 0
while visited[index] == 0 {
  visited[index] = 1
  count += 1
  index = state.edges[index]
}
exit 3 unless count == size and index == 0 and state.values[(size - 1) / 1000][999] == size
print $count
