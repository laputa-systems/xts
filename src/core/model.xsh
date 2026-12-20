##! Shared syntax and program identities.
## Zero-based program file slot.
export type FileId = {index: Int}

## Statement slot scoped to one file.
export type NodeId = {file: FileId, index: Int}

## Half-open UTF-8 byte range.
export type Span = {start: Int, end: Int}

## Immutable source bytes decoded as UTF-8.
export type Source = {id: FileId, name: Str, text: Str}

## Identity function, import, constant, print or ambient declaration.
export type Statement = {kind: Str, span: Span, name: Str, annotation: Str, value: Str, specifier: Str}

## Nonempty diagnostic rejects the file.
export type Parsed = {source: Source, statements: List[Statement], diagnostic: Str}

## Program-local symbol slot.
export type SymbolId = {generation: Int, index: Int}

## Program-local type slot.
export type TypeId = {generation: Int, index: Int}

## Semantic links for one syntax node.
export type Binding = {node: NodeId, symbol: SymbolId, target: TypeId}

## Published files and generation-local links.
export type Graph = {generation: Int, files: List[Parsed], bindings: List[Binding]}

## Reject invalid slots or stale links without publishing them.
export pure bind_node(graph: Graph, binding: Binding) -> Graph {
  var next = graph
  let {node: {file: {index: file, ..}, index, ..}, ..} = binding
  return graph when file < 0 or file >= graph.files.len()
  if graph.files[file].source.id != binding.node.file or index < 0 or index >= graph.files[file].statements.len() {
    return graph
  }

  if binding.symbol.generation != graph.generation or binding.target.generation != graph.generation { return graph }
  return graph when binding.symbol.index < 0 or binding.target.index < 0
  next.bindings += [binding]
  next
}
