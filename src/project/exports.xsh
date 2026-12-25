##! Whether a name a module exports is a value or only a type, from the project's own sources.
use src.core.model
use src.emit.lowering

## Absent means the module does not declare the name, and Unknown means the sources do not decide it.
export enum Meaning { Value, Inlined, Type, Unknown, Absent }

## The parsed sources by file name, and the project-relative names of files that are not sources (outside), such as generated modules. A relative specifier that names no source, or one the module resolver would decide differently, is not resolved. When whole is true the compile holds the whole program, so a specifier it does not resolve keeps its names as written. esm_packages lists node_modules package directories whose package.json sets "type": "module"; their declaration files have ESNext format and no synthetic default.
export type Project = {sources: Map[model.Parsed], outside: Map[Str] = {}, whole: Bool = false, esm_packages: List[Str] = []}

const depth_limit = 8

pure meaning_rank(found: Meaning, next: Meaning) -> Meaning {
  return next when found == .Absent
  return found when next == .Absent
  return .Unknown when found == .Unknown or next == .Unknown
  return .Value when found == .Value or next == .Value
  if found == .Inlined or next == .Inlined { .Inlined } else { .Type }
}

pure written_default(file: model.Parsed, stmt: model.Statement) -> Bool {
  let head = file.source.text.byte_slice(stmt.span.start, stmt.span.end - stmt.span.start)
  head.starts_with("export default ")
}

pure value_name(stmt: model.Statement, name: Str) -> Bool {
  if let .ModuleStatement(_, inner) = stmt.kind {
    return name in model.lexical_names(inner) or name in model.declared_functions(inner) or name in model.hoisted_vars([inner])
  }
  return stmt.name == name when stmt.kind is .Constant(_) or stmt.kind is .ExportInteger(_) or stmt.kind is .ExportString(_) or stmt.kind is .ExportMemberCall(_, _) or stmt.kind is .ExportConstruction(_, _)
  return stmt.name == name when stmt.kind is .ExportLet(_) or stmt.kind is .ArrowLet(_) or stmt.kind is .ClassDeclared(_) or stmt.kind is .Implementation(_) or stmt.kind is .ExportFunction(_, _)
  return stmt.name == name when stmt.kind is .ExportSetter(_) or stmt.kind is .ExportProcedure(_) or stmt.kind is .DefaultFunction(_) or stmt.kind == .Identity
  false
}

pure inlined_enum(stmt: model.Statement) -> Bool {
  if let .ModuleStatement(_, inner) = stmt.kind { return inner is .EnumDeclaration(_, _, true) }
  false
}

pure type_name(stmt: model.Statement, name: Str) -> Bool {
  return false unless stmt.name == name
  if let .ModuleStatement(_, inner) = stmt.kind { return !model.instantiated(inner) }
  stmt.kind is .Interface(_) or stmt.kind is .Generic(_) or stmt.kind is .TemplateInterface(_) or stmt.kind is .GenericInterface(_) or stmt.kind is .AmbientInterface(_) or stmt.kind is .TypeAlias(_)
}

## The project-relative path a relative specifier written in importer names as written, or an empty name for a package specifier or a path above the project root.
export pure literal_of(importer: Str, specifier: Str) -> Str {
  return "" unless specifier.starts_with("./") or specifier.starts_with("../")
  let folders = importer.split("/")
  var parts = folders[..folders.len() - 1]
  for piece in specifier.split("/") {
    continue when piece == "."
    if piece == ".." {
      return "" when parts.is_empty()
      parts = parts[..parts.len() - 1]
    } else {
      parts += [piece]
    }
  }
  parts.join("/")
}

## The project-relative .ts name that a relative specifier written in importer names, or an empty name for a package specifier, a path above the project root or a declaration file.
export pure path_of(importer: Str, specifier: Str) -> Str {
  var path = literal_of(importer, specifier)
  return "" when path == "" or model.declaration_file(path)
  if path.ends_with(".js") {
    path = path.byte_slice(0, path.byte_len() - 3) + ".ts"
  } else if !path.ends_with(".ts") {
    path += ".ts"
  }
  path
}

## The project-relative name of the file outside the sources that a relative specifier written in importer names, or an empty name when it names a source or no file.
export pure external_of(project: Project, importer: Str, specifier: Str) -> Str {
  let literal = literal_of(importer, specifier)
  return "" when literal == "" or literal not in project.outside or path_of(importer, specifier) in project.sources
  literal
}

pure resolved(project: Project, importer: Str, specifier: Str) -> Str {
  let path = path_of(importer, specifier)
  return path when path in project.sources
  let literal = literal_of(importer, specifier)
  if literal == "" {
    return "" unless project.whole
    let base = "node_modules/" + specifier
    for candidate in [f"{base}.ts", f"{base}.tsx", f"{base}.d.ts", f"{base}/index.ts", f"{base}/index.tsx", f"{base}/index.d.ts"] {
      return candidate when candidate in project.sources
    }
    return ""
  }
  let bare = if literal.ends_with(".js") { literal.byte_slice(0, literal.byte_len() - 3) } else { literal }
  var candidates = [f"{bare}.tsx", f"{bare}.d.ts", f"{literal}/index.ts", f"{literal}/index.tsx", f"{literal}/index.d.ts", literal]
  if literal.ends_with(".mjs") or literal.ends_with(".cjs") {
    let stem = literal.byte_slice(0, literal.byte_len() - 3)
    let kind = literal.byte_slice(literal.byte_len() - 3, 1)
    candidates = [f"{stem}{kind}ts", f"{stem}d.{kind}ts"]
  }
  for candidate in candidates { return candidate when candidate in project.sources }
  ""
}

pure entity_meaning(file: model.Parsed, stmt: model.Statement) -> Meaning {
  if let .ModuleStatement(_, .EntityImport(_, path)) = stmt.kind {
    if let real = lowering.entity_value(path, [lowering.module_scope(file.statements)]) { return if real { .Value } else { .Type } }
  }
  .Unknown
}

enum Target { Runtime, OnlyType, Open, Forbidden }

type Resolution = {target: Target, space: Bool}

type Match = {seen: Bool, target: Target, space: Bool}

pure unresolved() -> Resolution {
  Resolution(.Open, false)
}

pure no_match() -> Match {
  Match(seen: false, target: .Open, space: false)
}

pure add_match(found: Match, next: Resolution) -> Match {
  guard found.seen else { return Match(seen: true, ...next) }
  if found.target == .Forbidden or next.target == .Forbidden { return Match(seen: true, target: .Forbidden, space: false) }
  return found when found.target == .Runtime
  if next.target == .Runtime { return Match(seen: true, target: .Runtime, space: found.space or next.space) }
  if found.target == .Open or next.target == .Open { return Match(seen: true, target: .Open, space: found.space or next.space) }
  Match(seen: true, target: .OnlyType, space: found.space or next.space)
}

pure finish_match(found: Match) -> Resolution {
  guard found.seen else { return unresolved() }
  Resolution(found.target, found.space)
}

pure bare_resolution(resolution: Resolution) -> Resolution {
  return resolution when resolution.target == .Forbidden
  return unresolved() unless resolution.space
  resolution
}

pure member_named(item: model.FunctionStatement, name: Str) -> Bool {
  if let .NamespaceDeclaration(own, _, _) = item { return own == name }
  if let .EnumDeclaration(own, _, _) = item { return own == name }
  if let .EntityImport(own, _) = item { return own == name }
  if let .Erased(names, _) = item { return name in names }
  if let .LocalFunction(function) = item { return function.name == name }
  if let .LocalClass(own, _) = item { return own == name }
  if let .LocalInterface(own, _) = item { return own == name }
  if let .LocalType(own, _) = item { return own == name }
  if let .Declaration(_, declarators) = item {
    for declarator in declarators {
      return true when name in model.pattern_names(declarator.target)
    }
  }
  false
}

pure namespace_path(project: Project, file: model.Parsed, members: List[model.NamespaceMember], path: List[Str], depth: Int) -> Resolution {
  return unresolved() when depth > depth_limit or path.is_empty()
  var found = no_match()
  for member in members {
    guard member.exported else { continue }
    continue unless member_named(member.statement, path[0])
    found = add_match(found, member_resolution(project, file, member.statement, path, depth + 1))
  }
  finish_match(found)
}

pure member_resolution(project: Project, file: model.Parsed, item: model.FunctionStatement, path: List[Str], depth: Int) -> Resolution {
  if let .NamespaceDeclaration(_, nested, _) = item {
    if path.len() == 1 {
      return Resolution(.Runtime, true) when model.instantiated(item)
      return Resolution(.OnlyType, true)
    }
    return namespace_path(project, file, nested, path[1..], depth + 1)
  }
  if let .EnumDeclaration(_, entries, constant) = item {
    if path.len() == 1 {
      return Resolution(.OnlyType, true) when constant
      return Resolution(.Runtime, true)
    }
    if path.len() == 2 {
      for entry in entries {
        return Resolution(.Runtime, false) when entry.key == path[1]
      }
    }
    return unresolved()
  }
  if let .EntityImport(_, target) = item {
    return resolve_entity(project, file, [@target, @path[1..]], false, depth + 1)
  }
  if let .Erased(names, .Space) = item {
    if path.len() == 1 {
      return Resolution(.OnlyType, true) when names.is_empty()
      return Resolution(.Runtime, true)
    }
    return Resolution(.OnlyType, false) when names.is_empty()
    return unresolved()
  }
  return unresolved() when path.len() > 1
  if item is .LocalInterface(_, _) or item is .LocalType(_, _) { return Resolution(.OnlyType, false) }
  if item is .LocalFunction(_) or item is .LocalClass(_, _) or item is .Declaration(_, _) { return Resolution(.Runtime, false) }
  unresolved()
}

pure module_entry_named(stmt: model.Statement, inner: model.FunctionStatement, name: Str) -> Bool {
  return true when member_named(inner, name)
  return true when stmt.name == name and inner is .Erased(_, .Space)
  false
}

pure exported_bare(project: Project, module: Str, name: Str, depth: Int) -> Resolution {
  return unresolved() when depth > depth_limit
  guard let file = project.sources.get(module) else { return unresolved() }
  return unresolved() unless file.diagnostics.is_empty()
  var found = no_match()
  for stmt in file.statements {
    if let .ModuleStatement(exported, inner) = stmt.kind {
      continue when ! exported or ! module_entry_named(stmt, inner, name)
      if let .EntityImport(_, target) = inner {
        found = add_match(found, resolve_entity(project, file, target, true, depth + 1))
      } else {
        found = add_match(found, member_resolution(project, file, inner, [name], depth + 1))
      }
    } else if stmt.kind == .LocalExport and stmt.name == name {
      found = add_match(found, resolve_entity(project, file, [stmt.value], true, depth + 1))
    } else if stmt.kind == .Reexport and stmt.name == name {
      let original = if stmt.value != "" { stmt.value } else { name }
      let target = resolved(project, module, stmt.specifier)
      if target != "" { found = add_match(found, exported_bare(project, target, original, depth + 1)) }
    } else if stmt.kind is .TypeOnly(.NamedExport) and stmt.name == name {
      found = add_match(found, Resolution(.OnlyType, false))
    }
  }
  if !found.seen {
    for stmt in file.statements {
      if stmt.kind == .ExportAll and stmt.name == "" {
        let target = resolved(project, module, stmt.specifier)
        if target != "" { found = add_match(found, exported_bare(project, target, name, depth + 1)) }
      } else if stmt.kind is .TypeOnly(.StarExport) and stmt.name == "" {
        let target = resolved(project, module, stmt.specifier)
        if target != "" {
          let deeper = exported_bare(project, target, name, depth + 1)
          if deeper.target != .Open { found = add_match(found, Resolution(.OnlyType, false)) }
        }
      }
    }
  }
  finish_match(found)
}

pure module_path(project: Project, module: Str, path: List[Str], depth: Int) -> Resolution {
  return unresolved() when depth > depth_limit or path.is_empty()
  guard let file = project.sources.get(module) else { return unresolved() }
  return unresolved() unless file.diagnostics.is_empty()
  var found = no_match()
  for stmt in file.statements {
    if let .ModuleStatement(exported, inner) = stmt.kind {
      continue when ! exported or ! module_entry_named(stmt, inner, path[0])
      if let .EntityImport(_, target) = inner {
        found = add_match(found, resolve_entity(project, file, [@target, @path[1..]], false, depth + 1))
      } else {
        found = add_match(found, member_resolution(project, file, inner, path, depth + 1))
      }
    } else if stmt.kind == .LocalExport and stmt.name == path[0] {
      found = add_match(found, resolve_entity(project, file, [stmt.value, @path[1..]], false, depth + 1))
    } else if stmt.kind == .Reexport and stmt.name == path[0] {
      let original = if stmt.value != "" { stmt.value } else { path[0] }
      let target = resolved(project, module, stmt.specifier)
      if target != "" {
        var next = [original]
        if path.len() > 1 { next += path[1..] }
        found = add_match(found, module_path(project, target, next, depth + 1))
      }
    }
  }
  if path.len() == 1 {
    let meaning = exported_meaning(project, module, path[0], depth + 1)
    if meaning == .Value {
      found = add_match(found, Resolution(.Runtime, false))
    } else if meaning == .Type or meaning == .Inlined {
      found = add_match(found, Resolution(.OnlyType, false))
    }
  }
  for stmt in file.statements {
    if stmt.kind == .ExportAll and stmt.name == "" {
      let target = resolved(project, module, stmt.specifier)
      if target != "" { found = add_match(found, module_path(project, target, path, depth + 1)) }
    } else if stmt.kind is .TypeOnly(.StarExport) and stmt.name == "" {
      let target = resolved(project, module, stmt.specifier)
      if target != "" {
        let deeper = module_path(project, target, path, depth + 1)
        if deeper.target != .Open { found = add_match(found, Resolution(.OnlyType, false)) }
      }
    }
  }
  finish_match(found)
}

pure imported_entity(project: Project, file: model.Parsed, path: List[Str], depth: Int) -> Resolution {
  for stmt in file.statements {
    if let .ModuleStatement(_, .EntityImport(own, target)) = stmt.kind {
      if own == path[0] {
        var next = [@target]
        if path.len() > 1 { next += path[1..] }
        return resolve_entity(project, file, next, false, depth + 1)
      }
    }
  }
  for stmt in file.statements {
    if stmt.kind is .TypeOnly(.NamedImport) and stmt.name == path[0] {
      return Resolution(.Forbidden, false)
    }
    let namespace = stmt.kind == .NamespaceImport or (stmt.kind is .TypeOnly(.NamedImport) and stmt.value == "*")
    if namespace {
      if stmt.name == path[0] {
        let target = resolved(project, file.source.name, stmt.specifier)
        return unresolved() when target == ""
        return Resolution(.Runtime, true) when path.len() == 1
        return module_path(project, target, path[1..], depth + 1)
      }
    } else if stmt.kind is .Import(_) or stmt.kind == .DefaultImport {
      if stmt.name == path[0] {
        let target = resolved(project, file.source.name, stmt.specifier)
        return unresolved() when target == ""
        let original = if stmt.kind == .DefaultImport { "default" } else if stmt.value != "" { stmt.value } else { stmt.name }
        return exported_bare(project, target, original, depth + 1) when path.len() == 1
        var next = [original]
        next += path[1..]
        return module_path(project, target, next, depth + 1)
      }
    }
  }
  unresolved()
}

pure resolve_entity(project: Project, file: model.Parsed, path: List[Str], bare: Bool, depth: Int) -> Resolution {
  return unresolved() when depth > depth_limit or path.is_empty()
  var result = unresolved()
  if let real = lowering.entity_value(path, [lowering.module_scope(file.statements)]) {
    if real {
      result = Resolution(.Runtime, true)
    } else {
      result = Resolution(.OnlyType, true)
    }
  } else {
    result = imported_entity(project, file, path, depth)
  }
  return result when result.target == .Forbidden
  return bare_resolution(result) when bare
  result
}

pure local_namespace_merged(file: model.Parsed, name: Str) -> Bool {
  for stmt in file.statements {
    if let .ModuleStatement(_, .NamespaceDeclaration(own, _, _)) = stmt.kind {
      if own == name {
        if let .ModuleStatement(_, inner) = stmt.kind { return !model.instantiated(inner) }
      }
    }
  }
  false
}

pure local_const_enum(file: model.Parsed, name: Str) -> Bool {
  for stmt in file.statements {
    if let .ModuleStatement(_, .EnumDeclaration(own, _, constant)) = stmt.kind {
      return true when own == name and constant
    }
  }
  false
}

pure exported_const_enum(project: Project, module: Str, name: Str, depth: Int) -> Bool {
  return false when depth > depth_limit
  guard let file = project.sources.get(module) else { return false }
  return false unless file.diagnostics.is_empty()
  for stmt in file.statements {
    if let .ModuleStatement(exported, inner) = stmt.kind {
      continue unless exported
      if let .EnumDeclaration(own, _, constant) = inner {
        return constant when own == name
      }
      continue
    }
    if stmt.kind == .LocalExport and stmt.name == name {
      return true when local_const_enum(file, stmt.value)
      for other in file.statements {
        if other.name == stmt.value and (other.kind is .Import(_) or other.kind == .DefaultImport) {
          let target = resolved(project, module, other.specifier)
          return false when target == ""
          let original = if other.kind == .DefaultImport { "default" } else if other.value != "" { other.value } else { other.name }
          return true when exported_const_enum(project, target, original, depth + 1)
        }
      }
    } else if stmt.kind == .Reexport and stmt.name == name {
      let original = if stmt.value != "" { stmt.value } else { name }
      let target = resolved(project, module, stmt.specifier)
      if target != "" and exported_const_enum(project, target, original, depth + 1) { return true }
    }
  }
  for stmt in file.statements {
    if stmt.kind == .ExportAll and stmt.name == "" {
      let target = resolved(project, module, stmt.specifier)
      return true when target != "" and exported_const_enum(project, target, name, depth + 1)
    }
  }
  false
}

pure local_meaning(project: Project, file: model.Parsed, local: Str, depth: Int) -> Meaning {
  return .Unknown when depth > depth_limit
  var found: Meaning = .Absent
  let merged_namespace = local_namespace_merged(file, local)
  for stmt in file.statements {
    if stmt.kind is .ModuleStatement(_, .EntityImport(_, _)) and stmt.name == local {
      found = entity_meaning(file, stmt)
    } else if value_name(stmt, local) {
      found = meaning_rank(found, if inlined_enum(stmt) { .Inlined } else { .Value })
    } else if type_name(stmt, local) {
      found = meaning_rank(found, .Type)
    } else if stmt.name == local and stmt.kind == .TypeOnly(.NamedImport) {
      found = meaning_rank(found, .Type)
    } else if stmt.name == local and (stmt.kind is .Import(_) or stmt.kind == .DefaultImport) {
      let target = resolved(project, file.source.name, stmt.specifier)
      let original = if stmt.kind == .DefaultImport { "default" } else if stmt.value != "" { stmt.value } else { local }
      var imported: Meaning = if target == "" { .Unknown } else { exported_meaning(project, target, original, depth + 1) }
      if merged_namespace and target != "" and exported_const_enum(project, target, original, depth + 1) { imported = .Value }
      found = meaning_rank(found, imported)
    } else if stmt.name == local and model.ambient_value(stmt.kind) {
      found = meaning_rank(found, .Value)
    } else if stmt.name == local and stmt.kind == .NamespaceImport {
      found = .Value
    } else if stmt.name == local and model.ambient_declaration(stmt.kind) {
      found = .Unknown
    }
  }
  found
}

## The meaning of name as exported by one statement of file.
export pure statement_meaning(project: Project, file: model.Parsed, stmt: model.Statement, name: Str, depth: Int) -> Meaning {
  let kind = stmt.kind
  if let .ClassDeclared(declaration) = kind {
    return .Absent unless declaration.exported
    return if name == "default" { .Value } else { .Absent } when declaration.default_export
    return if stmt.name == name { .Value } else { .Absent }
  }
  return .Absent when kind is .Overload(_)
  if let .Implementation(implementation) = kind {
    return if name == "default" { .Value } else { .Absent } when implementation.default_export
    return if stmt.name == name { .Value } else { .Absent }
  }
  return if name == "default" { .Value } else { .Absent } when kind is .DefaultFunction(_)
  if let .ModuleStatement(exported, _) = kind {
    return .Type when exported and type_name(stmt, name)
    return entity_meaning(file, stmt) when exported and stmt.name == name and kind is .ModuleStatement(_, .EntityImport(_, _))
    return .Absent unless exported and value_name(stmt, name)
    return if inlined_enum(stmt) { .Inlined } else { .Value }
  }
  if let .ArrowLet(arrow) = kind { return if arrow.exported and stmt.name == name { .Value } else { .Absent } }
  if let .ExportDefault(value) = kind {
    return .Absent unless name == "default"
    if let .ReadName(local) = value { return local_meaning(project, file, local, depth + 1) }
    return .Value
  }
  if let .AmbientVariable(_, exported) = kind { return if exported and stmt.name == name { .Value } else { .Absent } }
  if let .Declare(signature) = kind { return if signature.exported and stmt.name == name { .Value } else { .Absent } }
  if let .Ambient(variable) = kind { return if variable.exported and stmt.name == name { .Value } else { .Absent } }
  if let .AmbientTyped(_, true, _) = kind { return if stmt.name == name { .Value } else { .Absent } }
  if let .AmbientLiteral(_, true, _) = kind { return if stmt.name == name { .Value } else { .Absent } }
  if let .AmbientInitializer(true, _) = kind { return if stmt.name == name { .Value } else { .Absent } }
  if let .AmbientClass(declaration) = kind { return if stmt.name == name { .Value } else { .Absent } when declaration.exported }
  if let .AmbientNamespace(space) = kind { if space.exported { return if stmt.name != name { .Absent } else if model.ambient_value(kind) { .Value } else { .Type } } }
  if kind is .ExportInteger(_) or kind is .ExportString(_) or kind is .ExportMemberCall(_, _) or kind is .ExportConstruction(_, _) or kind is .ExportLet(_) or kind is .ExportFunction(_, _) or kind is .ExportSetter(_) or kind is .ExportProcedure(_) or kind == .Identity {
    return if stmt.name == name { .Value } else { .Absent }
  }
  if kind is .Interface(_) or kind is .Generic(_) or kind is .TemplateInterface(_) or kind is .GenericInterface(_) or kind is .AmbientInterface(_) or kind is .TypeAlias(_) {
    var exported = false
    if let .Interface(shape) = kind { exported = shape.exported }
    if let .Generic(shape) = kind { exported = shape.exported }
    if let .TemplateInterface(template) = kind { exported = template.exported }
    if let .GenericInterface(declaration) = kind { exported = declaration.exported }
    if let .AmbientInterface(declaration) = kind { exported = declaration.exported }
    if let .TypeAlias(alias) = kind { exported = alias.exported }
    return .Absent unless exported
    let default_written = written_default(file, stmt)
    return if name == "default" and default_written { .Type } else { .Absent } when default_written
    return if stmt.name == name { .Type } else { .Absent }
  }
  if kind is .TypeOnly(_) {
    return if (kind == .TypeOnly(.NamedExport) or kind == .TypeOnly(.StarExport)) and stmt.name == name { .Type } else { .Absent }
  }
  if kind == .LocalExport { return if stmt.name == name { local_meaning(project, file, stmt.value, depth + 1) } else { .Absent } }
  if kind == .Reexport {
    return .Absent unless stmt.name == name
    let target = resolved(project, file.source.name, stmt.specifier)
    return .Unknown when target == ""
    return exported_meaning(project, target, if stmt.value != "" { stmt.value } else { name }, depth + 1)
  }
  if kind == .ExportAll { return if stmt.name != "" and stmt.name == name { .Unknown } else { .Absent } }
  return .Absent when kind == .NamespaceExport
  if model.ambient_declaration(kind) or kind == .ExportEquals {
    return if stmt.name == name or kind == .ExportEquals { .Unknown } else { .Absent }
  }
  return .Absent when kind is .Import(_) or kind == .DefaultImport or kind == .NamespaceImport or kind == .SideEffectImport or kind == .ModuleMarker
  return .Absent when kind is .Constant(_) or kind == .Print or kind is .PrintInteger(_) or kind is .Invoke(_) or kind == .IdentifierExpression
  if stmt.name == name and name != "" { .Unknown } else { .Absent }
}

## The meaning of one exported name, with "default" for the default export. A star re-export contributes every name except the default.
export pure exported_meaning(project: Project, module: Str, name: Str, depth = 0) -> Meaning {
  return .Absent when depth > depth_limit
  guard let file = project.sources.get(module) else { return .Unknown }
  return .Unknown unless file.diagnostics.is_empty()
  var found: Meaning = .Absent
  for stmt in file.statements {
    found = meaning_rank(found, statement_meaning(project, file, stmt, name, depth))
  }
  return found unless found == .Absent and name != "default"
  for stmt in file.statements {
    if stmt.kind == .ExportAll and stmt.name == "" {
      let target = resolved(project, module, stmt.specifier)
      return .Unknown when target == ""
      found = meaning_rank(found, exported_meaning(project, target, name, depth + 1))
    } else if stmt.kind == .TypeOnly(.StarExport) and stmt.name == "" {
      let target = resolved(project, module, stmt.specifier)
      return .Unknown when target == ""
      let reached = exported_meaning(project, target, name, depth + 1)
      found = meaning_rank(found, if reached == .Absent or reached == .Unknown { reached } else { .Type })
    }
  }
  found
}

enum DefaultPresence { DefaultPresent, DefaultAbsent, DefaultUnknown }

## A default import whose resolved target module has no default export.
export type DefaultDiagnostic = {unit: Str, code: Str, start: Int, message: Str}

pure syntactic_default(file: model.Parsed, stmt: model.Statement) -> Bool {
  return true when written_default(file, stmt)
  return true when stmt.kind is .DefaultFunction(_)
  if let .Implementation(implementation) = stmt.kind { return true when implementation.default_export }
  if let .ClassDeclared(declaration) = stmt.kind { return true when declaration.default_export }
  let explicit = stmt.kind == .LocalExport or stmt.kind == .Reexport or stmt.kind is .ExportAll or stmt.kind == .TypeOnly(.NamedExport)
  stmt.name == "default" and explicit
}

pure under_node_modules(module: Str) -> Bool {
  module.starts_with("node_modules/") or "/node_modules/" in module
}

pure esm_package(project: Project, module: Str) -> Bool {
  return false unless under_node_modules(module)
  var found = false
  var best = 0
  for package in project.esm_packages {
    let dir = if package.ends_with("/") { package.byte_slice(0, package.byte_len() - 1) } else { package }
    continue when dir == "" or !module.starts_with(dir + "/")
    if !found or dir.byte_len() > best {
      found = true
      best = dir.byte_len()
    }
  }
  found
}

pure implied_esnext(project: Project, module: Str) -> Bool {
  if module.ends_with(".mts") or module.ends_with(".d.mts") or module.ends_with(".mjs") { return true }
  if module.ends_with(".cts") or module.ends_with(".d.cts") or module.ends_with(".cjs") { return false }
  esm_package(project, module)
}

pure has_export_equals(file: model.Parsed) -> Bool {
  for stmt in file.statements {
    return true when stmt.kind == .ExportEquals
  }
  false
}

pure has_es_module_marker(project: Project, file: model.Parsed) -> Bool {
  for stmt in file.statements {
    continue when stmt.kind == .ExportEquals
    return true when statement_meaning(project, file, stmt, "__esModule", 0) != .Absent
  }
  false
}

pure has_synthetic_default(project: Project, module: Str, file: model.Parsed) -> Bool {
  return false when implied_esnext(project, module)
  if model.declaration_file(module) {
    return false when has_es_module_marker(project, file)
    return true
  }
  has_export_equals(file)
}

pure default_status(project: Project, module: Str) -> DefaultPresence {
  guard let file = project.sources.get(module) else { return .DefaultUnknown }
  return .DefaultUnknown unless file.diagnostics.is_empty()
  for stmt in file.statements {
    return .DefaultPresent when syntactic_default(file, stmt)
  }
  guard !has_synthetic_default(project, module, file) else { return .DefaultPresent }
  .DefaultAbsent
}

## Default imports whose resolved target module has no default export, ordered by unit name and source position.
export pure default_diagnostics(project: Project) -> List[DefaultDiagnostic] {
  collect {
    for unit in project.sources.keys() |> sort {
      continue when model.declaration_file(unit)
      let file = project.sources[unit]
      for stmt in file.statements {
        continue unless stmt.kind == .DefaultImport
        let target = resolved(project, unit, stmt.specifier)
        continue when target == ""
        continue when default_status(project, target) != .DefaultAbsent
        guard let site = stmt.name_span else { continue }
        yield DefaultDiagnostic(unit:, code: "TS1192", start: site.start, message: f"Module '\"{stmt.specifier}\"' has no default export.")
      }
    }
  }
}

pure exported_scope(project: Project, module: Str, name: Str, depth: Int) -> lowering.Scope {
  let none = lowering.Scope()
  return none when depth > depth_limit
  guard let file = project.sources.get(module) else { return none }
  for stmt in file.statements {
    if let .ModuleStatement(true, _) = stmt.kind {
      return local_scope(project, file, name, name, depth) when stmt.name == name or value_name(stmt, name)
    } else if stmt.kind == .LocalExport and stmt.name == name {
      return local_scope(project, file, stmt.value, name, depth)
    } else if stmt.kind == .Reexport and stmt.name == name {
      let original = if stmt.value != "" { stmt.value } else { name }
      return lowering.aliased(none, exported_scope(project, resolved(project, module, stmt.specifier), original, depth + 1), original, name)
    } else if let .ExportDefault(.ReadName(local)) = stmt.kind {
      return local_scope(project, file, local, name, depth) when name == "default"
    } else if stmt.name == name and (stmt.kind is .ExportInteger(_) or stmt.kind is .ExportString(_)) {
      return local_scope(project, file, name, name, depth)
    }
  }
  for stmt in file.statements {
    if stmt.kind == .ExportAll and stmt.name == "" and name != "default" {
      let found = exported_scope(project, resolved(project, module, stmt.specifier), name, depth + 1)
      return found when !found.known.is_empty()
    }
  }
  none
}

pure local_scope(project: Project, file: model.Parsed, local: Str, name: Str, depth: Int) -> lowering.Scope {
  let none = lowering.Scope()
  for stmt in file.statements {
    if stmt.name == local and (stmt.kind is .Import(_) or stmt.kind == .DefaultImport) { return lowering.aliased(none, imported_scope(project, file, stmt, depth + 1), local, name) }
  }
  lowering.aliased(none, lowering.declared(none, [member.statement for member in lowering.module_scope(file.statements)]), local, name)
}

pure exported_names(project: Project, module: Str, depth: Int) -> List[Str] {
  return [] when depth > depth_limit
  guard let file = project.sources.get(module) else { return [] }
  collect {
    for stmt in file.statements {
      if stmt.kind is .ModuleStatement(true, _) or stmt.kind == .LocalExport or stmt.kind == .Reexport {
        yield stmt.name
      } else if stmt.kind == .ExportAll and stmt.name == "" {
        yield @exported_names(project, resolved(project, module, stmt.specifier), depth + 1)
      }
    }
  }
}

pure imported_scope(project: Project, file: model.Parsed, stmt: model.Statement, depth: Int) -> lowering.Scope {
  let none = lowering.Scope()
  let target = resolved(project, file.source.name, stmt.specifier)
  return none when target == ""
  if stmt.kind == .NamespaceImport {
    var scope = none
    for name in exported_names(project, target, depth) {
      if f"{stmt.name}.{name}" in file.source.text { scope = lowering.aliased(scope, exported_scope(project, target, name, depth), name, f"{stmt.name}.{name}") }
    }
    return scope
  }
  let original = if stmt.kind == .DefaultImport { "default" } else if stmt.value != "" { stmt.value } else { stmt.name }
  lowering.aliased(none, exported_scope(project, target, original, depth), original, stmt.name)
}

pure script(file: model.Parsed) -> Bool {
  !file.source.name.ends_with(".mts") and !model.has_module_syntax(file.source.text, file.statements)
}

pure global_meanings(project: Project, skipped: Str) -> Map[Meaning] {
  var found: Map[Meaning] = {}
  for name in project.sources.keys() {
    let source = project.sources[name]
    continue when name == skipped or !script(source)
    for stmt in source.statements {
      continue when stmt.name == ""
      let kind = stmt.kind
      var meaning: Meaning = .Absent
      if type_name(stmt, stmt.name) or inlined_enum(stmt) or (kind is .AmbientNamespace(_) and !model.ambient_value(kind)) {
        meaning = .Type
      } else if value_name(stmt, stmt.name) or model.ambient_value(kind) {
        meaning = .Value
      }
      continue when meaning == .Absent
      found[stmt.name] = meaning_rank(found.get(stmt.name) ?? .Absent, meaning)
    }
  }
  found
}

pure declared_names(file: model.Parsed) -> List[Str] {
  collect {
    for stmt in file.statements {
      continue when stmt.kind == .LocalExport or stmt.kind == .Reexport or stmt.kind is .ExportAll or stmt.kind is .ExportDefault(_) or stmt.kind == .NamespaceExport
      continue when stmt.kind is .TypeOnly(.NamedExport) or stmt.kind is .TypeOnly(.StarExport) or stmt.kind == .ModuleMarker or stmt.kind == .SideEffectImport
      yield stmt.name when stmt.name != ""
      if let .ModuleStatement(_, inner) = stmt.kind {
        yield @model.lexical_names(inner)
        yield @model.declared_functions(inner)
        yield @model.hoisted_vars([inner])
      }
    }
  }
}

## What the project decides about the names of one file.
export pure proven_bindings(project: Project, file: model.Parsed) -> lowering.Bindings {
  var values: Map[Bool] = {}
  var scope = lowering.Scope()
  let erased: List[Str] = collect {
    for stmt in file.statements {
      let imported = stmt.kind is .Import(_) or stmt.kind == .DefaultImport
      let typed = stmt.kind is .TypeOnly(.NamedImport)
      continue unless imported or typed or stmt.kind == .Reexport or stmt.kind == .NamespaceImport
      if stmt.kind == .NamespaceImport { values[stmt.name] = true }
      let target = resolved(project, file.source.name, stmt.specifier)
      if target == "" {
        if !typed and project.whole and stmt.specifier != "" {
          values[if imported { stmt.name } else { "export " + stmt.name }] = true
        }
        continue
      }
      if imported or (typed and stmt.value != "*") or stmt.kind == .NamespaceImport {
        scope = lowering.aliased(scope, imported_scope(project, file, stmt, 0), stmt.name, stmt.name)
      }

      continue when typed or stmt.kind == .NamespaceImport

      let original = if stmt.kind == .DefaultImport {
        "default"
      } else if stmt.value != "" {
        stmt.value
      } else {
        stmt.name
      }
      let key = if imported { stmt.name } else { "export " + stmt.name }
      var found = exported_meaning(project, target, original)
      if found == .Absent and (original.byte_at(0) ?? 0) in [34, 39] { found = exported_meaning(project, target, original.byte_slice(1, original.byte_len() - 2)) }
      yield stmt.name when found == .Inlined and imported
      if found == .Value or found == .Absent or found == .Unknown {
        values[key] = true
      } else if found == .Type or found == .Inlined {
        values[key] = false
      }
      if imported and found == .Value and exported_const_enum(project, target, original, 0) {
        values["inline alias " + stmt.name] = true
      }
    }
  }
  let outside = collect {
    for name in project.sources.keys() {
      continue when name == file.source.name or model.declaration_file(name) or !script(project.sources[name])
      yield @[member for member in lowering.module_scope(project.sources[name].statements) if member.statement is .NamespaceDeclaration(_, _, _) or member.statement is .EnumDeclaration(_, _, true)]
    }
  }
  let globals = global_meanings(project, file.source.name)
  let bound = declared_names(file)
  for name in globals.keys() {
    continue when name in bound or name in values
    let meaning = globals.get(name) ?? .Unknown
    if meaning == .Value {
      values[name] = true
    } else if meaning == .Type or meaning == .Inlined {
      values[name] = false
    }
  }
  for stmt in file.statements {
    if let .ModuleStatement(_, .EntityImport(_, path)) = stmt.kind {
      let key = "entity " + path.join(".")
      let resolution = resolve_entity(project, file, path, path.len() == 1, 0)
      if resolution.target == .Forbidden {
        values["refused entity " + path.join(".")] = true
      } else if resolution.target == .Runtime {
        values[key] = true
      } else if resolution.target == .OnlyType {
        values[key] = false
      }
    }
  }
  for stmt in file.statements {
    if let .ModuleStatement(_, .NamespaceDeclaration(own, _, _)) = stmt.kind {
      continue unless local_namespace_merged(file, own)
      for alias in file.statements {
        continue unless alias.name == own and (alias.kind is .Import(_) or alias.kind == .DefaultImport)
        let target = resolved(project, file.source.name, alias.specifier)
        continue when target == ""
        let original = if alias.kind == .DefaultImport { "default" } else if alias.value != "" { alias.value } else { alias.name }
        if exported_const_enum(project, target, original, 0) { values["kept specifier " + own] = true }
      }
    }
  }
  lowering.Bindings(values:, erased:, scope:, outside:)
}
