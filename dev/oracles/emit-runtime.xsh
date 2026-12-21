type Artifact = {name: Str, code: Str, sourceMap: Str, sha256: Str}

guard args.len() == 1 else {
  print "usage: xsh dev/oracles/emit-runtime.xsh -- BUN"
  exit 2
}
let bun = fp"{args[0]}"
exit 1 unless hash.sha256(bun)?.hex() == "1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00"
let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
for item in [
  {name: "utilities", expected: "[true,false,7,0,\"required\"]\n", supported: true},
  {name: "arrows", expected: "[{\"ok\":false,\"n\":0,\"list\":[]},41]\n", supported: true},
  {name: "asi", expected: "undefined\n", supported: false},
  {name: "precedence", expected: "[false,true]\n", supported: true},
  {name: "objects", expected: "[[\"value\",\"first\",\"nested\",\"later\"],42,1,2,2,3,3]\n", supported: true},
] {
  let project = fp"tests/oracles/emit_runtime/{item.name}"
  let source = fp"{project}/main.ts"
  let original = run.capture --text --timeout=10s $bun --no-install dev/oracles/emit-runtime-driver.js $source $item.name
  exit 1 unless original.status.ok and original.stdout == item.expected and original.stderr == ""
  let result = run.capture --text --timeout=10s xsh src/xts.xsh -- emit $project
  if item.supported {
    exit 1 unless result.status.ok and result.stderr == ""
    let artifact = json.decode(result.stdout)?.require(Artifact)?
    exit 1 unless artifact.name == "main" and artifact.sha256 == bytes.from_text(artifact.code).sha256().hex()
    let output = fp"{root}/{item.name}.js"
    output.write_atomic(artifact.code)
    let emitted = run.capture --text --timeout=10s $bun --no-install dev/oracles/emit-runtime-driver.js $output $item.name
    exit 1 unless emitted.status.ok and emitted.stdout == item.expected and emitted.stderr == ""
    print f"{item.name}: source and emitted runtime match"
  } else {
    exit 1 unless result.status.exited_with(2) and result.stdout == "unsupported\n" and result.stderr == ""
    print f"{item.name}: source verified; emit unsupported"
  }
}
print "emit runtime: 4 comparisons and 1 unsupported control"
