##! Offline differential for the pinned current Stuff Worker and catalog search sources.
use dev.external.snapshot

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
const snapshot_root = "tests/external/stuff-current"
const usage = "usage: xsh dev/external/stuff-current.xsh -- XSH TSRS BUN NODE DEPS"
const source_revision = "806c47a641a52d3c086ab6e3023a9f4dc46ded0a"
const snapshot_inputs = [
  snapshot.Recorded(name: "LICENSE", sha256: "23304219e9383ed7be3fb06561475a0e6a4ab8156dcb490dc65c21e826e727b4"),
  snapshot.Recorded(name: "NOTICE", sha256: "b44acdffddd50049756b7bc276c28f125d91fc3021bc8347006fff65d0017bac"),
  snapshot.Recorded(name: "crates/stuff-catalog/web/entry.ts", sha256: "8d1231c8b3fa89a95a2a3a547beb981a332a56055eb6813bcef8319632a15999"),
  snapshot.Recorded(name: "crates/stuff-catalog/web/minisearch/LICENSE.txt", sha256: "70d37354d6395629fb99edb28cb37a5d356ffa24a48cd02a5def5b83a300a899"),
  snapshot.Recorded(name: "crates/stuff-catalog/web/minisearch/MiniSearch.ts", sha256: "dc695fbcac46f2039dd7de43b7eb278edddc2408c4f92d72fdf28668552dafa3"),
  snapshot.Recorded(name: "crates/stuff-catalog/web/minisearch/NOTICE.md", sha256: "6f47cf53489dcbf921907eecbc4931ea61701980ce665e51edfa0549f4bcfaf6"),
  snapshot.Recorded(name: "crates/stuff-catalog/web/minisearch/SearchableMap/SearchableMap.ts", sha256: "40df8cf82a22ea4afbb3482634397ab9bac5e0b13ba38711ecc3bcd947d9a4d0"),
  snapshot.Recorded(name: "crates/stuff-catalog/web/minisearch/SearchableMap/TreeIterator.ts", sha256: "b9cf08dcce895fcf0d17cb0b708fe0bc4195368e077f94e5cc42d418f2d372b0"),
  snapshot.Recorded(name: "crates/stuff-catalog/web/minisearch/SearchableMap/fuzzySearch.ts", sha256: "3fb600a49bc6124154d254039b81cbfe264a018f12cbe0de5499da136bb18780"),
  snapshot.Recorded(name: "crates/stuff-catalog/web/minisearch/SearchableMap/types.ts", sha256: "667261da0a9a18b506f6b7bc799c803c295d41e02d77774313794527ef98d7d8"),
  snapshot.Recorded(name: "crates/stuff-catalog/web/minisearch/index.ts", sha256: "59b600e2de79330737e6191b6a6a59fb8f569e07ec429a749ca58908dbe4ab2b"),
  snapshot.Recorded(name: "crates/stuff-catalog/web/search.test.ts", sha256: "054b53e1cf4097e0d7bc64afe9a777a0cbdf2d3d657dbd578cf3ab2e2445764f"),
  snapshot.Recorded(name: "crates/stuff-catalog/web/search.ts", sha256: "5e45f3761fceb7405c06fd029b16f14489421eb28ba8ee78b5344aa9b383b40c"),
  snapshot.Recorded(name: "crates/stuff-catalog/web/top-k.ts", sha256: "b60aceb5ba007b562e755fb3db26cdddd84567c989845347f0ee9c0bc623ad7a"),
  snapshot.Recorded(name: "crates/stuff-worker/build/wasm/stuff_worker.d.ts", sha256: "7f795925dd1ade7f5a69c10bcb24f4d90ef0454bd2d58b0b726dedb7fed85ae0"),
  snapshot.Recorded(name: "crates/stuff-worker/build/wasm/stuff_worker.js", sha256: "ba66ac1e473d6f35288675aaac63b55751460717cc70c7599292d1ae141b1403"),
  snapshot.Recorded(name: "crates/stuff-worker/build/wasm/stuff_worker_bg.wasm", sha256: "91b28e23417e0f7c21eddc0f165fac9e87dd4490ec3ced7cf0e9bb18e22c27f1"),
  snapshot.Recorded(name: "crates/stuff-worker/build/wasm/stuff_worker_bg.wasm.d.ts", sha256: "653fa74fee0c6390b174f6118a7f3239fa7551ee89dac161a3e5d31dc6da875a"),
  snapshot.Recorded(name: "crates/stuff-worker/entry.ts", sha256: "45d1faf8cc39531f3de7732eb1965c09a7982c61c36d162a40c862715e5b1b0b"),
  snapshot.Recorded(name: "crates/stuff-worker/package.json", sha256: "7c4679b4e312dacbc0c974ba9ea588aeef41685b735dcd4bddd49c8c3ad47142"),
  snapshot.Recorded(name: "crates/stuff-worker/src/coordinator.ts", sha256: "42e71b11dbd0bcd7293141389f02dac2e5db065e605f3fe8324031922e2d981c"),
  snapshot.Recorded(name: "crates/stuff-worker/src/gateway.ts", sha256: "a5ef7c7ba2ea5f31ce678852bd0ea80a36a6d2baa6e2e423bdd757eb985411ea"),
  snapshot.Recorded(name: "crates/stuff-worker/src/globals.d.ts", sha256: "8301ac01215cf8bfd129aaa88b2a1c941cfdad4297e96b01b6a393b564cb4f2e"),
  snapshot.Recorded(name: "crates/stuff-worker/src/runtime-types.ts", sha256: "6260b19bc68c1d878e93d4be13847d564a534980df54ef4e365b35da9647cf05"),
  snapshot.Recorded(name: "crates/stuff-worker/src/s3.ts", sha256: "13163467dd58deaff18be1ca5ecc5508328c768325722468680a93dc434fa206"),
  snapshot.Recorded(name: "crates/stuff-worker/src/sigv4.ts", sha256: "a75a0d5268c540535208c160f1a43116eea3451bad941a9a45b6a6315acc173b"),
  snapshot.Recorded(name: "crates/stuff-worker/src/telemetry.ts", sha256: "62cc391e99da5e7cbc17f9bb49ba3dbe6aea564d8ed030a2ed774edf01101e6b"),
  snapshot.Recorded(name: "crates/stuff-worker/test/fixtures.mjs", sha256: "a285ef0cc844c94e817dbd70e0f35fc3213afb8b047bedaeeebfdc4d652f10ba"),
  snapshot.Recorded(name: "crates/stuff-worker/tsconfig.json", sha256: "b16120b0613e7ffc3278a3de532dcb2d9bb58abae151546fd0a6b0201a6f65c9"),
  snapshot.Recorded(name: "crates/stuff-worker/vendor/stats-producer/frames.d.ts", sha256: "56ec696cae79aaf82dbf1ec93ce3ac68a0a7240591adf895aa4c51046e1b38da"),
  snapshot.Recorded(name: "crates/stuff-worker/vendor/stats-producer/frames.js", sha256: "04a21e3cb238644aebadc3bf5cc481dd6077bfa8dd4c4f368fbc233fdad6d076"),
  snapshot.Recorded(name: "crates/stuff-worker/vendor/stats-producer/index.d.ts", sha256: "114bda3a1972e646e6778004f26142b0e3fbcd9af1e733f77868c53b354292eb"),
  snapshot.Recorded(name: "crates/stuff-worker/vendor/stats-producer/index.js", sha256: "ec0668bc9bd88865fea0b178940bc10aeccc4aedbfca492eee4001420ed197c8"),
  snapshot.Recorded(name: "crates/stuff-worker/vendor/stats-producer/protocol.d.ts", sha256: "50fd40b4b834695b08ab68f0d304dcb43a3e8934af1e52df8175a5df19dfdbaf"),
  snapshot.Recorded(name: "crates/stuff-worker/vendor/stats-producer/protocol.js", sha256: "a7a3c2072169266d65143a32453341dac88e51775e87da86b7f5c9cf1b3b8d53"),
  snapshot.Recorded(name: "crates/stuff-worker/vendor/stats-producer/upstream.json", sha256: "012d7537c33f40b271ffacce1967e72041fe97353f3d7aa7e0aeb89a6a18b475"),
  snapshot.Recorded(name: "tests/fixtures/oci/layout/blobs/sha256/04237663eeeaf2ee4f6dec1a5d23c8a7c1bc70275cbfa205e6f35377603c6388", sha256: "04237663eeeaf2ee4f6dec1a5d23c8a7c1bc70275cbfa205e6f35377603c6388"),
  snapshot.Recorded(name: "tests/fixtures/oci/layout/blobs/sha256/120ab4e8b5d4dfbdda6b6ccd16c9e4320530c08b35463b414e411fb76d9e30c9", sha256: "120ab4e8b5d4dfbdda6b6ccd16c9e4320530c08b35463b414e411fb76d9e30c9"),
  snapshot.Recorded(name: "tests/fixtures/oci/layout/blobs/sha256/1c17d23d45cae9129edb6a0f9ce247f5713ae939577e1b8f3e0b1bdf66972b55", sha256: "1c17d23d45cae9129edb6a0f9ce247f5713ae939577e1b8f3e0b1bdf66972b55"),
  snapshot.Recorded(name: "tests/fixtures/oci/layout/blobs/sha256/3a91f0fb91009745e3a72651ec98d02a4c758c4f580bd9ab8683467f1f264f25", sha256: "3a91f0fb91009745e3a72651ec98d02a4c758c4f580bd9ab8683467f1f264f25"),
  snapshot.Recorded(name: "tests/fixtures/oci/layout/blobs/sha256/44136fa355b3678a1146ad16f7e8649e94fb4fc21fe77e8310c060f61caaff8a", sha256: "44136fa355b3678a1146ad16f7e8649e94fb4fc21fe77e8310c060f61caaff8a"),
  snapshot.Recorded(name: "tests/fixtures/oci/layout/blobs/sha256/576055fc159808ebb0b91a55303a512f5730a93e036977f652e59adc769debf4", sha256: "576055fc159808ebb0b91a55303a512f5730a93e036977f652e59adc769debf4"),
  snapshot.Recorded(name: "tests/fixtures/oci/layout/blobs/sha256/6615b2d5776183ba25e1bfa8e789346fe3a65066e808ac5b6beb5710bb94d10e", sha256: "6615b2d5776183ba25e1bfa8e789346fe3a65066e808ac5b6beb5710bb94d10e"),
  snapshot.Recorded(name: "tests/fixtures/oci/layout/blobs/sha256/882765efc0f62ee831f26df7bd0a5098a1c10dbbe340dd03d84311b2d8cdeb6f", sha256: "882765efc0f62ee831f26df7bd0a5098a1c10dbbe340dd03d84311b2d8cdeb6f"),
  snapshot.Recorded(name: "tests/fixtures/oci/layout/blobs/sha256/bf2585f7b79b5ba8a5d7f256f7c2ce5a537ebc1c0d9e043ca90c461f2183f718", sha256: "bf2585f7b79b5ba8a5d7f256f7c2ce5a537ebc1c0d9e043ca90c461f2183f718"),
  snapshot.Recorded(name: "tests/fixtures/oci/layout/blobs/sha256/d4ae9ea60e8f1f455de9959f23d711014d5f97e9d85ce82a6ecc769a61d1c65c", sha256: "d4ae9ea60e8f1f455de9959f23d711014d5f97e9d85ce82a6ecc769a61d1c65c"),
  snapshot.Recorded(name: "tests/fixtures/oci/layout/index.json", sha256: "5c87b1d5aa094a7c0ab5048dfb2f0c4bdfb925e50b9643f7236ffb6c25226001"),
  snapshot.Recorded(name: "tests/fixtures/oci/layout/oci-layout", sha256: "561356159fc692da9a55978e206a495b7835abcc4778fa9d13138a0530304878"),
]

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

guard snapshot.file_sha(xsh) in [
  "4b0022dda40070cdd3f9e253a4f4b6e3fb3fc6b3fce5810c64c8ef569f09108f",
  "79651dccb8071d203ce0aebe94ca9b76d809cd94b0dea1ede9de0dce6dcdc594",
  "f3a93bb7f20b83c7bbf1f38fee2abf1546237dfc807b329f457f4083777a7de6",
  "aac252f4985e67b0ca9938e4a6bc300a66c00e0460e401bf260f29dfd8bfab19",
  "ec932b40daa2bf4d88fe65cc1a842f22ed9d8bd727e494fd5f54993f54d77688",
  "1e30ebac0ab89de2ca6180e3036a77552cec90c1c58c14ef70b921984a7a892d",
  "9d09a682c77cb61481977663fa2aaa08ecc81122b55b14e2ff766b6f0f1fd22b",
  "12d860807ad0ae6e93c8faea6bfef065cf564c7f0541e8287f4387c0afbfc7e6",
  "f240c2dd24050eb665606ef7a941219e95a6ec46fd9b0fdc7bd9b6294b1cd009",
] else {
  print f"unexpected XSH digest: {args[0]} has sha256 {snapshot.file_sha(xsh)}"
  exit 2
}
guard snapshot.file_sha(tsrs) in [
  "7773130f65bf439f3098544d5195a065ce191b8423f6c041051768d29a54e51e",
  "5df5caa2f34776a5c073487b63f4668ac7977af98229a6e77331a461ba0e547c",
  "7092f37195f125bb27768ac62c632c370daf5c2be26c3d5577138fcf7f548cbd",
  "cf805d4c2424226b7bd45d06446d09a0d6a8657c0e5ca437a92c952a5e179e1e",
  "6be8f6113b589097cfe40b331e657ba2ffb12cc6b13e5291d16f76849e0fdf20",
  "3fb9de42effd71ab8bdebc79f66720499afa1061e9832c93179698c1165b9d84",
] else {
  print f"unexpected tsrs digest: {args[1]} has sha256 {snapshot.file_sha(tsrs)}"
  exit 2
}
guard snapshot.file_sha(bun) in [
  "1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00",
  "f3566d9efae4ec00f41bf7d827fb062b160d25ae25200d47ecd5ec0beaabb916",
] else {
  print f"unexpected Bun digest: {args[2]} has sha256 {snapshot.file_sha(bun)}"
  exit 2
}
let acorn = fp"{deps}/node_modules/acorn/dist/acorn.mjs"
guard snapshot.file_sha(acorn) == "953573b8fdab71599749ea5f2b33d3e760c2116178f9423ee7458dbe39d59453" else {
  print f"unexpected acorn digest: {acorn} has sha256 {snapshot.file_sha(acorn)}"
  exit 2
}
let node_version = run.capture --text --timeout=10s $node --version
guard node_version.status.ok and node_version.stdout.trim().starts_with("v26.") else {
  print f"NODE must be Node 26, got: {node_version.stdout.trim()}"
  exit 2
}
match snapshot.verify_inputs(snapshot_root, snapshot_inputs) {
  Ok(_) => {}
  Err(error) => {
    print $error.message
    exit 2
  }
}

let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
defer { workspace.close() }
let staged = fp"{root}/stuff"
let _ = fs.copy_tree(source: fp"{snapshot_root}", dest: staged, parents: true, overwrite: true)?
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
guard traces[0] == traces[1] and "lines 188\n" in traces[0] and "exports PublicationCoordinator" in traces[0] else {
  print "Worker: the XTS and tsrs emits answer the stub requests differently or the trace is incomplete"
  exit 1
}
for status in [" => 206 ", " => 304 ", " => 416 ", " => 404 "] {
  guard status in traces[0] else {
    print f"Worker: the trace misses {status}"
    exit 1
  }
}
for proof in [
  "range if-range matching => 206",
  "range if-range other => 200",
  "repair => 200",
  "fetch PUT https://s3.test/mynpm-bucket/tarballs/",
] {
  guard proof in traces[0] else {
    print f"Worker: the trace misses {proof}"
    exit 1
  }
}
print "Worker: 188 trace lines match, including 206/304/416/404, If-Range and tarball repair"

let worker_text = fp"{root}/xts.mjs".read_text()?
let worker_changed = worker_text.replace("if_range: req.headers.get(\"if-range\")", with: "if_range: null")
guard worker_changed != worker_text else {
  print "negative control: the conditional-request mutation site is absent from the XTS Worker bundle"
  exit 1
}
let worker_mutant = fp"{root}/worker-mutant.mjs"
worker_mutant.write(worker_changed)
let worker_mutant_trace = run.capture --text --timeout=180s $node dev/external/stuff-web/worker.mjs $worker_mutant $staged entry
guard worker_mutant_trace.status.ok and worker_mutant_trace.stdout != traces[0] else {
  print "negative control: dropping If-Range leaves the Worker trace unchanged"
  exit 1
}
print "Worker: conditional-request mutation detected"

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
