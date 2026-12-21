const premature = p"tests/evaluation/premature_read"
const entry = p"tests/evaluation/entry_exports"
const entry_expected = "2\n1\n1\n1\n4\n4\n7\n7\n"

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
  {name: "snapshot_order", expected: "4\n9\n", supported: true},
  {name: "hoisted_order", expected: "1\n2\n0\n4\n", supported: true},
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
    if name in ["snapshot_order", "hoisted_order"] {
      let corrupted = fp"{root}/{name}-corrupted.js"
      corrupted.write_atomic(bundle.stdout + "\nprint(999);\n")
      let negative = run.capture --text --timeout=10s $bun --no-install --preload $host $corrupted
      exit 1 unless negative.status.ok and negative.stderr == "" and negative.stdout != expected
    }
    print f"{name}: original and bundle match"
  } else {
    exit 1 unless bundle.status.exited_with(2) and bundle.stdout == "unsupported\n" and bundle.stderr == ""
    print f"{name}: original verified; bundling unsupported"
  }
}
let early = run.capture --text --timeout=10s $bun --no-install --preload $host fp"{premature}/main.ts"
exit 1 unless early.status.exited_with(1) and early.stdout == "" and "ReferenceError: Cannot access 'value' before initialization." in early.stderr
let rejected = run.capture --text --timeout=10s xsh src/xts.xsh -- bundle $premature
exit 1 unless rejected.status.exited_with(2) and rejected.stdout == "unsupported\n" and rejected.stderr == ""
print "premature_read: source throws before initialization; bundling unsupported"
let original_consumer = run.capture --text --timeout=10s $bun --no-install --preload $host fp"{entry}/consumer.ts"
exit 1 unless original_consumer.status.ok and original_consumer.stdout == entry_expected and original_consumer.stderr == ""
let linked = run.capture --text --timeout=10s xsh src/xts.xsh -- bundle $entry
exit 1 unless linked.status.ok and linked.stderr == ""
let module = fp"{root}/entry-bundle.js"
module.write_atomic(linked.stdout)
let consumer = fp"{root}/entry-consumer.ts"
let consumer_text = fp"{entry}/consumer.ts".read_text()?
consumer.write_atomic(consumer_text.replace("./main.ts", with: "./entry-bundle.js"))
let bundle_consumer = run.capture --text --timeout=10s $bun --no-install --preload $host $consumer
exit 1 unless bundle_consumer.status.ok and bundle_consumer.stdout == entry_expected and bundle_consumer.stderr == ""
let altered = linked.stdout.replace(" += 3", with: " += 1")
exit 1 when altered == linked.stdout
module.write_atomic(altered)
let corrupt = run.capture --text --timeout=10s $bun --no-install --preload $host $consumer
exit 1 unless corrupt.status.ok and corrupt.stderr == "" and corrupt.stdout == "2\n1\n1\n1\n2\n2\n3\n3\n" and corrupt.stdout != entry_expected
print "entry_exports: consumer observes live source and bundle exports; mutation control rejected"
for item in [
  {name: "star_collision", expected: "1\n1\n2\n3\nupdate,value\n1\n3\nabsent\n"},
  {name: "star_override", expected: "1\n1\n2\n3\nclash,update,value\n1\n3\n30\n"},
] {
  let project = fp"tests/evaluation/{item.name}"
  let source_consumer = run.capture --text --timeout=10s $bun --no-install --preload $host fp"{project}/consumer.ts"
  exit 1 unless source_consumer.status.ok and source_consumer.stdout == item.expected and source_consumer.stderr == ""
  let star_bundle = run.capture --text --timeout=10s xsh src/xts.xsh -- bundle $project
  exit 1 unless star_bundle.status.ok and star_bundle.stderr == ""
  let output = fp"{root}/{item.name}-bundle.js"
  let star_consumer = fp"{root}/{item.name}-consumer.ts"
  let text = fp"{project}/consumer.ts".read_text()?
  star_consumer.write_atomic(text.replace("./main.ts", with: f"./{item.name}-bundle.js"))
  output.write_atomic(star_bundle.stdout)
  let actual = run.capture --text --timeout=10s $bun --no-install --preload $host $star_consumer
  exit 1 unless actual.status.ok and actual.stdout == item.expected and actual.stderr == ""
  let mutated = star_bundle.stdout.replace(" += 2", with: " += 5")
  exit 1 when mutated == star_bundle.stdout
  output.write_atomic(mutated)
  let changed = run.capture --text --timeout=10s $bun --no-install --preload $host $star_consumer
  exit 1 unless changed.status.ok and changed.stderr == "" and changed.stdout != item.expected
  let wrong_exports = if item.name == "star_collision" {
    star_bundle.stdout + "\nexport { m1_0 as clash };\n"
  } else {
    star_bundle.stdout.replace(" as clash", with: " as bogus")
  }
  exit 1 when wrong_exports == star_bundle.stdout
  output.write_atomic(wrong_exports)
  let wrong = run.capture --text --timeout=10s $bun --no-install --preload $host $star_consumer
  exit 1 unless wrong.status.ok and wrong.stderr == "" and wrong.stdout != item.expected
  print f"{item.name}: namespace and live binding match; two corruption controls rejected"
}
print "evaluation: 15 supported comparisons, 2 unsupported controls"
