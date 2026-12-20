##! Indexed semantic state.
## Generation-scoped index.
export type Handle = {generation: Int, index: Int}
## Graph and semantic values.
export type State = {generation: Int, edges: List[Int], values: List[List[Int]], length: Int}

## Return updated state; invalid handles leave it unchanged.
export pure update(state: State, handle: Handle, value: Int) -> State {
  if handle.generation != state.generation or handle.index < 0 or handle.index >= state.length { return state }
  var next = state
  let block = handle.index / 1000
  let offset = handle.index % 1000
  next.values[block][offset] = value
  next
}
