## Emit every TypeScript unit of a corpus case with the native frontend, one JSON row per case.
use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.exports

type CorpusUnit = {name: Str, kind: Str}
type Case = {id: Str, units: List[CorpusUnit]}
type Row = {name: Str, code: Str, start: Int, output: Str?, message: Str = ""}

guard args.len() == 3 else {
  print "usage: xsh dev/corpus/candidate.xsh -- WORK FIRST COUNT"
  exit 2
}
let work = args[0]
let first = args[1] as Int
let count = args[2] as Int
let entries = fp"{work}/cases.json".read_text()?
let cases = json.decode(entries)?.require(List[Case])?
for at in range(first, first + count) {
  let entry = cases[at]
  var parsed: Map[model.Parsed] = {}
  let unreadable: List[Str] = collect {
    for index in range(entry.units.len()) {
      let unit = entry.units[index]
      continue when unit.kind not in ["source", "jsx", "declaration"]
      if let Ok(text) = fp"{work}/cases/{entry.id}/src/{unit.name}".read_text() {
        parsed[unit.name] = parser.parse(model.Source(id: model.FileId(index), name: unit.name, text:), checking: true)
      } else {
        yield unit.name
      }
    }
  }
  let project = exports.Project(parsed, whole: true)
  let rows: List[Row] = collect {
    for unit in entry.units {
      if unit.name in unreadable { yield Row(name: unit.name, code: "unreadable", start: 0, output: null) }
      continue unless unit.name in parsed
      let file = parsed[unit.name]
      if !file.diagnostics.is_empty() {
        yield Row(name: unit.name, code: file.diagnostics[0].code, start: file.diagnostics[0].span.start, output: null, message: file.diagnostics[0].message)
      } else if unit.kind == "declaration" {
        yield Row(name: unit.name, code: "", start: 0, output: null)
      } else if let Ok(output) = printer.emit(file, false, exports.proven_bindings(project, file)) {
        if file.checks.is_empty() {
          yield Row(name: unit.name, code: "", start: 0, output: output.code)
        } else {
          yield Row(name: unit.name, code: file.checks[0].code, start: file.checks[0].span.start, output: output.code, message: file.checks[0].message)
        }
      } else if !file.checks.is_empty() {
        yield Row(name: unit.name, code: file.checks[0].code, start: file.checks[0].span.start, output: null, message: file.checks[0].message)
      } else {
        yield Row(name: unit.name, code: "unprinted", start: 0, output: null)
      }
    }
  }
  print (json.encode({id: entry.id, units: rows})?)
}
