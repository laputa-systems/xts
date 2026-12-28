##! Content-addressed cache of the standard-library global environment.
##!
##! The key covers the artifact format version and the selected lib closure: each
##! file name in library order with the SHA-256 of its text. An artifact holds the
##! sorted global value and type names. A corrupt, truncated or differently keyed
##! artifact is a miss, never a partial environment.
use src.checker.environment
use src.core.model

## Artifact format version: bump when the payload schema or the scan semantics change.
export const format_version = 1

## The artifact payload: the key it was built for and the sorted global name sets.
export type Artifact = {format: Int, key: Str, values: List[Str], types: List[Str]}

## The content-addressed key of a selected library closure: format version and each
## file's name with the SHA-256 of its text, in library order, hashed again.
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

## Serialize an environment as the artifact text for the key. Field and name order stay sorted so identical environments encode to identical bytes.
export pure encode(known: environment.Environment, cache_key: Str) -> Result[Str, Error] {
  let artifact = Artifact(
    format: format_version,
    key: cache_key,
    values: known.values.keys() |> sort(),
    types: known.types.keys() |> sort(),
  )
  json.encode(artifact)
}

## Decode an artifact only when it parses, carries this format version and names the expected key; null is a cache miss.
export pure decode(text: Str, cache_key: Str) -> environment.Environment? {
  guard let value = json.decode(text) else { return null }
  guard let artifact = value.require(Artifact) else { return null }
  return null unless artifact.format == format_version and artifact.key == cache_key
  environment.from_lists(artifact.values, artifact.types)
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
