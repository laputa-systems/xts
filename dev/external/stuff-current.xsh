##! Offline differential for the pinned current Stuff Worker and catalog search sources.
type Captured = {status: Status, stdout: Str, stderr: Str}

const worker_files = ["entry.ts", "src/coordinator.ts", "src/gateway.ts", "src/runtime-types.ts", "src/s3.ts", "src/sigv4.ts", "src/telemetry.ts"]
const catalog_files = [
  "entry.ts",
  "search.ts",
  "top-k.ts",
  "minisearch/index.ts",
  "minisearch/MiniSearch.ts",
  "minisearch/SearchableMap/SearchableMap.ts",
  "minisearch/SearchableMap/TreeIterator.ts",
  "minisearch/SearchableMap/fuzzySearch.ts",
  "minisearch/SearchableMap/types.ts",
]
const snapshot = p"tests/external/stuff-current"
const usage = "usage: xsh dev/external/stuff-current.xsh -- XSH TSRS BUN NODE DEPS"
const source_revision = "806c47a641a52d3c086ab6e3023a9f4dc46ded0a"

proc file_sha(path: Path) -> Str {
  if let Ok(digest) = hash.sha256(path) {
    return digest.hex()
  }
  "missing"
}

proc at(directory: Path, program: Str, arguments: List[Str]) -> Captured {
  let captured = cd (directory) {
    run.capture --text --timeout=180s $program @arguments
  }?
  Captured(...captured)
}

guard args.len() == 5 else {
  print $usage
  exit 2
}
let xsh = path.absolute(fp"{args[0]}")?
let tsrs = path.absolute(fp"{args[1]}")?
let bun = path.absolute(fp"{args[2]}")?
let node = path.absolute(fp"{args[3]}")?
let deps = path.absolute(fp"{args[4]}")?

guard file_sha(xsh) in [
  "e5aba37fe0a5d0673f47422f4be63c1d586c615d1b9896cdec93ffca3526fc69",
  "dd41deaf3cc7c417c21dbb52e6fa7e65fc60d71e249cab65d91d3234a45bee38",
  "83c6d1f7231aafd396cba00176d8bbbf9771d06d98984f9adc76b712c5b627af",
] else {
  print f"unexpected XSH digest: {args[0]} has sha256 {file_sha(xsh)}"
  exit 2
}
guard file_sha(tsrs) == "7773130f65bf439f3098544d5195a065ce191b8423f6c041051768d29a54e51e" else {
  print f"unexpected tsrs digest: {args[1]} has sha256 {file_sha(tsrs)}"
  exit 2
}
guard file_sha(bun) == "f3566d9efae4ec00f41bf7d827fb062b160d25ae25200d47ecd5ec0beaabb916" else {
  print f"unexpected Bun digest: {args[2]} has sha256 {file_sha(bun)}"
  exit 2
}
let acorn = fp"{deps}/node_modules/acorn/dist/acorn.mjs"
guard file_sha(acorn) == "953573b8fdab71599749ea5f2b33d3e760c2116178f9423ee7458dbe39d59453" else {
  print f"unexpected acorn digest: {acorn} has sha256 {file_sha(acorn)}"
  exit 2
}
let wasm = fp"{snapshot}/crates/stuff-worker/build/wasm/stuff_worker_bg.wasm"
guard file_sha(wasm) == "d0cf05486cd9fdf57e9f5fd398ae3c1d2709a46fb8a8043a272a0498b59b660a" else {
  print f"unexpected snapshot WASM digest: {wasm} has sha256 {file_sha(wasm)}"
  exit 2
}

let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
defer { workspace.close() }
let staged = fp"{root}/stuff"
let _ = fs.copy_tree(source: snapshot, dest: staged, parents: true, overwrite: true)?
let worker = fp"{staged}/crates/stuff-worker"
let web = fp"{staged}/crates/stuff-catalog/web"
let xts_out = fp"{root}/xts"
let oracle_out = fp"{root}/tsrs"

let worker_xts = run.capture --text --timeout=180s $xsh src/xts.xsh -- transpile --rewriteRelativeImportExtensions $worker $xts_out @worker_files
guard worker_xts.status.ok else {
  print "xts transpile does not emit the current Stuff Worker sources"
  print $worker_xts.stdout
  print $worker_xts.stderr
  exit 1
}
let worker_oracle = at(worker, f"{tsrs}", ["-p", "tsconfig.json", "--fast", "--outDir", f"{oracle_out}"])
guard worker_oracle.status.ok else {
  print "tsrs does not build the current Stuff Worker sources"
  print $worker_oracle.stdout
  print $worker_oracle.stderr
  exit 1
}
for name in worker_files {
  let js = name.replace(".ts", with: ".js")
  let same = run.capture --text --timeout=60s $node dev/external/tokens.mjs $deps fp"{xts_out}/{js}" fp"{oracle_out}/{js}"
  guard same.status.ok and same.stdout.starts_with("equal ") else {
    print f"Worker: {js} emits different tokens than tsrs ({source_revision}): {same.stdout}"
    exit 1
  }
}
print f"Worker: {worker_files.len()} tsrs token streams match"

let target = fp"{xts_out}/src/coordinator.js"
let original = target.read_text()?
let changed = original.replace("row.pending = 0", with: "row.pending = 1")
guard changed != original else {
  print "negative control: the token mutation site is absent from the emitted coordinator"
  exit 1
}
let mutant = fp"{root}/mutant.js"
mutant.write(changed)
let corrupted = run.capture --text --timeout=60s $node dev/external/tokens.mjs $deps $mutant $target
guard corrupted.status.exited_with(1) and corrupted.stdout.starts_with("differ at token") else {
  print "negative control: a changed constant leaves the token comparison equal"
  print $corrupted.stdout
  exit 1
}
print "Worker: token mutation detected"

var traces: List[Str] = collect {
  for name in ["xts", "tsrs"] {
    let dir = if name == "xts" { xts_out } else { oracle_out }
    let _ = fs.copy_tree(source: fp"{worker}/vendor", dest: fp"{dir}/vendor", parents: true, overwrite: true)?
    let _ = fs.copy_tree(source: fp"{worker}/build/wasm", dest: fp"{dir}/build/wasm", parents: true, overwrite: true)?
    let bundle = fp"{root}/{name}.mjs"
    let built = run.capture --text --timeout=120s $bun build fp"{dir}/entry.js" --format=esm --target=browser --external "./build/wasm/*" --outfile=$bundle
    guard built.status.ok and bundle.exists() else {
      print f"Worker: bun cannot bundle the {name} emit"
      print $built.stdout
      print $built.stderr
      exit 1
    }
    let trace = run.capture --text --timeout=180s $node dev/external/stuff-web/worker.mjs $bundle $staged entry
    guard trace.status.ok else {
      print f"Worker: the {name} trace failed"
      print $trace.stderr
      exit 1
    }
    yield trace.stdout
  }
}
guard traces[0] == traces[1] and "lines 178\n" in traces[0] and "exports PublicationCoordinator" in traces[0] else {
  print "Worker: the XTS and tsrs emits answer the stub requests differently or the trace is incomplete"
  exit 1
}
for status in [" => 206 ", " => 304 ", " => 416 ", " => 404 "] {
  guard status in traces[0] else {
    print f"Worker: the trace misses {status}"
    exit 1
  }
}
print "Worker: 178 trace lines match, including 206/304/416/404"

let catalog_xts = fp"{root}/catalog-xts.js"
let catalog_bun = fp"{root}/catalog-bun.js"
let catalog_made = run.capture --text --timeout=120s $xsh src/xts.xsh -- bundle-library --iife $web entry.ts $catalog_xts
guard catalog_made.status.ok and catalog_xts.exists() else {
  print "Catalog: bundle-library --iife does not link the current search entry"
  print $catalog_made.stdout
  print $catalog_made.stderr
  exit 1
}
let bun_made = run.capture --text --timeout=120s $bun build fp"{web}/entry.ts" --format=iife --target=browser --outfile=$catalog_bun
guard bun_made.status.ok and catalog_bun.exists() else {
  print "Catalog: bun build --format=iife does not bundle the search entry"
  print $bun_made.stdout
  print $bun_made.stderr
  exit 1
}
let left = run.capture --text --timeout=120s $node dev/external/stuff-web/catalog.mjs $catalog_xts
let right = run.capture --text --timeout=120s $node dev/external/stuff-web/catalog.mjs $catalog_bun
guard left.status.ok and right.status.ok and left.stdout == right.stdout and "lines 268\n" in left.stdout else {
  print "Catalog: the XTS iife bundle and the Bun iife bundle do not leave the same page states"
  print $left.stderr
  exit 1
}
let catalog_text = catalog_xts.read_text()?
let catalog_changed = catalog_text.replace("prefix: true", with: "prefix: false")
guard catalog_changed != catalog_text else {
  print "negative control: the catalog mutation site is absent from the XTS bundle"
  exit 1
}
let catalog_mutant = fp"{root}/catalog-mutant.js"
catalog_mutant.write(catalog_changed)
let mutated_trace = run.capture --text --timeout=120s $node dev/external/stuff-web/catalog.mjs $catalog_mutant
guard mutated_trace.status.ok and mutated_trace.stdout != left.stdout else {
  print "negative control: changing prefix search leaves the catalog page states unchanged"
  exit 1
}
print "Catalog: 268 page-state lines match Bun; prefix mutation detected"

let catalog_xts_out = fp"{root}/catalog-xts-out"
let catalog_tsrs_out = fp"{root}/catalog-tsrs-out"
let catalog_config = json.encode(
  {
    compilerOptions: {
      target: "ES2022",
      lib: ["ES2022", "DOM", "DOM.Iterable"],
      module: "ESNext",
      moduleResolution: "Bundler",
      allowImportingTsExtensions: true,
      rewriteRelativeImportExtensions: true,
      strict: true,
      skipLibCheck: true,
      noEmitOnError: true,
      types: [],
      rootDir: ".",
    },
    files: catalog_files,
  },
)? + "\n"
fp"{web}/tsconfig.check.json".write(catalog_config)
let catalog_emit = run.capture --text --timeout=120s $xsh src/xts.xsh -- transpile --rewriteRelativeImportExtensions $web $catalog_xts_out @catalog_files
guard catalog_emit.status.ok else {
  print "Catalog: xts transpile does not emit the current search sources"
  print $catalog_emit.stdout
  print $catalog_emit.stderr
  exit 1
}
let catalog_oracle = at(web, f"{tsrs}", ["-p", "tsconfig.check.json", "--fast", "--outDir", f"{catalog_tsrs_out}"])
guard catalog_oracle.status.ok else {
  print "Catalog: tsrs does not emit the current search sources"
  print $catalog_oracle.stdout
  print $catalog_oracle.stderr
  exit 1
}
for name in catalog_files {
  let js = name.replace(".ts", with: ".js")
  let same = run.capture --text --timeout=60s $node dev/external/tokens.mjs $deps fp"{catalog_xts_out}/{js}" fp"{catalog_tsrs_out}/{js}"
  guard same.status.ok and same.stdout.starts_with("equal ") else {
    print f"Catalog: {js} emits different tokens than tsrs ({source_revision}): {same.stdout}"
    exit 1
  }
}
guard "./search.js" in fp"{catalog_xts_out}/entry.js".read_text()? else {
  print "Catalog: the rewritten entry emit does not import ./search.js"
  exit 1
}
print f"Catalog: {catalog_files.len()} tsrs token streams match with rewritten specifiers"

let bad = fp"{root}/bad"
bad.mkdir()
fp"{bad}/bad.ts".write("export const value = ;\n")
let bad_xts = fp"{root}/bad-xts"
let bad_tsrs = fp"{root}/bad-tsrs"
let bad_x = run.capture --text --timeout=60s $xsh src/xts.xsh -- transpile $bad $bad_xts bad.ts
let bad_t = at(p".", f"{tsrs}", ["--target", "es2022", "--module", "esnext", "--noEmitOnError", "--outDir", f"{bad_tsrs}", f"{bad}/bad.ts"])
guard bad_x.status.exited_with(1) and bad_t.status.exited_with(1) and "TS1109" in bad_x.stdout and "TS1109" in bad_t.stdout and !fp"{bad_xts}/bad.js".exists() and !fp"{bad_tsrs}/bad.js".exists() else {
  print "Errors: a syntax error is not rejected with TS1109 and no bad.js"
  print $bad_x.stdout
  print $bad_t.stdout
  exit 1
}

let bad_stuff = fp"{root}/bad-stuff"
let _ = fs.copy_tree(source: staged, dest: bad_stuff, parents: true, overwrite: true)?
let bad_worker = fp"{bad_stuff}/crates/stuff-worker"
fp"{bad_worker}/entry.ts".write(fp"{bad_worker}/entry.ts".read_text()? + "export const value = ;\n")
let bad_worker_xts = fp"{root}/bad-worker-xts"
let bad_worker_tsrs = fp"{root}/bad-worker-tsrs"
let bad_worker_x = run.capture --text --timeout=120s $xsh src/xts.xsh -- transpile --rewriteRelativeImportExtensions $bad_worker $bad_worker_xts @worker_files
let bad_worker_t = at(bad_worker, f"{tsrs}", ["-p", "tsconfig.json", "--fast", "--outDir", f"{bad_worker_tsrs}"])
guard bad_worker_x.status.exited_with(1) and bad_worker_t.status.exited_with(1) and "TS1109" in bad_worker_x.stdout and "TS1109" in bad_worker_t.stdout and !fp"{bad_worker_xts}/entry.js".exists() and !fp"{bad_worker_tsrs}/entry.js".exists() else {
  print "Errors: a syntax error in the current Worker source is not rejected with TS1109 and no entry.js"
  print $bad_worker_x.stdout
  print $bad_worker_t.stdout
  exit 1
}

let bad_catalog = fp"{root}/bad-catalog"
let _ = fs.copy_tree(source: web, dest: bad_catalog, parents: true, overwrite: true)?
fp"{bad_catalog}/entry.ts".write(fp"{bad_catalog}/entry.ts".read_text()? + "export const value = ;\n")
let bad_catalog_xts = fp"{root}/bad-catalog-xts"
let bad_catalog_tsrs = fp"{root}/bad-catalog-tsrs"
let bad_catalog_x = run.capture --text --timeout=120s $xsh src/xts.xsh -- transpile --rewriteRelativeImportExtensions $bad_catalog $bad_catalog_xts @catalog_files
let bad_catalog_t = at(bad_catalog, f"{tsrs}", ["-p", "tsconfig.check.json", "--fast", "--outDir", f"{bad_catalog_tsrs}"])
guard bad_catalog_x.status.exited_with(1) and bad_catalog_t.status.exited_with(1) and "TS1109" in bad_catalog_x.stdout and "TS1109" in bad_catalog_t.stdout and !fp"{bad_catalog_xts}/entry.js".exists() and !fp"{bad_catalog_tsrs}/entry.js".exists() else {
  print "Errors: a syntax error in the current catalog source is not rejected with TS1109 and no entry.js"
  print $bad_catalog_x.stdout
  print $bad_catalog_t.stdout
  exit 1
}
print "Errors: both compilers reject TS1109 without emitting bad.js, Worker entry.js or catalog entry.js"
print f"Qualified the pinned Stuff revision {source_revision}: Worker transpile and catalog search compile and behave as tsrs and Bun emit; type checking remains separate."
