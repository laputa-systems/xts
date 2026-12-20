##! Link a bounded typed module graph.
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
    code += f"console.log({resolved});\n"
  }
  LinkResult(Linked, code)
}
