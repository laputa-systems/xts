##! Link the local modules of a library entry into one scope-hoisted module.
use src.core.model
use src.emit.printer
use src.emit.sourcemap
use src.parser.parser
use src.project.exports

## The bundled module, its version-3 mappings over the `sources` module names in slot order, or the diagnostics that stop it. A problem the linker names is Unsupported; a syntax error in a linked module keeps its own diagnostics.
export type Linked = {diagnostics: List[model.Diagnostic], code: Str, mappings: Str = "", sources: List[Str] = []}

## How the bundle is wrapped. An Esm bundle exports what the entry exports. An Iife bundle is one arrow function called at once, the form of bun build --format=iife without minify: it keeps no exports and no package imports, and its entry may be a script.
export enum Format { Esm, Iife }

type Target = {module: Str, local: Str, written: Bool, stable: Bool, checked: Bool}
type Alias = {name: Str, target: Target}
type Built = {table: Map[Target], names: List[Str]}
type Made = {built: Built, bound: Map[Target], aliases: List[Alias], slot: Str, problem: Str}
type Chosen = {target: Target, problem: Str}
type Edges = {targets: List[Str], problem: Str}
type Package = {name: Str, key: Str}
type Clause = {lead: List[Str], named: List[Str], end: Int}
type Trimmed = {line: Str, dropped: Int}
type Clash = {name: Str, holders: List[Str]}
type Layout = {modules: Map[Made], tables: Map[Built], wrapped: Set[Str], outers: Map[Map[Str]], returned: Map[List[Target]]}
type Attempt = {layout: Layout, problem: Str}
type Walk = {order: List[Str], done: Set[Str], active: List[Str], frees: Map[Set[Str]], problem: Str, syntax: Str}

## Whether a module specifier names a file by a path (., .., ./x or ../x) and not a package.
export pure relative(specifier: Str) -> Bool {
  specifier == "." or specifier == ".." or specifier.starts_with("./") or specifier.starts_with("../")
}

pure chunk_places(source_index: Int, anchors: List[sourcemap.Anchor]) -> List[sourcemap.Placement?] {
  collect {
    for anchor in anchors {
      let place: sourcemap.Placement? = sourcemap.Placement(source: source_index, ...anchor)
      yield place
    }
  }
}

pure stopped(message: Str) -> Linked {
  Linked([model.Diagnostic(category: .Unsupported, code: "unsupported", message:, file: model.FileId(index: 0), span: model.Span(start: 0, end: 0))], "")
}

pure reference_kind(kind: model.Kind) -> Bool {
  kind is .Import(_) or kind == .DefaultImport or kind == .NamespaceImport or kind == .SideEffectImport or kind == .Reexport or kind == .ExportAll
}

pure clause_kind(kind: model.Kind) -> Bool {
  reference_kind(kind) or kind == .LocalExport or kind is .TypeOnly(_) or kind == .ModuleMarker
}

pure inert(kind: model.Kind) -> Bool {
  return true when clause_kind(kind) or kind is .ExportFunction(_, _) or kind is .Implementation(_) or kind is .DefaultFunction(_) or kind is .Overload(_) or kind is .TypeAlias(_) or kind is .Interface(_) or kind is .Generic(_) or kind is .AmbientInterface(_) or kind is .GenericInterface(_) or kind is .TemplateInterface(_)
  if let .ModuleStatement(_, inner) = kind { return inner is .LocalFunction(_) or inner is .LocalType(_, _) or inner is .LocalInterface(_, _) or inner is .EmptyStatement or inner is .OverloadSignature(_) }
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

## The in-memory project an entry reaches: each source its relative specifiers name is parsed once, and .js and .wasm names in files are outside the sources. The entry has file slot 0.
export pure discover(files: Map[Str], entry: Str) -> exports.Project {
  var sources: Map[model.Parsed] = {}
  var outside: Map[Str] = {}
  for key in files.keys() { outside[key] = "" when key.ends_with(".js") or key.ends_with(".wasm") }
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
  exports.Project(sources:, outside:)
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
    return Edges([], f"{name} imports {stmt.specifier} in the {stmt.phase} phase") when stmt.phase != ""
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
  for construct in ["import.meta", "import()"] {
    if construct in free {
      state.problem = f"{name} uses {construct}, whose meaning depends on the module it is written in"
      return state
    }
  }
  for stmt in file.statements {
    if let .ModuleStatement(_, .Declaration(binding, _)) = stmt.kind {
      if binding == .Using or binding == .AwaitUsing {
        state.problem = f"{name} has a top-level using declaration, which a bundle would dispose after later modules"
        return state
      }
    }
  }
  state.frees[name] = free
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
  Target(module: target.module, local: target.local, written: false, stable: target.stable, checked: target.checked)
}

# The name a binding has at the top level of the bundle: its own, or the one it takes when its module hands it out of a function.
pure outer_name(outers: Map[Map[Str]], target: Target) -> Str {
  guard let renamed = outers.get(target.module) else { return target.local }
  renamed.get(target.local) ?? target.local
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

pure byte_of(text: Str, position: Int) -> Int {
  if position < 0 { 0 } else { text.byte_at(position) ?? 0 }
}

pure word_byte(byte: Int) -> Bool {
  (byte >= 48 and byte <= 57) or (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or byte == 95 or byte == 36 or byte >= 128
}

pure blank(byte: Int) -> Bool {
  byte == 32 or byte == 9 or byte == 10 or byte == 13
}

pure after_blanks(text: Str, position: Int) -> Int {
  var at = position
  while at < text.byte_len() and blank(byte_of(text, at)) { at += 1 }
  at
}

pure before_blanks(text: Str, position: Int) -> Int {
  var at = position - 1
  while at >= 0 and blank(byte_of(text, at)) { at -= 1 }
  at
}

pure whole_word_at(text: Str, position: Int, word: Str) -> Bool {
  word_at(text, position, word) and !word_byte(byte_of(text, position - 1)) and !word_byte(byte_of(text, position + word.byte_len()))
}

pure assignment_operator_at(text: Str, position: Int) -> Bool {
  let first = byte_of(text, position)
  return byte_of(text, position + 1) != 61 and byte_of(text, position + 1) != 62 when first == 61
  var at = position
  while at < position + 3 and byte_of(text, at) in [43, 45, 42, 47, 37, 38, 124, 94, 60, 62, 63] { at += 1 }
  return false unless at > position and byte_of(text, at) == 61 and byte_of(text, at + 1) != 61
  !(at == position + 1 and first in [60, 62])
}

pure opening_of(text: Str, closing: Int) -> Int {
  var depth = 0
  var at = closing
  while at >= 0 {
    let byte = byte_of(text, at)
    if byte in [41, 93, 125] { depth += 1 } else if byte in [40, 91, 123] { depth -= 1 }
    return at when depth == 0
    at -= 1
  }
  -1
}

pure contains_word(text: Str, from: Int, to: Int, name: Str) -> Bool {
  for at in range(from, to + 1) {
    return true when whole_word_at(text, at, name)
  }
  false
}

pure assigned(text: Str, name: Str) -> Bool {
  let size = text.byte_len()
  for at in range(size) {
    if byte_of(text, at) == 61 or whole_word_at(text, at, "of") or whole_word_at(text, at, "in") {
      let operator = byte_of(text, at) == 61
      if !operator or assignment_operator_at(text, at) {
        let last = before_blanks(text, at)
        if byte_of(text, last) in [93, 125] {
          let open = opening_of(text, last)
          return true when open < 0 or contains_word(text, open, last, name)
        }
      }
    }
    continue unless whole_word_at(text, at, name)
    let before = before_blanks(text, at)
    continue when byte_of(text, before) == 46 and byte_of(text, before - 1) != 46
    return true when (byte_of(text, before) == 43 and byte_of(text, before - 1) == 43) or (byte_of(text, before) == 45 and byte_of(text, before - 1) == 45) or (byte_of(text, before) == 47 and byte_of(text, before - 1) == 42)
    let next = after_blanks(text, at + name.byte_len())
    let byte = byte_of(text, next)
    return true when assignment_operator_at(text, next) or whole_word_at(text, next, "of") or whole_word_at(text, next, "in") or byte == 47
    return true when (byte == 43 and byte_of(text, next + 1) == 43) or (byte == 45 and byte_of(text, next + 1) == 45)
  }
  false
}

pure proven(project: exports.Project, target: Target) -> Bool {
  target.stable or (target.checked and !assigned(project.sources[target.module].source.text, target.local))
}

pure declaration_kind(file: model.Parsed, stmt: model.Statement) -> Str {
  var at = stmt.span.start
  at += 7 when word_at(file.source.text, at, "export ")
  at += 8 when word_at(file.source.text, at, "default ")
  return "const" when word_at(file.source.text, at, "const ")
  for word in ["function", "async function", "class ", "abstract class "] {
    return "callable" when word_at(file.source.text, at, word)
  }
  ""
}

pure owned_of(stmt: model.Statement) -> List[Str] {
  if let .ModuleStatement(_, inner) = stmt.kind { return [@model.lexical_names(inner), @model.declared_functions(inner), @model.hoisted_vars([inner])] }
  [stmt.name]
}

pure default_declaration(stmt: model.Statement) -> Bool {
  if let .Implementation(implementation) = stmt.kind { return implementation.default_export }
  if let .ClassDeclared(declaration) = stmt.kind { return declaration.default_export }
  stmt.kind is .DefaultFunction(_)
}

pure default_target(project: exports.Project, file: model.Parsed, stmt: model.Statement, name: Str, slot: Str, entry: Bool, bound: Map[Target], kinds: Map[Str]) -> Chosen {
  let none = Target(module: name, local: "", written: false, stable: false, checked: false)
  if let .ExportDefault(expression) = stmt.kind {
    return Chosen(Target(module: name, local: "default", written: true, stable: false, checked: false), "") when entry
    if let .ReadName(local_raw) = expression {
      let local = model.plain_name(local_raw)
      return Chosen(rewritten(bound[local]), "") when local in bound and proven(project, bound[local])
      let reuse = Target(module: name, local:, written: false, stable: (kinds.get(local) ?? "") == "const", checked: (kinds.get(local) ?? "") == "callable")
      return Chosen(reuse, "") when local in printer.declared_names(file) and proven(project, reuse)
      return Chosen(none, f"{name} has a default export of {local}, which it neither declares nor imports by its own name") unless local in bound or local in printer.declared_names(file)
      return Chosen(Target(module: name, local: slot, written: false, stable: true, checked: false), "")
    }
    return Chosen(none, f"{name} has a default export that is an anonymous function or class") when printer.anonymous_definition(expression)
    return Chosen(Target(module: name, local: slot, written: false, stable: true, checked: false), "")
  }
  return Chosen(none, f"{name} has an anonymous default export") when stmt.name == ""
  Chosen(Target(module: name, local: stmt.name, written: true, stable: (kinds.get(stmt.name) ?? "") == "const", checked: (kinds.get(stmt.name) ?? "") == "callable"), "")
}

pure build(project: exports.Project, name: Str, free: Set[Str], tables: Map[Built], entry: Bool, slot: Str, outers: Map[Map[Str]]) -> Made {
  let file = project.sources[name]
  let declared = printer.declared_names(file)
  var table: Map[Target] = {}
  var names = []
  var bound: Map[Target] = {}
  var kinds: Map[Str] = {}
  for stmt in file.statements {
    continue when clause_kind(stmt.kind)
    let kind = declaration_kind(file, stmt)
    for owned_name in owned_of(stmt) { kinds[owned_name] = kind unless kind == "" }
  }
  let resolved: List[Alias] = collect {
    for stmt in file.statements {
      continue unless (stmt.kind is .Import(_) or stmt.kind == .DefaultImport) and inside_import(project, name, stmt.specifier) and stmt.name in free
      guard let source = tables.get(exports.path_of(name, stmt.specifier)) else { return failed_module(f"{stmt.specifier} is not linked before {name}") }
      let original = if stmt.kind == .DefaultImport { "default" } else if stmt.value != "" { stmt.value } else { stmt.name }
      guard let target = source.table.get(original) else { return failed_module(f"{stmt.specifier} does not export {original}") }
      return failed_module(f"{name} binds {original} of {stmt.specifier} as {stmt.name}, which {target.module} declares as {target.local}, which is not a const or an unassigned function or class") unless outer_name(outers, target) == stmt.name or proven(project, target)
      yield Alias(name: stmt.name, target:)
    }
  }
  for item in resolved {
    bound[item.name] = if outer_name(outers, item.target) == item.name { item.target } else { Target(module: name, local: item.name, written: false, stable: true, checked: false) }
  }
  let aliases = [item for item in resolved if outer_name(outers, item.target) != item.name]
  var slot_used = false
  var starred: Map[Target] = {}
  var starred_names = []
  for stmt in file.statements {
    if stmt.kind == .LocalExport {
      let meaning = exports.exported_meaning(project, name, stmt.name)
      continue when meaning == .Type
      return failed_module(f"{name} exports {stmt.name} without a value the linker can follow") unless meaning == .Value
      if stmt.value in declared {
        table[stmt.name] = Target(module: name, local: stmt.value, written: false, stable: (kinds.get(stmt.value) ?? "") == "const", checked: (kinds.get(stmt.value) ?? "") == "callable")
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
        return failed_module(f"{name} exports {owned_name}, which it only declares") when stmt.kind is .AmbientVariable(_, _, _)
        if owned_name == "default" {
          let chosen = default_target(project, file, stmt, name, slot, entry, bound, kinds)
          return failed_module(chosen.problem) unless chosen.problem == ""
          slot_used = true when chosen.target.local == slot
          table["default"] = chosen.target
        } else {
          table[owned_name] = Target(module: name, local: owned_name, written: true, stable: (kinds.get(owned_name) ?? "") == "const", checked: (kinds.get(owned_name) ?? "") == "callable")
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

pure fresh_name(taken: Set[Str], index: Int) -> Str {
  var candidate = f"default_{index}"
  while candidate in taken { candidate += "_" }
  candidate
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

pure refused(problem: Str) -> Attempt {
  Attempt(layout: Layout(modules: {}, tables: {}, wrapped: set.empty(), outers: {}, returned: {}), problem:)
}

# The bindings a module takes from a package or an outside file and reads. Equal keys name one binding, so two modules can share its import.
pure packages_of(project: exports.Project, name: Str, free: Set[Str]) -> List[Package] {
  collect {
    for stmt in project.sources[name].statements {
      continue unless (stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport) and outside_import(project, name, stmt.specifier) and stmt.name in free
      let external = exports.external_of(project, name, stmt.specifier)
      let source = if external == "" { stmt.specifier } else { "./" + external }
      let original = if stmt.kind == .NamespaceImport { "* as" } else if stmt.kind == .DefaultImport { "default" } else if stmt.value != "" { stmt.value } else { stmt.name }
      let place = if stmt.phase == "" { "" } else { name }
      yield Package(name: stmt.name, key: [original, source, stmt.attributes, stmt.phase, place].join("\n"))
    }
  }
}

pure package_sources(project: exports.Project, name: Str) -> List[Str] {
  collect {
    for stmt in project.sources[name].statements {
      yield stmt.specifier when reference_kind(stmt.kind) and !relative(stmt.specifier)
    }
  }
}

# Why a module cannot run where the bundle puts it, or an empty text.
pure misplaced(project: exports.Project, name: Str, entry: Str, format: Format, free: Set[Str]) -> Str {
  let file = project.sources[name]
  return f"{name} has a top-level await, which the modules beside it do not wait for" when file.module_await and name != entry
  return f"{name} has a top-level await, which an iife cannot hold" when file.module_await and format == .Iife
  return f"{name} reads this outside any function or class, which an iife would make the global object" when format == .Iife and "this" in free
  ""
}

# The bindings of each module that another module or the surface of the bundle reads.
pure read_targets(modules: Map[Made], order: List[Str], entry: Str) -> Map[List[Target]] {
  var found: Map[List[Target]] = {name: [] for name in order}
  for name in order {
    let made = modules[name]
    let imports = [alias.target for alias in made.aliases] + [made.bound[key] for key in made.bound.keys()]
    let surface = if name == entry { [made.built.table[exported] for exported in made.built.names] } else { [] }
    for target in [item for item in imports if item.module != name] + surface {
      let known = found[target.module]
      found[target.module] = known + [target] unless target.local in [item.local for item in known]
    }
  }
  found
}

# Whether a module can keep its names to itself in a function that returns copies of the bindings others read. A copy of a binding that changes would go stale, and a function around the entry could not wait for it.
pure can_wrap(project: exports.Project, name: Str, needed: List[Target]) -> Bool {
  !project.sources[name].module_await and [target for target in needed if !proven(project, target)].is_empty()
}

# The names that modules would share at the top level of the bundle although their sources do not, each with the modules that could give it up, best first. No holders means that none can.
pure clashes_of(project: exports.Project, order: List[Str], entry: Str, frees: Map[Set[Str]], owns: Map[Set[Str]], layout: Layout) -> List[Clash] {
  var owners: Map[Str] = {}
  var keys: Map[Str] = {}
  collect {
    for name in order {
      for package in packages_of(project, name, frees[name]) {
        if package.name in owners {
          continue when (keys.get(package.name) ?? "") == package.key
          yield Clash(package.name, if package.name in keys { [] } else { [owners[package.name]] })
        } else {
          owners[package.name] = name
          keys[package.name] = package.key
        }
      }
      let visible = if name in layout.wrapped { [outer_name(layout.outers, target) for target in layout.returned[name]] } else { [item for item in owns[name]] }
      for item in visible {
        if item in owners {
          let holder = owners[item]
          yield Clash(item, if item in keys { [name] } else if name == entry { [holder, name] } else { [name, holder] })
        } else {
          owners[item] = name
        }
      }
    }
    for name in order {
      for alias in layout.modules[name].aliases {
        let outer = outer_name(layout.outers, alias.target)
        yield Clash(outer, [alias.target.module]) when outer in owns[name]
      }
      let imported = [package.name for package in packages_of(project, name, frees[name])]
      for read in frees[name] {
        continue when read in layout.modules[name].bound or read in owns[name] or read in imported
        yield Clash(read, if read in keys { [] } else { [owners[read]] }) when read in owners
      }
    }
  }
}

pure free_outer(taken: Set[Str], local: Str) -> Str {
  var index = 1
  while f"{local}_{index}" in taken { index += 1 }
  f"{local}_{index}"
}

# Give each clashing name up by moving its module into a function, whose returned bindings take a new outer name where their own is in use. No source text is changed, so locals, shorthand properties, exported names and the names of functions stay as they are. Null when a name cannot be kept apart this way.
pure settled(project: exports.Project, order: List[Str], entry: Str, format: Format, frees: Map[Set[Str]], used: Set[Str]) -> Layout? {
  var taken = used
  let slots = [fresh_name(used, index) for index in range(order.len())]
  for slot in slots { taken = taken.add(slot) }
  var ran = false
  var loaded = []
  for name in order {
    let file = project.sources[name]
    return null when "eval" in frees[name] or misplaced(project, name, entry, format, frees[name]) != ""
    let sources = package_sources(project, name)
    return null when ran and imports_package(file, frees[name]) and ![item for item in sources if item not in loaded].is_empty()
    loaded += sources
    ran = true when runs_code(file)
    let declared = printer.declared_names(file)
    for stmt in file.statements {
      return null when (stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport) and stmt.name in frees[name] and stmt.name in declared
    }
  }
  var wrapped: Set[Str] = set.empty()
  var outers: Map[Map[Str]] = {}
  loop {
    var tables: Map[Built] = {}
    var modules: Map[Made] = {}
    var owns: Map[Set[Str]] = {}
    for index in range(order.len()) {
      let name = order[index]
      let made = build(project, name, frees[name], tables, name == entry and name not in wrapped, slots[index], outers)
      return null when made.problem != ""
      tables[name] = made.built
      modules[name] = made
      var own: Set[Str] = set.empty()
      for item in printer.declared_names(project.sources[name]) { own = own.add(item) }
      for alias in made.aliases { own = own.add(alias.name) }
      own = own.add(made.slot) unless made.slot == ""
      owns[name] = own
    }
    let layout = Layout(modules:, tables:, wrapped:, outers:, returned: read_targets(modules, order, entry))
    let clashes = clashes_of(project, order, entry, frees, owns, layout)
    return layout when clashes.is_empty()
    var movable: Map[Bool] = {}
    for clash in clashes {
      for name in clash.holders { movable[name] = can_wrap(project, name, layout.returned[name]) unless name in movable }
    }
    var progress = false
    for clash in clashes {
      let able = [name for name in clash.holders if movable[name]]
      continue when able.is_empty()
      let holder = able[0]
      progress = true unless holder in wrapped
      wrapped = wrapped.add(holder)
      for target in layout.returned[holder] {
        continue unless outer_name(outers, target) == clash.name
        let outer = free_outer(taken, target.local)
        taken = taken.add(outer)
        var renamed = outers.get(holder) ?? {}
        renamed[target.local] = outer
        outers[holder] = renamed
        progress = true
      }
    }
    return null unless progress
  }
}

# The name a printed part of an import clause binds: x, x as y or * as y.
pure local_part(part: Str) -> Str {
  let words = part.split(" ")
  words[-1]
}

# The end of a run of identifier bytes. Every printed name ends at a blank, a comma or a bracket.
pure after_word(text: Str, position: Int) -> Int {
  var at = position
  while at < text.byte_len() and word_byte(byte_of(text, at)) { at += 1 }
  at
}

# The parts of the clause of a printed import line and where the clause ends, read forward, since a binding may itself be called from or as. Null for a clause that is not a default name, a namespace or plain named bindings.
pure import_clause(line: Str) -> Clause? {
  var at = "import ".byte_len()
  let lead = collect {
    if byte_of(line, at) not in [42, 123] {
      let end = after_word(line, at)
      yield line.byte_slice(at, end - at)
      at = end
      at += 2 when word_at(line, at, ", ")
    }
    if word_at(line, at, "* as ") {
      let end = after_word(line, at + 5)
      yield line.byte_slice(at, end - at)
      at = end
    }
  }
  var named = []
  if byte_of(line, at) == 123 {
    let start = at + 1
    while at < line.byte_len() and byte_of(line, at) != 125 {
      return null when byte_of(line, at) in [34, 39]
      at += 1
    }
    named = [part.trim() for part in line.byte_slice(start, at - start).split(",") if part.trim() != ""]
    at += 1
  }
  return null unless word_at(line, at, " from '") or word_at(line, at, " from \"")
  Clause(lead:, named:, end: at)
}

# An import line without the bindings an earlier line of the bundle already makes, and how many it lost. Its line is empty when none is left, since the earlier line also loads the package. Null when the line cannot be read.
pure without_bindings(line: Str, repeated: List[Str]) -> Trimmed? {
  return Trimmed(line:, dropped: 0) when repeated.is_empty()
  guard let clause = import_clause(line) else { return null }
  let lead = [part for part in clause.lead if local_part(part) not in repeated]
  let named = [part for part in clause.named if local_part(part) not in repeated]
  let dropped = clause.lead.len() + clause.named.len() - lead.len() - named.len()
  return Trimmed(line:, dropped:) when dropped == 0
  let parts = lead + (if named.is_empty() { [] } else { ["{ " + named.join(", ") + " }"] })
  return Trimmed(line: "", dropped:) when parts.is_empty()
  Trimmed(line: "import " + parts.join(", ") + line.byte_slice(clause.end, line.byte_len() - clause.end), dropped:)
}

pure written(project: exports.Project, order: List[Str], entry: Str, format: Format, base: Str, frees: Map[Set[Str]], layout: Layout) -> Linked {
  var indexes = {[order[index]]: index for index in range(order.len())}
  var imports = []
  var import_places: List[sourcemap.Placement?] = []
  var bodies = []
  var body_places: List[sourcemap.Placement?] = []
  var imported: Set[Str] = set.empty()
  for name in order {
    let file = project.sources[name]
    let made = layout.modules[name]
    let source_index = indexes.get(name) ?? 0
    var outside: Map[Str] = {}
    for stmt in file.statements {
      let literal = exports.external_of(project, name, stmt.specifier)
      outside[stmt.specifier] = base + literal unless literal == ""
    }
    return stopped(f"{name} imports a file outside the bundle, which stays an import of the bundle, but the bundle is not written below the project root") when base == "" and !outside.is_empty()
    guard let emitted = printer.emit_hoisted(file, exports.proven_bindings(project, file), name == entry and name not in layout.wrapped, printer.Slots(default_name: made.slot, outside:, rewrite: false)) else { return stopped(f"{name} has an unsupported emission") }
    var inside = []
    var inside_places: List[sourcemap.Placement?] = []
    for alias in made.aliases {
      inside += [f"const {alias.name} = {outer_name(layout.outers, alias.target)};"]
      inside_places += [null]
    }
    let packages = [package.name for package in packages_of(project, name, frees[name])]
    let repeated = [item for item in packages if item in imported]
    var dropped = 0
    for position in range(emitted.lines.len()) {
      let line = emitted.lines[position]
      let places = chunk_places(source_index, emitted.anchors[position])
      if line.starts_with("import '") or line.starts_with("import \"") {
        imports += [line]
        import_places += places
      } else if line.starts_with("import ") {
        guard let kept = without_bindings(line, repeated) else { return stopped(f"{name} has an unsupported emission") }
        if kept.line != "" {
          imports += [kept.line]
          import_places += places
        }
        dropped += kept.dropped
      } else {
        inside += [line]
        inside_places += places
      }
    }
    return stopped(f"{name} has an unsupported emission") unless dropped == repeated.len()
    for item in packages { imported = imported.add(item) }
    if name in layout.wrapped {
      let returned = layout.returned[name]
      let inner = [target.local for target in returned].join(", ")
      let outer = [if outer_name(layout.outers, target) == target.local { target.local } else { f"{target.local}: {outer_name(layout.outers, target)}" } for target in returned].join(", ")
      bodies += [if returned.is_empty() { "(() => {" } else { "const { " + outer + " } = (() => {" }]
      body_places += [null]
      bodies += inside
      body_places += inside_places
      if returned.is_empty() {
        bodies += ["})();"]
        body_places += [null]
      } else {
        bodies += ["return { " + inner + " };", "})();"]
        body_places += [null, null]
      }
    } else {
      bodies += inside
      body_places += inside_places
    }
  }
  let surface = layout.tables[entry]
  if format == .Iife {
    return stopped(f"{entry} exports {surface.names[0]}, which an iife cannot keep") unless surface.names.is_empty()
    return stopped(f"{entry} or a module it reaches imports a package or a file outside the bundle, which an iife cannot hold") unless imports.is_empty()
    var lines = ["(() => {"]
    var places: List[sourcemap.Placement?] = [null]
    if bodies.is_empty() {
      lines += [""]
      places += [null]
    } else {
      lines += bodies
      places += body_places
    }
    lines += ["})();"]
    places += [null]
    return Linked(diagnostics: [], code: lines.join("\n"), mappings: sourcemap.encode(places), sources: order)
  }
  let clause = collect {
    for exported in surface.names {
      let target = surface.table[exported]
      continue when target.written and entry not in layout.wrapped
      let outer = outer_name(layout.outers, target)
      yield if outer == exported { exported } else { f"{outer} as {exported}" }
    }
  }
  var lines = imports + bodies
  var places: List[sourcemap.Placement?] = import_places + body_places
  if !clause.is_empty() {
    lines += ["export { " + clause.join(", ") + " };"]
    places += [null]
  }
  let module_syntax = [line for line in lines if line.starts_with("import ") or line.starts_with("export ")]
  if module_syntax.is_empty() {
    lines += ["export {};"]
    places += [null]
  }
  Linked(diagnostics: [], code: lines.join("\n"), mappings: sourcemap.encode(places), sources: order)
}

# Every module at the top level of the bundle under its own names, and one that declares a name of an earlier module inside a function that returns its exports.
pure plain(project: exports.Project, order: List[Str], entry: Str, format: Format, frees: Map[Set[Str]], taken: Set[Str]) -> Attempt {
  let sources = project.sources
  var tables: Map[Built] = {}
  var owners: Map[Str] = {}
  var modules: Map[Made] = {}
  var own: Map[Set[Str]] = {}
  var wrapped: Set[Str] = set.empty()
  for index in range(order.len()) {
    let name = order[index]
    let file = sources[name]
    let made = build(project, name, frees[name], tables, name == entry, fresh_name(taken, index), {})
    return refused(made.problem) when made.problem != ""
    tables[name] = made.built
    modules[name] = made
    var inner = printer.declared_names(file)
    inner += [made.slot] unless made.slot == ""
    inner += [alias.name for alias in made.aliases]
    own[name] = set.empty()
    for declared in inner { own[name] = own[name].add(declared) }
    let imported = collect {
      for stmt in file.statements {
        yield stmt.name when (stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport) and outside_import(project, name, stmt.specifier) and stmt.name in frees[name]
      }
    }
    for alias in made.aliases {
      return refused(f"{name} binds {alias.name} to {alias.target.local} of {alias.target.module}, but declares its own {alias.target.local}") when alias.target.local in own[name]
    }
    for declared in inner {
      continue unless declared in owners and owners[declared] != name
      return refused(f"{declared} is declared by both {owners[declared]} and {name}") when name == entry
      wrapped = wrapped.add(name)
    }
    if name in wrapped {
      for target in returned_targets(made, name) {
        let holder = owners.get(target.local) ?? name
        return refused(f"{target.local} is declared by both {holder} and {name}") unless holder == name
        owners[target.local] = name
      }
    }
    for declared in imported + (if name in wrapped { [] } else { inner }) {
      if declared in owners {
        let holder = owners[declared]
        return refused(f"{declared} is declared by both {holder} and {name}") unless holder == name
      }
      owners[declared] = name
    }
  }
  var ran = false
  for name in order {
    let file = sources[name]
    let reason = misplaced(project, name, entry, format, frees[name])
    return refused(reason) unless reason == ""
    return refused(f"{name} imports a package after an earlier module has run code, and the bundle imports packages first") when ran and imports_package(file, frees[name])
    ran = true when runs_code(file)
    if name in wrapped {
      for target in returned_targets(modules[name], name) {
        return refused(f"{name} declares names of an earlier module and exports {target.local}, which is not a const or an unassigned function or class") unless proven(project, target)
      }
    }
    for read in frees[name] {
      if read in modules[name].bound {
        let target = modules[name].bound[read]
        return refused(f"{name} reads {read}, which {target.module} declares as {target.local}") unless target.local == read
        continue
      }
      continue when read in own[name]
      let holder = owners.get(read) ?? name
      continue when holder == name
      return refused(f"{name} reads {read}, which {holder} declares and {name} does not import")
    }
  }
  let returned = {name: returned_targets(modules[name], name) for name in order}
  Attempt(Layout(modules:, tables:, wrapped:, outers: {}, returned:), "")
}

## Each module the entry reaches through imports that survive emit is emitted without its import and export syntax, in dependency order, so the bundle runs the modules in the order the imports did. The entry keeps its own exports, and what it re-exports becomes one export clause naming the bindings. Modules that share top-level names, or where one reads a global that another declares, are kept apart by functions around them; two modules that import one binding of a package share the import. Cycles, an anonymous default export, namespace bindings, a binding that changes and would have to be copied out of a function or read under another name, and package imports whose names clash are Unsupported.
export pure link(project: exports.Project, entry: Str, format: Format, base = "./") -> Linked {
  let sources = project.sources
  return stopped(f"{entry} is not a source of the project") when entry not in sources
  let walk = visit(project, entry, Walk(order: [], done: set.empty(), active: [], frees: {}, problem: "", syntax: ""), if format == .Iife { entry } else { "" })
  return stopped(walk.problem) when walk.problem != ""
  return Linked(sources[walk.syntax].diagnostics, "") when walk.syntax != ""
  var taken: Set[Str] = set.empty()
  for name in walk.order {
    for used in walk.frees[name] { taken = taken.add(used) }
    for used in printer.declared_names(sources[name]) { taken = taken.add(used) }
    for stmt in sources[name].statements { taken = taken.add(stmt.name) }
  }
  let first = plain(project, walk.order, entry, format, walk.frees, taken)
  return written(project, walk.order, entry, format, base, walk.frees, first.layout) when first.problem == ""
  guard let layout = settled(project, walk.order, entry, format, walk.frees, taken) else { return stopped(first.problem) }
  let linked = written(project, walk.order, entry, format, base, walk.frees, layout)
  return stopped(first.problem) unless linked.diagnostics.is_empty()
  linked
}
