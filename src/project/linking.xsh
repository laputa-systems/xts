##! Link the local modules of a library entry into one scope-hoisted module.
use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.exports

## The bundled module, or the diagnostics that stop it. A problem the linker names is Unsupported; a syntax error in a linked module keeps its own diagnostics.
export type Linked = {diagnostics: List[model.Diagnostic], code: Str}

## How the bundle is wrapped. An Esm bundle exports what the entry exports. An Iife bundle is one arrow function called at once, the form of bun build --format=iife without minify: it keeps no exports and no package imports, and its entry may be a script.
export enum Format { Esm, Iife }

type Target = {module: Str, local: Str, written: Bool, stable: Bool, checked: Bool}
type Alias = {name: Str, target: Target}
type Built = {table: Map[Target], names: List[Str]}
type Made = {built: Built, bound: Map[Target], aliases: List[Alias], slot: Str, problem: Str}
type Chosen = {target: Target, problem: Str}
type Edges = {targets: List[Str], problem: Str}
type Walk = {order: List[Str], done: Set[Str], active: List[Str], frees: Map[Set[Str]], problem: Str, syntax: Str}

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
    if let .ReadName(local) = expression {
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

pure build(project: exports.Project, name: Str, free: Set[Str], tables: Map[Built], entry: Bool, slot: Str) -> Made {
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
      return failed_module(f"{name} binds {original} of {stmt.specifier} as {stmt.name}, which {target.module} declares as {target.local}, which is not a const or an unassigned function or class") unless target.local == stmt.name or proven(project, target)
      yield Alias(name: stmt.name, target:)
    }
  }
  for item in resolved {
    bound[item.name] = if item.target.local == item.name { item.target } else { Target(module: name, local: item.name, written: false, stable: true, checked: false) }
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

## Each module the entry reaches through imports that survive emit is emitted without its import and export syntax, in dependency order, so the bundle runs the modules in the order the imports did. The entry keeps its own exports, and what it re-exports becomes one export clause naming the bindings. Cycles, an anonymous default export, a default import under a name other than its module's, renamed and namespace bindings, two top-level names that collide, and a name that one module reads and another declares without an import are Unsupported.
export pure link(project: exports.Project, entry: Str, format: Format, base: Str = "./") -> Linked {
  let sources = project.sources
  return stopped(f"{entry} is not a source of the project") when entry not in sources
  let walk = visit(project, entry, Walk(order: [], done: set.empty(), active: [], frees: {}, problem: "", syntax: ""), if format == .Iife { entry } else { "" })
  return stopped(walk.problem) when walk.problem != ""
  return Linked(diagnostics: sources[walk.syntax].diagnostics, code: "") when walk.syntax != ""
  var tables: Map[Built] = {}
  var owners: Map[Str] = {}
  var modules: Map[Made] = {}
  let frees = walk.frees
  var taken: Set[Str] = set.empty()
  for name in walk.order {
    for used in frees[name] { taken = taken.add(used) }
    for used in printer.declared_names(sources[name]) { taken = taken.add(used) }
    for stmt in sources[name].statements { taken = taken.add(stmt.name) }
  }
  var own: Map[Set[Str]] = {}
  var wrapped: Set[Str] = set.empty()
  for index in range(walk.order.len()) {
    let name = walk.order[index]
    let file = sources[name]
    let made = build(project, name, frees[name], tables, name == entry, fresh_name(taken, index))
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
        yield stmt.name when (stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport) and outside_import(project, name, stmt.specifier) and stmt.name in frees[name]
      }
    }
    for alias in made.aliases {
      return stopped(f"{name} binds {alias.name} to {alias.target.local} of {alias.target.module}, but declares its own {alias.target.local}") when alias.target.local in own[name]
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
        return stopped(f"{name} declares names of an earlier module and exports {target.local}, which is not a const or an unassigned function or class") unless proven(project, target)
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
      written[stmt.specifier] = base + literal unless literal == ""
    }
    return stopped(f"{name} imports a file outside the bundle, which stays an import of the bundle, but the bundle is not written below the project root") when base == "" and !written.is_empty()
    guard let lines = printer.emit_hoisted(file, exports.proven_bindings(project, file), name == entry, printer.Slots(default_name: modules[name].slot, outside: written, rewrite: false)) else { return stopped(f"{name} has an unsupported emission") }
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
