##! Link the local modules of a library entry into one scope-hoisted module.
use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.exports

## The bundled module, or the diagnostics that stop it. A problem the linker names is Unsupported; a syntax error in a linked module keeps its own diagnostics.
export type Linked = {diagnostics: List[model.Diagnostic], code: Str}

## How the bundle is wrapped. An Esm bundle exports what the entry exports. An Iife bundle is one arrow function called at once, the form of bun build --format=iife without minify: it keeps no exports and no package imports, and its entry may be a script.
export enum Format { Esm, Iife }

type Target = {module: Str, local: Str, written: Bool}
type Built = {table: Map[Target], names: List[Str]}
type Made = {built: Built, bound: Map[Target], problem: Str}
type Edges = {targets: List[Str], problem: Str}
type Walk = {order: List[Str], done: Set[Str], active: List[Str], problem: Str, syntax: Str}

## Whether a module specifier names a file by a path (., .., ./x or ../x) and not a package.
export pure relative(specifier: Str) -> Bool {
  specifier == "." or specifier == ".." or specifier.starts_with("./") or specifier.starts_with("../")
}

pure stopped(message: Str) -> Linked {
  Linked(diagnostics: [model.Diagnostic(category: .Unsupported, code: "unsupported", message:, file: model.FileId(index: 0), span: model.Span(start: 0, end: 0))], code: "")
}

pure reference_kind(kind: model.Kind) -> Bool {
  kind is .Import(_) or kind == .DefaultImport or kind == .NamespaceImport or kind == .SideEffectImport or kind == .Reexport or kind == .ExportAll
}

pure clause_kind(kind: model.Kind) -> Bool {
  reference_kind(kind) or kind == .LocalExport or kind is .TypeOnly(_) or kind == .ModuleMarker
}

pure inert(kind: model.Kind) -> Bool {
  return true when clause_kind(kind) or kind is .ExportFunction(_, _) or kind is .Implementation(_) or kind is .Overload(_) or kind is .TypeAlias(_) or kind is .Interface(_) or kind is .Generic(_) or kind is .AmbientInterface(_) or kind is .GenericInterface(_) or kind is .TemplateInterface(_)
  if let .ModuleStatement(_, inner) = kind { return inner is .LocalFunction(_) or inner is .LocalType(_, _) or inner is .LocalInterface(_, _) or inner is .EmptyStatement }
  false
}

pure runs_code(file: model.Parsed) -> Bool {
  for stmt in file.statements { return true unless inert(stmt.kind) }
  false
}

pure imports_package(file: model.Parsed, free: Set[Str]) -> Bool {
  for stmt in file.statements {
    continue unless reference_kind(stmt.kind) and !relative(stmt.specifier)
    if stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport {
      return true when stmt.name in free
    } else {
      return true
    }
  }
  false
}

pure discover(files: Map[Str], entry: Str) -> Map[model.Parsed] {
  var sources: Map[model.Parsed] = {}
  var pending = [entry]
  var cursor = 0
  while cursor < pending.len() {
    let name = pending[cursor]
    cursor += 1
    continue when name in sources or name not in files
    let parsed = parser.parse(model.Source(id: model.FileId(index: sources.len()), name:, text: files.get(name) ?? ""))
    sources[name] = parsed
    for stmt in parsed.statements {
      let target = exports.path_of(name, stmt.specifier)
      pending += [target] unless target == ""
    }
  }
  sources
}

pure live_edges(project: exports.Project, name: Str, free: Set[Str]) -> Edges {
  var targets = []
  for stmt in project.sources[name].statements {
    continue unless reference_kind(stmt.kind) and relative(stmt.specifier)
    let target = exports.path_of(name, stmt.specifier)
    var live = true
    if stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport {
      live = stmt.name in free
    } else if stmt.kind == .Reexport and target in project.sources {
      let meaning = exports.exported_meaning(project, target, if stmt.value != "" { stmt.value } else { stmt.name })
      return Edges([], f"{stmt.specifier} does not provide {stmt.name} to {name}") when meaning == .Unknown or meaning == .Absent
      live = meaning == .Value
    }
    continue unless live
    return Edges([], f"{name} imports {stmt.specifier}, which is not a module of the project") when target not in project.sources
    return Edges([], f"{name} imports {stmt.specifier} with attributes") when stmt.attributes != ""
    return Edges([], f"{name} takes a default or namespace binding from {stmt.specifier}") when stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport or (stmt.kind == .ExportAll and stmt.name != "")
    targets += [target] unless target in targets
  }
  Edges(targets:, problem: "")
}

pure visit(project: exports.Project, name: Str, walk: Walk, script_entry: Str) -> Walk {
  var state = walk
  return state when state.problem != "" or state.syntax != "" or name in state.done
  if name in state.active {
    state.problem = f"{name} is part of an import cycle"
    return state
  }
  let file = project.sources[name]
  if !file.diagnostics.is_empty() {
    state.syntax = name
    return state
  }
  if !printer.has_module_syntax(file) and name != script_entry {
    state.problem = f"{name} is a script, not a library module"
    return state
  }
  guard let free = printer.free_names(file) else {
    state.problem = f"The names {name} reads are not decided"
    return state
  }
  let edges = live_edges(project, name, free)
  if edges.problem != "" {
    state.problem = edges.problem
    return state
  }
  state.active += [name]
  for target in edges.targets { state = visit(project, target, state, script_entry) }
  return state when state.problem != "" or state.syntax != ""
  state.active = [item for item in state.active if item != name]
  state.done = state.done.add(name)
  state.order += [name]
  state
}

pure rewritten(target: Target) -> Target {
  Target(module: target.module, local: target.local, written: false)
}

pure failed_module(problem: Str) -> Made {
  Made(built: Built({}, []), bound: {}, problem:)
}

pure build(project: exports.Project, name: Str, free: Set[Str], tables: Map[Built]) -> Made {
  let file = project.sources[name]
  let declared = printer.declared_names(file)
  var table: Map[Target] = {}
  var names = []
  var bound: Map[Target] = {}
  for stmt in file.statements {
    continue unless stmt.kind is .Import(_) and relative(stmt.specifier) and stmt.name in free
    guard let source = tables.get(exports.path_of(name, stmt.specifier)) else { return failed_module(f"{stmt.specifier} is not linked before {name}") }
    return failed_module(f"{name} renames the import {stmt.value} as {stmt.name}") when stmt.value != "" and stmt.value != stmt.name
    guard let target = source.table.get(stmt.name) else { return failed_module(f"{stmt.specifier} does not export {stmt.name}") }
    bound[stmt.name] = target
  }
  var starred: Map[Target] = {}
  var starred_names = []
  for stmt in file.statements {
    if stmt.kind == .LocalExport {
      let meaning = exports.exported_meaning(project, name, stmt.name)
      continue when meaning == .Type
      return failed_module(f"{name} exports {stmt.name} without a value the linker can follow") unless meaning == .Value
      if stmt.value in declared {
        table[stmt.name] = Target(module: name, local: stmt.value, written: false)
      } else if stmt.value in bound {
        table[stmt.name] = rewritten(bound[stmt.value])
      } else {
        return failed_module(f"{name} exports {stmt.value}, which it does not declare")
      }
      names += [stmt.name]
    } else if stmt.kind == .Reexport and relative(stmt.specifier) {
      let source = exports.path_of(name, stmt.specifier)
      let original = if stmt.value != "" { stmt.value } else { stmt.name }
      let meaning = exports.exported_meaning(project, source, original)
      continue when meaning == .Type
      guard let found = tables.get(source) else { return failed_module(f"{stmt.specifier} is not linked before {name}") }
      guard let target = found.table.get(original) else { return failed_module(f"{stmt.specifier} does not export {original}") }
      table[stmt.name] = rewritten(target)
      names += [stmt.name]
    } else if stmt.kind == .ExportAll and relative(stmt.specifier) {
      guard let found = tables.get(exports.path_of(name, stmt.specifier)) else { return failed_module(f"{stmt.specifier} is not linked before {name}") }
      for exported in found.names {
        continue when exported == "default"
        let target = found.table[exported]
        if exported in starred {
          let earlier = starred[exported]
          return failed_module(f"{name} re-exports {exported} from two different bindings") unless earlier.module == target.module and earlier.local == target.local
        } else {
          starred[exported] = rewritten(target)
          starred_names += [exported]
        }
      }
    } else if !clause_kind(stmt.kind) {
      let owned = if let .ModuleStatement(_, inner) = stmt.kind { [@model.lexical_names(inner), @model.declared_functions(inner), @model.hoisted_vars([inner])] } else { [stmt.name] }
      for owned_name in owned {
        let meaning = exports.statement_meaning(project, file, stmt, owned_name, 0)
        return failed_module(f"{name} declares {owned_name} in a form the linker cannot follow") when meaning == .Unknown
        continue unless meaning == .Value
        return failed_module(f"{name} exports {owned_name}, which it only declares") when stmt.kind is .AmbientVariable(_, _)
        return failed_module(f"{name} has a default export") when owned_name == "default"
        table[owned_name] = Target(module: name, local: owned_name, written: true)
        names += [owned_name]
      }
    }
  }
  for exported in starred_names {
    continue when exported in table
    table[exported] = starred[exported]
    names += [exported]
  }
  Made(built: Built(table:, names:), bound:, problem: "")
}

## Each module the entry reaches through imports that survive emit is emitted without its import and export syntax, in dependency order, so the bundle runs the modules in the order the imports did. The entry keeps its own exports, and what it re-exports becomes one export clause naming the bindings. Cycles, default exports, renamed and namespace bindings, two top-level names that collide, and a name that one module reads and another declares without an import are Unsupported.
export pure link(files: Map[Str], entry: Str, format: Format) -> Linked {
  let sources = discover(files, entry)
  return stopped(f"{entry} is not a source of the project") when entry not in sources
  let project = exports.Project(sources:)
  let walk = visit(project, entry, Walk(order: [], done: set.empty(), active: [], problem: "", syntax: ""), if format == .Iife { entry } else { "" })
  return stopped(walk.problem) when walk.problem != ""
  return Linked(diagnostics: sources[walk.syntax].diagnostics, code: "") when walk.syntax != ""
  var tables: Map[Built] = {}
  var owners: Map[Str] = {}
  var modules: Map[Made] = {}
  var frees: Map[Set[Str]] = {}
  for name in walk.order {
    let file = sources[name]
    guard let free = printer.free_names(file) else { return stopped(f"The names {name} reads are not decided") }
    frees[name] = free
    let made = build(project, name, free, tables)
    return stopped(made.problem) when made.problem != ""
    tables[name] = made.built
    modules[name] = made
    var names = printer.declared_names(file)
    for stmt in file.statements {
      names += [stmt.name] when (stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport) and !relative(stmt.specifier) and stmt.name in free
    }
    for declared in names {
      if declared in owners {
        let holder = owners[declared]
        return stopped(f"{declared} is declared by both {holder} and {name}") unless holder == name
      }
      owners[declared] = name
    }
  }
  var ran = false
  for name in walk.order {
    let file = sources[name]
    return stopped(f"{name} has a top-level await, which the modules beside it do not wait for") when file.module_await and name != entry
    return stopped(f"{name} has a top-level await, which an iife cannot hold") when file.module_await and format == .Iife
    return stopped(f"{name} reads this outside any function or class, which an iife would make the global object") when format == .Iife and "this" in frees[name]
    return stopped(f"{name} imports a package after an earlier module has run code, and the bundle imports packages first") when ran and imports_package(file, frees[name])
    ran = true when runs_code(file)
    for read in frees[name] {
      if read in modules[name].bound {
        let target = modules[name].bound[read]
        return stopped(f"{name} reads {read}, which {target.module} declares as {target.local}") unless target.local == read
        continue
      }
      let holder = owners.get(read) ?? name
      continue when holder == name
      return stopped(f"{name} reads {read}, which {holder} declares and {name} does not import")
    }
  }
  var imports = []
  var bodies = []
  for name in walk.order {
    let file = sources[name]
    guard let lines = printer.emit_hoisted(file, exports.proven_bindings(project, file), name == entry) else { return stopped(f"{name} has an unsupported emission") }
    for line in lines {
      if line.starts_with("import ") { imports += [line] } else { bodies += [line] }
    }
  }
  let surface = tables[entry]
  if format == .Iife {
    return stopped(f"{entry} exports {surface.names[0]}, which an iife cannot keep") unless surface.names.is_empty()
    return stopped(f"{entry} or a module it reaches imports a package, which an iife cannot hold") unless imports.is_empty()
    return Linked(diagnostics: [], code: "(() => {\n" + bodies.join("\n") + "\n})();")
  }
  let clause = collect {
    for exported in surface.names {
      let target = surface.table[exported]
      continue when target.written
      yield if target.local == exported { exported } else { f"{target.local} as {exported}" }
    }
  }
  var lines = imports + bodies
  lines += ["export { " + clause.join(", ") + " };"] unless clause.is_empty()
  let module_syntax = [line for line in lines if line.starts_with("import ") or line.starts_with("export ")]
  lines += ["export {};"] when module_syntax.is_empty()
  Linked(diagnostics: [], code: lines.join("\n"))
}
