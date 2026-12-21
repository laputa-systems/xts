use src.core.model
use src.emit.printer

const expected_lines = [0, 0, 1, 2, 3]
const expected_columns = [0, 2, 0, 0, 0]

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
