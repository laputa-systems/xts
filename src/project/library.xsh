##! Transpile a library's sources in place and bundle a library entry.
use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.exports
use src.project.linking
use src.resolve.resolver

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

## Each name is a project-relative .ts path that is a module, or with scripts a classic script (no import or export), emitted file by file as tsc does. Declaration files, the other kind of file and other extensions are Unsupported. rewrite mirrors tsc's rewriteRelativeImportExtensions: a relative specifier that names a TypeScript source is written as its emit (.ts as .js, .mts as .mjs, .cts as .cjs, declaration files untouched), and a .tsx specifier is Unsupported, since its emit depends on the jsx option. Without it a specifier that has an extension is kept as written; an extensionless ./x is written ./x.js either way (XTS-16). forced mirrors moduleDetection force, under which a script is a module, so a script is then Unsupported.
export pure transpile(files: Map[Str], names: List[Str], scripts: Bool = false, rewrite: Bool = false, forced: Bool = false) -> Outcome {
  var named: Map[model.Parsed] = {}
  for index in range(names.len()) {
    let name = names[index]
    return unsupported(model.FileId(index:), "Expected a TypeScript source inside the project") when !contained(name) or !name.ends_with(".ts") or name.ends_with(".d.ts") or name not in files
    named[name] = parser.parse(model.Source(id: model.FileId(index:), name:, text: files.get(name) ?? ""))
  }
  for name in names {
    return failed(named[name].diagnostics) unless named[name].diagnostics.is_empty()
    return unsupported(named[name].source.id, "A script is not a library module") when !scripts and !printer.has_module_syntax(named[name])
    return unsupported(named[name].source.id, "A module is not a script") when scripts and printer.has_module_syntax(named[name])
    return unsupported(named[name].source.id, "A script is a module under moduleDetection force") when scripts and forced
  }
  let project = exports.Project(sources: named)
  let units: List[Emitted] = collect {
    for name in names {
      let parsed = named[name]
      let result = printer.emit(parsed, false, exports.proven_bindings(project, parsed), rewrite)
      return unsupported(parsed.source.id, "Unsupported emission") when result is Err(_)
      guard let output = result else { return unsupported(parsed.source.id, "Unsupported emission") }
      yield Emitted(name: name.byte_slice(0, name.byte_len() - 3), output:)
    }
  }
  Outcome(diagnostics: [], units:)
}

## base is the path from the directory the bundle is written to up to the project root, such as ./ or ../../, and is empty where the bundle is not written below the root: an import of a file outside the sources is written as base and the file's path from the root. A library entry that imports only packages is emitted alone as a module, with its package imports kept. One that imports or re-exports local modules, or any entry bundled as an iife, is linked with them into one bundle (see linking.link), and anything the linker cannot follow is Unsupported.
export pure bundle(files: Map[Str], entry: Str, format: linking.Format, base: Str = "./") -> Outcome {
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: entry, text: files.get(entry) ?? ""))
  let local = [stmt for stmt in parsed.statements if linking.relative(stmt.specifier)]
  return transpile(files, [entry]) when local.is_empty() and format == .Esm
  return unsupported(parsed.source.id, "Expected a TypeScript source inside the project") when !contained(entry) or !entry.ends_with(".ts") or entry.ends_with(".d.ts")
  let linked = linking.link(files, entry, format, base)
  return failed(linked.diagnostics) unless linked.diagnostics.is_empty()
  Outcome(diagnostics: [], units: [Emitted(name: entry.byte_slice(0, entry.byte_len() - 3), output: printer.Output(code: linked.code, mappings: ""))])
}

## The entry and every project source its relative specifiers name, read from root. A relative specifier that names an existing .js or .wasm file, such as a generated module, is listed with empty text as a file outside the sources. A specifier that names no readable file is left out for the linker to report.
export proc reachable(root: Path, entry: Str) [fs, error] -> Result[Map[Str], Error] {
  var files: Map[Str] = {}
  var pending = [entry]
  var cursor = 0
  while cursor < pending.len() {
    let name = pending[cursor]
    cursor += 1
    continue when name in files or !contained(name)
    let input = fp"{root}/{name}"
    continue unless input.exists() and !input.is_symlink() and input.is_file()
    let text = input.read_text()?
    files[name] = text
    for stmt in parser.parse(model.Source(id: model.FileId(0), name:, text:)).statements {
      let target = exports.path_of(name, stmt.specifier)
      pending += [target] unless target == ""
      let literal = exports.literal_of(name, stmt.specifier)
      continue when literal == "" or !(literal.ends_with(".js") or literal.ends_with(".wasm")) or literal in files or !contained(literal)
      continue when target != "" and fp"{root}/{target}".exists()
      let beside = fp"{root}/{literal}"
      files[literal] = "" when beside.exists() and !beside.is_symlink() and beside.is_file()
    }
  }
  Ok(files)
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

proc matched(directory: Path, pattern: Str) [fs, error] -> Result[List[Str], Error] {
  let found = directory.glob(resolver.expanded_pattern(pattern))?
  let names: List[Str] = collect {
    for item in found {
      let text = f"{item}"
      continue unless item.is_file()
      continue unless text.ends_with(".ts") or text.ends_with(".tsx") or text.ends_with(".mts") or text.ends_with(".cts")
      yield text
    }
  }
  Ok(names)
}

## Whether tsc finds a root file for a configuration: its files list names existing .ts files, or its include patterns match some file that its exclude patterns and the default package directories leave. A pattern outside the plain wildcard forms counts as not found.
export proc inputs_found(directory: Path, lists: resolver.FileLists) [fs, error] -> Result[Bool, Error] {
  if let files = lists.files {
    for name in files {
      return Ok(false) unless name.ends_with(".ts") and contained(name)
      let listed = fp"{directory}/{name}"
      return Ok(false) unless listed.exists() and listed.is_file()
    }
    return Ok(!files.is_empty())
  }
  let includes = lists.include ?? ["**/*"]
  let excludes = lists.exclude ?? []
  for pattern in includes + excludes {
    return Ok(false) unless resolver.evaluable_pattern(pattern)
  }
  let package_directories = ["node_modules", "bower_components", "jspm_packages"]
  var excluded: Set[Str] = set.empty()
  for pattern in excludes {
    for name in matched(directory, pattern)? { excluded = excluded.add(name) }
  }
  for pattern in includes {
    for name in matched(directory, pattern)? {
      let base = f"{directory}"
      let below = name.byte_slice(base.byte_len() + 1, name.byte_len() - base.byte_len() - 1)
      var inside_package = false
      for segment in below.split("/") { inside_package = true when segment in package_directories or segment.starts_with(".") }
      return Ok(true) unless name in excluded or inside_package
    }
  }
  Ok(false)
}
