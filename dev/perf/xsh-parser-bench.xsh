##! XSH parser-producer acceptance benchmark (pinned, reproducible).
##!
##! Measures XSH's record/representation efficiency on XTS's real parser workload. Run from the
##! repository root with the XSH pair to test in .work/tools (or pass --xsh/--xsht):
##!
##!   xsh dev/perf/xsh-parser-bench.xsh [--only parse,records,warm] [--json PATH]
##!       [--n1 10] [--n2 50] [--rounds 3] [--xsh PATH] [--xsht PATH]
##!
##! Sections:
##!   parse    steady-state allocations/bytes and execution wall per parse pass for pinned
##!            in-repo TypeScript sources: steady = (stats(N2) - stats(N1)) / (N2 - N1), where
##!            stats(N) are `xsht runtime-stats --json` execution counters for N parse passes in
##!            one process under a warm XSH_PREPARED_CACHE.
##!   records  per-construct allocation cost for the record shapes the parser builds:
##!            (stats(N2) - stats(N1)) / (N2 - N1) for N1=100, N2=1100 iterations in one process.
##!   warm     whole-row warm wall (median of --rounds plain `xsh src/xts.xsh -- ...` runs after
##!            one warmup run, warm prepared-cache hit) for the parse-heavy consumer rows:
##!            tinyspy emit/transpile, mitt emit/transpile, voxl bundles (voxl needs
##!            ../voxl/web/src and is skipped with a note when absent).
##!
##! Acceptance (XSH-737): tinyspy-test parse steady-state <= 50% of 363,884 allocs/pass
##! (<= 181,942) with byte-identical XTS output and unchanged COW semantics. See
##! dev/perf/xsh-parser-bench.md for the method, pins and report format.
##!
##! Hidden driver modes (invoked by this script through `xsht runtime-stats --json OUT <this> --`):
##!   --drive parse FILE N       parse FILE N times in one process
##!   --drive record NAME N      run record probe NAME N times in one process

use src.core.model
use src.parser.parser
use src.scanner.scanner

type Folded = {kind: Str, value: Int}

type Pin = {name: Str, sha256: Str, bytes: Int}
type ParseSpec = {row: Str, file: Str, baseline_allocs: Int}
type RecordSpec = {name: Str, what: Str}
type Stage = {from: Str, to: Str}
type WarmSpec = {row: Str, requires: Str, stage: List[Stage], steps: List[List[Str]]}

type ParseRow = {
  row: Str,
  file: Str,
  bytes: Int,
  n1: Int,
  n2: Int,
  alloc_n1: Int,
  alloc_n2: Int,
  steady_allocs: Int,
  bytes_n1: Int,
  bytes_n2: Int,
  steady_bytes: Int,
  steady_exec_ns: Int,
  baseline_allocs: Int,
  ratio_permille: Int,
}
type RecordRow = {
  name: Str,
  what: Str,
  n1: Int,
  n2: Int,
  alloc_n1: Int,
  alloc_n2: Int,
  allocs_iter_x10: Int,
  bytes_n1: Int,
  bytes_n2: Int,
  bytes_iter_x10: Int,
}
type WarmRow = {row: Str, rounds: Int, walls_ms: List[Int], median_ms: Int, hit: Bool}
type BenchReport = {
  tool: Str,
  version: Int,
  xsh: Str,
  xsht: Str,
  n1: Int,
  n2: Int,
  rounds: Int,
  pins: List[Pin],
  parse: List[ParseRow],
  records: List[RecordRow],
  warm: List[WarmRow],
  notes: List[Str],
}

type AllocStats = {alloc_count: Int, alloc_bytes: Int}
type TimeStats = {run_inclusive: Int, execution_exclusive: Int, preparation_inclusive: Int}
type StatsReport = {
  status: Int,
  stdout_bytes: Int,
  stderr_bytes: Int,
  execution: AllocStats,
  wall_time_ns: TimeStats,
}

const TOOL_VERSION = 1
const TINYSPY_BASELINE_ALLOCS = 363884
const TINYSPY_TARGET_ALLOCS = 181942
const RECORD_N1 = 100
const RECORD_N2 = 1100
const usage = "usage: xsh dev/perf/xsh-parser-bench.xsh [--only parse,records,warm] [--json PATH] [--n1 N] [--n2 N] [--rounds N] [--xsh PATH] [--xsht PATH]"
const work_root = ".work/tmp/xsh-parser-bench"
const driver = "dev/perf/xsh-parser-bench.xsh"
const xsh_path_default = ".work/tools/xsh"
const xsht_path_default = ".work/tools/xsht"

# ---------------- driver modes ----------------

if args.len() >= 2 and args[0] == "--drive" {
  let mode = args[1]
  if mode == "parse" and args.len() == 4 {
    let path = args[2]
    let passes = args[3].parse_int() ?? 1
    let text = fp"{path}".read_text()?
    let name = path.split("/")[-1]
    var out = ""
    for _ in range(passes) {
      let parsed = parser.parse(model.Source(id: model.FileId(0), name:, text:))
      out = f"statements={parsed.statements.len()} diagnostics={parsed.diagnostics.len()}"
    }
    print f"{out} bytes={text.byte_len()}"
    exit 0
  }
  if mode == "record" and args.len() == 4 {
    let probe = args[2]
    let n = args[3].parse_int() ?? 100
    var c = 0
    if probe == "span" {
      for i in range(n) {
        let sp = model.Span(start: i, end: i + 1)
        c += sp.end
      }
    } else if probe == "payload" {
      for _ in range(n) {
        let v = model.ReadName("x")
        c += if v is .ReadName(_) { 1 } else { 0 }
      }
    } else if probe == "statement" {
      for _ in range(n) {
        let st = model.Statement(kind: model.Identity, span: model.Span(start: 0, end: 1), name: "a", annotation: "", value: "0", specifier: "")
        c += st.span.end
      }
    } else if probe == "list" {
      for i in range(n) {
        let xs: List[model.Span] = [model.Span(start: i, end: i)]
        c += xs.len()
      }
    } else if probe == "fieldwrite" or probe == "spread" {
      let source = model.Source(id: model.FileId(0), name: "p.ts", text: "const x = foo.bar(1) + 2;\n")
      var cur = scanner.first(source)
      for _ in range(n) {
        if probe == "fieldwrite" {
          cur.context.async_context = 1
          cur.context.async_context = 0
        } else {
          cur = {...cur, context: {...cur.context, async_context: 1}}
          cur.context.async_context = 0
        }
      }
      c += cur.end
    } else if probe == "map_assign" or probe == "map_rebuild" {
      var known: Map[Folded] = {[f"k{i}"]: Folded("int", i) for i in range(100)}
      let base = known
      var cur = base
      for i in range(n) {
        if probe == "map_assign" {
          var merged = cur
          merged[f"k{i % 100}"] = Folded("int", i + 1)
          cur = merged
        } else {
          var rebuilt: Map[Folded] = {kname: value for {key: kname, value} in cur}
          rebuilt[f"k{i % 100}"] = Folded("int", i + 1)
          cur = rebuilt
        }
      }
      c += cur.len()
    } else {
      print f"unknown record probe: {probe}"
      exit 2
    }
    print f"{probe} n={n} c={c}"
    exit 0
  }
  print "usage: xsh dev/perf/xsh-parser-bench.xsh -- --drive parse FILE N | --drive record NAME N"
  exit 2
}

# ---------------- report mode ----------------

proc file_sha(path: Path) -> Str {
  if let Ok(digest) = hash.sha256(path) { return digest.hex() }
  "missing"
}

proc file_bytes(path: Path) -> Int {
  if let Ok(data) = path.read_bytes() { return data.len() }
  0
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

proc instrument(env: List[Str], xsht: Str, report: Path, driver_path: Str, extra: List[Str]) -> Result[StatsReport, Error] {
  if report.exists() { report.remove() }
  let command = [@env, xsht, "runtime-stats", "--json", f"{report}", driver_path, "--", @extra]
  let captured = run.capture --bytes --timeout=600s @command
  var exit = -1
  if let Ok(value) = captured.status.exit_code() { exit = value }
  if exit != 0 {
    return Err(error.failure(f"xsht runtime-stats exited {exit}: {(captured.stderr as Str).trim()}"))
  }
  let text = report.read_text()?
  let decoded = json.decode(text)?.require(StatsReport)?
  Ok(decoded)
}

proc timed_run(env: List[Str], argv: List[Str]) -> Result[Int, Error] {
  let command = [@env, @argv]
  let started = time.monotonic()?
  let captured = run.capture --bytes --timeout=600s @command
  let elapsed = time.monotonic()? - started
  var exit = -1
  if let Ok(value) = captured.status.exit_code() { exit = value }
  if exit != 0 {
    return Err(error.failure(f"warm step failed (exit {exit}): {(captured.stderr as Str).trim()}"))
  }
  Ok(elapsed)
}

proc parse_row(env: List[Str], xsht: Str, n1: Int, n2: Int, root: Str, spec: ParseSpec) -> Result[ParseRow, Error] {
  guard fp"{spec.file}".exists() else { return Err(error.failure(f"missing fixture {spec.file}")) }
  let r1 = instrument(env, xsht, fp"{root}/stats-parse-{spec.row}-n1.json", driver, ["--drive", "parse", spec.file, f"{n1}"])?
  let r2 = instrument(env, xsht, fp"{root}/stats-parse-{spec.row}-n2.json", driver, ["--drive", "parse", spec.file, f"{n2}"])?
  guard r1.status == 0 and r2.status == 0 else {
    return Err(error.failure(f"parse driver failed for {spec.row}: status {r1.status}/{r2.status}"))
  }
  let span = n2 - n1
  let steady_allocs = (r2.execution.alloc_count - r1.execution.alloc_count) / span
  let steady_bytes = (r2.execution.alloc_bytes - r1.execution.alloc_bytes) / span
  let steady_exec_ns = (r2.wall_time_ns.execution_exclusive - r1.wall_time_ns.execution_exclusive) / span
  var ratio_permille = 0
  if spec.baseline_allocs > 0 { ratio_permille = steady_allocs * 1000 / spec.baseline_allocs }
  let row = ParseRow(
    row: spec.row,
    file: spec.file,
    bytes: file_bytes(fp"{spec.file}"),
    n1:,
    n2:,
    alloc_n1: r1.execution.alloc_count,
    alloc_n2: r2.execution.alloc_count,
    steady_allocs:,
    bytes_n1: r1.execution.alloc_bytes,
    bytes_n2: r2.execution.alloc_bytes,
    steady_bytes:,
    steady_exec_ns:,
    baseline_allocs: spec.baseline_allocs,
    ratio_permille:,
  )
  print f"  {spec.row}: steady_allocs={steady_allocs} steady_bytes={steady_bytes} steady_exec_ns={steady_exec_ns} baseline={spec.baseline_allocs} ratio_permille={ratio_permille} alloc_n1={r1.execution.alloc_count} alloc_n2={r2.execution.alloc_count}"
  Ok(row)
}

proc record_row(env: List[Str], xsht: Str, root: Str, spec: RecordSpec) -> Result[RecordRow, Error] {
  let r1 = instrument(env, xsht, fp"{root}/stats-record-{spec.name}-n1.json", driver, ["--drive", "record", spec.name, f"{RECORD_N1}"])?
  let r2 = instrument(env, xsht, fp"{root}/stats-record-{spec.name}-n2.json", driver, ["--drive", "record", spec.name, f"{RECORD_N2}"])?
  guard r1.status == 0 and r2.status == 0 else {
    return Err(error.failure(f"record driver failed for {spec.name}: status {r1.status}/{r2.status}"))
  }
  let span = RECORD_N2 - RECORD_N1
  let alloc_delta = r2.execution.alloc_count - r1.execution.alloc_count
  let bytes_delta = r2.execution.alloc_bytes - r1.execution.alloc_bytes
  let row = RecordRow(
    ...spec,
    n1: RECORD_N1,
    n2: RECORD_N2,
    alloc_n1: r1.execution.alloc_count,
    alloc_n2: r2.execution.alloc_count,
    allocs_iter_x10: alloc_delta * 10 / span,
    bytes_n1: r1.execution.alloc_bytes,
    bytes_n2: r2.execution.alloc_bytes,
    bytes_iter_x10: bytes_delta * 10 / span,
  )
  print f"  {spec.name}: allocs_iter_x10={alloc_delta * 10 / span} bytes_iter_x10={bytes_delta * 10 / span}"
  Ok(row)
}

var xsh_path = xsh_path_default
var xsht_path = xsht_path_default
var json_out = ""
var only = "parse,records,warm"
var n1_arg = 10
var n2_arg = 50
var rounds_arg = 3

var arg_index = 0
while arg_index < args.len() {
  let arg = args[arg_index]
  if arg == "--xsh" and arg_index + 1 < args.len() {
    arg_index += 1
    xsh_path = args[arg_index]
  } else if arg == "--xsht" and arg_index + 1 < args.len() {
    arg_index += 1
    xsht_path = args[arg_index]
  } else if arg == "--json" and arg_index + 1 < args.len() {
    arg_index += 1
    json_out = args[arg_index]
  } else if arg == "--only" and arg_index + 1 < args.len() {
    arg_index += 1
    only = args[arg_index]
  } else if arg == "--n1" and arg_index + 1 < args.len() {
    arg_index += 1
    n1_arg = args[arg_index].parse_int() ?? -1
  } else if arg == "--n2" and arg_index + 1 < args.len() {
    arg_index += 1
    n2_arg = args[arg_index].parse_int() ?? -1
  } else if arg == "--rounds" and arg_index + 1 < args.len() {
    arg_index += 1
    rounds_arg = args[arg_index].parse_int() ?? -1
  } else if arg == "--help" or arg == "-h" {
    print $usage
    exit 0
  } else {
    print f"xsh-parser-bench: unknown argument: {arg}"
    print $usage
    exit 2
  }
  arg_index += 1
}
guard n1_arg > 0 and n2_arg > n1_arg else { print "--n1 and --n2 must be positive integers with n2 > n1"; exit 2 }
guard rounds_arg > 0 else { print "--rounds must be positive"; exit 2 }

let sections = only.split(",")
let want_parse = "parse" in sections or "all" in sections
let want_records = "records" in sections or "all" in sections
let want_warm = "warm" in sections or "all" in sections

if !p".work/tmp".exists() { p".work/tmp".mkdir() }
let work = fp"{work_root}"
if work.exists() { work.remove() }
work.mkdir()

let xsh_abs = fp"{xsh_path}"
let xsh_dir = f"{xsh_abs.parent()}"
let base_env = ["/usr/bin/env", "-i", f"PATH={xsh_dir}:/usr/bin:/bin", "TMPDIR=.work/tmp", "XSH_MODULE_PATH=."]
# XSH_PREPARED_CACHE must be an absolute path; xsh creates the directory itself with mode 0700.
let absolute_root = path.absolute(fs.cwd()?)?
let cache_dir = f"{absolute_root}/{work_root}/prepared-cache"
let absolute_receipt_root = f"{absolute_root}/{work_root}"
let stats_env = [@base_env, f"XSH_PREPARED_CACHE={cache_dir}"]

let xsh_version = version_of(base_env, xsh_path)?
let xsht_version = version_of(base_env, xsht_path)?
print f"xsh-parser-bench v{TOOL_VERSION}: {xsh_version}; {xsht_version}"

var notes: List[Str] = []
notes += ["steady = (stats(N2) - stats(N1)) / (N2 - N1) from `xsht runtime-stats --json` execution counters; the driver script runs N passes/iterations in one process under a warm XSH_PREPARED_CACHE"]
notes += [f"tinyspy-test baseline {TINYSPY_BASELINE_ALLOCS} allocs/pass (XTS 49c7eaa2, round 55); XSH-737 acceptance target <= {TINYSPY_TARGET_ALLOCS} allocs/pass (50%) with byte-identical XTS output and unchanged COW semantics"]
notes += ["alloc counts are deterministic on the parse path (+-10% variance); wall time is noisy under host load and is informational only"]

let pins = [
  Pin(name: "fixture:tests/external/tinyspy/test/index.test.ts", sha256: file_sha(fp"tests/external/tinyspy/test/index.test.ts"), bytes: file_bytes(fp"tests/external/tinyspy/test/index.test.ts")),
  Pin(name: "fixture:tests/external/tinyspy/src/spyOn.ts", sha256: file_sha(fp"tests/external/tinyspy/src/spyOn.ts"), bytes: file_bytes(fp"tests/external/tinyspy/src/spyOn.ts")),
  Pin(name: "fixture:tests/external/mitt/src/index.ts", sha256: file_sha(fp"tests/external/mitt/src/index.ts"), bytes: file_bytes(fp"tests/external/mitt/src/index.ts")),
  Pin(name: "driver:dev/perf/xsh-parser-bench.xsh", sha256: file_sha(fp"dev/perf/xsh-parser-bench.xsh"), bytes: file_bytes(fp"dev/perf/xsh-parser-bench.xsh")),
]

let parse_specs = [
  ParseSpec(row: "tinyspy-test", file: "tests/external/tinyspy/test/index.test.ts", baseline_allocs: TINYSPY_BASELINE_ALLOCS),
  ParseSpec(row: "tinyspy-spyon", file: "tests/external/tinyspy/src/spyOn.ts", baseline_allocs: 0),
  ParseSpec(row: "mitt-index", file: "tests/external/mitt/src/index.ts", baseline_allocs: 0),
]

let parse_rows: List[ParseRow] = collect {
  if want_parse {
    print f"parse steady-state (N1={n1_arg}, N2={n2_arg} passes in one process; steady = (stats(N2) - stats(N1)) / (N2 - N1))"
    for spec in parse_specs {
      yield parse_row(stats_env, xsht_path, n1_arg, n2_arg, work_root, spec)?
    }
  }
}

let record_specs = [
  RecordSpec(name: "span", what: "model.Span(i, i+1) — two-field record"),
  RecordSpec(name: "payload", what: "model.ReadName(\"x\") — enum payload record"),
  RecordSpec(name: "statement", what: "model.Statement — 12-field statement record"),
  RecordSpec(name: "list", what: "[model.Span(i, i)] — one-element list of a two-field record (includes the Span)"),
  RecordSpec(name: "fieldwrite", what: "two field writes per iteration on a shared CursorContext (cur.context.f = v)"),
  RecordSpec(name: "spread", what: "{...cur, context: {...cur.context, f: 1}} record spread plus one field write per iteration"),
  RecordSpec(name: "map_assign", what: "m[k] = v updating an existing key on a shared 100-entry Map (persistent copy)"),
  RecordSpec(name: "map_rebuild", what: "{k: v for {k, v} in m} comprehension rebuild of a 100-entry Map plus one assign"),
]

let record_rows: List[RecordRow] = collect {
  if want_records {
    print f"per-record construction (N1={RECORD_N1}, N2={RECORD_N2} iterations in one process; x10 values are allocs/bytes per iteration)"
    for spec in record_specs {
      yield record_row(stats_env, xsht_path, work_root, spec)?
    }
  }
}

let warm_root = f"{work_root}/warm"
let warm_specs = [
  WarmSpec(row: "xts-emit-tinyspy", requires: "", stage: [
    Stage(from: "tests/external/tinyspy/src/constants.ts", to: f"{warm_root}/emit-tinyspy/constants.ts"),
    Stage(from: "tests/external/tinyspy/src/index.ts", to: f"{warm_root}/emit-tinyspy/main.ts"),
    Stage(from: "tests/external/tinyspy/src/internal.ts", to: f"{warm_root}/emit-tinyspy/internal.ts"),
    Stage(from: "tests/external/tinyspy/src/restoreAll.ts", to: f"{warm_root}/emit-tinyspy/restoreAll.ts"),
    Stage(from: "tests/external/tinyspy/src/spy.ts", to: f"{warm_root}/emit-tinyspy/spy.ts"),
    Stage(from: "tests/external/tinyspy/src/spyOn.ts", to: f"{warm_root}/emit-tinyspy/spyOn.ts"),
    Stage(from: "tests/external/tinyspy/src/utils.ts", to: f"{warm_root}/emit-tinyspy/utils.ts"),
  ], steps: [["xsh", "src/xts.xsh", "--", "emit", f"{warm_root}/emit-tinyspy"]]),
  WarmSpec(row: "xts-emit-mitt", requires: "", stage: [
    Stage(from: "tests/external/mitt/src/index.ts", to: f"{warm_root}/emit-mitt/main.ts"),
  ], steps: [["xsh", "src/xts.xsh", "--", "emit", f"{warm_root}/emit-mitt"]]),
  WarmSpec(row: "xts-transpile-tinyspy", requires: "", stage: [], steps: [["xsh", "src/xts.xsh", "--", "transpile", "tests/external/tinyspy", f"{warm_root}/tinyspy", "src/constants.ts", "src/index.ts", "src/internal.ts", "src/restoreAll.ts", "src/spy.ts", "src/spyOn.ts", "src/utils.ts", "test/class.test.ts", "test/index.test.ts", "test/mod/mod.test.ts", "test/mod/mod.ts", "test/mod/other.ts"]]),
  WarmSpec(row: "xts-transpile-mitt", requires: "", stage: [], steps: [["xsh", "src/xts.xsh", "--", "transpile", "tests/external/mitt", f"{warm_root}/mitt", "src/index.ts", "test/index_test.ts", "test/test-types-compilation.ts"]]),
  WarmSpec(row: "voxl-bundles", requires: "../voxl/web/src/client/main.ts", stage: [], steps: [
    ["xsh", "src/xts.xsh", "--", "bundle-library", "--iife", "../voxl/web/src", "client/main.ts", f"{warm_root}/voxl/client.js"],
    ["xsh", "src/xts.xsh", "--", "bundle-library", "--iife", "../voxl/web/src", "worker.ts", f"{warm_root}/voxl/worker.js"],
    ["xsh", "src/xts.xsh", "--", "bundle-library", "--iife", "../voxl/web/src", "worklets/audio.ts", f"{warm_root}/voxl/audio.js"],
    ["xsh", "src/xts.xsh", "--", "bundle-library", "--iife", "../voxl/web/src", "worklets/mic.ts", f"{warm_root}/voxl/mic.js"],
  ]),
]

proc warm_row(spec: WarmSpec, environment: List[Str], receipt_root: Str, round_count: Int) -> Result[WarmRow?, Error] {
  if spec.requires != "" and !fp"{spec.requires}".exists() {
    print f"  {spec.row}: skipped ({spec.requires} not present)"
    return Ok(null)
  }
  for stage in spec.stage {
    let target = fp"{stage.to}"
    let parent = target.parent()
    if !parent.exists() { parent.mkdir() }
    let _ = fs.copy_file(fp"{stage.from}", target, overwrite: true)?
  }
  let receipt_path = fp"{receipt_root}/receipt-{spec.row}.jsonl"
  if receipt_path.exists() { receipt_path.remove() }
  let env = [@environment, f"XSH_PREPARED_CACHE_RECEIPT={receipt_path}"]
  for step in spec.steps {
    let _ = timed_run(env, step)?
  }
  let walls_ms: List[Int] = collect {
    for _ in range(round_count) {
      var total_ns = 0
      for step in spec.steps {
        total_ns += timed_run(env, step)?
      }
      yield total_ns / 1000000
    }
  }
  let sorted_walls = walls_ms |> sort |> collect()
  let median_ms = sorted_walls[sorted_walls.len() / 2]
  var hits = 0
  var misses = 0
  if let Ok(text) = receipt_path.read_text() {
    for line in text.split("\n") {
      if "\"lookup\":\"hit\"" in line { hits += 1 }
      if "\"lookup\":\"miss\"" in line { misses += 1 }
    }
  }
  let hit = hits >= round_count * spec.steps.len()
  var wall_text = ""
  for value in walls_ms { wall_text += f"{value}ms " }
  let hit_text = if hit { "hit" } else { "miss" }
  print f"  {spec.row}: median_ms={median_ms} receipt={hit_text} hits={hits} misses={misses} walls={wall_text}"
  Ok(WarmRow(row: spec.row, rounds: round_count, walls_ms:, median_ms:, hit:))
}

let warm_rows: List[WarmRow] = collect {
  if want_warm {
    print f"warm whole-row wall (warm XSH_PREPARED_CACHE hit; one warmup run then median of {rounds_arg} plain `xsh src/xts.xsh -- ...` runs, process wall)"
    for spec in warm_specs {
      let row = warm_row(spec, stats_env, absolute_receipt_root, rounds_arg)?
      guard let value = row else { continue }
      yield value
    }
  }
}

let report = BenchReport(
  tool: "xsh-parser-bench",
  version: TOOL_VERSION,
  xsh: xsh_version,
  xsht: xsht_version,
  n1: n1_arg,
  n2: n2_arg,
  rounds: rounds_arg,
  pins:,
  parse: parse_rows,
  records: record_rows,
  warm: warm_rows,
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
