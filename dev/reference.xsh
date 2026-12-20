type Artifact = {name: Str, code: Str, sourceMap: Str, sha256: Str}

const bun = p".work/tmp/bun-darwin-aarch64/bun"
exit 1 unless hash.sha256(bun)?.hex() == "1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00"
const root = p".work/tmp/execution"
root.mkdir()
let emitted = run.text xsh src/xts.xsh -- emit tests/project
let names: List[Str] = collect {
  for line in emitted.trim().split("\n") {
    let artifact = json.decode(line)?.require(Artifact)?
    exit 1 unless artifact.name in ["main", "lib"] and artifact.sha256 == bytes.from_text(artifact.code).sha256().hex()
    let name = artifact.name
    yield name
    fp"{root}/{name}.js".write_atomic(artifact.code)
    fp"{root}/{name}.js.map".write_atomic(artifact.sourceMap)
  }
}
exit 1 unless names == ["main", "lib"]
let bundle = run.text xsh src/xts.xsh -- bundle tests/project
fp"{root}/bundle.js".write_atomic(bundle)
fp"{root}/host.js".write_atomic("globalThis.print = console.log;")

for name in ["main", "bundle"] {
  let file = fp"{root}/{name}.js"
  let host = path.absolute(fp"{root}/host.js")?
  let output = run.text --timeout=10s $bun --no-install --preload $host $file
  exit 1 unless output.trim() == "42"
  print f"oracle bun 1.5.0 {name}: 42"
}
