##! Content-addressed cache of the standard-library global environment and declaration types.
##!
##! The key covers the artifact format version and the selected lib closure: each file name in
##! library order with the SHA-256 of its text. Two artifacts share one Artifact schema and key:
##! the environment artifact holds the sorted global value and type names the check path reads,
##! and the declarations artifact holds each lib file's resolved interface templates and type
##! aliases in the compact JSON-compatible encoding of environment_codec. They stay separate
##! because decoding the declaration payload costs far more than the name scan it replaces; a
##! corrupt, truncated or differently keyed artifact is a miss, never partial data.
use src.checker.environment
use src.checker.environment_codec
use src.core.model

## Artifact format version: bump when the payload schema or the scan semantics change.
export const format_version = 2

## An artifact carries the key it was built for and its kind: an environment artifact holds the sorted global name sets, a declarations artifact holds the encoded per-file type declarations.
export type Artifact = {format: Int, key: Str, kind: Str, values: List[Str], types: List[Str], declarations: List[Any]? = null}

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
  let artifact = Artifact(format: format_version, key: cache_key, kind: "env", values: known.values.keys() |> sort(), types: known.types.keys() |> sort())
  json.encode(artifact)
}

## Decode an environment artifact only when it parses, carries this format version and names the expected key; null is a cache miss.
export pure decode(text: Str, cache_key: Str) -> environment.Environment? {
  guard let value = json.decode(text) else { return null }
  guard let artifact = value.require(Artifact) else { return null }
  return null unless artifact.format == format_version and artifact.key == cache_key and artifact.kind == "env"
  environment.from_lists(artifact.values, artifact.types)
}

## Serialize parsed declaration files as the declarations artifact text for the key.
export pure encode_types(files: List[environment_codec.TemplateFile], cache_key: Str) -> Result[Str, Error] {
  let artifact = Artifact(format: format_version, key: cache_key, kind: "types", values: [], types: [], declarations: environment_codec.encode_files(files))
  json.encode(artifact)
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

## The first interface template declared under a name across these declaration files, in file order.
export pure template_of(files: List[environment_codec.TemplateFile], name: Str) -> model.InterfaceTemplate? {
  for file in files {
    if let Ok(found) = file.interfaces.get(name) { return found }
  }
  null
}

## The first type alias declared under a name across these declaration files, in file order.
export pure alias_of(files: List[environment_codec.TemplateFile], name: Str) -> model.AliasDeclaration? {
  for file in files {
    if let Ok(found) = file.aliases.get(name) { return found }
  }
  null
}

## The interface templates declared under a name across these files, first declaration in file order.
export pure interfaces(files: List[environment_codec.TemplateFile]) -> Map[model.InterfaceTemplate] {
  var found: Map[model.InterfaceTemplate] = {}
  for file in files {
    for {key: name, value: template} in file.interfaces {
      if name not in found { found[name] = template }
    }
  }
  found
}

## The type aliases declared under a name across these files, first declaration in file order.
export pure aliases(files: List[environment_codec.TemplateFile]) -> Map[model.AliasDeclaration] {
  var found: Map[model.AliasDeclaration] = {}
  for file in files {
    for {key: name, value: alias} in file.aliases {
      if name not in found { found[name] = alias }
    }
  }
  found
}
