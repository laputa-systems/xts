##! Link the local modules of a library entry into one scope-hoisted module.
use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.exports

## The bundled module, or the diagnostics that stop it. A problem the linker names is Unsupported; a syntax error in a linked module keeps its own diagnostics.
export type Linked = {diagnostics: List[model.Diagnostic], code: Str}

## How the bundle is wrapped. An Esm bundle exports what the entry exports. An Iife bundle is one arrow function called at once, the form of bun build --format=iife without minify: it keeps no exports and no package imports, and its entry may be a script.
export enum Format { Esm, Iife }

type Target = {module: Str, local: Str, written: Bool, stable: Bool}
type Alias = {name: Str, target: Target}
type Built = {table: Map[Target], names: List[Str]}
type Made = {built: Built, bound: Map[Target], aliases: List[Alias], slot: Str, problem: Str}
type Chosen = {target: Target, problem: Str}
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

pure outside_import(project: exports.Project, name: Str, specifier: Str) -> Bool {
  !relative(specifier) or exports.external_of(project, name, specifier) != ""
}

pure inside_import(project: exports.Project, name: Str, specifier: Str) -> Bool {
  relative(specifier) and exports.external_of(project, name, specifier) == ""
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
    if exports.external_of(project, name, stmt.specifier) != "" {
      return Edges([], f"{name} re-exports {stmt.specifier}, which stays outside the bundle") when stmt.kind == .Reexport or stmt.kind == .ExportAll
      continue
    }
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
    return Edges([], f"{name} takes a namespace binding from {stmt.specifier}") when stmt.kind == .NamespaceImport or (stmt.kind == .ExportAll and stmt.name != "")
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
  Target(module: target.module, local: target.local, written: false, stable: target.stable)
}

pure failed_module(problem: Str) -> Made {
  Made(built: Built({}, []), bound: {}, aliases: [], slot: "", problem:)
}

pure word_at(text: Str, position: Int, word: Str) -> Bool {
  return false when position + word.byte_len() > text.byte_len()
  for index in range(word.byte_len()) {
    return false unless (text.byte_at(position + index) ?? 0) == (word.byte_at(index) ?? 0)
  }
  true
}

pure immutable_declaration(file: model.Parsed, stmt: model.Statement) -> Bool {
  var at = stmt.span.start
  at += 7 when word_at(file.source.text, at, "export ")
  at += 8 when word_at(file.source.text, at, "default ")
  for word in ["const ", "function", "async function", "class ", "abstract class "] {
    return true when word_at(file.source.text, at, word)
  }
  false
}

pure owned_of(stmt: model.Statement) -> List[Str] {
  if let .ModuleStatement(_, inner) = stmt.kind { return [@model.lexical_names(inner), @model.declared_functions(inner), @model.hoisted_vars([inner])] }
  [stmt.name]
}

pure default_declaration(stmt: model.Statement) -> Bool {
  if let .Implementation(implementation) = stmt.kind { return implementation.default_export }
  if let .ClassDeclared(declaration) = stmt.kind { return declaration.default_export }
  false
}

pure default_target(file: model.Parsed, stmt: model.Statement, name: Str, slot: Str, entry: Bool, bound: Map[Target], immutable: Set[Str]) -> Chosen {
  let none = Target(module: name, local: "", written: false, stable: false)
  if let .ExportDefault(expression) = stmt.kind {
    return Chosen(Target(module: name, local: "default", written: true, stable: false), "") when entry
    if let .ReadName(local) = expression {
      return Chosen(rewritten(bound[local]), "") when local in bound and bound[local].local == local
      return Chosen(Target(module: name, local:, written: false, stable: local in immutable), "") when local in printer.declared_names(file)
      return Chosen(none, f"{name} has a default export of {local}, which it neither declares nor imports by its own name")
    }
    return Chosen(none, f"{name} has a default export that is an anonymous function or class") when printer.anonymous_definition(expression)
    return Chosen(Target(module: name, local: slot, written: false, stable: true), "")
  }
  return Chosen(none, f"{name} has an anonymous default export") when stmt.name == ""
  Chosen(Target(module: name, local: stmt.name, written: true, stable: stmt.name in immutable), "")
}

pure build(project: exports.Project, name: Str, free: Set[Str], tables: Map[Built], entry: Bool, slot: Str) -> Made {
  let file = project.sources[name]
  let declared = printer.declared_names(file)
  var table: Map[Target] = {}
  var names = []
  var bound: Map[Target] = {}
  var immutable: Set[Str] = set.empty()
  for stmt in file.statements {
    continue when clause_kind(stmt.kind) or !immutable_declaration(file, stmt)
    for owned_name in owned_of(stmt) { immutable = immutable.add(owned_name) }
  }
  let resolved: List[Alias] = collect {
    for stmt in file.statements {
      continue unless (stmt.kind is .Import(_) or stmt.kind == .DefaultImport) and inside_import(project, name, stmt.specifier) and stmt.name in free
      guard let source = tables.get(exports.path_of(name, stmt.specifier)) else { return failed_module(f"{stmt.specifier} is not linked before {name}") }
      let original = if stmt.kind == .DefaultImport { "default" } else if stmt.value != "" { stmt.value } else { stmt.name }
      guard let target = source.table.get(original) else { return failed_module(f"{stmt.specifier} does not export {original}") }
      return failed_module(f"{name} binds {original} of {stmt.specifier} as {stmt.name}, which {target.module} declares as {target.local} without a const, function or class") unless target.stable or target.local == stmt.name
      yield Alias(name: stmt.name, target:)
    }
  }
  for item in resolved {
    bound[item.name] = if item.target.local == item.name { item.target } else { Target(module: name, local: item.name, written: false, stable: true) }
  }
  let aliases = [item for item in resolved if item.target.local != item.name]
  var slot_used = false
  var starred: Map[Target] = {}
  var starred_names = []
  for stmt in file.statements {
    if stmt.kind == .LocalExport {
      let meaning = exports.exported_meaning(project, name, stmt.name)
      continue when meaning == .Type
      return failed_module(f"{name} exports {stmt.name} without a value the linker can follow") unless meaning == .Value
      if stmt.value in declared {
        table[stmt.name] = Target(module: name, local: stmt.value, written: false, stable: stmt.value in immutable)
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
      for owned_name in owned_of(stmt) + (if default_declaration(stmt) { ["default"] } else { [] }) {
        let meaning = exports.statement_meaning(project, file, stmt, owned_name, 0)
        return failed_module(f"{name} declares {owned_name} in a form the linker cannot follow") when meaning == .Unknown
        continue unless meaning == .Value
        return failed_module(f"{name} exports {owned_name}, which it only declares") when stmt.kind is .AmbientVariable(_, _)
        if owned_name == "default" {
          let chosen = default_target(file, stmt, name, slot, entry, bound, immutable)
          return failed_module(chosen.problem) unless chosen.problem == ""
          slot_used = true when chosen.target.local == slot
          table["default"] = chosen.target
        } else {
          table[owned_name] = Target(module: name, local: owned_name, written: true, stable: owned_name in immutable)
        }
        names += [owned_name]
      }
    }
  }
  for exported in starred_names {
    continue when exported in table
    table[exported] = starred[exported]
    names += [exported]
  }
  Made(built: Built(table:, names:), bound:, aliases:, slot: if slot_used { slot } else { "" }, problem: "")
}

pure returned_targets(made: Made, name: Str) -> List[Target] {
  var found = []
  var locals = []
  for exported in made.built.names {
    let target = made.built.table[exported]
    continue when target.module != name or target.local in locals
    locals += [target.local]
    found += [target]
  }
  found
}

## Each module the entry reaches through imports that survive emit is emitted without its import and export syntax, in dependency order, so the bundle runs the modules in the order the imports did. The entry keeps its own exports, and what it re-exports becomes one export clause naming the bindings. Cycles, an anonymous default export, a default import under a name other than its module's, renamed and namespace bindings, two top-level names that collide, and a name that one module reads and another declares without an import are Unsupported.
export pure link(files: Map[Str], entry: Str, format: Format) -> Linked {
  let sources = discover(files, entry)
  return stopped(f"{entry} is not a source of the project") when entry not in sources
  var outside: Map[Str] = {}
  for key in files.keys() { outside[key] = "" unless key.ends_with(".ts") }
  let project = exports.Project(sources:, outside:)
  let walk = visit(project, entry, Walk(order: [], done: set.empty(), active: [], problem: "", syntax: ""), if format == .Iife { entry } else { "" })
  return stopped(walk.problem) when walk.problem != ""
  return Linked(diagnostics: sources[walk.syntax].diagnostics, code: "") when walk.syntax != ""
  var tables: Map[Built] = {}
  var owners: Map[Str] = {}
  var modules: Map[Made] = {}
  var frees: Map[Set[Str]] = {}
  var own: Map[Set[Str]] = {}
  var wrapped: Set[Str] = set.empty()
  for index in range(walk.order.len()) {
    let name = walk.order[index]
    let file = sources[name]
    guard let free = printer.free_names(file) else { return stopped(f"The names {name} reads are not decided") }
    frees[name] = free
    let made = build(project, name, free, tables, name == entry, f"default_{index}")
    return stopped(made.problem) when made.problem != ""
    tables[name] = made.built
    modules[name] = made
    var inner = printer.declared_names(file)
    inner += [made.slot] unless made.slot == ""
    inner += [alias.name for alias in made.aliases]
    own[name] = set.empty()
    for declared in inner { own[name] = own[name].add(declared) }
    let imported = collect {
      for stmt in file.statements {
        yield stmt.name when (stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport) and outside_import(project, name, stmt.specifier) and stmt.name in free
      }
    }
    for declared in inner {
      continue unless declared in owners and owners[declared] != name
      return stopped(f"{declared} is declared by both {owners[declared]} and {name}") when name == entry
      wrapped = wrapped.add(name)
    }
    if name in wrapped {
      for target in returned_targets(made, name) {
        let holder = owners.get(target.local) ?? name
        return stopped(f"{target.local} is declared by both {holder} and {name}") unless holder == name
        owners[target.local] = name
      }
    }
    for declared in imported + (if name in wrapped { [] } else { inner }) {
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
    if name in wrapped {
      for target in returned_targets(modules[name], name) {
        return stopped(f"{name} declares names of an earlier module and exports {target.local}, which is not a const, function or class") unless target.stable
      }
    }
    for read in frees[name] {
      if read in modules[name].bound {
        let target = modules[name].bound[read]
        return stopped(f"{name} reads {read}, which {target.module} declares as {target.local}") unless target.local == read
        continue
      }
      continue when read in own[name]
      let holder = owners.get(read) ?? name
      continue when holder == name
      return stopped(f"{name} reads {read}, which {holder} declares and {name} does not import")
    }
  }
  var imports = []
  var bodies = []
  for name in walk.order {
    let file = sources[name]
    var written: Map[Str] = {}
    for stmt in file.statements {
      let literal = exports.external_of(project, name, stmt.specifier)
      written[stmt.specifier] = "./" + literal unless literal == ""
    }
    guard let lines = printer.emit_hoisted(file, exports.proven_bindings(project, file), name == entry, printer.Slots(default_name: modules[name].slot, outside: written)) else { return stopped(f"{name} has an unsupported emission") }
    var inside = [f"const {alias.name} = {alias.target.local};" for alias in modules[name].aliases]
    for line in lines {
      if line.starts_with("import ") { imports += [line] } else { inside += [line] }
    }
    if name in wrapped {
      let returned = [target.local for target in returned_targets(modules[name], name)]
      let list = returned.join(", ")
      bodies += [if returned.is_empty() { "(() => {" } else { "const { " + list + " } = (() => {" }]
      bodies += inside
      bodies += [if returned.is_empty() { "})();" } else { "return { " + list + " };\n})();" }]
    } else {
      bodies += inside
    }
  }
  let surface = tables[entry]
  if format == .Iife {
    return stopped(f"{entry} exports {surface.names[0]}, which an iife cannot keep") unless surface.names.is_empty()
    return stopped(f"{entry} or a module it reaches imports a package or a file outside the bundle, which an iife cannot hold") unless imports.is_empty()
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
