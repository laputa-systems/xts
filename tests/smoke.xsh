use src.core.model

if args != ["fixture"] {
  print "unsupported"
  exit 2
}

let id = model.FileId(0)
let source = model.Source(id:, name: "fixture.ts", text: "const x = 1;")
let span = model.Span(start: 0, end: source.text.byte_len())
let stmt = model.Statement(kind: "const", span:, name: "x", annotation: "", value: "1", specifier: "")
let file = model.Parsed(source:, statements: [stmt], diagnostic: "")
let graph = model.Graph(generation: 1, files: [file], bindings: [])
let node = model.NodeId(id, 0)
let link = model.Binding(
  node:,
  symbol: model.SymbolId(generation: 1, index: 0),
  target: model.TypeId(generation: 1, index: 0),
)
let bound = model.bind_node(graph, link)
exit 1 unless bound.bindings == [link] and graph.bindings.is_empty()
let output = bound.files[0].statements[0].value
let digest = bytes.from_text(output).sha256().hex()
print (json.encode({
  feature: "core.bind",
  origin: "native",
  work: bound.bindings.len(),
  span: span,
  status: 0,
  output: output,
  sha256: digest,
})?)
