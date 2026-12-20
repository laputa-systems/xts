use src.core.model
use src.scanner.scanner

const raw = "'\\u{0000000}\\u{DFFF}\\u{10FFFF}\\u{1f600}'"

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
let extended = scan("\\u{00000061}β\\u{30}\\u00e9;")
assert extended.text == "aβ0é" and extended.end == extended.source.text.byte_len() - 1
assert scanner.scan(extended).text == ";"
assert scan("\\u{30}").text == "\\"
for invalid in ["\\u{}", "\\u{ff", "\\u{d800}", "\\u{1f600}", "\\u{110000}", "\\u{é}", "\\u123"] {
  assert scan(invalid).text == "\\", invalid
  assert scan("a" + invalid).text == "a", invalid
}
assert scan(raw).diagnostics == [] and scan(raw).text == raw
assert scan("'\\u{}'").diagnostics[0].code == "TS1125"
let overflow = scan("'\\u{110000}'").diagnostics[0]
assert overflow.code == "TS1198" and overflow.span == model.Span(start: 4, end: 10)
assert scan("'\\u{FFFFFFFFFFFFFFFF}'").diagnostics[0].code == "TS1198"
assert scan("'\\u{abc?'").diagnostics[0].code == "TS1199"
let truncated = scan("'\\u{123")
assert [d.code for d in truncated.diagnostics] == ["TS1126", "TS1002"]
assert truncated.diagnostics[0].span == model.Span(start: 7, end: 7)

let block = scan("/* α\r\n * @ts-ignore */ x")
assert block.newline and block.directives == [model.Span(start: 7, end: block.start - 1)]
assert scan("/// @ts-expect-error\nx").directives.len() == 1
assert scan("// * @ts-ignore\nx").directives == []
assert scan("/* @ts-ignore\n */ x").directives == []

let slash = scan(" /[a/β]\\/x/gi+1")
let literal = scanner.re_scan_slash_token(slash)
assert literal.text == "/[a/β]\\/x/gi" and literal.diagnostics == []
assert scanner.scan(literal).text == "+" and scanner.scan(slash).text == "["
assert scanner.re_scan_slash_token(literal) == literal
assert scanner.re_scan_slash_token(scan("/[[]/;")).text == "/[[]/"
let broken = scanner.re_scan_slash_token(scan("/x\\\u{2028}next"))
assert broken.text == "/x\\" and broken.diagnostics[0].code == "TS1161"
assert scanner.scan(broken).newline and scanner.scan(broken).text == "next"
print "scanner tests passed"
