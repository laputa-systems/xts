use src.core.model

if args != ["fixture"] {
  print "unsupported"
  exit 2
}

let id = model.FileId(0)
let source = model.Source(id:, name: "fixture.ts", text: "const x = 1;")
let span = model.Span(start: 0, end: source.text.byte_len())
let stmt = model.Statement(kind: .Constant(model.Call(site: span, targets: [model.TypeRef(name: "number", argument: "")], path: [])), span:, name: "x", annotation: "", value: "1", specifier: "")
let file = model.Parsed(source:, statements: [stmt], diagnostics: [])
let graph = model.Graph(generation: 1, files: [file], symbol_count: 1, type_count: 1, bindings: [])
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

var second = file
second.source.id = model.FileId(1)
var pair = graph
pair.files += [second]
var other = link
other.node = model.NodeId(second.source.id, 0)
let both = model.bind_node(model.bind_node(pair, link), other)
exit 1 unless both.bindings.len() == 2 and both.bindings[0].node != both.bindings[1].node
for index in [-1, 1] {
  var invalid = link
  invalid.symbol = model.SymbolId(generation: 1, index:)
  exit 1 unless model.bind_node(graph, invalid) == graph
  invalid = link
  invalid.target = model.TypeId(generation: 1, index:)
  exit 1 unless model.bind_node(graph, invalid) == graph
  invalid = link
  invalid.node = model.NodeId(id, index)
  exit 1 unless model.bind_node(graph, invalid) == graph
}
var stale = link
stale.target = model.TypeId(generation: 0, index: 0)
exit 1 unless model.bind_node(graph, stale) == graph
stale = link
stale.symbol = model.SymbolId(generation: 0, index: 0)
exit 1 unless model.bind_node(graph, stale) == graph
