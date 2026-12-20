##! Independent product operations over the shared frontend.
use src.build.linker
use src.build.modules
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
  var snapshot = resolver.Snapshot(files, files.keys())
  var graph = begin(files)
  while graph.cursor < graph.sources.len() {
    let requests = collect {
      for i in range(graph.cursor, graph.sources.len()) {
        let file = graph.sources[i]
        for stmt in file.statements {
          if stmt.kind == .Import or stmt.kind == .Reexport or stmt.kind == .ExportAll {
            yield resolver.Request(importer: file.source.name, specifier: stmt.specifier)
          }
        }
      }
    }
    if ! requests.is_empty() { snapshot = resolver.extend(root, requests, snapshot)? }
    match advance(graph, snapshot.files, operation) {
      Ok(next) => graph = next
      Err(result) => return result
    }
  }
  finish(snapshot.files, graph, operation)
}

type Graph = {
  sources: List[model.Parsed],
  indices: Map[Int],
  edges: Map[Str],
  cursor: Int,
  integers: Bool,
}

pure begin(files: Map[Str]) -> Graph {
  Graph(sources: [parse(files, 0, "main.ts")], indices: {"main.ts": 0}, edges: {}, cursor: 0, integers: false)
}

pure advance(current: Graph, files: Map[Str], operation: Operation) -> Result[Graph, ResultSet] {
  var graph = current
  for i in range(current.cursor, current.sources.len()) {
    let file = current.sources[i]
    return Err(failed(file.diagnostics)) unless file.diagnostics.is_empty()
    for stmt in file.statements {
      if stmt.kind == .SideEffectImport or stmt.kind == .ModuleMarker {
        return Err(problem(file.source.id, stmt.span, "unsupported", "Unsupported module evaluation"))
      }
      if stmt.kind == .ExportAll and (operation != .Bundle or file.source.name == "main.ts" or stmt.name != "") {
        return Err(problem(file.source.id, stmt.span, "unsupported", "Star export linking is unsupported"))
      }
      if stmt.kind == .ExportInteger or stmt.kind == .Reexport or stmt.kind == .ExportAll { graph.integers = true }
      continue unless stmt.kind == .Import or stmt.kind == .Reexport or stmt.kind == .ExportAll
      let key = modules.edge_key(file.source.name, stmt.specifier)
      continue when key in graph.edges
      let resolution = resolver.resolve(files, file.source.name, stmt.specifier)
      let name = resolution.name
      if resolution.status == .Missing {
        return Err(problem(file.source.id, stmt.span, "TS2307", f"Cannot find module '{stmt.specifier}' or its corresponding type declarations."))
      }
      if resolution.status != .Found or name.ends_with(".d.ts") or ! name.ends_with(".ts") {
        return Err(problem(file.source.id, stmt.span, "unsupported", "Unsupported module resolution"))
      }
      graph.edges[key] = name
      if name not in graph.indices {
        graph.indices[name] = graph.sources.len()
        graph.sources += [parse(files, graph.sources.len(), name)]
      }
    }
  }
  graph.cursor = current.sources.len()
  Ok(graph)
}

## Transpile files independently. Only linking and checking require resolution.
export pure compile(files: Map[Str], operation: Operation) -> ResultSet {
  let start = model.Span(start: 0, end: 0)
  if "main.ts" not in files { return problem(model.FileId(0), start, "TS6053", "File 'main.ts' not found.") }
  var graph = begin(files)
  if operation == .Emit {
    for name in files.keys() |> sort {
      continue when name == "main.ts" or ! name.ends_with(".ts") or name.ends_with(".d.ts")
      graph.sources += [parse(files, graph.sources.len(), name)]
    }
    for source in graph.sources {
      return failed(source.diagnostics) unless source.diagnostics.is_empty()
    }
  } else {
    while graph.cursor < graph.sources.len() {
      match advance(graph, files, operation) {
        Ok(next) => graph = next
        Err(result) => return result
      }
    }
  }
  finish(files, graph, operation)
}

pure finish(files: Map[Str], graph: Graph, operation: Operation) -> ResultSet {
  let start = model.Span(start: 0, end: 0)
  let sources = graph.sources
  let entry = sources[0]
  let id = entry.source.id
  var libraries: Map[model.Parsed] = {}
  if operation != .Emit {
    if operation in [Bundle, CheckedBundle] and (entry.statements.is_empty() or entry.statements[0].kind != .Import) {
      return problem(id, start, "unsupported", "Expected an entry import")
    }
    if graph.integers and operation == .Bundle {
      let linked = modules.bundle(sources, graph.edges)
      if linked.status != .Linked { return problem(id, start, "unsupported", "Unsupported module graph") }
      return ResultSet(diagnostics: [], artifacts: [], bundle: linked.code)
    }
    for stmt in entry.statements {
      continue unless stmt.kind == .Import
      let key = modules.edge_key(entry.source.name, stmt.specifier)
      guard let name = graph.edges.get(key) else { return problem(id, stmt.span, "unsupported", "Unresolved import") }
      guard let index = graph.indices.get(name) else { return problem(id, stmt.span, "unsupported", "Missing source") }
      libraries[stmt.specifier] = sources[index]
    }
  }
  if checks(operation) {
    if "ambient.d.ts" not in files and ! libraries.is_empty() {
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
