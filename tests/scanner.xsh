use src.core.model
use src.scanner.scanner

pure scan(text: Str) -> scanner.Cursor {
  scanner.first(model.Source(id: model.FileId(7), name: "test.ts", text:))
}

let mark = scan(">>>= // @ts-ignore\r\n /* α */ \\u0074ype 'bad\\xZ\\u9?'")
assert mark.text == ">" and mark.end == 1
let shift = scanner.re_scan_greater_than_token(mark)
assert shift.text == ">>>=" and shift.end == 4
let word = scanner.scan(shift)
assert word.newline and word.text == "type" and word.end - word.start == 9
assert word.directives == [model.Span(start: 5, end: 18)]
let bad = scanner.scan(word)
assert bad.diagnostics.len() == 2
assert bad.diagnostics[0].code == "TS1125" and bad.diagnostics[0].span.end < bad.diagnostics[1].span.end
let drained = scanner.drain(bad)
assert scanner.scan(drained).diagnostics == [] and drained.directives == word.directives
assert mark.diagnostics == [] and mark.directives == []
let second = scanner.scan(mark)
assert second.start == 1 and second.text == ">"
assert scanner.scan(scanner.re_scan_greater_than_token(mark)) == word
assert scanner.scan(scan("a/*\u{2029}*/b")).newline
assert ! scanner.scan(scan("a/* */b")).newline
assert scan("/*").diagnostics[0].code == "TS1010"
assert scan("'bad\r").diagnostics[0].code == "TS1002"
assert scan("\"a\\\r\nb\"").diagnostics == []
assert scan("😀").end == 4
assert scan("\u{feff}变量").start == 3
assert scan("x\u{301}").end == 3
assert scan("a\\u00E9").text == "aé"
print "scanner tests passed"
