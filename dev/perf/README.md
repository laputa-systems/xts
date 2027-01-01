# Consumer performance harness

[consumers.xsh](consumers.xsh) is the end-to-end consumer performance harness.
It runs real XTS and XSH frontend consumers as child processes in three
execution modes (cold, warm prepared-cache and precompiled/native), verifies
their deterministic outputs and artifacts against
[consumers.baseline.jsonl](consumers.baseline.jsonl), and records wall time, CPU
time, peak RSS, warm prepared-cache receipts and (for cold XTS CLI workloads)
instrumented allocation traffic. Its scratch, artifacts and reports go under
`.work/tmp/perf/`; the `--json PATH` destination is the caller's choice.

## Run

From the repository root, with the pinned pair acquired:

```sh
mkdir -p .work/tmp
bin=$(dev/acquire)
export PATH="$bin:$PATH" XSH_MODULE_PATH=. TMPDIR="$PWD/.work/tmp"
xsh dev/perf/consumers.xsh --list
xsh dev/perf/consumers.xsh --json .work/tmp/perf/run.json
xsh dev/perf/consumers.xsh --mode warm --workload xts-emit-mitt
xsh dev/perf/consumers.xsh --modes cold,warm --json .work/tmp/perf/modes.json
xsh dev/perf/consumers.xsh --mode all --rounds 3 --json .work/tmp/perf/all.json
xsh dev/perf/consumers.xsh --mode precompiled
xsh dev/perf/consumers.xsh --mode precompiled --workload xts-emit-project --native-kit-plan /abs/plan.json --json .work/tmp/perf/native.json
```

Linux isolated measurements are authoritative; macOS numbers are local
development observations only.

The driver expects `.work/tools/xsh` and `.work/tools/xsht` under the current
directory (in a lane worktree, `.work/tools` is a symlink to the primary
checkout's pinned pair). Every child runs from the repository root through a
fixed minimal environment:

```sh
/usr/bin/env -i PATH=.work/tools:/usr/bin:/bin TMPDIR=.work/tmp XSH_MODULE_PATH=. XSH_PREPARED_CACHE=off COMMAND ...
```

The caller's environment is cleared so inherited variables (`_`, `PATH`, `HOME`,
locale, `TMPDIR`) neither change timings nor leak into the instrumented
allocation counters: `xsht runtime-stats` counts the copied environment strings
once in `execution.alloc_bytes`, so a longer `PATH` or checkout path shifts it
by exactly its byte length. With the fixed relative values above, allocation
counts and bytes match across lane worktrees, the primary checkout and hosts.

| Flag | Meaning |
| --- | --- |
| `--list` | Print workload ids and exit. |
| `--workload ID...` | Run only the named workloads. Repeatable or followed by several ids. |
| `--rounds N` | Override the per-workload measured round count. Default is 7 for short workloads and 5 for long ones. |
| `--warmup N` | Discarded warmup rounds before measurement. Default 1. |
| `--mode MODE`, `--modes LIST` | Execution modes: `cold` (default), `warm`, `precompiled`, `all`, or a comma-separated list such as `cold,warm,precompiled`. The two flags are synonyms. |
| `--no-instrumented` | Skip the cold `xsht runtime-stats` runs and the allocation gate. Refused with `--update-baseline`. |
| `--update-baseline` | Record this run's cold gate rows into the baseline file. Reviewed, never automatic; cold-only. |
| `--native-kit-plan PATH` | Explicit opt-in to the admitted installed-kit rows (`xts-emit-project`, `xts-emit-tinyspy`, `xts-transpile-tinyspy`, `xts-bundle-tinyspy`, `stuff-worker-transpile`, `stuff-dashboard-transpile`, `voxl-bundles`, precompiled mode). No interpreter fallback. |
| `--json PATH` | Write the structured report (modes, per-mode host state, samples, medians, receipts, gates), e.g. under `.work/tmp/perf/`. |

Exit status is 0 when all selected gates pass, on `--list`, on a clean
`--update-baseline` run, and on `--mode precompiled` without a plan (which records unavailability); 1 on a gate mismatch, a missing baseline row, or
a workload whose rounds or instrumented run disagree; 2 on an invocation error,
missing tools or a missing baseline; 3 on native qualification failure (including acquisition, installation, build, dispatch or proof failure).

## Modes

The harness keeps three execution measurements distinct and visible. The
`--json` report records `modes` and one `results[].mode` group per mode (each
result also carries `mode`):

| Mode | What runs | Gate |
| --- | --- | --- |
| cold | Every child runs with `XSH_PREPARED_CACHE=off`: XSH prepares, checks, lowers and verifies the entry script in every process. | Every baseline field, including the `xsht runtime-stats` allocation counters from the separate instrumented run. |
| warm | `XSH_PREPARED_CACHE` is a per-workload directory under `.work/tmp/perf/prepared-cache/<id>` and `XSH_PREPARED_CACHE_RECEIPT` is `.work/tmp/perf/receipts/<id>.jsonl` (absolute paths under the checkout scratch). A `lib_env` workload also gets `XTS_ENV_CACHE` under `.work/tmp/perf/env-cache/<id>`. | Exit status, stdout/stderr hashes and bytes, artifacts, inputs and commands against the same cold baseline rows. Allocations are not gated and no instrumented run is made (`instrumented: null`). |
| precompiled | Explicit plan only: the admitted rows (`xts-emit-project`, `xts-emit-tinyspy`, `xts-transpile-tinyspy`, `xts-bundle-tinyspy`, `stuff-worker-transpile`, `stuff-dashboard-transpile`, `voxl-bundles`) run via the verified Buildlib installer and canonical XSH kit builder (multi-step rows run the built binary once per step), and their artifact roots are compared against the interpreter output. Other rows remain unavailable. | Exact output, status, input and artifact baseline; independent same-kit interpreter parity; positive named XTS native dispatch in all three verified proof modes. An invalid or failed explicit kit fails closed. |

With no mode flag only cold runs, so the default invocation is unchanged. With
more than one mode selected (for example `--modes cold,warm` or `--mode all`)
the driver also prints a combined summary line per workload: cold median
wall/CPU/RSS, warm median wall/CPU/RSS, the warm/cold wall ratio (warm wall as
a percentage of cold and the cold/warm speedup), the last measured warm receipt
summary (`receipt=<lookup> hit=.. miss=.. other=.. proof=..`) and the
precompiled status. `--update-baseline` is cold-only and is refused when warm or
precompiled is selected.

Why they are separate: cold includes preparing `src/xts.xsh` and its `use`
closure (parsing, checking, lowering and verifying) in the measured child;
warm excludes preparation and replays a stored program image, so its wall time
is the cache hit path (decode, structure, proof, full verification) plus
execution; precompiled includes native executable startup and execution (including the remaining interpreted functions), with acquisition/install and cold/unchanged rebuild measurements recorded separately. Mixing them would hide the
preparation cost cold measures. Because every mode gates against the same cold
baseline rows (minus allocations in warm), a warm hit cannot silently change
what a workload prints or writes.

### Explicit native-kit acceptance

Initially Linux x86-64, verification profile only. Use locally provisioned
clean Buildlib and XSH checkouts at the exact pinned revisions; the XSH
revision must contain the composed proof-bearing translator and canonical
kit builder. The archive must already be available in the verified archive
cache for offline mode. The plan is independently supplied metadata, not
inferred from the archive or producer-only transport evidence:

```json
{
  "expected": {
    "runtime_revision": "<exact 40-digit composed XSH revision>",
    "target": "x86_64-unknown-linux-musl",
    "profile": "verification",
    "toolchain_envelope": "<sha256>",
    "translator_sha256": "<sha256>"
  },
  "archive_sha256": "<sha256>",
  "manifest_sha256": "<sha256>",
  "pin_file": "/abs/native-kit-pin.json",
  "pin_sha256": "<sha256>",
  "archive_cache": "/abs/archive-cache",
  "installed_cache": "/abs/installed-cache",
  "offline": true,
  "buildlib_checkout": "/abs/buildlib",
  "buildlib_revision": "<exact 40-digit Buildlib revision>",
  "xsh_checkout": "/abs/xsh",
  "xts_revision": "<exact 40-digit XTS revision>"
}
```

The pin file is Buildlib's `native_kit.Pin`; the helper delegates acquisition,
safe extraction and installed-cache verification to `native_kit_install.acquire_installed`.
The canonical builder revalidates the installed kit and toolchain. The
qualification compares an actual direct executable and its unchanged rebuild
against the same-kit interpreter, requires trusted/full/oracle verification
receipts and named XTS dispatch, and checks the existing baseline row. Only
then is the row reported as available. The `native_evidence` object records
observed acquisition/install (combined installer wall/CPU), cold build,
unchanged rebuild, both direct run timings, and package and binary identities;
plain measured rounds are separate from diagnostic runs. No performance
threshold, release promotion or default switch is implied by this row.

Running the same command with `--modes cold,warm,precompiled` gates the row in
all three execution modes in one pass (cold and warm on the interpreter,
precompiled via the kit), which is the regression sweep for a new XSH release.
The measured interpreter-vs-native table on R and the receipts are in
[docs/roadmap.md](../../docs/roadmap.md#native-execution-on-r--interpreter-vs-precompiled-2026-12-31)
and [receipts/native-r](receipts/native-r/README.md).

### Warm prepared cache and receipts

Before a warm workload's warmup the driver removes
`<abs checkout>/.work/tmp/perf/prepared-cache/<id>` and
`<abs checkout>/.work/tmp/perf/receipts/<id>.jsonl`; the checkout root comes
from `fs.cwd()`. The cache directory is not cleared between the warmup and the
measured rounds or between measured rounds. The warmup run (default 1,
`--warmup N`) prepares the script once and stores it (`entry.lookup=miss`,
`entry.store=stored`); the measured rounds hit it (`entry.lookup=hit`). Each
child gets the fixed environment with `XSH_PREPARED_CACHE=<abs cache dir>` and
`XSH_PREPARED_CACHE_RECEIPT=<abs receipt file>` in place of
`XSH_PREPARED_CACHE=off`.

`xsh` appends one JSON line per child to the receipt file when the run
finishes (XSH SPEC section 3.1). The driver reads the lines a measured round
appended and records them as that round's receipt summary: `last_lookup`,
`last_store` and `last_proof` from the last line's `entry` (`lookup` is `hit`,
`miss`, `rejected`, `disabled` or `unreached`; `store` is `none`, `stored`,
`store_failed` or `store_declined`; `proof` is `none`, `promoted`, `trusted`,
`refused` or `promote_failed`), `hits`/`misses`/`rejected`/`other` counts over
the round's lines, and `phases.decode`, `phases.structure`, `phases.proof` and
`phases.full` counts and nanoseconds summed over the round's lines. A workload
whose children wrote no receipt line reports `lookup=none` and `lines=0`.
`xsht check` (`xsh-frontend`) does not consult the prepared cache: it creates no
cache directory and writes no receipt, so its warm numbers match cold. With
the pinned aeff83c03 pair every hit reports `proof=promoted` (or `trusted`,
XSH SPEC, where the executable digest binds the stored proof) and counts one
`full` phase.

### Lib environment and env cache

A workload with `lib_env: true` (only `xts-check-project-lib`) is checked
against the reference tsc lib closure: every mode passes `XTS_LIB_DIR=<lib>`
with the closure directory resolved as `XTS_LIB_DIR` from the driver's
own environment when it names a directory beside `tsc`, else
`.work/tmp/climb/package/lib` under the nearest ancestor of the checkout (a
lane worktree thus reaches the primary checkout's scratch). Without such a
directory the workload prints `skipped (no checkout: .work/tmp/climb/package/lib/tsc)`
and does not fail the gate. The driver loads the esnext closure once per
run and prints (and records in the `lib` field of each result)
`<n> esnext files`, the sha256 over sorted `name:sha256(text)` lines and the
XTS `environment_cache` key over the same sources.

Cold scans the lib closure in every child (the instrumented run includes
`XTS_LIB_DIR`, so the baseline allocation counters include the scan).
Warm additionally sets `XTS_ENV_CACHE` to
<abs checkout>/.work/tmp/perf/env-cache/<id>, cleared before the warmup: the
warmup (`miss`) scans and writes the artifact `stdlib-env-<key>.json`, and the
measured rounds decode it (`hit`). The driver records the `env_cache` field
of the result (`directory`, `artifact`, `bytes`, `sha256`, `values`, `types`,
`warm_hit`), prints an `env cache:` line, and sets `warm_hit` when the
artifact was valid after the warmup and kept the same sha256 after the
measured rounds (a miss would rewrite it). `warm_hit` is reported, not gated,
so `--warmup 0` still passes with `warm_hit: false`. The multi-mode summary
line appends `env_cache=hit` or `env_cache=miss` for such a warm row.

### Precompiled mode

The pinned pair has no native/AOT execution path: `xsh --help` lists only
`SCRIPT`, `--startup` and `-V`, and `xsht --help` has no native build command.
`precompiled_status` probes both help texts once; when neither advertises a
native/AOT command, `--mode precompiled` prints
`<id>: precompiled unavailable (pinned xsh <revision> has no native/AOT execution command)`
for every workload, records the same reason in the report's `precompiled`
object, prints a summary line, and exits 0 when other selected modes pass.
`<revision>` is the first eight characters of the `revision` that
[tools.toml](../../tools.toml) pins (currently `aeff83c0`), so the message
follows a pin bump; without a readable revision it says
`pinned xsh has no native/AOT execution command`. A future pin that
advertises a native build and run command is wired in that one probe and the
precompiled branch of the workload loop; nothing else assumes it exists.

## Workloads

`long` workloads default to 5 rounds and short ones to 7. Commands run from the
repository root. Output artifacts go under `.work/tmp/perf/out/`, which is
cleared before every round.

| Id | Rounds | Instrumented | Inputs | Artifacts |
| --- | --- | --- | --- | --- |
| `xsh-frontend` | long | no | `src/xts.xsh` | none (stdout; `xsht check`, no prepared cache) |
| `xts-check-project` | long | yes | `tests/project` | none |
| `xts-check-multiple` | long | yes | `tests/multiple` | none |
| `xts-bundle-check-multiple` | long | yes | `tests/multiple` | none (stdout) |
| `xts-emit-project` | long | yes | `tests/project` | none (stdout) |
| `xts-emit-mitt` | long | yes | `tests/external/mitt/src/index.ts` | none (stdout) |
| `xts-transpile-mitt` | long | yes | `tests/external/mitt` | `.work/tmp/perf/out/mitt` |
| `xts-bundle-mitt` | long | yes | `tests/external/mitt` | `.work/tmp/perf/out/mitt` |
| `xts-emit-tinyspy` | long | yes | `tests/external/tinyspy/src` | none (stdout) |
| `xts-transpile-tinyspy` | long | yes | `tests/external/tinyspy` | `.work/tmp/perf/out/tinyspy` |
| `xts-bundle-tinyspy` | long | yes | `tests/external/tinyspy` | `.work/tmp/perf/out/tinyspy` |
| `bench-tinyspy` | short | no | `tests/external/tinyspy/src`, `tests/external/baseline.jsonl` | none (stdout) |
| `bench-external-tinyspy` | short | no | the seven Tinyspy `src/*.ts` files | none (stdout) |
| `stuff-worker-transpile` | long | yes | seven `../stuff/crates/stuff-worker` sources | `.work/tmp/perf/out/stuff-worker` |
| `stuff-dashboard-transpile` | long | yes | four `../stuff/repomod/dependencies/assets` scripts | `.work/tmp/perf/out/dashboard` |
| `voxl-bundles` | long | yes | `../voxl/web/src` | `.work/tmp/perf/out/voxl` |
| `xts-check-project-lib` | long | yes | `tests/project`, `dev/perf/fixtures/check-project-lib` | none |

`stuff-worker-transpile` and `stuff-dashboard-transpile` record `alloc_count`
but gate `alloc_bytes` only; see [Baseline and gate](#baseline-and-gate).

Exact commands:

```sh
xsht check --summary --format json src/xts.xsh
xsh src/xts.xsh -- check tests/project
xsh src/xts.xsh -- check tests/multiple
xsh src/xts.xsh -- bundle --check tests/multiple
xsh src/xts.xsh -- emit tests/project
xsh src/xts.xsh -- emit .work/tmp/perf/out/emit-mitt
xsh src/xts.xsh -- transpile tests/external/mitt .work/tmp/perf/out/mitt src/index.ts test/index_test.ts test/test-types-compilation.ts
xsh src/xts.xsh -- bundle-library tests/external/mitt src/index.ts .work/tmp/perf/out/mitt/mitt.mjs
xsh src/xts.xsh -- emit .work/tmp/perf/out/emit-tinyspy
xsh src/xts.xsh -- transpile tests/external/tinyspy .work/tmp/perf/out/tinyspy src/constants.ts src/index.ts src/internal.ts src/restoreAll.ts src/spy.ts src/spyOn.ts src/utils.ts test/class.test.ts test/index.test.ts test/mod/mod.test.ts test/mod/mod.ts test/mod/other.ts
xsh src/xts.xsh -- bundle-library tests/external/tinyspy src/index.ts .work/tmp/perf/out/tinyspy/tinyspy.mjs
xsh bench/tinyspy.xsh
xsh bench/external.xsh -- tests/external/tinyspy/src/constants.ts tests/external/tinyspy/src/index.ts tests/external/tinyspy/src/internal.ts tests/external/tinyspy/src/restoreAll.ts tests/external/tinyspy/src/spy.ts tests/external/tinyspy/src/spyOn.ts tests/external/tinyspy/src/utils.ts
xsh src/xts.xsh -- transpile --rewriteRelativeImportExtensions ../stuff/crates/stuff-worker .work/tmp/perf/out/stuff-worker entry.ts src/coordinator.ts src/gateway.ts src/runtime-types.ts src/s3.ts src/sigv4.ts src/telemetry.ts
xsh src/xts.xsh -- transpile --script ../stuff/repomod/dependencies/assets .work/tmp/perf/out/dashboard app.ts search.ts weight.ts atlas.ts
xsh src/xts.xsh -- check .work/tmp/perf/out/check-project-lib
```

`emit` requires a `main.ts` in its project directory, and the two external
fixtures keep their sources under `src/` or without `main.ts`. Before every
round the driver stages the fixture sources into the cleared output tree:
`tests/external/mitt/src/index.ts` becomes
`.work/tmp/perf/out/emit-mitt/main.ts`, and the seven
`tests/external/tinyspy/src/*.ts` files become
`.work/tmp/perf/out/emit-tinyspy/*.ts` with `index.ts` as `main.ts`.
`xts-check-project-lib` stages `tests/project`'s `main.ts`, `ambient.d.ts` and
`lib.ts` with `dev/perf/fixtures/check-project-lib/tsconfig.json`
(`{"moduleResolution":"bundler","target":"esnext"}`, no `noLib`) into
`.work/tmp/perf/out/check-project-lib` under `XTS_LIB_DIR` (see Lib
environment and env cache above).

`voxl-bundles` runs four sequential steps from `../voxl/web/src`:

```sh
xsh src/xts.xsh -- bundle-library --iife ../voxl/web/src client/main.ts .work/tmp/perf/out/voxl/client.js
xsh src/xts.xsh -- bundle-library --iife ../voxl/web/src worker.ts .work/tmp/perf/out/voxl/worker.js
xsh src/xts.xsh -- bundle-library --iife ../voxl/web/src worklets/audio.ts .work/tmp/perf/out/voxl/audio.js
xsh src/xts.xsh -- bundle-library --iife ../voxl/web/src worklets/mic.ts .work/tmp/perf/out/voxl/mic.js
```

`stuff-*` and `voxl-bundles` require sibling checkouts at `../stuff` and
`../voxl` relative to the repository root (that is
`/Users/josh/repos/laputa-systems/stuff` and `voxl` in the fleet layout). The
driver checks `../NAME` under the working directory and then in successive
ancestors, so the canonical `../stuff` and `../voxl` arguments work from the
primary checkout and from a nested lane worktree (for example
`.work/wt/<name>` climbs to the fleet sibling); the baseline records the
canonical arguments and input keys in either case. When a checkout is absent
the workload prints `skipped (no checkout: PATH)` and does not fail the gate.

## Measurement conventions

Each workload is one child process per step and round (no shell; arguments are
passed as a list). Warmup rounds are discarded. Then each measured round records:

- exit status, stdout and stderr sha256 and byte counts (per round; every round
  must match the first measured round), and every file under the artifact root
  with its relative name, sha256 and byte count.
- wall time from `time.monotonic()` around the child (steps summed), CPU time
  from `Status.usage()` user plus system nanoseconds (steps summed, median over
  rounds), and `max_rss_bytes` from `Status.usage()` (peak over rounds and steps).
- The report uses the upper median `sorted[len / 2]` and the `[min..max]` wall
  range; `--json` keeps every sample.

The cleanup and staging steps (removing `.work/tmp/perf/out`, copying staged
sources) happen outside the timed window; the timer covers only the child
process(es) of the workload.

Host identity (`system.uname()`, `system.hostname()`, `unix.uptime_seconds()`)
and `unix.load_average()` one/five/fifteen minute values are recorded before and
after the run and printed. macOS development numbers are not authoritative;
Linux amd64/arm64 is. A host load above 40 makes wall and CPU measurements noisy
and the run inconclusive; check the printed load lines before acting on a number.

Normalizations, applied before hashing stdout/stderr and before the gate:

- `xsh-frontend`: the final `xsht check: ... in N.NNs (thread time by stage: ...)`
  stderr line is wall-clock timing and every `xsht check` invocation prints it.
  It is replaced by `xsht check: <timing>`; exit status and stdout stay exact.
- `bench-tinyspy`: stdout JSON timing field `elapsed_ns` is zeroed in all three
  phase records (scan, parse_including_scan, emit) and the JSON is re-encoded
  compact. All counts, statement totals and byte totals stay gated.
- `bench-external-tinyspy`: stdout JSON rows have `scan_ns`, `parse_ns` and
  `emit_ns` zeroed and are re-encoded compact; file names, bytes, tokens,
  statements, diagnostics and emitted bytes stay gated.
- Both bench normalizations fall back to the raw stdout when it is not the
  expected timing JSON, so a failing bench still gates its exit status and exact
  message instead of aborting the driver. On current main `xsh bench/tinyspy.xsh`
  exits 1 ("emitted code or source map changed" for `internal.ts`: its hardcoded
  expected emit predates later printer changes and the script is not in
  `buildlib.toml`), so the `bench-tinyspy` baseline row records exit 1 and that
  message; `bench/external.xsh` covers the same files' phase timings.

Instrumented runs are separate from the timing rounds, never enter a median,
and run only in cold mode (`instrumented: yes`); warm and precompiled results
record `instrumented: null`. For every cold XTS CLI workload, each step is
rerun as

```sh
.work/tools/xsht runtime-stats --json .work/tmp/perf/reports/<id>.json src/xts.xsh -- <same CLI args>
```

(`reports/<id>-<n>.json` for the four `voxl-bundles` steps). The run must exit
with the plain run's status and produce its stdout hash. `--json` and the printed
`instrumented:` line record `wall_time_ns` and `cpu_time_ns` (`run_inclusive`
summed over steps) and `execution.alloc_count` / `execution.alloc_bytes`
(summed over steps). Those reports measure the `execution` phase only, not
construction or preparation.

## Baseline and gate

[consumers.baseline.jsonl](consumers.baseline.jsonl) holds one JSON object per
workload id:

- `id`, `commands` (exact argv per step), `inputs` (map of input path to sha256;
  directories are hashed recursively), `exit_status`, `stdout_sha256`,
  `stdout_bytes`, `stderr_sha256`, `stderr_bytes`, `artifacts` (list of
  `{name, sha256, bytes}`), and `alloc_count` / `alloc_bytes` (`null` when the
  workload has no instrumented run).

Every field is compared exactly except `alloc_count` and `alloc_bytes`:
`xsht runtime-stats` execution counters jitter run to run. Observed 2026-12-26
on the pinned pair: `xts-transpile-tinyspy` 6,366,123 to 6,369,364 allocations
and 640,738,421 to 640,816,205 bytes; `xts-bundle-tinyspy` usually
1,492,193 to 1,492,200 allocations but 1,500,481 once (+0.55%) with bytes
1,855,633,29x to 1,857,622,33x; `xts-check-*`, `xts-emit-*` and mitt were exact;
larger workloads shifted by up to 0.2% between runs. Those two fields therefore
allow a 2% relative band around the baseline and fail outside it, printing both
values.

Two workloads, `stuff-worker-transpile` and `stuff-dashboard-transpile`, gate
`alloc_bytes` only, because their `alloc_count` is not stable between identical
runs on the pinned pair (xsh aeff83c03, main 898a0d11/10f270c0, fixed harness
environment, identical argv and stdout):

- `stuff-worker-transpile`: ten instrumented runs gave 1,796,159 to 1,939,688
  allocations (7.5% spread) while `alloc_bytes` stayed between 382.2 MB and
  385.1 MB (0.75%); three of the ten samples would fail a 2% band around the
  baseline count;
- `stuff-dashboard-transpile`: five repeats gave 1,701,674 to 1,755,592
  allocations (3.2% spread) with `alloc_bytes` 351.7 MB to 353.0 MB (0.37%),
  and two full harness runs differed by 3.8% in count against 0.43% in bytes.

The spread is in the parser path: `parser.parse` of the same files in fresh
processes also varies (0.5%-1.2% for the seven stuff-worker files), while
scanner-only, Map/Set, `xts-check-*` and `xts-transpile-mitt`/`tinyspy`/
`xts-bundle-tinyspy` repeats are exact to 0.3%, `xsht runtime-stats` reports no
worker-thread allocations, and construction counts are constant. Both rows set
`alloc_count_gated: false` on their `Workload`; their results carry
`alloc_count_gated: false`, cold output prints `alloc_count: recorded, not
gated`, and the baseline rows still record `alloc_count` for reference. Every
other row keeps the 2% band on both counters.

Input hashes pin the consumer sources and fixtures each workload reads,
including sibling checkout sources when present; they do not pin the XTS
compiler sources except `src/xts.xsh`, the script `xsh-frontend` checks. For
`xts-check-project-lib` the inputs are `tests/project` and
`dev/perf/fixtures/check-project-lib`: the reference tsc lib closure is an
external pinned package whose location varies by host, so it is required at
run time and its file count, closure digest and env key are recorded in the
result's `lib` field rather than in the baseline; its allocation counters
and output are gated as usual.

A default run verifies each selected workload field by field (cold mode gates
allocations too; warm mode compares the same rows minus `alloc_count` and
`alloc_bytes`). A mismatch prints one `diff: <field>` line per differing field
and exits 1; a missing row fails the same way. Only `--update-baseline` writes
the file, merging selected cold workloads into existing rows in catalog order
(other modes are refused with it). A workload whose rounds disagree with each
other, or whose instrumented run differs in status or stdout from the plain
run, is not recorded and fails the update (exit 1). Review the baseline diff and
commit it with the change that caused it. Generate it with a short run such as:

```sh
xsh dev/perf/consumers.xsh --update-baseline --rounds 3
```

`--no-instrumented` skips the instrumented runs and the allocation comparison
and is refused together with `--update-baseline`.

## Known gaps

- No comparator baseline yet (tsc 7.1.2, tsrs, Bun, esbuild): the harness gates
  XTS's own outputs and records absolute times, RSS and allocations. Relative
  throughput against reference tools is not measured. Phase micro-workloads under
  `bench/` stay separate.
- Medians over 5 or 7 rounds with min/max only; no confidence intervals,
  interleaving, CPU pinning or thermal control. Shared-host load is recorded but
  not controlled. Measurements on a load above 40 are inconclusive.
- Only XSH's prepared cache is switched by mode. Cold means
  `XSH_PREPARED_CACHE=off` in every child, not a cold filesystem: OS page cache
  and executables stay warm across rounds in every mode. Warm uses a
  per-workload cache directory under `.work/tmp/perf/prepared-cache/<id>`,
  cleared before the workload's warmup only. The lib environment artifact
  (`XTS_ENV_CACHE`, see Lib environment and env cache) is set only for the
  `xts-check-project-lib` warm mode; the other 16 workloads load no libs, so
  the artifact is invisible there.
- Warm timings exclude script preparation by design and therefore move more
  than cold between hosts; cold remains the end-to-end consumer number.
- On Linux, `Status.usage()` counts the interpreter's own resident memory against
  the child, so small workloads report a floor near the parent's RSS. Compare
  RSS on the same host and tool pair. A forked child's `ru_maxrss` keeps the
  parent's resident set at fork even after `execve` (a parent with VmRSS 614 MB
  yields `/bin/true` reporting 614 MB; macOS reports the child's own 1.1 MiB).
  This harness imports checker/environment_cache, whose preparation peaks about
  1.29 GB live, so every Linux child reports that inherited RSS (the ~1.45 GB
  `max_rss_bytes` in the native gate receipts) rather than its own use. The
  native run itself measures 83.7 MB on macOS (34.5 MB mapped executable
  including the 23.93 MB embedded image plus 41 MB malloc).
- Allocation figures come from `xsht runtime-stats` `execution` counters only;
  prep/parse/lower allocations in `construction` and `controller` are not part
  of the gate.
- `xsh-frontend` timing stderr and the two `bench` stdout timing JSONs are
  normalized as described above; their timings are not gated.
- Sibling workloads (`stuff-*`, `voxl-bundles`) skip without a checkout. When
  present, their inputs are pinned by hash, so upstream sibling changes require
  updating the baseline.
- `src/xts.xsh` is the only file under `src/` pinned as an input (the script
  `xsh-frontend` checks); other compiler source changes are caught only through
  output, exit status and artifact differences.
- Allocation counters are deterministic for a fixed tool pair, host and the
  harness's fixed environment only up to the measured jitter above, and they
  include the child environment strings and stdio buffering. The gate allows
  2% on `alloc_count` / `alloc_bytes`; changes from a tool pin or platform can
  exceed that and are reported as `diff:` fields, after which the baseline is
  updated with that change. `stuff-worker-transpile` and
  `stuff-dashboard-transpile` gate `alloc_bytes` only because their
  `alloc_count` varies up to 7.5% between identical runs (see Baseline and
  gate). The timed outputs and artifact hashes are platform-independent for
  these workloads.
- `.work/tools` is shared with the primary checkout; if another process
  re-links it to a different `xsh`/`xsht` build mid-run, the gate fails on the
  changed outputs and allocations rather than reporting a false pass.
- Unix hosts only (`unix.load_average()`), no Windows.
