type Captured = {status: Status, stdout: Str, stderr: Str}
type Summary = {median: Int, min: Int, max: Int}
type Row = {
  consumer: Str,
  artifact: Str,
  incumbent_raw: Int,
  incumbent_gzip: Int,
  xts_raw: Int,
  xts_gzip: Int,
  incumbent_ms: Int,
  xts_ms: Int,
  test: Str,
}
type VoxlPair = {artifact: Str, incumbent: Path, xts: Path}

const worker_files = [
  "entry.ts",
  "src/coordinator.ts",
  "src/failover-worker.ts",
  "src/failover.ts",
  "src/gateway.ts",
  "src/runtime-types.ts",
  "src/s3.ts",
  "src/sigv4.ts",
  "src/telemetry.ts",
]
const failover_files = ["cloudflare.ts", @worker_files]
const failover_build_flags = [
  "--fast",
  "--ignoreConfig",
  "--target",
  "es2022",
  "--module",
  "esnext",
  "--moduleResolution",
  "bundler",
  "--allowImportingTsExtensions",
  "--rewriteRelativeImportExtensions",
  "--skipLibCheck",
  "--lib",
  "ES2022,DOM,DOM.Iterable",
]
const worker_config_filter = r""".name as $n | {name: .name, compatibilityDate: .compatibility_date, compatibilityFlags: .compatibility_flags, env: ((.vars | to_entries | map({key: .key, value: {type:"text", value: .value}}) | from_entries) + (.r2_buckets | map({key: .binding, value: {type:"r2", name: .bucket_name}}) | from_entries) + (.durable_objects.bindings | map({key: .name, value: {type:"durable-object", worker: $n, exportName: .class_name}}) | from_entries)), exports: (.migrations | map(.new_sqlite_classes[]) | map({key: ., value: {type:"durable-object", storage:"sqlite"}}) | from_entries), manifest: {type:"complete", mainModule:"entry.js", modules: $modules}}"""
const worker_manifest_modules = r"""{"entry.js":{"type":"esm"},"src/coordinator.js":{"type":"esm"},"src/gateway.js":{"type":"esm"},"src/sigv4.js":{"type":"esm"},"src/s3.js":{"type":"esm"},"src/telemetry.js":{"type":"esm"},"vendor/stats-producer/index.js":{"type":"esm"},"vendor/stats-producer/protocol.js":{"type":"esm"},"vendor/stats-producer/frames.js":{"type":"esm"},"build/wasm/stuff_worker.js":{"type":"esm"},"build/wasm/stuff_worker_bg.wasm":{"type":"wasm"}}"""

proc summarize(values: List[Int]) -> Result[Summary, Error] {
  let sorted = values |> sort |> collect()
  Ok(Summary(
    median: sorted[sorted.len() / 2],
    min: sorted[0],
    max: sorted[-1],
  ))
}

proc raw_bytes(path: Path) -> Result[Int, Error] {
  Ok(fs.stat(path)?.size)
}

proc gzip_bytes(path: Path) -> Result[Int, Error] {
  let out = run.capture --bytes gzip -9 -c $path
  if !out.status.ok {
    fail f"gzip -9 -c {path} failed"
  }
  Ok(out.stdout.len())
}

proc copy_emitted(emitted: Path, destination: Path, files: List[Str]) {
  for name in files {
    let js = name.replace(".ts", with: ".js")
    let source = fp"{emitted}/{js}"
    guard source.exists() else { fail f"{source} is missing" }
    let target = fp"{destination}/{js}"
    target.parent().mkdir()
    let _ = fs.copy_file(source, target, overwrite: true)?
    let map = fp"{emitted}/{js}.map"
    if map.exists() {
      let _ = fs.copy_file(map, fp"{destination}/{js}.map", overwrite: true)?
    }
  }
  Ok()
}

proc stage_registry(
  emitted: Path,
  destination: Path,
  worker_source: Path,
  config_text: Str,
  files: List[Str],
) {
  let bundle = fp"{destination}/bundle"
  bundle.mkdir()
  copy_emitted(emitted, bundle, files)
  let _ = fs.copy_tree(
    source: fp"{worker_source}/build/wasm",
    dest: fp"{bundle}/build/wasm",
    parents: true,
    overwrite: true,
  )?
  let vendor = fp"{bundle}/vendor/stats-producer"
  vendor.mkdir()
  for name in ["index.js", "protocol.js", "frames.js"] {
    let _ = fs.copy_file(
      fp"{worker_source}/vendor/stats-producer/{name}",
      fp"{vendor}/{name}",
      overwrite: true,
    )?
  }
  fp"{destination}/worker.config.json".write(config_text)
  Ok()
}

proc stage_failover(emitted: Path, destination: Path, files: List[Str]) {
  destination.mkdir()
  copy_emitted(emitted, destination, files)
  Ok()
}

proc install_registry_layout(layout: Path, worker_source: Path) {
  let built = fp"{worker_source}/build/orange/workers/default"
  built.remove()
  let _ = fs.copy_tree(source: layout, dest: built, parents: true, overwrite: true)?
  Ok()
}

proc admitted(command: List[Str], directory: Path, overlay: Map[Str]) -> Result[Captured, Error] {
  var attempts = 0
  loop {
    let result = cd (directory) {
      env (overlay) {
        run.capture --text --timeout=1800s agent-admit --class agent --memory-max 6G -- @command
      }?
    }?
    if result.status.exited_with(75) {
      attempts += 1
      if attempts > 180 {
        fail "agent-admit kept returning 75 for 30 minutes"
      }
      time.sleep(10000 * 1ms)
      continue
    }
    return Ok(Captured(...result))
  }
}

proc run_stuff_tests(
  direct: Bool,
  node: Path,
  node_image: Str,
  repo: Path,
  shadow: Path,
  stuff_copy: Path,
  original_nm: Path,
  tsrs: Path,
  tsrs_binary: Str,
  xsh: Path,
  tool: Str,
  server_binary: Path,
  test_files: List[Str],
) -> Result[Captured, Error] {
  let worker = fp"{stuff_copy}/crates/stuff-worker"
  let tmp = fp"{shadow}/stuff/.work/tmp"
  tmp.mkdir()
  let common: Map[Str] = {
    TMPDIR: f"{tmp}",
    SHADOW_STUFF_TOOL: tool,
    SHADOW_TSRS: f"{tsrs}",
    SHADOW_XSH: f"{xsh}",
    SHADOW_XTS_ROOT: f"{repo}",
    XSH_MODULE_PATH: f"{repo}",
    STUFF_SERVER_BIN: f"{server_binary}",
  }
  if direct {
    let captured = cd (worker) {
      env (common) {
        run.capture --text --timeout=600s $node --test @test_files
      }?
    }?
    return Ok(Captured(...captured))
  }
  let current = user.current()?
  let user_spec = f"{current.uid}:{current.gid}"
  let path_text = f"{xsh.parent()}:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
  var ctr_args = [
    "run",
    "--rm",
    "--network",
    "none",
    "--user",
    user_spec,
    "-e",
    "HOME=/tmp",
    "-e",
    f"TMPDIR={tmp}",
    "-e",
    f"PATH={path_text}",
    "-e",
    f"STUFF_SERVER_BIN={server_binary}",
    "-e",
    f"SHADOW_STUFF_TOOL={tool}",
    "-e",
    f"SHADOW_TSRS={tsrs}",
    "-e",
    f"SHADOW_XSH={xsh}",
    "-e",
    f"SHADOW_XTS_ROOT={repo}",
    "-e",
    f"XSH_MODULE_PATH={repo}",
    "-e",
    f"TSRS_BINARY={tsrs_binary}",
    "-v",
    f"{repo}:{repo}:ro",
    "-v",
    f"{shadow}:{shadow}:rw",
    "-v",
    f"{original_nm}:{original_nm}:ro",
  ]
  let ca = p"/etc/ssl/certs/ca-certificates.crt"
  if ca.exists() {
    ctr_args += ["-v", "/etc/ssl/certs/ca-certificates.crt:/etc/ssl/certs/ca-certificates.crt:ro"]
  }
  ctr_args += ["-w", f"{worker}", node_image, "node", "--test"]
  ctr_args += test_files
  let captured = run.capture --text --timeout=900s docker @ctr_args
  Ok(Captured(...captured))
}

guard args.len() == 4 or args.len() == 5 else {
  print "usage: xsh dev/external/shadow-builds.xsh -- NODE ESBUILD VOXL STUFF [NODE_IMAGE]"
  exit 2
}
let node = fp"{args[0]}"
let esbuild = fp"{args[1]}"
let voxl_arg = fp"{args[2]}"
let stuff_arg = fp"{args[3]}"
let node_image = if args.len() == 5 { args[4] } else { "node:26.14.0-trixie-slim" }
let repo = path.absolute(fs.cwd()?)?
let tmp = fp"{repo}/.work/tmp"

let reached = env ({TMPDIR: f"{tmp}", XSH_MODULE_PATH: "."}) {
  tmp.mkdir()

  let node_version = run.capture --text --timeout=30s $node --version
  guard node_version.status.ok and node_version.stdout.trim().starts_with("v26.") else {
    print f"shadow-builds: NODE must be Node 26, got {node_version.stdout.trim()}"
    exit 2
  }
  let esbuild_version = run.capture --text --timeout=30s $esbuild --version
  guard esbuild_version.status.ok and esbuild_version.stdout.trim() == "0.21.5" else {
    print f"shadow-builds: ESBUILD must be pinned esbuild 0.21.5, got {esbuild_version.stdout.trim()}"
    exit 2
  }
  guard voxl_arg.exists() and stuff_arg.exists() else {
    print "shadow-builds: VOXL and STUFF must be checkout directories"
    exit 2
  }
  let voxl_abs = path.absolute(voxl_arg)?
  let stuff_abs = path.absolute(stuff_arg)?
  let which_xsh = run.capture --text --timeout=30s sh -c "command -v xsh"
  guard which_xsh.status.ok and which_xsh.stdout.trim() != "" else {
    print "shadow-builds: xsh must be on PATH"
    exit 2
  }
  let xsh_path = path.absolute(fp"{which_xsh.stdout.trim()}")?
  let original_worker = fp"{stuff_abs}/crates/stuff-worker"
  let original_nm = fp"{original_worker}/node_modules"
  let tsrs = fp"{original_nm}/.bin/tsrs"
  guard tsrs.exists() and original_nm.exists() else {
    print f"shadow-builds: {tsrs} is missing; STUFF needs its installed node_modules"
    exit 2
  }

  let glibc_probe = run.capture --text --timeout=30s $node -p "process.report.getReport().header.glibcVersionRuntime ?? ''"
  let direct_node = glibc_probe.status.ok and glibc_probe.stdout.trim() != ""
  var tsrs_binary_text = ""
  if !direct_node {
    let docker_probe = run.capture --text --timeout=30s sh -c "command -v docker"
    guard docker_probe.status.ok and docker_probe.stdout.trim() != "" else {
      print "shadow-builds: this host's Node is not glibc, workerd needs a glibc container, and docker is missing"
      exit 2
    }
    let image_probe = run.capture --text --timeout=30s docker image inspect $node_image
    guard image_probe.status.ok else {
      print f"shadow-builds: local glibc Node image {node_image} is missing (workerd is glibc-only)"
      exit 2
    }
    let pnpm = fp"{original_nm}/.pnpm"
    for entry in fs.children(pnpm)? {
      let entry_name = entry.name
      if entry_name.starts_with("@tsrs+") and "-musl@" in entry_name {
        let target = entry_name.replace("@tsrs+", with: "").split("@")[0]
        let candidate = fp"{pnpm}/{entry_name}/node_modules/@tsrs/{target}/tsrs"
        if candidate.exists() {
          tsrs_binary_text = f"{candidate}"
        }
      }
    }
    guard tsrs_binary_text != "" else {
      print "shadow-builds: STUFF's node_modules has no static musl tsrs binary for the glibc test container"
      exit 2
    }
  }

  let shadow = fp"{tmp}/shadow"
  shadow.remove()
  shadow.mkdir()
  let voxl_rev_out = run.capture --text --timeout=30s git -C $voxl_abs rev-parse origin/main
  guard voxl_rev_out.status.ok else {
    print f"shadow-builds: cannot read voxl origin/main in {voxl_abs}"
    print $voxl_rev_out.stderr
    exit 1
  }
  let stuff_rev_out = run.capture --text --timeout=30s git -C $stuff_abs rev-parse origin/main
  guard stuff_rev_out.status.ok else {
    print f"shadow-builds: cannot read stuff origin/main in {stuff_abs}"
    print $stuff_rev_out.stderr
    exit 1
  }
  let voxl_rev = voxl_rev_out.stdout.trim()
  let stuff_rev = stuff_rev_out.stdout.trim()
  print f"revisions: voxl origin/main {voxl_rev}, stuff origin/main {stuff_rev}"
  fp"{shadow}/revisions.txt".write(f"voxl origin/main {voxl_rev}\nstuff origin/main {stuff_rev}\n")

  let voxl_archive = fp"{shadow}/voxl.tar"
  let voxl_arc = run.capture --text --timeout=120s git -C $voxl_abs archive --format=tar --output=$voxl_archive origin/main
  guard voxl_arc.status.ok else {
    print "shadow-builds: git archive of voxl failed"
    print $voxl_arc.stderr
    exit 1
  }
  let stuff_archive = fp"{shadow}/stuff.tar"
  let stuff_arc = run.capture --text --timeout=120s git -C $stuff_abs archive --format=tar --output=$stuff_archive origin/main
  guard stuff_arc.status.ok else {
    print "shadow-builds: git archive of stuff failed"
    print $stuff_arc.stderr
    exit 1
  }
  let voxl_copy = fp"{shadow}/voxl"
  let stuff_copy = fp"{shadow}/stuff"
  voxl_copy.mkdir()
  stuff_copy.mkdir()
  let voxl_unpack = run.capture --text --timeout=120s tar -xf $voxl_archive -C $voxl_copy
  guard voxl_unpack.status.ok else {
    print "shadow-builds: extracting voxl failed"
    print $voxl_unpack.stderr
    exit 1
  }
  let stuff_unpack = run.capture --text --timeout=120s tar -xf $stuff_archive -C $stuff_copy
  guard stuff_unpack.status.ok else {
    print "shadow-builds: extracting stuff failed"
    print $stuff_unpack.stderr
    exit 1
  }

  var rows: List[Row] = []
  let out_root = fp"{shadow}/out"
  out_root.mkdir()
  let adapter = fp"{repo}/dev/external/voxl-esbuild-adapter.xsh"
  guard adapter.exists() else {
    print f"shadow-builds: {adapter} is missing"
    exit 1
  }

  # Voxl: the exact build.rs bundling call, once with esbuild and once with the adapter.
  let voxl_incumbent_run = fp"{out_root}/voxl-incumbent"
  let voxl_xts_run = fp"{out_root}/voxl-xts"
  voxl_incumbent_run.mkdir()
  voxl_xts_run.mkdir()
  let esb_args = [
    "client=web/src/client/main.ts",
    "worker=web/src/worker.ts",
    "audio=web/src/worklets/audio.ts",
    "mic=web/src/worklets/mic.ts",
    "--bundle",
    "--format=iife",
    "--target=es2022",
    "--minify",
    "--log-level=warning",
    f"--outdir={voxl_incumbent_run}/web",
  ]
  let xts_args = [
    "client=web/src/client/main.ts",
    "worker=web/src/worker.ts",
    "audio=web/src/worklets/audio.ts",
    "mic=web/src/worklets/mic.ts",
    "--bundle",
    "--format=iife",
    "--target=es2022",
    "--minify",
    "--log-level=warning",
    f"--outdir={voxl_xts_run}/web",
  ]
  let voxl_esbuild_run = cd (voxl_copy) {
    run.capture --text --timeout=120s $esbuild @esb_args
  }?
  guard voxl_esbuild_run.status.ok else {
    print "shadow-builds: esbuild failed on the extracted voxl sources"
    print $voxl_esbuild_run.stderr
    exit 1
  }
  let voxl_adapter_run = cd (voxl_copy) {
    env ({SHADOW_XSH: f"{xsh_path}", SHADOW_XTS_ROOT: f"{repo}"}) {
      run.capture --text --timeout=120s $adapter @xts_args
    }?
  }?
  guard voxl_adapter_run.status.ok else {
    print "shadow-builds: the voxl esbuild adapter failed"
    print $voxl_adapter_run.stdout
    print $voxl_adapter_run.stderr
    exit 1
  }
  var voxl_esb_times: List[Int] = []
  var voxl_xts_times: List[Int] = []
  for iteration in range(5) {
    let esb_start = time.monotonic()?
    let esb_built = cd (voxl_copy) {
      run.capture --text --timeout=120s $esbuild @esb_args
    }?
    let esb_end = time.monotonic()?
    guard esb_built.status.ok else {
      print f"shadow-builds: esbuild run {iteration + 1} failed"
      print $esb_built.stderr
      exit 1
    }
    voxl_esb_times += [(esb_end - esb_start) / 1000000]
    let xts_start = time.monotonic()?
    let xts_built = cd (voxl_copy) {
      env ({SHADOW_XSH: f"{xsh_path}", SHADOW_XTS_ROOT: f"{repo}"}) {
        run.capture --text --timeout=120s $adapter @xts_args
      }?
    }?
    let xts_end = time.monotonic()?
    guard xts_built.status.ok else {
      print f"shadow-builds: the voxl adapter run {iteration + 1} failed"
      print $xts_built.stdout
      print $xts_built.stderr
      exit 1
    }
    voxl_xts_times += [(xts_end - xts_start) / 1000000]
  }
  let voxl_esb_summary = summarize(voxl_esb_times)?
  let voxl_xts_summary = summarize(voxl_xts_times)?
  let voxl_leave_incumbent = fp"{shadow}/voxl-incumbent"
  let voxl_leave_xts = fp"{shadow}/voxl-xts"
  voxl_leave_incumbent.mkdir()
  voxl_leave_xts.mkdir()
  let voxl_pairs = [
    VoxlPair(artifact: "client.js", incumbent: fp"{voxl_incumbent_run}/web/client.js", xts: fp"{voxl_xts_run}/web/client.js"),
    VoxlPair(artifact: "worker.js", incumbent: fp"{voxl_incumbent_run}/web/worker.js", xts: fp"{voxl_xts_run}/web/worker.js"),
    VoxlPair(artifact: "audio.js", incumbent: fp"{voxl_incumbent_run}/web/audio.js", xts: fp"{voxl_xts_run}/web/audio.js"),
    VoxlPair(artifact: "mic.js", incumbent: fp"{voxl_incumbent_run}/web/mic.js", xts: fp"{voxl_xts_run}/web/mic.js"),
  ]
  for pair in voxl_pairs {
    guard pair.incumbent.exists() and pair.xts.exists() else {
      print f"shadow-builds: {pair.artifact} was not produced by both tools"
      exit 1
    }
  }

  var voxl_test_result = "no test observes the bundle; binary not built (pkg-config x264/opus missing)"
  let x264_ok = run.capture --text --timeout=30s pkg-config --exists x264
  let opus_ok = run.capture --text --timeout=30s pkg-config --exists opus
  if x264_ok.status.ok and opus_ok.status.ok {
    let first_overlay: Map[Str] = {ESBUILD: f"{esbuild}"}
    let first_test = admitted(["cargo", "test", "--locked"], voxl_copy, first_overlay)?
    if !first_test.status.ok {
      print "voxl tests: the full cargo build failed here; the binary was not built and only the build.rs bundling call ran"
      print $first_test.stdout
      print $first_test.stderr
      voxl_test_result = "cargo test failed; binary not built"
    } else {
      let second_overlay: Map[Str] = {
        ESBUILD: f"{adapter}",
        SHADOW_XSH: f"{xsh_path}",
        SHADOW_XTS_ROOT: f"{repo}",
      }
      let second_test = admitted(["cargo", "test", "--locked"], voxl_copy, second_overlay)?
      guard second_test.status.ok else {
        print "voxl tests: cargo test --locked failed against the adapter's bundles"
        print $second_test.stdout
        print $second_test.stderr
        exit 1
      }
      print "voxl tests: cargo test --locked passed with esbuild and with the adapter (no voxl test observes the bundle contents)"
      voxl_test_result = "pass/pass (cargo test --locked; no test observes bundle contents)"
    }
  } else {
    print "voxl tests: skipped; the full cargo build cannot run here (pkg-config x264 and/or opus missing). The binary was not built; only the build.rs bundling call ran."
  }

  for pair in voxl_pairs {
    let incumbent_raw = raw_bytes(pair.incumbent)?
    let incumbent_gzip = gzip_bytes(pair.incumbent)?
    let xts_raw = raw_bytes(pair.xts)?
    let xts_gzip = gzip_bytes(pair.xts)?
    let _ = fs.copy_file(pair.incumbent, fp"{voxl_leave_incumbent}/{pair.artifact}", overwrite: true)?
    let _ = fs.copy_file(pair.xts, fp"{voxl_leave_xts}/{pair.artifact}", overwrite: true)?
    rows += [Row(
      consumer: "voxl",
      artifact: pair.artifact,
      incumbent_raw:,
      incumbent_gzip:,
      xts_raw:,
      xts_gzip:,
      incumbent_ms: voxl_esb_summary.median,
      xts_ms: voxl_xts_summary.median,
      test: voxl_test_result,
    )]
  }

  let client_xts = fp"{voxl_xts_run}/web/client.js"
  let intact_client = client_xts.read_text()?
  let corrupted_client = intact_client.replace("function el(id)", with: "function el2(id)")
  guard corrupted_client != intact_client else {
    print "negative control: the XTS client bundle does not contain function el(id)"
    exit 1
  }
  let corrupted_voxl = fp"{shadow}/corrupted-voxl-client.js"
  corrupted_voxl.write(corrupted_client)
  let intact_trace = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $client_xts
  let corrupted_trace = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $corrupted_voxl
  guard intact_trace.status.ok and corrupted_trace.status.ok and intact_trace.stdout != corrupted_trace.stdout else {
    print "negative control: the trace harness does not distinguish the corrupted XTS client bundle"
    print $intact_trace.stderr
    print $corrupted_trace.stderr
    exit 1
  }
  print "voxl negative control: no voxl test observes the client bundle; the trace harness distinguishes a changed client bundle"

  # Stuff: the Worker node_modules overlay, generated wasm glue and per-file emits.
  let stuff_worker = fp"{stuff_copy}/crates/stuff-worker"
  let copy_nm = fp"{stuff_worker}/node_modules"
  copy_nm.mkdir()
  for entry in fs.children(original_nm)? {
    continue when entry.name == ".bin"
    fp"{copy_nm}/{entry.name}".symlink(to: fp"{original_nm}/{entry.name}")
  }
  let copy_bin = fp"{copy_nm}/.bin"
  copy_bin.mkdir()
  for entry in fs.children(fp"{original_nm}/.bin")? {
    continue when entry.name == "tsrs"
    fp"{copy_bin}/{entry.name}".symlink(to: fp"{original_nm}/.bin/{entry.name}")
  }
  fp"{copy_bin}/tsrs".symlink(to: fp"{repo}/dev/external/stuff-tsrs-adapter.xsh")

  let copy_wasm = fp"{stuff_worker}/build/wasm"
  copy_wasm.mkdir()
  let original_wasm = fp"{original_worker}/build/wasm"
  if fp"{original_wasm}/stuff_worker.js".exists() and fp"{original_wasm}/stuff_worker_bg.wasm".exists() {
    for entry in fs.children(original_wasm)? {
      if entry.kind == "file" {
        let _ = fs.copy_file(
          fp"{original_wasm}/{entry.name}",
          fp"{copy_wasm}/{entry.name}",
          overwrite: true,
        )?
      }
    }
  } else {
    print "stuff: build/wasm is absent from STUFF; building it in the copy with scripts/build-wasm.sh"
    let built_wasm = admitted(["sh", "scripts/build-wasm.sh"], stuff_worker, {})?
    guard built_wasm.status.ok and fp"{copy_wasm}/stuff_worker.js".exists() and fp"{copy_wasm}/stuff_worker_bg.wasm".exists() else {
      print "shadow-builds: building stuff build/wasm in the copy failed"
      print $built_wasm.stdout
      print $built_wasm.stderr
      exit 1
    }
  }

  let config_run = run.capture --text --timeout=30s jaq -c --argjson modules $worker_manifest_modules $worker_config_filter fp"{stuff_worker}/orange.jsonc"
  guard config_run.status.ok else {
    print "shadow-builds: jaq could not render stuff's worker.config.json"
    print $config_run.stderr
    exit 1
  }
  let config_text = config_run.stdout.trim()

  let reg_inc = fp"{out_root}/registry-incumbent"
  let reg_xts = fp"{out_root}/registry-xts"
  let fail_inc = fp"{out_root}/failover-incumbent"
  let fail_xts = fp"{out_root}/failover-xts"
  reg_inc.mkdir()
  reg_xts.mkdir()
  fail_inc.mkdir()
  fail_xts.mkdir()

  let reg_inc_warm = cd (stuff_worker) {
    run.capture --text --timeout=120s $tsrs -p tsconfig.json --fast --outDir $reg_inc
  }?
  guard reg_inc_warm.status.ok else {
    print "shadow-builds: tsrs failed on the registry Worker"
    print $reg_inc_warm.stdout
    exit 1
  }
  let reg_xts_warm = cd (repo) {
    run.capture --text --timeout=120s $xsh_path src/xts.xsh -- transpile --rewriteRelativeImportExtensions $stuff_worker $reg_xts @worker_files
  }?
  guard reg_xts_warm.status.ok else {
    print "shadow-builds: xts transpile failed on the registry Worker"
    print $reg_xts_warm.stdout
    exit 1
  }
  var reg_inc_times: List[Int] = []
  var reg_xts_times: List[Int] = []
  for iteration in range(5) {
    let start = time.monotonic()?
    let built = cd (stuff_worker) {
      run.capture --text --timeout=120s $tsrs -p tsconfig.json --fast --outDir $reg_inc
    }?
    let end = time.monotonic()?
    guard built.status.ok else {
      print f"shadow-builds: tsrs registry run {iteration + 1} failed"
      print $built.stdout
      exit 1
    }
    reg_inc_times += [(end - start) / 1000000]
    let start_xts = time.monotonic()?
    let built_xts = cd (repo) {
      run.capture --text --timeout=120s $xsh_path src/xts.xsh -- transpile --rewriteRelativeImportExtensions $stuff_worker $reg_xts @worker_files
    }?
    let end_xts = time.monotonic()?
    guard built_xts.status.ok else {
      print f"shadow-builds: xts registry run {iteration + 1} failed"
      print $built_xts.stdout
      exit 1
    }
    reg_xts_times += [(end_xts - start_xts) / 1000000]
  }
  let reg_inc_summary = summarize(reg_inc_times)?
  let reg_xts_summary = summarize(reg_xts_times)?

  let fail_inc_warm = cd (stuff_worker) {
    run.capture --text --timeout=120s $tsrs @failover_build_flags --outDir $fail_inc cloudflare.ts
  }?
  guard fail_inc_warm.status.ok else {
    print "shadow-builds: tsrs failed on the failover Worker"
    print $fail_inc_warm.stdout
    exit 1
  }
  let fail_xts_warm = cd (repo) {
    run.capture --text --timeout=120s $xsh_path src/xts.xsh -- transpile --rewriteRelativeImportExtensions $stuff_worker $fail_xts cloudflare.ts @worker_files
  }?
  guard fail_xts_warm.status.ok else {
    print "shadow-builds: xts transpile failed on the failover Worker"
    print $fail_xts_warm.stdout
    exit 1
  }
  var fail_inc_times: List[Int] = []
  var fail_xts_times: List[Int] = []
  for iteration in range(5) {
    let start = time.monotonic()?
    let built = cd (stuff_worker) {
      run.capture --text --timeout=120s $tsrs @failover_build_flags --outDir $fail_inc cloudflare.ts
    }?
    let end = time.monotonic()?
    guard built.status.ok else {
      print f"shadow-builds: tsrs failover run {iteration + 1} failed"
      print $built.stdout
      exit 1
    }
    fail_inc_times += [(end - start) / 1000000]
    let start_xts = time.monotonic()?
    let built_xts = cd (repo) {
      run.capture --text --timeout=120s $xsh_path src/xts.xsh -- transpile --rewriteRelativeImportExtensions $stuff_worker $fail_xts cloudflare.ts @worker_files
    }?
    let end_xts = time.monotonic()?
    guard built_xts.status.ok else {
      print f"shadow-builds: xts failover run {iteration + 1} failed"
      print $built_xts.stdout
      exit 1
    }
    fail_xts_times += [(end_xts - start_xts) / 1000000]
  }
  let fail_inc_summary = summarize(fail_inc_times)?
  let fail_xts_summary = summarize(fail_xts_times)?

  let layouts = fp"{shadow}/layouts"
  layouts.mkdir()
  let layout_inc_reg = fp"{layouts}/incumbent-orange-default"
  let layout_xts_reg = fp"{layouts}/xts-orange-default"
  let layout_inc_fail = fp"{layouts}/incumbent-failover"
  let layout_xts_fail = fp"{layouts}/xts-failover"
  stage_registry(reg_inc, layout_inc_reg, stuff_worker, config_text, worker_files)
  stage_registry(reg_xts, layout_xts_reg, stuff_worker, config_text, worker_files)
  stage_failover(fail_inc, layout_inc_fail, failover_files)
  stage_failover(fail_xts, layout_xts_fail, failover_files)

  let server_binary = fp"{stuff_copy}/target/debug/stuff-server"
  let cargo_probe = run.capture --text --timeout=30s sh -c "command -v cargo"
  guard cargo_probe.status.ok else {
    print "shadow-builds: cargo is missing; the native server parity test cannot build stuff-server"
    exit 1
  }
  let server_build = admitted(["cargo", "build", "--locked", "-p", "stuff-server"], stuff_copy, {})?
  guard server_build.status.ok and server_binary.exists() else {
    print "shadow-builds: cargo build --locked -p stuff-server failed"
    print $server_build.stdout
    print $server_build.stderr
    exit 1
  }

  let test_files = [
    "test/runtime.test.mjs",
    "test/body-lifecycle.test.mjs",
    "test/render-cache.test.mjs",
    "test/failover.test.mjs",
    "test/failover-decision.test.mjs",
  ]
  install_registry_layout(layout_inc_reg, stuff_worker)
  let incumbent_tests = run_stuff_tests(
    direct_node,
    node,
    node_image,
    repo,
    shadow,
    stuff_copy,
    original_nm,
    tsrs,
    tsrs_binary_text,
    xsh_path,
    "incumbent",
    server_binary,
    test_files,
  )?
  guard incumbent_tests.status.ok else {
    print "shadow-builds: stuff's own tests fail against the incumbent tsrs build"
    print $incumbent_tests.stdout
    print $incumbent_tests.stderr
    exit 1
  }
  print "stuff tests: 5 node --test files pass against the incumbent tsrs build"
  install_registry_layout(layout_xts_reg, stuff_worker)
  let xts_tests = run_stuff_tests(
    direct_node,
    node,
    node_image,
    repo,
    shadow,
    stuff_copy,
    original_nm,
    tsrs,
    tsrs_binary_text,
    xsh_path,
    "xts",
    server_binary,
    test_files,
  )?
  guard xts_tests.status.ok else {
    print "shadow-builds: stuff's own tests fail against the XTS emit"
    print $xts_tests.stdout
    print $xts_tests.stderr
    exit 1
  }
  print "stuff tests: 5 node --test files pass against the XTS emit"

  let xts_entry = fp"{reg_xts}/entry.js"
  let intact_entry = xts_entry.read_text()?
  let corrupted_entry = intact_entry.replace(
    "if (plan.status === 304 || plan.status === 416) {",
    with: "if (plan.status === 305 || plan.status === 416) {",
  )
  guard corrupted_entry != intact_entry else {
    print "negative control: the XTS registry entry does not contain the 304 status test"
    exit 1
  }
  let staged_entry = fp"{stuff_worker}/build/orange/workers/default/bundle/entry.js"
  staged_entry.write(corrupted_entry)
  let control_tests = run_stuff_tests(
    direct_node,
    node,
    node_image,
    repo,
    shadow,
    stuff_copy,
    original_nm,
    tsrs,
    tsrs_binary_text,
    xsh_path,
    "xts",
    server_binary,
    ["test/body-lifecycle.test.mjs"],
  )?
  staged_entry.write(intact_entry)
  guard !control_tests.status.ok else {
    print "negative control: corrupting the XTS 304 test still passed stuff's own body-lifecycle test"
    exit 1
  }
  print "stuff negative control: corrupting the XTS 304 test fails stuff's own body-lifecycle test"

  let stuff_test_result = "pass/pass (5 node --test files)"
  for name in worker_files {
    let js = name.replace(".ts", with: ".js")
    let inc_file = fp"{reg_inc}/{js}"
    let xts_file = fp"{reg_xts}/{js}"
    guard inc_file.exists() and xts_file.exists() else {
      print f"shadow-builds: {js} was not produced by both tools for the registry Worker"
      exit 1
    }
    rows += [Row(
      consumer: "stuff-registry",
      artifact: js,
      incumbent_raw: raw_bytes(inc_file)?,
      incumbent_gzip: gzip_bytes(inc_file)?,
      xts_raw: raw_bytes(xts_file)?,
      xts_gzip: gzip_bytes(xts_file)?,
      incumbent_ms: reg_inc_summary.median,
      xts_ms: reg_xts_summary.median,
      test: stuff_test_result,
    )]
  }
  for name in failover_files {
    let js = name.replace(".ts", with: ".js")
    let inc_file = fp"{fail_inc}/{js}"
    let xts_file = fp"{fail_xts}/{js}"
    guard inc_file.exists() and xts_file.exists() else {
      print f"shadow-builds: {js} was not produced by both tools for the failover Worker"
      exit 1
    }
    rows += [Row(
      consumer: "stuff-failover",
      artifact: js,
      incumbent_raw: raw_bytes(inc_file)?,
      incumbent_gzip: gzip_bytes(inc_file)?,
      xts_raw: raw_bytes(xts_file)?,
      xts_gzip: gzip_bytes(xts_file)?,
      incumbent_ms: fail_inc_summary.median,
      xts_ms: fail_xts_summary.median,
      test: stuff_test_result,
    )]
  }

  print "consumer | artifact | incumbent_raw | incumbent_gzip | xts_raw | xts_gzip | incumbent_median_ms | xts_median_ms | test"
  for row in rows {
    print f"{row.consumer} | {row.artifact} | {row.incumbent_raw} | {row.incumbent_gzip} | {row.xts_raw} | {row.xts_gzip} | {row.incumbent_ms} | {row.xts_ms} | {row.test}"
  }
  print "build ranges (5 alternating warm runs each):"
  print f"voxl bundles: esbuild median {voxl_esb_summary.median} ms range {voxl_esb_summary.min}-{voxl_esb_summary.max}, adapter median {voxl_xts_summary.median} ms range {voxl_xts_summary.min}-{voxl_xts_summary.max}"
  print f"stuff registry Worker: tsrs median {reg_inc_summary.median} ms range {reg_inc_summary.min}-{reg_inc_summary.max}, xts median {reg_xts_summary.median} ms range {reg_xts_summary.min}-{reg_xts_summary.max}"
  print f"stuff failover Worker: tsrs median {fail_inc_summary.median} ms range {fail_inc_summary.min}-{fail_inc_summary.max}, xts median {fail_xts_summary.median} ms range {fail_xts_summary.min}-{fail_xts_summary.max}"
  print "source maps: tsrs emits .js.map files; XTS emits none, so the size columns compare emitted JavaScript only"
  0
}?

exit reached
