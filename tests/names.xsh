use src.checker.suggest
use src.core.locations
use src.core.model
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

print "name tests passed"
