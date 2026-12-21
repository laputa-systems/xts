##! Link a bounded typed module graph.
use src.core.model

## An integer-valued local binding.
export type Value = {name: Str, value: Int}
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

pure binding(graph: List[GraphModule], start: Int, name: Str) -> Str? {
  var pending = [Lookup(index: start, name:, exported: false)]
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

type Frame = {index: Int, next: Int}

pure effects(graph: List[GraphModule], files: List[model.Parsed], edges: Map[Str]) -> LinkResult {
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
      continue unless stmt.kind in [model.Import, model.Reexport, model.ExportAll]
      continue when stmt.kind == .Import and stmt.name not in graph[index].prints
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
      if stmt.kind == .ExportInteger {
        initialized = initialized.add(f"m{index}_{slot}")
        slot += 1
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
    if !files.is_empty() and "print" in locals {
      return LinkResult(Unsupported, "") when index == root or !module.prints.is_empty()
      for stmt in files[index].statements {
        return LinkResult(Unsupported, "") when stmt.kind is .PrintInteger(_)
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
  var code = ""
  var i = 0
  while i < graph.len() {
    if i in reachable {
      var j = 0
      while j < graph[i].values.len() {
        code += f"const m{i}_{j} = {graph[i].values[j].value};\n"
        j += 1
      }
    }
    i += 1
  }
  if !files.is_empty() {
    let result = effects(graph, files, edges)
    return result unless result.status == .Linked
    return LinkResult(Linked, code + result.code)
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
      if stmt.kind == .ExportInteger {
        return LinkResult(Unsupported, "") when name == entry
        guard let number = stmt.value.parse_int() else { return LinkResult(Unsupported, "") }
        return LinkResult(Unsupported, "") when stmt.value != f"{number}"
        module.values += [Value(stmt.name, number)]
        module.exports += [Export(name: stmt.name, local: stmt.name)]
      } else if stmt.kind == .ExportAll {
        return LinkResult(Unsupported, "") when name == entry or stmt.name != ""
        guard let target = edges.get(edge_key(name, stmt.specifier)) else { return LinkResult(Invalid, "") }
        module.stars += [target]
      } else if stmt.kind == .Import or stmt.kind == .Reexport {
        guard let target = edges.get(edge_key(name, stmt.specifier)) else { return LinkResult(Invalid, "") }
        var local = stmt.name
        var original = stmt.value
        if original == "" { original = stmt.name }
        if stmt.kind == .Reexport {
          return LinkResult(Unsupported, "") when name == entry
          local = f":{stmt.name}"
          module.exports += [Export(name: stmt.name, local:)]
        }
        module.imports += [Import(local:, module: target, name: original)]
      } else if stmt.kind is .PrintInteger(_) {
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
