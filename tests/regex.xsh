use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.program

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "regex.ts", text:))
}

pure emitted(text: Str) -> Str {
  let result = printer.emit(parse(text), false)
  if let Ok(output) = result { output.code } else { "emit error" }
}

pure first_error(text: Str) -> model.Diagnostic {
  let found = parse(text).diagnostics
  let none = model.Diagnostic(category: .Internal, code: "none", message: "", file: model.FileId(0), span: model.Span(start: -1, end: -1))
  return none when found.is_empty()
  found[0]
}

## A slash where an operand is expected starts a regular expression, which prints as written, and a slash after an operand divides.
type Row = {source: Str, code: Str}
for row in [
  Row(source: "export const r = /a/;", code: "export const r = /a/;"),
  Row(source: "export function f() { /a/.test(x); }", code: "export function f() { /a/.test(x); }"),
  Row(source: "export function f() { return /a/; }", code: "export function f() { return /a/; }"),
  Row(source: "export function f() { return typeof /a/; }", code: "export function f() { return typeof /a/; }"),
  Row(source: "export function f() { return void /a/; }", code: "export function f() { return void /a/; }"),
  Row(source: "export function f() { return !/a/.test(x); }", code: "export function f() { return !/a/.test(x); }"),
  Row(source: "export function f() { return -/a/.lastIndex; }", code: "export function f() { return -/a/.lastIndex; }"),
  Row(source: "export const x = a ? /a/ : /b/;", code: "export const x = a ? /a/ : /b/;"),
  Row(source: "export const x = [/a/, /b/g];", code: "export const x = [/a/, /b/g];"),
  Row(source: "export const x = { k: /a/, m: /b/i };", code: "export const x = { k: /a/, m: /b/i };"),
  Row(source: "export const x = f(/a/g, /b/);", code: "export const x = f(/a/g, /b/);"),
  Row(source: "export const x = y / 2 / 3;", code: "export const x = y / 2 / 3;"),
  Row(source: "export let x = 1; x /= 2;", code: "export let x = 1;\nx /= 2;"),
  Row(source: "export let n = 1; export const x = n++ / 2;", code: "export let n = 1;\nexport const x = n++ / 2;"),
  Row(source: "export const x = a[0] / 2;", code: "export const x = a[0] / 2;"),
  Row(source: "export const x = f() / 2;", code: "export const x = f() / 2;"),
  Row(source: "export const x = (a) / 2;", code: "export const x = (a) / 2;"),
  Row(source: "export const x = /=/;", code: "export const x = /=/;"),
  Row(source: "export const x = /=a/g;", code: "export const x = /=a/g;"),
  Row(source: "export const x = /a/.exec(s)!;", code: "export const x = /a/.exec(s);"),
  Row(source: "export const x = new RegExp(/a/);", code: "export const x = new RegExp(/a/);"),
  Row(source: "export function f() { if (/a/.test(s)) { return 1; } return 2; }", code: "export function f() { if (/a/.test(s)) { return 1; } return 2; }"),
  Row(source: "export function f() { while (/a/.test(s)) { s = s.slice(1); } }", code: "export function f() { while (/a/.test(s)) { s = s.slice(1); } }"),
  Row(source: "export function f() { for (const m of s.match(/a/g)) { g(m); } }", code: "export function f() { for (const m of s.match(/a/g)) { g(m); } }"),
  Row(source: "export const f = (x = /a/) => x;", code: "export const f = (x = /a/) => x;"),
  Row(source: "export const x = /a/ ? 1 : 2;", code: "export const x = /a/ ? 1 : 2;"),
  Row(source: "export const x = /a/ as any;", code: "export const x = /a/;"),
  Row(source: "export const x = a < /a/;", code: "export const x = a < /a/;"),
  Row(source: "export const x = a ? /\\//: /b/;", code: "export const x = a ? /\\// : /b/;"),
  Row(source: "export const x = a / /b/;", code: "export const x = a / /b/;"),
  Row(source: "export const x = 1 / /a/.source;", code: "export const x = 1 / /a/.source;"),
  Row(source: "export const x = (/\\)/.test(s) ? 1 : 2);", code: "export const x = (/\\)/.test(s) ? 1 : 2);"),
  Row(source: "export const x = (/[(]/.test(s));", code: "export const x = (/[(]/.test(s));"),
  Row(source: "export const f = () => /a/;", code: "export const f = () => /a/;"),
  Row(source: "export const f = async () => /a/.test(await g());", code: "export const f = async () => /a/.test(await g());"),
  Row(source: "export const x = a || /a/;", code: "export const x = a || /a/;"),
  Row(source: "export const x = a ?? /a/;", code: "export const x = a ?? /a/;"),
  Row(source: "export const x = a && /a/.test(b);", code: "export const x = a && /a/.test(b);"),
  Row(source: "export function f() { switch (/a/.exec(s)) { case null: return 1; } }", code: "export function f() { switch (/a/.exec(s)) { case null: return 1; } }"),
  Row(source: "export function f() { throw /a/; }", code: "export function f() { throw /a/; }"),
  Row(source: "export const x = typeof /a/ === 'object';", code: "export const x = typeof /a/ === 'object';"),
  Row(source: "export const x = /a/.source.length;", code: "export const x = /a/.source.length;"),
  Row(source: "export const x = /[a-z]+/gi.test(s);", code: "export const x = /[a-z]+/gi.test(s);"),
  Row(source: "export const x = /\\//.test(s);", code: "export const x = /\\//.test(s);"),
  Row(source: "export const x = /(?<year>\\d{4})-(?<m>\\d\\d)/u.exec(s)?.groups;", code: "export const x = /(?<year>\\d{4})-(?<m>\\d\\d)/u.exec(s)?.groups;"),
  Row(source: "export const x = /^[\\w.+-]+@[\\w-]+\\.[\\w.-]+$/.test(s);", code: "export const x = /^[\\w.+-]+@[\\w-]+\\.[\\w.-]+$/.test(s);"),
  Row(source: "export const x = s.replace(/\\s+/g, ' ');", code: "export const x = s.replace(/\\s+/g, ' ');"),
  Row(source: "export const x = s.split(/\\r?\\n/);", code: "export const x = s.split(/\\r?\\n/);"),
  Row(source: "export function f() { return s.replace(/[&<>\"']/g, (c) => map[c]); }", code: "export function f() { return s.replace(/[&<>\"']/g, (c) => map[c]); }"),
  Row(source: "export const x = /\\p{L}+/u;", code: "export const x = /\\p{L}+/u;"),
  Row(source: "export const x = /[\\u4e00-\\u9fa5]/;", code: "export const x = /[\\u4e00-\\u9fa5]/;"),
  Row(source: "export const x = /(a)\\1/;", code: "export const x = /(a)\\1/;"),
  Row(source: "export const x = /a{2,3}?/;", code: "export const x = /a{2,3}?/;"),
  Row(source: "export const x = /(?:a|b)+/;", code: "export const x = /(?:a|b)+/;"),
  Row(source: "export const x = /\\bfoo\\b/i;", code: "export const x = /\\bfoo\\b/i;"),
  Row(source: "export const x = /[^\\s]*/y;", code: "export const x = /[^\\s]*/y;"),
  Row(source: "export const x = /./s;", code: "export const x = /./s;"),
  Row(source: "export const x = /./d;", code: "export const x = /./d;"),
  Row(source: "export const x = /a/\n;", code: "export const x = /a/;"),
  Row(source: "export default /a/;", code: "export default /a/;"),
  Row(source: "export const [m] = /a/.exec(s) ?? [];", code: "export const [m] = /a/.exec(s) ?? [];"),
  Row(source: "export class C { re = /a/g; static s = /b/; m() { return /c/.test(this.x); } }", code: "export class C { re = /a/g; static s = /b/; m() { return /c/.test(this.x); } }"),
  Row(source: "export const x = f(/a/, ...rest);", code: "export const x = f(/a/, ...rest);"),
  Row(source: "export const x = f<number>(/a/);", code: "export const x = f(/a/);"),
  Row(source: "export const x = a\n/ b / c;", code: "export const x = a / b / c;"),
  Row(source: "export const x = (1) / /a/.source;", code: "export const x = (1) / /a/.source;"),
  Row(source: "export {};\n/a/.test(x);", code: "/a/.test(x);\nexport {};"),
  Row(source: "export {};\n/=a/.test(x);", code: "/=a/.test(x);\nexport {};"),
  Row(source: "export {};\n/a/g.exec(s);\nexport const y = 1;", code: "/a/g.exec(s);\nexport const y = 1;"),
  Row(source: "export const z = 1;\n/a/.test(z);", code: "export const z = 1;\n/a/.test(z);"),
  Row(source: "/a/.test(z);\nexport {};", code: "/a/.test(z);\nexport {};"),
  Row(source: "export {};\nlet q = /a/;", code: "let q = /a/;\nexport {};"),
  Row(source: "export {};\nconst m = s.match(/(\\d+)/);", code: "const m = s.match(/(\\d+)/);\nexport {};"),
  Row(source: "export {};\nif (/a/.test(s)) { g(); }", code: "if (/a/.test(s)) { g(); }\nexport {};"),
  Row(source: "export {};\nfor (const m of s.matchAll(/a/g)) { g(m); }", code: "for (const m of s.matchAll(/a/g)) { g(m); }\nexport {};"),
] {
  assert emitted(row.source) == row.code, row.source
}

## Regular expressions found in the stuff, voxl and xts sources print unchanged and draw no diagnostic from Microsoft 7.1.2.
for literal in [
  "/^#/",
  "/a b/",
  "/[a ]/",
  "/\\u{0000041}/u",
  "/\\u{0010FFFF}/u",
  "/[\\u{00000041}]/u",
  "/\\u{0000000000000000041}/u",
  "/[\\u{0000000000000000000000000000041}-\\u{5a}]/u",
  "/\\u{10FFFF}/u",
  "/^([\\w.]+Exception|[\\w.]+Error):\\s*(.+)/",
  "/--ui-line:/u",
  "/\\/choose-many\\?projects=alpha&projects=gamma$/u",
  "/<main class=\"ui-main\" id=\"main\" tabindex=\"-1\">.*Body/su",
  "/^Threads:\\s+(\\d+)$/m",
  "/Saved = (TRUE|FALSE)/",
  "/target_tool_call_id: (\"(?:[^\"\\\\]|\\\\.)*\")/",
  "/timeout|timed out/i",
  "/Runtime context: your subagents\\.[^\"]*/",
  "/\\bapply_discount\\b/",
  "/\\[Image #(\\d+)\\]/g",
  "/(?:\\x1b\\[[0-9;]*m)+$/",
  "/Action property (\\w+) is violated/",
  "/ files? saved in \\S+\\/runs\\/\\S+/",
  "/^fx doctor  fx \\S+\\n\\n/",
  "/^\\s+\\^ /",
  "/shell-\\d+/g",
  "/stdio_write/",
  "/command not run|project instructions changed|\\bfailed\\b/i",
  "/(?:^|\\s)reasons=([^\\s]+)/",
  "/\"toolCallId\":\"trace_ok_(\\d+)\"/g",
  "/CONV_PARTIAL_REPLY.*turn_aborted/",
  "/^\\s*\\|.*\\|\\s*$/",
  "/<global-rules from=/g",
  "/^--- frame \\d+ .*---$/m",
  "/\\x1b\\[\\?6n/g",
  "/^fixed_fd_write$/",
  "/\\buntilStopped\\s+as\\b/",
  "/fx 1\\/2/",
  "/monitor null/i",
  "/provider to an auth-free connection then /s",
  "/alpha ?Z ?beta/",
  "/^\\x7f$/",
  "/event=committed .*removed_turns=1\\b/",
  "/status +failed/",
  "/^    2\\) Offline\\s+Ten minutes of downtime\\.$/",
  "/Stop\\s+-\\s+1\\s+continue\\s/",
  "/export_csv +The export_csv tool/",
  "/Explored \\d files/",
  "/\\S\\[notice\\]/",
  "/^  history line (\\d{5}) /",
] {
  let source = "export const r = " + literal + ";"
  assert emitted(source) == source, source
}

## The checker grammar reports on flags and pattern bodies match Microsoft 7.1.2 in code and start position.
type Rejection = {source: Str, code: Str, column: Int}
for row in [
  Rejection(source: "export const r = /(/;", code: "TS1005", column: 20),
  Rejection(source: "export const r = /(/u;", code: "TS1005", column: 20),
  Rejection(source: "export const r = /\\x/;", code: "TS1125", column: 21),
  Rejection(source: "export const r = /\\x/u;", code: "TS1125", column: 21),
  Rejection(source: "export const r = /\\u{41/u;", code: "TS1126", column: 24),
  Rejection(source: "export const r = /\\u{110000}/u;", code: "TS1198", column: 22),
  Rejection(source: "export const r = /\\u{00110000}/u;", code: "TS1198", column: 22),
  Rejection(source: "export const r = /\\u{FFFFFFFFFFFFFFFFFFFF}/u;", code: "TS1198", column: 22),
  Rejection(source: "export const r = /\\00/;", code: "TS1487", column: 19),
  Rejection(source: "export const r = /\\00/u;", code: "TS1487", column: 19),
  Rejection(source: "export const r = /(?x:a)/;", code: "TS1499", column: 21),
  Rejection(source: "export const r = /(?x:a)/u;", code: "TS1499", column: 21),
  Rejection(source: "export const r = /(?ii:a)/;", code: "TS1500", column: 22),
  Rejection(source: "export const r = /(?ii:a)/u;", code: "TS1500", column: 22),
  Rejection(source: "export const r = /(?-:a)/;", code: "TS1504", column: 21),
  Rejection(source: "export const r = /(?-:a)/u;", code: "TS1504", column: 21),
  Rejection(source: "export const r = /a{,3}/u;", code: "TS1505", column: 21),
  Rejection(source: "export const r = /<{3,1}/u;", code: "TS1506", column: 21),
  Rejection(source: "export const r = /--~{3,1}]/;", code: "TS1506", column: 23),
  Rejection(source: "export const r = /+/;", code: "TS1507", column: 19),
  Rejection(source: "export const r = /+/u;", code: "TS1507", column: 19),
  Rejection(source: "export const r = /{/u;", code: "TS1508", column: 19),
  Rejection(source: "export const r = /a)/;", code: "TS1508", column: 20),
  Rejection(source: "export const r = /(?g:a)/;", code: "TS1509", column: 21),
  Rejection(source: "export const r = /(?g:a)/u;", code: "TS1509", column: 21),
  Rejection(source: "export const r = /\\k/u;", code: "TS1510", column: 19),
  Rejection(source: "export const r = /\\k\\p{Lu}(?</;", code: "TS1510", column: 19),
  Rejection(source: "export const r = /\\q/v;", code: "TS1511", column: 19),
  Rejection(source: "export const r = /\\c/u;", code: "TS1512", column: 19),
  Rejection(source: "export const r = /\\k</;", code: "TS1514", column: 22),
  Rejection(source: "export const r = /\\k</u;", code: "TS1514", column: 22),
  Rejection(source: "export const r = /(?<n>a)(?<n>b)/;", code: "TS1515", column: 29),
  Rejection(source: "export const r = /(?<n>a)(?<n>b)/u;", code: "TS1515", column: 29),
  Rejection(source: "export const r = /[\\d-z]/u;", code: "TS1516", column: 20),
  Rejection(source: "export const r = /[z-a]/;", code: "TS1517", column: 20),
  Rejection(source: "export const r = /[z-a]/u;", code: "TS1517", column: 20),
  Rejection(source: "export const r = /\\p{=a}/u;", code: "TS1523", column: 22),
  Rejection(source: "export const r = /\\p{Foo=Bar}/u;", code: "TS1524", column: 22),
  Rejection(source: "export const r = /\\p{Script=}/u;", code: "TS1525", column: 29),
  Rejection(source: "export const r = /\\p{Script=Foo}/u;", code: "TS1526", column: 29),
  Rejection(source: "export const r = /\\p{}/u;", code: "TS1527", column: 22),
  Rejection(source: "export const r = /\\p{RGI_Emoji}/u;", code: "TS1528", column: 22),
  Rejection(source: "export const r = /\\p{Foo}/u;", code: "TS1529", column: 22),
  Rejection(source: "export const r = /\\p{}/;", code: "TS1530", column: 19),
  Rejection(source: "export const r = /\\p/u;", code: "TS1531", column: 19),
  Rejection(source: "export const r = /\\k<n>/;", code: "TS1532", column: 22),
  Rejection(source: "export const r = /\\k<n>/u;", code: "TS1532", column: 22),
  Rejection(source: "export const r = /(a)\\2/;", code: "TS1533", column: 23),
  Rejection(source: "export const r = /(a)\\2/u;", code: "TS1533", column: 23),
  Rejection(source: "export const r = /\\1/;", code: "TS1534", column: 20),
  Rejection(source: "export const r = /\\1/u;", code: "TS1534", column: 20),
  Rejection(source: "export const r = /\\-/u;", code: "TS1535", column: 19),
  Rejection(source: "export const r = /[\\1]/;", code: "TS1536", column: 20),
  Rejection(source: "export const r = /[\\1]/u;", code: "TS1536", column: 20),
  Rejection(source: "export const r = /[\\8]/;", code: "TS1537", column: 20),
  Rejection(source: "export const r = /[\\8]/u;", code: "TS1537", column: 20),
  Rejection(source: "export const r = /\\u{/;", code: "TS1538", column: 19),
  Rejection(source: "export const r = /a/x;", code: "TS1499", column: 21),
  Rejection(source: "export const r = /a/gg;", code: "TS1500", column: 22),
  Rejection(source: "export const r = /a/uv;", code: "TS1502", column: 22),
  Rejection(source: "export const r = /a/vu;", code: "TS1502", column: 22),
  Rejection(source: "export const r = /a/gix;", code: "TS1499", column: 23),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert failure.category == .Semantic and parse(row.source).statements.is_empty() and emitted(row.source) == "emit error", row.source
}

## Messages carry their arguments.
let backreference = first_error("export const r = /(a)\\2/;")
assert backreference.message == "This backreference refers to a group that does not exist. There are only 1 capturing groups in this regular expression."
assert first_error("export const r = /{/u;").message == "Unexpected '{'. Did you mean to escape it with backslash?"
assert first_error("export const r = /[\\1]/;").message == "Octal escape sequences and backreferences are not allowed in a character class. If this was intended as an escape sequence, use the syntax '\\x01' instead."
assert first_error("export const r = /(?<n>a)\\k<m>/;").message == "There is no capturing group named 'm' in this regular expression."

## An unterminated literal is a syntax error at the slash, ahead of any checker report.
for source in ["export const r = /a;", "export const r = /[a/;", "export const r = /a\\/;", "export const r = /;", "export const r = /a\nb/;", "export const r = /(/;\nexport const s = /b"] {
  let failure = first_error(source)
  assert failure.code == "TS1161", source
}
assert first_error("export const r = /a;").category == .Syntax and first_error("export const r = /a;").span.start == 17

## The validator decides character classes under the v flag, escaped group names and non-BMP ranges without the u flag.
for source in [
  "export const r = /[a]/v;",
  "export const r = /[[a]--[b]]/v;",
  "export const r = /[\\q{ab}]/v;",
  "export const r = /[\\p{L}--[a-z]]/v;",
  "export const r = /[?&]/v;",
  "export const r = /(?<\\u0061>a)/;",
] {
  assert parse(source).diagnostics.is_empty(), source
  assert emitted(source) == source, source
}
for row in [
  Rejection(source: "export const r = /[😀-😁]/;", code: "TS1517", column: 20),
  Rejection(source: "export const r = /[^\\q{xy}b]/v;", code: "TS1518", column: 21),
  Rejection(source: "export const r = /(?<\\u0030>a)/;", code: "TS1514", column: 22),
] {
  let failure = first_error(row.source)
  assert failure.code == row.code and failure.span.start == row.column - 1, row.source
  assert failure.category == .Semantic and emitted(row.source) == "emit error", row.source
}

## Checking, linking and bundling do not decide expressions: each reports Unsupported.
let config = p"tests/project/tsconfig.json".read_text()?
for text in ["export const r = /a/g", "declare const s: string\nexport const x = /a/.test(s)"] {
  for operation in [program.Check, program.CheckedEmit, program.Bundle, program.CheckedBundle] {
    let result = program.compile({"main.ts": text, "tsconfig.json": config, "ambient.d.ts": ""}, operation)
    assert result.artifacts.is_empty() and result.bundle == "", text
    assert result.diagnostics[0].category == .Unsupported, text
  }
}

## Patterns with thousands of named groups and references parse in linear time.
var groups = ""
var references = ""
for index in range(1500) {
  groups += f"(?<n{index}>a)"
  references += f"\\k<n{index}>"
}
assert emitted(f"export const r = /{groups}{references}/;") == f"export const r = /{groups}{references}/;"

print "regex tests passed"
