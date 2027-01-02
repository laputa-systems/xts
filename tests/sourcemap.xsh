use src.build.modules
use src.core.model
use src.emit.printer
use src.emit.sourcemap
use src.parser.parser
use src.project.library
use src.project.linking

const expected_lines = [0, 0, 1, 2, 3]
const expected_columns = [0, 2, 0, 0, 0]

const linked_files: Map[Str] = {
  "src/index.ts": "import { helper } from './util';\nexport const value = helper();\n",
  "src/util.ts": "export function helper() { return 1; }\nexport const unused = 2;\n",
}

const wrapped_files: Map[Str] = {
  "src/index.ts": "import { a } from './a';\nimport { b } from './b';\nexport const z = a + b;\n",
  "src/a.ts": "const h = 1;\nexport const a = h;\n",
  "src/b.ts": "const h = 2;\nexport const b = h;\n",
}

const template_files: Map[Str] = {
  "src/index.ts": "import { render } from './view';\nconsole.log(render());\n",
  "src/view.ts": "export function render() { return `a\nb`; }\n",
}

pure decode(segment: Str) -> List[Int] {
  let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  var value = 0
  var factor = 1
  var i = 0
  let values = collect {
    while i < segment.byte_len() {
      let byte = segment.byte_at(i) ?? -1
      i += 1
      var digit = 0
      while digit < 64 and alphabet.byte_at(digit) != byte { digit += 1 }
      return [] when digit == 64
      value += digit % 32 * factor
      if digit < 32 {
        var signed = value / 2
        if value % 2 == 1 { signed = 0 - signed }
        yield signed
        value = 0
        factor = 1
      } else {
        factor *= 32
      }
    }
  }
  return [] when factor != 1
  values
}

let source = model.Source(id: model.FileId(0), name: "map.ts", text: "😀x\r\ny\rz\nq")
let statements = [
  model.Statement(kind: .Print, span: model.Span(start: 0, end: 4), name: "x", annotation: "", value: "", specifier: ""),
  model.Statement(kind: .Print, span: model.Span(start: 4, end: 5), name: "x", annotation: "", value: "", specifier: ""),
  model.Statement(kind: .Print, span: model.Span(start: 7, end: 8), name: "x", annotation: "", value: "", specifier: ""),
  model.Statement(kind: .Print, span: model.Span(start: 9, end: 10), name: "x", annotation: "", value: "", specifier: ""),
  model.Statement(kind: .Print, span: model.Span(start: 11, end: 12), name: "x", annotation: "", value: "", specifier: ""),
]
let file = model.Parsed(source:, statements:, diagnostics: [])
let segments = printer.emit(file, false)?.mappings.split(";")
exit 1 unless segments.len() == 6 and segments[0] == "AAAA"
var line = 0
var column = 0
var i = 0
while i + 1 < segments.len() {
  let fields = decode(segments[i + 1])
  exit 2 unless fields.len() == 4 and fields[0] == 0 and fields[1] == 0
  line += fields[2]
  column += fields[3]
  exit 3 unless line == expected_lines[i] and column == expected_columns[i]
  i += 1
}
let invalid = model.Statement(kind: .Print, span: model.Span(start: 1, end: 2), name: "x", annotation: "", value: "", specifier: "")
exit 4 unless printer.emit(model.Parsed(source:, statements: [invalid], diagnostics: []), false) is Err(.InvalidSpan)
let blank = printer.emit(model.Parsed(source:, statements: [], diagnostics: []), false)?
exit 5 unless blank.code == "\"use strict\";" and blank.mappings == "AAAA"

type Spot = {source: Int, line: Int, column: Int}
type MapFile = {version: Int, file: Str, sources: List[Str], names: List[Str], mappings: Str}

# Resolve every generated line of a map to an absolute source slot, line and column; an unmapped line is source -1.
pure resolve(mappings: Str) -> List[Spot] {
  var slot = 0
  var row = 0
  var col = 0
  collect {
    for segment in mappings.split(";") {
      let fields = decode(segment)
      if fields.is_empty() {
        yield Spot(source: -1, line: -1, column: -1)
      } else {
        slot += fields[1]
        row += fields[2]
        col += fields[3]
        yield Spot(source: slot, line: row, column: col)
      }
    }
  }
}

let mixed: List[sourcemap.Placement?] = [null, sourcemap.Placement(source: 1, line: 3, column: 2), null, sourcemap.Placement(source: 0, line: 1, column: 0)]
assert resolve(sourcemap.encode(mixed)) == [
  Spot(source: -1, line: -1, column: -1),
  Spot(source: 1, line: 3, column: 2),
  Spot(source: -1, line: -1, column: -1),
  Spot(source: 0, line: 1, column: 0),
]
assert sourcemap.relative("/a/b/src", "/a/b/src/index.ts") == "index.ts"
assert sourcemap.relative("/a/b/dist", "/a/b/src/index.ts") == "../src/index.ts"
assert sourcemap.relative("/a/b", "/a/b") == "."
assert sourcemap.trailer("index.js") == "//# sourceMappingURL=index.js.map"

let document = json.decode(sourcemap.document(file: "out.js", sources: ["src/in.ts"], mappings: "AAAA")?)?.require(MapFile)?
assert document.version == 3 and document.file == "out.js" and document.sources == ["src/in.ts"]
assert document.names == [] and document.mappings == "AAAA"

## A linked ESM bundle maps each module's statements and leaves its generated export clause unmapped.
let linked = library.bundle(linking.discover(linked_files, "src/index.ts"), "src/index.ts", .Esm)
assert linked.diagnostics.is_empty() and linked.units.len() == 1
assert linked.units[0].sources == ["src/util.ts", "src/index.ts"]
assert linked.units[0].output.code == "function helper() { return 1; }\nconst unused = 2;\nexport const value = helper();"
assert resolve(linked.units[0].output.mappings) == [
  Spot(source: 0, line: 0, column: 0),
  Spot(source: 0, line: 1, column: 0),
  Spot(source: 1, line: 1, column: 0),
]

## A module wrapped because top-level names clash maps its statements inside the wrapper, and the wrapper lines are unmapped.
let wrapped = library.bundle(linking.discover(wrapped_files, "src/index.ts"), "src/index.ts", .Esm)
assert wrapped.diagnostics.is_empty()
assert wrapped.units[0].sources == ["src/a.ts", "src/b.ts", "src/index.ts"]
assert wrapped.units[0].output.code == "const h = 1;\nconst a = h;\nconst { b } = (() => {\nconst h = 2;\nconst b = h;\nreturn { b };\n})();\nexport const z = a + b;"
assert resolve(wrapped.units[0].output.mappings) == [
  Spot(source: 0, line: 0, column: 0),
  Spot(source: 0, line: 1, column: 0),
  Spot(source: -1, line: -1, column: -1),
  Spot(source: 1, line: 0, column: 0),
  Spot(source: 1, line: 1, column: 0),
  Spot(source: -1, line: -1, column: -1),
  Spot(source: -1, line: -1, column: -1),
  Spot(source: 2, line: 2, column: 0),
]

## A multi-line template in a linked module keeps one mapping per generated line.
let template_bundle = library.bundle(linking.discover(template_files, "src/index.ts"), "src/index.ts", .Esm)
assert template_bundle.diagnostics.is_empty()
assert template_bundle.units[0].sources == ["src/view.ts", "src/index.ts"]
assert template_bundle.units[0].output.code == "function render() { return `a\nb`; }\nconsole.log(render());\nexport {};"
assert resolve(template_bundle.units[0].output.mappings) == [
  Spot(source: 0, line: 0, column: 0),
  Spot(source: 0, line: 1, column: 0),
  Spot(source: 1, line: 1, column: 0),
  Spot(source: -1, line: -1, column: -1),
]

## An iife bundle maps its module statements and leaves the wrapper unmapped.
let iife = library.bundle(
  linking.discover({"src/index.ts": "import { x } from './lib';\nconsole.log(x);\n", "src/lib.ts": "export const x = 1;\n"}, "src/index.ts"),
  "src/index.ts",
  .Iife,
)
assert iife.diagnostics.is_empty()
assert iife.units[0].sources == ["src/lib.ts", "src/index.ts"]
assert iife.units[0].output.code == "(() => {\nconst x = 1;\nconsole.log(x);\n})();"
assert resolve(iife.units[0].output.mappings) == [
  Spot(source: -1, line: -1, column: -1),
  Spot(source: 0, line: 0, column: 0),
  Spot(source: 1, line: 1, column: 0),
  Spot(source: -1, line: -1, column: -1),
]

## The integer module linker maps its generated lines to the declarations and effects that produced them.
let mod_main = parser.parse(model.Source(id: model.FileId(0), name: "main.ts", text: "import { same } from './left';\nprint(same);\n"))
let mod_left = parser.parse(model.Source(id: model.FileId(1), name: "left.ts", text: "export const same = 32;\n"))
var mod_edges: Map[Str] = {}
mod_edges[modules.edge_key("main.ts", "./left")] = "left.ts"
let linked_modules = modules.bundle([mod_main, mod_left], mod_edges)
assert linked_modules.status == .Linked
assert linked_modules.code == "const m1_0 = 32;\nprint(m1_0);\n"
assert linked_modules.sources == ["main.ts", "left.ts"]
assert resolve(linked_modules.mappings) == [
  Spot(source: 1, line: 0, column: 0),
  Spot(source: 0, line: 1, column: 0),
]
assert modules.link([], "main").mappings == "" and modules.link([], "main").sources == []
