type Edit = {name: Str, from: Str, to: Str}
type Kind = {name: Str, entry: Str, run: Str, marker: Str}
type Project = {name: Str, files: Map[Str], swapped: Str}

const stub = "import wasmModule from \"./build/wasm/stuff_worker_bg.wasm\";\nvoid wasmModule;\n"
const digests = [
  "1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00",
  "f3566d9efae4ec00f41bf7d827fb062b160d25ae25200d47ecd5ec0beaabb916",
]
const catalog_edits = [
  Edit(name: "prefix search", from: "prefix: true", to: "prefix: false"),
  Edit(name: "combination operator", from: "combineWith: \"AND\"", to: "combineWith: \"OR\""),
  Edit(name: "name boost", from: "boost: { name: 4 }", to: "boost: { registry: 4 }"),
  Edit(name: "unicode normal form", from: "normalize(\"NFKD\")", to: "normalize(\"NFC\")"),
  Edit(name: "first page", from: "const FIRST_PAGE = 20;", to: "const FIRST_PAGE = 10;"),
  Edit(name: "fuzzy distance", from: "maxFuzzy: 6", to: "maxFuzzy: 0"),
  Edit(name: "helper of the first module", from: "const last = (array) => { return array[array.length - 1]; };", to: "const last = (array) => { return array[array.length - 2]; };"),
  Edit(name: "helper of the module that shares the name", from: "const last = (array) => { const value = array[array.length - 1];", to: "const last = (array) => { const value = array[array.length - 2];"),
]
const entry_edits = [
  Edit(name: "not modified status", from: "if (plan.status === 304 || plan.status === 416) {", to: "if (plan.status === 305 || plan.status === 416) {"),
  Edit(name: "unified index cache lifetime", from: "\"cache-control\": \"public, max-age=60\", });", to: "\"cache-control\": \"public, max-age=61\", });"),
]
const failover_edits = [
  Edit(name: "retry delay", from: "const REPLICA_MISS_RETRY_AFTER_SECONDS = 5", to: "const REPLICA_MISS_RETRY_AFTER_SECONDS = 6"),
]
const projects = [
  Project(name: "default imports", files: {"src/index.ts": "import cfg from './cfg';\nimport Klass from './klass';\nimport fn from './fn';\nimport again from './again';\nimport { alias as renamed } from './named';\nconsole.log(cfg.a, new Klass().v, fn(2), again.a, renamed);", "src/cfg.ts": "console.log('cfg');\nexport default { a: 1 };", "src/klass.ts": "console.log('klass');\nexport default class K { v = 3; }", "src/fn.ts": "console.log('fn');\nexport default function f(x: number) { return x * 2; }", "src/again.ts": "import base from './cfg';\nexport default base;", "src/named.ts": "console.log('named');\nconst inner = 5;\nexport { inner as alias };"}, swapped: "console.log(renamed, again.a, fn(2), new Klass().v, cfg.a);"),
  Project(name: "names shared by two modules", files: {"src/index.ts": "import { a } from './a';\nimport { b } from './b';\nconsole.log(a, b);", "src/a.ts": "const helper = (x: number) => x + 1;\nconsole.log('a', helper(1));\nexport const a = helper(10);", "src/b.ts": "const helper = (x: number) => x * 3;\nconsole.log('b', helper(2));\nexport const b = helper(20);"}, swapped: "console.log(b, a);"),
]
const pairs = [
  Edit(name: "a box shown and a box hidden", from: "document.querySelector('[data-package-search-box]').hidden = false;", to: "document.querySelector('[data-package-search-box]').hidden = true;"),
  Edit(name: "two lookups in either order", from: "document.querySelector('[data-more]');document.querySelector('[data-browse]');", to: "document.querySelector('[data-browse]');document.querySelector('[data-more]');"),
  Edit(name: "a page size of two and a page size of three", from: "const input = document.querySelector('[data-package-search]');input.addEventListener('input', () => { document.querySelector('[data-more]').textContent = 'a'; });", to: "const input = document.querySelector('[data-package-search]');input.addEventListener('input', () => { document.querySelector('[data-more]').textContent = 'b'; });"),
]
const worker_pairs = [
  Edit(name: "a status of 200 and a status of 201", from: "200", to: "201"),
  Edit(name: "a header of one value and of another", from: "x-test\": \"1", to: "x-test\": \"2"),
  Edit(name: "two bucket reads in either order", from: "await env.MYCRATES.get('a'); await env.MYNPM.get('b');", to: "await env.MYNPM.get('b'); await env.MYCRATES.get('a');"),
]

guard args.len() == 3 else {
  print "usage: xsh dev/external/stuff-web.xsh -- BUN NODE STUFF"
  exit 2
}
let bun = fp"{args[0]}"
let node = fp"{args[1]}"
let stuff = fp"{args[2]}"
let web = fp"{stuff}/crates/stuff-catalog/web"
let worker = fp"{stuff}/crates/stuff-worker"
guard hash.sha256(bun)?.hex() in digests else {
  print "unexpected Bun digest"
  exit 1
}
guard fp"{web}/entry.ts".exists() and fp"{worker}/entry.ts".exists() else {
  print "STUFF is not a stuff checkout"
  exit 2
}
guard fp"{worker}/build/wasm/stuff_worker.js".exists() and fp"{worker}/build/wasm/stuff_worker_bg.wasm".exists() else {
  print "the Worker's generated wasm module is missing: build crates/stuff-worker/build/wasm first"
  exit 2
}

let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
fp"{root}/xts".mkdir()
fp"{root}/bun".mkdir()

proc bundle_with_xts(flag: Str, source: Path, entry: Str, out: Path) -> Bool {
  let made = if flag == "" { run.capture --text xsh src/xts.xsh -- bundle-library $source $entry $out } else { run.capture --text xsh src/xts.xsh -- bundle-library $flag $source $entry $out }
  if !made.status.ok or !(out.exists() ?? false) {
    print f"{entry}: bundle-library does not link the entry"
    print $made.stdout
  }
  made.status.ok and (out.exists() ?? false)
}

proc bundle_with_bun(tool: Path, source: Path, entry: Str, format: Str, out: Path) -> Bool {
  let built = run.capture --text --timeout=60s $tool build fp"{source}/{entry}" --format=$format --target=browser --external "./build/wasm/*" --outfile=$out
  if !built.status.ok or !(out.exists() ?? false) {
    print f"{entry}: bun build --format={format} failed"
    print $built.stderr
  }
  built.status.ok and (out.exists() ?? false)
}

let catalog_xts = fp"{root}/xts/catalog.js"
let catalog_bun = fp"{root}/bun/catalog.js"
guard bundle_with_xts("--iife", web, "entry.ts", catalog_xts) and bundle_with_bun(bun, web, "entry.ts", "iife", catalog_bun) else {
  workspace.close()
  exit 1
}
let ours = run.capture --text --timeout=120s $node dev/external/stuff-web/catalog.mjs $catalog_xts
let theirs = run.capture --text --timeout=120s $node dev/external/stuff-web/catalog.mjs $catalog_bun
guard ours.status.ok and ours.stdout == theirs.stdout else {
  print "the catalog: the XTS iife bundle and the Bun iife bundle do not leave the same page states"
  print $ours.stderr
  workspace.close()
  exit 1
}
let counted = rx"\nlines ([0-9]+)\n".captures(ours.stdout)
guard counted.len() == 2 and (counted[1].parse_int() ?? 0) >= 240 and "Show 15 more" in ours.stdout and "hash #find" in ours.stdout and "preventDefault" in ours.stdout and "shown 0" in ours.stdout else {
  print "the catalog: the page states are too few or miss a case the gate relies on"
  workspace.close()
  exit 1
}
print "the catalog: the XTS iife bundle and the Bun iife bundle leave the same page states"

let catalog_text = catalog_xts.read_text()?
for item in catalog_edits {
  let corrupted = catalog_text.replace(item.from, with: item.to)
  guard corrupted != catalog_text else {
    print f"negative control: the catalog bundle does not contain the {item.name}: {item.from}"
    workspace.close()
    exit 1
  }
  let mutated = fp"{root}/mutated.js"
  mutated.write(corrupted)
  let after = run.capture --text --timeout=120s $node dev/external/stuff-web/catalog.mjs $mutated
  guard after.stdout != ours.stdout else {
    print f"negative control: changing the {item.name} leaves the page states unchanged"
    workspace.close()
    exit 1
  }
}
print f"controls: {catalog_edits.len()} corrupted catalog bundles each change the page states"

for pair in pairs {
  let left = fp"{root}/left.js"
  let right = fp"{root}/right.js"
  left.write(pair.from)
  right.write(pair.to)
  let first = run.capture --text --timeout=120s $node dev/external/stuff-web/catalog.mjs $left
  let second = run.capture --text --timeout=120s $node dev/external/stuff-web/catalog.mjs $right
  guard first.status.ok and first.stdout != second.stdout else {
    print f"semantic control: the page states do not tell apart {pair.name}"
    workspace.close()
    exit 1
  }
}
print f"controls: the page states tell apart {pairs.len()} pairs of programs that differ in meaning"

for kind in [Kind(name: "entry", entry: "entry.ts", run: "entry", marker: "exports PublicationCoordinator"), Kind(name: "failover", entry: "cloudflare.ts", run: "failover", marker: "x-stuff-served-by")] {
  let xts_bundle = fp"{root}/xts/{kind.name}.mjs"
  let bun_bundle = fp"{root}/bun/{kind.name}.mjs"
  guard bundle_with_xts("", worker, kind.entry, xts_bundle) and bundle_with_bun(bun, worker, kind.entry, "esm", bun_bundle) else {
  workspace.close()
  exit 1
}
  let xts_run = run.capture --text --timeout=180s $node dev/external/stuff-web/worker.mjs $xts_bundle $stuff $kind.run
  let bun_run = run.capture --text --timeout=180s $node dev/external/stuff-web/worker.mjs $bun_bundle $stuff $kind.run
  guard xts_run.status.ok and xts_run.stdout == bun_run.stdout else {
    print f"the {kind.name} Worker: the XTS bundle and the Bun bundle answer the stub requests differently"
    print $xts_run.stderr
    workspace.close()
    exit 1
  }
  let requests = rx"\nlines ([0-9]+)\n".captures(xts_run.stdout)
  guard requests.len() == 2 and (requests[1].parse_int() ?? 0) >= 170 and " => 206 " in xts_run.stdout and " => 304 " in xts_run.stdout and " => 416 " in xts_run.stdout and " => 404 " in xts_run.stdout and kind.marker in xts_run.stdout else {
    print f"the {kind.name} Worker: the stub requests are too few or miss a case the gate relies on"
    workspace.close()
    exit 1
  }
  print f"the {kind.name} Worker: the XTS bundle and the Bun bundle answer the stub requests the same way"
  let xts_text = xts_bundle.read_text()?
  let edits = if kind.name == "entry" { entry_edits } else { entry_edits + failover_edits + [Edit(name: "default import of the handler", from: rx"const handler = default_[0-9]+;".captures(xts_text)[0], to: "const handler = { fetch: async () => new Response('replaced') };")] }
  for item in edits {
    let corrupted = xts_text.replace(item.from, with: item.to)
    guard corrupted != xts_text else {
      print f"negative control: the {kind.name} bundle does not contain the {item.name}: {item.from}"
      workspace.close()
      exit 1
    }
    let mutated = fp"{root}/mutated.mjs"
    mutated.write(corrupted)
    let after = run.capture --text --timeout=180s $node dev/external/stuff-web/worker.mjs $mutated $stuff $kind.run
    guard after.stdout != xts_run.stdout else {
      print f"negative control: changing the {item.name} leaves the {kind.name} Worker's answers unchanged"
      workspace.close()
      exit 1
    }
  }
  print f"controls: {edits.len()} corrupted {kind.name} bundles each change the answers"
}

for pair in worker_pairs {
  let left = fp"{root}/left.mjs"
  let right = fp"{root}/right.mjs"
  let body = "export default { async fetch(request, env) { BODY return new Response('x', { status: 200, headers: { \"x-test\": \"1\" } }); } };"
  let chosen = if pair.from == "200" { [body, body.replace("status: 200", with: "status: 201")] } else if pair.from.starts_with("x-test") { [body, body.replace(pair.from, with: pair.to)] } else { [body.replace("BODY", with: pair.from), body.replace("BODY", with: pair.to)] }
  left.write(stub + chosen[0].replace("BODY", with: ""))
  right.write(stub + chosen[1].replace("BODY", with: ""))
  let first = run.capture --text --timeout=180s $node dev/external/stuff-web/worker.mjs $left $stuff entry
  let second = run.capture --text --timeout=180s $node dev/external/stuff-web/worker.mjs $right $stuff entry
  guard first.status.ok and first.stdout != second.stdout else {
    print f"semantic control: the stub requests do not tell apart {pair.name}"
    print $first.stderr
    workspace.close()
    exit 1
  }
}
print f"controls: the stub requests tell apart {worker_pairs.len()} pairs of Workers that differ in meaning"

for project in projects {
  let source = fp"{root}/{project.name.replace(" ", with: "-")}"
  for name in project.files.keys() {
    fp"{source}/{name}".parent().mkdir()
    fp"{source}/{name}".write(project.files[name])
  }
  let project_xts = fp"{root}/xts/project.js"
  let project_bun = fp"{root}/bun/project.js"
  guard bundle_with_xts("--iife", fp"{source}/src", "index.ts", project_xts) and bundle_with_bun(bun, fp"{source}/src", "index.ts", "iife", project_bun) else {
  workspace.close()
  exit 1
}
  let xts_trace = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $project_xts
  let bun_trace = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $project_bun
  guard xts_trace.status.ok and xts_trace.stdout == bun_trace.stdout and "call console.log" in xts_trace.stdout else {
    print f"{project.name}: the XTS bundle and the Bun bundle do not leave the same trace"
    print $xts_trace.stdout
    workspace.close()
    exit 1
  }
  let order = project.files["src/index.ts"].split("\n")
  let swapped_files = fp"{root}/swapped"
  fp"{swapped_files}/src".mkdir()
  for name in project.files.keys() {
    fp"{swapped_files}/{name}".parent().mkdir()
    fp"{swapped_files}/{name}".write(project.files[name])
  }
  fp"{swapped_files}/src/index.ts".write(order[..order.len() - 1].join("\n") + "\n" + project.swapped)
  let swapped_xts = fp"{root}/xts/swapped.js"
  guard bundle_with_xts("--iife", fp"{swapped_files}/src", "index.ts", swapped_xts) else {
  workspace.close()
  exit 1
}
  let swapped_trace = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $swapped_xts
  guard swapped_trace.stdout != xts_trace.stdout else {
    print f"{project.name}: reading the values in another order does not change the trace"
    workspace.close()
    exit 1
  }
  print f"{project.name}: the XTS iife bundle and the Bun iife bundle leave the same trace"
}
workspace.close()
