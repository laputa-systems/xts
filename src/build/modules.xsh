##! Link a bounded typed module graph.
use src.build.rename
use src.core.locations
use src.core.model
use src.emit.lowering
use src.emit.printer
use src.emit.sourcemap

## A function statement's emitted text and the module symbols its body reads and writes.
export type Routine = {text: Str, reads: List[Str], writes: List[Str]}

## Runtime declarations retained by the integer module linker. A computed declaration carries the statement text its module emitted and whether the binding may be reassigned.
export enum Initializer { Fixed(Int), Mutable(Int), Setter(model.Setter), ReadBinding(Str), Computed(Bool, Str), Function(Routine) }
## A binding has one initializer shared by all import aliases.
export type Value = {name: Str, initializer: Initializer}
## A local alias for a named export.
export type Import = {local: Str, module: Str, name: Str}
## A named export of a local binding.
export type Export = {name: Str, local: Str}
## What one statement of a module does at its position. Leaf is a form the narrow linker handles below, Define declares a function, Declare emits the text of a computed declaration once the symbols it reads are initialized, and Run emits an effect statement once the module symbols it reads and writes allow it.
export enum Step { Leaf, Define, Declare(List[Str]), Run(Str, List[Str], List[Str]) }
## A module with integer bindings and entry print effects.
export type GraphModule = {name: Str, values: List[Value], imports: List[Import], exports: List[Export], stars: List[Str], prints: List[Str], unsupported_effect: Bool, steps: List[Step] = []}
## Linking outcome.
export enum LinkStatus { Linked, Invalid, Unsupported }
## Generated code, its version-3 mappings over `sources` in file order, or failure.
export type LinkResult = {status: LinkStatus, code: Str, mappings: Str = "", sources: List[Str] = []}

# One linking step's code and the source of each generated line.
type Produced = {status: LinkStatus, code: Str, placements: List[sourcemap.Placement?]}

pure blocked(status: LinkStatus) -> Produced {
  Produced(status, "", [])
}

pure placed(source: Int, anchor: sourcemap.Anchor) -> sourcemap.Placement {
  sourcemap.Placement(source:, ...anchor)
}

pure row_place(rows: List[List[sourcemap.Anchor]], row: Int, index: Int) -> sourcemap.Placement {
  return placed(row, rows[row][index]) when row < rows.len() and index < rows[row].len()
  placed(row, sourcemap.Anchor(line: 0, column: 0))
}

pure module_index(graph: List[GraphModule], name: Str) -> Int {
  var found = -1
  var i = 0
  while i < graph.len() {
    if graph[i].name == name {
      return -1 when found != -1
      found = i
    }
    i += 1
  }
  found
}

type Lookup = {index: Int, name: Str, exported: Bool}

pure binding(graph: List[GraphModule], start: Int, name: Str, exported = false) -> Str? {
  var pending = [Lookup(index: start, name:, exported:)]
  var cursor = 0
  var seen: Set[Str] = set.empty()
  var resolved = null
  while cursor < pending.len() {
    let item = pending[cursor]
    cursor += 1
    let index = item.index
    return null when index < 0
    let key = f"{index}:{item.exported}:{item.name}"
    continue when key in seen
    seen = seen.add(key)
    let module = graph[index]
    if item.exported {
      var explicit = false
      for entry in module.exports {
        if entry.name == item.name {
          pending += [Lookup(index:, name: entry.local, exported: false)]
          explicit = true
          break
        }
      }
      if ! explicit and item.name != "default" {
        for star in module.stars {
          pending += [Lookup(module_index(graph, star), item.name, true)]
        }
      }
      continue
    }
    for i in range(module.values.len()) {
      if module.values[i].name == item.name {
        let symbol = f"m{index}_{i}"
        return null when resolved != null and resolved != symbol
        resolved = symbol
      }
    }
    for imported in module.imports {
      if imported.local == item.name {
        pending += [Lookup(module_index(graph, imported.module), imported.name, true)]
      }
    }
  }
  resolved
}

# Enumerate only star edges. Resolve each candidate from the entry so explicit
# bindings shadow stars at every level and diamonds compare binding identity.
pure entry_exports(graph: List[GraphModule], root: Int) -> Produced {
  var pending = [root]
  var cursor = 0
  var names: Set[Str] = set.empty()
  var code = ""
  var placements: List[sourcemap.Placement?] = []
  while cursor < pending.len() {
    let index = pending[cursor]
    cursor += 1
    for item in graph[index].exports {
      continue when item.name in names or (index != root and item.name == "default")
      names = names.add(item.name)
      guard let symbol = binding(graph, root, item.name, exported: true) else {
        # Imports and explicit re-exports have already been validated. Only
        # ambiguous star candidates can be omitted from the namespace.
        return blocked(Invalid) when index == root
        continue
      }
      code += "export { " + symbol + " as " + item.name + " };\n"
      placements += [null]
    }
    for star in graph[index].stars {
      let target = module_index(graph, star)
      return blocked(Invalid) when target < 0
      if target not in pending { pending += [target] }
    }
  }
  if code == "" and !graph[root].stars.is_empty() {
    code = "export {};\n"
    placements += [null]
  }
  Produced(Linked, code, placements)
}

type Frame = {index: Int, next: Int}

enum BoundSetter { ParameterWrite, ModuleWrite(Str, Bool) }

pure step_refs(module: GraphModule) -> List[Str] {
  collect {
    for step in module.steps {
      if let .Declare(refs) = step { yield @refs }
      if let .Run(_, refs, _) = step { yield @refs }
    }
    for value in module.values {
      if let .Function(routine) = value.initializer { yield @routine.reads }
    }
  }
}

pure routine_available(routine: Routine, initialized: Set[Str], routines: Map[Routine], writable: Set[Str], depth: Int) -> Bool {
  return false when depth > 8
  for read in routine.reads {
    if let Ok(nested) = routines.get(read) {
      return false unless routine_available(nested, initialized, routines, writable, depth + 1)
    } else {
      return false when read not in initialized
    }
  }
  for target in routine.writes {
    return false unless target in initialized and target in writable
  }
  true
}

pure available(refs: List[Str], initialized: Set[Str], routines: Map[Routine], writable: Set[Str]) -> Bool {
  for item in refs {
    if let Ok(routine) = routines.get(item) {
      return false unless routine_available(routine, initialized, routines, writable, 0)
    } else {
      return false when item not in initialized
    }
  }
  true
}

pure effects(graph: List[GraphModule], files: List[model.Parsed], edges: Map[Str], setters: Map[BoundSetter], routines: Map[Routine], writable: Set[Str], statement_rows: List[List[sourcemap.Anchor]] = [], value_rows: List[List[sourcemap.Anchor]] = []) -> Produced {
  var stack = [Frame(index: 0, next: 0)]
  var seen: Set[Int] = set.empty()
  seen = seen.add(0)
  var initialized: Set[Str] = set.empty()
  var code = ""
  var placements: List[sourcemap.Placement?] = []
  while !stack.is_empty() {
    let top = stack.len() - 1
    let index = stack[top].index
    let statements = files[index].statements
    let next = stack[top].next
    if next < statements.len() {
      stack[top].next += 1
      let stmt = statements[next]
      continue unless stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind in [model.Reexport, model.ExportAll, model.SideEffectImport]
      if (stmt.kind is .Import(_) or stmt.kind == .DefaultImport) and stmt.name not in graph[index].prints {
        var used = false
        for use_site in statements {
          if use_site.kind is .Invoke(_) and use_site.name == stmt.name { used = true; break }
        }
        if !used {
          for value in graph[index].values {
            if value.initializer == .ReadBinding(stmt.name) { used = true; break }
          }
        }
        if !used {
          if let symbol = binding(graph, index, stmt.name) {
            if symbol in step_refs(graph[index]) { used = true }
          }
        }
        continue unless used
      }
      guard let target = edges.get(edge_key(graph[index].name, stmt.specifier)) else { return blocked(Invalid) }
      let child = module_index(graph, target)
      return blocked(Invalid) when child < 0
      continue when child in seen
      seen = seen.add(child)
      stack += [Frame(index: child, next: 0)]
      continue
    }
    stack = stack[0..top]
    var slot = 0
    for position in range(statements.len()) {
      let stmt = statements[position]
      let step = if position < graph[index].steps.len() { graph[index].steps[position] } else { Leaf }
      if step is .Define {
        slot += 1
        continue
      }
      if let .Declare(refs) = step {
        return blocked(Unsupported) unless available(refs, initialized, routines, writable)
        var declared_text = null
        if let .Computed(_, text) = graph[index].values[slot].initializer { declared_text = text }
        guard let text = declared_text else { return blocked(Unsupported) }
        code += text + "\n"
        placements += [row_place(statement_rows, index, position)]
        initialized = initialized.add(f"m{index}_{slot}")
        slot += 1
        continue
      }
      if let .Run(text, refs, writes) = step {
        return blocked(Unsupported) unless available(refs, initialized, routines, writable)
        for target in writes {
          return blocked(Unsupported) when target not in initialized or target not in writable
        }
        code += text + "\n"
        placements += [row_place(statement_rows, index, position)]
        continue
      }
      if stmt.kind is .ExportInteger(_) or stmt.kind is .ExportLet(_) {
        initialized = initialized.add(f"m{index}_{slot}")
        slot += 1
      } else if stmt.kind is .Constant(_) {
        if let .ReadBinding(source) = graph[index].values[slot].initializer {
          guard let target = binding(graph, index, source) else { return blocked(Invalid) }
          return blocked(Unsupported) when target not in initialized
          let symbol = f"m{index}_{slot}"
          code += f"const {symbol} = {target};\n"
          placements += [row_place(value_rows, index, slot)]
          initialized = initialized.add(symbol)
          slot += 1
        } else if graph[index].values[slot].initializer is .Fixed(_) or graph[index].values[slot].initializer is .Mutable(_) {
          initialized = initialized.add(f"m{index}_{slot}")
          slot += 1
        } else { return blocked(Invalid) }
      } else if stmt.kind is .ExportSetter(_) {
        slot += 1
      } else if let .Invoke(argument) = stmt.kind {
        guard let symbol = binding(graph, index, stmt.name) else { return blocked(Invalid) }
        if let Ok(routine) = routines.get(symbol) {
          return blocked(Unsupported) unless routine_available(routine, initialized, routines, writable, 0)
          code += printer.invocation(symbol, argument) + "\n"
          placements += [row_place(statement_rows, index, position)]
          continue
        }
        guard let setter = setters.get(symbol) else { return blocked(Unsupported) }
        if let .ModuleWrite(target, takes_argument) = setter {
          return blocked(Unsupported) when target not in initialized or takes_argument != (argument != null)
        } else if argument == null {
          return blocked(Unsupported)
        }
        code += printer.invocation(symbol, argument) + "\n"
        placements += [row_place(statement_rows, index, position)]
      } else if let .PrintInteger(number) = stmt.kind {
        code += f"print({number});\n"
        placements += [row_place(statement_rows, index, position)]
      } else if stmt.kind == .Print {
        guard let symbol = binding(graph, index, stmt.name) else { return blocked(Invalid) }
        return blocked(Unsupported) when symbol not in initialized
        code += f"print({symbol});\n"
        placements += [row_place(statement_rows, index, position)]
      }
    }
  }
  Produced(Linked, code, placements)
}

## Link reachable modules and reject unsupported effects.
export pure link(graph: List[GraphModule], entry: Str) -> LinkResult {
  render(graph, entry, [], {})
}

pure render(graph: List[GraphModule], entry: Str, files: List[model.Parsed], edges: Map[Str], statement_rows: List[List[sourcemap.Anchor]] = [], value_rows: List[List[sourcemap.Anchor]] = []) -> LinkResult {
  let root = module_index(graph, entry)
  return LinkResult(Invalid, "") when root < 0
  var reachable = [root]
  var cursor = 0
  while cursor < reachable.len() {
    let index = reachable[cursor]
    let module = graph[index]
    return LinkResult(Unsupported, "") when module.unsupported_effect
    return LinkResult(Unsupported, "") when files.is_empty() and index != root and !module.prints.is_empty()
    var locals = []
    for value in module.values {
      return LinkResult(Invalid, "") when value.name == "" or value.name in locals
      locals += [value.name]
    }
    for imported in module.imports {
      return LinkResult(Invalid, "") when imported.local == "" or imported.local in locals
      locals += [imported.local]
      let target = module_index(graph, imported.module)
      return LinkResult(Invalid, "") when target < 0
      if target not in reachable { reachable += [target] }
    }
    if !files.is_empty() {
      let shadows_print = "print" in locals
      return LinkResult(Unsupported, "") when shadows_print and (index == root or !module.prints.is_empty())
      for stmt in files[index].statements {
        return LinkResult(Unsupported, "") when shadows_print and stmt.kind is .PrintInteger(_)
        continue unless stmt.kind == .SideEffectImport
        guard let name = edges.get(edge_key(module.name, stmt.specifier)) else { return LinkResult(Invalid, "") }
        let target = module_index(graph, name)
        return LinkResult(Invalid, "") when target < 0
        if target not in reachable { reachable += [target] }
      }
    }
    for star in module.stars {
      let target = module_index(graph, star)
      return LinkResult(Invalid, "") when target < 0
      if target not in reachable { reachable += [target] }
    }
    var exports = []
    for item in module.exports {
      return LinkResult(Invalid, "") when item.name == "" or item.name in exports or item.local not in locals
      exports += [item.name]
    }
    cursor += 1
  }
  for index in reachable {
    for imported in graph[index].imports {
      return LinkResult(Invalid, "") when binding(graph, index, imported.local) == null
    }
  }
  var setters: Map[BoundSetter] = {}
  var routines: Map[Routine] = {}
  var writable: Set[Str] = set.empty()
  var code = ""
  var i = 0
  let placements: List[sourcemap.Placement?] = collect {
    while i < graph.len() {
      if i in reachable {
        var j = 0
        while j < graph[i].values.len() {
          let symbol = f"m{i}_{j}"
          let initializer = graph[i].values[j].initializer
          if let .Fixed(number) = initializer {
            code += f"const {symbol} = {number};\n"
            yield row_place(value_rows, i, j)
          } else if let .Mutable(number) = initializer {
            writable = writable.add(symbol)
            code += f"let {symbol} = {number};\n"
            yield row_place(value_rows, i, j)
          } else if initializer is .ReadBinding(_) {
            return LinkResult(Unsupported, "") when files.is_empty()
          } else if let .Computed(reassignable, _) = initializer {
            return LinkResult(Unsupported, "") when files.is_empty()
            if reassignable { writable = writable.add(symbol) }
          } else if let .Function(routine) = initializer {
            return LinkResult(Unsupported, "") when files.is_empty()
            routines[symbol] = routine
            code += routine.text + "\n"
            yield row_place(value_rows, i, j)
          } else if let .Setter(setter) = initializer {
            return LinkResult(Unsupported, "") when files.is_empty()
            var bound = setter
            if let parameter = setter.parameter {
              var renamed = parameter
              renamed.name = "arg"
              bound.parameter = renamed
              if parameter.name == setter.target {
                bound.target = renamed.name
                setters[symbol] = .ParameterWrite
              }
            }
            if symbol not in setters {
              for k in range(graph[i].values.len()) {
                let local = graph[i].values[k]
                if local.name == setter.target and local.initializer is .Mutable(_) {
                  bound.target = f"m{i}_{k}"
                  setters[symbol] = .ModuleWrite(bound.target, setter.parameter != null)
                  break
                }
              }
              return LinkResult(Unsupported, "") when symbol not in setters
            }
            code += printer.setter_code(symbol, bound) + "\n"
            yield row_place(value_rows, i, j)
          }
          j += 1
        }
      }
      i += 1
    }
  }
  if !files.is_empty() {
    let result = effects(graph, files, edges, setters, routines, writable, statement_rows, value_rows)
    return LinkResult(result.status, "") unless result.status == .Linked
    let exports = entry_exports(graph, root)
    return LinkResult(exports.status, "") unless exports.status == .Linked
    let places = placements + result.placements + exports.placements
    let sources = [file.source.name for file in files]
    return LinkResult(status: Linked, code: code + result.code + exports.code, mappings: sourcemap.encode(places), sources:)
  }
  for name in graph[root].prints {
    guard let resolved = binding(graph, root, name) else { return LinkResult(Invalid, "") }
    code += f"console.log({resolved});\n"
  }
  LinkResult(Linked, code)
}

## Key for a resolved source edge, including its importing filename.
export pure edge_key(importer: Str, specifier: Str) -> Str {
  f"{importer.byte_len()}:{importer}{specifier}"
}

type Prepared = {steps: List[Step], initializers: List[Initializer], skip: Bool}

enum Pending {
  Skip,
  PendingRoutine(model.FunctionValue, Int),
  PendingImplementation(model.FunctionImplementation, Int),
  PendingDeclaration(model.VariableKind, model.ValueExpression?, Int),
  PendingDefault(model.ValueExpression, Int),
  PendingEffect(model.FunctionStatement),
}

type Built = {step: Step, slot: Int, initializer: Initializer?}

pure general_item(item: Pending) -> Bool {
  match item {
    Skip => false
    else => true
  }
}

pure type_names(file: model.Parsed) -> Set[Str] {
  var out: Set[Str] = set.empty()
  for stmt in file.statements {
    match stmt.kind {
      model.Interface(_) | .Generic(_) | .TemplateInterface(_) | .AmbientInterface(_) | .TypeAlias(_) | .TypeOnly(.NamedImport) => { out = out.add(stmt.name) }
      else => {}
    }
    if let .ModuleStatement(_, .Erased(names, _)) = stmt.kind {
      for name in names { out = out.add(name) }
    }
  }
  out
}

pure type_argument_call(file: model.Parsed) -> Bool {
  for site in file.calls {
    return true unless site.type_arguments.is_empty()
  }
  for site in file.body_calls {
    return true unless site.type_arguments.is_empty()
  }
  false
}

pure byte_of(text: Str, position: Int) -> Int {
  return 0 when position < 0 or position >= text.byte_len()
  text.byte_at(position) ?? 0
}

pure word_byte(byte: Int) -> Bool {
  (byte >= 48 and byte <= 57) or (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or byte == 95 or byte == 36 or byte >= 128
}

pure mentions(text: Str, word: Str) -> Bool {
  let size = text.byte_len()
  let length = word.byte_len()
  return false when length == 0 or length > size
  var at = 0
  while at + length <= size {
    var same = true
    var offset = 0
    while offset < length {
      guard byte_of(text, at + offset) == (word.byte_at(offset) ?? 0) else {
        same = false
        break
      }
      offset += 1
    }
    if same and !word_byte(byte_of(text, at - 1)) and !word_byte(byte_of(text, at + length)) { return true }
    at += 1
  }
  false
}

pure emit_statement(file: model.Parsed, stmt: model.FunctionStatement, span: model.Span) -> Str? {
  var single = file
  single.statements = [model.Statement(kind: .ModuleStatement(false, stmt), span:, name: "", annotation: "", value: "", specifier: "")]
  let slots = printer.Slots("", {}, false)
  guard let emitted = printer.emit_hoisted(single, lowering.Bindings(), false, slots) else { return null }
  return null when emitted.lines.len() != 1 or emitted.anchors.len() != 1 or emitted.anchors[0].len() != 1
  emitted.lines[0]
}

pure prepare_step(file: model.Parsed, index: Int, stmt: model.Statement, item: Pending, symbols: Map[Str], symbol_set: Set[Str], writable: Set[Str]) -> Built? {
  if let .PendingRoutine(function, slot) = item {
    let symbol = f"m{index}_{slot}"
    guard let mapped = rename.function_value(function, symbols) else { return null }
    var out = mapped
    out.name = symbol
    guard let text = emit_statement(file, .LocalFunction(out), stmt.span) else { return null }
    let writes = rename.writes([.LocalFunction(out)], symbol_set)
    let reads = [name for name in rename.function_references(out, symbol_set) if name != symbol]
    for target in writes {
      return null when target not in writable
    }
    return Built(step: .Define, slot:, initializer: .Function(Routine(text:, reads:, writes:)))
  }
  if let .PendingImplementation(implementation, slot) = item {
    return null when implementation.default_export
    let symbol = f"m{index}_{slot}"
    var parameters: List[model.ParameterBinding] = []
    for parameter in implementation.parameters {
      return null when parameter.kind == .ThisParameter
      parameters += [model.ParameterBinding(target: .NamePattern(parameter.name), kind: parameter.kind, annotation: parameter.target, fallback: null)]
    }
    let function = model.FunctionValue(form: .DeclarationForm, asynchronous: false, name: stmt.name, type_parameters: implementation.type_parameters, parameters:, result: implementation.result, body: .ArrowBlock(implementation.body), generator: false)
    guard let mapped = rename.function_value(function, symbols) else { return null }
    var out = mapped
    out.name = symbol
    guard let text = emit_statement(file, .LocalFunction(out), stmt.span) else { return null }
    let writes = rename.writes([.LocalFunction(out)], symbol_set)
    let reads = [name for name in rename.function_references(out, symbol_set) if name != symbol]
    for target in writes {
      return null when target not in writable
    }
    return Built(step: .Define, slot:, initializer: .Function(Routine(text:, reads:, writes:)))
  }
  if let .PendingDeclaration(kind, initializer, slot) = item {
    let symbol = f"m{index}_{slot}"
    var renamed: model.ValueExpression? = null
    if let given = initializer {
      return null unless rename.pure_value(given)
      guard let mapped = rename.expression(given, symbols) else { return null }
      renamed = mapped
    }
    let declarator = model.Declarator(target: .NamePattern(symbol), annotation: null, initializer: renamed)
    let statement: model.FunctionStatement = .Declaration(kind, [declarator])
    guard let text = emit_statement(file, statement, stmt.span) else { return null }
    let refs = rename.references([statement], symbol_set)
    return Built(step: .Declare(refs), slot:, initializer: .Computed(kind != .Const, text))
  }
  if let .PendingDefault(expression, slot) = item {
    let symbol = f"m{index}_{slot}"
    return null unless rename.pure_value(expression)
    guard let mapped = rename.expression(expression, symbols) else { return null }
    let declarator = model.Declarator(target: .NamePattern(symbol), annotation: null, initializer: mapped)
    let statement: model.FunctionStatement = .Declaration(.Const, [declarator])
    guard let text = emit_statement(file, statement, stmt.span) else { return null }
    let refs = rename.references([statement], symbol_set)
    return Built(step: .Declare(refs), slot:, initializer: .Computed(false, text))
  }
  if let .PendingEffect(inner) = item {
    guard let mapped = rename.statement(inner, symbols) else { return null }
    guard let text = emit_statement(file, mapped, stmt.span) else { return null }
    let refs = rename.references([mapped], symbol_set)
    let writes = rename.writes([mapped], symbol_set)
    return Built(.Run(text, refs, writes), -1, null)
  }
  Built(Leaf, -1, null)
}

pure prepare(graph: List[GraphModule], files: List[model.Parsed], pending: List[Pending], index: Int) -> Prepared? {
  let file = files[index]
  let module = graph[index]
  var symbols: Map[Str] = {}
  var visible = []
  for j in range(module.values.len()) {
    let name = module.values[j].name
    return null when name == "" or name in visible
    symbols[name] = f"m{index}_{j}"
    visible += [f"m{index}_{j}"]
  }
  for imported in module.imports {
    guard let symbol = binding(graph, index, imported.local) else {
      return Prepared(steps: [], initializers: [], skip: true)
    }
    symbols[imported.local] = symbol
    visible += [symbol]
  }
  var symbol_set: Set[Str] = set.empty()
  for item in visible { symbol_set = symbol_set.add(item) }
  var general = false
  for item in pending {
    if general_item(item) { general = true }
  }
  if general {
    for item in visible {
      return null when mentions(file.source.text, item)
    }
  }
  var writable: Set[Str] = set.empty()
  var initializers: List[Initializer] = []
  for j in range(module.values.len()) {
    let initializer = module.values[j].initializer
    initializers += [initializer]
    if initializer is .Mutable(_) { writable = writable.add(f"m{index}_{j}") }
    if let .Computed(reassignable, _) = initializer {
      if reassignable { writable = writable.add(f"m{index}_{j}") }
    }
  }
  let steps: List[Step] = collect {
    for position in range(file.statements.len()) {
      let stmt = file.statements[position]
      let item = if position < pending.len() { pending[position] } else { Skip }
      guard let built = prepare_step(file, index, stmt, item, symbols, symbol_set, writable) else { return null }
      if built.slot >= 0 {
        return null when built.slot >= initializers.len()
        if let replacement = built.initializer {
          if let .Computed(reassignable, _) = replacement {
            if reassignable { writable = writable.add(f"m{index}_{built.slot}") }
          }
          initializers[built.slot] = replacement
        }
      }
      yield built.step
    }
  }
  Prepared(steps:, initializers:, skip: false)
}

## Bundle the reachable parsed files with the entry first and host print effects.
export pure bundle(files: List[model.Parsed], edges: Map[Str]) -> LinkResult {
  return LinkResult(Invalid, "") when files.is_empty()
  let entry = files[0].source.name
  var graph = []
  var pending: List[List[Pending]] = []
  var statement_rows: List[List[sourcemap.Anchor]] = []
  var value_rows: List[List[sourcemap.Anchor]] = []
  for file in files {
    return LinkResult(Invalid, "") unless file.diagnostics.is_empty()
    return LinkResult(Unsupported, "") when type_argument_call(file)
    let name = file.source.name
    let types = type_names(file)
    let source_lines = locations.line_starts(file.source.text)
    let statement_anchors = collect {
      for stmt in file.statements {
        let point = locations.locate_lines(file.source.text, source_lines, stmt.span) ?? locations.origin
        yield sourcemap.Anchor(line: point.line, column: point.column)
      }
    }
    statement_rows += [statement_anchors]
    var value_anchors: List[sourcemap.Anchor] = []
    var module = GraphModule(name:, values: [], imports: [], exports: [], stars: [], prints: [], unsupported_effect: false, steps: [])
    var items: List[Pending] = []
    for position in range(file.statements.len()) {
      let stmt = file.statements[position]
      let anchor = statement_anchors[position]
      if stmt.kind is .ExportInteger(_) {
        return LinkResult(Unsupported, "") when stmt.name in ["eval", "arguments"]
        guard let number = stmt.value.parse_int() else { return LinkResult(Unsupported, "") }
        return LinkResult(Unsupported, "") when stmt.value != f"{number}"
        module.values += [Value(stmt.name, .Fixed(number))]
        value_anchors += [anchor]
        module.exports += [Export(name: stmt.name, local: stmt.name)]
        items += [Skip]
      } else if let .Constant(call) = stmt.kind {
        return LinkResult(Unsupported, "") when stmt.specifier != "" or stmt.name in ["eval", "arguments"]
        if let .Access(source, segments) = call.argument {
          return LinkResult(Unsupported, "") unless segments.is_empty()
          module.values += [Value(stmt.name, .ReadBinding(source))]
          value_anchors += [anchor]
        } else if call.argument == .NumericArgument {
          guard let number = stmt.value.parse_int() else { return LinkResult(Unsupported, "") }
          return LinkResult(Unsupported, "") when stmt.value != f"{number}"
          module.values += [Value(stmt.name, .Fixed(number))]
          value_anchors += [anchor]
        } else { return LinkResult(Unsupported, "") }
        items += [Skip]
      } else if let .ExportLet(number) = stmt.kind {
        return LinkResult(Unsupported, "") when stmt.name in ["eval", "arguments"]
        module.values += [Value(stmt.name, .Mutable(number))]
        value_anchors += [anchor]
        module.exports += [Export(name: stmt.name, local: stmt.name)]
        items += [Skip]
      } else if let .ExportSetter(setter) = stmt.kind {
        return LinkResult(Unsupported, "") when stmt.name in ["eval", "arguments"]
        module.values += [Value(stmt.name, .Setter(setter))]
        value_anchors += [anchor]
        module.exports += [Export(name: stmt.name, local: stmt.name)]
        items += [Skip]
      } else if stmt.kind == .ExportAll {
        return LinkResult(Unsupported, "") when stmt.name != ""
        guard let target = edges.get(edge_key(name, stmt.specifier)) else { return LinkResult(Invalid, "") }
        module.stars += [target]
        items += [Skip]
      } else if stmt.kind is .Import(_) or stmt.kind == .Reexport or stmt.kind == .DefaultImport {
        guard let target = edges.get(edge_key(name, stmt.specifier)) else { return LinkResult(Invalid, "") }
        return LinkResult(Unsupported, "") when (stmt.kind is .Import(_) or stmt.kind == .DefaultImport) and stmt.name in ["eval", "arguments"]
        var local = stmt.name
        var original = stmt.value
        if original == "" { original = stmt.name }
        if stmt.kind == .Reexport {
          local = f":{stmt.name}"
          module.exports += [Export(name: stmt.name, local:)]
        }
        module.imports += [Import(local:, module: target, name: original)]
        items += [Skip]
      } else if stmt.kind is .PrintInteger(_) or stmt.kind is .Invoke(_) or stmt.kind == .SideEffectImport or stmt.kind == .ModuleMarker {
        items += [Skip]
      } else if stmt.kind == .Print {
        module.prints += [stmt.name]
        items += [Skip]
      } else if stmt.kind == .LocalExport {
        let local = if stmt.value != "" { stmt.value } else { stmt.name }
        if local not in types { module.exports += [Export(name: stmt.name, local:)] }
        items += [Skip]
      } else if let .ModuleStatement(exported, inner) = stmt.kind {
        if let .LocalFunction(function) = inner {
          return LinkResult(Unsupported, "") when stmt.name in ["eval", "arguments"]
          let slot = module.values.len()
          module.values += [Value(stmt.name, .Function(Routine(text: "", reads: [], writes: [])))]
          value_anchors += [anchor]
          if exported { module.exports += [Export(name: stmt.name, local: stmt.name)] }
          items += [PendingRoutine(function, slot)]
        } else if let .Declaration(kind, declarators) = inner {
          return LinkResult(Unsupported, "") when declarators.len() != 1
          guard let declared = rename.pattern_name(declarators[0].target) else { return LinkResult(Unsupported, "") }
          return LinkResult(Unsupported, "") when declared in ["eval", "arguments"]
          let slot = module.values.len()
          module.values += [Value(declared, .Computed(kind != .Const, ""))]
          value_anchors += [anchor]
          if exported { module.exports += [Export(name: declared, local: declared)] }
          items += [PendingDeclaration(kind, declarators[0].initializer, slot)]
        } else if let .Evaluate(_) = inner {
          return LinkResult(Unsupported, "") when exported
          items += [PendingEffect(inner)]
        } else {
          return LinkResult(Unsupported, "")
        }
      } else if let .ExportDefault(expression) = stmt.kind {
        return LinkResult(Unsupported, "") when stmt.name != "default"
        let slot = module.values.len()
        module.values += [Value("default", .Computed(false, ""))]
        value_anchors += [anchor]
        module.exports += [Export(name: "default", local: "default")]
        items += [PendingDefault(expression, slot)]
      } else if let .Implementation(implementation) = stmt.kind {
        return LinkResult(Unsupported, "") when implementation.default_export or stmt.name in ["eval", "arguments"]
        let slot = module.values.len()
        module.values += [Value(stmt.name, .Function(Routine(text: "", reads: [], writes: [])))]
        value_anchors += [anchor]
        module.exports += [Export(name: stmt.name, local: stmt.name)]
        items += [PendingImplementation(implementation, slot)]
      } else {
        return LinkResult(Unsupported, "")
      }
    }
    graph += [module]
    pending += [items]
    value_rows += [value_anchors]
  }
  var index = 0
  while index < graph.len() {
    guard let prepared = prepare(graph, files, pending[index], index) else { return LinkResult(Unsupported, "") }
    if !prepared.skip {
      graph[index].steps = prepared.steps
      var j = 0
      while j < graph[index].values.len() {
        graph[index].values[j].initializer = prepared.initializers[j]
        j += 1
      }
    }
    index += 1
  }
  render(graph, entry, files, edges, statement_rows, value_rows)
}
