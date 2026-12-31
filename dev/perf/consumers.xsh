use dev.perf.native_acceptance
use src.checker.environment_cache
use src.checker.standard
use src.resolve.resolver

enum Normalize { Plain, XshtTiming, TinyspyPhases, ExternalRows }
enum Mode { Cold, Warm, Precompiled }

type Artifact = {name: Str, sha256: Str, bytes: Int}
type Step = {argv: List[Str]}
type Staged = {from: Str, to: Str}
type Workload = {
  id: Str,
  long: Bool,
  inputs: List[Str],
  requires: List[Str],
  stage: List[Staged],
  artifact_root: Str,
  normalize: Normalize,
  instrumented: Bool,
  lib_env: Bool,
  steps: List[Step],
  alloc_count_gated: Bool = true,
}
type Gate = {
  id: Str,
  commands: List[List[Str]],
  inputs: Map[Str],
  exit_status: Int,
  stdout_sha256: Str,
  stdout_bytes: Int,
  stderr_sha256: Str,
  stderr_bytes: Int,
  artifacts: List[Artifact],
  alloc_count: Int?,
  alloc_bytes: Int?,
}
type CommandResult = {exit_status: Int, stdout: Bytes, stderr: Bytes, wall_ns: Int, cpu_ns: Int, max_rss_bytes: Int}
type Round = {exit_status: Int, stdout_text: Str, stderr_text: Str, artifacts: List[Artifact], wall_ns: Int, cpu_ns: Int, max_rss_bytes: Int}
type Normalized = {stdout: Str, stderr: Str}
type Output = {exit_status: Int, stdout_sha256: Str, stdout_bytes: Int, stderr_sha256: Str, stderr_bytes: Int, artifacts: List[Artifact]}
type Sample = {wall_ns: Int, cpu_ns: Int, max_rss_bytes: Int, receipt: ReceiptSummary?}
type SampleRead = {sample: Sample, seen: Int}
type PhaseCount = {count: Int, ns: Int}
type ReceiptPhases = {decode: PhaseCount, structure: PhaseCount, proof: PhaseCount, full: PhaseCount}
type ReceiptEntry = {lookup: Str, store: Str, proof: Str}
type Receipt = {receipt: Str, version: Int, policy: Str, entry: ReceiptEntry, phases: ReceiptPhases}
type ReceiptSummary = {
  lines: Int,
  hits: Int,
  misses: Int,
  rejected: Int,
  other: Int,
  last_lookup: Str,
  last_store: Str,
  last_proof: Str,
  decode_count: Int,
  decode_ns: Int,
  structure_count: Int,
  structure_ns: Int,
  proof_count: Int,
  proof_ns: Int,
  full_count: Int,
  full_ns: Int,
}
type PrecompiledStatus = {available: Bool, reason: Str}
type HostState = {
  hostname: Str,
  sysname: Str,
  machine: Str,
  release: Str,
  uptime_seconds: Int,
  load_one: Float,
  load_five: Float,
  load_fifteen: Float,
}
type AllocStats = {alloc_count: Int, alloc_bytes: Int}
type TimeStats = {run_inclusive: Int}
type StatsReport = {
  status: Int,
  stdout_bytes: Int,
  stderr_bytes: Int,
  execution: AllocStats,
  wall_time_ns: TimeStats,
  cpu_time_ns: TimeStats,
}
type InstrumentedStats = {wall_time_ns: Int, cpu_time_ns: Int, alloc_count: Int, alloc_bytes: Int}
type InstrumentedRun = {
  exit_status: Int,
  stdout_text: Str,
  stderr_text: Str,
  wall_time_ns: Int,
  cpu_time_ns: Int,
  alloc_count: Int,
  alloc_bytes: Int,
}
type ScanPhase = {accepted: Int, unsupported: Int, input_bytes: Int, tokens: Int, elapsed_ns: Int}
type ParsePhase = {files: Int, accepted: Int, unsupported: Int, statements: Int, accepted_bytes: Int, elapsed_ns: Int}
type EmitPhase = {accepted: Int, skipped_unparsed: Int, input_bytes: Int, output_bytes: Int, mapping_bytes: Int, elapsed_ns: Int}
type TinyspyBench = {scan: ScanPhase, parse_including_scan: ParsePhase, emit: EmitPhase}
type ExternalRow = {
  file: Str,
  bytes: Int,
  tokens: Int,
  statements: Int,
  diagnostics: Int,
  scan_ns: Int,
  parse_ns: Int,
  emit_ns: Int,
  emitted_bytes: Int,
}
type LibClosure = {directory: Str, files: Int, digest: Str, key: Str}
type EnvArtifact = {bytes: Int, sha256: Str, values: Int, types: Int, valid: Bool}
type EnvCacheState = {directory: Str, artifact: Str, bytes: Int, sha256: Str, values: Int, types: Int, warm_hit: Bool}
type WorkloadResult = {
  id: Str,
  mode: Str,
  skipped: Bool,
  reason: Str,
  rounds: Int,
  exit_status: Int,
  stdout_sha256: Str,
  stdout_bytes: Int,
  stderr_sha256: Str,
  stderr_bytes: Int,
  artifacts: List[Artifact],
  samples: List[Sample],
  wall_ns_median: Int,
  wall_ns_min: Int,
  wall_ns_max: Int,
  cpu_ns_median: Int,
  max_rss_bytes: Int,
  instrumented: InstrumentedStats?,
  receipt: ReceiptSummary?,
  precompiled: PrecompiledStatus?,
  native_evidence: native_acceptance.Evidence? = null,
  lib: LibClosure?,
  env_cache: EnvCacheState?,
  alloc_count_gated: Bool = true,
  gate: Str,
  differences: List[Str],
}
type ModeResult = {mode: Str, workloads: List[WorkloadResult]}
type Report = {
  host_before: HostState,
  host_after: HostState,
  warmup: Int,
  modes: List[Str],
  results: List[ModeResult],
}

const no_native_plan = "no explicit verified native-kit plan supplied"
## Rows admitted to the installed native-kit route: row id -> the steps' arguments after `--`.
const native_rows: Map[List[List[Str]]] = {
  "xts-emit-project": [["emit", "tests/project"]],
  "xts-emit-tinyspy": [["emit", ".work/tmp/perf/out/emit-tinyspy"]],
  "xts-transpile-tinyspy": [["transpile", "tests/external/tinyspy", ".work/tmp/perf/out/tinyspy",
    "src/constants.ts", "src/index.ts", "src/internal.ts", "src/restoreAll.ts", "src/spy.ts", "src/spyOn.ts",
    "src/utils.ts", "test/class.test.ts", "test/index.test.ts", "test/mod/mod.test.ts", "test/mod/mod.ts", "test/mod/other.ts"]],
  "xts-bundle-tinyspy": [["bundle-library", "tests/external/tinyspy", "src/index.ts", ".work/tmp/perf/out/tinyspy/tinyspy.mjs"]],
  "stuff-worker-transpile": [["transpile", "--rewriteRelativeImportExtensions", "../stuff/crates/stuff-worker",
    ".work/tmp/perf/out/stuff-worker", "entry.ts", "src/coordinator.ts", "src/gateway.ts", "src/runtime-types.ts",
    "src/s3.ts", "src/sigv4.ts", "src/telemetry.ts"]],
  "stuff-dashboard-transpile": [["transpile", "--script", "../stuff/repomod/dependencies/assets",
    ".work/tmp/perf/out/dashboard", "app.ts", "search.ts", "weight.ts", "atlas.ts"]],
  "voxl-bundles": [
    ["bundle-library", "--iife", "../voxl/web/src", "client/main.ts", ".work/tmp/perf/out/voxl/client.js"],
    ["bundle-library", "--iife", "../voxl/web/src", "worker.ts", ".work/tmp/perf/out/voxl/worker.js"],
    ["bundle-library", "--iife", "../voxl/web/src", "worklets/audio.ts", ".work/tmp/perf/out/voxl/audio.js"],
    ["bundle-library", "--iife", "../voxl/web/src", "worklets/mic.ts", ".work/tmp/perf/out/voxl/mic.js"],
  ],
}
const perf_root = p".work/tmp/perf"
const out_root = p".work/tmp/perf/out"
const reports_root = p".work/tmp/perf/reports"
const baseline_path = p"dev/perf/consumers.baseline.jsonl"
const lib_requirement = ".work/tmp/climb/package/lib/tsc"
const usage_text = "usage: xsh dev/perf/consumers.xsh [--list] [--workload ID...] [--mode cold|warm|precompiled|all] [--modes cold,warm,precompiled] [--rounds N] [--warmup N] [--no-instrumented] [--update-baseline] [--json PATH] [--native-kit-plan PATH]"
const base_env = ["/usr/bin/env", "-i", "PATH=.work/tools:/usr/bin:/bin", "TMPDIR=.work/tmp", "XSH_MODULE_PATH=."]

const tinyspy_src_files = [
  "tests/external/tinyspy/src/constants.ts",
  "tests/external/tinyspy/src/index.ts",
  "tests/external/tinyspy/src/internal.ts",
  "tests/external/tinyspy/src/restoreAll.ts",
  "tests/external/tinyspy/src/spy.ts",
  "tests/external/tinyspy/src/spyOn.ts",
  "tests/external/tinyspy/src/utils.ts",
]

const stuff_worker_files = [
  "../stuff/crates/stuff-worker/entry.ts",
  "../stuff/crates/stuff-worker/src/coordinator.ts",
  "../stuff/crates/stuff-worker/src/gateway.ts",
  "../stuff/crates/stuff-worker/src/runtime-types.ts",
  "../stuff/crates/stuff-worker/src/s3.ts",
  "../stuff/crates/stuff-worker/src/sigv4.ts",
  "../stuff/crates/stuff-worker/src/telemetry.ts",
]

const dashboard_files = [
  "../stuff/repomod/dependencies/assets/app.ts",
  "../stuff/repomod/dependencies/assets/search.ts",
  "../stuff/repomod/dependencies/assets/weight.ts",
  "../stuff/repomod/dependencies/assets/atlas.ts",
]

const workload_list: List[Workload] = [
  Workload(
    id: "xsh-frontend",
    long: true,
    inputs: ["src/xts.xsh"],
    requires: [],
    stage: [],
    artifact_root: "",
    normalize: .XshtTiming,
    instrumented: false,
    lib_env: false,
    steps: [Step(argv: ["xsht", "check", "--summary", "--format", "json", "src/xts.xsh"])],
  ),
  Workload(
    id: "xts-check-project",
    long: true,
    inputs: ["tests/project"],
    requires: [],
    stage: [],
    artifact_root: "",
    normalize: .Plain,
    instrumented: true,
    lib_env: false,
    steps: [Step(argv: ["xsh", "src/xts.xsh", "--", "check", "tests/project"])],
  ),
  Workload(
    id: "xts-check-multiple",
    long: true,
    inputs: ["tests/multiple"],
    requires: [],
    stage: [],
    artifact_root: "",
    normalize: .Plain,
    instrumented: true,
    lib_env: false,
    steps: [Step(argv: ["xsh", "src/xts.xsh", "--", "check", "tests/multiple"])],
  ),
  Workload(
    id: "xts-bundle-check-multiple",
    long: true,
    inputs: ["tests/multiple"],
    requires: [],
    stage: [],
    artifact_root: "",
    normalize: .Plain,
    instrumented: true,
    lib_env: false,
    steps: [Step(argv: ["xsh", "src/xts.xsh", "--", "bundle", "--check", "tests/multiple"])],
  ),
  Workload(
    id: "xts-emit-project",
    long: true,
    inputs: ["tests/project"],
    requires: [],
    stage: [],
    artifact_root: "",
    normalize: .Plain,
    instrumented: true,
    lib_env: false,
    steps: [Step(argv: ["xsh", "src/xts.xsh", "--", "emit", "tests/project"])],
  ),
  Workload(
    id: "xts-emit-mitt",
    long: true,
    inputs: ["tests/external/mitt/src/index.ts"],
    requires: [],
    stage: [Staged(from: "tests/external/mitt/src/index.ts", to: ".work/tmp/perf/out/emit-mitt/main.ts")],
    artifact_root: "",
    normalize: .Plain,
    instrumented: true,
    lib_env: false,
    steps: [Step(argv: ["xsh", "src/xts.xsh", "--", "emit", ".work/tmp/perf/out/emit-mitt"])],
  ),
  Workload(
    id: "xts-transpile-mitt",
    long: true,
    inputs: ["tests/external/mitt"],
    requires: [],
    stage: [],
    artifact_root: ".work/tmp/perf/out/mitt",
    normalize: .Plain,
    instrumented: true,
    lib_env: false,
    steps: [Step(argv: [
      "xsh", "src/xts.xsh", "--", "transpile", "tests/external/mitt", ".work/tmp/perf/out/mitt",
      "src/index.ts", "test/index_test.ts", "test/test-types-compilation.ts",
    ])],
  ),
  Workload(
    id: "xts-bundle-mitt",
    long: true,
    inputs: ["tests/external/mitt"],
    requires: [],
    stage: [],
    artifact_root: ".work/tmp/perf/out/mitt",
    normalize: .Plain,
    instrumented: true,
    lib_env: false,
    steps: [Step(argv: [
      "xsh", "src/xts.xsh", "--", "bundle-library", "tests/external/mitt", "src/index.ts",
      ".work/tmp/perf/out/mitt/mitt.mjs",
    ])],
  ),
  Workload(
    id: "xts-emit-tinyspy",
    long: true,
    inputs: ["tests/external/tinyspy/src"],
    requires: [],
    stage: [
      Staged(from: "tests/external/tinyspy/src/constants.ts", to: ".work/tmp/perf/out/emit-tinyspy/constants.ts"),
      Staged(from: "tests/external/tinyspy/src/index.ts", to: ".work/tmp/perf/out/emit-tinyspy/main.ts"),
      Staged(from: "tests/external/tinyspy/src/internal.ts", to: ".work/tmp/perf/out/emit-tinyspy/internal.ts"),
      Staged(from: "tests/external/tinyspy/src/restoreAll.ts", to: ".work/tmp/perf/out/emit-tinyspy/restoreAll.ts"),
      Staged(from: "tests/external/tinyspy/src/spy.ts", to: ".work/tmp/perf/out/emit-tinyspy/spy.ts"),
      Staged(from: "tests/external/tinyspy/src/spyOn.ts", to: ".work/tmp/perf/out/emit-tinyspy/spyOn.ts"),
      Staged(from: "tests/external/tinyspy/src/utils.ts", to: ".work/tmp/perf/out/emit-tinyspy/utils.ts"),
    ],
    artifact_root: "",
    normalize: .Plain,
    instrumented: true,
    lib_env: false,
    steps: [Step(argv: ["xsh", "src/xts.xsh", "--", "emit", ".work/tmp/perf/out/emit-tinyspy"])],
  ),
  Workload(
    id: "xts-transpile-tinyspy",
    long: true,
    inputs: ["tests/external/tinyspy"],
    requires: [],
    stage: [],
    artifact_root: ".work/tmp/perf/out/tinyspy",
    normalize: .Plain,
    instrumented: true,
    lib_env: false,
    steps: [Step(argv: [
      "xsh", "src/xts.xsh", "--", "transpile", "tests/external/tinyspy", ".work/tmp/perf/out/tinyspy",
      "src/constants.ts", "src/index.ts", "src/internal.ts", "src/restoreAll.ts", "src/spy.ts",
      "src/spyOn.ts", "src/utils.ts", "test/class.test.ts", "test/index.test.ts",
      "test/mod/mod.test.ts", "test/mod/mod.ts", "test/mod/other.ts",
    ])],
  ),
  Workload(
    id: "xts-bundle-tinyspy",
    long: true,
    inputs: ["tests/external/tinyspy"],
    requires: [],
    stage: [],
    artifact_root: ".work/tmp/perf/out/tinyspy",
    normalize: .Plain,
    instrumented: true,
    lib_env: false,
    steps: [Step(argv: [
      "xsh", "src/xts.xsh", "--", "bundle-library", "tests/external/tinyspy", "src/index.ts",
      ".work/tmp/perf/out/tinyspy/tinyspy.mjs",
    ])],
  ),
  Workload(
    id: "bench-tinyspy",
    long: false,
    inputs: ["tests/external/tinyspy/src", "tests/external/baseline.jsonl"],
    requires: [],
    stage: [],
    artifact_root: "",
    normalize: .TinyspyPhases,
    instrumented: false,
    lib_env: false,
    steps: [Step(argv: ["xsh", "bench/tinyspy.xsh"])],
  ),
  Workload(
    id: "bench-external-tinyspy",
    long: false,
    inputs: tinyspy_src_files,
    requires: [],
    stage: [],
    artifact_root: "",
    normalize: .ExternalRows,
    instrumented: false,
    lib_env: false,
    steps: [Step(argv: [
      "xsh", "bench/external.xsh", "--",
      "tests/external/tinyspy/src/constants.ts",
      "tests/external/tinyspy/src/index.ts",
      "tests/external/tinyspy/src/internal.ts",
      "tests/external/tinyspy/src/restoreAll.ts",
      "tests/external/tinyspy/src/spy.ts",
      "tests/external/tinyspy/src/spyOn.ts",
      "tests/external/tinyspy/src/utils.ts",
    ])],
  ),
  Workload(
    id: "stuff-worker-transpile",
    long: true,
    inputs: stuff_worker_files,
    requires: ["../stuff/crates/stuff-worker/entry.ts"],
    stage: [],
    artifact_root: ".work/tmp/perf/out/stuff-worker",
    normalize: .Plain,
    instrumented: true,
    lib_env: false,
    alloc_count_gated: false,
    steps: [Step(argv: [
      "xsh", "src/xts.xsh", "--", "transpile", "--rewriteRelativeImportExtensions",
      "../stuff/crates/stuff-worker", ".work/tmp/perf/out/stuff-worker",
      "entry.ts", "src/coordinator.ts", "src/gateway.ts", "src/runtime-types.ts",
      "src/s3.ts", "src/sigv4.ts", "src/telemetry.ts",
    ])],
  ),
  Workload(
    id: "stuff-dashboard-transpile",
    long: true,
    inputs: dashboard_files,
    requires: ["../stuff/repomod/dependencies/assets/app.ts"],
    stage: [],
    artifact_root: ".work/tmp/perf/out/dashboard",
    normalize: .Plain,
    instrumented: true,
    lib_env: false,
    alloc_count_gated: false,
    steps: [Step(argv: [
      "xsh", "src/xts.xsh", "--", "transpile", "--script",
      "../stuff/repomod/dependencies/assets", ".work/tmp/perf/out/dashboard",
      "app.ts", "search.ts", "weight.ts", "atlas.ts",
    ])],
  ),
  Workload(
    id: "voxl-bundles",
    long: true,
    inputs: ["../voxl/web/src"],
    requires: ["../voxl/web/src/client/main.ts"],
    stage: [],
    artifact_root: ".work/tmp/perf/out/voxl",
    normalize: .Plain,
    instrumented: true,
    lib_env: false,
    steps: [
      Step(argv: [
        "xsh", "src/xts.xsh", "--", "bundle-library", "--iife", "../voxl/web/src",
        "client/main.ts", ".work/tmp/perf/out/voxl/client.js",
      ]),
      Step(argv: [
        "xsh", "src/xts.xsh", "--", "bundle-library", "--iife", "../voxl/web/src",
        "worker.ts", ".work/tmp/perf/out/voxl/worker.js",
      ]),
      Step(argv: [
        "xsh", "src/xts.xsh", "--", "bundle-library", "--iife", "../voxl/web/src",
        "worklets/audio.ts", ".work/tmp/perf/out/voxl/audio.js",
      ]),
      Step(argv: [
        "xsh", "src/xts.xsh", "--", "bundle-library", "--iife", "../voxl/web/src",
        "worklets/mic.ts", ".work/tmp/perf/out/voxl/mic.js",
      ]),
    ],
  ),
  Workload(
    id: "xts-check-project-lib",
    long: true,
    inputs: ["tests/project", "dev/perf/fixtures/check-project-lib"],
    requires: [],
    stage: [
      Staged(from: "tests/project/main.ts", to: ".work/tmp/perf/out/check-project-lib/main.ts"),
      Staged(from: "tests/project/ambient.d.ts", to: ".work/tmp/perf/out/check-project-lib/ambient.d.ts"),
      Staged(from: "tests/project/lib.ts", to: ".work/tmp/perf/out/check-project-lib/lib.ts"),
      Staged(from: "dev/perf/fixtures/check-project-lib/tsconfig.json", to: ".work/tmp/perf/out/check-project-lib/tsconfig.json"),
    ],
    artifact_root: "",
    normalize: .Plain,
    instrumented: true,
    lib_env: true,
    steps: [Step(argv: ["xsh", "src/xts.xsh", "--", "check", ".work/tmp/perf/out/check-project-lib"])],
  ),
]

pure mode_name(mode: Mode) -> Str {
  match mode {
    Cold => "cold",
    Warm => "warm",
    Precompiled => "precompiled",
  }
}

pure chosen_modes(cold: Bool, warm: Bool, precompiled: Bool) -> List[Mode] {
  collect {
    yield .Cold when cold
    yield .Warm when warm
    yield .Precompiled when precompiled
  }
}

pure cold_env() -> List[Str] {
  [@base_env, "XSH_PREPARED_CACHE=off"]
}

pure warm_env(cache_dir: Path, receipt_path: Path) -> List[Str] {
  [@base_env, f"XSH_PREPARED_CACHE={cache_dir}", f"XSH_PREPARED_CACHE_RECEIPT={receipt_path}"]
}

pure empty_receipt() -> ReceiptSummary {
  ReceiptSummary(
    lines: 0,
    hits: 0,
    misses: 0,
    rejected: 0,
    other: 0,
    last_lookup: "none",
    last_store: "none",
    last_proof: "none",
    decode_count: 0,
    decode_ns: 0,
    structure_count: 0,
    structure_ns: 0,
    proof_count: 0,
    proof_ns: 0,
    full_count: 0,
    full_ns: 0,
  )
}

pure receipt_text(summary: ReceiptSummary) -> Str {
  let decode_ms = format_ms(summary.decode_ns)
  let structure_ms = format_ms(summary.structure_ns)
  let proof_ms = format_ms(summary.proof_ns)
  let full_ms = format_ms(summary.full_ns)
  f"  receipt: lookup={summary.last_lookup} store={summary.last_store} proof={summary.last_proof} lines={summary.lines} hit={summary.hits} miss={summary.misses} rejected={summary.rejected} other={summary.other} phases decode={summary.decode_count}/{decode_ms}ms structure={summary.structure_count}/{structure_ms}ms proof={summary.proof_count}/{proof_ms}ms full={summary.full_count}/{full_ms}ms"
}

pure ratio_text(cold_ns: Int, warm_ns: Int) -> Str {
  return "n/a" when cold_ns <= 0 or warm_ns <= 0
  let percent_tenths = warm_ns * 1000 / cold_ns
  let speedup_tenths = cold_ns * 10 / warm_ns
  let percent_whole = percent_tenths / 10
  let percent_fraction = percent_tenths - percent_whole * 10
  let speedup_whole = speedup_tenths / 10
  let speedup_fraction = speedup_tenths - speedup_whole * 10
  f"{percent_whole}.{percent_fraction}% ({speedup_whole}.{speedup_fraction}x)"
}

pure result_for(results: List[ModeResult], mode: Str, id: Str) -> WorkloadResult? {
  for item in results {
    continue when item.mode != mode
    for row in item.workloads {
      return row when row.id == id
    }
  }
  null
}

proc receipt_line_count(path: Path) -> Result[Int, Error] {
  guard path.exists() else { return Ok(0) }
  Ok([line for line in path.read_lines()? if line.trim() != ""].len())
}

proc read_receipt(path: Path, from_line: Int) -> Result[ReceiptSummary, Error] {
  guard path.exists() else { return Ok(empty_receipt()) }
  let lines = path.read_lines()?
  guard from_line < lines.len() else { return Ok(empty_receipt()) }
  var count = 0
  var hits = 0
  var misses = 0
  var rejected = 0
  var other = 0
  var last_lookup = "none"
  var last_store = "none"
  var last_proof = "none"
  var decode_count = 0
  var decode_ns = 0
  var structure_count = 0
  var structure_ns = 0
  var proof_count = 0
  var proof_ns = 0
  var full_count = 0
  var full_ns = 0
  for line in lines[from_line..] {
    continue when line.trim() == ""
    let row = json.decode(line)?.require(Receipt)?
    count += 1
    last_lookup = row.entry.lookup
    last_store = row.entry.store
    last_proof = row.entry.proof
    if row.entry.lookup == "hit" {
      hits += 1
    } else if row.entry.lookup == "miss" {
      misses += 1
    } else if row.entry.lookup == "rejected" {
      rejected += 1
    } else {
      other += 1
    }
    decode_count += row.phases.decode.count
    decode_ns += row.phases.decode.ns
    structure_count += row.phases.structure.count
    structure_ns += row.phases.structure.ns
    proof_count += row.phases.proof.count
    proof_ns += row.phases.proof.ns
    full_count += row.phases.full.count
    full_ns += row.phases.full.ns
  }
  Ok(ReceiptSummary(
    lines: count,
    hits:,
    misses:,
    rejected:,
    other:,
    last_lookup:,
    last_store:,
    last_proof:,
    decode_count:,
    decode_ns:,
    structure_count:,
    structure_ns:,
    proof_count:,
    proof_ns:,
    full_count:,
    full_ns:,
  ))
}

proc sample_after(round: Round, mode: Mode, receipt_path: Path, receipt_seen: Int) -> Result[SampleRead, Error] {
  var summary: ReceiptSummary? = null
  var seen = receipt_seen
  if mode == .Warm {
    let current = read_receipt(receipt_path, receipt_seen)?
    summary = current
    seen = receipt_seen + current.lines
  }
  Ok(SampleRead(
    sample: Sample(wall_ns: round.wall_ns, cpu_ns: round.cpu_ns, max_rss_bytes: round.max_rss_bytes, receipt: summary),
    seen:,
  ))
}

pure format_ms(ns: Int) -> Str {
  let tenths = (ns + 50000) / 100000
  let whole = tenths / 10
  let fraction = tenths - whole * 10
  f"{whole}.{fraction}"
}

pure format_mb(bytes: Int) -> Str {
  let tenths = (bytes * 10 + 524288) / 1048576
  let whole = tenths / 10
  let fraction = tenths - whole * 10
  f"{whole}.{fraction}"
}

pure optional_int_text(value: Int?) -> Str {
  guard value != null else {
    return "null"
  }
  f"{value}"
}

pure allocation_difference(name: Str, expected: Int?, actual: Int?) -> List[Str] {
  return [] when expected == null and actual == null
  if expected != null and actual != null {
    let difference = if actual >= expected { actual - expected } else { expected - actual }
    let allowed = expected / 50
    return [f"{name}: baseline {expected}, current {actual} (outside 2% tolerance)"] when difference > allowed
    return []
  }
  [f"{name}: baseline {optional_int_text(expected)}, current {optional_int_text(actual)}"]
}

pure xsht_timing(text: Str) -> Str {
  let lines = text.split("\n")
  let kept = collect {
    for line in lines {
      if line.starts_with("xsht check: ") {
        yield "xsht check: <timing>"
      } else {
        yield line
      }
    }
  }
  kept.join("\n")
}

pure zero_tinyspy_bench(text: Str) -> Result[Str, Error] {
  let bench = json.decode(text)?.require(TinyspyBench)?
  let normalized = TinyspyBench(
    scan: ScanPhase(
      accepted: bench.scan.accepted,
      unsupported: bench.scan.unsupported,
      input_bytes: bench.scan.input_bytes,
      tokens: bench.scan.tokens,
      elapsed_ns: 0,
    ),
    parse_including_scan: ParsePhase(
      files: bench.parse_including_scan.files,
      accepted: bench.parse_including_scan.accepted,
      unsupported: bench.parse_including_scan.unsupported,
      statements: bench.parse_including_scan.statements,
      accepted_bytes: bench.parse_including_scan.accepted_bytes,
      elapsed_ns: 0,
    ),
    emit: EmitPhase(
      accepted: bench.emit.accepted,
      skipped_unparsed: bench.emit.skipped_unparsed,
      input_bytes: bench.emit.input_bytes,
      output_bytes: bench.emit.output_bytes,
      mapping_bytes: bench.emit.mapping_bytes,
      elapsed_ns: 0,
    ),
  )
  Ok(json.encode(normalized)?)
}

pure zero_external_bench(text: Str) -> Result[Str, Error] {
  let rows = json.decode(text)?.require(List[ExternalRow])?
  let normalized = [
    ExternalRow(
      file: row.file,
      bytes: row.bytes,
      tokens: row.tokens,
      statements: row.statements,
      diagnostics: row.diagnostics,
      scan_ns: 0,
      parse_ns: 0,
      emit_ns: 0,
      emitted_bytes: row.emitted_bytes,
    )
    for row in rows
  ]
  Ok(json.encode(normalized)?)
}

proc normalize_output(workload: Workload, stdout: Str, stderr: Str) -> Result[Normalized, Error] {
  match workload.normalize {
    Plain => Ok(Normalized(stdout:, stderr:)),
    XshtTiming => Ok(Normalized(stdout:, stderr: xsht_timing(stderr))),
    TinyspyPhases => Ok(Normalized(stdout: zero_tinyspy_bench(stdout) ?? stdout, stderr:)),
    ExternalRows => Ok(Normalized(stdout: zero_external_bench(stdout) ?? stdout, stderr:)),
  }
}

proc host_state() -> Result[HostState, Error] {
  let load = unix.load_average()?
  let uname = system.uname()?
  let hostname = system.hostname()?
  Ok(HostState(
    hostname:,
    sysname: uname.sysname,
    machine: uname.machine,
    release: uname.release,
    uptime_seconds: unix.uptime_seconds()?,
    load_one: load.one,
    load_five: load.five,
    load_fifteen: load.fifteen,
  ))
}

proc input_hashes(inputs: List[Str], prefixes: Map[Str]) -> Result[Map[Str], Error] {
  var hashes: Map[Str] = {}
  for item in inputs {
    let resolved = resolve_arg(item, prefixes)
    let path = fp"{resolved}"
    if path.is_dir() ?? false {
      for file in path.glob("**/*")? {
        if file.is_file() ?? false {
          let rel = file.strip_prefix(path)?
          hashes[f"{item}/{rel}"] = hash.sha256(file)?.hex()
        }
      }
    } else {
      hashes[item] = hash.sha256(path)?.hex()
    }
  }
  Ok(hashes)
}

proc artifact_list(root: Path) -> Result[List[Artifact], Error] {
  guard root.exists() else { return Ok([]) }
  let files = root.glob("**/*")?
  let items = collect {
    for file in files {
      if file.is_file() ?? false {
        let data = file.read_bytes()?
        let rel = file.strip_prefix(root)?
        yield Artifact(name: f"{rel}", sha256: data.sha256().hex(), bytes: data.len())
      }
    }
  }
  Ok(items)
}

proc run_command(argv: List[Str], environment: List[Str]) -> Result[CommandResult, Error] {
  let command = environment + argv
  let started = time.monotonic()?
  let captured = run.capture --bytes --timeout=600s @command
  let elapsed = time.monotonic()? - started
  var code = -1
  if let Ok(value) = captured.status.exit_code() {
    code = value
  }
  let usage = captured.status.usage()?
  Ok(CommandResult(
    exit_status: code,
    stdout: captured.stdout,
    stderr: captured.stderr,
    wall_ns: elapsed,
    cpu_ns: usage.user_ns + usage.system_ns,
    max_rss_bytes: usage.max_rss_bytes,
  ))
}

proc measure_round(workload: Workload, prefixes: Map[Str], environment: List[Str]) -> Result[Round, Error] {
  out_root.remove()
  out_root.mkdir()
  for item in workload.stage {
    let target = fp"{item.to}"
    target.parent().mkdir()
    target.write(fp"{item.from}".read_bytes()?)
  }
  var exit_status = 0
  var stdout_text = ""
  var stderr_text = ""
  var wall_ns = 0
  var cpu_ns = 0
  var max_rss = 0
  for step in workload.steps {
    let argv = [resolve_arg(arg, prefixes) for arg in step.argv]
    let result = run_command(argv, environment)?
    if exit_status == 0 and result.exit_status != 0 {
      exit_status = result.exit_status
    }
    stdout_text += result.stdout as Str
    stderr_text += result.stderr as Str
    wall_ns += result.wall_ns
    cpu_ns += result.cpu_ns
    if result.max_rss_bytes > max_rss {
      max_rss = result.max_rss_bytes
    }
  }
  var artifacts: List[Artifact] = []
  if workload.artifact_root != "" {
    artifacts = artifact_list(fp"{workload.artifact_root}")?
  }
  Ok(Round(
    exit_status:,
    stdout_text:,
    stderr_text:,
    artifacts:,
    wall_ns:,
    cpu_ns:,
    max_rss_bytes: max_rss,
  ))
}

proc output_of(workload: Workload, round: Round) -> Result[Output, Error] {
  let normalized = normalize_output(workload, round.stdout_text, round.stderr_text)?
  Ok(Output(
    exit_status: round.exit_status,
    stdout_sha256: bytes.from_text(normalized.stdout).sha256().hex(),
    stdout_bytes: normalized.stdout.byte_len(),
    stderr_sha256: bytes.from_text(normalized.stderr).sha256().hex(),
    stderr_bytes: normalized.stderr.byte_len(),
    artifacts: round.artifacts,
  ))
}

proc measure_instrumented(workload: Workload, prefixes: Map[Str], environment: List[Str]) -> Result[InstrumentedRun, Error] {
  out_root.remove()
  out_root.mkdir()
  reports_root.mkdir()
  for item in workload.stage {
    let target = fp"{item.to}"
    target.parent().mkdir()
    target.write(fp"{item.from}".read_bytes()?)
  }
  var exit_status = 0
  var stdout_text = ""
  var stderr_text = ""
  var wall = 0
  var cpu = 0
  var alloc_count = 0
  var alloc_bytes = 0
  for index in range(workload.steps.len()) {
    let step = workload.steps[index]
    let report_path = if workload.steps.len() == 1 {
      fp"{reports_root}/{workload.id}.json"
    } else {
      fp"{reports_root}/{workload.id}-{index}.json"
    }
    var argv: List[Str] = ["xsht", "runtime-stats", "--json", f"{report_path}", "src/xts.xsh"]
    for arg_index in range(2, step.argv.len()) {
      argv += [resolve_arg(step.argv[arg_index], prefixes)]
    }
    let result = run_command(argv, environment)?
    if exit_status == 0 and result.exit_status != 0 {
      exit_status = result.exit_status
    }
    stdout_text += result.stdout as Str
    stderr_text += result.stderr as Str
    let report = json.decode(report_path.read_text()?)?.require(StatsReport)?
    wall += report.wall_time_ns.run_inclusive
    cpu += report.cpu_time_ns.run_inclusive
    alloc_count += report.execution.alloc_count
    alloc_bytes += report.execution.alloc_bytes
  }
  Ok(InstrumentedRun(
    exit_status:,
    stdout_text:,
    stderr_text:,
    wall_time_ns: wall,
    cpu_time_ns: cpu,
    alloc_count:,
    alloc_bytes:,
  ))
}

pure compare_inputs(expected: Map[Str], actual: Map[Str]) -> List[Str] {
  let baseline_text = json.encode(expected)?
  let current_text = json.encode(actual)?
  if baseline_text != current_text {
    return [f"inputs: baseline {baseline_text}, current {current_text}"]
  }
  []
}

pure compare_artifacts(expected: List[Artifact], actual: List[Artifact]) -> List[Str] {
  let expected_names = [item.name for item in expected]
  let actual_names = [item.name for item in actual]
  if expected_names != actual_names {
    let baseline_text = json.encode(expected_names)?
    let current_text = json.encode(actual_names)?
    return [f"artifacts: baseline {baseline_text}, current {current_text}"]
  }
  collect {
    for index in range(expected.len()) {
      let old = expected[index]
      let now = actual[index]
      if old.sha256 != now.sha256 {
        yield f"artifacts[{old.name}].sha256: baseline {old.sha256}, current {now.sha256}"
      }
      if old.bytes != now.bytes {
        yield f"artifacts[{old.name}].bytes: baseline {old.bytes}, current {now.bytes}"
      }
    }
  }
}

pure compare_gate(expected: Gate, actual: Gate, check_alloc: Bool, check_alloc_count: Bool) -> List[Str] {
  let expected_commands = json.encode(expected.commands)?
  let actual_commands = json.encode(actual.commands)?
  collect {
    if expected_commands != actual_commands {
      yield f"commands: baseline {expected_commands}, current {actual_commands}"
    }
    for item in compare_inputs(expected.inputs, actual.inputs) {
      yield item
    }
    if expected.exit_status != actual.exit_status {
      yield f"exit_status: baseline {expected.exit_status}, current {actual.exit_status}"
    }
    if expected.stdout_sha256 != actual.stdout_sha256 {
      yield f"stdout_sha256: baseline {expected.stdout_sha256}, current {actual.stdout_sha256}"
    }
    if expected.stdout_bytes != actual.stdout_bytes {
      yield f"stdout_bytes: baseline {expected.stdout_bytes}, current {actual.stdout_bytes}"
    }
    if expected.stderr_sha256 != actual.stderr_sha256 {
      yield f"stderr_sha256: baseline {expected.stderr_sha256}, current {actual.stderr_sha256}"
    }
    if expected.stderr_bytes != actual.stderr_bytes {
      yield f"stderr_bytes: baseline {expected.stderr_bytes}, current {actual.stderr_bytes}"
    }
    for item in compare_artifacts(expected.artifacts, actual.artifacts) {
      yield item
    }
    if check_alloc {
      if check_alloc_count {
        for item in allocation_difference("alloc_count", expected.alloc_count, actual.alloc_count) {
          yield item
        }
      }
      for item in allocation_difference("alloc_bytes", expected.alloc_bytes, actual.alloc_bytes) {
        yield item
      }
    }
  }
}

pure selected_workload(id: Str, selected: List[Str]) -> Bool {
  return true when selected.is_empty()
  id in selected
}

pure resolve_arg(arg: Str, prefixes: Map[Str]) -> Str {
  for {key: name, value: prefix} in prefixes {
    let canonical = f"../{name}"
    let directory = f"{canonical}/"
    if arg.starts_with(directory) {
      let rest = arg.byte_slice(directory.byte_len(), arg.byte_len() - directory.byte_len())
      return f"{prefix}/{rest}"
    }
  }
  arg
}

proc sibling_prefixes(root: Path) -> Result[Map[Str], Error] {
  var prefixes: Map[Str] = {}
  for name in ["stuff", "voxl"] {
    let required = if name == "stuff" {
      "crates/stuff-worker/entry.ts"
    } else {
      "web/src/client/main.ts"
    }
    var base = root
    var up = ""
    for _ in range(6) {
      let candidate = fp"{base}/../{name}"
      if fp"{candidate}/{required}".exists() {
        prefixes[name] = f"{up}../{name}"
        break
      }
      base = base / ".."
      up += "../"
    }
  }
  Ok(prefixes)
}

## The reference tsc lib closure directory: XTS_LIB_DIR from the driver's environment when it names a directory beside tsc, else `.work/tmp/climb/package/lib` under the nearest ancestor of the checkout (a lane worktree reaches the primary checkout's scratch).
proc resolve_lib_dir(root: Path) -> Result[Str, Error] {
  if let Ok(found) = e"XTS_LIB_DIR" {
    return Ok(found) when found != "" and fp"{found}/tsc".exists()
  }
  var base = root
  for _ in range(6) {
    let candidate = f"{base}/.work/tmp/climb/package/lib"
    return Ok(candidate) when fp"{candidate}/tsc".exists()
    base = base / ".."
  }
  Ok("")
}

## The esnext lib closure of the reference tsc package: file count, sha256 over sorted `name:sha256(text)` lines, and the XTS environment artifact key over the same sources.
proc lib_closure(lib_dir: Str) -> Result[LibClosure, Error] {
  let sources = standard.load_options(fp"{lib_dir}", resolver.LibraryOptions("esnext", [], false))?
  let hashes: Map[Str] = {source.name: bytes.from_text(source.text).sha256().hex() for source in sources}
  var lines = ""
  for name in [source.name for source in sources] |> sort() {
    let text_sha = hashes.get(name) ?? ""
    lines += f"{name}:{text_sha}\n"
  }
  Ok(LibClosure(
    directory: lib_dir,
    files: sources.len(),
    digest: bytes.from_text(lines).sha256().hex(),
    key: environment_cache.key(sources),
  ))
}

## The lib environment artifact for the key: its digest and, only when the format version and key match, its value and type counts.
proc env_artifact(directory: Path, key: Str) -> Result[EnvArtifact, Error] {
  let path = environment_cache.entry_path(directory, key)
  guard path.exists() and path.is_file() else {
    return Ok(EnvArtifact(bytes: 0, sha256: "", values: 0, types: 0, valid: false))
  }
  let data = path.read_bytes()?
  let digest = data.sha256().hex()
  if let Ok(value) = json.decode(data as Str) {
    if let Ok(artifact) = value.require(environment_cache.Artifact) {
      if artifact.format == environment_cache.format_version and artifact.key == key {
        return Ok(EnvArtifact(bytes: data.len(), sha256: digest, values: artifact.values.len(), types: artifact.types.len(), valid: true))
      }
    }
  }
  Ok(EnvArtifact(bytes: data.len(), sha256: digest, values: 0, types: 0, valid: false))
}

pure lib_text(lib: LibClosure) -> Str {
  f"  lib: {lib.files} esnext files from {lib.directory} sha256 {lib.digest} env key {lib.key}"
}

pure env_cache_text(lib: LibClosure, state: EnvCacheState) -> Str {
  let unchanged = if state.warm_hit { "hit" } else { "miss" }
  f"  env cache: {state.artifact} bytes={state.bytes} values={state.values} types={state.types} warm={unchanged}; lib {lib.files} files sha256 {lib.digest}"
}


var list_only = false
var update_baseline = false
var use_instrumented = true
var warmup = 1
var rounds_override = -1
var json_path = ""
var native_plan = ""
var want_cold = false
var want_warm = false
var want_precompiled = false
var arg_index = 0
let selected: List[Str] = collect {
  while arg_index < args.len() {
  let arg = args[arg_index]
  if arg == "--list" {
    list_only = true
    arg_index += 1
  } else if arg == "--update-baseline" {
    update_baseline = true
    arg_index += 1
  } else if arg == "--no-instrumented" {
    use_instrumented = false
    arg_index += 1
  } else if arg == "--mode" or arg == "--modes" {
    arg_index += 1
    guard arg_index < args.len() else { print $usage_text; exit 2 }
    for name in args[arg_index].split(",") {
      if name == "all" {
        want_cold = true
        want_warm = true
        want_precompiled = true
      } else if name == "cold" {
        want_cold = true
      } else if name == "warm" {
        want_warm = true
      } else if name == "precompiled" {
        want_precompiled = true
      } else {
        print f"unknown mode: {name}"
        exit 2
      }
    }
    arg_index += 1
  } else if arg == "--rounds" {
    arg_index += 1
    guard arg_index < args.len() else { print $usage_text; exit 2 }
    rounds_override = args[arg_index].parse_int() ?? -1
    guard rounds_override >= 1 else { print "--rounds needs a positive integer"; exit 2 }
    arg_index += 1
  } else if arg == "--warmup" {
    arg_index += 1
    guard arg_index < args.len() else { print $usage_text; exit 2 }
    warmup = args[arg_index].parse_int() ?? -1
    guard warmup >= 0 else { print "--warmup needs a non-negative integer"; exit 2 }
    arg_index += 1
  } else if arg == "--native-kit-plan" {
    arg_index += 1
    guard arg_index < args.len() and args[arg_index] != "" and !args[arg_index].starts_with("--") else { print "--native-kit-plan needs a path"; exit 2 }
    guard native_plan == "" else { print "--native-kit-plan specified twice"; exit 2 }
    native_plan = args[arg_index]
    arg_index += 1
  } else if arg == "--json" {
    arg_index += 1
    guard arg_index < args.len() else { print $usage_text; exit 2 }
    json_path = args[arg_index]
    arg_index += 1
  } else if arg == "--workload" {
    arg_index += 1
    var added = 0
    while arg_index < args.len() and !args[arg_index].starts_with("--") {
      yield args[arg_index]
      added += 1
      arg_index += 1
    }
    guard added > 0 else { print "--workload needs at least one id"; exit 2 }
  } else {
    print f"unknown argument: {arg}"
    print $usage_text
    exit 2
  }
  }
}

for id in selected {
  var known = false
  for workload in workload_list {
    if workload.id == id {
      known = true
    }
  }
  guard known else {
    print f"unknown workload: {id}"
    exit 2
  }
}

if list_only {
  for workload in workload_list {
    print $workload.id
  }
  exit 0
}

let no_mode = !want_cold and !want_warm and !want_precompiled
let selected_modes = chosen_modes(want_cold or no_mode, want_warm, want_precompiled)
let mode_names = [mode_name(mode) for mode in selected_modes]

guard native_plan == "" or ("precompiled" in mode_names and ([id for id in native_rows.keys() if selected_workload(id, selected)] |> any { . != "" })) else {
  print "--native-kit-plan requires precompiled mode and an admitted native row (xts-emit-project, xts-emit-tinyspy, xts-transpile-tinyspy, xts-bundle-tinyspy, stuff-worker-transpile, stuff-dashboard-transpile, voxl-bundles)"
  exit 2
}

guard !(update_baseline and ("warm" in mode_names or "precompiled" in mode_names)) else {
  print "--update-baseline is cold-only: pass --mode cold or drop --mode"
  exit 2
}
guard !(update_baseline and !use_instrumented) else {
  print "--update-baseline needs instrumented runs; drop --no-instrumented"
  exit 2
}

let cwd = fs.cwd()?
let root = path.absolute(cwd)?
let tools = root / ".work" / "tools"
let xsh_tool = tools / "xsh"
let xsht_tool = tools / "xsht"
guard xsh_tool.exists() and xsht_tool.exists() else {
  print "missing pinned tools under .work/tools: run dev/acquire --offline"
  exit 2
}

if !update_baseline and !baseline_path.exists() {
  print "missing dev/perf/consumers.baseline.jsonl: run with --update-baseline to create it"
  exit 2
}

var baseline: Map[Gate] = {}
if baseline_path.exists() {
  for line in baseline_path.read_lines()? {
    continue when line.trim() == ""
    let row = json.decode(line)?.require(Gate)?
    baseline[row.id] = row
  }
}

let prefixes = sibling_prefixes(root)?

perf_root.mkdir()
let before = host_state()?
print f"host: {before.hostname} {before.sysname} {before.release} {before.machine} uptime={before.uptime_seconds}s"
print f"load before: {before.load_one} {before.load_five} {before.load_fifteen}"

var updated_rows: Map[Gate] = {}
var gate_failed = false
var mode_results: List[ModeResult] = []

for mode in selected_modes {
  let mode_label = mode_name(mode)
  var results: List[WorkloadResult] = []
  for workload in workload_list {
    guard selected_workload(workload.id, selected) else {
      continue
    }
    var missing = ""
    for requirement in workload.requires {
      let resolved_requirement = resolve_arg(requirement, prefixes)
      guard fp"{resolved_requirement}".exists() else {
        missing = requirement
        break
      }
    }
    var lib_dir = ""
    if missing == "" and workload.lib_env {
      lib_dir = resolve_lib_dir(root)?
      if lib_dir == "" { missing = lib_requirement }
    }
    if missing != "" {
      print f"{workload.id}: skipped (no checkout: {missing})"
      results += [WorkloadResult(
        id: workload.id,
        mode: mode_label,
        skipped: true,
        reason: f"no checkout: {missing}",
        rounds: 0,
        exit_status: 0,
        stdout_sha256: "",
        stdout_bytes: 0,
        stderr_sha256: "",
        stderr_bytes: 0,
        artifacts: [],
        samples: [],
        wall_ns_median: 0,
        wall_ns_min: 0,
        wall_ns_max: 0,
        cpu_ns_median: 0,
        max_rss_bytes: 0,
        instrumented: null,
        receipt: null,
        precompiled: null,
        lib: null,
        env_cache: null,
        gate: "skipped",
        differences: [],
      )]
      continue
    }
    if mode == .Precompiled {
      if native_plan != "" and workload.id in native_rows {
        let steps = native_rows[workload.id]
        guard workload.steps.len() == steps.len()
          and [step.argv for step in workload.steps] == [["xsh", "src/xts.xsh", "--", @argv] for argv in steps] else { eprint "native acceptance row contract changed"; exit 3 }
        guard workload.id in baseline else { eprint "native acceptance requires the existing baseline row"; exit 3 }
        let inputs = input_hashes(workload.inputs, prefixes)?
        let expected = baseline[workload.id]
        guard compare_inputs(expected.inputs, inputs).is_empty() and expected.commands == [step.argv for step in workload.steps] else {
          eprint "native acceptance input/command baseline differs"
          exit 3
        }
        let rounds = if rounds_override > 0 { rounds_override } else { 5 }
        out_root.remove()
        out_root.mkdir()
        for item in workload.stage {
          let target = fp"{item.to}"
          target.parent().mkdir()
          target.write(fp"{item.from}".read_bytes()?)
        }
        let qualified = native_acceptance.qualify(fp"{native_plan}", root, xsh_tool.resolve()?, rounds, warmup, steps, workload.artifact_root)?
        let samples: List[Sample] = [Sample(wall_ns: arm.wall_ns, cpu_ns: arm.cpu_ns, max_rss_bytes: arm.max_rss_bytes, receipt: null) for arm in qualified.runs]
        let first = qualified.runs[0]
        let reference = output_of(workload, Round(exit_status: first.status, stdout_text: first.stdout as Str,
          stderr_text: first.stderr as Str, artifacts: qualified.artifacts, wall_ns: first.wall_ns, cpu_ns: first.cpu_ns, max_rss_bytes: first.max_rss_bytes))?
        let actual = Gate(id: workload.id, commands: [step.argv for step in workload.steps], inputs: input_hashes(workload.inputs, prefixes)?,
          ...reference, alloc_count: null, alloc_bytes: null)
        let differences = compare_gate(expected, actual, false, false)
        let gate = if differences.is_empty() { "ok" } else { "failed" }
        if gate == "failed" { gate_failed = true }
        let walls = [sample.wall_ns for sample in samples] |> sort |> collect()
        let cpus = [sample.cpu_ns for sample in samples] |> sort |> collect()
        let rss = [sample.max_rss_bytes for sample in samples] |> sort |> collect()
        let precompiled = PrecompiledStatus(gate == "ok", if gate == "ok" { "actual installed native proof and parity" } else { "native baseline differs" })
        print f"{workload.id}: precompiled actual installed execution gate={gate} rounds={rounds}"
        for difference in differences { print f"  diff: {difference}" }
        results += [WorkloadResult(id: workload.id, mode: mode_label, skipped: false, reason: "", rounds:,
          ...reference, samples:, wall_ns_median: walls[walls.len() / 2], wall_ns_min: walls[0], wall_ns_max: walls[-1],
          cpu_ns_median: cpus[cpus.len() / 2], max_rss_bytes: rss[-1], instrumented: null, receipt: null,
          precompiled:, native_evidence: qualified.evidence, lib: null, env_cache: null, gate:, differences:)]
        continue
      }
      let reason = if native_plan == "" { no_native_plan } else { "no qualified native entry route for this workload" }
      let precompiled = PrecompiledStatus(false, reason)
      print f"{workload.id}: precompiled unavailable ({precompiled.reason})"
      results += [WorkloadResult(
        id: workload.id,
        mode: mode_label,
        skipped: false,
        reason: "",
        rounds: 0,
        exit_status: 0,
        stdout_sha256: "",
        stdout_bytes: 0,
        stderr_sha256: "",
        stderr_bytes: 0,
        artifacts: [],
        samples: [],
        wall_ns_median: 0,
        wall_ns_min: 0,
        wall_ns_max: 0,
        cpu_ns_median: 0,
        max_rss_bytes: 0,
        instrumented: null,
        receipt: null,
        precompiled:,
        lib: null,
        env_cache: null,
        gate: "unavailable",
        differences: [],
      )]
      continue
    }
    let rounds = if rounds_override > 0 {
      rounds_override
    } else if workload.long {
      5
    } else {
      7
    }
    let inputs = input_hashes(workload.inputs, prefixes)?
    let commands = [step.argv for step in workload.steps]
    var lib_info: LibClosure? = null
    if lib_dir != "" {
      lib_info = lib_closure(lib_dir)?
    }
    let cache_dir = root / ".work" / "tmp" / "perf" / "prepared-cache" / workload.id
    let receipt_path = root / ".work" / "tmp" / "perf" / "receipts" / f"{workload.id}.jsonl"
    var environment = cold_env()
    if mode == .Warm {
      let prepared_root = root / ".work" / "tmp" / "perf" / "prepared-cache"
      let receipts_root = root / ".work" / "tmp" / "perf" / "receipts"
      prepared_root.mkdir()
      receipts_root.mkdir()
      cache_dir.remove()
      receipt_path.remove()
      environment = warm_env(cache_dir, receipt_path)
    }
    if lib_dir != "" {
      environment += [f"XTS_LIB_DIR={lib_dir}"]
    }
    var env_cache_dir = ""
    if workload.lib_env and mode == .Warm {
      let env_dir = root / ".work" / "tmp" / "perf" / "env-cache" / workload.id
      env_dir.remove()
      env_cache_dir = f"{env_dir}"
      environment += [f"XTS_ENV_CACHE={env_cache_dir}"]
    }
    for _ in range(warmup) {
      let _ = measure_round(workload, prefixes, environment)?
    }
    var env_artifact_before: EnvArtifact? = null
    if env_cache_dir != "" and lib_info != null {
      env_artifact_before = env_artifact(fp"{env_cache_dir}", lib_info.key)?
    }
    var differences: List[Str] = []
    var samples: List[Sample] = []
    var receipt_seen = 0
    if mode == .Warm {
      receipt_seen = receipt_line_count(receipt_path)?
    }
    let round0 = measure_round(workload, prefixes, environment)?
    let reference = output_of(workload, round0)?
    let first = sample_after(round0, mode, receipt_path, receipt_seen)?
    samples += [first.sample]
    receipt_seen = first.seen
    for round_index in range(1, rounds) {
      let round = measure_round(workload, prefixes, environment)?
      let output = output_of(workload, round)?
      if json.encode(output)? != json.encode(reference)? {
        differences += [f"round {round_index + 1}: output differs from the first round"]
      }
      let next = sample_after(round, mode, receipt_path, receipt_seen)?
      samples += [next.sample]
      receipt_seen = next.seen
    }
    var env_cache_state: EnvCacheState? = null
    if env_cache_dir != "" and lib_info != null {
      let entry = environment_cache.entry_path(fp"{env_cache_dir}", lib_info.key)
      let after = env_artifact(fp"{env_cache_dir}", lib_info.key)?
      var unchanged = false
      if env_artifact_before != null {
        unchanged = env_artifact_before.valid and after.valid and env_artifact_before.sha256 == after.sha256
      }
      env_cache_state = EnvCacheState(
        directory: env_cache_dir,
        artifact: f"{entry}",
        bytes: after.bytes,
        sha256: after.sha256,
        values: after.values,
        types: after.types,
        warm_hit: unchanged,
      )
    }
    var instrumented_stats: InstrumentedStats? = null
    if mode == .Cold and workload.instrumented and use_instrumented {
      let ins = measure_instrumented(workload, prefixes, environment)?
      let ins_stdout = bytes.from_text(ins.stdout_text).sha256().hex()
      if ins.exit_status != reference.exit_status or ins_stdout != reference.stdout_sha256 {
        differences += ["instrumented run: exit status or stdout differs from the plain run"]
      }
      instrumented_stats = InstrumentedStats(
        wall_time_ns: ins.wall_time_ns,
        cpu_time_ns: ins.cpu_time_ns,
        alloc_count: ins.alloc_count,
        alloc_bytes: ins.alloc_bytes,
      )
    }
    var alloc_count: Int? = null
    var alloc_bytes: Int? = null
    if instrumented_stats != null {
      alloc_count = instrumented_stats.alloc_count
      alloc_bytes = instrumented_stats.alloc_bytes
    }
    let actual_gate = Gate(
      id: workload.id,
      commands:,
      inputs:,
      ...reference,
      alloc_count:,
      alloc_bytes:,
    )
    let check_alloc = mode == .Cold and use_instrumented
    var gate_status = "ok"
    if update_baseline {
      if differences.is_empty() {
        updated_rows[workload.id] = actual_gate
        gate_status = "updated"
      } else {
        gate_failed = true
        gate_status = "failed"
      }
    } else if !(workload.id in baseline) {
      differences += ["no baseline row (run with --update-baseline to record one)"]
      gate_failed = true
      gate_status = "failed"
    } else {
      let expected = baseline[workload.id]
      for item in compare_gate(expected, actual_gate, check_alloc, workload.alloc_count_gated) {
        differences += [item]
      }
      if !differences.is_empty() {
        gate_failed = true
        gate_status = "failed"
      }
    }
    let walls = [sample.wall_ns for sample in samples] |> sort |> collect()
    let cpus = [sample.cpu_ns for sample in samples] |> sort |> collect()
    let median_wall = walls[walls.len() / 2]
    let min_wall = walls[0]
    let max_wall = walls[-1]
    let median_cpu = cpus[cpus.len() / 2]
    var peak_rss = 0
    for sample in samples {
      if sample.max_rss_bytes > peak_rss {
        peak_rss = sample.max_rss_bytes
      }
    }
    let wall_med_text = format_ms(median_wall)
    let wall_min_text = format_ms(min_wall)
    let wall_max_text = format_ms(max_wall)
    let cpu_med_text = format_ms(median_cpu)
    let rss_text = format_mb(peak_rss)
    print f"{workload.id}: mode={mode_label} rounds={rounds} wall_ms={wall_med_text} [{wall_min_text}..{wall_max_text}] cpu_ms={cpu_med_text} rss_mb={rss_text} exit={reference.exit_status} gate={gate_status}"
    if instrumented_stats != null {
      let ins_wall = format_ms(instrumented_stats.wall_time_ns)
      let ins_cpu = format_ms(instrumented_stats.cpu_time_ns)
      print f"  instrumented: wall_ms={ins_wall} cpu_ms={ins_cpu} alloc_count={instrumented_stats.alloc_count} alloc_bytes={instrumented_stats.alloc_bytes}"
    } else if mode == .Cold and workload.instrumented and !use_instrumented {
      print "  instrumented: skipped (--no-instrumented)"
    }
    if mode == .Cold and workload.instrumented and use_instrumented and !workload.alloc_count_gated {
      print "  alloc_count: recorded, not gated (see dev/perf/README.md)"
    }
    let last_receipt = samples[-1].receipt
    if last_receipt != null {
      print receipt_text(last_receipt)
    }
    if lib_info != null {
      if env_cache_state != null {
        print env_cache_text(lib_info, env_cache_state)
      } else {
        print lib_text(lib_info)
      }
    }
    for difference in differences {
      print f"  diff: {difference}"
    }
    results += [WorkloadResult(
      id: workload.id,
      mode: mode_label,
      skipped: false,
      reason: "",
      rounds:,
      ...reference,
      samples:,
      wall_ns_median: median_wall,
      wall_ns_min: min_wall,
      wall_ns_max: max_wall,
      cpu_ns_median: median_cpu,
      max_rss_bytes: peak_rss,
      instrumented: instrumented_stats,
      receipt: last_receipt,
      precompiled: null,
      lib: lib_info,
      env_cache: env_cache_state,
      alloc_count_gated: workload.alloc_count_gated,
      gate: gate_status,
      differences:,
    )]
  }
  if mode == .Precompiled {
    let unavailable = [row for row in results if !row.skipped and row.gate == "unavailable"]
    let qualified = [row for row in results if row.gate == "ok"]
    let failed = [row for row in results if row.gate == "failed"]
    print f"precompiled: {qualified.len()} workloads qualified; {unavailable.len()} workloads unavailable; {failed.len()} failed"
  }
  mode_results += [ModeResult(mode_label, results)]
}

let after = host_state()?
print f"load after: {after.load_one} {after.load_five} {after.load_fifteen} uptime={after.uptime_seconds}s"

if selected_modes.len() > 1 {
  print "summary (wall_ms/cpu_ms/rss_mb, receipt from the last measured warm round):"
  for workload in workload_list {
    guard selected_workload(workload.id, selected) else {
      continue
    }
    var line = f"{workload.id}:"
    let cold_row = result_for(mode_results, "cold", workload.id)
    let warm_row = result_for(mode_results, "warm", workload.id)
    let pre_row = result_for(mode_results, "precompiled", workload.id)
    if cold_row != null {
      if cold_row.skipped {
        line += " cold=skipped"
      } else {
        line += f" cold wall={format_ms(cold_row.wall_ns_median)} cpu={format_ms(cold_row.cpu_ns_median)} rss={format_mb(cold_row.max_rss_bytes)} gate={cold_row.gate}"
      }
    }
    if warm_row != null {
      if warm_row.skipped {
        line += " warm=skipped"
      } else {
        line += f" warm wall={format_ms(warm_row.wall_ns_median)} cpu={format_ms(warm_row.cpu_ns_median)} rss={format_mb(warm_row.max_rss_bytes)} gate={warm_row.gate}"
        if warm_row.receipt != null {
          line += f" receipt={warm_row.receipt.last_lookup} hit={warm_row.receipt.hits} miss={warm_row.receipt.misses} other={warm_row.receipt.other} proof={warm_row.receipt.last_proof}"
        }
        if warm_row.env_cache != null {
          let env_word = if warm_row.env_cache.warm_hit { "hit" } else { "miss" }
          line += f" env_cache={env_word}"
        }
      }
    }
    if cold_row != null and warm_row != null and !cold_row.skipped and !warm_row.skipped {
      line += f" warm/cold={ratio_text(cold_row.wall_ns_median, warm_row.wall_ns_median)}"
    }
    if pre_row != null {
      if pre_row.skipped {
        line += " precompiled=skipped"
      } else if pre_row.precompiled != null {
        let state = if pre_row.precompiled.available { "available" } else { "unavailable" }
        line += f" precompiled={state}"
      }
    }
    print $line
  }
}

if update_baseline {
  let rows = collect {
    for workload in workload_list {
      if workload.id in updated_rows {
        yield updated_rows[workload.id]
      } else if workload.id in baseline {
        yield baseline[workload.id]
      }
    }
  }
  let lines = [json.encode(row)? for row in rows]
  baseline_path.write_lines(lines)
  print f"baseline updated: {rows.len()} rows in dev/perf/consumers.baseline.jsonl"
}
if gate_failed {
  print "gate: failed"
} else if !update_baseline {
  print "gate: ok"
}

if json_path != "" {
  let report = Report(
    host_before: before,
    host_after: after,
    warmup:,
    modes: [mode_name(mode) for mode in selected_modes],
    results: mode_results,
  )
  let target = fp"{json_path}"
  target.parent().mkdir()
  target.write(json.encode(report, pretty: true)? + "\n")
  print f"report: {json_path}"
}

exit 1 if gate_failed
exit 0
