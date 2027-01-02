##! Whether a name a module exports is a value or only a type, from the project's own sources.
use src.checker.suggest
use src.core.constants
use src.core.model
use src.emit.lowering
use src.parser.parser
use src.resolve.resolver
use src.scanner.scanner

## Absent means the module does not declare the name, and Unknown means the sources do not decide it.
export enum Meaning { Value, Inlined, Type, Unknown, Absent }

## The parsed sources by file name, and the project-relative names of files that are not sources (outside), such as generated modules. A relative specifier that names no source, or one the module resolver would decide differently, is not resolved. When whole is true the compile holds the whole program, so a specifier it does not resolve keeps its names as written. esm_packages lists node_modules package directories whose package.json sets "type": "module"; their declaration files have ESNext format and no synthetic default. manifests holds project-relative package.json text for package specifiers with conditional exports.
export type Project = {sources: Map[model.Parsed], outside: Map[Str] = {}, whole: Bool = false, esm_packages: List[Str] = [], manifests: Map[Str] = {}}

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
  if let .ModuleStatement(_, inner) = stmt.kind { return inner is .EnumDeclaration(_, _, .ConstEnum) }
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
  } else if literal.ends_with(".mts") or literal.ends_with(".cts") {
    let leaf = literal.byte_slice(0, literal.byte_len() - 4)
    let kind = literal.byte_slice(literal.byte_len() - 3, 1)
    candidates += [f"{leaf}.d.{kind}ts"]
  } else if literal.ends_with(".ts") or literal.ends_with(".tsx") or literal.ends_with(".jsx") {
    let width = if literal.ends_with(".ts") { 3 } else { 4 }
    let leaf = literal.byte_slice(0, literal.byte_len() - width)
    candidates += [f"{leaf}.ts", f"{leaf}.tsx", f"{leaf}.d.ts"]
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

enum Target { Runtime, OnlyType, Open, Forbidden, LocalAlias }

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
  return found when found.target == .Runtime or found.target == .LocalAlias
  if next.target == .Runtime or next.target == .LocalAlias { return Match(seen: true, target: .Runtime, space: found.space or next.space) }
  if found.target == .Open or next.target == .Open { return Match(seen: true, target: .Open, space: found.space or next.space) }
  Match(seen: true, target: .OnlyType, space: found.space or next.space)
}

pure finish_match(found: Match) -> Resolution {
  guard found.seen else { return unresolved() }
  Resolution(found.target, found.space)
}

pure bare_resolution(resolution: Resolution) -> Resolution {
  return resolution when resolution.target == .Forbidden or resolution.target == .LocalAlias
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
  if let .EnumDeclaration(_, entries, form) = item {
    if path.len() == 1 {
      return Resolution(.OnlyType, true) when form == .ConstEnum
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
  if let .Erased(names, erasure) = item {
    if erasure == .Space or erasure == .ConstEnumSpace {
      if path.len() == 1 {
        return Resolution(.OnlyType, true) when names.is_empty()
        return Resolution(.Runtime, true)
      }
      return Resolution(.OnlyType, false) when names.is_empty()
      return unresolved()
    }
  }
  return unresolved() when path.len() > 1
  if item is .LocalInterface(_, _) or item is .LocalType(_, _) { return Resolution(.OnlyType, false) }
  if item is .LocalFunction(_) or item is .LocalClass(_, _) or item is .Declaration(_, _) { return Resolution(.Runtime, false) }
  unresolved()
}

pure module_entry_named(stmt: model.Statement, inner: model.FunctionStatement, name: Str) -> Bool {
  return true when member_named(inner, name)
  return true when stmt.name == name and (inner is .Erased(_, .Space) or inner is .Erased(_, .ConstEnumSpace))
  false
}

pure local_type_only(file: model.Parsed, name: Str) -> Bool {
  for stmt in file.statements {
    if stmt.name == name and stmt.kind is .TypeOnly(.NamedImport) and stmt.specifier != "" and !require_alias(file, name) { return true }
  }
  false
}

pure type_only_namespace(file: model.Parsed, name: Str) -> Bool {
  for stmt in file.statements {
    if stmt.name == name and stmt.kind is .TypeOnly(.NamedImport) and stmt.value == "*" and stmt.specifier != "" and !require_alias(file, name) { return true }
  }
  false
}

pure type_only_path(project: Project, file: model.Parsed, module: Str, local: Str, rest: List[Str], depth: Int) -> Resolution {
  if rest.is_empty() or !type_only_namespace(file, local) { return Resolution(.Forbidden, false) }
  for stmt in file.statements {
    if stmt.name == local and stmt.kind is .TypeOnly(.NamedImport) and stmt.value == "*" and stmt.specifier != "" and !require_alias(file, local) {
      let target = resolved(project, module, stmt.specifier)
      return module_path(project, target, rest, depth) when target != ""
    }
  }
  Resolution(.Forbidden, false)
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
      if local_type_only(file, stmt.value) {
        found = add_match(found, if type_only_namespace(file, stmt.value) { Resolution(.OnlyType, false) } else { Resolution(.Forbidden, false) })
      } else {
        found = add_match(found, resolve_entity(project, file, [stmt.value], true, depth + 1))
      }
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
      if local_type_only(file, stmt.value) {
        found = add_match(found, type_only_path(project, file, module, stmt.value, path[1..], depth + 1))
      } else {
        found = add_match(found, resolve_entity(project, file, [stmt.value, @path[1..]], false, depth + 1))
      }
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
      return Resolution(.Runtime, true) when require_alias(file, path[0])
      return Resolution(.Forbidden, false) when stmt.specifier == ""
      let target = resolved(project, file.source.name, stmt.specifier)
      return unresolved() when target == ""
      if stmt.value == "*" {
        return Resolution(.OnlyType, true) when path.len() == 1
        return module_path(project, target, path[1..], depth + 1)
      }
      var next = [if stmt.value != "" { stmt.value } else { stmt.name }]
      next += path[1..]
      return module_path(project, target, next, depth + 1)
    }
    if stmt.kind == .NamespaceImport {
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
        if path.len() == 1 {
          let resolution = exported_bare(project, target, original, depth + 1)
          return Resolution(.OnlyType, true) when resolution.target == .OnlyType
          return resolution
        }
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
  return Resolution(.LocalAlias, true) when result.target == .Forbidden and bare
  return result when result.target == .Forbidden or result.target == .LocalAlias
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
    if let .ModuleStatement(_, .EnumDeclaration(own, _, form)) = stmt.kind {
      return true when own == name and form == .ConstEnum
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
      if let .EnumDeclaration(own, _, form) = inner {
        return form == .ConstEnum when own == name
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

pure require_alias(file: model.Parsed, name: Str) -> Bool {
  for stmt in file.statements {
    continue unless stmt.name == name and stmt.kind is .TypeOnly(.NamedImport)
    let written = file.source.text.byte_slice(stmt.span.start, stmt.span.end - stmt.span.start)
    return false when written.starts_with("import type ") or written.starts_with("export import type ")
    return "= require(" in written
  }
  false
}

pure export_equals_meaning(project: Project, file: model.Parsed, depth: Int) -> Meaning {
  return .Unknown when depth > depth_limit
  for stmt in file.statements {
    continue unless stmt.kind == .ExportEquals
    return .Unknown when stmt.name == ""
    let root = stmt.name.split(".")[0]
    return .Value when require_alias(file, root)
    return local_meaning(project, file, root, depth + 1)
  }
  .Absent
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
    if let .ReadName(local_raw) = value { let local = model.plain_name(local_raw); return local_meaning(project, file, local, depth + 1) }
    return .Value
  }
  if let .AmbientVariable(_, exported, _) = kind { return if exported and stmt.name == name { .Value } else { .Absent } }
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
  if kind == .ExportEquals {
    return .Absent unless name == "default" or name == "*"
    return export_equals_meaning(project, file, depth)
  }
  if model.ambient_declaration(kind) {
    return if stmt.name == name { .Unknown } else { .Absent }
  }
  return .Absent when kind is .Import(_) or kind == .DefaultImport or kind == .NamespaceImport or kind == .SideEffectImport or kind == .ModuleMarker
  return .Absent when kind is .Constant(_) or kind == .Print or kind is .PrintInteger(_) or kind is .Invoke(_) or kind == .IdentifierExpression
  if stmt.name == name and name != "" { .Unknown } else { .Absent }
}

pure ambient_export_meaning(project: Project, specifier: Str) -> Meaning {
  for name in project.sources.keys() |> sort {
    let file = project.sources[name]
    for stmt in file.statements {
      if let .ModuleStatement(_, .AmbientModule(own, members)) = stmt.kind {
        if own == specifier {
          var found: Meaning = .Absent
          for member in members {
            if let .ExportAssignment(expression) = member {
              let root = constants.dotted(expression).split(".")[0]
              for declaration in members {
                if let .Erased(names, _) = declaration {
                  if root in names { found = meaning_rank(found, .Value) }
                } else if let .LocalInterface(declared, _) = declaration {
                  if declared == root { found = meaning_rank(found, .Type) }
                } else if let .LocalType(declared, _) = declaration {
                  if declared == root { found = meaning_rank(found, .Type) }
                } else if let .NamespaceDeclaration(declared, _, _) = declaration {
                  if declared == root { found = meaning_rank(found, .Value) }
                } else if let .EnumDeclaration(declared, _, _) = declaration {
                  if declared == root { found = meaning_rank(found, .Value) }
                } else if let .LocalFunction(function) = declaration {
                  if function.name == root { found = meaning_rank(found, .Value) }
                } else if let .LocalClass(declared, _) = declaration {
                  if declared == root { found = meaning_rank(found, .Value) }
                }
              }
            }
          }
          return found
        }
      }
    }
  }
  .Absent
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

## A named import or re-export whose resolved target module has no such exported member.
export type NamedDiagnostic = {unit: Str, code: Str, start: Int, message: Str}

enum AttributeMode { DefaultMode, ImportMode, RequireMode }

type AttributeText = {value: Str, next: Int}

type NamedUse = {member: Str, span: model.Span, specifier: Str}

pure whitespace_byte(byte: Int) -> Bool {
  byte in [9, 10, 11, 12, 13, 32]
}

pure identifier_byte(byte: Int) -> Bool {
  byte >= 128 or (byte >= 48 and byte <= 57) or (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or byte in [36, 95]
}

pure word_at(text: Str, at: Int, word: Str) -> Bool {
  let end = at + word.byte_len()
  return false when end > text.byte_len()
  var i = 0
  while i < word.byte_len() {
    return false when (text.byte_at(at + i) ?? 0) != (word.byte_at(i) ?? 0)
    i += 1
  }
  !identifier_byte(text.byte_at(end) ?? -1)
}

pure quoted_content(text: Str, at: Int, n: Int) -> AttributeText {
  let quote = text.byte_at(at) ?? -1
  var i = at + 1
  var value = ""
  while i < n {
    let b = text.byte_at(i) ?? -1
    if b == 92 {
      guard i + 1 < n else { break }
      value += text.byte_slice(i + 1, 1)
      i += 2
      continue
    }
    return AttributeText(value, i + 1) when b == quote
    value += text.byte_slice(i, 1)
    i += 1
  }
  AttributeText(value, n)
}

pure word_text(text: Str, at: Int, n: Int) -> AttributeText {
  var i = at
  while i < n and !whitespace_byte(text.byte_at(i) ?? -1) and (text.byte_at(i) ?? -1) not in [44, 58, 125] { i += 1 }
  AttributeText(text.byte_slice(at, i - at), i)
}

pure attribute_mode(attributes: Str) -> AttributeMode {
  let n = attributes.byte_len()
  var i = 0
  while i < n and (attributes.byte_at(i) ?? -1) != 123 { i += 1 }
  return .DefaultMode when i >= n
  i += 1
  while i < n {
    while i < n and (whitespace_byte(attributes.byte_at(i) ?? -1) or (attributes.byte_at(i) ?? -1) == 44) { i += 1 }
    return .DefaultMode when i >= n
    let first = attributes.byte_at(i) ?? -1
    return .DefaultMode when first == 125
    let key_quoted = first == 34 or first == 39
    let key_text = if key_quoted { quoted_content(attributes, i, n) } else { word_text(attributes, i, n) }
    i = key_text.next
    while i < n and whitespace_byte(attributes.byte_at(i) ?? -1) { i += 1 }
    guard (attributes.byte_at(i) ?? -1) == 58 else { return .DefaultMode }
    i += 1
    while i < n and whitespace_byte(attributes.byte_at(i) ?? -1) { i += 1 }
    let value_quoted = (attributes.byte_at(i) ?? -1) == 34 or (attributes.byte_at(i) ?? -1) == 39
    let value_text = if value_quoted { quoted_content(attributes, i, n) } else { word_text(attributes, i, n) }
    i = value_text.next
    if key_text.value == "resolution-mode" {
      guard value_quoted else { return .DefaultMode }
      return .ImportMode when value_text.value == "import"
      return .RequireMode when value_text.value == "require"
      return .DefaultMode
    }
    while i < n and (attributes.byte_at(i) ?? -1) not in [44, 125] { i += 1 }
    if i < n and (attributes.byte_at(i) ?? -1) == 44 { i += 1 }
  }
  .DefaultMode
}

pure exclusive_type_only(file: model.Parsed, stmt: model.Statement) -> Bool {
  let text = file.source.text
  let end = stmt.span.end
  var i = stmt.span.start
  while i < end and whitespace_byte(text.byte_at(i) ?? -1) { i += 1 }
  let keyword = if word_at(text, i, "import") { "import" } else if word_at(text, i, "export") { "export" } else { "" }
  return false when keyword == ""
  i += keyword.byte_len()
  while i < end and whitespace_byte(text.byte_at(i) ?? -1) { i += 1 }
  word_at(text, i, "type")
}

pure resolution_mode_for(file: model.Parsed, stmt: model.Statement) -> resolver.ResolutionMode {
  let chosen = attribute_mode(stmt.attributes)
  if chosen != .DefaultMode and exclusive_type_only(file, stmt) {
    return if chosen == .ImportMode { resolver.TypesImport } else { resolver.TypesRequire }
  }
  if file.source.name.ends_with(".cts") or file.source.name.ends_with(".cjs") { return resolver.TypesRequire }
  resolver.TypesImport
}

pure named_use(stmt: model.Statement) -> NamedUse? {
  let specifier = stmt.specifier
  return null when specifier == ""
  if let .Import(site) = stmt.kind {
    let member = if stmt.value != "" { stmt.value } else { stmt.name }
    return null when member == ""
    return NamedUse(member:, span: site.member, specifier:)
  }
  if let .TypeOnly(clause) = stmt.kind {
    guard clause == .NamedImport or clause == .NamedExport else { return null }
    guard let span = stmt.name_span else { return null }
    let member = if stmt.value != "" { stmt.value } else { stmt.name }
    return null when member == "" or member == "*"
    return NamedUse(member:, span:, specifier:)
  }
  if stmt.kind == .Reexport {
    guard let span = stmt.name_span else { return null }
    let member = if stmt.value != "" { stmt.value } else { stmt.name }
    return null when member == ""
    return NamedUse(member:, span:, specifier:)
  }
  null
}

pure resolve_target(project: Project, files: Map[Str], importer: Str, specifier: Str, mode: resolver.ResolutionMode) -> Str {
  return resolved(project, importer, specifier) when specifier.starts_with(".")
  if !project.manifests.is_empty() {
    let result = resolver.resolve(files, importer, specifier, mode:)
    return result.name when result.status == .Found and result.name in project.sources
    return "" when result.status == .Unsupported
  }
  resolved(project, importer, specifier)
}

pure ambient_augmented(file: model.Parsed) -> Bool {
  for stmt in file.statements {
    if let .ModuleStatement(_, .Erased(names, _)) = stmt.kind {
      return true when names.is_empty()
    }
  }
  false
}

pure all_module_names(project: Project, module: Str, depth: Int) -> List[Str] {
  return [] when depth > depth_limit or module == ""
  guard let file = project.sources.get(module) else { return [] }
  collect {
    for stmt in file.statements {
      yield stmt.name when stmt.name != ""
      if stmt.kind == .ExportAll and stmt.name == "" {
        yield @all_module_names(project, resolved(project, module, stmt.specifier), depth + 1)
      } else if stmt.kind is .TypeOnly(.StarExport) and stmt.name == "" {
        yield @all_module_names(project, resolved(project, module, stmt.specifier), depth + 1)
      }
    }
  }
}

pure named_absent(project: Project, target: Str, target_file: model.Parsed, member: Str) -> Bool {
  return default_status(project, target) == .DefaultAbsent when member == "default"
  return false when exported_meaning(project, target, member) != .Absent
  return false when local_meaning(project, target_file, member, 0) != .Absent
  suggest.closest(member, all_module_names(project, target, 0)) == null
}

## Named imports and re-exports whose resolved target module positively lacks the named export.
export pure named_diagnostics(project: Project) -> List[NamedDiagnostic] {
  var files: Map[Str] = {}
  if !project.manifests.is_empty() {
    files["tsconfig.json"] = "{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"noLib\":true}}"
    for unit in project.sources.keys() { files[unit] = "" }
    for {key: path, value} in project.manifests { files[path] = value }
  }
  collect {
    for unit in project.sources.keys() |> sort {
      continue when model.declaration_file(unit)
      let file = project.sources[unit]
      for stmt in file.statements {
        guard let named = named_use(stmt) else { continue }
        let mode = resolution_mode_for(file, stmt)
        let target = resolve_target(project, files, unit, named.specifier, mode)
        continue when target == ""
        guard let target_file = project.sources.get(target) else { continue }
        continue when script(target_file) or ambient_augmented(target_file)
        continue unless named_absent(project, target, target_file, named.member)
        yield NamedDiagnostic(unit:, code: "TS2305", start: named.span.start, message: f"Module '\"{named.specifier}\"' has no exported member '{named.member}'.")
      }
    }
  }
}

pure root_scope(project: Project, file: model.Parsed, root: Str, depth: Int) -> lowering.Scope {
  for stmt in file.statements {
    if stmt.name == root {
      if stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport { return imported_scope(project, file, stmt, depth) }
      if stmt.kind is .TypeOnly(.NamedImport) and require_alias(file, root) { return imported_scope(project, file, stmt, depth) }
    }
  }
  local_scope(project, file, root, root, depth)
}

pure object_scope(project: Project, file: model.Parsed, target: Str, name: Str, depth: Int) -> lowering.Scope {
  let none = lowering.Scope()
  return none when depth > depth_limit or target == ""
  let parts = target.split(".")
  let scope = root_scope(project, file, parts[0], depth + 1)
  var next = lowering.Scope()
  for path in scope.known.keys() {
    if path == target {
      next.known[name] = scope.known[path]
    } else if path.starts_with(target + ".") {
      next.known[name + path.byte_slice(target.byte_len(), path.byte_len() - target.byte_len())] = scope.known[path]
    }
  }
  for path in scope.inlined {
    if path == target {
      next.inlined += [name]
    } else if path.starts_with(target + ".") {
      next.inlined += [name + path.byte_slice(target.byte_len(), path.byte_len() - target.byte_len())]
    }
  }
  next
}

pure exported_scope(project: Project, module: Str, name: Str, depth: Int) -> lowering.Scope {
  let none = lowering.Scope()
  return none when depth > depth_limit
  guard let file = project.sources.get(module) else { return none }
  for stmt in file.statements {
    if stmt.kind == .ExportEquals and stmt.name != "" { return object_scope(project, file, stmt.name, name, depth + 1) }
  }
  for stmt in file.statements {
    if let .ModuleStatement(true, _) = stmt.kind {
      return local_scope(project, file, name, name, depth) when stmt.name == name or value_name(stmt, name)
    } else if stmt.kind == .LocalExport and stmt.name == name {
      return local_scope(project, file, stmt.value, name, depth)
    } else if stmt.kind == .Reexport and stmt.name == name {
      let original = if stmt.value != "" { stmt.value } else { name }
      return lowering.aliased(none, exported_scope(project, resolved(project, module, stmt.specifier), original, depth + 1), original, name)
    } else if let .ExportDefault(.ReadName(local)) = stmt.kind {
      return local_scope(project, file, model.plain_name(local), name, depth) when name == "default"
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

pure global_meaning(stmt: model.Statement) -> Meaning {
  let kind = stmt.kind
  if type_name(stmt, stmt.name) or inlined_enum(stmt) or (kind is .AmbientNamespace(_) and !model.ambient_value(kind)) {
    return .Type
  } else if value_name(stmt, stmt.name) or model.ambient_value(kind) {
    return .Value
  }
  .Absent
}

pure ambient_member_name(member: model.FunctionStatement) -> Str {
  if let .EnumDeclaration(name, _, _) = member { return name }
  if let .LocalInterface(name, _) = member { return name }
  if let .LocalType(name, _) = member { return name }
  if let .LocalClass(name, _) = member { return name }
  if let .LocalFunction(function) = member { return function.name }
  if let .NamespaceDeclaration(name, _, _) = member { return name }
  if let .EntityImport(name, _) = member { return name }
  if let .Erased(names, _) = member { return if names.is_empty() { "" } else { names[0] } }
  ""
}

pure later_script_value(project: Project, current: Str, name: Str) -> Bool {
  var seen = false
  for source_name in project.sources.keys() {
    if source_name == current { seen = true; continue }
    continue unless seen and script(project.sources[source_name])
    for stmt in project.sources[source_name].statements {
      continue when stmt.name != name
      if let .ModuleStatement(_, .EntityImport(_, _)) = stmt.kind { continue }
      return true when global_meaning(stmt) == .Value
    }
  }
  false
}

pure global_meanings(project: Project, skipped: Str) -> Map[Meaning] {
  var found: Map[Meaning] = {}
  for name in project.sources.keys() {
    let source = project.sources[name]
    continue when name == skipped or !script(source)
    for stmt in source.statements {
      continue when stmt.name == ""
      let meaning = global_meaning(stmt)
      continue when meaning == .Absent
      found[stmt.name] = meaning_rank(found.get(stmt.name) ?? .Absent, meaning)
    }
  }
  for name in project.sources.keys() |> sort {
    for stmt in project.sources[name].statements {
      if let .ModuleStatement(_, .AmbientGlobal(members)) = stmt.kind {
        for member in members {
          let label = ambient_member_name(member)
          continue when label == ""
          let wrapped = model.Statement(kind: .ModuleStatement(false, member), span: model.Span(start: 0, end: 0), name: label, annotation: "", value: "", specifier: "")
          let meaning = global_meaning(wrapped)
          continue when meaning == .Absent
          found[label] = meaning_rank(found.get(label) ?? .Absent, meaning)
        }
      }
    }
  }
  found
}

pure declared_names(file: model.Parsed) -> List[Str] {
  collect {
    for stmt in file.statements {
      continue when stmt.kind == .LocalExport or stmt.kind == .Reexport or stmt.kind is .ExportAll or stmt.kind is .ExportDefault(_) or stmt.kind == .NamespaceExport or stmt.kind == .ExportEquals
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

enum TaintKind { Plain, TypeImport, TypeExport, Missing, Undecided }

type Lexeme = {kind: scanner.Kind, text: Str, start: Int, end: Int}

type UseSite = {name: Str, start: Int}

type AliasBinding = {name: Str, taint: TaintKind}

pure taint_combine(found: TaintKind, incoming: TaintKind) -> TaintKind {
  if incoming == .Missing {
    found
  } else if found == .Missing {
    incoming
  } else if found == .Plain or incoming == .Plain {
    .Plain
  } else if found == .Undecided or incoming == .Undecided {
    .Undecided
  } else if found == .TypeExport or incoming == .TypeExport {
    .TypeExport
  } else {
    .TypeImport
  }
}

pure token_punct(token: Lexeme, text: Str) -> Bool {
  token.kind == .Punctuation and token.text == text
}

pure type_tokens(text: Str) -> List[Lexeme] {
  let source = model.Source(id: model.FileId(0), name: "", text:)
  var tokens: List[Lexeme] = []
  var s = scanner.first(source)
  var templates = []
  while s.kind != .End {
    if s.kind == .Punctuation and s.text == "}" and !templates.is_empty() {
      let last = templates.len() - 1
      if templates[last] == 0 { s = scanner.re_scan_template_token(s) }
    }
    tokens += [Lexeme(kind: s.kind, text: s.text, start: s.start, end: s.end)]
    if s.kind == .TemplateHead {
      templates += [0]
    } else if s.kind == .TemplateMiddle {
      if !templates.is_empty() {
        let last = templates.len() - 1
        templates[last] = 0
      }
    } else if s.kind == .TemplateTail or s.kind == .NoSubstitutionTemplate {
      if !templates.is_empty() {
        let last = templates.len() - 1
        templates = templates[..last]
      }
    } else if !templates.is_empty() and s.kind == .Punctuation {
      let last = templates.len() - 1
      if s.text == "{" {
        templates[last] = templates[last] + 1
      } else if s.text == "}" {
        let current = templates[last]
        if current > 0 { templates[last] = current - 1 }
      }
    }
    s = scanner.scan(s)
  }
  tokens
}

pure token_match(tokens: List[Lexeme], at: Int, hi: Int) -> Int {
  let open = tokens[at].text
  var close = ""
  if open == "(" { close = ")" } else if open == "[" { close = "]" } else if open == "{" { close = "}" }
  return at when close == ""
  var depth = 0
  var i = at
  while i < hi {
    let token = tokens[i]
    if token.kind == .Punctuation {
      if token.text == open {
        depth += 1
      } else if token.text == close {
        depth -= 1
        return i when depth == 0
      }
    }
    i += 1
  }
  hi
}

pure token_top_stop(tokens: List[Lexeme], from: Int, hi: Int, stop: Str) -> Int {
  var i = from
  while i < hi {
    let token = tokens[i]
    if token.kind == .Punctuation and token.text in ["(", "[", "{"] {
      let close = token_match(tokens, i, hi)
      return hi when close >= hi
      i = close + 1
      continue
    }
    return i when token_punct(token, stop)
    i += 1
  }
  hi
}

pure token_angle_skip(tokens: List[Lexeme], at: Int, hi: Int) -> Int {
  return at when at == 0
  let previous = tokens[at - 1]
  let plausible = previous.kind == .Word or (previous.kind == .Punctuation and previous.text in [")", "]", ">"])
  return at unless plausible
  var depth = 0
  var i = at
  while i < hi {
    let token = tokens[i]
    if token.kind == .Punctuation {
      if token.text == "<" {
        depth += 1
      } else if token.text == ">" {
        depth -= 1
        return i + 1 when depth == 0
      }
    }
    i += 1
  }
  at
}

pure token_prefix(token: Lexeme) -> Bool {
  if token.kind == .Punctuation {
    return token.text in ["(", "[", "{", ",", ";", ":", "=", "?", "+", "-", "*", "/", "%", "!", "&", "|", "^", "~", "<", ">"]
  }
  if token.kind == .Word {
    return token.text in ["return", "typeof", "new", "delete", "void", "await", "yield", "case", "throw", "in", "of", "instanceof"]
  }
  false
}

pure token_arrow_after(tokens: List[Lexeme], from: Int, hi: Int) -> Int {
  return -1 when from >= hi
  if from + 1 < hi and token_punct(tokens[from], "=") and token_punct(tokens[from + 1], ">") { return from }
  return -1 unless token_punct(tokens[from], ":")
  var round = 0
  var square = 0
  var brace = 0
  var angle = 0
  var i = from + 1
  while i + 1 < hi {
    let token = tokens[i]
    if token.kind == .Punctuation {
      if token.text == "(" {
        round += 1
      } else if token.text == ")" {
        round -= 1
      } else if token.text == "[" {
        square += 1
      } else if token.text == "]" {
        square -= 1
      } else if token.text == "{" {
        brace += 1
      } else if token.text == "}" {
        brace -= 1
      } else if token.text == "<" {
        angle += 1
      } else if token.text == ">" and angle > 0 {
        angle -= 1
      } else if token.text == "=" and token_punct(tokens[i + 1], ">") and round == 0 and square == 0 and brace == 0 and angle == 0 {
        return i
      }
    }
    i += 1
  }
  -1
}

pure token_use(token: Lexeme, taint: Map[TaintKind]) -> List[UseSite] {
  guard token.kind == .Word else { return [] }
  guard let kind = taint.get(token.text) else { return [] }
  guard kind == .TypeImport or kind == .TypeExport else { return [] }
  [UseSite(token.text, token.start)]
}

pure property_prefix(tokens: List[Lexeme], at: Int) -> Bool {
  return false when at == 0
  return true when token_punct(tokens[at - 1], "#")
  return false unless token_punct(tokens[at - 1], ".")
  if at >= 3 and token_punct(tokens[at - 2], ".") and token_punct(tokens[at - 3], ".") { return false }
  true
}

pure scan_identifiers(tokens: List[Lexeme], lo: Int, hi: Int, taint: Map[TaintKind]) -> List[UseSite] {
  var out: List[UseSite] = []
  var i = lo
  while i < hi {
    let token = tokens[i]
    if token.kind == .Punctuation {
      if token.text == "{" {
        let close = token_match(tokens, i, hi)
        return out when close >= hi
        out += scan_object_identifiers(tokens, i + 1, close, taint)
        i = close + 1
        continue
      }
      if token.text == "(" {
        let close = token_match(tokens, i, hi)
        return out when close >= hi
        let arrow = token_arrow_after(tokens, close + 1, hi)
        if arrow >= 0 {
          var next = arrow + 2
          if next < hi and token_punct(tokens[next], "{") {
            let body = token_match(tokens, next, hi)
            return out when body >= hi
            next = body + 1
          }
          i = next
          continue
        }
        out += scan_identifiers(tokens, i + 1, close, taint)
        i = close + 1
        continue
      }
      if token.text == "[" {
        let close = token_match(tokens, i, hi)
        return out when close >= hi
        out += scan_identifiers(tokens, i + 1, close, taint)
        i = close + 1
        continue
      }
      if token.text == "<" {
        let skip = token_angle_skip(tokens, i, hi)
        if skip > i {
          i = skip
          continue
        }
      }
      i += 1
      continue
    }
    if token.kind != .Word {
      i += 1
      continue
    }
    if (token.text == "as" or token.text == "satisfies") and i > 0 and !token_prefix(tokens[i - 1]) {
      return out
    }
    return out when token.text == "function" or token.text == "class"
    if i + 2 < hi and token_punct(tokens[i + 1], "=") and token_punct(tokens[i + 2], ">") {
      var next = i + 3
      if next < hi and token_punct(tokens[next], "{") {
        let body = token_match(tokens, next, hi)
        return out when body >= hi
        next = body + 1
      }
      i = next
      continue
    }
    if !property_prefix(tokens, i) {
      out += token_use(token, taint)
    }
    i += 1
  }
  out
}

pure scan_object_member(tokens: List[Lexeme], lo: Int, hi: Int, taint: Map[TaintKind]) -> List[UseSite] {
  var i = lo
  return [] when i >= hi
  if i + 2 < hi and token_punct(tokens[i], ".") and token_punct(tokens[i + 1], ".") and token_punct(tokens[i + 2], ".") {
    return scan_identifiers(tokens, i + 3, hi, taint)
  }
  while i < hi {
    let token = tokens[i]
    let modifier = token.kind == .Word and token.text in ["get", "set", "async"]
    let star = token_punct(token, "*")
    if modifier or star {
      if i + 1 < hi {
        let next = tokens[i + 1]
        if !token_punct(next, ":") and !token_punct(next, "(") and !token_punct(next, "=") {
          i += 1
          continue
        }
      }
      break
    }
    break
  }
  return [] when i >= hi
  let key = tokens[i]
  if token_punct(key, "[") {
    let close = token_match(tokens, i, hi)
    return [] when close >= hi
    var out = scan_identifiers(tokens, i + 1, close, taint)
    let rest = close + 1
    if rest < hi {
      if token_punct(tokens[rest], ":") {
        out += scan_identifiers(tokens, rest + 1, hi, taint)
      } else if token_punct(tokens[rest], "=") {
        out += scan_identifiers(tokens, rest + 1, hi, taint)
      }
    }
    return out
  }
  if i + 1 < hi {
    let next = tokens[i + 1]
    return scan_identifiers(tokens, i + 2, hi, taint) when token_punct(next, ":")
    if token_punct(next, "(") or token_punct(next, "<") or token_punct(next, "=") {
      return []
    }
  }
  token_use(key, taint)
}

pure scan_object_identifiers(tokens: List[Lexeme], lo: Int, hi: Int, taint: Map[TaintKind]) -> List[UseSite] {
  var i = lo
  collect {
    while i < hi {
      if token_punct(tokens[i], ",") {
        i += 1
        continue
      }
      let end = token_top_stop(tokens, i, hi, ",")
      yield @scan_object_member(tokens, i, end, taint)
      i = end + 1
    }
  }
}

pure scan_declaration_identifiers(tokens: List[Lexeme], lo: Int, hi: Int, taint: Map[TaintKind]) -> List[UseSite] {
  var out: List[UseSite] = []
  var i = lo
  var initializer = -1
  while i < hi {
    let token = tokens[i]
    if token.kind == .Punctuation {
      if token.text in ["(", "[", "{"] {
        let close = token_match(tokens, i, hi)
        return out when close >= hi
        i = close + 1
        continue
      }
      if token.text == "<" {
        let skip = token_angle_skip(tokens, i, hi)
        if skip > i {
          i = skip
          continue
        }
      }
      if token.text == "," or token.text == ";" {
        if initializer >= 0 {
          out += scan_identifiers(tokens, initializer, i, taint)
          initializer = -1
        }
        i += 1
        continue
      }
      if token.text == "=" {
        let arrow = i + 1 < hi and token_punct(tokens[i + 1], ">")
        let equals = i + 1 < hi and token_punct(tokens[i + 1], "=")
        let compared = i > lo and tokens[i - 1].kind == .Punctuation and tokens[i - 1].text in ["=", "!", "<", ">"]
        if !arrow and !equals and !compared and initializer < 0 {
          initializer = i + 1
        }
        i += 1
        continue
      }
    }
    i += 1
  }
  if initializer >= 0 { out += scan_identifiers(tokens, initializer, hi, taint) }
  out
}

pure class_member_tail(tokens: List[Lexeme], from: Int, hi: Int) -> Int {
  var i = from
  while i < hi {
    let token = tokens[i]
    if token.kind == .Punctuation {
      if token.text in ["(", "[", "{"] {
        let close = token_match(tokens, i, hi)
        return hi when close >= hi
        i = close + 1
        continue
      }
      return i when token.text == ";"
    }
    i += 1
  }
  hi
}

pure scan_class_identifiers(tokens: List[Lexeme], taint: Map[TaintKind]) -> List[UseSite] {
  var out: List[UseSite] = []
  let hi = tokens.len()
  var body = hi
  var angle = 0
  var i = 0
  while i < hi {
    let token = tokens[i]
    if token.kind == .Punctuation {
      if token.text == "<" {
        angle += 1
      } else if token.text == ">" {
        if angle > 0 { angle -= 1 }
      } else if token.text == "(" {
        let close = token_match(tokens, i, hi)
        if close >= hi { body = hi; break }
        i = close
      } else if token.text == "{" and angle == 0 {
        body = i
        break
      }
    }
    i += 1
  }
  return [] when body >= hi
  angle = 0
  var extends_at = -1
  var h = 0
  while h < body {
    let token = tokens[h]
    if token.kind == .Punctuation {
      if token.text == "<" {
        angle += 1
      } else if token.text == ">" and angle > 0 {
        angle -= 1
      }
    } else if token.kind == .Word and angle == 0 {
      if token.text == "extends" and extends_at < 0 {
        extends_at = h + 1
      } else if token.text == "implements" and extends_at >= 0 {
        if extends_at < h { out += scan_identifiers(tokens, extends_at, h, taint) }
        extends_at = -1
        h = body
        break
      }
    }
    h += 1
  }
  if extends_at >= 0 and extends_at < body { out += scan_identifiers(tokens, extends_at, body, taint) }
  let close = token_match(tokens, body, hi)
  return out when close >= hi
  i = body + 1
  while i < close {
    if token_punct(tokens[i], ";") {
      i += 1
      continue
    }
    var abstract_or_declare = false
    while i < close {
      let token = tokens[i]
      if token_punct(token, "*") {
        i += 1
        continue
      }
      if token.kind == .Word and token.text in ["public", "private", "protected", "readonly", "static", "override", "abstract", "declare", "accessor", "async", "get", "set"] {
        let separator = i + 1 < close and tokens[i + 1].kind == .Punctuation and tokens[i + 1].text in [":", "(", "=", ";", "<", "?"]
        break when separator
        if token.text == "abstract" or token.text == "declare" { abstract_or_declare = true }
        i += 1
        continue
      }
      break
    }
    break when i >= close
    if token_punct(tokens[i], "[") {
      let key_close = token_match(tokens, i, close)
      break when key_close >= close
      if !abstract_or_declare { out += scan_identifiers(tokens, i + 1, key_close, taint) }
      let end = class_member_tail(tokens, key_close + 1, close)
      var initializer = -1
      var k = key_close + 1
      while k < end {
        let token = tokens[k]
        if token.kind == .Punctuation and token.text in ["(", "[", "{"] {
          let group = token_match(tokens, k, end)
          if group >= end { k = end; continue }
          k = group + 1
          continue
        }
        if token_punct(token, "=") {
          let arrow = k + 1 < end and token_punct(tokens[k + 1], ">")
          let equals = k + 1 < end and token_punct(tokens[k + 1], "=")
          let compared = k > key_close + 1 and tokens[k - 1].kind == .Punctuation and tokens[k - 1].text in ["=", "!", "<", ">"]
          if !arrow and !equals and !compared {
            initializer = k + 1
            break
          }
        }
        k += 1
      }
      if initializer >= 0 { out += scan_identifiers(tokens, initializer, end, taint) }
      i = end
      continue
    }
    let next_semi = token_top_stop(tokens, i, close, ";")
    break when next_semi >= close
    i = next_semi + 1
  }
  out
}

pure statement_uses(stmt: model.Statement, tokens: List[Lexeme], taint: Map[TaintKind]) -> List[UseSite] {
  let kind = stmt.kind
  if let .ModuleStatement(_, inner) = kind {
    if inner is .Evaluate(_) or inner is .Reassign(_, _) { return scan_identifiers(tokens, 0, tokens.len(), taint) }
    if inner is .Declaration(_, _) { return scan_declaration_identifiers(tokens, 0, tokens.len(), taint) }
    return []
  }
  if kind is .Invoke(_) or kind is .IdentifierExpression { return scan_identifiers(tokens, 0, tokens.len(), taint) }
  if kind is .Print or kind is .PrintInteger(_) {
    let start = if !tokens.is_empty() and tokens[0].kind == .Word { 1 } else { 0 }
    return scan_identifiers(tokens, start, tokens.len(), taint)
  }
  if kind is .Constant(_) or kind is .ExportInteger(_) or kind is .ExportString(_) or kind is .ExportConstruction(_, _) or kind is .ExportMemberCall(_, _) {
    return scan_declaration_identifiers(tokens, 0, tokens.len(), taint)
  }
  return scan_class_identifiers(tokens, taint) when kind is .ClassDeclared(_)
  []
}

pure module_statements(file: model.Parsed) -> List[model.Statement] {
  return file.statements unless file.statements.is_empty()
  return file.statements when file.diagnostics.is_empty()
  var semantic_only = true
  for diagnostic in file.diagnostics {
    if diagnostic.category == .Syntax { semantic_only = false }
  }
  if semantic_only {
    let checked = parser.parse(file.source, checking: true)
    return checked.statements unless checked.statements.is_empty()
  }
  var supported = true
  for diagnostic in file.diagnostics {
    if diagnostic.category != .Unsupported { supported = false }
  }
  return file.statements unless supported
  let text = file.source.text
  var at = file.diagnostics[0].span.start
  if at > text.byte_len() { at = text.byte_len() }
  while at > 0 and (text.byte_at(at - 1) ?? -1) != 10 and (text.byte_at(at - 1) ?? -1) != 13 { at -= 1 }
  let prefix = text.byte_slice(0, at)
  let source = model.Source(id: file.source.id, name: file.source.name, text: prefix)
  let parsed = parser.parse(source)
  return parsed.statements when parsed.diagnostics.is_empty()
  file.statements
}

pure bare_type_equals(text: Str, span: model.Span) -> Bool {
  var i = span.start
  while i < span.end and whitespace_byte(text.byte_at(i) ?? -1) { i += 1 }
  if word_at(text, i, "import") or word_at(text, i, "export") {
    i += 6
  } else {
    return false
  }
  while i < span.end and whitespace_byte(text.byte_at(i) ?? -1) { i += 1 }
  return false unless word_at(text, i, "type")
  i += 4
  while i < span.end and whitespace_byte(text.byte_at(i) ?? -1) { i += 1 }
  (text.byte_at(i) ?? -1) == 61
}

pure import_equals_in(text: Str, span: model.Span) -> Bool {
  var i = span.start
  while i < span.end {
    if (text.byte_at(i) ?? -1) == 61 {
      var next = i + 1
      while next < span.end and whitespace_byte(text.byte_at(next) ?? -1) { next += 1 }
      return true when next + 6 < span.end and text.byte_slice(next, 7) == "require"
    }
    i += 1
  }
  false
}

pure identifier_spelling(name: Str) -> Bool {
  return false when name == ""
  var i = 0
  while i < name.byte_len() {
    let b = name.byte_at(i) ?? -1
    if i == 0 {
      return false when !((b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b == 36 or b == 95 or b >= 128)
    } else if !identifier_byte(b) {
      return false
    }
    i += 1
  }
  true
}

pure taint_local_values(stmts: List[model.Statement]) -> Map[Bool] {
  var values: Map[Bool] = {}
  for stmt in stmts {
    if let .ModuleStatement(_, inner) = stmt.kind {
      continue when inner is .EntityImport(_, _)
      for name in model.lexical_names(inner) { values[name] = true }
      for name in model.declared_functions(inner) { values[name] = true }
      for name in model.hoisted_vars([inner]) { values[name] = true }
    } else if stmt.name != "" and (value_name(stmt, stmt.name) or model.ambient_value(stmt.kind)) {
      values[stmt.name] = true
    }
  }
  values
}

pure taint_module_target(project: Project, files: Map[Str], unit: Str, file: model.Parsed, stmt: model.Statement) -> Str {
  let mode = resolution_mode_for(file, stmt)
  resolve_target(project, files, unit, stmt.specifier, mode)
}

pure taint_statement_binding(project: Project, files: Map[Str], unit: Str, file: model.Parsed, stmt: model.Statement, depth: Int) -> AliasBinding? {
  if depth > depth_limit { return AliasBinding(stmt.name, .Undecided) when stmt.name != "" }
  let kind = stmt.kind
  if let .TypeOnly(.NamedImport) = kind {
    return null when stmt.name == ""
    let type_only = (exclusive_type_only(file, stmt) and !bare_type_equals(file.source.text, stmt.span)) or !import_equals_in(file.source.text, stmt.span)
    if type_only {
      if stmt.value == "default" {
        let target = taint_module_target(project, files, unit, file, stmt)
        return null when target == ""
      }
      return AliasBinding(stmt.name, .TypeImport)
    }
    let target = taint_module_target(project, files, unit, file, stmt)
    return null when target == ""
    let origin = taint_export_equals(project, files, target, depth + 1)
    return AliasBinding(stmt.name, .Plain) when origin == .Missing
    return AliasBinding(stmt.name, origin)
  }
  if let .Import(_) = kind {
    return null when stmt.name == ""
    let target = taint_module_target(project, files, unit, file, stmt)
    return null when target == ""
    let original = if stmt.value != "" { stmt.value } else { stmt.name }
    let origin = taint_module_origin(project, files, target, original, depth + 1)
    return null when origin == .Missing
    return AliasBinding(stmt.name, origin)
  }
  if kind == .DefaultImport {
    return null when stmt.name == ""
    let target = taint_module_target(project, files, unit, file, stmt)
    return null when target == ""
    let origin = taint_module_origin(project, files, target, "default", depth + 1)
    return null when origin == .Missing
    return AliasBinding(stmt.name, origin)
  }
  if kind == .NamespaceImport {
    return null when stmt.name == ""
    let target = taint_module_target(project, files, unit, file, stmt)
    return null when target == ""
    let origin = taint_export_equals(project, files, target, depth + 1)
    return AliasBinding(stmt.name, .Plain) when origin == .Missing
    return AliasBinding(stmt.name, origin)
  }
  null
}

pure taint_local_bindings(project: Project, files: Map[Str], unit: Str, file: model.Parsed, stmts: List[model.Statement], depth: Int) -> Map[TaintKind] {
  var bindings: Map[TaintKind] = {}
  return bindings when depth > depth_limit
  for stmt in stmts {
    guard let binding = taint_statement_binding(project, files, unit, file, stmt, depth) else { continue }
    let previous = bindings.get(binding.name) ?? .Missing
    bindings[binding.name] = taint_combine(previous, binding.taint)
  }
  bindings
}

pure taint_local(project: Project, files: Map[Str], unit: Str, file: model.Parsed, stmts: List[model.Statement], local: Str, depth: Int) -> TaintKind {
  return .Undecided when depth > depth_limit
  let values = taint_local_values(stmts)
  return .Plain when local in values
  let bindings = taint_local_bindings(project, files, unit, file, stmts, depth)
  bindings.get(local) ?? .Missing
}

pure taint_export_equals(project: Project, files: Map[Str], unit: Str, depth: Int) -> TaintKind {
  return .Undecided when depth > depth_limit
  guard let file = project.sources.get(unit) else { return .Missing }
  let stmts = module_statements(file)
  let text = file.source.text
  for stmt in stmts {
    continue unless stmt.kind == .ExportEquals
    var i = stmt.span.start
    while i < stmt.span.end and (text.byte_at(i) ?? -1) != 61 { i += 1 }
    var start = i + 1
    while start < stmt.span.end and whitespace_byte(text.byte_at(start) ?? -1) { start += 1 }
    var j = start
    while j < stmt.span.end {
      let b = text.byte_at(j) ?? -1
      break when whitespace_byte(b) or b == 59
      j += 1
    }
    let name = text.byte_slice(start, j - start)
    return .Undecided unless identifier_spelling(name)
    return taint_local(project, files, unit, file, stmts, name, depth + 1)
  }
  .Missing
}

pure taint_statement_origin(project: Project, files: Map[Str], unit: Str, file: model.Parsed, stmts: List[model.Statement], stmt: model.Statement, name: Str, depth: Int) -> TaintKind {
  let kind = stmt.kind
  if let .TypeOnly(clause) = kind {
    if clause == .NamedExport {
      return if stmt.name == name { .TypeExport } else { .Missing }
    }
    if clause == .StarExport {
      return .Missing when stmt.name != "" and stmt.name != name
      return .TypeExport when stmt.name != ""
      let target = taint_module_target(project, files, unit, file, stmt)
      return .Undecided when target == ""
      let inner = taint_module_origin(project, files, target, name, depth + 1)
      return .Missing when inner == .Missing
      return .Undecided when inner == .Undecided
      return .TypeExport
    }
    return .Missing
  }
  if kind == .Reexport {
    return .Missing unless stmt.name == name
    let target = taint_module_target(project, files, unit, file, stmt)
    return .Undecided when target == ""
    let original = if stmt.value != "" { stmt.value } else { name }
    return taint_module_origin(project, files, target, original, depth + 1)
  }
  if kind == .LocalExport {
    return .Missing unless stmt.name == name
    let local = if stmt.value != "" { stmt.value } else { name }
    return taint_local(project, files, unit, file, stmts, local, depth + 1)
  }
  if kind == .ExportAll {
    return .Plain when stmt.name != "" and stmt.name == name
    return .Missing when stmt.name != ""
    let target = taint_module_target(project, files, unit, file, stmt)
    return .Undecided when target == ""
    return taint_module_origin(project, files, target, name, depth + 1)
  }
  if let .ExportDefault(expression) = kind {
    return .Missing unless name == "default"
    if let .ReadName(local_raw) = expression {
      let local = model.plain_name(local_raw)
      return taint_local(project, files, unit, file, stmts, local, depth + 1)
    }
    return .Plain
  }
  return .Missing when kind == .ExportEquals
  if kind is .Import(_) or kind is .ImportEquals(_) or kind == .DefaultImport or kind == .NamespaceImport or kind == .SideEffectImport or kind == .ModuleMarker or kind == .NamespaceExport {
    return .Missing
  }
  if statement_meaning(project, file, stmt, name, depth) == .Absent { .Missing } else { .Plain }
}

pure taint_module_origin(project: Project, files: Map[Str], unit: Str, name: Str, depth: Int) -> TaintKind {
  return .Undecided when depth > depth_limit
  guard let file = project.sources.get(unit) else { return .Missing }
  let stmts = module_statements(file)
  var found: TaintKind = .Missing
  for stmt in stmts {
    found = taint_combine(found, taint_statement_origin(project, files, unit, file, stmts, stmt, name, depth))
  }
  if name == "default" {
    let equals = taint_export_equals(project, files, unit, depth + 1)
    if equals != .Missing { found = taint_combine(found, equals) }
  }
  found
}

## A value use of a symbol that resolves to a type-only import or export alias.
export type TypeOnlyDiagnostic = {unit: Str, code: Str, start: Int, message: Str}

## Value uses of type-only import and export aliases, and import aliases referencing a declaration imported using 'import type', in source order.
export pure type_only_diagnostics(project: Project) -> List[TypeOnlyDiagnostic] {
  var files: Map[Str] = {}
  if !project.manifests.is_empty() {
    files["tsconfig.json"] = "{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"noLib\":true}}"
    for unit in project.sources.keys() { files[unit] = "" }
    for {key: path, value} in project.manifests { files[path] = value }
  }
  collect {
    for unit in project.sources.keys() |> sort {
      continue when model.declaration_file(unit)
      let file = project.sources[unit]
      let stmts = module_statements(file)
      continue when stmts.is_empty()
      let values = taint_local_values(stmts)
      let bindings = taint_local_bindings(project, files, unit, file, stmts, 0)
      var taints: Map[TaintKind] = {}
      for name in bindings.keys() {
        continue when name in values
        let kind = bindings.get(name) ?? .Missing
        if kind == .TypeImport or kind == .TypeExport { taints[name] = kind }
      }
      continue when taints.is_empty()
      let tokens = type_tokens(file.source.text)
      var last_start = -1
      for stmt in stmts {
        let stmt_tokens = [token for token in tokens if token.start >= stmt.span.start and token.start < stmt.span.end]
        continue when stmt_tokens.is_empty()
        let uses = statement_uses(stmt, stmt_tokens, taints)
        for site in uses {
          continue when site.start == last_start
          last_start = site.start
          let kind = taints.get(site.name) ?? .Missing
          let code = if kind == .TypeImport { "TS1361" } else { "TS1362" }
          let message = if kind == .TypeImport {
            f"'{site.name}' cannot be used as a value because it was imported using 'import type'."
          } else {
            f"'{site.name}' cannot be used as a value because it was exported using 'export type'."
          }
          yield TypeOnlyDiagnostic(unit:, code:, start: site.start, message:)
        }
      }
    }
    for item in import_equals_diagnostics(project) {
      yield TypeOnlyDiagnostic(...item)
    }
  }
}

## A duplicate object literal property whose computed name folds through a namespace import.
export type ComputedPropertyDiagnostic = {unit: Str, code: Str, start: Int, message: Str}

pure exported_constants(file: model.Parsed) -> Map[model.Folded] {
  var values: Map[model.Folded] = {}
  for stmt in file.statements {
    if let .ExportInteger(_) = stmt.kind {
      if stmt.annotation == "" and stmt.name != "" {
        let number = stmt.value.parse_int() ?? -1
        if number >= 0 { values[stmt.name] = constants.whole(number) }
      }
    } else if let .ExportString(_) = stmt.kind {
      if stmt.annotation == "" and stmt.name != "" {
        let folded = constants.fold(.Scalar(.StringLiteral(stmt.value)), {})
        if constants.valued(folded) { values[stmt.name] = folded }
      }
    } else if let .ModuleStatement(true, inner) = stmt.kind {
      if let .EnumDeclaration(name, members, _) = inner {
        for member in members {
          if constants.valued(member.value) { values[f"{name}.{member.key}"] = member.value }
        }
      } else if let .Declaration(.Const, declarators) = inner {
        for declarator in declarators {
          if declarator.annotation == null {
            if let .NamePattern(name_raw) = declarator.target {
              let name = model.plain_name(name_raw)
              if let initializer = declarator.initializer {
                let folded = parser.literal_folded(initializer, values)
                if constants.valued(folded) { values[name] = folded }
              }
            }
          }
        }
      }
    }
  }
  values
}

pure namespace_known_values(project: Project, files: Map[Str], unit: Str, file: model.Parsed) -> Map[model.Folded] {
  var known: Map[model.Folded] = {}
  for stmt in file.statements {
    continue unless stmt.kind == .NamespaceImport and stmt.name != "" and stmt.specifier != ""
    let mode = resolution_mode_for(file, stmt)
    let target = resolve_target(project, files, unit, stmt.specifier, mode)
    continue when target == ""
    guard let target_file = project.sources.get(target) else { continue }
    continue unless target_file.diagnostics.is_empty()
    for {key: name, value: folded} in exported_constants(target_file) {
      known[f"{stmt.name}.{name}"] = folded
    }
  }
  known
}

## Duplicate object literal properties whose computed names fold to the same value through a namespace import.
export pure computed_property_diagnostics(project: Project) -> List[ComputedPropertyDiagnostic] {
  var files: Map[Str] = {}
  if !project.manifests.is_empty() {
    files["tsconfig.json"] = "{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"noLib\":true}}"
    for unit in project.sources.keys() { files[unit] = "" }
    for {key: path, value} in project.manifests { files[path] = value }
  }
  collect {
    for unit in project.sources.keys() |> sort {
      continue when model.declaration_file(unit)
      let file = project.sources[unit]
      continue unless file.diagnostics.is_empty()
      let known = namespace_known_values(project, files, unit, file)
      continue when known.is_empty()
      let checked = parser.parse(file.source, checking: true, known:)
      for diagnostic in checked.checks {
        continue unless diagnostic.code == "TS1117"
        yield ComputedPropertyDiagnostic(unit:, code: "TS1117", start: diagnostic.span.start, message: diagnostic.message)
      }
    }
  }
}

## A reference-types directive whose package directory on disk differs only in casing.
export type TypingsCasingDiagnostic = {unit: Str, code: Str, start: Int, message: Str}

type TypesDirective = {specifier: Str, start: Int, end: Int}

pure directive_spaces(text: Str, at: Int) -> Int {
  var pos = at
  while pos < text.byte_len() {
    let b = text.byte_at(pos) ?? -1
    if b == 32 or b == 9 { pos += 1; continue }
    break
  }
  pos
}

pure directive_quoted(text: Str, at: Int) -> List[Int]? {
  let quote = text.byte_at(at) ?? -1
  return null unless quote == 34 or quote == 39
  let mark = if quote == 34 { "\"" } else { "'" }
  let close = text.find(mark, at + 1) ?? -1
  return null when close < 0
  [at + 1, close + 1]
}

pure directive_word(text: Str, at: Int) -> Str {
  var pos = at
  while pos < text.byte_len() {
    let b = text.byte_at(pos) ?? -1
    let letter = (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b == 45
    break unless letter
    pos += 1
  }
  text.byte_slice(at, pos - at)
}

pure types_pragma(comment: Str) -> TypesDirective? {
  return null unless comment.byte_at(0) == 47 and comment.byte_at(1) == 47 and comment.byte_at(2) == 47
  var pos = directive_spaces(comment, 3)
  return null unless (comment.byte_at(pos) ?? -1) == 60
  return null unless directive_word(comment, pos + 1) == "reference"
  pos += 10
  var found: TypesDirective? = null
  while pos <= comment.byte_len() {
    pos = directive_spaces(comment, pos)
    break when (comment.byte_at(pos) ?? -1) == 47 and (comment.byte_at(pos + 1) ?? -1) == 62
    let name = directive_word(comment, pos)
    break when name == ""
    pos = directive_spaces(comment, pos + name.byte_len())
    break unless (comment.byte_at(pos) ?? -1) == 61
    pos = directive_spaces(comment, pos + 1)
    guard let argument = directive_quoted(comment, pos) else { break }
    let content_start = argument[0]
    let content_end = argument[1] - 1
    let value = comment.byte_slice(content_start, content_end - content_start)
    if name == "types" { found = TypesDirective(specifier: value, start: content_start, end: content_end) }
    pos = argument[1]
  }
  found
}

pure leading_types_directives(text: Str) -> List[TypesDirective] {
  let total = text.byte_len()
  var pos = 0
  if total >= 2 and (text.byte_at(0) ?? -1) == 35 and (text.byte_at(1) ?? -1) == 33 {
    while pos < total and (text.byte_at(pos) ?? -1) not in [10, 13] { pos += 1 }
  }
  collect {
    while pos < total {
      let b = text.byte_at(pos) ?? -1
      if b == 32 or (b >= 9 and b <= 13) { pos += 1; continue }
      if b == 239 and (text.byte_at(pos + 1) ?? -1) == 187 and (text.byte_at(pos + 2) ?? -1) == 191 { pos += 3; continue }
      break unless b == 47
      let next = text.byte_at(pos + 1) ?? -1
      if next == 47 {
        let start = pos
        while pos < total and (text.byte_at(pos) ?? -1) not in [10, 13] { pos += 1 }
        let comment = text.byte_slice(start, pos - start)
        if let found = types_pragma(comment) {
          yield TypesDirective(specifier: found.specifier, start: start + found.start, end: start + found.end)
        }
        continue
      }
      if next == 42 {
        let close = text.find("*/", pos + 2) ?? -1
        pos = if close < 0 { total } else { close + 2 }
        continue
      }
      break
    }
  }
}

pure types_dirs(project: Project, base: Str) -> List[Str] {
  let prefix = if base == "" { "node_modules/@types/" } else { f"{base}/node_modules/@types/" }
  var seen: Map[Str] = {}
  collect {
    for path in project.sources.keys() |> sort {
      continue unless path.starts_with(prefix)
      let tail = path.byte_slice(prefix.byte_len(), path.byte_len() - prefix.byte_len())
      continue when tail == ""
      let dir = tail.split("/")[0]
      continue when dir == "" or dir in seen
      seen[dir] = ""
      yield dir
    }
  }
}

## Reference-types directives whose package directory differs in casing from the project's file on disk.
export pure typings_casing_diagnostics(project: Project) -> List[TypingsCasingDiagnostic] {
  collect {
    for unit in project.sources.keys() |> sort {
      let file = project.sources[unit]
      let directives = leading_types_directives(file.source.text)
      continue when directives.is_empty()
      let folders = unit.split("/")
      var ancestors = [""]
      var path = ""
      for index in range(folders.len() - 1) {
        path = if path == "" { folders[index] } else { f"{path}/{folders[index]}" }
        ancestors += [path]
      }
      for directive in directives {
        let spec = directive.specifier
        continue when spec == "" or "/" in spec or "\\" in spec or spec.starts_with(".")
        var matched = ""
        var left = ancestors.len()
        while left > 0 and matched == "" {
          left -= 1
          let dirs = types_dirs(project, ancestors[left])
          break when spec in dirs
          for dir in dirs {
            if dir.lower() == spec.lower() { matched = dir; break }
          }
        }
        continue when matched == ""
        yield TypingsCasingDiagnostic(unit:, code: "TS1149", start: directive.start, message: f"File name '{spec}' differs from already included file name '{matched}' only in casing.")
      }
    }
  }
}

## A bare import type whose resolved module does not refer to a type.
export type ImportTypeDiagnostic = {unit: Str, code: Str, start: Int, message: Str}

pure local_type_symbol(file: model.Parsed, name: Str) -> Bool {
  for stmt in file.statements {
    if let .ModuleStatement(_, inner) = stmt.kind {
      if let .EnumDeclaration(own, _, _) = inner { return true when own == name }
      continue
    }
    continue unless stmt.name == name
    let kind = stmt.kind
    return true when kind is .ClassDeclared(_) or kind is .Interface(_) or kind is .Generic(_) or kind is .TemplateInterface(_) or kind is .GenericInterface(_) or kind is .AmbientInterface(_) or kind is .TypeAlias(_) or kind is .AmbientClass(_)
  }
  false
}

pure local_value_symbol(file: model.Parsed, name: Str) -> Bool {
  for stmt in file.statements {
    if let .ModuleStatement(_, inner) = stmt.kind {
      if let .NamespaceDeclaration(own, _, _) = inner { return true when own == name }
      if let .Declaration(_, declarators) = inner {
        for declarator in declarators { return true when name in model.pattern_names(declarator.target) }
      }
      if let .LocalFunction(function) = inner { return true when function.name == name }
      continue
    }
    continue unless stmt.name == name
    let kind = stmt.kind
    return true when kind is .Constant(_) or kind is .ExportInteger(_) or kind is .ExportString(_) or kind is .ExportLet(_) or kind is .ArrowLet(_) or kind is .ExportMemberCall(_, _) or kind is .ExportConstruction(_, _) or kind is .ExportFunction(_, _) or kind is .ExportSetter(_) or kind is .ExportProcedure(_) or kind is .Implementation(_) or kind is .Overload(_) or kind is .DefaultFunction(_) or kind is .Declare(_) or kind is .Ambient(_) or kind is .AmbientTyped(_, _, _) or kind is .AmbientLiteral(_, _, _) or kind is .AmbientInitializer(_, _) or kind is .AmbientVariable(_, _, _) or kind is .AmbientNamespace(_)
  }
  false
}

pure export_target_type(project: Project, target: Str) -> Bool? {
  guard let file = project.sources.get(target) else { return null }
  return null unless file.diagnostics.is_empty()
  var equals: model.Statement? = null
  for stmt in file.statements {
    if stmt.kind == .ExportEquals { equals = stmt }
  }
  if let eq = equals {
    let name = eq.name
    return null when name == "" or "." in name or "(" in name
    return true when local_type_symbol(file, name)
    return false when local_value_symbol(file, name)
    return null
  }
  return null when script(file)
  false
}

## Bare import types whose resolved module positively refers to no type, with the offset of the `import` keyword.
export pure import_type_diagnostics(project: Project) -> List[ImportTypeDiagnostic] {
  var files: Map[Str] = {}
  if !project.manifests.is_empty() {
    files["tsconfig.json"] = "{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"noLib\":true}}"
    for unit in project.sources.keys() { files[unit] = "" }
    for {key: path, value} in project.manifests { files[path] = value }
  }
  collect {
    for unit in project.sources.keys() |> sort {
      continue when model.declaration_file(unit)
      let file = project.sources[unit]
      continue unless file.diagnostics.is_empty()
      for site in file.import_types {
        continue when site.specifier == ""
        let target = resolve_target(project, files, unit, site.specifier, resolver.TypesImport)
        continue when target == ""
        guard let typed = export_target_type(project, target) else { continue }
        continue when typed
        yield ImportTypeDiagnostic(unit:, code: "TS1340", start: site.start, message: f"Module '{site.specifier}' does not refer to a type, but is used as a type here. Did you mean 'typeof import('{site.specifier}')'?")
      }
    }
  }
}

enum ScriptDeclKind { ValueDecl, TypeDecl, ConstantEnumDecl, AliasDecl }

type ScriptDecl = {name: Str, kind: ScriptDeclKind, path: List[Str] = []}

pure script_decls(source: model.Parsed) -> List[ScriptDecl] {
  collect {
    for stmt in source.statements {
      if let .ModuleStatement(exported, inner) = stmt.kind {
        continue when exported
        if let .Declaration(_, declarators) = inner {
          for declarator in declarators {
            for name in model.pattern_names(declarator.target) {
              yield ScriptDecl(name:, kind: .ValueDecl) when name != ""
            }
          }
        } else if let .LocalFunction(function) = inner {
          yield ScriptDecl(function.name, .ValueDecl) when function.name != ""
        } else if let .LocalClass(name, _) = inner {
          yield ScriptDecl(name:, kind: .ValueDecl)
        } else if let .EnumDeclaration(name, _, form) = inner {
          yield ScriptDecl(name:, kind: if form == .ConstEnum { .ConstantEnumDecl } else { .ValueDecl })
        } else if let .NamespaceDeclaration(name, members, _) = inner {
          yield ScriptDecl(name:, kind: if model.instantiated(inner) or script_namespace_space(members) == .ConstEnumOnly { .ValueDecl } else { .TypeDecl })
        } else if let .EntityImport(name, path) = inner {
          yield ScriptDecl(name:, kind: .AliasDecl, path:)
        } else if let .LocalInterface(name, _) = inner {
          yield ScriptDecl(name:, kind: .TypeDecl)
        } else if let .LocalType(name, _) = inner {
          yield ScriptDecl(name:, kind: .TypeDecl)
        } else if let .OverloadSignature(name) = inner {
          yield ScriptDecl(name:, kind: .ValueDecl)
        } else if let .Erased(names, space) = inner {
          for name in names {
            yield ScriptDecl(name:, kind: if space == .Named or space == .Variables or space == .Space { .ValueDecl } else { .TypeDecl })
          }
        } else if stmt.name != "" {
          let meaning = global_meaning(stmt)
          if meaning == .Value {
            yield ScriptDecl(stmt.name, .ValueDecl)
          } else if meaning != .Absent {
            yield ScriptDecl(stmt.name, if inlined_enum(stmt) { .ConstantEnumDecl } else { .TypeDecl })
          }
        }
      } else {
        continue when stmt.name == ""
        let meaning = global_meaning(stmt)
        continue when meaning == .Absent
        let kind: ScriptDeclKind = if meaning == .Value { .ValueDecl } else if inlined_enum(stmt) { .ConstantEnumDecl } else { .TypeDecl }
        yield ScriptDecl(name: stmt.name, kind:)
      }
    }
  }
}

pure namespace_const_enum(members: List[model.NamespaceMember], path: List[Str]) -> Bool {
  return false when path.is_empty()
  for member in members {
    if path.len() == 1 {
      if let .EnumDeclaration(name, _, form) = member.statement {
        return true when name == path[0] and form == .ConstEnum
      }
    } else if let .NamespaceDeclaration(name, nested, _) = member.statement {
      return true when name == path[0] and namespace_const_enum(nested, path[1..])
    }
  }
  false
}

pure script_const_enum_spaces(source: model.Parsed) -> List[Str] {
  collect {
    for stmt in source.statements {
      if let .ModuleStatement(_, .Erased([], .ConstEnumSpace)) = stmt.kind {
        yield stmt.name when stmt.name != ""
      }
    }
  }
}

pure script_const_enum(project: Project, path: List[Str]) -> Bool {
  for name in project.sources.keys() {
    let source = project.sources[name]
    continue unless script(source)
    for decl in script_decls(source) {
      if decl.kind == .ConstantEnumDecl and path.len() == 1 and decl.name == path[0] { return true }
    }
    return true when path.len() == 1 and path[0] in script_const_enum_spaces(source)
    if path.len() == 1 {
      for stmt in source.statements {
        if let .ModuleStatement(_, .NamespaceDeclaration(root, members, _)) = stmt.kind {
          return true when root == path[0] and script_namespace_space(members) == .ConstEnumOnly
        }
      }
    }
    if path.len() > 1 {
      for stmt in source.statements {
        if let .ModuleStatement(_, .NamespaceDeclaration(root, members, _)) = stmt.kind {
          return true when root == path[0] and namespace_const_enum(members, path[1..])
        }
      }
    }
  }
  false
}

enum ScriptSpace { Uninstantiated, ConstEnumOnly, Instantiated }

type ScriptFlags = {value: Bool = false, namespace: Bool = false, module_value: Bool = false, const_enum: Bool = false, const_enum_only: Bool = false, ordinary: Bool = false, types: Bool = false}

type ScriptSymbol = {flags: ScriptFlags, members: List[List[model.NamespaceMember]]}

enum ScriptEvent { SpaceDeclaration(ScriptSpace), ValueDeclaration(Bool), OrdinaryDeclaration(Bool), FunctionDeclaration, ConstEnumDeclaration, TypeDeclaration }

type ScriptBind = {flags: ScriptFlags, not_const_enum_only: Bool}

pure script_ambient_body_space(body: List[model.Statement]) -> ScriptSpace {
  guard [stmt for stmt in body if model.ambient_value(stmt.kind)] == [] else { return .Instantiated }
  match [stmt for stmt in body if script_ambient_const_enum(stmt.kind)] != [] {
    true => .ConstEnumOnly
    false => .Uninstantiated
  }
}

pure script_ambient_const_enum(kind: model.Kind) -> Bool {
  if let .AmbientNamespace(space) = kind { return script_ambient_body_space(space.body) == .ConstEnumOnly }
  false
}

pure script_member_space(member: model.NamespaceMember) -> ScriptSpace {
  let item = member.statement
  if item is .LocalInterface(_, _) or item is .LocalType(_, _) or item is .ExportClause(false) { return .Uninstantiated }
  if let .EnumDeclaration(_, _, form) = item { return if form == .ConstEnum { .ConstEnumOnly } else { .Instantiated } }
  if let .EntityImport(_, _) = item { return if member.exported { .Instantiated } else { .Uninstantiated } }
  if let .NamespaceDeclaration(_, nested, _) = item { return script_namespace_space(nested) }
  if let .Erased(names, erasure) = item {
    guard names.is_empty() else { return .Instantiated }
    return .ConstEnumOnly when erasure == .ConstEnumSpace
    return .Uninstantiated
  }
  .Instantiated
}

pure script_namespace_space(members: List[model.NamespaceMember]) -> ScriptSpace {
  var state: ScriptSpace = .Uninstantiated
  for member in members {
    let child = script_member_space(member)
    return .Instantiated when child == .Instantiated
    if child == .ConstEnumOnly and state == .Uninstantiated { state = .ConstEnumOnly }
  }
  state
}

pure bind_script_event(bind: ScriptBind, event: ScriptEvent) -> ScriptBind {
  var flags = bind.flags
  var not_const = bind.not_const_enum_only
  if let .SpaceDeclaration(state) = event {
    if state == .Instantiated {
      flags.value = true
      flags.namespace = true
      flags.module_value = true
      flags.const_enum_only = false
      not_const = true
    } else if state == .ConstEnumOnly {
      flags.value = true
      flags.namespace = true
      flags.module_value = true
      if !flags.ordinary and !not_const {
        flags.const_enum_only = true
      } else {
        flags.const_enum_only = false
        not_const = true
      }
    } else {
      flags.namespace = true
    }
  } else if let .ValueDeclaration(is_enum) = event {
    flags.value = true
    if is_enum { flags.namespace = true }
  } else if let .OrdinaryDeclaration(is_enum) = event {
    flags.value = true
    flags.ordinary = true
    if is_enum { flags.namespace = true }
    if flags.const_enum_only {
      flags.const_enum_only = false
      not_const = true
    }
  } else if event == .FunctionDeclaration {
    flags.value = true
    flags.ordinary = true
    if flags.const_enum_only {
      flags.const_enum_only = false
      not_const = true
    }
  } else if event == .ConstEnumDeclaration {
    flags.value = true
    flags.namespace = true
    flags.const_enum = true
  } else if event == .TypeDeclaration {
    flags.types = true
  }
  ScriptBind(flags:, not_const_enum_only: not_const)
}

pure merge_script_flags(target: ScriptFlags, source: ScriptFlags) -> ScriptFlags {
  return target when source.const_enum and !source.module_value and (target.types or target.ordinary or target.value)
  var next = target
  if source.value and source.module_value and target.value and target.module_value and target.const_enum_only and !source.const_enum_only {
    next.const_enum_only = false
  }
  next.value = target.value or source.value
  next.namespace = target.namespace or source.namespace
  next.module_value = target.module_value or source.module_value
  next.const_enum = target.const_enum or source.const_enum
  next.ordinary = target.ordinary or source.ordinary
  next.types = target.types or source.types
  next
}

pure script_statement_event(stmt: model.Statement, name: Str) -> ScriptEvent? {
  if let .ModuleStatement(_, inner) = stmt.kind {
    if let .NamespaceDeclaration(own, nested, _) = inner {
      return .SpaceDeclaration(script_namespace_space(nested)) when own == name
      return null
    }
    if let .EnumDeclaration(own, _, form) = inner {
      return if form == .ConstEnum { .ConstEnumDeclaration } else { .OrdinaryDeclaration(true) } when own == name
      return null
    }
    if let .Erased(names, erasure) = inner {
      if erasure == .Space or erasure == .ConstEnumSpace {
        return .SpaceDeclaration(if erasure == .ConstEnumSpace { .ConstEnumOnly } else if !names.is_empty() { .Instantiated } else { .Uninstantiated }) when stmt.name == name
        return null
      }
      if name in names {
        return .ValueDeclaration(false) when erasure == .Variables
        return .OrdinaryDeclaration(false) when erasure == .Function or erasure == .Named
      }
      return null
    }
    if let .Declaration(_, declarators) = inner {
      for declarator in declarators {
        return .ValueDeclaration(false) when name in model.pattern_names(declarator.target)
      }
      return null
    }
    if let .LocalFunction(function) = inner { return .FunctionDeclaration when function.name == name }
    if let .LocalClass(own, _) = inner { return .OrdinaryDeclaration(false) when own == name }
    if let .OverloadSignature(own) = inner { return .FunctionDeclaration when own == name }
    if let .LocalInterface(own, _) = inner { return .TypeDeclaration when own == name }
    if let .LocalType(own, _) = inner { return .TypeDeclaration when own == name }
    return null
  }
  return null when stmt.name != name
  let kind = stmt.kind
  if let .AmbientNamespace(space) = kind { return .SpaceDeclaration(script_ambient_body_space(space.body)) }
  if kind is .Interface(_) or kind is .Generic(_) or kind is .TemplateInterface(_) or kind is .GenericInterface(_) or kind is .AmbientInterface(_) or kind is .TypeAlias(_) { return .TypeDeclaration }
  null
}

pure script_global_symbol(project: Project, name: Str) -> ScriptSymbol? {
  let scripts = [source_name for source_name in project.sources.keys() |> sort if script(project.sources[source_name])]
  let modules = [source_name for source_name in project.sources.keys() |> sort if !script(project.sources[source_name])]
  let members: List[List[model.NamespaceMember]] = collect {
    for source_name in scripts {
      for stmt in project.sources[source_name].statements {
        if let .ModuleStatement(_, .NamespaceDeclaration(own, nested, _)) = stmt.kind { yield nested when own == name }
      }
    }
    for source_name in modules {
      for stmt in project.sources[source_name].statements {
        if let .ModuleStatement(_, .AmbientGlobal(global_members)) = stmt.kind {
          for member in global_members {
            if let .NamespaceDeclaration(own, nested, _) = member { yield nested when own == name }
          }
        }
      }
    }
  }
  var flags: ScriptFlags? = null
  for source_name in scripts {
    var bind = ScriptBind(ScriptFlags(), false)
    var declared = false
    for stmt in project.sources[source_name].statements {
      guard let event = script_statement_event(stmt, name) else { continue }
      declared = true
      bind = bind_script_event(bind, event)
    }
    continue unless declared
    guard let earlier = flags else { flags = bind.flags; continue }
    flags = merge_script_flags(earlier, bind.flags)
  }
  for source_name in modules {
    var bind = ScriptBind(ScriptFlags(), false)
    var declared = false
    for stmt in project.sources[source_name].statements {
      if let .ModuleStatement(_, .AmbientGlobal(global_members)) = stmt.kind {
        for member in global_members {
          let label = ambient_member_name(member)
          continue when label != name
          let wrapped = model.Statement(kind: .ModuleStatement(false, member), span: model.Span(start: 0, end: 0), name: label, annotation: "", value: "", specifier: "")
          guard let event = script_statement_event(wrapped, name) else { continue }
          declared = true
          bind = bind_script_event(bind, event)
        }
      }
    }
    continue unless declared
    guard let earlier = flags else { flags = bind.flags; continue }
    flags = merge_script_flags(earlier, bind.flags)
  }
  guard let found = flags else { return null }
  ScriptSymbol(found, members)
}

pure script_member_event(member: model.NamespaceMember, name: Str) -> ScriptEvent? {
  let statement = member.statement
  if let .NamespaceDeclaration(own, nested, _) = statement {
    return .SpaceDeclaration(script_namespace_space(nested)) when own == name
    return null
  }
  if let .EnumDeclaration(own, _, form) = statement {
    return if form == .ConstEnum { .ConstEnumDeclaration } else { .OrdinaryDeclaration(true) } when own == name
    return null
  }
  if let .Erased(names, erasure) = statement {
    if erasure == .Space or erasure == .ConstEnumSpace {
      return .SpaceDeclaration(if erasure == .ConstEnumSpace { .ConstEnumOnly } else if !names.is_empty() { .Instantiated } else { .Uninstantiated })
    }
    if name in names {
      return .ValueDeclaration(false) when erasure == .Variables
      return .OrdinaryDeclaration(false) when erasure == .Function or erasure == .Named
    }
    return null
  }
  if let .Declaration(_, declarators) = statement {
    for declarator in declarators {
      return .ValueDeclaration(false) when name in model.pattern_names(declarator.target)
    }
    return null
  }
  if let .LocalFunction(function) = statement { return .FunctionDeclaration when function.name == name }
  if let .LocalClass(own, _) = statement { return .OrdinaryDeclaration(false) when own == name }
  if let .OverloadSignature(own) = statement { return .FunctionDeclaration when own == name }
  if let .LocalInterface(own, _) = statement { return .TypeDeclaration when own == name }
  if let .LocalType(own, _) = statement { return .TypeDeclaration when own == name }
  null
}

pure script_member_symbol(sources: List[List[model.NamespaceMember]], name: Str) -> ScriptSymbol? {
  let nested_sources: List[List[model.NamespaceMember]] = collect {
    for members in sources {
      for member in members {
        if let .NamespaceDeclaration(own, nested, _) = member.statement {
          yield nested when member.exported and own == name
        }
      }
    }
  }
  var flags: ScriptFlags? = null
  for members in sources {
    var bind = ScriptBind(ScriptFlags(), false)
    var declared = false
    for member in members {
      continue unless member.exported
      continue unless member_named(member.statement, name)
      guard let event = script_member_event(member, name) else { continue }
      declared = true
      bind = bind_script_event(bind, event)
    }
    continue unless declared
    guard let earlier = flags else { flags = bind.flags; continue }
    flags = merge_script_flags(earlier, bind.flags)
  }
  guard let found = flags else { return null }
  ScriptSymbol(found, nested_sources)
}

pure script_entity_kept(project: Project, path: List[Str]) -> Bool? {
  guard let root = script_global_symbol(project, path[0]) else { return null }
  return null unless root.flags.namespace
  var flags = root.flags
  var members = root.members
  let rest = path[1..]
  for index in range(rest.len()) {
    guard let next = script_member_symbol(members, rest[index]) else { return null }
    flags = next.flags
    members = next.members
    return null when index < rest.len() - 1 and !flags.namespace
  }
  return false unless flags.value
  return false when flags.const_enum or flags.const_enum_only
  true
}

pure ambient_global_member_kind(member: model.FunctionStatement) -> ScriptDeclKind {
  if let .Exported(inner) = member { return ambient_global_member_kind(inner) }
  if let .Prefixed(_, inner) = member { return ambient_global_member_kind(inner) }
  if let .Erased(names, erasure) = member {
    return .TypeDecl when erasure == .Space and names.is_empty()
    return .ValueDecl
  }
  if let .EnumDeclaration(_, _, form) = member { return if form == .ConstEnum { .ConstantEnumDecl } else { .ValueDecl } }
  if let .LocalInterface(_, _) = member { return .TypeDecl }
  if let .LocalType(_, _) = member { return .TypeDecl }
  if let .NamespaceDeclaration(_, nested, _) = member {
    return if script_namespace_space(nested) == .Uninstantiated { .TypeDecl } else { .ValueDecl }
  }
  .ValueDecl
}

pure ambient_global_decls(source: model.Parsed) -> List[ScriptDecl] {
  collect {
    for stmt in source.statements {
      if let .ModuleStatement(_, .AmbientGlobal(members)) = stmt.kind {
        for member in members {
          let label = ambient_member_name(member)
          continue when label == ""
          yield ScriptDecl(label, ambient_global_member_kind(member))
        }
      }
    }
  }
}

pure script_polluted_paths(project: Project) -> Set[Str] {
  let names = [name for name in project.sources.keys() |> sort if script(project.sources[name])]
  let decls: Map[List[ScriptDecl]] = {name: script_decls(project.sources[name]) for name in names}
  let ambient: List[ScriptDecl] = collect {
    for name in project.sources.keys() |> sort {
      continue when script(project.sources[name])
      yield @ambient_global_decls(project.sources[name])
    }
  }
  var types: Set[Str] = set.empty()
  var values: Set[Str] = set.empty()
  for name in names {
    for decl in decls[name] {
      if decl.kind == .TypeDecl { types = types.add(decl.name) } else if decl.kind == .ValueDecl { values = values.add(decl.name) }
    }
  }
  for decl in ambient {
    if decl.kind == .TypeDecl { types = types.add(decl.name) } else if decl.kind == .ValueDecl { values = values.add(decl.name) }
  }
  var polluted: Set[Str] = set.empty()
  for name in types { if name in values { polluted = polluted.add(name) } }
  for position in range(names.len()) {
    let file = names[position]
    for decl in decls[file] {
      continue unless decl.kind == .AliasDecl
      let own = decl.name
      var earlier = false
      var later = false
      for other in range(names.len()) {
        continue when other == position
        for entry in decls[names[other]] {
          continue when entry.name != own
          if other < position { earlier = true } else if entry.kind == .ValueDecl { later = true }
        }
        if own in script_const_enum_spaces(project.sources[names[other]]) {
          if other < position { earlier = true } else { later = true }
        }
      }
      if [entry for entry in ambient if entry.name == own and entry.kind == .ValueDecl] != [] { later = true }
      continue when earlier or !later
      let same = [entry for entry in decls[file] if entry.name == own]
      continue when same.len() > 1
      polluted = polluted.add(decl.path.join("."))
    }
  }
  polluted
}

pure ambient_const_enum_visible(project: Project, member: model.FunctionStatement) -> Bool {
  if let .EnumDeclaration(named, _, .ConstEnum) = member {
    if let symbol = script_global_symbol(project, named) { return symbol.flags.const_enum }
    return true
  }
  false
}

## What the project decides about the names of one file. Script globals merge in file order, here taken as the sorted order of file names; a program that lists its files in another order would merge them in that order.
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
        if stmt.kind == .NamespaceImport and project.whole and ambient_export_meaning(project, stmt.specifier) == .Type {
          values[stmt.name] = false
          continue
        }
        if !typed and project.whole and stmt.specifier != "" {
          values[if imported { stmt.name } else { "export " + stmt.name }] = true
        }
        continue
      }
      if imported or (typed and stmt.value != "*") or stmt.kind == .NamespaceImport {
        scope = lowering.aliased(scope, imported_scope(project, file, stmt, 0), stmt.name, stmt.name)
      }

      if stmt.kind == .NamespaceImport {
        if exported_meaning(project, target, "*") == .Type { values[stmt.name] = false }
        continue
      }
      continue when typed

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
      yield @[member for member in lowering.module_scope(project.sources[name].statements) if member.statement is .NamespaceDeclaration(_, _, _) or member.statement is .EnumDeclaration(_, _, _) or member.statement is .Declaration(.Const, _)]
    }
    for name in project.sources.keys() |> sort {
      for stmt in project.sources[name].statements {
        if let .ModuleStatement(_, .AmbientGlobal(members)) = stmt.kind {
          yield @[model.NamespaceMember(true, member) for member in members if ambient_const_enum_visible(project, member)]
        }
      }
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
  let polluted = if script(file) { script_polluted_paths(project) } else { set.empty() }
  for stmt in file.statements {
    if let .ModuleStatement(_, .EntityImport(_, path)) = stmt.kind {
      let key = "entity " + path.join(".")
      let resolution = resolve_entity(project, file, path, path.len() == 1, 0)
      if script(file) and resolution.target != .LocalAlias and resolution.target != .Forbidden {
        if path.join(".") in polluted and !script_const_enum(project, path) {
          values[key] = true
        } else if let kept = script_entity_kept(project, path) {
          values[key] = kept
        } else if resolution.target == .OnlyType {
          values[key] = false
        } else {
          values[key] = true
        }
      } else if resolution.target == .Runtime or resolution.target == .LocalAlias {
        values[key] = true
      } else if resolution.target == .OnlyType {
        if path.join(".") in polluted and !script_const_enum(project, path) {
          values[key] = true
        } else {
          values[key] = false
        }
      } else if resolution.target == .Forbidden {
        values[key] = false
      }
      if script(file) and resolution.target != .Runtime and resolution.target != .LocalAlias and later_script_value(project, file.source.name, stmt.name) {
        values["kept alias " + stmt.name] = true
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
  for stmt in file.statements {
    if stmt.kind == .LocalExport and require_alias(file, stmt.value) { values["kept specifier " + stmt.value] = true }
  }
  for stmt in file.statements {
    if stmt.kind == .ExportEquals and stmt.name != "" {
      if resolve_entity(project, file, stmt.name.split("."), true, 0).target == .OnlyType { values["elided export equals"] = true }
    }
  }
  lowering.Bindings(values:, erased:, scope:, outside:)
}

## An import alias that references a declaration imported using 'import type'.
export type ImportEqualsDiagnostic = {unit: Str, code: Str, start: Int, message: Str}

pure type_only_local(project: Project, file: model.Parsed, module: Str, local: Str, rest: List[Str], depth: Int) -> Bool {
  return false when depth > depth_limit
  for stmt in file.statements {
    guard stmt.name == local else { continue }
    if stmt.kind is .TypeOnly(.NamedImport) and stmt.specifier != "" and !require_alias(file, local) { return true }
    if stmt.kind == .NamespaceImport {
      return false when rest.is_empty()
      let target = resolved(project, module, stmt.specifier)
      return false when target == ""
      return type_only_member(project, target, rest, depth + 1)
    }
    if stmt.kind is .Import(_) or stmt.kind == .DefaultImport {
      let target = resolved(project, module, stmt.specifier)
      return false when target == ""
      var next = [if stmt.kind == .DefaultImport { "default" } else if stmt.value != "" { stmt.value } else { stmt.name }]
      next += rest
      return type_only_member(project, target, next, depth + 1)
    }
    return false
  }
  false
}

pure type_only_member(project: Project, module: Str, path: List[Str], depth: Int) -> Bool {
  return false when depth > depth_limit or path.is_empty()
  guard let file = project.sources.get(module) else { return false }
  return false unless file.diagnostics.is_empty()
  for stmt in file.statements {
    if let .ModuleStatement(exported, inner) = stmt.kind {
      return false when exported and module_entry_named(stmt, inner, path[0])
    } else if stmt.kind == .LocalExport and stmt.name == path[0] {
      return type_only_local(project, file, module, stmt.value, path[1..], depth + 1)
    } else if stmt.kind == .Reexport and stmt.name == path[0] {
      let target = resolved(project, module, stmt.specifier)
      return false when target == ""
      var next = [if stmt.value != "" { stmt.value } else { path[0] }]
      next += path[1..]
      return type_only_member(project, target, next, depth + 1)
    }
  }
  for stmt in file.statements {
    if stmt.kind == .ExportAll and stmt.name == "" {
      let target = resolved(project, module, stmt.specifier)
      return true when target != "" and type_only_member(project, target, path, depth + 1)
    }
  }
  false
}

pure type_only_alias(project: Project, file: model.Parsed, path: List[Str], depth: Int) -> Bool {
  return false when depth > depth_limit or path.is_empty()
  for stmt in file.statements {
    if stmt.name == path[0] and stmt.kind is .TypeOnly(.NamedImport) and stmt.specifier != "" and !require_alias(file, path[0]) {
      return resolved(project, file.source.name, stmt.specifier) != ""
    }
  }
  return false when path.len() == 1
  for stmt in file.statements {
    guard stmt.name == path[0] else { continue }
    if stmt.kind == .NamespaceImport {
      let target = resolved(project, file.source.name, stmt.specifier)
      return false when target == ""
      return type_only_member(project, target, path[1..], depth + 1)
    }
    if stmt.kind is .Import(_) or stmt.kind == .DefaultImport {
      let target = resolved(project, file.source.name, stmt.specifier)
      return false when target == ""
      var next = [if stmt.kind == .DefaultImport { "default" } else if stmt.value != "" { stmt.value } else { stmt.name }]
      next += path[1..]
      return type_only_member(project, target, next, depth + 1)
    }
    return false
  }
  false
}

## Import aliases whose entity name references a declaration imported using 'import type'.
export pure import_equals_diagnostics(project: Project) -> List[ImportEqualsDiagnostic] {
  collect {
    for unit in project.sources.keys() |> sort {
      let file = project.sources[unit]
      continue unless file.diagnostics.is_empty()
      for stmt in file.statements {
        if let .ModuleStatement(_, .EntityImport(_, path)) = stmt.kind {
          if let span = stmt.name_span {
            if type_only_alias(project, file, path, 0) {
              yield ImportEqualsDiagnostic(unit:, code: "TS1380", start: span.start, message: "An import alias cannot reference a declaration that was imported using 'import type'.")
            }
          }
        }
      }
    }
  }
}
