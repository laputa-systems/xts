# Consumer performance harness

[consumers.xsh](consumers.xsh) is the end-to-end consumer performance harness.
It runs real XTS and XSH frontend consumers as child processes, verifies their
deterministic outputs and artifacts against [consumers.baseline.jsonl](consumers.baseline.jsonl),
and records wall time, CPU time, peak RSS and (for XTS CLI workloads) instrumented
allocation traffic. Its scratch, artifacts and reports go under `.work/tmp/perf/`;
the `--json PATH` destination is the caller's choice.

## Run

From the repository root, with the pinned pair acquired:

```sh
mkdir -p .work/tmp
bin=$(dev/acquire)
export PATH="$bin:$PATH" XSH_MODULE_PATH=. TMPDIR="$PWD/.work/tmp"
xsh dev/perf/consumers.xsh --list
xsh dev/perf/consumers.xsh --json .work/tmp/perf/run.json
```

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
| `--no-instrumented` | Skip `xsht runtime-stats` runs and the allocation gate. Refused with `--update-baseline`. |
| `--update-baseline` | Record this run's gate rows into the baseline file. Reviewed, never automatic. |
| `--json PATH` | Write the structured report (host state, samples, medians, gates), e.g. under `.work/tmp/perf/`. |

Exit status is 0 when all selected gates pass, on `--list`, and on a clean
`--update-baseline` run; 1 on a gate mismatch, a missing baseline row, or a
workload whose rounds or instrumented run disagree; 2 on an invocation error,
missing tools or a missing baseline.

## Workloads

`long` workloads default to 5 rounds and short ones to 7. Commands run from the
repository root. Output artifacts go under `.work/tmp/perf/out/`, which is
cleared before every round.

| Id | Rounds | Instrumented | Inputs | Artifacts |
| --- | --- | --- | --- | --- |
| `xsh-frontend` | long | no | `src/xts.xsh` | none (stdout) |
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
```

`emit` requires a `main.ts` in its project directory, and the two external
fixtures keep their sources under `src/` or without `main.ts`. Before every
round the driver stages the fixture sources into the cleared output tree:
`tests/external/mitt/src/index.ts` becomes
`.work/tmp/perf/out/emit-mitt/main.ts`, and the seven
`tests/external/tinyspy/src/*.ts` files become
`.work/tmp/perf/out/emit-tinyspy/*.ts` with `index.ts` as `main.ts`.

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

Instrumented runs are separate from the timing rounds and never enter a median.
For every XTS CLI workload (`instrumented: yes`), each step is rerun as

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

Input hashes pin the consumer sources and fixtures each workload reads,
including sibling checkout sources when present; they do not pin the XTS
compiler sources except `src/xts.xsh`, the script `xsh-frontend` checks.

A default run verifies each selected workload field by field. A mismatch prints
one `diff: <field>` line per differing field and exits 1; a missing row fails the
same way. Only `--update-baseline` writes the file, merging selected workloads
into existing rows in catalog order. A workload whose rounds disagree with each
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
- Cold/warm filesystem caches are not controlled beyond `XSH_PREPARED_CACHE=off`;
  executable and input pages stay warm across rounds.
- On Linux, `Status.usage()` counts the interpreter's own resident memory against
  the child, so small workloads report a floor near the parent's RSS. Compare
  RSS on the same host and tool pair.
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
  updated with that change. The timed outputs and artifact hashes are
  platform-independent for these workloads.
- `.work/tools` is shared with the primary checkout; if another process
  re-links it to a different `xsh`/`xsht` build mid-run, the gate fails on the
  changed outputs and allocations rather than reporting a false pass.
- Unix hosts only (`unix.load_average()`), no Windows.
