use src.build.linker
use src.core.model
use src.emit.printer

let span = model.Span(start: 0, end: 1)
let source = model.Source(id: model.FileId(0), name: "lib.ts", text: "export x")
let stmt = model.Statement(kind: .Identity, span:, name: "id", annotation: "T", value: "n", specifier: "")
let library = model.Parsed(source:, statements: [stmt], diagnostics: [])
let js = printer.emit(library, false)?
exit 1 unless js.code == "export function id(n) { return n; }" and js.mappings == "AAAA"
let import_span = model.Span(start: 0, end: 4)
let imported = model.Statement(kind: .Import(model.ImportSite(member: import_span, local: import_span)), span: import_span, name: "id", annotation: "", value: "", specifier: "./lib")
let local = model.Statement(
  kind: .Constant(model.Call(span, [model.TypeRef(name: "number", argument: "")], .NumericArgument)),
  span: model.Span(start: 5, end: 6),
  name: "v",
  annotation: "number",
  value: "7",
  specifier: "id",
)
let output = model.Statement(
  kind: .Print,
  span: model.Span(start: 7, end: 8),
  name: "v",
  annotation: "",
  value: "",
  specifier: "",
)
let main = model.Source(id: model.FileId(1), name: "main.ts", text: "😀 x\nimport")
let entry = model.Parsed(source: main, statements: [imported, local, output], diagnostics: [])
exit 2 unless printer.emit(entry, false)?.mappings == "AAAA;AAAG;AACH"
var split = imported
split.span = span
assert printer.emit(model.Parsed(source: main, statements: [split, local], diagnostics: []), false) is Err(.InvalidSpan)
exit 3 unless linker.link(entry, {"./lib": library}) == "function id(n) { return n; }\nconst v = id(7);\nprint(v);"
exit 4 unless linker.link(library, {"./lib": entry}) == ""
