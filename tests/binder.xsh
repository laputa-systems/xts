use src.checker.binder
use src.core.locations
use src.core.model
use src.parser.parser
use src.project.program

pure parse(source: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "main.ts", text: source))
}

pure shift_span(span: model.Span, delta: Int) -> model.Span {
  model.Span(start: span.start + delta, end: span.end + delta)
}

pure shift_kind(kind: model.Kind, delta: Int) -> model.Kind {
  if let .Constant(call) = kind {
    return .Constant(model.Call(shift_span(call.site, delta), call.targets, call.argument))
  }
  if let .ExportInteger(span) = kind { return .ExportInteger(shift_span(span, delta)) }
  if let .ExportString(span) = kind { return .ExportString(shift_span(span, delta)) }
  if let .Import(site) = kind {
    return .Import(model.ImportSite(member: shift_span(site.member, delta), local: shift_span(site.local, delta)))
  }
  kind
}

pure joined_text(lines: List[Str]) -> Str {
  var text = ""
  for line in lines { text += line + "\n" }
  text
}

pure combined(lines: List[Str]) -> model.Parsed {
  var statements: List[model.Statement] = []
  var offset = 0
  for line in lines {
    let parsed = parse(line)
    assert parsed.diagnostics.is_empty(), line
    for stmt in parsed.statements {
      statements += [
        model.Statement(
          kind: shift_kind(stmt.kind, offset),
          span: shift_span(stmt.span, offset),
          name: stmt.name,
          annotation: stmt.annotation,
          value: stmt.value,
          specifier: stmt.specifier,
          attributes: stmt.attributes,
          single_quoted: stmt.single_quoted,
          trailing: stmt.trailing,
          phase: stmt.phase,
        ),
      ]
    }
    offset += line.byte_len() + 1
  }
  let source = model.Source(id: model.FileId(0), name: "main.ts", text: joined_text(lines))
  model.Parsed(source:, statements:, diagnostics: [])
}

pure report(text: Str, diagnostics: List[model.Diagnostic]) -> List[Str] {
  collect {
    for item in diagnostics {
      let at = locations.locate(text, item.span) ?? locations.origin
      yield f"{at.line + 1}:{at.column + 1}: {item.code} {item.message}"
    }
  }
}

pure binder_report(source: Str) -> List[Str] {
  let parsed = parse(source)
  assert parsed.diagnostics.is_empty(), source
  report(source, binder.bind(parsed).diagnostics)
}

pure split_report(lines: List[Str]) -> List[Str] {
  joined_text(lines) |> report(_, binder.bind(combined(lines)).diagnostics)
}

pure program_report(source: Str) -> List[Str] {
  var files: Map[Str] = {"main.ts": source}
  report(source, program.compile(files, .Check).diagnostics)
}

type Row = {name: Str, source: Str, expected: List[Str]}
for row in [
  Row(name: "const duplicate", source: "const a = 1;\nconst a = 2;\n", expected: ["1:7: TS2451 Cannot redeclare block-scoped variable 'a'.", "2:7: TS2451 Cannot redeclare block-scoped variable 'a'."]),
  Row(name: "export const duplicate", source: "export const a = 1;\nexport const a = 2;\n", expected: ["1:14: TS2451 Cannot redeclare block-scoped variable 'a'.", "2:14: TS2451 Cannot redeclare block-scoped variable 'a'."]),
  Row(name: "export let duplicate", source: "export let a = 1;\nexport let a = 2;\n", expected: ["1:12: TS2451 Cannot redeclare block-scoped variable 'a'.", "2:12: TS2451 Cannot redeclare block-scoped variable 'a'."]),
  Row(name: "export const and let", source: "export const a = 1;\nexport let a = 2;\n", expected: ["1:14: TS2451 Cannot redeclare block-scoped variable 'a'.", "2:12: TS2451 Cannot redeclare block-scoped variable 'a'."]),
  Row(name: "export then local", source: "export const a = 1;\nconst a = 2;\n", expected: ["1:14: TS2395 Individual declarations in merged declaration 'a' must be all exported or all local.", "2:7: TS2395 Individual declarations in merged declaration 'a' must be all exported or all local."]),
  Row(name: "local then export", source: "const a = 1;\nexport const a = 2;\n", expected: ["1:7: TS2451 Cannot redeclare block-scoped variable 'a'.", "2:14: TS2451 Cannot redeclare block-scoped variable 'a'."]),
  Row(name: "class duplicate", source: "class C {}\nclass C {}\n", expected: ["1:7: TS2300 Duplicate identifier 'C'.", "2:7: TS2300 Duplicate identifier 'C'."]),
  Row(name: "const then class", source: "const C = 1;\nclass C {}\n", expected: ["1:7: TS2451 Cannot redeclare block-scoped variable 'C'.", "2:7: TS2451 Cannot redeclare block-scoped variable 'C'."]),
  Row(name: "class then const", source: "class C {}\nconst C = 1;\n", expected: ["1:7: TS2300 Duplicate identifier 'C'.", "2:7: TS2300 Duplicate identifier 'C'."]),
  Row(name: "type duplicate", source: "type T = number;\ntype T = string;\n", expected: ["1:6: TS2300 Duplicate identifier 'T'.", "2:6: TS2300 Duplicate identifier 'T'."]),
  Row(name: "type and interface", source: "type T = number;\ninterface T { x: number }\n", expected: ["1:6: TS2300 Duplicate identifier 'T'.", "2:11: TS2300 Duplicate identifier 'T'."]),
  Row(name: "interface and type", source: "interface T { x: number }\ntype T = number;\n", expected: ["1:11: TS2300 Duplicate identifier 'T'.", "2:6: TS2300 Duplicate identifier 'T'."]),
  Row(name: "type and class", source: "type T = number;\nclass T {}\n", expected: ["1:6: TS2300 Duplicate identifier 'T'.", "2:7: TS2300 Duplicate identifier 'T'."]),
  Row(name: "namespace and const", source: "namespace N { export const a = 1; }\nconst N = 1;\n", expected: ["1:11: TS2300 Duplicate identifier 'N'.", "2:7: TS2300 Duplicate identifier 'N'."]),
  Row(name: "const and namespace", source: "const N = 1;\nnamespace N { export const a = 1; }\n", expected: ["1:7: TS2451 Cannot redeclare block-scoped variable 'N'.", "2:11: TS2451 Cannot redeclare block-scoped variable 'N'."]),
  Row(name: "same import duplicate", source: "import { first as item, second as item } from './lib';\n", expected: ["1:19: TS2300 Duplicate identifier 'item'.", "1:35: TS2300 Duplicate identifier 'item'."]),
  Row(name: "cross import duplicate", source: "import { first as item } from './lib';\nimport { second as item } from './lib';\n", expected: ["1:19: TS2300 Duplicate identifier 'item'.", "2:20: TS2300 Duplicate identifier 'item'."]),
  Row(name: "import then two consts", source: "import { value as x } from './lib';\nconst x = 1;\nconst x = 2;\n", expected: ["1:19: TS2451 Cannot redeclare block-scoped variable 'x'.", "2:7: TS2451 Cannot redeclare block-scoped variable 'x'.", "3:7: TS2451 Cannot redeclare block-scoped variable 'x'."]),
  Row(name: "const after two imports", source: "import { value as x } from './lib';\nimport { other as x } from './lib';\nconst x = 1;\n", expected: ["1:19: TS2300 Duplicate identifier 'x'.", "2:19: TS2300 Duplicate identifier 'x'."]),
  Row(name: "export function duplicate", source: "export function f() {}\nexport function f() {}\n", expected: ["1:17: TS2323 Cannot redeclare exported variable 'f'.", "1:17: TS2393 Duplicate function implementation.", "2:17: TS2323 Cannot redeclare exported variable 'f'.", "2:17: TS2393 Duplicate function implementation."]),
  Row(name: "class field duplicate", source: "class C { x = 1; x = 2; }\n", expected: ["1:11: TS2300 Duplicate identifier 'x'.", "1:18: TS2300 Duplicate identifier 'x'."]),
  Row(name: "class method duplicate", source: "class C { m() {} m() {} }\n", expected: ["1:11: TS2393 Duplicate function implementation.", "1:18: TS2393 Duplicate function implementation."]),
  Row(name: "class getter duplicate", source: "class C { get x() { return 1; } get x() { return 2; } }\n", expected: ["1:15: TS2300 Duplicate identifier 'x'.", "1:37: TS2300 Duplicate identifier 'x'."]),
  Row(name: "class field and getter", source: "class C { x = 1; get x() { return 2; } }\n", expected: ["1:11: TS2300 Duplicate identifier 'x'.", "1:22: TS2300 Duplicate identifier 'x'."]),
  Row(name: "class field and method", source: "class C { x = 1; x() {} }\n", expected: ["1:11: TS2300 Duplicate identifier 'x'.", "1:18: TS2300 Duplicate identifier 'x'."]),
] {
  assert binder_report(row.source) == row.expected, row.name
}

type Split = {name: Str, lines: List[Str], expected: List[Str]}
for row in [
  Split(name: "let duplicate", lines: ["let a = 1;", "let a = 2;"], expected: ["1:5: TS2451 Cannot redeclare block-scoped variable 'a'.", "2:5: TS2451 Cannot redeclare block-scoped variable 'a'."]),
  Split(name: "var and let", lines: ["var a = 1;", "let a = 2;"], expected: ["1:5: TS2300 Duplicate identifier 'a'.", "2:5: TS2300 Duplicate identifier 'a'."]),
  Split(name: "let and var", lines: ["let a = 1;", "var a = 2;"], expected: ["1:5: TS2451 Cannot redeclare block-scoped variable 'a'.", "2:5: TS2451 Cannot redeclare block-scoped variable 'a'."]),
  Split(name: "let var let", lines: ["let a = 1;", "var a = 2;", "let a = 3;"], expected: ["1:5: TS2451 Cannot redeclare block-scoped variable 'a'.", "2:5: TS2451 Cannot redeclare block-scoped variable 'a'.", "3:5: TS2451 Cannot redeclare block-scoped variable 'a'."]),
  Split(name: "var let var", lines: ["var a = 1;", "let a = 2;", "var a = 3;"], expected: ["1:5: TS2300 Duplicate identifier 'a'.", "2:5: TS2300 Duplicate identifier 'a'."]),
  Split(name: "function and let", lines: ["function f() {}", "let f = 1;"], expected: ["1:10: TS2300 Duplicate identifier 'f'.", "2:5: TS2300 Duplicate identifier 'f'."]),
  Split(name: "let and function", lines: ["let f = 1;", "function f() {}"], expected: ["1:5: TS2300 Duplicate identifier 'f'.", "2:10: TS2300 Duplicate identifier 'f'."]),
  Split(name: "function duplicate", lines: ["function f() {}", "function f() {}"], expected: ["1:10: TS2393 Duplicate function implementation.", "2:10: TS2393 Duplicate function implementation."]),
  Split(name: "function and const", lines: ["function f() {}", "const f = 1;"], expected: ["1:10: TS2300 Duplicate identifier 'f'.", "2:7: TS2300 Duplicate identifier 'f'."]),
  Split(name: "const and let", lines: ["const a = 1;", "let a = 2;"], expected: ["1:7: TS2451 Cannot redeclare block-scoped variable 'a'.", "2:5: TS2451 Cannot redeclare block-scoped variable 'a'."]),
  Split(name: "var var merge", lines: ["var a = 1;", "var a = 2;"], expected: []),
  Split(name: "enum and const", lines: ["enum E { A }", "const E = 1;"], expected: ["1:6: TS2567 Enum declarations can only merge with namespace or other enum declarations.", "2:7: TS2567 Enum declarations can only merge with namespace or other enum declarations."]),
  Split(name: "const and enum", lines: ["const E = 1;", "enum E { A }"], expected: ["1:7: TS2567 Enum declarations can only merge with namespace or other enum declarations.", "2:6: TS2567 Enum declarations can only merge with namespace or other enum declarations."]),
] {
  assert split_report(row.lines) == row.expected, row.name
}

type Accepted = {name: Str, source: Str}
for row in [
  Accepted(name: "var merge", source: "var a = 1;\nvar a = 2;\n"),
  Accepted(name: "interface merge", source: "interface A { x: number }\ninterface A { y: string }\n"),
  Accepted(name: "class interface merge", source: "class C {}\ninterface C { x: number }\n"),
  Accepted(name: "interface class merge", source: "interface C { x: number }\nclass C {}\n"),
  Accepted(name: "type and const", source: "type T = number;\nconst T = 1;\n"),
  Accepted(name: "interface and let", source: "interface A { x: number }\nlet A = 1;\n"),
  Accepted(name: "empty namespace and let", source: "namespace N {}\nlet N = 1;\n"),
  Accepted(name: "namespace merge", source: "namespace N { export const a = 1; }\nnamespace N { export const b = 2; }\n"),
  Accepted(name: "enum merge", source: "enum E { A = 1 }\nenum E { B = 2 }\n"),
  Accepted(name: "import and interface", source: "import { value as x } from './lib';\ninterface x { value: number }\n"),
  Accepted(name: "getter and setter", source: "class C { get x() { return 1; } set x(v) {} }\n"),
  Accepted(name: "static and instance", source: "class C { x = 1; static x = 2; }\n"),
  Accepted(name: "field and method names", source: "class C { x = 1; m() {} }\n"),
] {
  assert binder_report(row.source).is_empty(), row.name
}

type ProgramCase = {name: Str, source: Str, expected: List[Str]}
for row in [
  ProgramCase(name: "program class field duplicate", source: "class C { x = 1; x = 2; }\n", expected: ["1:11: TS2300 Duplicate identifier 'x'.", "1:18: TS2300 Duplicate identifier 'x'."]),
  ProgramCase(name: "program type duplicate", source: "type T = number;\ntype T = string;\n", expected: ["1:6: TS2300 Duplicate identifier 'T'.", "2:6: TS2300 Duplicate identifier 'T'."]),
  ProgramCase(name: "program class duplicate", source: "class C {}\nclass C {}\n", expected: ["1:7: TS2300 Duplicate identifier 'C'.", "2:7: TS2300 Duplicate identifier 'C'."]),
  ProgramCase(name: "program const then class", source: "const C = 1;\nclass C {}\n", expected: ["1:7: TS2451 Cannot redeclare block-scoped variable 'C'.", "2:7: TS2451 Cannot redeclare block-scoped variable 'C'."]),
  ProgramCase(name: "program class then const", source: "class C {}\nconst C = 1;\n", expected: ["1:7: TS2300 Duplicate identifier 'C'.", "2:7: TS2300 Duplicate identifier 'C'."]),
  ProgramCase(name: "program export local collide", source: "export const a = 1;\nconst a = 2;\n", expected: ["1:14: TS2395 Individual declarations in merged declaration 'a' must be all exported or all local.", "2:7: TS2395 Individual declarations in merged declaration 'a' must be all exported or all local."]),
] {
  assert program_report(row.source) == row.expected, row.name
}

for source in [
  "type T = Missing;\ntype T = string;\n",
] {
  var files: Map[Str] = {"main.ts": source}
  let result = program.compile(files, .Check)
  assert result.diagnostics.len() == 1 and result.diagnostics[0].category == .Unsupported, source
}

for row in [
  ProgramCase(name: "program class typed field duplicate", source: "class C { x: number = 'a'; x = 2; }\n", expected: ["1:11: TS2300 Duplicate identifier 'x'.", "1:28: TS2300 Duplicate identifier 'x'."]),
  ProgramCase(name: "program class method duplicate", source: "class C { m() {} m() {} }\n", expected: ["1:11: TS2393 Duplicate function implementation.", "1:18: TS2393 Duplicate function implementation."]),
] {
  assert program_report(row.source) == row.expected, row.name
}

print "binder tests passed"
