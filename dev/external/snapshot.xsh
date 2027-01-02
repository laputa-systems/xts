##! Snapshot input digests shared by the Stuff external harnesses.
## One snapshot file and the SHA-256 its manifest records.
export type Recorded = {name: Str, sha256: Str}

## The file's SHA-256 in lowercase hex, or "missing" when it cannot be read.
export proc file_sha(path: Path) -> Str {
  if let Ok(digest) = hash.sha256(path) {
    return digest.hex()
  }
  "missing"
}

## Verify every recorded file under base, returning [path, sha256] pairs for the receipt.
export proc verify_inputs(base: Str, fixtures: List[Recorded]) -> Result[List[List[Str]], Error] {
  let inputs: List[List[Str]] = collect {
    for file in fixtures {
      let path = f"{base}/{file.name}"
      let digest = file_sha(fp"{path}")
      if digest != file.sha256 {
        fail f"input mismatch: {path} has sha256 {digest}, recorded {file.sha256}"
      }
      yield [path, digest]
    }
  }
  Ok(inputs)
}
