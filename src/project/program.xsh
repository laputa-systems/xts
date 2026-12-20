##! Independent product operations over the shared frontend.
use src.build.linker
use src.checker.checker
use src.core.model
use src.emit.printer
use src.parser.parser
use src.resolve.resolver

## Checked operations must finish checking before producing any output.
export enum Operation {
    Check,
    Emit,
    CheckedEmit,
    Bundle,
    CheckedBundle,
}

## Only emitted source files have a JavaScript map.
export type Artifact = {name: Str, output: printer.Output}

## Failed operations publish no artifacts.
export type ResultSet = {diagnostics: List[model.Diagnostic], artifacts: List[Artifact], bundle: Str}

pure failed(diagnostics: List[model.Diagnostic]) -> ResultSet {
  ResultSet(diagnostics:, artifacts: [], bundle: "")
}

pure problem(file: model.FileId, span: model.Span, code: Str, message: Str) -> ResultSet {
  var category = model.Semantic
  if code == "unsupported" { category = .Unsupported }
  failed([model.Diagnostic(category:, code:, message:, file:, span:)])
}

pure parse(files: Map[Str], index: Int, name: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(index:), name:, text: files.get(name) ?? ""))
}

## Only checking requires ambient declarations.
export pure checks(operation: Operation) -> Bool {
  operation in [Check, CheckedEmit, CheckedBundle]
}

## Transpile files independently. Only linking and checking require resolution.
export pure compile(files: Map[Str], operation: Operation) -> ResultSet {
  let start = model.Span(start: 0, end: 0)
  if "main.ts" not in files { return problem(model.FileId(0), start, "TS6053", "File 'main.ts' not found.") }
  let entry = parse(files, 0, "main.ts")
  return failed(entry.diagnostics) unless entry.diagnostics.is_empty()
  let id = entry.source.id
  if operation != .Emit {
    if entry.statements.is_empty() or entry.statements[0].kind != .Import {
      return problem(id, start, "unsupported", "Expected an entry import")
    }

    for stmt in entry.statements {
      if stmt.kind == .Import {
        let resolution = resolver.resolve(files, "main.ts", stmt.specifier)
        if resolution.status == .Missing {
          return problem(
            id,
            stmt.span,
            "TS2307",
            f"Cannot find module '{stmt.specifier}' or its corresponding type declarations.",
          )
        }

        if resolution.status != .Found or resolution.name != "lib.ts" {
          return problem(id, stmt.span, "unsupported", "Unsupported module resolution")
        }
      }
    }
  }

  let library = parse(files, 1, "lib.ts")
  return failed(library.diagnostics) unless library.diagnostics.is_empty()
  if checks(operation) {
    if "ambient.d.ts" not in files {
      return problem(model.FileId(2), start, "TS6053", "File 'ambient.d.ts' not found.")
    }

    let ambient = parse(files, 2, "ambient.d.ts")
    return failed(ambient.diagnostics) unless ambient.diagnostics.is_empty()
    let diagnostics = checker.check(entry, library, ambient)
    if ! diagnostics.is_empty() or operation == .Check {
      return ResultSet(diagnostics:, artifacts: [], bundle: "")
    }
  }

  if operation in [Bundle, CheckedBundle] {
    let bundle = linker.link(entry, library)
    return problem(id, start, "unsupported", "Unsupported module graph") when bundle == ""
    return ResultSet(diagnostics: [], artifacts: [], bundle:)
  }

  let artifacts: List[Artifact] = collect {
    for file in [entry, library] {
      if file.source.name in files {
        let output = printer.emit(file, false)
        if output.code == "" and ! file.statements.is_empty() {
          return problem(file.source.id, start, "unsupported", "Unsupported emit")
        }

        yield Artifact(name: file.source.name.replace(".ts", with: ""), output:)
      }
    }
  }
  ResultSet(diagnostics: [], artifacts:, bundle: "")
}
