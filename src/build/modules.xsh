##! Link a bounded typed module graph.
use src.core.model

## An integer-valued local binding.
export type Value = {name: Str, value: Int}
## A local alias for a named export.
export type Import = {local: Str, module: Str, name: Str}
## A named export of a local binding.
export type Export = {name: Str, local: Str}
## A module with integer bindings and entry print effects.
export type GraphModule = {name: Str, values: List[Value], imports: List[Import], exports: List[Export], prints: List[Str], unsupported_effect: Bool}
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

pure binding(graph: List[GraphModule], start: Int, name: Str) -> Str? {
  var index = start
  var local = name
  var seen = []
  while true {
    let key = f"{index}:{local}"
    return null when key in seen
    seen += [key]
    let module = graph[index]
    var i = 0
    while i < module.values.len() {
      return f"m{index}_{i}" when module.values[i].name == local
      i += 1
    }
    var imported = false
    for item in module.imports {
      if item.local == local {
        let target = module_index(graph, item.module)
        return null when target < 0
        var exported = null
        for item_export in graph[target].exports {
          if item_export.name == item.name {
            return null when exported != null
            exported = item_export.local
          }
        }
        guard let selected = exported else { return null }
        index = target
        local = selected
        imported = true
        break
      }
    }
    return null unless imported
  }
  null
}

## Link reachable modules and reject unsupported effects.
export pure link(graph: List[GraphModule], entry: Str) -> LinkResult {
  render(graph, entry, "console.log")
}

pure render(graph: List[GraphModule], entry: Str, output: Str) -> LinkResult {
  let root = module_index(graph, entry)
  return LinkResult(Invalid, "") when root < 0
  var reachable = [root]
  var cursor = 0
  while cursor < reachable.len() {
    let index = reachable[cursor]
    let module = graph[index]
    return LinkResult(Unsupported, "") when module.unsupported_effect
    return LinkResult(Unsupported, "") when index != root and ! module.prints.is_empty()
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
  for name in graph[root].prints {
    guard let resolved = binding(graph, root, name) else { return LinkResult(Invalid, "") }
    code += f"{output}({resolved});\n"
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
    var module = GraphModule(name:, values: [], imports: [], exports: [], prints: [], unsupported_effect: false)
    for stmt in file.statements {
      if stmt.kind == .ExportInteger {
        return LinkResult(Unsupported, "") when name == entry
        guard let number = stmt.value.parse_int() else { return LinkResult(Unsupported, "") }
        return LinkResult(Unsupported, "") when stmt.value != f"{number}"
        module.values += [Value(stmt.name, number)]
        module.exports += [Export(name: stmt.name, local: stmt.name)]
      } else if stmt.kind == .Import or stmt.kind == .Reexport {
        guard let target = edges.get(edge_key(name, stmt.specifier)) else { return LinkResult(Invalid, "") }
        var local = stmt.name
        var original = stmt.value
        if original == "" { original = stmt.name }
        if stmt.kind == .Reexport {
          return LinkResult(Unsupported, "") when name == entry
          local = f":{stmt.name}"
          module.exports += [Export(name: stmt.name, local:)]
        } else if name == entry and local == "print" {
          return LinkResult(Unsupported, "")
        }
        module.imports += [Import(local:, module: target, name: original)]
      } else if stmt.kind == .Print {
        module.prints += [stmt.name]
      } else {
        return LinkResult(Unsupported, "")
      }
    }
    graph += [module]
  }
  render(graph, entry, "print")
}
