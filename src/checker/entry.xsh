##! Entry-module semantic diagnostics decided after the parser builds statements.
use src.core.model
use src.scanner.scanner

pure chain_visible(declared: List[Int], site: List[Int]) -> Bool {
  return false when declared.len() > site.len()
  for index in range(declared.len()) { return false when declared[index] != site[index] }
  true
}

pure resolved_immutable(name: Str, scopes: List[Int], context: scanner.CursorContext) -> model.ImmutableDeclaration? {
  var best = -1
  var found: model.ImmutableDeclaration? = null
  for declaration in context.immutable_decls {
    continue unless declaration.name == name
    continue unless chain_visible(declaration.scopes, scopes)
    if declaration.scopes.len() > best {
      best = declaration.scopes.len()
      found = declaration
    }
  }
  guard let resolved = found else { return null }
  for binding in context.bindings {
    continue unless binding.name == name
    continue unless chain_visible(binding.scopes, scopes)
    if binding.scopes.len() > best { return null }
  }
  resolved
}

pure immutable_code(kind: Str) -> Str {
  if kind == "const" { return "TS2588" }
  if kind == "function" { return "TS2630" }
  if kind == "class" { return "TS2629" }
  if kind == "enum" { return "TS2628" }
  if kind == "namespace" { return "TS2631" }
  if kind == "import" { return "TS2632" }
  ""
}

pure immutable_message(name: Str, kind: Str) -> Str {
  if kind == "const" { return f"Cannot assign to '{name}' because it is a constant." }
  if kind == "function" { return f"Cannot assign to '{name}' because it is a function." }
  if kind == "class" { return f"Cannot assign to '{name}' because it is a class." }
  if kind == "enum" { return f"Cannot assign to '{name}' because it is an enum." }
  if kind == "namespace" { return f"Cannot assign to '{name}' because it is a namespace." }
  if kind == "import" { return f"Cannot assign to '{name}' because it is an import." }
  ""
}

pure sort_diagnostics(items: List[model.Diagnostic]) -> List[model.Diagnostic] {
  var sorted: List[model.Diagnostic] = []
  for item in items {
    var at = sorted.len()
    var index = 0
    while index < sorted.len() {
      guard item.span.start >= sorted[index].span.start else {
        at = index
        break
      }
      index += 1
    }
    sorted = sorted[..at] + [item] + sorted[at..sorted.len()]
  }
  sorted
}

## Semantic diagnostics for one entry module decided after its statements are built.
export pure checks(source: model.Source, context: scanner.CursorContext) -> List[model.Diagnostic] {
  let found = collect {
    for site in context.assign_sites {
      guard let resolved = resolved_immutable(site.name, site.scopes, context) else { continue }
      let code = immutable_code(resolved.kind)
      continue when code == ""
      yield model.Diagnostic(category: .Semantic, code:, message: immutable_message(site.name, resolved.kind), file: source.id, span: site.span)
    }
  }
  sort_diagnostics(found)
}
