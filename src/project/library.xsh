##! Transpile a library's sources in place and bundle a library entry.
use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.exports

## A transpiled source: its project-relative name without the extension, and its emit.
export type Emitted = {name: Str, output: printer.Output}

## Failed operations publish no output.
export type Outcome = {diagnostics: List[model.Diagnostic], units: List[Emitted]}

pure failed(diagnostics: List[model.Diagnostic]) -> Outcome {
  Outcome(diagnostics:, units: [])
}

pure unsupported(file: model.FileId, message: Str) -> Outcome {
  failed([model.Diagnostic(category: .Unsupported, code: "unsupported", message:, file:, span: model.Span(start: 0, end: 0))])
}

## A project-relative path stays inside its root: it is not absolute and has no . or .. segment.
export pure contained(name: Str) -> Bool {
  return false when name == "" or name.starts_with("/") or "\\" in name
  for segment in name.split("/") {
    return false when segment in [".", ".."]
  }
  true
}

## Each name is a project-relative .ts path that is a module. Declaration files, scripts and other extensions are Unsupported.
export pure transpile(files: Map[Str], names: List[Str]) -> Outcome {
  var named: Map[model.Parsed] = {}
  for index in range(names.len()) {
    let name = names[index]
    return unsupported(model.FileId(index:), "Expected a TypeScript source inside the project") when !contained(name) or !name.ends_with(".ts") or name.ends_with(".d.ts") or name not in files
    named[name] = parser.parse(model.Source(id: model.FileId(index:), name:, text: files.get(name) ?? ""))
  }
  for name in names {
    return failed(named[name].diagnostics) unless named[name].diagnostics.is_empty()
    return unsupported(named[name].source.id, "A script is not a library module") unless printer.has_module_syntax(named[name])
  }
  let project = exports.Project(sources: named)
  let units: List[Emitted] = collect {
    for name in names {
      let parsed = named[name]
      let result = printer.emit(parsed, false, exports.proven_bindings(project, parsed))
      return unsupported(parsed.source.id, "Unsupported emission") when result is Err(_)
      guard let output = result else { return unsupported(parsed.source.id, "Unsupported emission") }
      yield Emitted(name: name.byte_slice(0, name.byte_len() - 3), output:)
    }
  }
  Outcome(diagnostics: [], units:)
}

pure relative(specifier: Str) -> Bool {
  specifier == "." or specifier == ".." or specifier.starts_with("./") or specifier.starts_with("../")
}

## A library entry is bundled alone: it may import only packages, which stay external imports. Linking local modules is Unsupported.
export pure bundle(files: Map[Str], entry: Str) -> Outcome {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: entry, text: files.get(entry) ?? ""))
  for stmt in parsed.statements {
    if relative(stmt.specifier) {
      return unsupported(parsed.source.id, "Linking local modules into a library bundle is unsupported")
    }
  }
  transpile(files, [entry])
}

## Write each emit to OUT/NAME.js and report how many files were written.
export proc write_units(out: Path, units: List[Emitted]) [fs, error] -> Result[Int, Error] {
  for item in units {
    fp"{out}/{item.name}".parent().mkdir()
    fp"{out}/{item.name}.js".write(item.output.code)
  }
  Ok(units.len())
}

## Write the one bundled entry to its target path.
export proc write_bundle(target: Path, outcome: Outcome) [fs, error] -> Result[Int, Error] {
  target.parent().mkdir()
  target.write(outcome.units[0].output.code)
  Ok(1)
}
