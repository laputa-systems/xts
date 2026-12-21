type Recorded = {name: Str, sha256: Str}

guard args.len() == 3 else {
  print "usage: xsh dev/external/mitt-upstream.xsh -- BUN NODE DEPS"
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
  Recorded(name: "LICENSE", sha256: "1cab22f196264195a4caec8ca5630170fdde76ee8f43346e47021d087332d3b0"),
  Recorded(name: "package.json", sha256: "99966ad2891dfe56614f039f5d03ada4bda6dba810952272ae57359abb527b91"),
  Recorded(name: "tsconfig.json", sha256: "2569f69082a5b5e094466fdb4b5db9c8294b00e9c6d659b8a5571c77c695c9ec"),
  Recorded(name: "src/index.ts", sha256: "1536a2dd71d64785d811076beee6d970583ca555dd34ce839face641a200054b"),
  Recorded(name: "test/index_test.ts", sha256: "cc25b9f1d50cf07d0ae99141e592bfe0d1ca7e8a48332bf1870b31ba8e62c43b"),
  Recorded(name: "test/test-types-compilation.ts", sha256: "ea625d6ba9a8bd1b44ab24715bd84745db2a38efec69d3441c1774bd89c67bc8"),
]
let tsc_emit = [
  Recorded(name: "index.js", sha256: "001281e7e3462f22be374e417f6664bf928ce19b39af18344059371aca6fba26"),
  Recorded(name: "index_test.js", sha256: "8552ee94dea2da7b9d5013390bee87344a04a40edeb4895e4d2f8996716d766d"),
  Recorded(name: "test-types-compilation.js", sha256: "64e21725f1e94c8e9ed7d04e4511761bfba558494457af257236477f2f9afbf8"),
]
for file in upstream {
  guard hash.sha256(fp"tests/external/mitt/{file.name}")?.hex() == file.sha256 else {
    print f"{file.name}: differs from the recorded mitt 3.0.1 file"
    exit 1
  }
}
for file in tsc_emit {
  guard hash.sha256(fp"dev/external/mitt-upstream/tsc-emit/{file.name}")?.hex() == file.sha256 else {
    print f"{file.name}: differs from the recorded tsc 7.1.2 emit"
    exit 1
  }
}
guard fp"{deps}/node_modules/mocha/bin/mocha.js".exists() else {
  print "DEPS has no node_modules: install dev/external/mitt-upstream/package.json with its bun.lock"
  exit 2
}

let configuration = run.capture --text xsh src/xts.xsh -- config tests/external/mitt/tsconfig.json
let reported = configuration.stdout.replace("tests/external/mitt/", with: "")
guard !configuration.status.ok and reported == fp"dev/external/mitt-upstream/tsconfig.expected".read_text()? else {
  print "config: the unmodified tsconfig.json does not report TS5108 as Microsoft 7.1.2 does"
  print $configuration.stdout
  exit 1
}
print "config: TS5108 on moduleResolution node, as Microsoft 7.1.2 reports"

let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
let package = fp"{root}/package"
let transpiled = fp"{root}/transpiled"
let bundle = run.capture --text xsh src/xts.xsh -- bundle-library tests/external/mitt src/index.ts fp"{package}/dist/mitt.mjs"
let built = run.capture --text xsh src/xts.xsh -- transpile tests/external/mitt $package test/index_test.ts
let rest = run.capture --text xsh src/xts.xsh -- transpile tests/external/mitt $transpiled src/index.ts test/index_test.ts test/test-types-compilation.ts
guard bundle.status.ok and built.status.ok and rest.status.ok else {
  print "transpile or bundle failed"
  print $bundle.stdout
  print $built.stdout
  print $rest.stdout
  exit 1
}
let emitted_pairs = [
  [fp"{package}/dist/mitt.mjs", p"dev/external/mitt-upstream/tsc-emit/index.js"],
  [fp"{package}/test/index_test.js", p"dev/external/mitt-upstream/tsc-emit/index_test.js"],
  [fp"{transpiled}/src/index.js", p"dev/external/mitt-upstream/tsc-emit/index.js"],
  [fp"{transpiled}/test/index_test.js", p"dev/external/mitt-upstream/tsc-emit/index_test.js"],
  [fp"{transpiled}/test/test-types-compilation.js", p"dev/external/mitt-upstream/tsc-emit/test-types-compilation.js"],
]
for pair in emitted_pairs {
  guard tokens(pair[0].read_text()?) == tokens(pair[1].read_text()?) else {
    print f"{pair[0]} differs from the recorded tsc 7.1.2 emit {pair[1]} in its tokens"
    exit 1
  }
}
print "transpile: src/index.ts, test/index_test.ts and test/test-types-compilation.ts emitted with the tokens of tsc 7.1.2's emit (layout and comments are not compared)"

workspace.write(p"package/package.json", fp"tests/external/mitt/package.json".read_text()?)
workspace.write(p"package/test/package.json", "{\"type\": \"module\"}\n")
let linked = run.capture --text ln -s fp"{deps}/node_modules" fp"{package}/node_modules"
guard linked.status.ok else {
  print $linked.stderr
  exit 1
}

let hook = fp"{e"PWD"?}/dev/external/mitt-upstream/hook.mjs"
let mocha = fp"node_modules/mocha/bin/mocha.js"
let node_run = run.capture --text --timeout=60s sh -c "cd \"$1\" && shift && exec \"$@\"" sh $package $node --import=$hook $mocha --no-config --no-package test/index_test.js
let bun_run = run.capture --text --timeout=60s sh -c "cd \"$1\" && shift && exec \"$@\"" sh $package $bun test ./test/index_test.js

pure tokens(text: Str) -> Str {
  let without_blocks = rx"/\*[\s\S]*?\*/".replace(text, with: "")
  let without_lines = rx"//[^\n]*".replace(without_blocks, with: "")
  rx"\s+".replace(without_lines, with: "")
}

pure passed(runtime: Str, report: Str) -> Bool {
  if runtime == "node" { "19 passing" in report and "failing" not in report } else { " 19 pass" in report and " 0 fail" in report }
}

guard node_run.status.ok and passed("node", node_run.stdout) else {
  print "Node: the upstream tests do not pass against the XTS emit"
  print $node_run.stdout
  print $node_run.stderr
  exit 1
}
guard bun_run.status.ok and passed("bun", bun_run.stderr + bun_run.stdout) else {
  print "Bun: the upstream tests do not pass against the XTS emit"
  print $bun_run.stdout
  print $bun_run.stderr
  exit 1
}
print "tests: 19 upstream mocha tests pass against the XTS emit under Node and Bun"

type Mutation = {from: Str, to: Str}

let library = fp"{package}/dist/mitt.mjs"
let intact = library.read_text()?
let mutations = [
  Mutation(from: "handlers.push(handler)", to: "handlers.unshift(handler)"),
  Mutation(from: "handlers = all.get('*')", to: "handlers = all.get('')"),
  Mutation(from: "all.set(type, [handler])", to: "all.set(type, [])"),
]
for mutation in mutations {
  let corrupted = intact.replace(mutation.from, with: mutation.to)
  exit 1 when corrupted == intact
  library.write(corrupted)
  let node_control = run.capture --text --timeout=60s sh -c "cd \"$1\" && shift && exec \"$@\"" sh $package $node --import=$hook $mocha --no-config --no-package test/index_test.js
  let bun_control = run.capture --text --timeout=60s sh -c "cd \"$1\" && shift && exec \"$@\"" sh $package $bun test ./test/index_test.js
  guard !node_control.status.ok and "failing" in node_control.stdout and !bun_control.status.ok and " 0 fail" not in bun_control.stderr + bun_control.stdout else {
    print f"negative control: the bundle with {mutation.from} replaced by {mutation.to} still passed the upstream tests"
    exit 1
  }
}
library.write(intact)
print "tests: three corrupted bundles each fail the upstream tests under Node and Bun"
workspace.close()
