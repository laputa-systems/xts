guard args.len() == 1 else {
  print "usage: xsh dev/oracles/evaluation.xsh -- BUN"
  exit 2
}
let bun = fp"{args[0]}"
exit 1 unless hash.sha256(bun)?.hex() == "1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00"
let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
let host = fp"{root}/host.js"
host.write_atomic("globalThis.print = console.log;")
for item in [
  {name: "cycle", expected: "13\n7\n13\n", supported: true},
  {name: "diamond", expected: "23\n23\n", supported: true},
  {name: "effects", expected: "31\n32\n", supported: true},
  {name: "mutable", expected: "1\n2\n", supported: true},
  {name: "mutable_alias", expected: "1\n10\n1\n20\n20\n2\n", supported: true},
  {name: "mutable_cycle", expected: "2\n1\n7\n", supported: true},
  {name: "shadowed_setter", expected: "1\n1\n", supported: true},
  {name: "setter_collision", expected: "1\n8\n", supported: true},
  {name: "named_argument", expected: "1\n7\n", supported: false},
  {name: "compound", expected: "3\n7\n", supported: true},
  {name: "side_effects", expected: "1\n3\n3\n", supported: true},
] {
  let {name, expected, supported} = item
  let project = fp"tests/evaluation/{name}"
  let original = run.capture --text --timeout=10s $bun --no-install --preload $host fp"{project}/main.ts"
  exit 1 unless original.status.ok and original.stdout == expected and original.stderr == ""
  let bundle = run.capture --text --timeout=10s xsh src/xts.xsh -- bundle $project
  if supported {
    exit 1 unless bundle.status.ok and bundle.stderr == ""
    let file = fp"{root}/{name}.js"
    file.write_atomic(bundle.stdout)
    let actual = run.capture --text --timeout=10s $bun --no-install --preload $host $file
    exit 1 unless actual.status.ok and actual.stdout == expected and actual.stderr == ""
    print f"{name}: original and bundle match"
  } else {
    exit 1 unless bundle.status.exited_with(2) and bundle.stdout == "unsupported\n" and bundle.stderr == ""
    print f"{name}: original verified; bundling unsupported"
  }
}
print "evaluation: 10 supported comparisons, 1 unsupported control"
