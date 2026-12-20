##! Program-local semantic links updated in fixed-size batches.
## Generation and absolute node slot form an identity.
export type Handle = {generation: Int, index: Int}
## A contiguous window of semantic links.
export type Block = {generation: Int, base: Int, values: List[Int]}

## Ignore stale identities and handles outside the active window.
export pure update(block: Block, handle: Handle, value: Int) -> Block {
  let slot = handle.index - block.base
  if handle.generation != block.generation or slot < 0 or slot >= block.values.len() { return block }
  var next = block
  next.values[slot] = value
  next
}
