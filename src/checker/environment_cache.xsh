##! Content-addressed cache of the standard-library global environment and declaration types.
##!
##! The key covers the artifact format version and the selected lib closure: each file name in
##! library order with the SHA-256 of its text. Two artifacts share one Artifact schema and key:
##! the environment artifact holds the sorted global value and type names the check path reads plus each generic interface's written type parameter names,
##! and the declarations artifact holds each lib file's resolved interface templates, type aliases
##! and typed global values in the compact JSON-compatible encoding of environment_codec. They stay
##! separate because the environment artifact is the cheap name-only payload checks always read,
##! while declaration templates decode on demand by name from an index over the encoded rows. A
##! corrupt, truncated or differently keyed artifact is a miss, never partial data.
use src.checker.environment
use src.checker.environment_codec
use src.core.model

## Artifact format version: bump when the payload schema or the scan semantics change.
export const format_version = 8

## An artifact carries the key it was built for and its kind: an environment artifact holds the sorted global name sets and the generic parameter display map, a declarations artifact holds the encoded per-file type declarations.
export type Artifact = {format: Int, key: Str, kind: Str, values: List[Str], types: List[Str], declarations: List[Any]? = null, members: Map[List[Str]]? = null, bases: Map[List[Str]]? = null, generics: Map[Str]? = null, required: Map[Int]? = null, constraints: Map[List[Str]]? = null}

## The content-addressed key of a selected library closure: format version and each file's name with the SHA-256 of its text, in library order, hashed again.
export pure key(sources: List[model.Source]) -> Str {
  var text = f"xts-stdlib-env-v{format_version}\n"
  for source in sources {
    text += f"{source.name}:{bytes.from_text(source.text).sha256().hex()}\n"
  }
  bytes.from_text(text).sha256().hex()
}

## The cache file an environment for the key lives in.
export pure entry_path(directory: Path, cache_key: Str) -> Path {
  fp"{directory}/stdlib-env-{cache_key}.json"
}

## The cache file the declaration types for the key live in.
export pure declarations_path(directory: Path, cache_key: Str) -> Path {
  fp"{directory}/stdlib-types-{cache_key}.json"
}

## Serialize an environment as the environment artifact text for the key. Field and name order stay sorted so identical environments encode to identical bytes.
export pure encode(known: environment.Environment, cache_key: Str) -> Result[Str, Error] {
  let artifact = Artifact(format: format_version, key: cache_key, kind: "env", values: known.values.keys() |> sort(), types: known.types.keys() |> sort(), members: known.type_members, bases: known.type_bases, generics: known.type_generics, required: known.type_required, constraints: known.type_constraints)
  json.encode(artifact)
}

## Decode an environment artifact only when it parses, carries this format version and names the expected key; null is a cache miss.
export pure decode(text: Str, cache_key: Str) -> environment.Environment? {
  guard let value = json.decode(text) else { return null }
  guard let artifact = value.require(Artifact) else { return null }
  return null unless artifact.format == format_version and artifact.key == cache_key and artifact.kind == "env"
  guard let members = artifact.members else { return null }
  guard let bases = artifact.bases else { return null }
  guard let generics = artifact.generics else { return null }
  guard let required = artifact.required else { return null }
  guard let constraints = artifact.constraints else { return null }
  environment.from_lists(artifact.values, artifact.types, members, bases, generics, required, constraints)
}

## Serialize an already encoded declarations payload as the declarations artifact text for the key.
export pure encode_artifact(payload: List[Any], cache_key: Str) -> Result[Str, Error] {
  let artifact = Artifact(format: format_version, key: cache_key, kind: "types", values: [], types: [], declarations: payload)
  json.encode(artifact)
}

## Serialize parsed declaration files as the declarations artifact text for the key.
export pure encode_types(files: List[environment_codec.TemplateFile], cache_key: Str) -> Result[Str, Error] {
  encode_artifact(environment_codec.encode_files(files), cache_key)
}

## Decode a declarations artifact only when it parses, carries this format version, names the expected key and every declaration decodes; null is a cache miss.
export pure decode_types(text: Str, cache_key: Str) -> List[environment_codec.TemplateFile]? {
  guard let value = json.decode(text) else { return null }
  guard let artifact = value.require(Artifact) else { return null }
  return null unless artifact.format == format_version and artifact.key == cache_key and artifact.kind == "types"
  guard let declarations = artifact.declarations else { return null }
  environment_codec.decode_files(declarations)
}

## The environment for these library sources: a valid cached artifact, else a scan whose artifact replaces the cache file. Cache write failures leave the scan result intact.
export proc cached(directory: Path, sources: List[model.Source]) [fs, error] -> Result[environment.Environment, Error] {
  let cache_key = key(sources)
  let path = entry_path(directory, cache_key)
  if path.exists() and !path.is_symlink() and path.is_file() {
    if let Ok(text) = path.read_text() {
      if let found = decode(text, cache_key) { return Ok(found) }
    }
  }
  let scanned = environment.scan(sources)
  let _ = directory.mkdir()
  guard let encoded = encode(scanned, cache_key) else { return Ok(scanned) }
  let _ = path.write_atomic(encoded)
  Ok(scanned)
}

## The declaration types for these library sources: a valid cached artifact, else a parse whose artifact replaces the cache file. Cache write failures leave the parsed declarations intact.
export proc cached_types(directory: Path, sources: List[model.Source]) [fs, error] -> Result[List[environment_codec.TemplateFile], Error] {
  let cache_key = key(sources)
  let path = declarations_path(directory, cache_key)
  if path.exists() and !path.is_symlink() and path.is_file() {
    if let Ok(text) = path.read_text() {
      if let found = decode_types(text, cache_key) { return Ok(found) }
    }
  }
  let parsed = environment_codec.files(sources)
  let _ = directory.mkdir()
  guard let encoded = encode_types(parsed, cache_key) else { return Ok(parsed) }
  let _ = path.write_atomic(encoded)
  Ok(parsed)
}

## One encoded row of a file's declarations at a fixed position: its file and row in the whole-payload form, or its byte offset and length in the chunked artifact body.
export type Located = {file: Int = 0, row: Int = 0, offset: Int = 0, length: Int = 0, kind: Str = ""}

## The decoded declarations artifact: the per-file encoded declaration rows or the chunked artifact text, plus a name index into them. Templates, aliases and values decode from their encoded rows only when asked for by name.
export type Declarations = {files: List[Any], interfaces: Map[List[Located]], aliases: Map[List[Located]], values: Map[List[Located]], raw: Str = "", body: Int = 0}

## No decoded declarations.
export pure empty_declarations() -> Declarations {
  Declarations(files: [], interfaces: {}, aliases: {}, values: {})
}

pure any_map(value: Any) -> Map[Any]? {
  guard let found = value.require(Map[Any]) else { return null }
  found
}

pure name_of(entry: Map[Any]) -> Str? {
  guard let found = (entry.get("n") ?? null).require(Str) else { return null }
  found
}

pure rows_of(entry: Map[Any], field: Str) -> List[Any]? {
  return [] when !(field in entry)
  guard let found = (entry.get(field) ?? null).require(List[Any]) else { return null }
  found
}

pure map_value(entry: Map[Any], field: Str) -> Any {
  entry.get(field) ?? null
}

pure indexed(by_name: Map[List[Located]], name: Str, at: Located) -> Map[List[Located]] {
  var found = by_name
  found[name] = (found.get(name) ?? []) + [at]
  found
}

pure index_kind(files: List[Any], field: Str, by_name: Map[List[Located]]) -> Map[List[Located]]? {
  var found = by_name
  for file_index in range(files.len()) {
    guard let entry = any_map(files[file_index]) else { return null }
    guard let _ = name_of(entry) else { return null }
    guard let rows = rows_of(entry, field) else { return null }
    for row_index in range(rows.len()) {
      guard let row = any_map(rows[row_index]) else { return null }
      guard let name = name_of(row) else { return null }
      found = indexed(found, name, Located(file: file_index, row: row_index, offset: 0, length: 0, kind: field))
    }
  }
  found
}

## Index the encoded declaration files by type, alias and value name; null when any file or row lacks its name.
export pure index_files(files: List[Any]) -> Declarations? {
  for item in files {
    guard let entry = any_map(item) else { return null }
    guard let _ = name_of(entry) else { return null }
  }
  guard let type_map = index_kind(files, "t", {}) else { return null }
  guard let alias_map = index_kind(files, "a", {}) else { return null }
  guard let value_map = index_kind(files, "d", {}) else { return null }
  Declarations(files:, interfaces: type_map, aliases: alias_map, values: value_map)
}

type ChunkBuild = {offset: Int, lines: List[Str], chunks: List[Str]}

pure chunk_rows(rows: List[Any], tag: Str, file_index: Int, offset0: Int, lines0: List[Str], chunks0: List[Str]) -> Result[ChunkBuild, Error] {
  var offset = offset0
  var lines = lines0
  var chunks = chunks0
  for item in rows {
    guard let row = any_map(item) else { return Err(error.failure("malformed declaration row")) }
    guard let name = name_of(row) else { return Err(error.failure("declaration row without a name")) }
    guard let encoded = json.encode(row) else { return Err(error.failure("declaration row does not encode")) }
    lines += [f"{tag}\t{name}\t{file_index}\t{offset}\t{encoded.byte_len()}"]
    chunks += [encoded]
    offset += encoded.byte_len() + 1
  }
  Ok(ChunkBuild(offset:, lines:, chunks:))
}

pure payload_names(payload: List[Any]) -> Result[List[Any], Error] {
  var ok = true
  let names: List[Any] = collect {
    for item in payload {
      guard let entry = any_map(item) else { ok = false; break }
      guard let file_name = name_of(entry) else { ok = false; break }
      yield file_name
    }
  }
  return Err(error.failure("declaration file is malformed")) unless ok
  Ok(names)
}

## Serialize an encoded payload as a line-indexed artifact: a header line naming the key and files, index lines of kind, name, file, byte offset and length, then the row chunks after a separator line. Lookups slice and decode only the requested rows.
export pure encode_declarations(payload: List[Any], cache_key: Str) -> Result[Str, Error] {
  let names = match payload_names(payload) {
    Err(err) => { return Err(err) }
    Ok(found) => found
  }
  var offset = 0
  var lines = []
  var chunks = []
  for file_index in range(payload.len()) {
    guard let entry = any_map(payload[file_index]) else { return Err(error.failure("declaration file is not a record")) }
    for tag in ["t", "a", "d"] {
      guard let rows = rows_of(entry, tag) else { return Err(error.failure("declaration rows are malformed")) }
      match chunk_rows(rows, tag, file_index, offset, lines, chunks) {
        Err(err) => { return Err(err) }
        Ok(found) => { offset = found.offset; lines = found.lines; chunks = found.chunks }
      }
    }
  }
  var header: Map[Any] = {}
  header["format"] = format_version
  header["key"] = cache_key
  header["kind"] = "types-index"
  header["files"] = names
  guard let head = json.encode(header) else { return Err(error.failure("declaration header does not encode")) }
  Ok(head + "\n" + lines.join("\n") + "\n---\n" + chunks.join("\n") + "\n")
}

type IndexLine = {kind: Str, name: Str, file: Int, offset: Int, length: Int}

pure parse_index_line(line: Str) -> IndexLine? {
  let parts = line.split("\t")
  return null unless parts.len() == 5
  let file = parts[2].parse_int() ?? -1
  let offset = parts[3].parse_int() ?? -1
  let length = parts[4].parse_int() ?? -1
  return null when file < 0 or offset < 0 or length < 0
  IndexLine(kind: parts[0], name: parts[1], file:, offset:, length:)
}

pure index_chunked(text: Str, first_break: Int, cache_key: Str) -> Declarations? {
  let head_line = text.byte_slice(0, first_break)
  guard let head_value = json.decode(head_line) else { return null }
  guard let header = any_map(head_value) else { return null }
  guard let format = map_value(header, "format").require(Int) else { return null }
  return null unless format == format_version
  guard let header_key = map_value(header, "key").require(Str) else { return null }
  return null unless header_key == cache_key
  guard let kind = map_value(header, "kind").require(Str) else { return null }
  return null unless kind == "types-index"
  guard let names = map_value(header, "files").require(List[Any]) else { return null }
  var type_map: Map[List[Located]] = {}
  var alias_map: Map[List[Located]] = {}
  var value_map: Map[List[Located]] = {}
  var cursor = first_break + 1
  var body_start = -1
  while cursor < text.byte_len() {
    let next_break = text.find("\n", cursor) ?? -1
    return null when next_break < 0
    let line = text.byte_slice(cursor, next_break - cursor)
    let consumed = next_break + 1 - cursor
    if line == "---" {
      body_start = next_break + 1
      break
    }
    guard let row = parse_index_line(line) else { return null }
    let loc = Located(file: row.file, row: 0, offset: row.offset, length: row.length, kind: row.kind)
    if row.kind == "t" {
      type_map = indexed(type_map, row.name, loc)
    } else if row.kind == "a" {
      alias_map = indexed(alias_map, row.name, loc)
    } else if row.kind == "d" {
      value_map = indexed(value_map, row.name, loc)
    } else {
      return null
    }
    cursor += consumed
  }
  return null when body_start < 0
  Declarations(files: names, interfaces: type_map, aliases: alias_map, values: value_map, raw: text, body: body_start)
}

## Decode a declarations artifact into its name index: a line-indexed artifact parses only its header and index lines, while a whole-payload artifact indexes its rows. Null when the format, key or kind differ or the index is malformed.
export pure decode_declarations(text: Str, cache_key: Str) -> Declarations? {
  let first_break = text.find("\n") ?? -1
  if first_break >= 0 {
    let head = text.byte_slice(0, first_break)
    return index_chunked(text, first_break, cache_key) when head.starts_with("{")
  }
  guard let value = json.decode(text) else { return null }
  guard let artifact = value.require(Artifact) else { return null }
  return null unless artifact.format == format_version and artifact.key == cache_key and artifact.kind == "types"
  guard let payload = artifact.declarations else { return null }
  index_files(payload)
}

pure located_value(decls: Declarations, loc: Located) -> Any {
  guard decls.raw == "" else {
    let body_len = decls.raw.byte_len() - decls.body
    return null when loc.offset < 0 or loc.length < 0 or loc.offset + loc.length > body_len
    return json.decode(decls.raw.byte_slice(decls.body + loc.offset, loc.length)) ?? null
  }
  return null when loc.file < 0 or loc.file >= decls.files.len()
  guard let entry = any_map(decls.files[loc.file]) else { return null }
  guard let rows = rows_of(entry, loc.kind) else { return null }
  return null when loc.row < 0 or loc.row >= rows.len()
  rows[loc.row]
}

## Merge interface declarations in order: the first declaration's type parameters, every declaration's bases and members concatenated in order.
export pure merge_templates(templates: List[model.InterfaceTemplate]) -> model.InterfaceTemplate? {
  return null when templates.is_empty()
  let first = templates[0]
  var exported = first.exported
  var parameters = first.parameters
  var bases: List[model.SignatureType] = []
  var members: List[model.InterfaceMember] = []
  for template in templates {
    if template.exported { exported = true }
    if template.parameters.len() > parameters.len() { parameters = template.parameters }
    for base in template.bases { if base not in bases { bases += [base] } }
    for member in template.members { members += [member] }
  }
  model.InterfaceTemplate(exported:, parameters:, bases:, members:)
}

## The merged interface template declared under a name, decoding only that name's declarations; null when none exists or one is malformed.
export pure interface_named(decls: Declarations, name: Str) -> model.InterfaceTemplate? {
  let located = decls.interfaces.get(name) ?? []
  return null when located.is_empty()
  var ok = true
  let templates: List[model.InterfaceTemplate] = collect {
    for loc in located {
      guard let row = any_map(located_value(decls, loc)) else { ok = false; break }
      guard let template = environment_codec.decode_template(map_value(row, "v"), 0) else { ok = false; break }
      yield template
    }
  }
  return null unless ok
  merge_templates(templates)
}

## The first type alias declared under a name; null when none exists or it is malformed.
export pure alias_named(decls: Declarations, name: Str) -> model.AliasDeclaration? {
  let located = decls.aliases.get(name) ?? []
  guard let loc = located.get(0) ?? null else { return null }
  guard let row = any_map(located_value(decls, loc)) else { return null }
  environment_codec.decode_alias(map_value(row, "v"), 0)
}

## The first declared type of a global value under a name; null when none exists or it is malformed.
export pure value_named(decls: Declarations, name: Str) -> model.SignatureType? {
  let located = decls.values.get(name) ?? []
  guard let loc = located.get(0) ?? null else { return null }
  guard let row = any_map(located_value(decls, loc)) else { return null }
  environment_codec.decode_type(map_value(row, "v"), 0)
}

## Every declared type of a global value name in declaration order; empty when the declarations name none.
export pure value_types(decls: Declarations, name: Str) -> List[model.SignatureType] {
  let located = decls.values.get(name) ?? []
  collect {
    for loc in located {
      guard let row = any_map(located_value(decls, loc)) else { continue }
      guard let found = environment_codec.decode_type(map_value(row, "v"), 0) else { continue }
      yield found
    }
  }
}

## Whether these declarations name a global interface or type alias.
export pure type_named(decls: Declarations, name: Str) -> Bool {
  name in decls.interfaces or name in decls.aliases
}

## The declaration types for these library sources as an index: a valid cached artifact, else a parse whose artifact replaces the cache file. Cache write failures leave the parsed declarations intact.
export proc cached_declarations(directory: Path, sources: List[model.Source]) [fs, error] -> Result[Declarations, Error] {
  let cache_key = key(sources)
  let path = declarations_path(directory, cache_key)
  if path.exists() and !path.is_symlink() and path.is_file() {
    if let Ok(text) = path.read_text() {
      if let found = decode_declarations(text, cache_key) { return Ok(found) }
    }
  }
  let parsed = environment_codec.files(sources)
  let _ = directory.mkdir()
  let payload = environment_codec.encode_files(parsed)
  let declarations = index_files(payload) ?? empty_declarations()
  if let Ok(encoded) = encode_declarations(payload, cache_key) { let _ = path.write_atomic(encoded) }
  Ok(declarations)
}

## The declarations index parsed directly from the library sources: the same model a decoded warm artifact yields, for when no cache directory is set or the artifact is absent.
export pure parsed_declarations(sources: List[model.Source]) -> Declarations {
  index_files(environment_codec.encode_files(environment_codec.files(sources))) ?? empty_declarations()
}

## The merged interface template declared under a name across these declaration files, in file order.
export pure template_of(files: List[environment_codec.TemplateFile], name: Str) -> model.InterfaceTemplate? {
  let found: List[model.InterfaceTemplate] = collect {
    for file in files {
      for item in file.interfaces {
        yield item.template when item.name == name
      }
    }
  }
  merge_templates(found)
}

## The first type alias declared under a name across these declaration files, in file order.
export pure alias_of(files: List[environment_codec.TemplateFile], name: Str) -> model.AliasDeclaration? {
  for file in files {
    for item in file.aliases {
      return item.alias when item.name == name
    }
  }
  null
}

## The merged interface templates declared across these files by name.
export pure interfaces(files: List[environment_codec.TemplateFile]) -> Map[model.InterfaceTemplate] {
  var grouped: Map[List[model.InterfaceTemplate]] = {}
  for file in files {
    for item in file.interfaces {
      grouped[item.name] = (grouped.get(item.name) ?? []) + [item.template]
    }
  }
  var found: Map[model.InterfaceTemplate] = {}
  for {key: name, value: templates} in grouped {
    if let merged = merge_templates(templates) { found[name] = merged }
  }
  found
}

## The type aliases declared across these files by name, first declaration in file order.
export pure aliases(files: List[environment_codec.TemplateFile]) -> Map[model.AliasDeclaration] {
  var found: Map[model.AliasDeclaration] = {}
  for file in files {
    for item in file.aliases {
      if item.name not in found { found[item.name] = item.alias }
    }
  }
  found
}
