# Equivalent-work Bun 1.5.0 vs XTS benchmark

[xsh-bun-equivalent.xsh](xsh-bun-equivalent.xsh) measures XTS against Bun 1.5.0 on
matched work for the ten Bun-comparable rows of [consumers.xsh](consumers.xsh): the
same input files, the same output kind where Bun has one, each side's exact argv, the
output artifacts (names, bytes, sha256), the cold and warm process walls, the XTS
execution allocations, and the Milestone-2 ladder from
[docs/roadmap.md](../../docs/roadmap.md) ("Milestone 2 baseline — Bun 1.5.0 vs XTS
throughput, Linux arm64 · 2026-12-29", commit `3e8fd5df`).

It complements [xsh-parser-bench.xsh](xsh-parser-bench.xsh): that bench isolates the
XSH producer costs (steady parse allocations, per-record construction, warm walls);
this one is the end-to-end Bun comparison per consumer row and tracks the warm ladder
(emit ≤ 50 ms, mitt ≤ 200 ms, tinyspy emit ≤ 100 ms, voxl ≤ 500 ms).

## Run

From the repository root. `dev/acquire` puts the pinned XSH pair in `.work/tools`
(`tools.toml`); pass the Bun 1.5.0 binary with `--bun`:

```sh
mkdir -p .work/tmp
export PATH="$PWD/.work/tools:$PATH" XSH_MODULE_PATH=. TMPDIR="$PWD/.work/tmp"
xsh dev/perf/xsh-bun-equivalent.xsh --bun /path/to/bun --json .work/tmp/bun-equiv.json
xsh dev/perf/xsh-bun-equivalent.xsh --bun /path/to/bun --only warm,startup --rows xts-emit-project,xts-transpile-mitt
xsh dev/perf/xsh-bun-equivalent.xsh --bun /path/to/bun --only cold --rounds 1 --json .work/tmp/cold.json
```

Options: `--bun PATH` (required), `--only cold,warm,startup` (default all three; Bun
runs with every row section), `--rows id,...`, `--rounds N` (default 3), `--warmups N`
(default 1), `--rev SHA` (recorded as the XTS revision; defaults to `git rev-parse
HEAD`), `--xsh PATH` / `--xsht PATH` (default `.work/tools/xsh` and
`.work/tools/xsht`), `--json PATH`, `--help`.

The script clears the child environment for XTS runs
(`/usr/bin/env -i PATH=<xsh dir>:/usr/bin:/bin TMPDIR=.work/tmp XSH_MODULE_PATH=.`),
like `dev/perf/consumers.xsh`, so allocation counts are host-independent.
`XSH_PREPARED_CACHE` is always an absolute path under the scratch directory; the script
removes the directory before each row's warmup and lets `xsh` create it (0700; a
pre-created directory with looser mode makes every store fail).

Scratch and the report live under `.work/tmp/xsh-bun-equivalent/` (recreated per run):
`prepared/` (per-row prepared caches), `receipts/` (prepared-cache receipts),
`stats/` (runtime-stats JSON), `xts/` and `bun/` (row output artifacts), `stage/`
(emit inputs), `startup/`, and `report.json`. Sibling inputs: `../stuff` pinned at
commit `43c9b4a2` (`crates/stuff-worker`, `repomod/dependencies/assets`) for the two
stuff rows and `../voxl/web/src` for the voxl row; rows whose `requires` file is
missing are reported `skipped` with a note.

### Linux arm64 (authoritative)

Linux arm64 numbers are authoritative; macOS numbers are informational and the report
records `platform` and `authoritative`. The Milestone-2 measurement ran in an
`ubuntu:26.04` container on the ctrs engine (kernel 7.3.7 aarch64) with the pinned
linux-musl pair and the official Bun 1.5.0 linux-aarch64 binary:

```sh
git archive HEAD | tar -x -C /ws/xts                       # XTS tree (or a checkout)
cp <pin>/xsh <pin>/xsht /ws/tools/                         # linux-musl pair from tools.toml
cp <bun-v1.5.0>/bun /ws/bun/bun
cp -R <pinned stuff 43c9b4a2> /ws/stuff                    # /ws/xts/../stuff
cp -R <voxl checkout>/web/src /ws/voxl/web/src
cd /ws/xts && XSH_MODULE_PATH=. PATH=/ws/tools:$PATH TMPDIR=/ws/tmp \
  xsh dev/perf/xsh-bun-equivalent.xsh --bun /ws/bun/bun --rev <xts sha> \
  --json /ws/out/report.json
```

## Equivalent-work pairing

Each row runs the exact argv of its `consumers.xsh` workload on the XTS side and the
closest Bun command on the same inputs. XTS `emit`/`transpile` (per-file JS) pair with
`bun build --no-bundle` (per-file JS); XTS `bundle-library` pairs with default
`bun build` (the ESM bundle for the library rows, the four IIFE bundles for voxl).
XTS argv is shown after `--` (`xsh src/xts.xsh -- <argv>`), Bun argv after `build`
(`bun build <argv>`).

| row | XTS argv | Bun argv (cwd) | pairing note |
| --- | --- | --- | --- |
| `xts-emit-project` | `emit tests/project` | `--no-bundle tests/project/main.ts tests/project/lib.ts --outdir` (root) | XTS prints JSON lines to stdout, writes no files; Bun writes `main.js`, `lib.js` |
| `xts-emit-mitt` | `emit <stage>/emit-mitt` (`index.ts` staged as `main.ts`) | `--no-bundle <stage>/emit-mitt/main.ts --outdir` (root) | XTS stdout JSON; Bun `main.js` |
| `xts-transpile-mitt` | `transpile tests/external/mitt <out> src/index.ts test/index_test.ts test/test-types-compilation.ts` | `--no-bundle src/index.ts test/index_test.ts test/test-types-compilation.ts --outdir` (`tests/external/mitt`) | same three output names; contents differ by design |
| `xts-bundle-mitt` | `bundle-library tests/external/mitt src/index.ts <out>/mitt.mjs` | `tests/external/mitt/src/index.ts --format=esm --target=node --outfile <out>/mitt.mjs` (root) | one `.mjs` bundle each |
| `xts-emit-tinyspy` | `emit <stage>/emit-tinyspy` (7 files, `index.ts` as `main.ts`) | `--no-bundle` on the seven staged files `--outdir` (root) | XTS stdout JSON; Bun seven `.js` files |
| `xts-transpile-tinyspy` | `transpile tests/external/tinyspy <out> <7 src + 5 test files>` | `--no-bundle <same twelve files, relative> --outdir` (`tests/external/tinyspy`) | same twelve output names; contents differ by design |
| `xts-bundle-tinyspy` | `bundle-library tests/external/tinyspy src/index.ts <out>/tinyspy.mjs` | `tests/external/tinyspy/src/index.ts --format=esm --target=node --outfile <out>/tinyspy.mjs` (root) | one `.mjs` bundle each |
| `stuff-dashboard-transpile` | `transpile --script ../stuff/repomod/dependencies/assets <out> app.ts search.ts weight.ts atlas.ts` | `--no-bundle app.ts search.ts weight.ts atlas.ts --outdir` (`../stuff/repomod/dependencies/assets`) | same four output names; default `bun build` bundling of the same files was ~4 ms in the round-53 run |
| `stuff-worker-transpile` | `transpile --rewriteRelativeImportExtensions ../stuff/crates/stuff-worker <out> entry.ts src/{coordinator,gateway,runtime-types,s3,sigv4,telemetry}.ts` | `--no-bundle entry.ts src/coordinator.ts src/gateway.ts src/runtime-types.ts src/s3.ts src/sigv4.ts src/telemetry.ts --outdir` (`../stuff/crates/stuff-worker`) | same seven output names; default `bun build` does not run on this subset (`entry.ts` imports `../vendor/stats-producer` and `./build/wasm`) |
| `voxl-bundles` | `bundle-library --iife ../voxl/web/src <entry> <out>` ×4 (`client/main.ts`, `worker.ts`, `worklets/audio.ts`, `worklets/mic.ts`) | `client/main.ts --format=iife --target=browser --outfile` ×4 (`../voxl/web/src`) | exact commands of `dev/external/voxl-web.xsh`; four processes each side |

Artifacts are compared by relative name, bytes and sha256 (`artifacts_identical`). For
the transpile rows the names match and the contents differ by design (XTS emit format
vs Bun transpile format, e.g. mitt `src/index.js` 607 B vs 830 B in the reference
run); for the emit rows and the bundle rows the two sides write different outputs by
design too. The benchmark is a throughput comparison, not an output-equality check;
XTS output byte identity is checked against the round-53 hashes in the campaign
records. Bun stdout (its per-file summary lines) is recorded as
`bun_stdout_sha256`/`bun_stdout_bytes`.

## What is measured

- **cold** — XTS `XSH_PREPARED_CACHE=off`, `--rounds` fresh-process runs of the row's
  step chain; a multi-step row sums its steps. Median = `xts_cold_ms`.
- **warm** — XTS with `XSH_PREPARED_CACHE=<abs>/prepared/<row>`: one warmup run (at
  least one, even with `--warmups 0`) populates the cache, then `--rounds` runs with
  `XSH_PREPARED_CACHE_RECEIPT=<abs>/receipts/<row>.jsonl`. `xts_warm_hit` is true when
  every measured step logged `"lookup":"hit"` (the first hit promotes with a full
  proof, the following hits trust the persisted proof). `xts_warm_ms` is the median
  process wall, `xts_warm_walls_ms` all rounds.
- **execution allocations** — `xsht runtime-stats --json` on the same row steps under
  the warm cache: `xts_exec_allocs`, `xts_exec_bytes` and `xts_exec_ms`
  (`execution.alloc_count`, `execution.alloc_bytes`,
  `wall_time_ns.execution_exclusive`, summed over the steps). Bun has no allocation
  counter.
- **Bun** — `--rounds` invocations of the row's Bun steps, one process per step,
  startup included; `bun_ms` is the median total process wall. Bun has no prepared
  cache, so its cold and warm numbers are the same process wall; `bun_ms` is always
  measured when a row section runs.
- **startup** — `bun build --no-bundle empty.ts --outdir`: median process wall of
  `--rounds` invocations (`startup.median_ms`); the r53 reference was 2 ms.
- **host load** — `unix.load_average()` one/five/fifteen before and after the rows
  (`host_before`, `host_after`).

Derived per row: `bun_over_xts_warm_permille = bun_ms * 1000 / xts_warm_ms` and
`gap_to_0_80_x100 = 80 * xts_warm_ms / bun_ms` (= 0.80 / ratio × 100; the target is a
ratio ≥ 0.80, i.e. XTS warm ≤ 1.25 × Bun). `target_met` compares `xts_warm_ms` with
`target_ms`.

## Pins

- **Bun 1.5.0** (official `oven-sh/bun` `bun-v1.5.0` assets; no repository pin exists
  for `linux-aarch64` — the repo pins only darwin-arm64 `f194c2c9…` and
  linux-x64-musl `f3566d9e…`):
  - linux-aarch64: zip 76,281,633 B sha256
    `24f0230bcb70747cf48920197a22ba4e057d67636381a3a764b6a77f7062f159`, exe
    142,603,096 B sha256
    `7f88e16aa5cf5a683d25b6896d10f1c9bd3d3c060055f668c309904da4d04a29`,
    `bun --version` = 1.5.0 (revision 1.5.0+9749a871a).
  - darwin-aarch64 (informational runs): zip sha256 `f194c2c9…` (README pin), exe
    138,704,976 B sha256
    `1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00`.
  The report records the `bun --version`, `bun_sha256` and `bun_bytes` it ran with.
- **XSH pair** — the pinned `tools.toml` pair acquired by `dev/acquire`; the report
  records `xsh --version`, `xsht --version` and their sha256/bytes (`tool:xsh`,
  `tool:xsht` pins), plus the driver script pin.
- **Inputs** — every measured row records the sha256/bytes of its inputs
  (`inputs`: `tests/project`, `tests/external/mitt`, `tests/external/tinyspy`,
  `../stuff` at 43c9b4a2, `../voxl/web/src` tree).

## Ladder (Milestone-2 baseline → targets)

Baseline is the committed Milestone-2 table (Linux arm64, `aeff83c03` pair,
`3e8fd5df`; XTS warm and Bun medians in ms, gap = 0.80 / (Bun/XTS), rounded):

| row | baseline XTS warm ms | baseline Bun ms | baseline gap to 0.80 | target ms | target class |
| --- | ---: | ---: | ---: | ---: | --- |
| `xts-emit-project` | 112 | 2 | 45× | 50 | emit |
| `xts-emit-mitt` | 150 | 2 | 60× | 50 | emit (mitt tier 200 met at ≤50) |
| `xts-transpile-mitt` | 251 | 2 | 100× | 200 | mitt |
| `xts-bundle-mitt` | 155 | 4 | 31× | 200 | mitt |
| `xts-emit-tinyspy` | 298 | 2 | 119× | 100 | tinyspy emit |
| `xts-transpile-tinyspy` | 725 | 3 | 193× | – | unset (report gap only) |
| `xts-bundle-tinyspy` | 307 | 4 | 61× | – | unset (report gap only) |
| `stuff-worker-transpile` | 1425 | – | – | – | unset (report gap only); r53 left Bun unmeasured |
| `stuff-dashboard-transpile` | 1361 | 4 | 272× | – | unset (report gap only) |
| `voxl-bundles` | 1893 | 10 | 151× | 500 | voxl |

The ladder targets are the warm tiers adopted for the warm-path campaign (round 54
brief): mitt rows ≤ 200 ms, emit rows ≤ 50 ms, tinyspy emit ≤ 100 ms, voxl ≤ 500 ms;
rows marked unset inherit no target yet and report the gap to 0.80 only. The
Milestone-2 baseline warm numbers included one promoted-proof round in each median
(see the caveats in the roadmap record); the first hit in a fresh cache costs ~259 ms
of proof, later hits ~36 ms of decode + structure.

Not Bun-comparable and left out of the table: the five check rows
(`xts-check-project`, `xts-check-multiple`, `xts-bundle-check-multiple`,
`xts-check-project-lib`, `xsh-frontend`) because Bun 1.5.0 `bun build` does not
type-check, and the two bench rows (`bench-tinyspy`, `bench-external-tinyspy`).

## Report format

Human output: a header with the tool versions and platform, the host load before and
after, one line per row, then `report: <path>`. Machine output
(`.work/tmp/xsh-bun-equivalent/report.json`, `--json PATH`):

```
{
  "tool": "xsh-bun-equivalent", "version": 1,
  "platform": "Linux-aarch64", "authoritative": true,
  "xsh": "xsh 0.0.1 (<sha>)", "xsht": "xsht 0.0.1 (<sha>)",
  "bun": "1.5.0", "bun_sha256": "...", "bun_bytes": N,
  "xts_rev": "<sha>", "rounds": 3, "warmups": 1,
  "host_before": {"hostname", "sysname", "machine", "release", "load_one", "load_five", "load_fifteen"},
  "host_after": {...},
  "pins": [{"name", "bytes", "sha256"}, ...],
  "startup": {"rounds": N, "walls_ms": [...], "median_ms": N},
  "rows": [{
    "row", "kind", "pairing", "inputs": [{"name","bytes","sha256"}],
    "xts_cold_ms", "xts_cold_walls_ms", "xts_warm_ms", "xts_warm_walls_ms", "xts_warm_hit",
    "xts_exec_allocs", "xts_exec_bytes", "xts_exec_ms",
    "bun_ms", "bun_walls_ms", "bun_over_xts_warm_permille", "gap_to_0_80_x100",
    "baseline_warm_ms", "target_ms", "target_class", "target_met",
    "xts_stdout_sha256", "xts_stdout_bytes", "bun_stdout_sha256", "bun_stdout_bytes",
    "xts_artifacts": [{"name","bytes","sha256"}], "bun_artifacts": [...],
    "artifacts_identical", "skipped", "note"
  }],
  "notes": ["..."]
}
```

The Milestone-2 baseline table in [docs/roadmap.md](../../docs/roadmap.md) predates a
committed driver: it was measured with the ad-hoc round-53 container scripts (same
pairing and commands). This script is the committed version of that campaign; rerun
it after a pin bump to record the new pair, and update the ladder in the roadmap with
the fresh `report.json`.
