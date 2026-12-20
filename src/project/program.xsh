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

## Read reachable siblings for checked and linked operations. Standalone emit covers the directory.
export proc directory(root: Path, operation: Operation) [fs, error] -> Result[ResultSet, Error] {
  var files: Map[Str] = {}
  if operation == .Emit {
    for input in root.glob("*.ts")? {
      let name = input.basename()
      continue when name.ends_with(".d.ts")
      if input.is_symlink() or ! input.is_file() {
        return problem(model.FileId(0), model.Span(start: 0, end: 0), "unsupported", "Expected regular source")
      }
      files[name] = input.read_text()?
    }
    return compile(files, operation)
  }
  for name in ["main.ts", "ambient.d.ts", "tsconfig.json"] {
    continue when name == "ambient.d.ts" and ! checks(operation)
    let input = fp"{root}/{name}"
    if input.exists() and ! input.is_symlink() and input.is_file() { files[name] = input.read_text()? }
  }
  return compile(files, operation) unless "main.ts" in files
  let entry = parse(files, 0, "main.ts")
  let requests = [
    resolver.Request(importer: "main.ts", specifier: stmt.specifier)
    for stmt in entry.statements if stmt.kind == .Import
  ]
  let snapshot = resolver.siblings(root, requests)?
  for {key, value} in snapshot.files { files[key] = value }
  compile_entry(files, entry, operation)
}

## Transpile files independently. Only linking and checking require resolution.
export pure compile(files: Map[Str], operation: Operation) -> ResultSet {
  let start = model.Span(start: 0, end: 0)
  if "main.ts" not in files { return problem(model.FileId(0), start, "TS6053", "File 'main.ts' not found.") }
  compile_entry(files, parse(files, 0, "main.ts"), operation)
}

pure compile_entry(files: Map[Str], entry: model.Parsed, operation: Operation) -> ResultSet {
  let start = model.Span(start: 0, end: 0)
  return failed(entry.diagnostics) unless entry.diagnostics.is_empty()
  let id = entry.source.id
  var sources = [entry]
  var libraries: Map[model.Parsed] = {}
  if operation != .Emit {
    if entry.statements.is_empty() or entry.statements[0].kind != .Import {
      return problem(id, start, "unsupported", "Expected an entry import")
    }

    var indices: Map[Int] = {}
    for stmt in entry.statements {
      if stmt.kind == .Import {
        continue when stmt.specifier in libraries
        let resolution = resolver.resolve(files, "main.ts", stmt.specifier)
        if resolution.status == .Missing {
          return problem(
            id,
            stmt.span,
            "TS2307",
            f"Cannot find module '{stmt.specifier}' or its corresponding type declarations.",
          )
        }

        if resolution.status != .Found or resolution.name == "main.ts" or resolution.name.ends_with(".d.ts") {
          return problem(id, stmt.span, "unsupported", "Unsupported module resolution")
        }
        if let Ok(index) = indices.get(resolution.name) {
          libraries[stmt.specifier] = sources[index]
          continue
        }
        indices[resolution.name] = sources.len()
        let library = parse(files, sources.len(), resolution.name)
        return failed(library.diagnostics) unless library.diagnostics.is_empty()
        sources += [library]
        libraries[stmt.specifier] = library
      }
    }
  } else {
    for name in files.keys() |> sort {
      continue when name == "main.ts" or ! name.ends_with(".ts") or name.ends_with(".d.ts")
      let source = parse(files, sources.len(), name)
      return failed(source.diagnostics) unless source.diagnostics.is_empty()
      sources += [source]
    }
  }
  if checks(operation) {
    if "ambient.d.ts" not in files {
      return problem(model.FileId(sources.len()), start, "TS6053", "File 'ambient.d.ts' not found.")
    }

    let ambient = parse(files, sources.len(), "ambient.d.ts")
    return failed(ambient.diagnostics) unless ambient.diagnostics.is_empty()
    let diagnostics = checker.check(entry, libraries, ambient)
    if ! diagnostics.is_empty() or operation == .Check {
      return ResultSet(diagnostics:, artifacts: [], bundle: "")
    }
  }

  if operation in [Bundle, CheckedBundle] {
    let bundle = linker.link(entry, libraries)
    return problem(id, start, "unsupported", "Unsupported module graph") when bundle == ""
    return ResultSet(diagnostics: [], artifacts: [], bundle:)
  }

  let artifacts: List[Artifact] = collect {
    for file in sources {
      if file.source.name in files {
        guard let output = printer.emit(file, false) else {
          return failed([model.Diagnostic(category: .Internal, code: "invalid-ast", message: "Cannot emit parsed source", file: file.source.id, span: start)])
        }

        yield Artifact(name: file.source.name.replace(".ts", with: ""), output:)
      }
    }
  }
  ResultSet(diagnostics: [], artifacts:, bundle: "")
}
