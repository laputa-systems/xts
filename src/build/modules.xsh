##! Link a bounded typed module graph.
use src.core.model
use src.emit.printer

## Runtime declarations retained by the integer module linker.
export enum Initializer { Fixed(Int), Mutable(Int), Setter(model.Setter), ReadBinding(Str) }
## A binding has one initializer shared by all import aliases.
export type Value = {name: Str, initializer: Initializer}
## A local alias for a named export.
export type Import = {local: Str, module: Str, name: Str}
## A named export of a local binding.
export type Export = {name: Str, local: Str}
## A module with integer bindings and entry print effects.
export type GraphModule = {name: Str, values: List[Value], imports: List[Import], exports: List[Export], stars: List[Str], prints: List[Str], unsupported_effect: Bool}
## Linking outcome.
export enum LinkStatus { Linked, Invalid, Unsupported }
## Generated code or failure.
export type LinkResult = {status: LinkStatus, code: Str}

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
pure entry_exports(graph: List[GraphModule], root: Int) -> LinkResult {
  var pending = [root]
  var cursor = 0
  var names: Set[Str] = set.empty()
  var code = ""
  while cursor < pending.len() {
    let index = pending[cursor]
    cursor += 1
    for item in graph[index].exports {
      continue when item.name in names or (index != root and item.name == "default")
      names = names.add(item.name)
      guard let symbol = binding(graph, root, item.name, exported: true) else {
        # Imports and explicit re-exports have already been validated. Only
        # ambiguous star candidates can be omitted from the namespace.
        return LinkResult(Invalid, "") when index == root
        continue
      }
      code += "export { " + symbol + " as " + item.name + " };\n"
    }
    for star in graph[index].stars {
      let target = module_index(graph, star)
      return LinkResult(Invalid, "") when target < 0
      if target not in pending { pending += [target] }
    }
  }
  if code == "" and !graph[root].stars.is_empty() { code = "export {};\n" }
  LinkResult(Linked, code)
}

type Frame = {index: Int, next: Int}

enum BoundSetter { ParameterWrite, ModuleWrite(Str, Bool) }

pure effects(graph: List[GraphModule], files: List[model.Parsed], edges: Map[Str], setters: Map[BoundSetter]) -> LinkResult {
  var stack = [Frame(index: 0, next: 0)]
  var seen: Set[Int] = set.empty()
  seen = seen.add(0)
  var initialized: Set[Str] = set.empty()
  var code = ""
  while !stack.is_empty() {
    let top = stack.len() - 1
    let index = stack[top].index
    let statements = files[index].statements
    let next = stack[top].next
    if next < statements.len() {
      stack[top].next += 1
      let stmt = statements[next]
      continue unless stmt.kind is .Import(_) or stmt.kind in [model.Reexport, model.ExportAll, model.SideEffectImport]
      if stmt.kind is .Import(_) and stmt.name not in graph[index].prints {
        var used = false
        for use_site in statements {
          if use_site.kind is .Invoke(_) and use_site.name == stmt.name { used = true; break }
        }
        if !used {
          for value in graph[index].values {
            if value.initializer == .ReadBinding(stmt.name) { used = true; break }
          }
        }
        continue unless used
      }
      guard let target = edges.get(edge_key(graph[index].name, stmt.specifier)) else { return LinkResult(Invalid, "") }
      let child = module_index(graph, target)
      return LinkResult(Invalid, "") when child < 0
      continue when child in seen
      seen = seen.add(child)
      stack += [Frame(index: child, next: 0)]
      continue
    }
    stack = stack[0..top]
    var slot = 0
    for stmt in statements {
      if stmt.kind is .ExportInteger(_) or stmt.kind is .ExportLet(_) {
        initialized = initialized.add(f"m{index}_{slot}")
        slot += 1
      } else if stmt.kind is .Constant(_) {
        if let .ReadBinding(source) = graph[index].values[slot].initializer {
          guard let target = binding(graph, index, source) else { return LinkResult(Invalid, "") }
          return LinkResult(Unsupported, "") when target not in initialized
          let symbol = f"m{index}_{slot}"
          code += f"const {symbol} = {target};\n"
          initialized = initialized.add(symbol)
          slot += 1
        } else { return LinkResult(Invalid, "") }
      } else if stmt.kind is .ExportSetter(_) {
        slot += 1
      } else if let .Invoke(argument) = stmt.kind {
        guard let symbol = binding(graph, index, stmt.name) else { return LinkResult(Invalid, "") }
        guard let setter = setters.get(symbol) else { return LinkResult(Unsupported, "") }
        if let .ModuleWrite(target, takes_argument) = setter {
          return LinkResult(Unsupported, "") when target not in initialized or takes_argument != (argument != null)
        } else if argument == null {
          return LinkResult(Unsupported, "")
        }
        code += printer.invocation(symbol, argument) + "\n"
      } else if let .PrintInteger(number) = stmt.kind {
        code += f"print({number});\n"
      } else if stmt.kind == .Print {
        guard let symbol = binding(graph, index, stmt.name) else { return LinkResult(Invalid, "") }
        return LinkResult(Unsupported, "") when symbol not in initialized
        code += f"print({symbol});\n"
      }
    }
  }
  LinkResult(Linked, code)
}

## Link reachable modules and reject unsupported effects.
export pure link(graph: List[GraphModule], entry: Str) -> LinkResult {
  render(graph, entry, [], {})
}

pure render(graph: List[GraphModule], entry: Str, files: List[model.Parsed], edges: Map[Str]) -> LinkResult {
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
  var code = ""
  var i = 0
  while i < graph.len() {
    if i in reachable {
      var j = 0
      while j < graph[i].values.len() {
        let symbol = f"m{i}_{j}"
        let initializer = graph[i].values[j].initializer
        if let .Fixed(number) = initializer {
          code += f"const {symbol} = {number};\n"
        } else if let .Mutable(number) = initializer {
          code += f"let {symbol} = {number};\n"
        } else if initializer is .ReadBinding(_) {
          return LinkResult(Unsupported, "") when files.is_empty()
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
        }
        j += 1
      }
    }
    i += 1
  }
  if !files.is_empty() {
    let result = effects(graph, files, edges, setters)
    return result unless result.status == .Linked
    let exports = entry_exports(graph, root)
    return exports unless exports.status == .Linked
    return LinkResult(Linked, code + result.code + exports.code)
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

## Bundle the reachable parsed files with the entry first and host print effects.
export pure bundle(files: List[model.Parsed], edges: Map[Str]) -> LinkResult {
  return LinkResult(Invalid, "") when files.is_empty()
  let entry = files[0].source.name
  var graph = []
  for file in files {
    return LinkResult(Invalid, "") unless file.diagnostics.is_empty()
    let name = file.source.name
    var module = GraphModule(name:, values: [], imports: [], exports: [], stars: [], prints: [], unsupported_effect: false)
    for stmt in file.statements {
      if stmt.kind is .ExportInteger(_) {
        return LinkResult(Unsupported, "") when stmt.name in ["eval", "arguments"]
        guard let number = stmt.value.parse_int() else { return LinkResult(Unsupported, "") }
        return LinkResult(Unsupported, "") when stmt.value != f"{number}"
        module.values += [Value(stmt.name, .Fixed(number))]
        module.exports += [Export(name: stmt.name, local: stmt.name)]
      } else if let .Constant(call) = stmt.kind {
        return LinkResult(Unsupported, "") when stmt.specifier != "" or stmt.name in ["eval", "arguments"]
        if let .Access(source, segments) = call.argument {
          return LinkResult(Unsupported, "") unless segments.is_empty()
          module.values += [Value(stmt.name, .ReadBinding(source))]
        } else { return LinkResult(Unsupported, "") }
      } else if let .ExportLet(number) = stmt.kind {
        return LinkResult(Unsupported, "") when stmt.name in ["eval", "arguments"]
        module.values += [Value(stmt.name, .Mutable(number))]
        module.exports += [Export(name: stmt.name, local: stmt.name)]
      } else if let .ExportSetter(setter) = stmt.kind {
        return LinkResult(Unsupported, "") when stmt.name in ["eval", "arguments"]
        module.values += [Value(stmt.name, .Setter(setter))]
        module.exports += [Export(name: stmt.name, local: stmt.name)]
      } else if stmt.kind == .ExportAll {
        return LinkResult(Unsupported, "") when stmt.name != ""
        guard let target = edges.get(edge_key(name, stmt.specifier)) else { return LinkResult(Invalid, "") }
        module.stars += [target]
      } else if stmt.kind is .Import(_) or stmt.kind == .Reexport {
        guard let target = edges.get(edge_key(name, stmt.specifier)) else { return LinkResult(Invalid, "") }
        return LinkResult(Unsupported, "") when stmt.kind is .Import(_) and stmt.name in ["eval", "arguments"]
        var local = stmt.name
        var original = stmt.value
        if original == "" { original = stmt.name }
        if stmt.kind == .Reexport {
          local = f":{stmt.name}"
          module.exports += [Export(name: stmt.name, local:)]
        }
        module.imports += [Import(local:, module: target, name: original)]
      } else if stmt.kind is .PrintInteger(_) or stmt.kind is .Invoke(_) or stmt.kind == .SideEffectImport or stmt.kind == .ModuleMarker {
        continue
      } else if stmt.kind == .Print {
        module.prints += [stmt.name]
      } else {
        return LinkResult(Unsupported, "")
      }
    }
    graph += [module]
  }
  render(graph, entry, files, edges)
}
