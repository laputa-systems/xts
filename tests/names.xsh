use src.checker.suggest
use src.core.locations
use src.core.model
use src.parser.parser
use src.project.exports
use src.project.program

pure report(text: Str, diagnostics: List[model.Diagnostic]) -> List[Str] {
  collect {
    for item in diagnostics {
      let at = locations.locate(text, item.span) ?? locations.origin
      yield f"{at.line + 1}:{at.column + 1}: {item.code} {item.message}"
    }
  }
}

pure check_source(source: Str) -> List[Str] {
  var files: Map[Str] = {"main.ts": source}
  report(source, program.compile(files, .Check).diagnostics)
}

pure check_with_print(source: Str) -> List[Str] {
  var files: Map[Str] = {"main.ts": source, "ambient.d.ts": "declare function print(x: number): void;"}
  report(source, program.compile(files, .Check).diagnostics)
}

assert suggest.closest("cuont", ["count"]) == "count"
assert suggest.closest("Cuont", ["Count"]) == "Count"
assert suggest.closest("strng", ["string"]) == "string"
assert suggest.closest("ab", ["AB"]) == "AB"
assert suggest.closest("ab", ["ac"]) == null
assert suggest.closest("abcdefgh", ["abcdefghijkl"]) == null
assert suggest.closest("abcde", ["abzde", "abfde"]) == "abfde"
assert suggest.closest("count", ["count"]) == null
assert suggest.closest("", ["count"]) == null

type Row = {name: Str, source: Str, expected: List[Str]}
for row in [
  Row(name: "unresolved value", source: "export const x = missing;\n", expected: ["1:18: TS2304 Cannot find name 'missing'."]),
  Row(name: "unresolved type", source: "export const x: Missing = 1;\n", expected: ["1:17: TS2304 Cannot find name 'Missing'."]),
  Row(name: "value typo", source: "const count = 1;\nexport const x = cuont;\n", expected: ["2:18: TS2552 Cannot find name 'cuont'. Did you mean 'count'?"]),
  Row(name: "type typo", source: "type Count = number;\nexport const x: Cuont = 1;\n", expected: ["2:17: TS2552 Cannot find name 'Cuont'. Did you mean 'Count'?"]),
  Row(name: "local const missing", source: "const x = missing;\n", expected: ["1:11: TS2304 Cannot find name 'missing'."]),
  Row(name: "local const typo", source: "const count = 1;\nconst x = cuont;\n", expected: ["2:11: TS2552 Cannot find name 'cuont'. Did you mean 'count'?"]),
  Row(name: "local export missing", source: "export { value };\n", expected: ["1:10: TS2304 Cannot find name 'value'."]),
] {
  assert check_source(row.source) == row.expected, row.name
}

for row in [
  Row(name: "print argument typo", source: "const count = 1;\nprint(cuont);\n", expected: ["2:7: TS2552 Cannot find name 'cuont'. Did you mean 'count'?"]),
  Row(name: "print argument unresolved", source: "const result = 1;\nprint(other);\n", expected: ["2:7: TS2304 Cannot find name 'other'."]),
  Row(name: "print argument present", source: "const count = 1;\nprint(count);\n", expected: []),
] {
  assert check_with_print(row.source) == row.expected, row.name
}


type TypeFile = {name: Str, text: Str}
type TypeCase = {name: Str, files: List[TypeFile], expected: List[Str]}

pure type_only_report(files: List[TypeFile]) -> List[Str] {
  var parsed: Map[model.Parsed] = {}
  var texts: Map[Str] = {}
  var at = 0
  for file in files {
    let {name, text, ..} = file
    texts[name] = text
    parsed[name] = parser.parse(model.Source(id: model.FileId(at), name:, text:), checking: true)
    at += 1
  }
  let diagnostics = exports.type_only_diagnostics(exports.Project(parsed, whole: true))
  collect {
    for item in diagnostics {
      let text = texts.get(item.unit) ?? ""
      let at_pos = locations.locate(text, model.Span(start: item.start, end: item.start + 1)) ?? locations.origin
      yield f"{item.unit}@{item.start} {at_pos.line + 1}:{at_pos.column + 1}: {item.code} {item.message}"
    }
  }
}

for row in [
  TypeCase(name: "named type import value use", files: [TypeFile(name: "b.ts", text: "export const A = 1;\n"), TypeFile(name: "main.ts", text: "import type { A } from \"./b\";\nA;\n")], expected: ["main.ts@30 2:1: TS1361 'A' cannot be used as a value because it was imported using 'import type'."]),
  TypeCase(name: "inline type specifier", files: [TypeFile(name: "b.ts", text: "export const A = 1;\n"), TypeFile(name: "main.ts", text: "import { type A } from \"./b\";\nA;\n")], expected: ["main.ts@30 2:1: TS1361 'A' cannot be used as a value because it was imported using 'import type'."]),
  TypeCase(name: "default type import new and shorthand", files: [TypeFile(name: "b.ts", text: "export default class A {}\n"), TypeFile(name: "main.ts", text: "import type A from \"./b\";\nnew A();\nlet b = { A };\n")], expected: ["main.ts@30 2:5: TS1361 'A' cannot be used as a value because it was imported using 'import type'.", "main.ts@45 3:11: TS1361 'A' cannot be used as a value because it was imported using 'import type'."]),
  TypeCase(name: "namespace type import member", files: [TypeFile(name: "b.ts", text: "export const Value = 1;\n"), TypeFile(name: "main.ts", text: "import type * as ns from \"./b\";\nns.Value;\n")], expected: ["main.ts@32 2:1: TS1361 'ns' cannot be used as a value because it was imported using 'import type'."]),
  TypeCase(name: "type import equals", files: [TypeFile(name: "b.ts", text: "export const A = 1;\n"), TypeFile(name: "main.ts", text: "import type X = require(\"./b\");\nX.A;\n")], expected: ["main.ts@32 2:1: TS1361 'X' cannot be used as a value because it was imported using 'import type'."]),
  TypeCase(name: "import type equals identifier named type", files: [TypeFile(name: "b.ts", text: "class B {}\nexport = B;\n"), TypeFile(name: "main.ts", text: "import type = require(\"./b\");\nvoid type;\n")], expected: []),
  TypeCase(name: "export type chain", files: [TypeFile(name: "a.ts", text: "export class A {}\n"), TypeFile(name: "b.ts", text: "export type { A } from \"./a\";\n"), TypeFile(name: "main.ts", text: "import { A } from \"./b\";\nnew A();\n")], expected: ["main.ts@29 2:5: TS1362 'A' cannot be used as a value because it was exported using 'export type'."]),
  TypeCase(name: "export type star and namespace", files: [TypeFile(name: "a.ts", text: "export class A {}\n"), TypeFile(name: "b.ts", text: "export type * from \"./a\";\nexport type * as ns from \"./a\";\n"), TypeFile(name: "main.ts", text: "import { A, ns } from \"./b\";\nA;\nns.A;\n")], expected: ["main.ts@29 2:1: TS1362 'A' cannot be used as a value because it was exported using 'export type'.", "main.ts@32 3:1: TS1362 'ns' cannot be used as a value because it was exported using 'export type'."]),
  TypeCase(name: "value wins over type star", files: [TypeFile(name: "a.ts", text: "export class A {}\n"), TypeFile(name: "b.ts", text: "export type * from \"./a\";\nexport { A } from \"./a\";\n"), TypeFile(name: "main.ts", text: "import { A } from \"./b\";\nnew A();\n")], expected: []),
  TypeCase(name: "plain star wins over type star", files: [TypeFile(name: "a.ts", text: "export class A {}\n"), TypeFile(name: "b.ts", text: "export type * from \"./a\";\nexport * from \"./a\";\n"), TypeFile(name: "main.ts", text: "import { A } from \"./b\";\nnew A();\n")], expected: []),
  TypeCase(name: "export type star then plain star chain", files: [TypeFile(name: "a.ts", text: "export class A {}\n"), TypeFile(name: "b.ts", text: "export type * from \"./a\";\n"), TypeFile(name: "c.ts", text: "export * from \"./b\";\n"), TypeFile(name: "main.ts", text: "import { A } from \"./c\";\nlet x: A = new A();\n")], expected: ["main.ts@40 2:16: TS1362 'A' cannot be used as a value because it was exported using 'export type'."]),
  TypeCase(name: "local re-export of type import", files: [TypeFile(name: "b.ts", text: "export const A = 1;\n"), TypeFile(name: "mid.ts", text: "import type { A } from \"./b\";\nexport { A as Z };\n"), TypeFile(name: "main.ts", text: "import { Z } from \"./mid\";\nZ;\n")], expected: ["main.ts@27 2:1: TS1361 'Z' cannot be used as a value because it was imported using 'import type'."]),
  TypeCase(name: "default export of type import", files: [TypeFile(name: "a.ts", text: "export class A {}\n"), TypeFile(name: "b.ts", text: "import type * as types from \"./a\";\nexport default types;\n"), TypeFile(name: "main.ts", text: "import types from \"./b\";\nnew types.A();\n")], expected: ["main.ts@29 2:5: TS1361 'types' cannot be used as a value because it was imported using 'import type'."]),
  TypeCase(name: "export equals of type import", files: [TypeFile(name: "a.ts", text: "export class A {}\n"), TypeFile(name: "b.ts", text: "import type * as types from \"./a\";\nexport = types;\n"), TypeFile(name: "main.ts", text: "import * as types from \"./b\";\nnew types.A();\n")], expected: ["main.ts@34 2:5: TS1361 'types' cannot be used as a value because it was imported using 'import type'."]),
  TypeCase(name: "declaration initializer and class uses", files: [TypeFile(name: "b.ts", text: "export class A {}\n"), TypeFile(name: "main.ts", text: "import type { A } from \"./b\";\nlet x: A = new A();\nconst o = { [A]: 0 };\nclass C extends A {}\nclass D { [A]() {} }\n")], expected: ["main.ts@45 2:16: TS1361 'A' cannot be used as a value because it was imported using 'import type'.", "main.ts@63 3:14: TS1361 'A' cannot be used as a value because it was imported using 'import type'.", "main.ts@88 4:17: TS1361 'A' cannot be used as a value because it was imported using 'import type'.", "main.ts@104 5:12: TS1361 'A' cannot be used as a value because it was imported using 'import type'."]),
  TypeCase(name: "object shorthand and computed keys", files: [TypeFile(name: "b.ts", text: "export const A = 1;\n"), TypeFile(name: "main.ts", text: "import type { A } from \"./b\";\nconst o = { A };\nconst p = { A: 1 };\nconst q = { [A]: 0 };\n")], expected: ["main.ts@42 2:13: TS1361 'A' cannot be used as a value because it was imported using 'import type'.", "main.ts@80 4:14: TS1361 'A' cannot be used as a value because it was imported using 'import type'."]),
  TypeCase(name: "typeof value and type query", files: [TypeFile(name: "b.ts", text: "export const A = 1;\n"), TypeFile(name: "main.ts", text: "import type { A } from \"./b\";\nlet x = typeof A;\ntype T = typeof A;\n")], expected: ["main.ts@45 2:16: TS1361 'A' cannot be used as a value because it was imported using 'import type'."]),
  TypeCase(name: "type positions and abstract computed names", files: [TypeFile(name: "b.ts", text: "export const A = 1;\n"), TypeFile(name: "main.ts", text: "import type { A } from \"./b\";\nlet x: A;\ntype T = A;\ninterface Q extends A { [A]: any; }\ntype L = { [A]: any };\nabstract class F { abstract [A](): void; }\nclass G { declare [A]: any; }\ndeclare class H { [A]: any; }\n")], expected: []),
  TypeCase(name: "local value shadow", files: [TypeFile(name: "b.ts", text: "export const A = 1;\n"), TypeFile(name: "main.ts", text: "import type { A } from \"./b\";\nconst A = 2;\nA;\n")], expected: []),
  TypeCase(name: "normal import shadowed by local value", files: [TypeFile(name: "a.ts", text: "export class A {}\n"), TypeFile(name: "b.ts", text: "export type { A } from \"./a\";\n"), TypeFile(name: "main.ts", text: "import { A } from \"./b\";\nconst A = 1;\nA;\n")], expected: []),
  TypeCase(name: "unresolved named and default type imports", files: [TypeFile(name: "main.ts", text: "import type { A } from \"./missing\";\nA;\nimport type B from \"./missing\";\nB;\n")], expected: ["main.ts@36 2:1: TS1361 'A' cannot be used as a value because it was imported using 'import type'."]),
  TypeCase(name: "namespace import of type-only module", files: [TypeFile(name: "values.ts", text: "export const c = 10;\n"), TypeFile(name: "types.ts", text: "export type * from \"./values\";\n"), TypeFile(name: "main.ts", text: "import * as types from \"./types\";\ntypes.c;\nconsole.log(types.c);\n")], expected: []),
  TypeCase(name: "declaration file skipped", files: [TypeFile(name: "b.ts", text: "export const A = 1;\n"), TypeFile(name: "main.d.ts", text: "import type { A } from \"./b\";\nA;\n")], expected: []),
  TypeCase(name: "export type alias declaration is not alias taint", files: [TypeFile(name: "b.ts", text: "export type A = number;\n"), TypeFile(name: "main.ts", text: "import { A } from \"./b\";\nnew A();\n")], expected: []),
  TypeCase(name: "type star does not taint real declaration", files: [TypeFile(name: "a.ts", text: "export class A {}\n"), TypeFile(name: "b.ts", text: "export type * from \"./a\";\nexport class A {}\n"), TypeFile(name: "main.ts", text: "import { A } from \"./b\";\nnew A();\n")], expected: []),
  TypeCase(name: "reexport and default export of local type import", files: [TypeFile(name: "b.ts", text: "export const A = 1;\n"), TypeFile(name: "main.ts", text: "import type { A } from \"./b\";\nexport { A };\nexport default A;\n")], expected: []),
  TypeCase(name: "property access and key not alias", files: [TypeFile(name: "b.ts", text: "export const A = 1;\n"), TypeFile(name: "main.ts", text: "import type { A } from \"./b\";\nconst o = { A: 1, A() {} };\nconst p = value.A;\n")], expected: []),
  TypeCase(name: "nested object and spread", files: [TypeFile(name: "b.ts", text: "export const A = 1;\n"), TypeFile(name: "main.ts", text: "import type { A } from \"./b\";\nconst o = { x: { A }, ...A };\n")], expected: ["main.ts@47 2:18: TS1361 'A' cannot be used as a value because it was imported using 'import type'.", "main.ts@55 2:26: TS1361 'A' cannot be used as a value because it was imported using 'import type'."]),
] {
  assert type_only_report(row.files) == row.expected, row.name
}

pure typings_case_report(files: List[TypeFile]) -> List[Str] {
  var parsed: Map[model.Parsed] = {}
  var texts: Map[Str] = {}
  var at = 0
  for file in files {
    let {name, text, ..} = file
    texts[name] = text
    parsed[name] = parser.parse(model.Source(id: model.FileId(at), name:, text:), checking: true)
    at += 1
  }
  let diagnostics = exports.typings_casing_diagnostics(exports.Project(parsed, whole: true))
  collect {
    for item in diagnostics {
      let text = texts.get(item.unit) ?? ""
      let at_pos = locations.locate(text, model.Span(start: item.start, end: item.start + 1)) ?? locations.origin
      yield f"{item.unit}@{item.start} {at_pos.line + 1}:{at_pos.column + 1}: {item.code} {item.message}"
    }
  }
}

let jquery_file = TypeFile(name: "node_modules/@types/jquery/index.d.ts", text: "declare var $: { x: any };\n")
for row in [
  TypeCase(name: "types reference casing mismatch", files: [TypeFile(name: "a.ts", text: "/// <reference types=\"JqUeRy\" />\n$.x;\n"), jquery_file], expected: ["a.ts@22 1:23: TS1149 File name 'JqUeRy' differs from already included file name 'jquery' only in casing."]),
  TypeCase(name: "types reference exact casing", files: [TypeFile(name: "a.ts", text: "/// <reference types=\"jquery\" />\n"), jquery_file], expected: []),
  TypeCase(name: "types reference single quotes", files: [TypeFile(name: "a.ts", text: "/// <reference types='JQuery'/>\n"), jquery_file], expected: ["a.ts@22 1:23: TS1149 File name 'JQuery' differs from already included file name 'jquery' only in casing."]),
  TypeCase(name: "types reference unresolved package", files: [TypeFile(name: "a.ts", text: "/// <reference types=\"JqUeRy\" />\n")], expected: []),
  TypeCase(name: "path reference is not a types reference", files: [TypeFile(name: "a.ts", text: "/// <reference path=\"JqUeRy\" />\n"), jquery_file], expected: []),
  TypeCase(name: "lib reference is not checked", files: [TypeFile(name: "a.ts", text: "/// <reference lib=\"es5\" />\n"), jquery_file], expected: []),
  TypeCase(name: "nested node modules near file", files: [TypeFile(name: "src/a.ts", text: "/// <reference types=\"JqUeRy\" />\n"), TypeFile(name: "src/node_modules/@types/jquery/index.d.ts", text: "declare var $: { x: any };\n")], expected: ["src/a.ts@22 1:23: TS1149 File name 'JqUeRy' differs from already included file name 'jquery' only in casing."]),
  TypeCase(name: "second directive reports its own start", files: [TypeFile(name: "a.ts", text: "/// <reference lib=\"es5\" />\n/// <reference types=\"JqUeRy\" />\n"), jquery_file], expected: ["a.ts@50 2:23: TS1149 File name 'JqUeRy' differs from already included file name 'jquery' only in casing."]),
  TypeCase(name: "directive after code is not leading", files: [TypeFile(name: "a.ts", text: "const x = 1;\n/// <reference types=\"JqUeRy\" />\n"), jquery_file], expected: []),
  TypeCase(name: "scoped and unknown specifiers stay quiet", files: [TypeFile(name: "a.ts", text: "/// <reference types=\"@Scope/JQuery\" />\n/// <reference types=\"./jquery\" />\n"), jquery_file], expected: []),
  TypeCase(name: "block comment then directive", files: [TypeFile(name: "a.ts", text: "/* header */\n/// <reference types=\"JQUERY\" />\n"), jquery_file], expected: ["a.ts@35 2:23: TS1149 File name 'JQUERY' differs from already included file name 'jquery' only in casing."]),
] {
  assert typings_case_report(row.files) == row.expected, row.name
}

pure import_type_report(files: List[TypeFile]) -> List[Str] {
  var parsed: Map[model.Parsed] = {}
  var texts: Map[Str] = {}
  var at = 0
  for file in files {
    let {name, text, ..} = file
    texts[name] = text
    parsed[name] = parser.parse(model.Source(id: model.FileId(at), name:, text:), checking: true)
    at += 1
  }
  let diagnostics = exports.import_type_diagnostics(exports.Project(parsed, whole: true))
  collect {
    for item in diagnostics {
      let text = texts.get(item.unit) ?? ""
      let at_pos = locations.locate(text, model.Span(start: item.start, end: item.start + 1)) ?? locations.origin
      yield f"{item.unit}@{item.start} {at_pos.line + 1}:{at_pos.column + 1}: {item.code} {item.message}"
    }
  }
}

var default_message = "TS1340 Module './test' does not refer to a type, but is used as a type here. Did you mean 'typeof import('./test')'?"
var import_main = TypeFile(name: "main.ts", text: "export const a: import(\"./test\") = null;\n")
for row in [
  TypeCase(name: "import type target named interface", files: [import_main, TypeFile(name: "test.ts", text: "export interface T { value: string }\n")], expected: ["main.ts@16 1:17: " + default_message]),
  TypeCase(name: "import type target named const", files: [import_main, TypeFile(name: "test.ts", text: "export const v = 1;\n")], expected: ["main.ts@16 1:17: " + default_message]),
  TypeCase(name: "import type target default class", files: [import_main, TypeFile(name: "test.ts", text: "export default class T {}\n")], expected: ["main.ts@16 1:17: " + default_message]),
  TypeCase(name: "import type target export equals interface", files: [import_main, TypeFile(name: "test.ts", text: "interface P {}\nexport = P;\n")], expected: []),
  TypeCase(name: "import type target export equals class", files: [import_main, TypeFile(name: "test.ts", text: "class P {}\nexport = P;\n")], expected: []),
  TypeCase(name: "import type target export equals enum", files: [import_main, TypeFile(name: "test.ts", text: "enum P { A }\nexport = P;\n")], expected: []),
  TypeCase(name: "import type target export equals alias", files: [import_main, TypeFile(name: "test.ts", text: "type P = number;\nexport = P;\n")], expected: []),
  TypeCase(name: "import type target export equals merged interface", files: [import_main, TypeFile(name: "test.ts", text: "interface P {}\nconst P = 1;\nexport = P;\n")], expected: []),
  TypeCase(name: "import type target export equals merged namespace", files: [import_main, TypeFile(name: "test.ts", text: "namespace P { export const x = 1; }\ninterface P {}\nexport = P;\n")], expected: []),
  TypeCase(name: "import type target export equals namespace", files: [import_main, TypeFile(name: "test.ts", text: "namespace P { export const x = 1; }\nexport = P;\n")], expected: ["main.ts@16 1:17: " + default_message]),
  TypeCase(name: "import type target export equals const", files: [import_main, TypeFile(name: "test.ts", text: "const P = 1;\nexport = P;\n")], expected: ["main.ts@16 1:17: " + default_message]),
  TypeCase(name: "import type target export equals function", files: [import_main, TypeFile(name: "test.ts", text: "function P(): void {}\nexport = P;\n")], expected: ["main.ts@16 1:17: " + default_message]),
  TypeCase(name: "import type target script", files: [import_main, TypeFile(name: "test.ts", text: "const P = 1;\n")], expected: []),
  TypeCase(name: "import type target unresolved", files: [import_main], expected: []),
  TypeCase(name: "import type typeof query", files: [TypeFile(name: "main.ts", text: "export const a: typeof import(\"./test\") = null;\n"), TypeFile(name: "test.ts", text: "export interface T {}\n")], expected: []),
  TypeCase(name: "import type qualified", files: [TypeFile(name: "main.ts", text: "export const a: import(\"./test\").T = null;\n"), TypeFile(name: "test.ts", text: "export interface T {}\n")], expected: []),
  TypeCase(name: "import type declaration importer", files: [TypeFile(name: "main.d.ts", text: "export const a: import(\"./test\");\n"), TypeFile(name: "test.ts", text: "export interface T {}\n")], expected: []),
  TypeCase(name: "import type two sites", files: [TypeFile(name: "main.ts", text: "export const a: import(\"./a\") = null;\nexport const b: import(\"./b\") = null;\n"), TypeFile(name: "a.ts", text: "export const a = 1;\n"), TypeFile(name: "b.ts", text: "export const b = 1;\n")], expected: [
    "main.ts@16 1:17: TS1340 Module './a' does not refer to a type, but is used as a type here. Did you mean 'typeof import('./a')'?",
    "main.ts@54 2:17: TS1340 Module './b' does not refer to a type, but is used as a type here. Did you mean 'typeof import('./b')'?",
  ]),
] {
  assert import_type_report(row.files) == row.expected, row.name
}

print "name tests passed"
