type Recorded = {name: Str, sha256: Str}
type Subject = {label: Str, directory: Path}
type Mutation = {subject: Str, file: Str, from: Str, to: Str}

guard args.len() == 3 else {
  print "usage: xsh dev/external/tinyspy-upstream.xsh -- BUN NODE DEPS"
  exit 2
}
let bun = fp"{args[0]}"
let node = fp"{args[1]}"
let deps = fp"{args[2]}"
guard hash.sha256(bun)?.hex() in [
  "1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00",
  "f3566d9efae4ec00f41bf7d827fb062b160d25ae25200d47ecd5ec0beaabb916",
] else {
  print "unexpected Bun digest"
  exit 1
}
let upstream = [
  Recorded(name: "LICENCE", sha256: "cebc084d54e6dd99e53292ddb4bc1cdb63d9bfcd9ce438fe3aa6eb106d79e2ea"),
  Recorded(name: "AUTHORS", sha256: "c8f7169899a446b3038c3281a526766908aa7d50e349fafdd7cb17e370a96298"),
  Recorded(name: "package.json", sha256: "9fa9a3605ed7249e986da3f23bad832a629928bad719cf2146ea8c8ab9ca5180"),
  Recorded(name: "tsconfig.json", sha256: "089106f8dc386c11bce1d87cae9cfcd850818348368e3f05b48408fb22960bd4"),
  Recorded(name: "src/constants.ts", sha256: "d24320e4ac82f34c133112e31da7545a87e0d87d6a60feb33dd7702bdc8464d6"),
  Recorded(name: "src/index.ts", sha256: "e9d763bea244d0470195fe0990fdd3a4af92906c5dd0123794affb6c77e8004c"),
  Recorded(name: "src/internal.ts", sha256: "c92dfcd694609392be820b0a0ad065bcf51c60450adc02434551ce690085801e"),
  Recorded(name: "src/restoreAll.ts", sha256: "66545000ae7907657f282e75c00e9bc197189c138a91ed97a9fbd1a6a8f72715"),
  Recorded(name: "src/spy.ts", sha256: "5270ba24c1ed7426743d6e309926c26014cf73e30bf2b954b4b62be77dae9eb7"),
  Recorded(name: "src/spyOn.ts", sha256: "69854800be0de8d4c3049ba473644414f430b85bf3c0f238aaa792827bb42e9f"),
  Recorded(name: "src/utils.ts", sha256: "5bb79ea92c648ff8800257368a0ad51028517c5123635412acd119159e4b07f9"),
  Recorded(name: "test/class.test.ts", sha256: "ff7e7805022121199681f8d7f46e6554049dcc67bbabe96ccd3d7df093a38a83"),
  Recorded(name: "test/index.test.ts", sha256: "1f9fdce31e9a412eccf0f1989f63286b168222528446c1615805416e4820fb04"),
  Recorded(name: "test/mod/mod.test.ts", sha256: "bfddec59ac5db50114fe1746b89ca780d7c1d6b6bb8ab3b76cb7244caf977b63"),
  Recorded(name: "test/mod/mod.ts", sha256: "602616bf02947af886edff48a8c48b52b7fb032f57d20dd10664a30bdb71c6bd"),
  Recorded(name: "test/mod/other.ts", sha256: "35e5d06256c317eb11c86f52d8b97812910e579b0bbf95988201d7a17f176345"),
]
let tsc_emit = [
  Recorded(name: "src/constants.js", sha256: "da4278edfc89d025664c4a5313e368c5b4b31de1fec8ec2f144df4b45043499b"),
  Recorded(name: "src/index.js", sha256: "2253aa7c6eb8d093d0b0496ca8a24ad322f229963e93a6d28e3c14066441a181"),
  Recorded(name: "src/internal.js", sha256: "61209b3ec62b8fb568157d9e68ce3c216e7bc871bb381aca1993eeff1afc3ddc"),
  Recorded(name: "src/restoreAll.js", sha256: "d8857a08f92bea85251b7af681e90a4233492965280b7dd11478882dd7829e71"),
  Recorded(name: "src/spy.js", sha256: "7133fef5f8d19d58415cbda0158d67e7f5213f9181d885952e6c61b5e73a20ee"),
  Recorded(name: "src/spyOn.js", sha256: "84d7006e070459b8f93860b5077283537e5abb31249b3cfa1cacca1f0d5e3b58"),
  Recorded(name: "src/utils.js", sha256: "cd7b87b3f3b7314aed38be58a6d78a88969db52b6edffc39db35827823d93763"),
  Recorded(name: "test/class.test.js", sha256: "3852f66c425f474aa02fcc0e171fdd47fdc32e5a9df17693ebf516fbdb774ce4"),
  Recorded(name: "test/index.test.js", sha256: "ee76e50a077356f68436e8f5ab3dfa2ea7ab293883aea2af3d7c9d73a931e68a"),
  Recorded(name: "test/mod/mod.js", sha256: "238d314b10c8b76f38eff620f0239769898fca0cb56616a778dd1ed8a853c863"),
  Recorded(name: "test/mod/mod.test.js", sha256: "f96dfa6b00641d003401173fe3819820e2e5f2a762a7f79bea59531f16876b81"),
  Recorded(name: "test/mod/other.js", sha256: "90a29b0fab3de4b3596cec532d393434e75a66af4764b04c84ea08b34c42e9ea"),
]
const behaviour_output = "pkg\nb\nindex 5 0\n1\n[[\"aliased\",7],[\"bump\",\"function\"],[\"count\",1]]\n"
const sources = ["src/index.ts", "src/constants.ts", "src/internal.ts", "src/restoreAll.ts", "src/spy.ts", "src/spyOn.ts", "src/utils.ts", "test/class.test.ts", "test/index.test.ts", "test/mod/mod.test.ts", "test/mod/mod.ts", "test/mod/other.ts"]
for file in upstream {
  guard hash.sha256(fp"tests/external/tinyspy/{file.name}")?.hex() == file.sha256 else {
    print f"{file.name}: differs from the recorded Tinyspy 3.0.2 file"
    exit 1
  }
}
for file in tsc_emit {
  guard hash.sha256(fp"dev/external/tinyspy-upstream/tsc-emit/{file.name}")?.hex() == file.sha256 else {
    print f"{file.name}: differs from the recorded tsc 7.1.2 emit"
    exit 1
  }
}
guard fp"{deps}/node_modules/vitest/vitest.mjs".exists() else {
  print "DEPS has no node_modules: install dev/external/tinyspy-upstream/package.json with its bun.lock"
  exit 2
}

let configuration = run.capture --text xsh src/xts.xsh -- config tests/external/tinyspy/tsconfig.json
let reported = configuration.stdout.replace("tests/external/tinyspy/", with: "")
guard !configuration.status.ok and reported == fp"dev/external/tinyspy-upstream/tsconfig.expected".read_text()? else {
  print "config: the unmodified tsconfig.json does not report TS5108 and TS5102 as Microsoft 7.1.2 does"
  print $configuration.stdout
  exit 1
}
print "config: TS5108 on moduleResolution node and TS5102 on baseUrl with its paths suggestion, as Microsoft 7.1.2 reports"

let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
let package = fp"{root}/package"
let transpiled = run.capture --text xsh src/xts.xsh -- transpile tests/external/tinyspy $package @sources
guard transpiled.status.ok else {
  print "transpile failed"
  print $transpiled.stdout
  workspace.close()
  exit 1
}
let vitest = fp"node_modules/vitest/vitest.mjs"

pure tokens(text: Str) -> Str {
  let without_blocks = rx"/\*[\s\S]*?\*/".replace(text, with: "")
  let without_lines = rx"//[^\n]*".replace(without_blocks, with: "")
  let without_space = rx"\s+".replace(without_lines, with: "")
  let double = without_space.replace(".js\"", with: "\"")
  double.replace(".js'", with: "'")
}

for file in tsc_emit {
  let ours = fp"{package}/{file.name}"
  guard tokens(ours.read_text()?) == tokens(fp"dev/external/tinyspy-upstream/tsc-emit/{file.name}".read_text()?) else {
    print f"{file.name}: differs from the recorded tsc 7.1.2 emit in its tokens"
    workspace.close()
    exit 1
  }
}
print f"transpile: {sources.len()} files emitted with the tokens of tsc 7.1.2's emit (layout, comments and the .js suffix XTS adds to a relative specifier are not compared)"

workspace.write(p"package/package.json", "{\"type\": \"module\"}\n")
let linked = run.capture --text ln -s fp"{deps}/node_modules" fp"{package}/node_modules"
guard linked.status.ok else {
  print $linked.stderr
  workspace.close()
  exit 1
}

fp"{root}/bundled/src".mkdir()
workspace.write(p"bundled/package.json", "{\"type\": \"module\"}\n")
let bundle_target = fp"{root}/dist/tinyspy.mjs"
let bundle = run.capture --text xsh src/xts.xsh -- bundle-library tests/external/tinyspy src/index.ts $bundle_target
guard bundle.status.ok and bundle_target.exists() else {
  print "bundle: bundle-library does not link src/index.ts and its six local modules"
  print $bundle.stdout
  workspace.close()
  exit 1
}
let bundled = fp"{root}/bundled"
workspace.write(p"bundled/src/index.js", bundle_target.read_text()?)
let copied = run.capture --text cp -R fp"{package}/test" fp"{bundled}/test"
let bundle_linked = run.capture --text ln -s fp"{deps}/node_modules" fp"{bundled}/node_modules"
guard copied.status.ok and bundle_linked.status.ok else {
  print $copied.stderr
  print $bundle_linked.stderr
  workspace.close()
  exit 1
}
workspace.write(p"surface.mjs", "import { pathToFileURL } from 'node:url';\nconst [first, second] = process.argv.slice(2);\nconst names = async (path) => Object.keys(await import(pathToFileURL(path).href)).sort().join(',');\nconst a = await names(first);\nconst b = await names(second);\nconsole.log(a !== '' && a === b ? 'same ' + a : 'different ' + a + ' | ' + b);\n")
let surface = run.capture --text --timeout=60s $node fp"{root}/surface.mjs" fp"{package}/src/index.js" fp"{bundled}/src/index.js"
guard surface.status.ok and surface.stdout.starts_with("same ") else {
  print "bundle: the bundle does not export what the emitted src/index.js exports"
  print $surface.stdout
  print $surface.stderr
  workspace.close()
  exit 1
}
print "bundle: src/index.ts and its six local modules link into one module that exports the names the emitted modules export"

let subjects = [Subject(label: "emit", directory: package), Subject(label: "bundle", directory: bundled)]
for subject in subjects {
  let node_run = run.capture --text --timeout=120s sh -c "cd \"$1\" && shift && exec \"$@\"" sh $subject.directory $node $vitest run --no-isolate
  let bun_run = run.capture --text --timeout=120s sh -c "cd \"$1\" && shift && exec \"$@\"" sh $subject.directory $bun test ./test
  guard node_run.status.ok and "Test Files  3 passed (3)" in node_run.stdout and "Tests  40 passed | 1 todo (41)" in node_run.stdout else {
    print f"Node: the upstream tests do not pass against the XTS {subject.label}"
    print $node_run.stdout
    print $node_run.stderr
    workspace.close()
    exit 1
  }
  guard bun_run.status.ok and " 40 pass" in bun_run.stderr + bun_run.stdout and " 0 fail" in bun_run.stderr + bun_run.stdout else {
    print f"Bun: the upstream tests do not pass against the XTS {subject.label}"
    print $bun_run.stdout
    print $bun_run.stderr
    workspace.close()
    exit 1
  }
  print f"tests: 40 upstream tests (class.test, index.test, mod.test; 1 todo) pass against the XTS {subject.label} under Node with vitest 1.6.1 and under Bun, which runs the vitest imports as bun:test"
}

for directory in ["linked/src", "linked/node_modules/pkg", "linked-bundle"] { fp"{root}/{directory}".mkdir() }
workspace.write(p"linked/node_modules/pkg/package.json", "{\"type\": \"module\", \"main\": \"index.js\"}\n")
workspace.write(p"linked/node_modules/pkg/index.js", "console.log('pkg');\nexport const w = 5;\n")
workspace.write(p"linked/src/a.ts", "import { w } from 'pkg';\nexport function read() { return w; }\n")
workspace.write(p"linked/src/b.ts", "export let count = 0;\nexport function bump() { count++; }\nconsole.log('b');\n")
workspace.write(p"linked/src/index.ts", "import { read } from './a';\nimport { count, bump } from './b';\nconst inner = 7;\nconsole.log('index', read(), count);\nbump();\nconsole.log(count);\nexport { inner as aliased, count, bump };\n")
workspace.write(p"linked/package.json", "{\"type\": \"module\"}\n")
workspace.write(p"values.mjs", "import { pathToFileURL } from 'node:url';\nconst loaded = await import(pathToFileURL(process.argv[2]).href);\nconsole.log(JSON.stringify(Object.entries(loaded).map(([name, value]) => [name, typeof value === 'function' ? 'function' : value]).sort()));\n")
let separate = run.capture --text xsh src/xts.xsh -- transpile fp"{root}/linked" fp"{root}/linked-out" src/index.ts src/a.ts src/b.ts
let joined = run.capture --text xsh src/xts.xsh -- bundle-library fp"{root}/linked" src/index.ts fp"{root}/linked-bundle/index.mjs"
workspace.write(p"linked-out/package.json", "{\"type\": \"module\"}\n")
let separate_linked = run.capture --text ln -s fp"{root}/linked/node_modules" fp"{root}/linked-out/node_modules"
let joined_linked = run.capture --text ln -s fp"{root}/linked/node_modules" fp"{root}/linked-bundle/node_modules"
guard separate.status.ok and joined.status.ok and separate_linked.status.ok and joined_linked.status.ok else {
  print "behaviour: the pkg, a, b and index fixture does not emit and bundle"
  print $separate.stdout
  print $joined.stdout
  workspace.close()
  exit 1
}
for path in [fp"{root}/linked-out/src/index.js", fp"{root}/linked-bundle/index.mjs"] {
  let behaviour = run.capture --text --timeout=60s $node fp"{root}/values.mjs" $path
  guard behaviour.status.ok and behaviour.stdout == behaviour_output else {
    print f"behaviour: {path} does not print what the separate modules print"
    print $behaviour.stdout
    print $behaviour.stderr
    workspace.close()
    exit 1
  }
}
print "behaviour: a bundle of three modules with a package import, a live binding, an aliased export and module side effects prints and exports what the separately emitted modules do under Node"

let mutations = [
  Mutation(subject: "emit", file: "src/internal.js", from: "state.callCount++;", to: "state.callCount += 2;"),
  Mutation(subject: "emit", file: "src/internal.js", from: "state.calls.push(args);", to: "state.calls.push([]);"),
  Mutation(subject: "emit", file: "src/spyOn.js", from: "define(obj, accessName, desc);", to: "define(obj, accessName, { ...desc, value: undefined });"),
  Mutation(subject: "emit", file: "src/utils.js", from: "return typeof value === type;", to: "return typeof value !== type;"),
  Mutation(subject: "bundle", file: "src/index.js", from: "state.callCount++;", to: "state.callCount += 2;"),
  Mutation(subject: "bundle", file: "src/index.js", from: "state.calls.push(args);", to: "state.calls.push([]);"),
  Mutation(subject: "bundle", file: "src/index.js", from: "return typeof value === type;", to: "return typeof value !== type;"),
  Mutation(subject: "bundle", file: "src/index.js", from: ", restoreAll };", to: " };"),
]
for mutation in mutations {
  let directory = if mutation.subject == "bundle" { bundled } else { package }
  let target = fp"{directory}/{mutation.file}"
  let intact = target.read_text()?
  let corrupted = intact.replace(mutation.from, with: mutation.to)
  guard corrupted != intact else {
    print f"negative control: the {mutation.subject} {mutation.file} does not contain {mutation.from}"
    workspace.close()
    exit 1
  }
  target.write(corrupted)
  let node_control = run.capture --text --timeout=120s sh -c "cd \"$1\" && shift && exec \"$@\"" sh $directory $node $vitest run --no-isolate
  let bun_control = run.capture --text --timeout=120s sh -c "cd \"$1\" && shift && exec \"$@\"" sh $directory $bun test ./test
  target.write(intact)
  guard !node_control.status.ok and "failed" in node_control.stdout and !bun_control.status.ok and " 0 fail" not in bun_control.stderr + bun_control.stdout else {
    print f"negative control: the {mutation.subject} {mutation.file} with {mutation.from} replaced by {mutation.to} still passed the upstream tests"
    workspace.close()
    exit 1
  }
}
print "tests: four corrupted emits and four corrupted bundles each fail the upstream tests under Node and Bun"
workspace.close()
