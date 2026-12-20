const width = 32

type Cell = {argument: Int, target: Int, cached: Bool?}
type State = {pages: List[List[Cell]]}

pure replace_cell(state: State, row: Int, column: Int, value: Cell) -> State {
  var next = state
  next.pages[row][column] = value
  next
}

exit 2 unless args.len() == 2 and args[0] in ["1000", "10000"] and args[1] in ["prepare", "local", "call"]
let size = args[0] as Int
let blank = Cell(argument: 0, target: 0, cached: null)
var state = State([[blank for j in range(width) if i * width + j < size] for i in range((size + width - 1) / width)])
let initial = state
var seed = 17
var checksum = 0

if args[1] != "prepare" {
  for step in range(100) {
    seed = seed * 48271 % 2147483647
    let index = seed % size
    let row = index / width
    let column = index % width
    let before = state
    let old = before.pages[row][column]
    let replacement = Cell(argument: index, target: step + 1, cached: true)
    if args[1] == "local" {
      state.pages[row][column] = replacement
    } else {
      state = replace_cell(state, row, column, replacement)
    }

    exit 1 unless before.pages[row][column] == old and initial.pages[row][column] == blank
    exit 1 unless state.pages[row][column] == replacement
  }
}

for page in state.pages {
  for value in page { checksum += value.target }
}

var expected = if size == 1000 { 4980 } else { 5050 }
if args[1] == "prepare" { expected = 0 }
exit 1 unless checksum == expected
print $checksum
