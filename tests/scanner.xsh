use dev.scanner_oracle
use src.core.model
use src.parser.parser
use src.scanner.scanner

const raw = "'\\u{0000000}\\u{DFFF}\\u{10FFFF}\\u{1f600}'"
const malformed: Map[Str] = {
  "0x": "TS1125", "0b": "TS1177", "0o": "TS1178", "007": "TS1121", "08.5e2": "TS1489",
  "1e+": "TS1124", "0_1": "TS6188", "1_": "TS6188", "1__2": "TS6189", "0x_1": "TS6188",
  "0o7_": "TS6188", "0b1__0": "TS6189", "1._2": "TS6188", "1e_2": "TS6188",
  "1.2n": "TS1353", "3e2n": "TS1352",
}

pure scan(text: Str) -> scanner.Cursor {
  scanner.first(model.Source(id: model.FileId(7), name: "test.ts", text:))
}

let hashbang = scan("#!/usr/bin/env bun\r\n// @ts-ignore\nconst")
assert hashbang.kind == .Word and hashbang.text == "const" and hashbang.newline
assert hashbang.directives.len() == 1 and hashbang.diagnostics == []
let unicode_hashbang = scan("#!𐐀\u{2028}next")
assert unicode_hashbang.text == "next" and unicode_hashbang.start == 9 and unicode_hashbang.newline
let empty_hashbang = scan("#!anything")
assert empty_hashbang.kind == .End and empty_hashbang.start == 10 and ! empty_hashbang.newline
let late_hashbang = scan(" #!not-first")
assert late_hashbang.text == "#!" and late_hashbang.diagnostics[0].code == "TS18026"
assert late_hashbang.diagnostics[0].span == model.Span(start: 1, end: 3)
let bom_hashbang = scan("\u{feff}#!not-first")
assert bom_hashbang.text == "#!" and bom_hashbang.diagnostics[0].span == model.Span(start: 3, end: 5)
assert scanner.scan(scan("x #!late")).diagnostics[0].code == "TS18026"

for sign in ["+", "-"] {
  let operator = scan(sign + "=2")
  assert operator.kind == .Punctuation and operator.text == sign + "="
  assert operator.start == 0 and operator.end == 2 and scanner.scan(operator).text == "2"
  assert scan(sign + " =2").text == sign
  assert scan(sign + "/**/=2").text == sign
}

let mark = scan(">>>= // @ts-ignore\r\n /* α */ \\u0074ype 'bad\\xZ\\u9?'")
assert mark.text == ">" and mark.end == 1
let shift = scanner.re_scan_greater_than_token(mark)
assert shift.text == ">>>=" and shift.end == 4
let word = scanner.scan(shift)
assert word.newline and word.text == "type" and word.end - word.start == 9
assert word.directives == [model.Directive(.Ignore, model.Span(start: 5, end: 18))]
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
let unterminated_comment = scan("/*")
assert unterminated_comment.diagnostics[0].span == model.Span(start: 2, end: 2)
let unterminated_multiline_comment = scan("/*\nstill")
assert unterminated_multiline_comment.diagnostics[0].code == "TS1010" and unterminated_multiline_comment.diagnostics[0].span == model.Span(start: 8, end: 8)
assert scan("'bad\r").diagnostics[0].code == "TS1002"
let unterminated_quote = scan("\"abc\n")
assert unterminated_quote.diagnostics[0].code == "TS1002" and unterminated_quote.diagnostics[0].span == model.Span(start: 4, end: 4)
let trailing_escape = scan("\"a\\")
assert [d.code for d in trailing_escape.diagnostics] == ["TS1126", "TS1002"]
assert trailing_escape.diagnostics[0].span == model.Span(start: 3, end: 3)
assert scan("\"a\\\r\nb\"").diagnostics == []
assert scan("😀").end == 4
assert scan("\u{feff}变量").start == 3
assert scan("\u{85}x").start == 2 and scan("\u{200b}x").start == 3
let spaced_word = scan("a\u{85}b")
assert spaced_word.text == "a" and scanner.scan(spaced_word).text == "b"
assert scan("x\u{301}").end == 3
for name in ["𐐀x", "हिन्दी", "日本語", "العربية", "℘", "x·y", "a\u{200c}\u{200d}", "\u{2ebf0}", "\u{323af}"] {
  let token = scan(name + ";")
  assert token.kind == .Word and token.text == name and token.end == name.byte_len()
}
assert scan("\\u{10400}x\\u00B7").text == "𐐀x·"
for part in ["·", "\u{200c}", "\u{301}", "\u{e01ef}"] {
  assert scan(part).kind != .Word
  assert scan("x" + part).text == "x" + part
}
for excluded in ["\u{378}", "\u{3f6}", "\u{323b0}", "\u{e01f0}", "😀"] {
  assert scan(excluded).kind != .Word
  assert scan("x" + excluded).text == "x"
}
assert scan("a\\u00E9").text == "aé"
let mixed = scan(" \t\u{b}\u{c}$A0z_β\\u0031x9+")
assert mixed.text == "$A0z_β1x9" and ! mixed.newline
assert scanner.scan(mixed).text == "+"
let separated = scan("\r\n\t_0\u{a0}9")
assert separated.newline and separated.text == "_0"
assert scanner.scan(separated).text == "9"
let extended = scan("\\u{00000061}β\\u{30}\\u00e9;")
assert extended.text == "aβ0é" and extended.end == extended.source.text.byte_len() - 1
assert scanner.scan(extended).text == ";"
let digit_escape = scan("\\u{30}")
assert digit_escape.text == "u" and digit_escape.start == 1
assert digit_escape.diagnostics.len() == 1 and digit_escape.diagnostics[0].code == "TS1127"
assert digit_escape.diagnostics[0].message == "Invalid character."
assert digit_escape.diagnostics[0].span == model.Span(start: 0, end: 1)
for invalid in ["\\u{}", "\\u{ff", "\\u{d800}", "\\u{1f600}", "\\u{110000}", "\\u{é}", "\\u123"] {
  let rejected = scan(invalid)
  assert rejected.start == 1 and rejected.diagnostics.len() == 1, invalid
  assert rejected.diagnostics[0].code == "TS1127" and rejected.diagnostics[0].span == model.Span(start: 0, end: 1), invalid
  let prefix = scan("a" + invalid)
  assert prefix.text == "a" and prefix.diagnostics == [], invalid
}
let doubled = scan("\\\\===")
assert doubled.text == "=" and doubled.start == 2 and doubled.diagnostics.len() == 2
assert [d.span for d in doubled.diagnostics] == [model.Span(start: 0, end: 1), model.Span(start: 1, end: 2)]
let equals = scanner.scan(scan("x = ¿;"))
assert equals.text == "=" and equals.diagnostics == []
let stray = scanner.scan(equals)
assert stray.text == ";" and stray.start == 6 and stray.diagnostics.len() == 1
assert stray.diagnostics[0].code == "TS1127" and stray.diagnostics[0].span == model.Span(start: 4, end: 6)
let binary_file = scan("// x\n\u{fffd}")
assert binary_file.kind == .End and binary_file.start == binary_file.source.text.byte_len()
assert binary_file.diagnostics.len() == 1 and binary_file.diagnostics[0].code == "TS1490"
assert binary_file.diagnostics[0].message == "File appears to be binary."
assert binary_file.diagnostics[0].span == model.Span(start: 0, end: 0)
assert scan("'\u{fffd}'").diagnostics == []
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
assert block.newline and block.directives == [model.Directive(.Ignore, model.Span(start: 7, end: block.start - 1))]
assert scan("/// @ts-expect-error\nx").directives == [model.Directive(.ExpectError, model.Span(start: 0, end: 20))]
assert scan("// * @ts-ignore\nx").directives == []
assert scan("/* @ts-ignore\n */ x").directives == []

let slash = scan(" /[a/β]\\/x/gi+1")
let literal = scanner.re_scan_slash_token(slash)
assert literal.text == "/[a/β]\\/x/gi" and literal.diagnostics == []
assert scanner.scan(literal).text == "+" and scanner.scan(slash).text == "["
assert scanner.re_scan_slash_token(literal) == literal
assert scanner.re_scan_slash_token(scan("/[[]/;")).text == "/[[]/"
let broken = scanner.re_scan_slash_token(scan("/x\\\nnext"))
assert broken.text == "/x\\" and broken.diagnostics[0].code == "TS1161"
assert scanner.scan(broken).newline and scanner.scan(broken).text == "next"
assert scanner.re_scan_slash_token(scan("/a\u{2028}b/")).diagnostics == []

for decimal in ["0", "7", "123456789012345678901234567890"] {
  let token = scan(decimal + ")")
  assert token.kind == .Integer and token.text == decimal and token.diagnostics == []
}
for literal_text in [
  "0xA_b", "0XFn", "0o7_0n", "0O5", "0b10_01", "0B1n", "0n", "123n", "1_000", "1_2n",
  "0.", ".5", "1.2_3", "1.e+3", ".5E-1", "1_2.3_4e5_6",
] {
  let token = scan(literal_text + ")")
  assert token.kind == .Numeric and token.text == literal_text and token.diagnostics == [], literal_text
  assert scanner.scan(token).text == ")"
  let parsed = parser.parse(model.Source(id: model.FileId(7), name: "test.ts", text: "const x: number = f(" + literal_text + ");"))
  assert parsed.diagnostics == [] and parsed.statements.len() == 1, literal_text
  assert parsed.statements[0].kind is .ModuleStatement(_, _), literal_text
}
for {key: spelling, value: code} in malformed {
  let token = scan(spelling + ";")
  assert token.kind == .Numeric and token.text == spelling and token.diagnostics[0].code == code, spelling
  assert scanner.scan(token).text == ";"
}
let exponent = scan("1e+_")
assert [d.code for d in exponent.diagnostics] == ["TS6188", "TS1124"]
assert exponent.diagnostics[1].span == model.Span(start: 4, end: 4)
let adjacent = scan("123α\\u{62}1;")
assert adjacent.kind == .Numeric and adjacent.text == "123" and adjacent.diagnostics[0].code == "TS1351"
assert adjacent.diagnostics[0].span == model.Span(start: 3, end: 12)
assert scanner.scan(scanner.drain(adjacent)).text == "αb1"
assert scan("1..toString").text == "1."
assert scan(".name").text == "."
assert scan("0b2").end == 2 and scanner.scan(scan("0b2")).text == "2"
assert scan("1.2name").text == "1.2" and scanner.scan(scan("1.2name")).text == "name"
let template = scan(r"""`a${x}b${y}c`;""")
assert template.kind == .TemplateHead and template.text == r"""`a${"""
let expression = scanner.scan(template)
let close = scanner.scan(expression)
let middle = scanner.re_scan_template_token(close)
assert middle.kind == .TemplateMiddle and middle.text == r"""}b${"""
let tail = scanner.re_scan_template_token(scanner.scan(scanner.scan(middle)))
assert tail.kind == .TemplateTail and tail.text == "}c`"
assert scanner.scan(tail).text == ";"
assert scanner.re_scan_template_token(tail) == tail
assert scan(r"""`a\${b}\`c`""").kind == .NoSubstitutionTemplate
assert scan("`a\nβ`").text == "`a\nβ`"
let unterminated = scan("`abc")
assert unterminated.kind == .NoSubstitutionTemplate and unterminated.diagnostics[0].code == "TS1160"
assert unterminated.diagnostics[0].span == model.Span(start: 4, end: 4)
let broken_tail = scanner.re_scan_template_token(scan("}abc"))
assert broken_tail.kind == .TemplateTail and broken_tail.diagnostics[0].code == "TS1160"
assert broken_tail.diagnostics[0].span == model.Span(start: 4, end: 4)
let general_template = parser.parse(model.Source(id: model.FileId(7), name: "test.ts", text: "const x: string = `abc`;"))
assert general_template.diagnostics == [] and general_template.statements[0].kind is .ModuleStatement(false, _)
assert scanner.cook_template(template, tagged: false).value == "a"
assert scanner.cook_template(middle, tagged: true).value == "b"
assert scanner.cook_template(tail, tagged: false).value == "c"
assert scanner.cook_template(unterminated, tagged: true).value == null
assert scanner.cook_template(scan("`a\r\nb\rc\\\r\nd\\\u{2028}e`"), tagged: true).value == "a\nb\ncde"
assert scanner.cook_template(scan(r"""`\x41\u03b2\u{1F600}\uD83D\u{DE00}`"""), tagged: false).value == "Aβ😀😀"
assert scanner.cook_template(scan(r"""`\n\t\v\b\f\r\0\z\\\``"""), tagged: false).value == "\n\t\u{b}\u{8}\u{c}\r\u{0}z\\`"
let lone = scanner.cook_template(scan("`\\ud800`"), tagged: true)
assert lone.value == "\\ud800" and lone.diagnostics.is_empty()
let bad_tail = scanner.re_scan_template_token(scanner.scan(scanner.scan(scan(r"""`a${x}β\x1z\8`"""))))
assert scanner.cook_template(bad_tail, tagged: true) == scanner.TemplateValue(null, [])
let bad_value = scanner.cook_template(bad_tail, tagged: false)
assert bad_value.value == null and bad_value.diagnostics.len() == 2
assert bad_value.diagnostics[0].code == "TS1125" and bad_value.diagnostics[0].span == model.Span(start: 11, end: 11)
assert bad_value.diagnostics[1].code == "TS1488" and bad_value.diagnostics[1].span == model.Span(start: 12, end: 14)
let bad_octal = scanner.cook_template(scan("`\\477\\08`"), tagged: false)
assert bad_octal.diagnostics[0].code == "TS1487" and bad_octal.diagnostics[0].span == model.Span(start: 1, end: 4)
assert bad_octal.diagnostics[0].message == "Octal escape sequences are not allowed. Use the syntax '\\x27'."
assert bad_octal.diagnostics[1].span == model.Span(start: 5, end: 7)
let out_of_range = scanner.cook_template(scan("`\\u{110000}`"), tagged: false)
assert out_of_range.diagnostics[0].code == "TS1198" and out_of_range.diagnostics[0].span == model.Span(start: 4, end: 10)
assert scanner.cook_template(scan("`\\u{ab!`"), tagged: false).diagnostics[0].code == "TS1199"
assert scanner.cook_template(scan("`\\u{}`"), tagged: true) == scanner.TemplateValue(null, [])
assert scan("`a\\").diagnostics[0].code == "TS1126"
let prefix = scan(" \t\r\nAlpha12\\u0030β\\u{30} // @ts-ignore\n  'after'")
assert prefix.start == 4 and prefix.newline and prefix.text == "Alpha120β0"
let quoted = scanner.scan(prefix)
assert quoted.text == "'after'" and quoted.newline and quoted.directives.len() == 1
let trailing = scanner.scan(scan("abc  \r\n  "))
assert trailing.kind == .End and trailing.newline and trailing.start == 9 and trailing.end == 9
let invalid_suffix = scan("ab12\\u0021")
assert invalid_suffix.text == "ab12" and invalid_suffix.diagnostics == []
let lone_hash = scan("#\nexport {}")
assert lone_hash.kind == .Punctuation and lone_hash.text == "#" and lone_hash.diagnostics.len() == 1
assert lone_hash.diagnostics[0].code == "TS1127" and lone_hash.diagnostics[0].message == "Invalid character."
assert lone_hash.diagnostics[0].span == model.Span(start: 0, end: 1)
let private_hash = scan("#name")
assert private_hash.text == "#" and private_hash.diagnostics == []
let nul_word = scan("foo\u{0}+bar;")
assert nul_word.text == "foo" and nul_word.diagnostics == []
let nul_char = scanner.scan(nul_word)
assert nul_char.text == "\u{0}" and nul_char.diagnostics.len() == 1
assert nul_char.diagnostics[0].code == "TS1127" and nul_char.diagnostics[0].span == model.Span(start: 3, end: 4)
let invalid_char = scanner.scan(invalid_suffix)
assert invalid_char.text == "u0021" and invalid_char.start == 5
assert invalid_char.diagnostics.len() == 1 and invalid_char.diagnostics[0].code == "TS1127"
assert invalid_char.diagnostics[0].span == model.Span(start: 4, end: 5)

## The byte lookahead finds the token a full scan finds.
for gap in ["", " ", "\t\u{b}\u{c}", "\n", "\r\n", "\u{a0}", "\u{2028}", "\u{2029}", "\u{feff}", "/* c */", "// c\n", " /* a */ // b\n /* c */ "] {
  for next in ["", "=", "==", "===", "=>", ":", "(", "{", "[", ".5", "'s'", "β", "/"] {
    let named = scan("a" + gap + next)
    let after = scanner.scan(named)
    assert named.text == "a" or gap == "", gap + next
    continue when named.text != "a"
    assert scanner.next_offset(named) == after.start, gap + next
    assert scanner.assignment_follows(named) == (next == "="), gap + next
  }
}
## Freeze the real scanner transcript, including contextual re-scans, complete
## diagnostics and the saved Cursor, over the same Tinyspy files as the benchmark.
let oracle_files = p"tests/external/tinyspy/src".glob("**/*.ts")?
assert oracle_files.len() == 7
let transcripts = scanner_oracle.corpus(oracle_files)?
assert transcripts.len() == 12
assert scanner_oracle.trace(model.Source(id: model.FileId(99), name: "nested.ts", text: r"""`a${{x: 1}}b`""")) is Err(_)
let shifts = transcripts[0].observations
assert shifts[0].cursor == shifts[6].cursor and shifts[2].cursor == shifts[8].cursor
assert shifts[3].cursor.diagnostics.len() == 2 and shifts[4].cursor.diagnostics == []
assert shifts[3].cursor.context.function_depth == 1 and shifts[3].cursor.context.loop_labels == ["outer"]
assert shifts[3].cursor.context.block_depth == 1 and shifts[3].cursor.context.known == shifts[0].cursor.context.known
assert shifts[3].cursor.context.known["answer"].number == 42 and shifts[3].cursor.context.known["message"].text == "β"
## Non-default values survive all scanner transitions including drain and rewind.
for observation in shifts {
  let c = observation.cursor
  assert c.context.ambient_depth == 2 and c.context.namespace_body and c.context.default_classes == ["Example", "Other"]
  assert c.context.import_types == [model.ImportTypeSite("first", 1), model.ImportTypeSite("second", 3)]
  assert c.context.arrow_parameters and c.context.void_names == ["voidValue"] and c.context.void_callables == ["voidCall"]
  assert c.context.type_params == ["T"] and c.context.type_aliases == ["Alias"] and c.context.enum_names == ["Choice"]
  assert c.context.value_names == ["value"] and c.context.zero_functions == ["zero"]
  assert c.context.index_named_spans == [model.Span(start: 0, end: 1)] and c.context.index_named_names == ["key"]
  assert c.context.function_scope == [0, 7]
}
for transcript in transcripts[1..] {
  for observation in transcript.observations {
    let c = observation.cursor
    assert c.context.ambient_depth == 0 and !c.context.namespace_body and c.context.default_classes == [] and c.context.import_types == []
    assert !c.context.arrow_parameters and c.context.void_names == [] and c.context.void_callables == []
    assert c.context.type_params == [] and c.context.type_aliases == [] and c.context.enum_names == []
    assert c.context.value_names == [] and c.context.zero_functions == []
    assert c.context.index_named_spans == [] and c.context.index_named_names == []
    assert c.context.function_scope == [0]
  }
}
let slashes = transcripts[1].observations
assert slashes[0].cursor == slashes[3].cursor and slashes[1].cursor == slashes[5].cursor
assert slashes[2].cursor.text == "+" and slashes[4].cursor.text == "["
assert transcripts[3].observations[-1].cursor.diagnostics.len() == 4
## Campaign 7 introduced invalid bare hash and NUL diagnostics, not a new
## diagnostic for a legal private identifier prefix.
let invalid = transcripts[-1].observations
assert invalid[0].cursor.text == "#" and invalid[0].cursor.diagnostics.len() == 1
assert invalid[1].cursor.text == "#" and invalid[1].cursor.diagnostics == invalid[0].cursor.diagnostics
assert invalid[4].cursor.text == "\u{0}" and invalid[4].cursor.diagnostics.len() == 2
assert invalid[-1].cursor.diagnostics == [
  model.Diagnostic(category: .Syntax, code: "TS1127", message: "Invalid character.", file: model.FileId(11), span: model.Span(start: 0, end: 1)),
  model.Diagnostic(category: .Syntax, code: "TS1127", message: "Invalid character.", file: model.FileId(11), span: model.Span(start: 11, end: 12)),
]
let transcript_lines = collect {
  for transcript in transcripts {
    let lines = scanner_oracle.lines(transcript)?
    for line in lines { yield line }
  }
}
assert transcript_lines.len() == 2776
let digest = bytes.from_text(transcript_lines.join("\n") + "\n").sha256().hex()
assert digest == "198d0b9a4116a94f4f4b2cb8e98eb10b81fbe1dab4826533d0a1d436f1d4f16f"

## Fast-path word and punctuation tokens, trivia and peek agree with full scans.
const fast_samples = [
  "#!/usr/bin/env bun\r\n// @ts-ignore\nconst",
  "a + b += c ++ -- **= => ... ?. ??= >>>= |>",
  r"""x.y.z(1, 2.5, 0xff, 1_000, 1e3, 10n, .5) 's\x41' `t${a}`""",
  "αβγ δ \\u0061bc \\u0069f #priv #! /* c */ // d\nnext",
  "string unterminated\nnext \u{0} \u{fffd}binary",
]
for example in fast_samples {
  let source = model.Source(id: model.FileId(9), name: "fast.ts", text: example)
  var cursor = scanner.first(source)
  var steps = 0
  while steps < 60 {
    steps += 1
    let peeked = scanner.peek(cursor)
    let scanned = scanner.scan(cursor)
    assert peeked.kind == scanned.kind and peeked.text == scanned.text and peeked.newline == scanned.newline
    break when scanned.kind == .End
    cursor = scanned
  }
}
let plain_dot = scan(".")
assert plain_dot.kind == .Punctuation and plain_dot.text == "." and plain_dot.start == 0 and plain_dot.end == 1
let lead_dot = scan(".5")
assert lead_dot.kind == .Numeric and lead_dot.text == ".5"
let plus_equals = scan("+=")
assert plus_equals.kind == .Punctuation and plus_equals.text == "+=" and plus_equals.end == 2
assert scanner.scan(plus_equals).kind == .End
let first_x = scan("x\r\n\t α")
assert first_x.kind == .Word and first_x.text == "x" and ! first_x.newline
let spaced = scanner.scan(first_x)
assert spaced.kind == .Word and spaced.text == "α" and spaced.newline and spaced.start == 5
assert scanner.peek(scan("\u{feff}#!not-first")).text == "not"

print "scanner tests passed"
