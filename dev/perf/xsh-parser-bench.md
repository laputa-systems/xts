# XSH parser-producer acceptance benchmark

[xsh-parser-bench.xsh](xsh-parser-bench.xsh) is a pinned, reproducible benchmark that
uses XTS's real parser workload as an acceptance benchmark for XSH producer
(representation) improvements. It instruments only XTS's public use of XSH — global
variables, records, enum payloads, field writes, record spreads and maps — so it
accepts XSH semantics as they are; nothing in it asks for XTS-specific primitives.

Owner steering (2026-12-29): make XSH representation efficiency the critical path for
XTS performance (single-allocation records, inline enum payloads, efficient COW
updates), and use this workload as the permanent acceptance benchmark for XSH
producer changes.

## Run

From the XTS repository root, with the XSH pair to test in `.work/tools`
(`bin=$(dev/acquire)` puts the pinned `aeff83c03` pair there), or pass explicit
binaries:

```sh
mkdir -p .work/tmp
export PATH="$PWD/.work/tools:$PATH" XSH_MODULE_PATH=. TMPDIR="$PWD/.work/tmp"
xsh dev/perf/xsh-parser-bench.xsh                          # everything
xsh dev/perf/xsh-parser-bench.xsh --json .work/tmp/xsh-parser-bench/report.json
xsh dev/perf/xsh-parser-bench.xsh --only parse             # steady-state parse rows only
xsh dev/perf/xsh-parser-bench.xsh --only records           # per-record construction costs
xsh dev/perf/xsh-parser-bench.xsh --only warm --rounds 3   # warm whole-row wall
xsh dev/perf/xsh-parser-bench.xsh --xsh /path/to/xsh --xsht /path/to/xsht
```

Options: `--n1 N` / `--n2 N` (parse passes per process, default 10 / 50), `--rounds N`
(warm rounds after one warmup, default 3), `--only list`, `--json PATH`.

The script clears the child environment (`/usr/bin/env -i PATH=<xsh dir>:/usr/bin:/bin
TMPDIR=.work/tmp XSH_MODULE_PATH=.`), like `dev/perf/consumers.xsh`, so allocation
counts are host-independent: `xsht runtime-stats` counts copied environment strings
once in `execution.alloc_bytes`, and the fixed short relative `PATH` keeps that
constant. Use the default `--xsh .work/tools/xsh` / `--xsht .work/tools/xsht`
(the distributed `dev/acquire` layout) for runs you want to compare across lanes.

Scratch and reports go under `.work/tmp/xsh-parser-bench/` (recreated per run);
`report.json` is always written there and copied to `--json PATH` when given.
The `voxl-bundles` warm row needs `../voxl/web/src` next to the repository and is
skipped with a note when absent; the parse and records rows use only in-repo
fixtures (`tests/external/tinyspy`, `tests/external/mitt`).

## Pins and what is reported

The report records the `xsh --version` and `xsht --version` strings (commit hashes)
and SHA-256 pins of the fixtures and of the driver script itself:

| pin | bytes | sha256 |
| --- | ---: | --- |
| `tests/external/tinyspy/test/index.test.ts` (acceptance row `tinyspy-test`) | 16500 | `1f9fdce31e9a412eccf0f1989f63286b168222528446c1615805416e4820fb04` |
| `tests/external/tinyspy/src/spyOn.ts` (`tinyspy-spyon`) | 4889 | printed by the bench |
| `tests/external/mitt/src/index.ts` (`mitt-index`) | 3723 | printed by the bench |
| `dev/perf/xsh-parser-bench.xsh` (driver) | — | printed by the bench |

### 1. Parse steady-state (`parse`)

For each row the bench runs the driver through `xsht runtime-stats --json`:

```
xsht runtime-stats --json OUT dev/perf/xsh-parser-bench.xsh -- --drive parse FILE N
```

with N1 passes in one process and N2 passes in one process (default 10 and 50),
under a warm `XSH_PREPARED_CACHE` created by `xsh` itself (`0700` directory; a
pre-created directory with looser mode makes every store fail). Steady-state per
pass is

```
steady = (stats(N2) - stats(N1)) / (N2 - N1)
```

where `stats(N)` is `execution.alloc_count`, `execution.alloc_bytes` and
`wall_time_ns.execution_exclusive` from the runtime-stats JSON. The report has
`alloc_n1`, `alloc_n2`, `bytes_n1`, `bytes_n2`, `steady_allocs`, `steady_bytes`,
`steady_exec_ns`, and `ratio_permille` (`steady_allocs * 1000 / 363884`) for
`tinyspy-test`.

Allocation counts on the parse path are deterministic run to run (parser-path
variance is within ±10%); `steady_exec_ns` is informational — wall time is noisy
under host load.

### 2. Per-record construction (`records`)

One process per probe and N, `N1 = 100`, `N2 = 1100` iterations:

```
xsht runtime-stats --json OUT dev/perf/xsh-parser-bench.xsh -- --drive record NAME N
```

and `allocs_iter_x10` / `bytes_iter_x10` = `(stats(N2) - stats(N1)) * 10 / (N2 - N1)`
(allocs and bytes per iteration, times ten so the fractional field-write cost shows).

| probe | iteration |
| --- | --- |
| `span` | `model.Span(start: i, end: i + 1)` — two-field record |
| `payload` | `model.ReadName("x")` — enum payload record |
| `statement` | `model.Statement(...)` — 12-field statement record |
| `list` | `[model.Span(start: i, end: i)]` — one-element list of a two-field record (includes the Span) |
| `fieldwrite` | two field writes per iteration on a shared `CursorContext` (`cur.context.f = v`) |
| `spread` | `cur = {...cur, context: {...cur.context, f: 1}}` plus one field write per iteration |
| `map_assign` | `m[k] = v` updating an existing key on a shared 100-entry `Map` (persistent copy) |
| `map_rebuild` | `{k: v for {k, v} in m}` comprehension rebuild of a 100-entry `Map` plus one assign |

### 3. Warm whole-row wall (`warm`)

For the parse-heavy consumer rows — `xts-emit-tinyspy`, `xts-emit-mitt`,
`xts-transpile-tinyspy`, `xts-transpile-mitt`, `voxl-bundles` (four
`bundle-library --iife` steps summed) — the bench stages the row's inputs exactly as
`dev/perf/consumers.xsh` does, runs one warmup and then `--rounds` plain
`xsh src/xts.xsh -- <argv>` runs with a warm `XSH_PREPARED_CACHE` and
`XSH_PREPARED_CACHE_RECEIPT`, and reports the median process wall (`median_ms`, plus
`walls_ms`) and whether the receipt shows a cache hit (`hit`). Process wall includes
process startup and the prepared-cache hit prep.

## Acceptance

For XSH-737 (record construction / spread / map comprehension):

- **`tinyspy-test` steady-state parse allocations ≤ 50% of 363,884 = 181,942
  allocs/pass** (the baseline is XTS `49c7eaa2`, round 55 of the warm-path campaign;
  order-of-magnitude improvements are welcome), with byte-identical XTS output and
  unchanged COW semantics.
- Per-record targets (before → target, from the ticket): `span` 3 → ≤ 1 alloc,
  `payload` 8 → ≤ 1–2, `statement` 13 → ≤ 1–2, one-element list 8 (including the
  Span) → ≤ 2 list overhead, `spread` 19 allocs / 6,144 B → ≤ 3 allocs / ≤ 600 B
  (or in-place when uniquely owned), `map_rebuild` 447 → persistent/pre-sized.
- Nothing here changes XSH semantics or adds XTS-specific runtime primitives; cache
  hit/miss/disabled equivalence and the receipt contract stay as they are.

## Report format

Human output: one line per row, then `report: <path>`. Machine output
(`.work/tmp/xsh-parser-bench/report.json`):

```
{
  "tool": "xsh-parser-bench", "version": 1,
  "xsh": "xsh 0.0.1 (<commit>)", "xsht": "xsht 0.0.1 (<commit>)",
  "n1": 10, "n2": 50, "rounds": 3,
  "pins": [{"name": "...", "sha256": "...", "bytes": N}, ...],
  "parse": [{"row", "file", "bytes", "n1", "n2", "alloc_n1", "alloc_n2", "steady_allocs",
             "bytes_n1", "bytes_n2", "steady_bytes", "steady_exec_ns", "baseline_allocs",
             "ratio_permille"}],
  "records": [{"name", "what", "n1", "n2", "alloc_n1", "alloc_n2", "allocs_iter_x10",
               "bytes_n1", "bytes_n2", "bytes_iter_x10"}],
  "warm": [{"row", "rounds", "walls_ms", "median_ms", "hit"}],
  "notes": ["..."]
}
```

## Reference run (pinned `aeff83c03` pair, macOS arm64 host, 2026-12-29)

Informational reference for the report's shape (Linux arm64 is authoritative for
timing; allocation counts are host-independent because the child environment is
cleared to relative values):

| parse row | steady allocs/pass | steady bytes/pass | bytes |
| --- | ---: | ---: | ---: |
| `tinyspy-test` (`tests/external/tinyspy/test/index.test.ts`) | 363,596 (baseline 363,884, ratio 999‰) | 88.4 MB | 16,500 |
| `tinyspy-spyon` (`tests/external/tinyspy/src/spyOn.ts`) | 100,984 | 21.6 MB | 4,889 |
| `mitt-index` (`tests/external/mitt/src/index.ts`) | 34,816 | 7.7 MB | 3,723 |

| record probe | allocs/iter (x10) | bytes/iter (x10) |
| --- | ---: | ---: |
| `span` | 2.0 (20) | 120 (1,200) |
| `payload` | 4.0 (40) | 152 (1,520) |
| `statement` | 11.0 (110) | 848 (8,480) |
| `list` | 4.0 (40) | 280 (2,800) |
| `fieldwrite` (two writes per iteration) | 5.0 (50) | 432 (4,320) |
| `spread` | 17.0 (170) | 6,104 (61,040) |
| `map_assign` | 24.0 (240) | 10,656 (106,560) |
| `map_rebuild` | 435.4 (4,354) | 42,858 (428,580) |

Warm whole-row wall (`--rounds 1`, warm hit, macOS arm64 under load ~15):
`xts-emit-tinyspy` 728 ms, `xts-emit-mitt` 201 ms, `xts-transpile-tinyspy` 784 ms,
`xts-transpile-mitt` 341 ms, `voxl-bundles` 2,166 ms (4 steps summed). The Linux
arm64 warm table in `docs/roadmap.md` (Milestone 2 baseline, `3e8fd5df`) is the
reference for wall time; these are 1-round local observations only.

Note: probe shape affects the absolute per-construct numbers a little versus the
round-55 ad-hoc probes (e.g. `span` 2.0 here vs 3 there, `statement` 11 vs 13); use
the benchmark's own numbers and `report.json` for before/after comparisons, not the
round-55 table.

`report.json` from each run is kept under `.work/tmp/xsh-parser-bench/` (scratch,
disposable).
