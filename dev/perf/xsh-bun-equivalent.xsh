##! Equivalent-work Bun 1.5.0 vs XTS benchmark (pinned, reproducible).
##!
##! Compares XTS against Bun 1.5.0 on matched work for the ten Bun-comparable consumer rows of
##! dev/perf/consumers.xsh. Run from the repository root with the XSH pair in .work/tools and
##! the Bun 1.5.0 binary passed with --bun:
##!
##!   xsh dev/perf/xsh-bun-equivalent.xsh --bun PATH [--only cold,warm,startup]
##!       [--rows id,...] [--rounds 3] [--warmups 1] [--rev SHA] [--xsh PATH] [--xsht PATH]
##!       [--json PATH]
##!
##! Sections:
##!   cold     XTS with XSH_PREPARED_CACHE=off: median process wall per row over --rounds runs.
##!            Each XTS step is a fresh process; a multi-step row sums its steps.
##!   warm     XTS with a warm prepared cache: xsh creates the cache directory itself (0700),
##!            one warmup run populates it, then --rounds runs with XSH_PREPARED_CACHE_RECEIPT
##!            confirm hits; `xsht runtime-stats` records execution allocations for the same steps.
##!   startup  `bun build --no-bundle` on an empty file: median process wall per invocation.
##!   Bun      every row runs Bun once per invocation (startup included): --rounds runs, median.
##!            Bun has no prepared cache, so its cold and warm numbers are the same process wall.
##!
##! For every row the report records input pins, XTS and Bun walls, XTS and Bun output artifacts
##! (names, bytes, sha256), execution allocations, the Bun/XTS ratio, the gap to the 0.80 target
##! and the ladder target from the Milestone-2 baseline (docs/roadmap.md, 3e8fd5df).
##! See dev/perf/xsh-bun-equivalent.md for the pairing rules, pins and report format.

type Stage = {from: Str, to: Str}
type Pin = {name: Str, bytes: Int, sha256: Str}
type Artifact = {name: Str, bytes: Int, sha256: Str}
type Timed = {ms: Int, exit: Int, stdout: Bytes, stderr: Bytes}
type Chain = {ms: Int, exit: Int, stdout_text: Str, stderr_text: Str}
type Host = {hostname: Str, sysname: Str, machine: Str, release: Str, load_one: Float, load_five: Float, load_fifteen: Float}
type ExecStats = {allocs: Int, bytes: Int, ms: Int}
type StatsExec = {alloc_count: Int, alloc_bytes: Int}
type StatsWall = {execution_exclusive: Int, run_inclusive: Int}
type StatsDoc = {status: Int, execution: StatsExec, wall_time_ns: StatsWall}
type Startup = {rounds: Int, walls_ms: List[Int], median_ms: Int}

type RowSpec = {
  row: Str,
  kind: Str,
  pairing: Str,
  requires: List[Str],
  inputs: List[Str],
  stage: List[Stage],
  xts_steps: List[List[Str]],
  bun_cwd: Str,
  bun_steps: List[List[Str]],
  baseline_warm_ms: Int,
  target_ms: Int?,
  target_class: Str,
  note: Str,
}

type RowResult = {
  row: Str,
  kind: Str,
  pairing: Str,
  inputs: List[Pin],
  xts_cold_ms: Int?,
  xts_cold_walls_ms: List[Int],
  xts_warm_ms: Int?,
  xts_warm_walls_ms: List[Int],
  xts_warm_hit: Bool?,
  xts_exec_allocs: Int?,
  xts_exec_bytes: Int?,
  xts_exec_ms: Int?,
  bun_ms: Int?,
  bun_walls_ms: List[Int],
  bun_over_xts_warm_permille: Int?,
  gap_to_0_80_x100: Int?,
  baseline_warm_ms: Int,
  target_ms: Int?,
  target_class: Str,
  target_met: Bool?,
  xts_stdout_sha256: Str,
  xts_stdout_bytes: Int,
  bun_stdout_sha256: Str,
  bun_stdout_bytes: Int,
  xts_artifacts: List[Artifact],
  bun_artifacts: List[Artifact],
  artifacts_identical: Bool,
  skipped: Bool,
  note: Str,
}

type Report = {
  tool: Str,
  version: Int,
  platform: Str,
  authoritative: Bool,
  xsh: Str,
  xsht: Str,
  bun: Str,
  bun_sha256: Str,
  bun_bytes: Int,
  xts_rev: Str,
  rounds: Int,
  warmups: Int,
  host_before: Host,
  host_after: Host,
  pins: List[Pin],
  startup: Startup?,
  rows: List[RowResult],
  notes: List[Str],
}

const TOOL_VERSION = 1
const usage = "usage: xsh dev/perf/xsh-bun-equivalent.xsh --bun PATH [--only cold,warm,startup] [--rows id,...] [--rounds N] [--warmups N] [--rev SHA] [--xsh PATH] [--xsht PATH] [--json PATH]"
const work_root = ".work/tmp/xsh-bun-equivalent"
const driver_path = "dev/perf/xsh-bun-equivalent.xsh"
const xsh_default = ".work/tools/xsh"
const xsht_default = ".work/tools/xsht"

const mitt_src = ["tests/external/mitt/src/index.ts"]
const mitt_transpile = ["tests/external/mitt/src/index.ts", "tests/external/mitt/test/index_test.ts", "tests/external/mitt/test/test-types-compilation.ts"]
const tinyspy_src = ["tests/external/tinyspy/src/constants.ts", "tests/external/tinyspy/src/index.ts", "tests/external/tinyspy/src/internal.ts", "tests/external/tinyspy/src/restoreAll.ts", "tests/external/tinyspy/src/spy.ts", "tests/external/tinyspy/src/spyOn.ts", "tests/external/tinyspy/src/utils.ts"]
const tinyspy_transpile = [@tinyspy_src, "tests/external/tinyspy/test/class.test.ts", "tests/external/tinyspy/test/index.test.ts", "tests/external/tinyspy/test/mod/mod.test.ts", "tests/external/tinyspy/test/mod/mod.ts", "tests/external/tinyspy/test/mod/other.ts"]
const tinyspy_stage = [
  Stage(from: "tests/external/tinyspy/src/constants.ts", to: "{stagedir}/emit-tinyspy/constants.ts"),
  Stage(from: "tests/external/tinyspy/src/index.ts", to: "{stagedir}/emit-tinyspy/main.ts"),
  Stage(from: "tests/external/tinyspy/src/internal.ts", to: "{stagedir}/emit-tinyspy/internal.ts"),
  Stage(from: "tests/external/tinyspy/src/restoreAll.ts", to: "{stagedir}/emit-tinyspy/restoreAll.ts"),
  Stage(from: "tests/external/tinyspy/src/spy.ts", to: "{stagedir}/emit-tinyspy/spy.ts"),
  Stage(from: "tests/external/tinyspy/src/spyOn.ts", to: "{stagedir}/emit-tinyspy/spyOn.ts"),
  Stage(from: "tests/external/tinyspy/src/utils.ts", to: "{stagedir}/emit-tinyspy/utils.ts"),
]

proc median(values: List[Int]) -> Int {
  let sorted = values |> sort |> collect()
  sorted[sorted.len() / 2]
}

proc host_state() -> Result[Host, Error] {
  let load = unix.load_average()?
  let uname = system.uname()?
  let hostname = system.hostname()?
  Ok(Host(
    hostname:,
    sysname: uname.sysname,
    machine: uname.machine,
    release: uname.release,
    load_one: load.one,
    load_five: load.five,
    load_fifteen: load.fifteen,
  ))
}

proc file_sha(path: Path) -> Str {
  if let Ok(digest) = hash.sha256(path) { return digest.hex() }
  "missing"
}

proc file_bytes(path: Path) -> Int {
  if let Ok(data) = path.read_bytes() { return data.len() }
  0
}

proc pin_tree(input: Str) -> Result[List[Pin], Error] {
  let path = fp"{input}"
  return Err(error.failure(f"missing pin input {input}")) unless path.exists()
  if path.is_dir() ?? false {
    let files = path.glob("**/*")?
    let items = collect {
      for file in files {
        if file.is_file() ?? false {
          let rel = file.strip_prefix(path)?
          yield Pin(name: f"{input}/{rel}", bytes: file_bytes(file), sha256: file_sha(file))
        }
      }
    }
    return Ok(items |> sort-by .name)
  }
  Ok([Pin(name: input, bytes: file_bytes(path), sha256: file_sha(path))])
}

proc version_of(env: List[Str], path: Str) -> Result[Str, Error] {
  let command = [@env, path, "--version"]
  let captured = run.capture --bytes --timeout=60s @command
  var exit = -1
  if let Ok(value) = captured.status.exit_code() { exit = value }
  if exit != 0 {
    return Err(error.failure(f"{path} --version exited {exit}: {(captured.stderr as Str).trim()}"))
  }
  Ok((captured.stdout as Str).trim())
}

proc timed_here(command: List[Str]) -> Result[Timed, Error] {
  let started = time.monotonic()?
  let captured = run.capture --bytes --timeout=600s @command
  let elapsed = time.monotonic()? - started
  var exit = -1
  if let Ok(value) = captured.status.exit_code() { exit = value }
  Ok(Timed(ms: elapsed / 1000000, exit:, stdout: captured.stdout, stderr: captured.stderr))
}

proc timed_in(directory: Path, command: List[Str]) -> Result[Timed, Error] {
  let started = time.monotonic()?
  let captured = cd (directory) { run.capture --bytes --timeout=600s @command }
  let elapsed = time.monotonic()? - started
  var exit = -1
  if let Ok(value) = captured.status.exit_code() { exit = value }
  Ok(Timed(ms: elapsed / 1000000, exit:, stdout: captured.stdout, stderr: captured.stderr))
}

# Substitute the per-row output, stage and work placeholders in one argument.
proc expand(arg: Str, work: Str, stage_root: Str, xts_out: Str, bun_out: Str) -> Str {
  arg.replace("{rootdir}", with: work).replace("{stagedir}", with: stage_root).replace("{xtsdir}", with: xts_out).replace("{bundir}", with: bun_out)
}

# Run one XTS step chain: each step is `xsh src/xts.xsh -- <args>` under `env`; returns the summed wall.
proc xts_step(env: List[Str], xsh: Str, steps: List[List[Str]], work: Str, stage_root: Str, xts_out: Str, bun_out: Str) -> Result[Chain, Error] {
  var total = 0
  var text = ""
  for step in steps {
    let argv: List[Str] = collect {
      yield xsh
      yield "src/xts.xsh"
      yield "--"
      for item in step { yield expand(item, work, stage_root, xts_out, bun_out) }
    }
    let timed = timed_here([@env, @argv])?
    total += timed.ms
    text += timed.stdout as Str
    if timed.exit != 0 {
      return Err(error.failure(f"xts step failed (exit {timed.exit}): {step.join(" ")}: {(timed.stderr as Str).trim()}"))
    }
  }
  Ok(Chain(ms: total, exit: 0, stdout_text: text, stderr_text: ""))
}

proc bun_step(bun: Str, cwd: Path, steps: List[List[Str]], work: Str, stage_root: Str, xts_out: Str, bun_out: Str) -> Result[Chain, Error] {
  var total = 0
  var text = ""
  for step in steps {
    let argv: List[Str] = collect {
      yield bun
      yield "build"
      for item in step { yield expand(item, work, stage_root, xts_out, bun_out) }
    }
    let timed = timed_in(cwd, argv)?
    total += timed.ms
    text += timed.stdout as Str
    if timed.exit != 0 {
      return Err(error.failure(f"bun step failed (exit {timed.exit}): {step.join(" ")}: {(timed.stderr as Str).trim()}"))
    }
  }
  Ok(Chain(ms: total, exit: 0, stdout_text: text, stderr_text: ""))
}

proc artifact_list(root: Path) -> Result[List[Artifact], Error] {
  guard root.exists() else { return Ok([]) }
  let files = root.glob("**/*")?
  let items = collect {
    for file in files {
      if file.is_file() ?? false {
        let rel = file.strip_prefix(root)?
        yield Artifact(name: f"{rel}", bytes: file_bytes(file), sha256: file_sha(file))
      }
    }
  }
  Ok(items |> sort-by .name)
}

proc artifacts_identical(a: List[Artifact], b: List[Artifact]) -> Bool {
  return false unless a.len() == b.len()
  for item in a {
    var found = false
    for other in b {
      if other.name == item.name and other.sha256 == item.sha256 and other.bytes == item.bytes { found = true }
    }
    return false unless found
  }
  true
}

# Sum execution allocations and wall over the row's steps under a warm prepared cache.
proc exec_stats(env: List[Str], xsht: Str, work: Str, row: Str, steps: List[List[Str]], stage_root: Str, xts_out: Str, bun_out: Str) -> Result[ExecStats, Error] {
  var allocs = 0
  var bytes = 0
  var ms = 0
  var index = 0
  for step in steps {
    let report = fp"{work}/stats/{row}-{index}.json"
    let argv: List[Str] = collect {
      yield xsht
      yield "runtime-stats"
      yield "--json"
      yield f"{report}"
      yield "src/xts.xsh"
      yield "--"
      for item in step { yield expand(item, work, stage_root, xts_out, bun_out) }
    }
    let timed = timed_here([@env, @argv])?
    if timed.exit != 0 {
      return Err(error.failure(f"runtime-stats failed (exit {timed.exit}) for {row}: {(timed.stderr as Str).trim()}"))
    }
    let decoded = json.decode(report.read_text()?)?.require(StatsDoc)?
    guard decoded.status == 0 else { return Err(error.failure(f"runtime-stats status {decoded.status} for {row} step {index}")) }
    allocs += decoded.execution.alloc_count
    bytes += decoded.execution.alloc_bytes
    ms += decoded.wall_time_ns.execution_exclusive / 1000000
    index += 1
  }
  Ok(ExecStats(allocs:, bytes:, ms:))
}

const rows = [
  RowSpec(
    row: "xts-emit-project", kind: "emit",
    pairing: "XTS `emit tests/project` (stdout JSON per file: code, source map, sha256) vs `bun build --no-bundle` on the project's two .ts files (per-file JS)",
    requires: [], inputs: ["tests/project/main.ts", "tests/project/lib.ts"], stage: [],
    xts_steps: [["emit", "tests/project"]],
    bun_cwd: ".",
    bun_steps: [["--no-bundle", "tests/project/main.ts", "tests/project/lib.ts", "--outdir", "{bundir}"]],
    baseline_warm_ms: 112, target_ms: 50, target_class: "emit",
    note: "XTS emit prints JSON lines to stdout and writes no files; Bun writes main.js and lib.js",
  ),
  RowSpec(
    row: "xts-emit-mitt", kind: "emit",
    pairing: "XTS `emit <staged mit>/main.ts` (stdout JSON) vs `bun build --no-bundle main.ts --outdir` (main.js)",
    requires: [], inputs: mitt_src,
    stage: [Stage(from: "tests/external/mitt/src/index.ts", to: "{stagedir}/emit-mitt/main.ts")],
    xts_steps: [["emit", "{stagedir}/emit-mitt"]],
    bun_cwd: ".",
    bun_steps: [["--no-bundle", "{stagedir}/emit-mitt/main.ts", "--outdir", "{bundir}"]],
    baseline_warm_ms: 150, target_ms: 50, target_class: "emit",
    note: "mitt emit target is the emit tier (<=50 ms); the mitt tier (<=200 ms) is met at <=50",
  ),
  RowSpec(
    row: "xts-transpile-mitt", kind: "transpile",
    pairing: "XTS `transpile tests/external/mitt <out> src/index.ts test/index_test.ts test/test-types-compilation.ts` vs `bun build --no-bundle src/index.ts test/index_test.ts test/test-types-compilation.ts --outdir` from tests/external/mitt (per-file JS, same relative names)",
    requires: [], inputs: mitt_transpile, stage: [],
    xts_steps: [["transpile", "tests/external/mitt", "{xtsdir}", "src/index.ts", "test/index_test.ts", "test/test-types-compilation.ts"]],
    bun_cwd: "tests/external/mitt",
    bun_steps: [["--no-bundle", "src/index.ts", "test/index_test.ts", "test/test-types-compilation.ts", "--outdir", "{bundir}"]],
    baseline_warm_ms: 251, target_ms: 200, target_class: "mitt",
    note: "same output names; contents differ by design (XTS emit vs Bun transpile format)",
  ),
  RowSpec(
    row: "xts-bundle-mitt", kind: "bundle",
    pairing: "XTS `bundle-library tests/external/mitt src/index.ts <out>/mitt.mjs` (ESM) vs `bun build src/index.ts --format=esm --target=node --outfile mitt.mjs` (default bundle)",
    requires: [], inputs: mitt_src, stage: [],
    xts_steps: [["bundle-library", "tests/external/mitt", "src/index.ts", "{xtsdir}/mitt.mjs"]],
    bun_cwd: ".",
    bun_steps: [["tests/external/mitt/src/index.ts", "--format=esm", "--target=node", "--outfile", "{bundir}/mitt.mjs"]],
    baseline_warm_ms: 155, target_ms: 200, target_class: "mitt",
    note: "both write one .mjs bundle; bundling strategy differs by design",
  ),
  RowSpec(
    row: "xts-emit-tinyspy", kind: "emit",
    pairing: "XTS `emit <staged tinyspy>/` (stdout JSON; index.ts staged as main.ts) vs `bun build --no-bundle` on the seven staged files (per-file JS)",
    requires: [], inputs: tinyspy_src, stage: tinyspy_stage,
    xts_steps: [["emit", "{stagedir}/emit-tinyspy"]],
    bun_cwd: ".",
    bun_steps: [["--no-bundle", "{stagedir}/emit-tinyspy/constants.ts", "{stagedir}/emit-tinyspy/main.ts", "{stagedir}/emit-tinyspy/internal.ts", "{stagedir}/emit-tinyspy/restoreAll.ts", "{stagedir}/emit-tinyspy/spy.ts", "{stagedir}/emit-tinyspy/spyOn.ts", "{stagedir}/emit-tinyspy/utils.ts", "--outdir", "{bundir}"]],
    baseline_warm_ms: 298, target_ms: 100, target_class: "tinyspy emit",
    note: "XTS writes no files (emit prints JSON); Bun writes constants.js main.js internal.js restoreAll.js spy.js spyOn.js utils.js",
  ),
  RowSpec(
    row: "xts-transpile-tinyspy", kind: "transpile",
    pairing: "XTS `transpile tests/external/tinyspy <out> <7 src + 5 test files>` vs `bun build --no-bundle <same twelve files> --outdir` from tests/external/tinyspy (per-file JS, same relative names)",
    requires: [], inputs: tinyspy_transpile, stage: [],
    xts_steps: [["transpile", "tests/external/tinyspy", "{xtsdir}", "src/constants.ts", "src/index.ts", "src/internal.ts", "src/restoreAll.ts", "src/spy.ts", "src/spyOn.ts", "src/utils.ts", "test/class.test.ts", "test/index.test.ts", "test/mod/mod.test.ts", "test/mod/mod.ts", "test/mod/other.ts"]],
    bun_cwd: "tests/external/tinyspy",
    bun_steps: [["--no-bundle", "src/constants.ts", "src/index.ts", "src/internal.ts", "src/restoreAll.ts", "src/spy.ts", "src/spyOn.ts", "src/utils.ts", "test/class.test.ts", "test/index.test.ts", "test/mod/mod.test.ts", "test/mod/mod.ts", "test/mod/other.ts", "--outdir", "{bundir}"]],
    baseline_warm_ms: 725, target_ms: null, target_class: "unset (report gap only)",
    note: "ladder target for this row is not set yet",
  ),
  RowSpec(
    row: "xts-bundle-tinyspy", kind: "bundle",
    pairing: "XTS `bundle-library tests/external/tinyspy src/index.ts <out>/tinyspy.mjs` (ESM) vs `bun build src/index.ts --format=esm --target=node --outfile tinyspy.mjs` (default bundle)",
    requires: [], inputs: tinyspy_src, stage: [],
    xts_steps: [["bundle-library", "tests/external/tinyspy", "src/index.ts", "{xtsdir}/tinyspy.mjs"]],
    bun_cwd: ".",
    bun_steps: [["tests/external/tinyspy/src/index.ts", "--format=esm", "--target=node", "--outfile", "{bundir}/tinyspy.mjs"]],
    baseline_warm_ms: 307, target_ms: null, target_class: "unset (report gap only)",
    note: "ladder target for this row is not set yet",
  ),
  RowSpec(
    row: "stuff-dashboard-transpile", kind: "transpile",
    pairing: "XTS `transpile --script ../stuff/repomod/dependencies/assets <out> app.ts search.ts weight.ts atlas.ts` vs `bun build --no-bundle` on the same four files from that directory (per-file JS, same names)",
    requires: ["../stuff/repomod/dependencies/assets/app.ts"], inputs: ["../stuff/repomod/dependencies/assets/app.ts", "../stuff/repomod/dependencies/assets/search.ts", "../stuff/repomod/dependencies/assets/weight.ts", "../stuff/repomod/dependencies/assets/atlas.ts"], stage: [],
    xts_steps: [["transpile", "--script", "../stuff/repomod/dependencies/assets", "{xtsdir}", "app.ts", "search.ts", "weight.ts", "atlas.ts"]],
    bun_cwd: "../stuff/repomod/dependencies/assets",
    bun_steps: [["--no-bundle", "app.ts", "search.ts", "weight.ts", "atlas.ts", "--outdir", "{bundir}"]],
    baseline_warm_ms: 1361, target_ms: null, target_class: "unset (report gap only)",
    note: "sibling ../stuff pinned at commit 43c9b4a2; `bun build` default bundle on the same files was 4 ms in the round-53 run",
  ),
  RowSpec(
    row: "stuff-worker-transpile", kind: "transpile",
    pairing: "XTS `transpile --rewriteRelativeImportExtensions ../stuff/crates/stuff-worker <out> entry.ts src/{coordinator,gateway,runtime-types,s3,sigv4,telemetry}.ts` vs `bun build --no-bundle` on the same seven files from that directory (per-file JS, same names)",
    requires: ["../stuff/crates/stuff-worker/entry.ts"], inputs: ["../stuff/crates/stuff-worker/entry.ts", "../stuff/crates/stuff-worker/src/coordinator.ts", "../stuff/crates/stuff-worker/src/gateway.ts", "../stuff/crates/stuff-worker/src/runtime-types.ts", "../stuff/crates/stuff-worker/src/s3.ts", "../stuff/crates/stuff-worker/src/sigv4.ts", "../stuff/crates/stuff-worker/src/telemetry.ts"], stage: [],
    xts_steps: [["transpile", "--rewriteRelativeImportExtensions", "../stuff/crates/stuff-worker", "{xtsdir}", "entry.ts", "src/coordinator.ts", "src/gateway.ts", "src/runtime-types.ts", "src/s3.ts", "src/sigv4.ts", "src/telemetry.ts"]],
    bun_cwd: "../stuff/crates/stuff-worker",
    bun_steps: [["--no-bundle", "entry.ts", "src/coordinator.ts", "src/gateway.ts", "src/runtime-types.ts", "src/s3.ts", "src/sigv4.ts", "src/telemetry.ts", "--outdir", "{bundir}"]],
    baseline_warm_ms: 1425, target_ms: null, target_class: "unset (report gap only)",
    note: "sibling ../stuff pinned at commit 43c9b4a2; `bun build` default bundle is not runnable on this subset (entry.ts imports ../vendor/stats-producer and ./build/wasm)",
  ),
  RowSpec(
    row: "voxl-bundles", kind: "bundle",
    pairing: "XTS `bundle-library --iife ../voxl/web/src <entry> <out>` four times vs `bun build <entry> --format=iife --target=browser --outfile <out>` four times from ../voxl/web/src (exact commands of dev/external/voxl-web.xsh); both run four processes",
    requires: ["../voxl/web/src/client/main.ts"], inputs: ["../voxl/web/src"], stage: [],
    xts_steps: [
      ["bundle-library", "--iife", "../voxl/web/src", "client/main.ts", "{xtsdir}/client.js"],
      ["bundle-library", "--iife", "../voxl/web/src", "worker.ts", "{xtsdir}/worker.js"],
      ["bundle-library", "--iife", "../voxl/web/src", "worklets/audio.ts", "{xtsdir}/audio.js"],
      ["bundle-library", "--iife", "../voxl/web/src", "worklets/mic.ts", "{xtsdir}/mic.js"],
    ],
    bun_cwd: "../voxl/web/src",
    bun_steps: [
      ["client/main.ts", "--format=iife", "--target=browser", "--outfile", "{bundir}/client.js"],
      ["worker.ts", "--format=iife", "--target=browser", "--outfile", "{bundir}/worker.js"],
      ["worklets/audio.ts", "--format=iife", "--target=browser", "--outfile", "{bundir}/audio.js"],
      ["worklets/mic.ts", "--format=iife", "--target=browser", "--outfile", "{bundir}/mic.js"],
    ],
    baseline_warm_ms: 1893, target_ms: 500, target_class: "voxl",
    note: "sibling ../voxl/web/src must exist; each side runs four separate processes",
  ),
]

var bun_arg = ""
var xsh_arg = xsh_default
var xsht_arg = xsht_default
var json_out = ""
var only = "cold,warm,startup"
var rows_arg = ""
var rounds_arg = 3
var warmups_arg = 1
var rev_arg = ""

var arg_index = 0
while arg_index < args.len() {
  let arg = args[arg_index]
  if arg == "--bun" and arg_index + 1 < args.len() {
    arg_index += 1
    bun_arg = args[arg_index]
  } else if arg == "--xsh" and arg_index + 1 < args.len() {
    arg_index += 1
    xsh_arg = args[arg_index]
  } else if arg == "--xsht" and arg_index + 1 < args.len() {
    arg_index += 1
    xsht_arg = args[arg_index]
  } else if arg == "--json" and arg_index + 1 < args.len() {
    arg_index += 1
    json_out = args[arg_index]
  } else if arg == "--only" and arg_index + 1 < args.len() {
    arg_index += 1
    only = args[arg_index]
  } else if arg == "--rows" and arg_index + 1 < args.len() {
    arg_index += 1
    rows_arg = args[arg_index]
  } else if arg == "--rounds" and arg_index + 1 < args.len() {
    arg_index += 1
    rounds_arg = args[arg_index].parse_int() ?? -1
  } else if arg == "--warmups" and arg_index + 1 < args.len() {
    arg_index += 1
    warmups_arg = args[arg_index].parse_int() ?? -1
  } else if arg == "--rev" and arg_index + 1 < args.len() {
    arg_index += 1
    rev_arg = args[arg_index]
  } else if arg == "--help" or arg == "-h" {
    print $usage
    exit 0
  } else {
    print f"xsh-bun-equivalent: unknown argument: {arg}"
    print $usage
    exit 2
  }
  arg_index += 1
}
guard bun_arg != "" else {
  print "xsh-bun-equivalent: --bun PATH is required (Bun 1.5.0 binary; see dev/perf/xsh-bun-equivalent.md)"
  exit 2
}
guard rounds_arg > 0 and warmups_arg >= 0 else { print "--rounds must be positive and --warmups non-negative"; exit 2 }
guard fp"{bun_arg}".exists() else { print f"xsh-bun-equivalent: bun binary not found: {bun_arg}"; exit 2 }
guard fp"{xsh_arg}".exists() else { print f"xsh-bun-equivalent: xsh binary not found: {xsh_arg}"; exit 2 }
guard fp"{xsht_arg}".exists() else { print f"xsh-bun-equivalent: xsht binary not found: {xsht_arg}"; exit 2 }

let sections = only.split(",")
let want_cold = "cold" in sections or "all" in sections
let want_warm = "warm" in sections or "all" in sections
let want_startup = "startup" in sections or "all" in sections
let want_rows = want_cold or want_warm

let wanted_rows = if rows_arg == "" { [] } else { rows_arg.split(",") }
let selected: List[RowSpec] = collect {
  for spec in rows {
    yield spec when rows_arg == "" or spec.row in wanted_rows
  }
}
if rows_arg != "" {
  let known = [spec.row for spec in rows]
  for name in rows_arg.split(",") {
    guard name in known else { print f"xsh-bun-equivalent: unknown row: {name}"; exit 2 }
  }
}

if !p".work/tmp".exists() { p".work/tmp".mkdir() }
let work_path = fp"{work_root}"
if work_path.exists() { work_path.remove() }
work_path.mkdir()
let abs_root = f"{path.absolute(fs.cwd()?)?}"
let work = f"{abs_root}/{work_root}"
let stage_root = f"{work}/stage"
let stats_root = f"{work}/stats"
let receipt_root = f"{work}/receipts"
for folder in [stage_root, stats_root, receipt_root] {
  if !fp"{folder}".exists() { fp"{folder}".mkdir() }
}

let xsh_abs_path = path.absolute(fp"{xsh_arg}")?
let xsh_abs = f"{xsh_abs_path}"
let xsht_abs_path = path.absolute(fp"{xsht_arg}")?
let xsht_abs = f"{xsht_abs_path}"
let bun_abs_path = path.absolute(fp"{bun_arg}")?
let bun_abs = f"{bun_abs_path}"
let base_env = ["/usr/bin/env", "-i", f"PATH={xsh_abs_path.parent()}:/usr/bin:/bin", "TMPDIR=.work/tmp", "XSH_MODULE_PATH=."]
let cold_env = [@base_env, "XSH_PREPARED_CACHE=off"]

let xsh_version = version_of(base_env, xsh_abs)?
let xsht_version = version_of(base_env, xsht_abs)?
let bun_version = version_of(base_env, bun_abs)?
let host_before = host_state()?
let authoritative = host_before.sysname == "Linux" and (host_before.machine == "aarch64" or host_before.machine == "arm64")
let platform = f"{host_before.sysname}-{host_before.machine}"
let authority_text = if authoritative { "authoritative" } else { "informational; Linux arm64 is authoritative" }
print f"xsh-bun-equivalent v{TOOL_VERSION}: {xsh_version}; {xsht_version}; {bun_version}; platform {platform} ({authority_text})"
print f"host load before: {host_before.load_one} {host_before.load_five} {host_before.load_fifteen}"

var xts_rev = rev_arg
if xts_rev == "" {
  let captured = run.capture --bytes --timeout=10s /usr/bin/env git rev-parse HEAD
  if let Ok(value) = captured.status.exit_code() {
    if value == 0 { xts_rev = (captured.stdout as Str).trim() }
  }
}

var pins: List[Pin] = [
  Pin(name: "tool:xsh", bytes: file_bytes(xsh_abs_path), sha256: file_sha(xsh_abs_path)),
  Pin(name: "tool:xsht", bytes: file_bytes(xsht_abs_path), sha256: file_sha(xsht_abs_path)),
  Pin(name: "tool:bun", bytes: file_bytes(bun_abs_path), sha256: file_sha(bun_abs_path)),
  Pin(name: f"driver:{driver_path}", bytes: file_bytes(fp"{driver_path}"), sha256: file_sha(fp"{driver_path}")),
]

type Ctx = {
  work: Str,
  stage_root: Str,
  abs_root: Str,
  receipt_root: Str,
  xsh: Str,
  xsht: Str,
  bun: Str,
  base_env: List[Str],
  cold_env: List[Str],
  rounds: Int,
  warmups: Int,
  want_cold: Bool,
  want_warm: Bool,
}

proc run_row(ctx: Ctx, spec: RowSpec) -> Result[RowResult, Error] {
  let xts_out = f"{ctx.work}/xts/{spec.row}"
  let bun_out = f"{ctx.work}/bun/{spec.row}"
  let xts_out_path = fp"{xts_out}"
  let bun_out_path = fp"{bun_out}"
  var missing = ""
  for requirement in spec.requires {
    if missing == "" and !fp"{requirement}".exists() { missing = requirement }
  }
  if missing != "" {
    print f"  {spec.row}: skipped ({missing} not present)"
    return Ok(RowResult(
      row: spec.row, kind: spec.kind, pairing: spec.pairing, inputs: [],
      xts_cold_ms: null, xts_cold_walls_ms: [], xts_warm_ms: null, xts_warm_walls_ms: [], xts_warm_hit: null,
      xts_exec_allocs: null, xts_exec_bytes: null, xts_exec_ms: null,
      bun_ms: null, bun_walls_ms: [],
      bun_over_xts_warm_permille: null, gap_to_0_80_x100: null,
      baseline_warm_ms: spec.baseline_warm_ms, target_ms: spec.target_ms, target_class: spec.target_class, target_met: null,
      xts_stdout_sha256: "", xts_stdout_bytes: 0, bun_stdout_sha256: "", bun_stdout_bytes: 0,
      xts_artifacts: [], bun_artifacts: [], artifacts_identical: false,
      skipped: true, note: f"skipped: {missing} not present",
    ))
  }
  let inputs: List[Pin] = collect {
    for item in spec.inputs {
      for pin in pin_tree(item)? { yield pin }
    }
  }
  for stage in spec.stage {
    let from = fp"{stage.from}"
    let to = fp"{expand(stage.to, ctx.work, ctx.stage_root, xts_out, bun_out)}"
    let parent = to.parent()
    if !parent.exists() { parent.mkdir() }
    let _ = fs.copy_file(from, to, overwrite: true)?
  }
  if xts_out_path.exists() { xts_out_path.remove() }
  if bun_out_path.exists() { bun_out_path.remove() }
  xts_out_path.mkdir()
  bun_out_path.mkdir()

  var cold_walls = []
  var cold_ms = null
  var stdout_sha = ""
  var stdout_bytes = 0
  if ctx.want_cold {
    for _ in range(ctx.rounds) {
      let chain = xts_step(ctx.cold_env, ctx.xsh, spec.xts_steps, ctx.work, ctx.stage_root, xts_out, bun_out)?
      cold_walls += [chain.ms]
      stdout_sha = bytes.from_text(chain.stdout_text).sha256().hex()
      stdout_bytes = chain.stdout_text.byte_len()
    }
    cold_ms = median(cold_walls)
  }

  var warm_walls = []
  var warm_ms = null
  var warm_hit = null
  var exec_allocs = null
  var exec_bytes = null
  var exec_ms = null
  if ctx.want_warm {
    let cache = f"{ctx.work}/prepared/{spec.row}"
    let cache_path = fp"{cache}"
    if cache_path.exists() { cache_path.remove() }
    let receipt = fp"{ctx.receipt_root}/{spec.row}.jsonl"
    if receipt.exists() { receipt.remove() }
    let warm_env = [@ctx.base_env, f"XSH_PREPARED_CACHE={cache}", f"XSH_PREPARED_CACHE_RECEIPT={receipt}"]
    # At least one warmup run populates the cache directory; xsh creates it (0700) on its first store.
    let pre = if ctx.warmups < 1 { 1 } else { ctx.warmups }
    for _ in range(pre) {
      let _ = xts_step(warm_env, ctx.xsh, spec.xts_steps, ctx.work, ctx.stage_root, xts_out, bun_out)?
    }
    for _ in range(ctx.rounds) {
      let chain = xts_step(warm_env, ctx.xsh, spec.xts_steps, ctx.work, ctx.stage_root, xts_out, bun_out)?
      warm_walls += [chain.ms]
      stdout_sha = bytes.from_text(chain.stdout_text).sha256().hex()
      stdout_bytes = chain.stdout_text.byte_len()
    }
    warm_ms = median(warm_walls)
    var hits = 0
    if let Ok(text) = receipt.read_text() {
      for line in text.split("\n") {
        if "\"lookup\":\"hit\"" in line { hits += 1 }
      }
    }
    warm_hit = hits >= ctx.rounds * spec.xts_steps.len()
    let stats = exec_stats(warm_env, ctx.xsht, ctx.work, spec.row, spec.xts_steps, ctx.stage_root, xts_out, bun_out)?
    exec_allocs = stats.allocs
    exec_bytes = stats.bytes
    exec_ms = stats.ms
  }

  let bun_cwd_path = fp"{ctx.abs_root}/{spec.bun_cwd}"
  let bun_runs: List[Chain] = collect {
    for _ in range(ctx.rounds) {
      if bun_out_path.exists() { bun_out_path.remove() }
      bun_out_path.mkdir()
      yield bun_step(ctx.bun, bun_cwd_path, spec.bun_steps, ctx.work, ctx.stage_root, xts_out, bun_out)?
    }
  }
  let bun_walls = [item.ms for item in bun_runs]
  let bun_ms = median(bun_walls)
  let bun_stdout = bun_runs[-1].stdout_text
  let bun_stdout_sha = bytes.from_text(bun_stdout).sha256().hex()
  let bun_stdout_size = bun_stdout.byte_len()

  let xts_artifacts = artifact_list(xts_out_path)?
  let bun_artifacts = artifact_list(bun_out_path)?
  let identical = artifacts_identical(xts_artifacts, bun_artifacts)
  var ratio_permille = null
  var gap_x100 = null
  var target_met = null
  if let warm_value = warm_ms {
    if bun_ms > 0 and warm_value > 0 {
      ratio_permille = bun_ms * 1000 / warm_value
      gap_x100 = 80 * warm_value / bun_ms
    }
    if let target = spec.target_ms { target_met = warm_value <= target }
  }
  let cold_text = if let value = cold_ms { f"{value}" } else { "-" }
  let warm_text = if let value = warm_ms { f"{value}" } else { "-" }
  let hit_text = if let value = warm_hit { if value { "hit" } else { "miss" } } else { "-" }
  let bun_text = f"{bun_ms}"
  let ratio_text = if let value = ratio_permille { f"{value}" } else { "-" }
  let gap_text = if let value = gap_x100 { f"{value}" } else { "-" }
  let target_text = if let value = spec.target_ms { f"{value}" } else { "unset" }
  print f"  {spec.row}: cold_ms={cold_text} warm_ms={warm_text} hit={hit_text} exec_allocs={exec_allocs ?? -1} bun_ms={bun_text} bun_over_xts_permille={ratio_text} gap_to_0_80_x100={gap_text} target_ms={target_text} xts_files={xts_artifacts.len()} bun_files={bun_artifacts.len()} identical={identical}"
  Ok(RowResult(
    row: spec.row, kind: spec.kind, pairing: spec.pairing, inputs:,
    xts_cold_ms: cold_ms, xts_cold_walls_ms: cold_walls,
    xts_warm_ms: warm_ms, xts_warm_walls_ms: warm_walls, xts_warm_hit: warm_hit,
    xts_exec_allocs: exec_allocs, xts_exec_bytes: exec_bytes, xts_exec_ms: exec_ms,
    bun_ms:, bun_walls_ms: bun_walls,
    bun_over_xts_warm_permille: ratio_permille, gap_to_0_80_x100: gap_x100,
    baseline_warm_ms: spec.baseline_warm_ms, target_ms: spec.target_ms, target_class: spec.target_class, target_met:,
    xts_stdout_sha256: stdout_sha, xts_stdout_bytes: stdout_bytes,
    bun_stdout_sha256: bun_stdout_sha, bun_stdout_bytes: bun_stdout_size,
    xts_artifacts:, bun_artifacts:, artifacts_identical: identical,
    skipped: false, note: spec.note,
  ))
}

var startup: Startup? = null
if want_startup {
  print f"bun empty-file startup ({rounds_arg} runs of `bun build --no-bundle empty.ts --outdir`)"
  let startup_root = fp"{work}/startup"
  startup_root.mkdir()
  fp"{work}/startup/empty.ts".write("")
  let startup_out = fp"{work}/startup/out"
  let walls = collect {
    var index = 0
    while index < rounds_arg {
      index += 1
      if startup_out.exists() { startup_out.remove() }
      let chain = bun_step(bun_abs, fp"{abs_root}", [["--no-bundle", f"{work}/startup/empty.ts", "--outdir", f"{work}/startup/out"]], work, stage_root, "", f"{work}/startup/out")?
      yield chain.ms
    }
  }
  let startup_median = median(walls)
  startup = Startup(rounds: rounds_arg, walls_ms: walls, median_ms: startup_median)
  var wall_text = ""
  for value in walls { wall_text += f"{value}ms " }
  print f"  startup_ms={startup_median} walls={wall_text}"
}

let ctx = Ctx(
  work:, stage_root:, abs_root:, receipt_root:,
  xsh: xsh_abs, xsht: xsht_abs, bun: bun_abs,
  base_env:, cold_env:,
  rounds: rounds_arg, warmups: warmups_arg,
  want_cold:, want_warm:,
)

var results: List[RowResult] = []
var notes: List[Str] = []
if want_rows {
  if want_cold {
    print f"XTS cold (XSH_PREPARED_CACHE=off, median of {rounds_arg} runs)"
  }
  if want_warm {
    print f"XTS warm (warm XSH_PREPARED_CACHE hit, receipt checked, {warmups_arg} warmup + {rounds_arg} runs) and Bun (one process per invocation, startup included, median of {rounds_arg} runs)"
  }
  for spec in selected {
    let result = run_row(ctx, spec)?
    results += [result]
    for pin in result.inputs {
      var known_pin = false
      for existing in pins {
        if existing.name == pin.name and existing.sha256 == pin.sha256 { known_pin = true }
      }
      if !known_pin { pins += [pin] }
    }
  }
}

let host_after = host_state()?
print f"host load after: {host_after.load_one} {host_after.load_five} {host_after.load_fifteen}"
notes += ["warm = median process wall of --rounds `xsh src/xts.xsh -- <argv>` runs after --warmups warmup runs under a warm XSH_PREPARED_CACHE (xsh creates the 0700 directory); the receipt must show a hit for every measured step (xts_warm_hit)"]
notes += ["cold = median process wall of --rounds `xsh src/xts.xsh -- <argv>` runs with XSH_PREPARED_CACHE=off; each step is a fresh process and a multi-step row sums its steps"]
notes += ["Bun = median total process wall of --rounds invocations of `bun build ...` (one process per step, startup included); Bun has no prepared cache so its cold and warm numbers are the same process wall; bun_ms is always measured"]
notes += ["runtime-stats execution.alloc_count / alloc_bytes / wall_time_ns.execution_exclusive summed over the row's steps (Bun has no allocation counter)"]
notes += ["bun_over_xts_warm_permille = bun_ms * 1000 / xts_warm_ms; gap_to_0_80_x100 = 80 * xts_warm_ms / bun_ms (0.80 / ratio, times 100)"]
notes += ["target_ms is the Milestone-2 warm ladder (docs/roadmap.md): emit rows <= 50 ms, mitt rows <= 200 ms (xts-emit-mitt is reported against the stricter emit tier), tinyspy emit <= 100 ms, voxl-bundles <= 500 ms; unset rows report the gap to 0.80 only"]
notes += ["artifacts are compared by relative name, bytes and sha256; emit rows write no XTS files (XTS `emit` prints JSON to stdout, recorded as xts_stdout_sha256) while Bun writes JS files, so artifacts_identical is false for those rows by design"]
notes += ["Linux arm64 (aarch64/arm64) reports are authoritative; macOS numbers are informational. This run is " + (if authoritative { "authoritative (Linux arm64)" } else { "informational (" + platform + ")" })]

let report = Report(
  tool: "xsh-bun-equivalent",
  version: TOOL_VERSION,
  platform:,
  authoritative:,
  xsh: xsh_version,
  xsht: xsht_version,
  bun: bun_version,
  bun_sha256: file_sha(bun_abs_path),
  bun_bytes: file_bytes(bun_abs_path),
  xts_rev:,
  rounds: rounds_arg,
  warmups: warmups_arg,
  host_before:,
  host_after:,
  pins:,
  startup:,
  rows: results,
  notes:,
)
let json_text = json.encode(report)? + "\n"
fp"{work_root}/report.json".write(json_text)
if json_out != "" {
  let out_parent = fp"{json_out}".parent()
  if !out_parent.exists() { out_parent.mkdir() }
  fp"{json_out}".write(json_text)
  print f"report: {json_out}"
}
print f"report: {work_root}/report.json"
