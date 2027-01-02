##! Independent product operations over the shared frontend.
use src.build.linker
use src.build.modules
use src.checker.checker
use src.checker.edits
use src.checker.entry
use src.checker.environment
use src.checker.environment_cache
use src.checker.globals
use src.checker.standard
use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.exports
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

## Failed operations publish no artifacts. Sources names every source in file-id order when the result comes from a finished project.
export type ResultSet = {diagnostics: List[model.Diagnostic], artifacts: List[Artifact], bundle: Str, sources: List[Str] = [], unresolved: List[model.UnresolvedOp] = []}

pure failed(diagnostics: List[model.Diagnostic]) -> ResultSet {
  ResultSet(diagnostics:, artifacts: [], bundle: "")
}

pure problem(file: model.FileId, span: model.Span, code: Str, message: Str) -> ResultSet {
  var category = model.Semantic
  if code == "unsupported" { category = .Unsupported }
  failed([model.Diagnostic(category:, code:, message:, file:, span:)])
}

pure parse(files: Map[Str], index: Int, name: Str, prior: List[model.Parsed] = []) -> model.Parsed {
  let source = model.Source(id: model.FileId(index:), name:, text: files.get(name) ?? "")
  return prior[index] when index < prior.len() and prior[index].source == source
  parser.parse(source)
}

# The entry parse and the entry-module diagnostics decided with it.
# The entry parse, the entry-module diagnostics decided with it, and the unresolved resolutions the entry checker recorded.
type EntryParse = {parsed: model.Parsed, diagnostics: List[model.Diagnostic], unresolved: List[model.UnresolvedOp] = []}

# Parse the entry main.ts at its file slot. Check operations parse with the entry checker and keep its semantic diagnostics; an identical prior entry reuses both.
pure parse_entry(files: Map[Str], index: Int, checking: Bool, prior: List[model.Parsed], prior_diagnostics: List[model.Diagnostic], global_env: environment.Environment = environment.empty(), prior_unresolved: List[model.UnresolvedOp] = []) -> EntryParse {
  let source = model.Source(id: model.FileId(index:), name: "main.ts", text: files.get("main.ts") ?? "")
  return EntryParse(prior[index], diagnostics: prior_diagnostics, unresolved: prior_unresolved) when index < prior.len() and prior[index].source == source
  return EntryParse(parser.parse(source), diagnostics: [], unresolved: []) unless checking
  var templates: List[model.AmbientTemplateSite] = []
  var aliases_list: List[model.AmbientAliasSite] = []
  for name in files.keys() |> sort() {
    continue when name == "main.ts" or "/" in name or !name.ends_with(".d.ts")
    let declaration = parser.parse(model.Source(id: model.FileId(index), name:, text: files.get(name) ?? ""))
    templates = templates + declaration.ambient_templates
    aliases_list = aliases_list + declaration.ambient_aliases
  }
  let outcome = parser.parse_checked(source, global_env:, templates:, aliases: aliases_list)
  EntryParse(outcome.parsed, diagnostics: outcome.entry, unresolved: outcome.unresolved)
}

pure extra_diagnostics(entry: model.Parsed, decided: List[model.Diagnostic]) -> List[model.Diagnostic] {
  entry.checks + decided
}

# Top-level declaration files of a checked project that may declare ambient modules: ambient.d.ts first, then the other regular root declarations by name. A configuration that lists its roots supplies global interface roots instead.
pure project_settings(files: Map[Str]) -> resolver.ProjectSettings? {
  if "tsconfig.json" in files { resolver.project_settings(files.get("tsconfig.json") ?? "") } else { null }
}

pure ambient_file_names(files: Map[Str], settings: resolver.ProjectSettings?) -> List[Str] {
  if "tsconfig.json" in files {
    return [] when settings == null or ! settings.roots.is_empty()
  }
  let names = [name for name in files.keys() if !("/" in name) and name.ends_with(".d.ts")] |> sort()
  collect {
    yield "ambient.d.ts" when "ambient.d.ts" in names
    for name in names {
      yield name when name != "ambient.d.ts"
    }
  }
}

# Whether a written specifier names a declared ambient module, exactly or through a wildcard pattern.
pure ambient_matches(names: Set[Str], specifier: Str) -> Bool {
  return true when specifier in names
  for name in names {
    return true when model.ambient_module_match(name, specifier)
  }
  false
}

# The ambient module names the project's declaration files declare, read before a bare specifier resolves.
pure ambient_module_names(files: Map[Str], settings: resolver.ProjectSettings?) -> Set[Str] {
  var names: Set[Str] = set.empty()
  for name in ambient_file_names(files, settings) {
    let text = files.get(name) ?? ""
    continue unless "module" in text or "\\" in text
    let parsed = parser.parse(model.Source(id: model.FileId(0), name:, text:))
    for record in parsed.ambient_modules { names = names.add(record.name) }
  }
  names
}

# The declaration-file names a checked project exposes as globals: the tsconfig declaration roots, or the top-level ambient declarations when the configuration has no roots.
pure declaration_file_names(files: Map[Str], settings: resolver.ProjectSettings?) -> List[Str] {
  if "tsconfig.json" in files {
    guard let config = settings else { return [] }
    return config.roots unless config.roots.is_empty()
  }
  ambient_file_names(files, settings)
}

# The global names a checked project's declaration files and library environment declare.
pure project_environment(files: Map[Str], settings: resolver.ProjectSettings?, libraries: List[model.Parsed], lib_env: environment.Environment) -> environment.Environment {
  var declared = environment.from_parsed(libraries)
  let names = declaration_file_names(files, settings)
  let roots = [model.Source(id: model.FileId(0), name:, text: files.get(name) ?? "") for name in names]
  declared = environment.merge(declared, environment.scan(roots))
  environment.merge(declared, lib_env)
}

# The environment of the selected library sources, read from the XTS_ENV_CACHE artifact directory when the variable names one.
proc library_environment(sources: List[model.Source]) -> environment.Environment {
  return environment.empty() when sources.is_empty()
  var cache_directory = ""
  if let Ok(found) = e"XTS_ENV_CACHE" { cache_directory = found }
  return environment.scan(sources) when cache_directory == ""
  if let Ok(found) = environment_cache.cached(fp"{cache_directory}", sources) { return found }
  environment.scan(sources)
}

# The declaration index of the selected library sources: a valid XTS_ENV_CACHE artifact when the variable names one, else the same model parsed from the sources. A cache hit only accelerates the check; hit, miss and disabled runs resolve the same declarations.
proc library_declarations(sources: List[model.Source]) -> environment_cache.Declarations {
  return environment_cache.empty_declarations() when sources.is_empty()
  var cache_directory = ""
  if let Ok(found) = e"XTS_ENV_CACHE" { cache_directory = found }
  if cache_directory != "" {
    if let Ok(found) = environment_cache.cached_declarations(fp"{cache_directory}", sources) { return found }
  }
  environment_cache.parsed_declarations(sources)
}

# The standard library sources XTS_LIB_DIR names when the project's library options select libs. An absent variable, a missing configuration or noLib select nothing. XTS_ENV_CACHE names the directory whose selection cache standard.load_selected reuses beside the environment artifacts.
proc standard_sources(files: Map[Str]) [fs, env, error] -> Result[List[model.Source], ResultSet] {
  var lib_directory = ""
  if let Ok(found) = e"XTS_LIB_DIR" { lib_directory = found }
  return Ok([]) when lib_directory == ""
  var options = resolver.LibraryOptions(target: "", lib: [], no_lib: false)
  if "tsconfig.json" in files {
    guard let declared = resolver.library_options(files.get("tsconfig.json") ?? "") else { return Ok([]) }
    options = declared
  }
  return Ok([]) when options.no_lib
  var cache_directory = ""
  if let Ok(found) = e"XTS_ENV_CACHE" { cache_directory = found }
  if cache_directory != "" {
    if let Ok(sources) = standard.load_selected(fp"{lib_directory}", options, fp"{cache_directory}") { return Ok(sources) }
  } else if let Ok(sources) = standard.load_options(fp"{lib_directory}", options) { return Ok(sources) }
  Err(problem(model.FileId(0), model.Span(start: 0, end: 0), "unsupported", "Unsupported standard library directory"))
}

# Parse each library source, reusing the previous parse at its own file slot when the source is identical, and collect every library's syntax diagnostics in source order.
pure parse_libraries(libraries: List[model.Source], prior: List[model.Parsed] = []) -> Result[List[model.Parsed], ResultSet] {
  var parsed: List[model.Parsed] = []
  var diagnostics: List[model.Diagnostic] = []
  for source in libraries {
    let index = source.id.index
    let file = if index >= 0 and index < prior.len() and prior[index].source == source { prior[index] } else { parser.parse(source) }
    parsed += [file]
    for item in file.diagnostics { diagnostics += [item] }
  }
  return Err(failed(diagnostics)) unless diagnostics.is_empty()
  Ok(parsed)
}

## Only checking requires ambient declarations.
export pure checks(operation: Operation) -> Bool {
  operation in [Check, CheckedEmit, CheckedBundle]
}

# Ancestor declarations must remain beneath the caller's working directory.
# Absolute project roots support local declarations only.
proc root_declaration(root: Path, name: Str) -> Path? {
  let pieces = name.split("/")
  let leaf = pieces[-1]
  return null unless rx"^[A-Za-z0-9_][A-Za-z0-9_.-]*\.d\.ts$".matches(leaf)
  let levels = pieces.len() - 1
  for part in pieces[..levels] {
    return null unless part == ".."
  }
  var folder = f"{root}"
  if levels > 0 {
    return null when folder.starts_with("/")
    let segments = folder.split("/")
    return null when levels > segments.len()
    var prefix = "."
    for part in segments {
      return null when part in ["", ".", ".."]
      prefix += "/" + part
      return null when fp"{prefix}".is_symlink()
    }
    folder = [".", @segments[..segments.len() - levels]].join("/")
  }
  let path = fp"{folder}/{leaf}"
  return null when ! path.exists() or path.is_symlink() or ! path.is_file()
  path
}

## Read reachable siblings for checked and linked operations. Standalone emit covers the directory. A check project places its relocated entry main.ts at the root, so a parent-relative specifier from it names the project root.
export proc directory(root: Path, operation: Operation, libraries: List[model.Source] = [], stdlib: List[model.Source] = []) [fs, env, error] -> Result[ResultSet, Error] {
  var parsed: List[model.Parsed] = []
  if checks(operation) {
    match parse_libraries(libraries) {
      Err(result) => { return result }
      Ok(items) => { parsed = items }
    }
  }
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
    return compile(files, operation, libraries, stdlib)
  }
  for name in ["main.ts", "tsconfig.json"] {
    let input = fp"{root}/{name}"
    if input.exists() and ! input.is_symlink() and input.is_file() { files[name] = input.read_text()? }
  }
  return compile(files, operation, libraries, stdlib) unless "main.ts" in files
  let settings = project_settings(files)
  if checks(operation) {
    let start = model.Span(start: 0, end: 0)
    let roots: List[Str]? = if !("tsconfig.json" in files) { [] } else if let config = settings { config.roots } else { null }
    if roots == null {
      return problem(model.FileId(0), start, "unsupported", "Unsupported project configuration")
    }
    if roots.is_empty() {
      for input in root.glob("*.d.ts")? {
        let name = input.basename()
        let path = root_declaration(root, name)
        if path != null { files[name] = path.read_text()? }
      }
    }
    for name in roots {
      continue when name == "main.ts"
      let path = root_declaration(root, name)
      if path == null {
        return problem(model.FileId(0), start, "unsupported", "Expected a regular declaration root")
      }
      files[name] = path.read_text()?
    }
  }
  var global_env = environment.empty()
  var std_declarations = environment_cache.empty_declarations()
  if checks(operation) {
    match standard_sources(files) {
      Err(result) => { return result }
      Ok(items) => {
        global_env = project_environment(files, settings, parsed, library_environment(stdlib + items))
        std_declarations = library_declarations(stdlib + items)
      }
    }
  }
  var snapshot = resolver.Snapshot(files, files.keys())
  var graph = begin(files, [], parsed.len(), checks(operation), [], settings, global_env)
  while graph.cursor < graph.sources.len() {
    let requests = collect {
      for i in range(graph.cursor, graph.sources.len()) {
        let file = graph.sources[i]
        for stmt in file.statements {
          if stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .Reexport or stmt.kind == .ExportAll or (operation == .Bundle and stmt.kind == .SideEffectImport) or (checks(operation) and stmt.kind is .TypeOnly(_) and stmt.specifier != "") {
            let specifier = if operation == .Check { check_specifier(file.source.name, stmt.specifier) } else { stmt.specifier }
            yield resolver.Request(importer: file.source.name, specifier:)
          }
        }
      }
    }
    if ! requests.is_empty() { snapshot = resolver.extend(root, requests, snapshot, mode: resolution_mode(operation))? }
    match advance(graph, snapshot.files, operation, settings:) {
      Ok(next) => graph = next
      Err(result) => return result
    }
  }
  finish(snapshot.files, graph, operation, parsed, settings:, global_env:, std_declarations:)
}

type Graph = {
  sources: List[model.Parsed],
  indices: Map[Int],
  edges: Map[Str],
  cursor: Int,
  integers: Bool,
  base: Int,
  ambient: Set[Str],
  entry_diagnostics: List[model.Diagnostic] = [],
  entry_unresolved: List[model.UnresolvedOp] = [],
}

pure resolution_mode(operation: Operation) -> resolver.ResolutionMode {
  if operation == .Check { .TypesImport } else { .Import }
}

# A check project places its relocated modules at the root, so a parent-relative specifier written by a root module names a sibling of the project root.
pure check_specifier(importer: Str, specifier: Str) -> Str {
  return specifier unless !("/" in importer) and (specifier == ".." or specifier.starts_with("../"))
  var rest = specifier
  while rest == ".." or rest.starts_with("../") {
    rest = if rest == ".." { "" } else { rest[3..] }
  }
  "./" + rest
}

pure begin(files: Map[Str], prior: List[model.Parsed] = [], base = 0, checking = false, prior_diagnostics: List[model.Diagnostic] = [], settings: resolver.ProjectSettings? = null, global_env: environment.Environment = environment.empty(), prior_unresolved: List[model.UnresolvedOp] = []) -> Graph {
  let entry = parse_entry(files, base, checking, prior, prior_diagnostics, global_env, prior_unresolved)
  Graph(sources: [entry.parsed], indices: {"main.ts": 0}, edges: {}, cursor: 0, integers: false, base:, ambient: ambient_module_names(files, settings), entry_diagnostics: entry.diagnostics, entry_unresolved: entry.unresolved)
}

pure advance(current: Graph, files: Map[Str], operation: Operation, prior: List[model.Parsed] = [], settings: resolver.ProjectSettings? = null) -> Result[Graph, ResultSet] {
  var graph = current
  for i in range(current.cursor, current.sources.len()) {
    var file = current.sources[i]
    return Err(failed(file.diagnostics)) unless file.diagnostics.is_empty()
    if !file.withheld.is_empty() and operation != .Emit and operation != .Bundle { return Err(problem(file.source.id, file.withheld[0].span, "unsupported", "Errors in declaration files are not checked")) }
    if operation == .Bundle {
      file.statements = [stmt for stmt in file.statements if ! (stmt.kind is .TypeOnly(_) or stmt.kind is .TypeAlias(_))]
      graph.sources[i] = file
    }
    let library = i > 0
    let declaration_module = library and checks(operation) and file.source.name.ends_with(".d.ts")
    for stmt in file.statements {
      continue when stmt.kind is .Interface(_) or stmt.kind is .Generic(_) or stmt.kind is .AmbientInterface(_)
      if (stmt.kind is .AmbientVariable(_, _, _) or stmt.kind is .ModuleStatement(_, .Erased(_, _)) or stmt.kind is .ModuleStatement(_, .AmbientModule(_, _))) and operation != .Emit and operation != .Bundle and !declaration_module {
        return Err(problem(file.source.id, stmt.span, "unsupported", "Ambient declarations are not checked"))
      }
      if stmt.phase != "" and operation != .Emit {
        return Err(problem(file.source.id, stmt.span, "unsupported", f"Import phase {stmt.phase} is not linked"))
      }
      if stmt.attributes != "" and operation != .Emit {
        return Err(problem(file.source.id, stmt.span, "unsupported", "Import attributes are not linked"))
      }
      if stmt.kind is .TypeOnly(_) {
        let resolved = checks(operation) and operation != .CheckedBundle
        return Err(problem(file.source.id, stmt.span, "unsupported", "Type-only binding resolution is unsupported")) unless resolved
      }
      if operation != .Bundle and (stmt.kind == .ModuleMarker or stmt.kind == .SideEffectImport) {
        return Err(problem(file.source.id, stmt.span, "unsupported", "Unsupported module evaluation"))
      }
      if stmt.kind == .ExportAll {
        let linked_star = library and checks(operation) and operation != .CheckedBundle and stmt.name == ""
        return Err(problem(file.source.id, stmt.span, "unsupported", if library and checks(operation) { "Aliased star re-export is unsupported" } else { "Star export linking is unsupported" })) unless (operation == .Bundle and stmt.name == "") or linked_star
      }
      if stmt.kind is .ExportInteger(_) or stmt.kind is .ExportLet(_) or stmt.kind is .ExportSetter(_) or stmt.kind == .Reexport or stmt.kind == .ExportAll or stmt.kind == .SideEffectImport or stmt.kind is .ModuleStatement(_, _) or stmt.kind is .LocalExport or stmt.kind is .ExportDefault(_) or stmt.kind is .DefaultImport or stmt.kind is .Implementation(_) { graph.integers = true }
      continue unless stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .Reexport or stmt.kind == .ExportAll or stmt.kind == .SideEffectImport or (stmt.kind is .TypeOnly(_) and stmt.specifier != "")
      let key = modules.edge_key(file.source.name, stmt.specifier)
      continue when key in graph.edges
      let specifier = if operation == .Check { check_specifier(file.source.name, stmt.specifier) } else { stmt.specifier }
      let resolution = resolver.resolve_configured(settings, files, file.source.name, specifier, mode: resolution_mode(operation))
      let name = resolution.name
      let usable = resolution.status == .Found and name.ends_with(".ts") and (! name.ends_with(".d.ts") or checks(operation))
      continue when ! usable and ambient_matches(graph.ambient, stmt.specifier)
      if resolution.status == .Missing {
        return Err(problem(file.source.id, stmt.span, "TS2307", f"Cannot find module '{stmt.specifier}' or its corresponding type declarations."))
      }
      if ! usable {
        return Err(problem(file.source.id, stmt.span, "unsupported", "Unsupported module resolution"))
      }
      graph.edges[key] = name
      if name not in graph.indices {
        graph.indices[name] = graph.sources.len()
        graph.sources += [parse(files, graph.base + graph.sources.len(), name, prior:)]
      }
    }
  }
  graph.cursor = current.sources.len()
  Ok(graph)
}

pure load(files: Map[Str], operation: Operation, prior: List[model.Parsed], base = 0, prior_diagnostics: List[model.Diagnostic] = [], settings: resolver.ProjectSettings? = null, global_env: environment.Environment = environment.empty(), prior_unresolved: List[model.UnresolvedOp] = []) -> Result[Graph, ResultSet] {
  let start = model.Span(start: 0, end: 0)
  if "main.ts" not in files { return Err(problem(model.FileId(base), start, "TS6053", "File 'main.ts' not found.")) }
  var graph = begin(files, prior:, base:, checking: checks(operation), prior_diagnostics:, settings:, global_env:, prior_unresolved:)
  if operation == .Emit {
    for name in files.keys() |> sort {
      continue when name == "main.ts" or ! name.ends_with(".ts") or name.ends_with(".d.ts")
      graph.sources += [parse(files, graph.base + graph.sources.len(), name)]
    }
    for source in graph.sources {
      return Err(failed(source.diagnostics)) unless source.diagnostics.is_empty()
    }
  } else {
    while graph.cursor < graph.sources.len() {
      graph = advance(graph, files, operation, prior:, settings:)?
    }
  }
  Ok(graph)
}

## Transpile files independently. Only linking and checking require resolution. Checked operations parse the supplied library sources first and fail with their syntax diagnostics together; emit and bundle operations ignore them.
export pure compile(files: Map[Str], operation: Operation, libraries: List[model.Source] = [], lib_sources: List[model.Source] = []) -> ResultSet {
  var parsed: List[model.Parsed] = []
  if checks(operation) {
    match parse_libraries(libraries) {
      Err(result) => { return result }
      Ok(items) => { parsed = items }
    }
  }
  let settings = project_settings(files)
  var global_env = environment.empty()
  if checks(operation) { global_env = project_environment(files, settings, parsed, environment.scan(lib_sources)) }
  match load(files, operation, [], parsed.len(), settings:, global_env:) {
    Ok(graph) => finish(files, graph, operation, parsed, settings:, global_env:)
    Err(result) => result
  }
}

# Whether a type-only statement re-exports: export type { ... } from or export type * from.
# The module each entry import names, keyed by the written specifier.
pure entry_import_links(graph: Graph) -> Result[Map[Str], ResultSet] {
  let entry = graph.sources[0]
  var links: Map[Str] = {}
  for stmt in entry.statements {
    continue unless stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind is .TypeOnly(_) or stmt.kind == .Reexport or stmt.kind == .ExportAll
    let key = modules.edge_key(entry.source.name, stmt.specifier)
    if key in graph.edges {
      if let Ok(name) = graph.edges.get(key) { links[stmt.specifier] = name }
      continue
    }
    continue when ambient_matches(graph.ambient, stmt.specifier)
    return Err(problem(entry.source.id, stmt.span, "unsupported", "Unresolved import"))
  }
  Ok(links)
}

# The module each specifier written in one file resolves to, as recorded by advance.
pure module_specifiers(graph: Graph, file: model.Parsed) -> Map[Str] {
  var links: Map[Str] = {}
  for stmt in file.statements {
    continue when stmt.specifier == ""
    if stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport or stmt.kind == .Reexport or stmt.kind == .ExportAll or stmt.kind is .TypeOnly(_) or stmt.kind == .SideEffectImport {
      let key = modules.edge_key(file.source.name, stmt.specifier)
      if let Ok(target) = graph.edges.get(key) { links[stmt.specifier] = target }
    }
  }
  links
}

# The modules the entry imports, keyed by the written specifier.
pure dependencies(graph: Graph) -> Result[Map[model.Parsed], ResultSet] {
  let entry = graph.sources[0]
  let links = entry_import_links(graph)?
  var libraries: Map[model.Parsed] = {}
  for {key: specifier, value: name} in links {
    guard let index = graph.indices.get(name) else { return Err(problem(entry.source.id, model.Span(start: 0, end: 0), "unsupported", "Missing source")) }
    libraries[specifier] = graph.sources[index]
  }
  Ok(libraries)
}

# The modules a check models: the module each entry import names and every module those import or re-export from, by canonical module name with each module's specifier links.
pure linked_modules(graph: Graph) -> Result[checker.LinkedModules, ResultSet] {
  let entry = graph.sources[0]
  let links = entry_import_links(graph)?
  var libraries: Map[checker.LibraryModule] = {}
  var pending = []
  for {key: _, value: name} in links {
    if name not in pending { pending += [name] }
  }
  while !pending.is_empty() {
    let name = pending[0]
    pending = pending[1..]
    continue when name in libraries
    guard let index = graph.indices.get(name) else { return Err(problem(entry.source.id, model.Span(start: 0, end: 0), "unsupported", "Missing source")) }
    let parsed = graph.sources[index]
    let module_links = module_specifiers(graph, parsed)
    libraries[name] = checker.LibraryModule(parsed:, links: module_links)
    for stmt in parsed.statements {
      if stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport or stmt.kind == .Reexport or stmt.kind == .ExportAll or stmt.kind is .TypeOnly(_) {
        if let Ok(target) = module_links.get(stmt.specifier) {
          if target not in pending and target not in libraries { pending += [target] }
        }
      }
    }
  }
  Ok(checker.LinkedModules(entry: links, libraries:))
}

# The parsed declaration files a check audits with: the ambient declarations, and the root declaration files `declaration_file_names` selects for the project — the tsconfig declaration roots when the configuration lists roots (then no ambient declarations are read), else the ambient declarations.
type Declared = {ambients: List[model.Parsed], roots: List[model.Parsed]}

pure declarations(files: Map[Str], graph: Graph, required: Bool, prior: List[model.Parsed], libraries: List[model.Parsed] = [], settings: resolver.ProjectSettings? = null, std_declarations: environment_cache.Declarations = environment_cache.empty_declarations()) -> Result[Declared, ResultSet] {
  let index = graph.base + graph.sources.len()
  let start = model.Span(start: 0, end: 0)
  if "tsconfig.json" in files {
    let roots: List[Str]? = if let config = settings { config.roots } else { null }
    if roots == null { return Err(problem(model.FileId(0), start, "unsupported", "Unsupported project configuration")) }
    if ! roots.is_empty() {
      return Err(problem(model.FileId(0), start, "unsupported", "Expected main.ts in project roots")) unless "main.ts" in roots
      var environment: List[model.Parsed] = []
      for name in roots {
        continue when name == "main.ts"
        if ! name.ends_with(".d.ts") or name not in files {
          return Err(problem(model.FileId(0), start, "unsupported", "Unsupported or absent declaration root"))
        }
        let item = parse(files, index + environment.len() + 1, name)
        return Err(failed(item.diagnostics)) unless item.diagnostics.is_empty()
        environment += [item]
      }
      if std_declarations.files.is_empty() and ! globals.supported(libraries + environment, graph.sources[0]) {
        return Err(problem(model.FileId(0), start, "unsupported", "Unsupported global interface environment"))
      }
      return Ok(Declared(ambients: [], roots: environment))
    }
  }
  if std_declarations.files.is_empty() and ! libraries.is_empty() and ! globals.supported(libraries, graph.sources[0]) {
    return Err(problem(model.FileId(0), start, "unsupported", "Unsupported global interface environment"))
  }
  if "ambient.d.ts" not in files and required {
    return Err(problem(model.FileId(index:), model.Span(start: 0, end: 0), "TS6053", "File 'ambient.d.ts' not found."))
  }
  var names = ambient_file_names(files, settings)
  let has_ambients = !names.is_empty()
  if names.is_empty() { names = ["ambient.d.ts"] }
  var ambients: List[model.Parsed] = []
  for name in names {
    let ambient = parse(files, index + ambients.len(), name, prior:)
    return Err(failed(ambient.diagnostics)) unless ambient.diagnostics.is_empty()
    ambients += [ambient]
  }
  # Without tsconfig declaration roots, declaration_file_names selects the ambient declarations themselves; the empty ambient.d.ts name is a placeholder no declaration_file_names list holds.
  let roots: List[model.Parsed] = if has_ambients { ambients } else { [] }
  Ok(Declared(ambients:, roots:))
}

## Keep parsed identities and checker decisions from one in-memory check.
export type Snapshot = {sources: List[model.Parsed], relations: edits.Snapshot, entry_diagnostics: List[model.Diagnostic] = [], entry_unresolved: List[model.UnresolvedOp] = []}

## Begin a sequence of checks without prior syntax or decisions.
export pure empty_snapshot() -> Snapshot {
  Snapshot([], edits.empty_snapshot())
}

## A completed check may contain semantic errors.
export type Update = {snapshot: Snapshot, diagnostics: List[model.Diagnostic], hits: Int}

## Re-resolve all imports and reuse syntax only for identical paths, slots and bytes. Identical library sources are reused at their own file slots, and changed ones are parsed afresh.
export pure recheck(files: Map[Str], previous: Snapshot, libraries: List[model.Source] = [], lib_sources: List[model.Source] = []) -> Result[Update, ResultSet] {
  let parsed = parse_libraries(libraries, previous.sources)?
  let settings = project_settings(files)
  let global_env = project_environment(files, settings, parsed, environment.scan(lib_sources))
  let graph = load(files, .Check, previous.sources, parsed.len(), previous.entry_diagnostics, settings:, global_env:, prior_unresolved: previous.entry_unresolved)?
  let linked = linked_modules(graph)?
  let declared = declarations(files, graph, ! linked.libraries.is_empty(), previous.sources, parsed, settings:)?
  let {ambients, roots} = declared
  let entry = graph.sources[0]
  let no_implicit_any = if let config = settings { config.no_implicit_any } else { true }
  let checked = checker.recheck(entry, linked, ambients, previous.relations, extra_diagnostics(entry, graph.entry_diagnostics), global_env, no_implicit_any:, declaration_roots: roots)
  let modules = module_audits(linked, ambients, roots, global_env, checked.diagnostics)
  let diagnostics = checked.diagnostics + modules.diagnostics
  let unresolved = checked.unresolved + graph.entry_unresolved + modules.unresolved
  for item in diagnostics {
    return Err(ResultSet(diagnostics:, artifacts: [], bundle: "", sources: [source.source.name for source in graph.sources], unresolved:)) when item.category == .Unsupported
  }
  let snapshot = Snapshot(sources: parsed + graph.sources + ambients, relations: checked.snapshot, entry_diagnostics: graph.entry_diagnostics, entry_unresolved: graph.entry_unresolved)
  Ok(Update(snapshot, diagnostics, checked.hits))
}

# The global function values a parsed declaration file declares, added to the values already named.
pure declared_function_values(values: Map[model.SignatureType], parsed: model.Parsed) -> Map[model.SignatureType] {
  var out = values
  for stmt in parsed.statements {
    continue when stmt.name == ""
    if let .Declare(signature) = stmt.kind {
      out[stmt.name] = .FunctionType(signature.type_parameters, signature.parameters, signature.result)
    }
  }
  out
}

# The global function values the program's ambient declarations and root declaration files name, keyed by name.
pure ambient_values(ambients: List[model.Parsed], roots: List[model.Parsed]) -> Map[model.SignatureType] {
  var values: Map[model.SignatureType] = {}
  for ambient in ambients { values = declared_function_values(values, ambient) }
  for root in roots { values = declared_function_values(values, root) }
  values
}

# Every linked module runs the entry semantic audit with the module's own declarations and the type and value bindings its imports and root ambient declarations provide, reported at that module's positions, and its unresolved ops roll up with the entry's.
pure module_audits(linked: checker.LinkedModules, ambients: List[model.Parsed], roots: List[model.Parsed], global_env: environment.Environment, decided: List[model.Diagnostic] = []) -> entry.EntryAudit {
  var targets: Map[entry.ModuleDeclared] = {}
  var target_values: Map[Map[model.SignatureType]] = {}
  for {key: name, value: module} in linked.libraries {
    let parsed = module.parsed
    continue when model.declaration_file(parsed.source.name)
    targets[name] = entry.module_declared(parsed)
    target_values[name] = entry.module_value_types(parsed, exported_only: true)
  }
  var refused: Set[Int] = set.empty()
  for item in decided {
    if item.category == .Unsupported { refused = refused.add(item.file.index) }
  }
  let ambient = ambient_values(ambients, roots)
  var ambient_templates: List[model.AmbientTemplateSite] = []
  var ambient_aliases: List[model.AmbientAliasSite] = []
  for ambient_file in ambients {
    ambient_templates = ambient_templates + ambient_file.ambient_templates
    ambient_aliases = ambient_aliases + ambient_file.ambient_aliases
  }
  for declaration in roots {
    ambient_templates = ambient_templates + declaration.ambient_templates
    ambient_aliases = ambient_aliases + declaration.ambient_aliases
  }
  var diagnostics: List[model.Diagnostic] = []
  var unresolved: List[model.UnresolvedOp] = []
  for {key: _, value: module} in linked.libraries {
    let parsed = module.parsed
    continue when model.declaration_file(parsed.source.name)
    continue when parsed.source.id.index in refused
    var templates: List[model.AmbientTemplateSite] = ambient_templates
    var aliases_list: List[model.AmbientAliasSite] = ambient_aliases
    var values: Map[model.SignatureType] = ambient
    for {key: local, value: signature} in entry.module_value_types(parsed, exported_only: false) { values[local] = signature }
    for stmt in parsed.statements {
      continue unless stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind is .TypeOnly(.NamedImport)
      continue when stmt.name == ""
      guard let target = module.links.get(stmt.specifier) else { continue }
      guard let target_declared = targets.get(target) else { continue }
      let original = if stmt.kind == .DefaultImport { "default" } else if stmt.value != "" { stmt.value } else { stmt.name }
      if let Ok(template) = target_declared.templates.get(original) {
        if template.exported { templates += [model.AmbientTemplateSite(path: [], name: stmt.name, template:)] }
        continue
      }
      if let Ok(alias) = target_declared.aliases.get(original) {
        if alias.exported { aliases_list += [model.AmbientAliasSite(path: [], name: stmt.name, alias:)] }
        continue
      }
      if stmt.kind is .Import(_) or stmt.kind == .DefaultImport {
        if let Ok(found) = target_values.get(target) {
          if let Ok(signature) = found.get(original) { values[stmt.name] = signature }
        }
      }
    }
    let outcome = parser.parse_module_checked(parsed.source, global_env:, templates:, aliases: aliases_list, values:)
    diagnostics = diagnostics + outcome.entry
    unresolved = unresolved + outcome.unresolved
  }
  entry.EntryAudit(diagnostics:, unresolved:)
}

pure finish(files: Map[Str], graph: Graph, operation: Operation, parsed_libraries: List[model.Parsed] = [], settings: resolver.ProjectSettings? = null, global_env: environment.Environment = environment.empty(), std_declarations: environment_cache.Declarations = environment_cache.empty_declarations()) -> ResultSet {
  let start = model.Span(start: 0, end: 0)
  let sources = graph.sources
  let entry = sources[0]
  let id = entry.source.id
  var imports: Map[model.Parsed] = {}
  var linked = checker.LinkedModules(entry: {}, libraries: {})
  var integer_bundle = null
  if operation != .Emit {
    if graph.integers and operation in [Bundle, CheckedBundle] {
      let bundle = modules.bundle(sources, graph.edges)
      if bundle.status != .Linked { return problem(id, start, "unsupported", "Unsupported module graph") }
      integer_bundle = bundle.code
      if operation == .Bundle { return ResultSet(diagnostics: [], artifacts: [], bundle: bundle.code) }
    }
    if operation in [Bundle, CheckedBundle] and !graph.integers and (entry.statements.is_empty() or ! (entry.statements[0].kind is .Import(_))) {
      return problem(id, start, "unsupported", "Expected an entry import")
    }
    if operation in [Bundle, CheckedBundle] {
      match dependencies(graph) {
        Err(result) => return result
        Ok(loaded) => imports = loaded
      }
    }
    if checks(operation) {
      match linked_modules(graph) {
        Err(result) => return result
        Ok(found) => linked = found
      }
    }
  }
  if checks(operation) {
    match declarations(files, graph, ! linked.libraries.is_empty(), [], parsed_libraries, settings:, std_declarations:) {
      Err(result) => return result
      Ok(declared) => {
        let {ambients, roots} = declared
        let no_implicit_any = if let config = settings { config.no_implicit_any } else { true }
        let checked = checker.audit(entry, linked, ambients, extra_diagnostics(entry, graph.entry_diagnostics), global_env, std_declarations, no_implicit_any:, declaration_roots: roots)
        let modules = module_audits(linked, ambients, roots, global_env, checked.diagnostics)
        let diagnostics = checked.diagnostics + modules.diagnostics
        if ! diagnostics.is_empty() or operation == .Check {
          return ResultSet(diagnostics:, artifacts: [], bundle: "", sources: [source.source.name for source in sources], unresolved: checked.unresolved + graph.entry_unresolved + modules.unresolved)
        }
      }
    }
  }

  if operation in [Bundle, CheckedBundle] {
    if let code = integer_bundle { return ResultSet(diagnostics: [], artifacts: [], bundle: code) }
    let bundle = linker.link(entry, imports)
    return problem(id, start, "unsupported", "Unsupported module graph") when bundle == ""
    return ResultSet(diagnostics: [], artifacts: [], bundle:)
  }

  var named: Map[model.Parsed] = {file.source.name: file for file in sources}
  if operation == .Emit {
    var slot = graph.base + sources.len()
    for name in files.keys() |> sort {
      continue unless model.declaration_file(name) and name not in named
      named[name] = parse(files, slot, name)
      slot += 1
    }
  }
  let project = exports.Project(sources: named, whole: operation == .Emit)
  let artifacts: List[Artifact] = collect {
    for file in sources {
      if file.source.name in files {
        let result = printer.emit(file, false, exports.proven_bindings(project, file))
        if result is Err(.Unsupported) {
          return problem(file.source.id, start, "unsupported", "Unsupported emission")
        }
        guard let output = result else {
          return failed([model.Diagnostic(category: .Internal, code: "invalid-ast", message: "Cannot emit parsed source", file: file.source.id, span: start)])
        }

        yield Artifact(name: file.source.name.replace(".ts", with: ""), output:)
      }
    }
  }
  ResultSet(diagnostics: [], artifacts:, bundle: "", sources: [source.source.name for source in sources])
}
