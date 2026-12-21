type Pair = {source: Int, target: Int}
enum Pairs { Empty, Indexed(List[Pair]) }
type State = {items: Pairs}

pure read(state: State, index: Int) -> Result[Int] {
  match state.items {
    Empty => Ok(-1)
    Indexed(items) => {
      let pair = items.get(index)?
      Ok(pair.source * 2 + pair.target)
    }
  }
}

exit 2 unless args.len() == 2 and args[0] in ["inline", "bound"] and args[1] in ["1000", "10000"]
let size = args[1] as Int
var state = State(.Empty)
if args[0] == "inline" {
  state.items = .Indexed([Pair(source: i, target: size - i) for i in range(size)])
} else {
  let pairs = [Pair(source: i, target: size - i) for i in range(size)]
  state.items = .Indexed(pairs)
}
var total = 0
for i in range(1000) {
  let index = i * 47 % size
  let value = read(state, index)?
  assert value == size + index
  total += value
}
print $total
