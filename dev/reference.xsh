type Artifact = {name: Str, code: Str, sourceMap: Str, sha256: Str}

const bun = p".work/tmp/bun-darwin-aarch64/bun"
const tsc = p".work/tmp/package/lib/tsc"
exit 1 unless hash.sha256(tsc)?.hex() == "e3da09cd5f0df936cc6d15af4ec891be4cddcfe1787d4657afd576847cf45d29"
exit 1 unless hash.sha256(bun)?.hex() == "1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00"
let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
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

let project = fp"{root}/check"
project.mkdir()
for name in ["tsconfig.json", "lib.ts", "ambient.d.ts"] {
  fp"{project}/{name}".write_atomic(fp"tests/project/{name}".read_text()?)
}
fp"{project}/globals.d.ts".write_atomic(p"tests/globals.d.ts".read_text()?)
let main = p"tests/project/main.ts".read_text()?
let cases: Map[Str] = {
  valid: main,
  TS2307: main.replace("./lib", with: "./missing"),
  TS2305: main.replace("identity", with: "absent"),
  TS2322: main.replace("42", with: "'wrong'"),
}
for {key: code, value: text} in cases {
  fp"{project}/main.ts".write_atomic(text)
  let config = fp"{project}/tsconfig.json"
  let oracle = run.capture --text --timeout=10s $bun check --no-script --project $config
  let microsoft = run.capture --text --timeout=10s $tsc --noEmit --pretty false --project $config
  let native = run.capture --text xsh src/xts.xsh -- check $project
  if code == "valid" {
    exit 1 unless microsoft.status.ok and oracle.status.ok and native.status.ok
  } else {
    exit 1 unless native.status.exited_with(1) and native.stdout.trim() == code
    exit 1 unless ! microsoft.status.ok and code in microsoft.stdout + microsoft.stderr
    exit 1 unless ! oracle.status.ok and code in oracle.stdout + oracle.stderr
  }
  print f"check {code} matched"
}

fp"{project}/main.ts".write_atomic(cases.get("TS2322")?)
for action in ["emit", "bundle"] {
  let checked = run.capture --text xsh src/xts.xsh -- $action --check $project
  exit 1 unless checked.status.exited_with(1) and checked.stdout.trim() == "TS2322"
}
let unchecked = run.text xsh src/xts.xsh -- emit $project
for line in unchecked.trim().split("\n") {
  let artifact = json.decode(line)?.require(Artifact)?
  let name = artifact.name
  exit 1 unless name in ["main", "lib"]
  fp"{root}/{name}.js".write_atomic(artifact.code)
}
let invalid_bundle = run.text xsh src/xts.xsh -- bundle $project
fp"{root}/bundle.js".write_atomic(invalid_bundle)
let input = fp"{project}/main.ts"
let oracle_bundle = fp"{root}/bun.js"
let built = run.capture --text --timeout=10s $bun build $input --target=bun --outfile $oracle_bundle
exit 1 unless built.status.ok
let host_file = path.absolute(fp"{root}/host.js")?
for name in ["main", "bundle", "bun"] {
  let file = fp"{root}/{name}.js"
  let output = run.text --timeout=10s $bun --no-install --preload $host_file $file
  exit 1 unless output.trim() == "wrong"
}
print "unchecked emit and bundle matched Bun on TS2322"

fp"{project}/main.ts".write_atomic(p"tests/relation.ts".read_text()?)
let config = fp"{project}/tsconfig.json"
let bun_relation = run.capture --text --timeout=10s $bun check --no-script --project $config
let ts_relation = run.capture --text --timeout=10s $tsc --noEmit --pretty false --project $config
exit 1 when bun_relation.status.ok or ts_relation.status.ok
for text in [bun_relation.stdout + bun_relation.stderr, ts_relation.stdout + ts_relation.stderr] {
  let errors = [line for line in text.split("\n") if "error TS" in line]
  let message = "error TS2322: Type 'string' is not assignable to type 'number'."
  exit 1 unless errors.len() == 2 and errors[0].ends_with(f"main.ts(9,7): {message}") and errors[1].ends_with(f"main.ts(10,7): {message}")
}
let native = run.capture --text xsh src/xts.xsh -- check $project
exit 1 unless native.status.exited_with(1) and native.stdout == "TS2322\nTS2322\n"
print "recursive source: Bun, Microsoft and XTS agree on two ordered TS2322 diagnostics"

let multi = fp"{root}/multiple"
multi.mkdir()
for name in ["main.ts", "left.ts", "right.ts", "ambient.d.ts", "tsconfig.json"] {
  fp"{multi}/{name}".write_atomic(fp"tests/multiple/{name}".read_text()?)
}
fp"{root}/globals.d.ts".write_atomic(p"tests/globals.d.ts".read_text()?)
let settings = fp"{multi}/tsconfig.json"
let ms_check = run.capture --text --timeout=10s $tsc --noEmit --pretty false --project $settings
let bun_check = run.capture --text --timeout=10s $bun check --no-script --project $settings
exit 1 unless ms_check.status.ok and bun_check.status.ok
let checked = run.text xsh src/xts.xsh -- bundle --check $multi
let linked_code = run.text xsh src/xts.xsh -- bundle $multi
exit 1 unless checked == linked_code
fp"{multi}/linked.js".write_atomic(linked_code)
let preload = path.absolute(fp"{multi}/host.js")?
preload.write_atomic("globalThis.print = console.log; globalThis.input = {item: 42}; input.next = input;")
for name in ["main.ts", "linked.js"] {
  let file = fp"{multi}/{name}"
  let output = run.text --timeout=10s $bun --no-install --preload $preload $file
  exit 1 unless output.trim() == "42"
}
print "multiple modules: recursive declarations checked and both programs printed 42"

let cyclic = fp"{root}/cyclic"
cyclic.mkdir()
let graph_output = run.text xsh src/xts.xsh -- bundle tests/graph
fp"{cyclic}/bundle.js".write_atomic(graph_output)
let graph_modules = run.text xsh src/xts.xsh -- emit tests/graph
for line in graph_modules.trim().split("\n") {
  let artifact = json.decode(line)?.require(Artifact)?
  exit 1 unless artifact.name in ["main", "left", "right"]
  fp"{cyclic}/{artifact.name}.js".write_atomic(artifact.code)
}
for file in [p"tests/graph/main.ts", fp"{cyclic}/main.js", fp"{cyclic}/bundle.js"] {
  let output = run.text --timeout=10s $bun --no-install --preload $host_file $file
  exit 1 unless output.trim() == "42\n1"
}
print "cyclic re-export: source, emitted ESM and bundle agree"
