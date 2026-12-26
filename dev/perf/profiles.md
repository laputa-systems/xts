# XTS hot-site profiles

Profiles of the XTS CLI (`src/xts.xsh`) on the campaign-14 workloads, taken with the pinned XSH/XSHT pair, to show where XTS time and allocation traffic go.
Every number here is instrumented: `xsht profile` reports call counts, inclusive/exclusive call time and allocation requests recorded at evaluator profiling hooks; `xsht runtime-stats` reports monotonic wall and process CPU time at phase boundaries and thread-attributed allocation traffic.
They are attribution data, not performance samples; no speedup is claimed.

## Conditions

- Base commit: `c38af5b` (`docs(roadmap): record leading question type args and TS1490 pre-scan`), the merge-base of `feat/unit-perf-profile` and local main. Main was mid-merge (`refusals-18`) while the profiles ran; the branch was cut from `c38af5b`.
- Binaries (sha256): `xsht` `fe5465140e36c61bbc1b6aa5694c7758b83c4455fe9977f6e992b423f90ffd4a`; `xsh` `b9634be148389a74e401bf495bd2f082fc73c5f8711ced69a6545658ea5898d4`. Both report `0.0.1 (b2930301…)`.
- Environment for every run: `XSH_MODULE_PATH=.`, `PATH="$PWD/.work/tools:$PATH"`, `TMPDIR="$PWD/.work/tmp"`, `XSH_PREPARED_CACHE=off`.
- Host: macOS arm64. Load average at the start of the run: 62.9 / 70.9 / 73.3 (1/5/15); it stayed between roughly 45 and 65 for the whole run. The host was noisy for the entire measurement window, so wall and CPU times are noisy in absolute terms; the per-site attribution is unaffected.
- Runs per script workload: one discarded warmup `xsht profile` run, then 3 measured `xsht profile` runs and 3 measured `xsht runtime-stats` runs, each with a fresh output directory. Tables report the median of the 3 runs; the critical path comes from the run whose critical-path total is the median.
- `xsht profile` / `xsht runtime-stats` wrap a script invocation (`src/xts.xsh -- …`). `xsht check` is an xsht subcommand, so the xsh-frontend workload is measured with `/usr/bin/time -l` and its own stage line instead of a profile JSON.
- Raw reports live under `.work/tmp/perf/profiles/` (warmup runs) and `.work/tmp/perf/raw/<id>/` (measured runs); they are disposable scratch. The commands below reproduce them.

## What was run

| workload | args after `src/xts.xsh --` |
| --- | --- |
| tinyspy-emit | `emit .work/tmp/perf/emit-tinyspy` |
| mitt-emit | `emit .work/tmp/perf/emit-mitt` |
| tinyspy-transpile | `transpile tests/external/tinyspy .work/tmp/perf/out/tinyspy src/constants.ts src/index.ts src/internal.ts src/restoreAll.ts src/spy.ts src/spyOn.ts src/utils.ts` |
| tinyspy-bundle | `bundle-library tests/external/tinyspy src/index.ts .work/tmp/perf/out/tinyspy/bundle.mjs` |
| stuff-worker-transpile | `transpile --rewriteRelativeImportExtensions ../../../../stuff/crates/stuff-worker .work/tmp/perf/out/stuff-worker entry.ts src/coordinator.ts src/gateway.ts src/runtime-types.ts src/s3.ts src/sigv4.ts src/telemetry.ts` |
| voxl-bundles | `bundle-library --iife ../../../../voxl/web/src client/main.ts .work/tmp/perf/out/voxl/client.js` |
| xsh-frontend | `xsht check --summary --format json src/xts.xsh` |
| bench-external-tinyspy | `xsh bench/external.xsh -- tests/external/tinyspy/src/constants.ts … utils.ts` |
| bench-tinyspy | `xsh bench/tinyspy.xsh` |

The two `emit` workloads need a `main.ts`, so the fixture sources are staged the way `dev/perf/consumers.xsh` does: `tests/external/tinyspy/src/*.ts` into `.work/tmp/perf/emit-tinyspy/` with `index.ts` renamed `main.ts`, and `tests/external/mitt/src/index.ts` into `.work/tmp/perf/emit-mitt/main.ts`. `emit tests/external/tinyspy/src` directly fails with TS6053. The stuff-worker and voxl checkouts were reached at `../../../../stuff` and `../../../../voxl` from the lane worktree.

## Summary

| workload | wall run_inclusive | cpu run_inclusive | preparation share (wall) | execution_exclusive (wall) | execution alloc | construction alloc | profile complete |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| tinyspy-emit | 10479.8 ms | 4173.8 ms | 93.2% | 768.1 ms | 169.6 MB / 1,289,053 allocs | 7.36 GB / 43,138,685 allocs, peak 691.0 MB | yes |
| mitt-emit | 14858.6 ms | 4258.8 ms | 99.4% | 83.8 ms | 40.8 MB / 295,506 allocs | 7.36 GB / 43,138,685 allocs, peak 691.0 MB | yes |
| tinyspy-transpile | 10931.1 ms | 3920.2 ms | 90.1% | 832.3 ms | 169.4 MB / 1,288,113 allocs | 7.36 GB / 43,138,711 allocs, peak 691.0 MB | yes |
| tinyspy-bundle | 9880.6 ms | 4055.0 ms | 94.6% | 563.1 ms | 185.6 MB / 1,492,312 allocs | 7.36 GB / 43,138,691 allocs, peak 691.0 MB | yes |
| stuff-worker-transpile | 24232.4 ms | 7301.7 ms | 70.3% | 7832.6 ms | 1348.2 MB / 12,209,613 allocs | 7.36 GB / 43,138,715 allocs, peak 691.0 MB | no (dropped 224,596) |
| voxl-bundles | 17042.6 ms | 5810.0 ms | 72.9% | 4616.5 ms | 1107.7 MB / 10,483,614 allocs | 7.36 GB / 43,138,695 allocs, peak 691.0 MB | no (dropped 125,995) |

`runtime-stats` alloc_counter/bytes are thread-attributed allocation requests, not retained bytes; `construction` is the preparation of the XTS program (the `src/*.xsh` modules) and is almost identical for every workload because it prepares the same CLI; `execution` is the XTS CLI work itself.

## tinyspy-emit — tinyspy emit

Command: `xsht profile --quiet --json REPORT src/xts.xsh -- emit .work/tmp/perf/emit-tinyspy` (and the same argv under `xsht runtime-stats --json REPORT`).

Profile: xsht-profile/1; 1192 sites, 3015 edges; complete true/true/true; exit status 0/0/0; completeness run 1: dropped 0, omitted_path_calls 0, opaque_regions 0, overhead 19 ns/hook.

### Runtime stats (medians of 3 runs)

| metric | wall_time_ns | cpu_time_ns |
| --- | ---: | ---: |
| run_inclusive | 10479.8 ms | 4173.8 ms |
| preparation_inclusive | 10083.8 ms | 3864.1 ms |
| project_parse_load_exclusive | 176.4 ms | 82.7 ms |
| check_solve_fact_build_exclusive | 8958.7 ms | 3256.1 ms |
| declaration_publication_exclusive | 121.3 ms | 49.0 ms |
| lower_verify_install_exclusive | 877.5 ms | 476.3 ms |
| preparation_other_exclusive | 6.8 ms | 0.7 ms |
| execution_exclusive | 768.1 ms | 309.4 ms |
| execution_finish_exclusive | 768.2 ms | 309.5 ms |
| finish_exclusive | 0.0 ms | 0.0 ms |
| unattributed | 0.4 ms | 0.2 ms |

- Preparation share of run_inclusive (median of per-run shares): wall 93.2%, cpu 92.6%; execution_exclusive share: wall 6.8%, cpu 7.4%.
- Execution (median): alloc_count 1,289,053, alloc_bytes 169,603,325 (169.6 MB), peak_bytes 6,695,057 (6.7 MB), live_bytes 0.
- Construction (median): alloc_count 43,138,685, alloc_bytes 7,359,656,779 (7.36 GB), peak_bytes 690,969,260 (691.0 MB), live_bytes 24,806,534.
- Per-run wall: 11282 / 10480 / 10427 ms; cpu: 4259 / 4174 / 4059 ms; status: 0/0/0.

### Top 15 sites by inclusive_ns (median of 3 runs)

| kind | name | file:line | calls | inclusive | exclusive | alloc_count | alloc_bytes |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| proc | directory | src/project/program.xsh:92 | 1 | 656.1 ms | 0.7 ms | 1,282,434 | 169,422,931 |
| pure | compile | src/project/program.xsh:249 | 1 | 653.1 ms | 0.7 ms | 1,281,754 | 169,113,412 |
| pure | load | src/project/program.xsh:228 | 1 | 430.8 ms | 0.5 ms | 579,377 | 115,747,148 |
| pure | parse | src/parser/parser.xsh:10345 | 7 | 429.5 ms | 0.2 ms | 578,433 | 115,612,040 |
| pure | parse_as | src/parser/parser.xsh:10379 | 7 | 429.3 ms | 15.8 ms | 578,276 | 115,544,564 |
| pure | parse | src/project/program.xsh:38 | 6 | 421.8 ms | 0.1 ms | 550,375 | 111,388,578 |
| pure | function_statement | src/parser/parser.xsh:7555 | 130 | 273.8 ms | 11.1 ms | 407,482 | 85,174,292 |
| pure | finish | src/project/program.xsh:336 | 1 | 218.6 ms | 0.5 ms | 701,887 | 53,290,528 |
| pure | emit | src/emit/printer.xsh:1308 | 7 | 192.3 ms | 0.2 ms | 641,643 | 46,478,889 |
| pure | emit_lines | src/emit/printer.xsh:1347 | 7 | 192.0 ms | 10.4 ms | 641,079 | 46,398,721 |
| pure | expression | src/parser/parser.xsh:5036 | 123 | 157.1 ms | 25.3 ms | 235,840 | 48,965,940 |
| pure | argument_list | src/parser/parser.xsh:3854 | 79 | 156.7 ms | 10.9 ms | 129,814 | 29,596,983 |
| pure | function_block | src/parser/parser.xsh:6209 | 9 | 156.6 ms | 1.3 ms | 218,102 | 45,434,411 |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 382 | 118.0 ms | 7.6 ms | 189,386 | 37,935,724 |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 426 | 109.3 ms | 5.8 ms | 167,457 | 33,400,668 |

### Top 15 sites by alloc_bytes (median of 3 runs)

| kind | name | file:line | calls | alloc_count | alloc_bytes | inclusive |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| proc | directory | src/project/program.xsh:92 | 1 | 1,282,434 | 169,422,931 | 656.1 ms |
| pure | compile | src/project/program.xsh:249 | 1 | 1,281,754 | 169,113,412 | 653.1 ms |
| pure | load | src/project/program.xsh:228 | 1 | 579,377 | 115,747,148 | 430.8 ms |
| pure | parse | src/parser/parser.xsh:10345 | 7 | 578,433 | 115,612,040 | 429.5 ms |
| pure | parse_as | src/parser/parser.xsh:10379 | 7 | 578,276 | 115,544,564 | 429.3 ms |
| pure | parse | src/project/program.xsh:38 | 6 | 550,375 | 111,388,578 | 421.8 ms |
| pure | function_statement | src/parser/parser.xsh:7555 | 130 | 407,482 | 85,174,292 | 273.8 ms |
| pure | finish | src/project/program.xsh:336 | 1 | 701,887 | 53,290,528 | 218.6 ms |
| pure | expression | src/parser/parser.xsh:5036 | 123 | 235,840 | 48,965,940 | 157.1 ms |
| pure | emit | src/emit/printer.xsh:1308 | 7 | 641,643 | 46,478,889 | 192.3 ms |
| pure | emit_lines | src/emit/printer.xsh:1347 | 7 | 641,079 | 46,398,721 | 192.0 ms |
| pure | function_block | src/parser/parser.xsh:6209 | 9 | 218,102 | 45,434,411 | 156.6 ms |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 382 | 189,386 | 37,935,724 | 118.0 ms |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 426 | 167,457 | 33,400,668 | 109.3 ms |
| pure | argument_list | src/parser/parser.xsh:3854 | 79 | 129,814 | 29,596,983 | 156.7 ms |

### Top 12 definitions by inclusive alloc_bytes (summed over call sites)

Sums over all call sites of a definition; a recursive definition or one with many call sites over-counts its subtree, so read this as "which definitions see the most allocation traffic", not as a partition.

| kind | name | file:line | call sites | calls | inclusive alloc_bytes | inclusive |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| proc | directory | src/project/program.xsh:92 | 1 | 1 | 169,422,931 | 656.1 ms |
| pure | compile | src/project/program.xsh:249 | 1 | 1 | 169,113,412 | 653.1 ms |
| pure | expression | src/parser/parser.xsh:5036 | 18 | 445 | 126,245,689 | 421.0 ms |
| pure | load | src/project/program.xsh:228 | 1 | 1 | 115,747,148 | 430.8 ms |
| pure | parse | src/project/program.xsh:38 | 2 | 7 | 115,631,708 | 429.8 ms |
| pure | parse | src/parser/parser.xsh:10345 | 1 | 7 | 115,612,040 | 429.5 ms |
| pure | parse_as | src/parser/parser.xsh:10379 | 1 | 7 | 115,544,564 | 429.3 ms |
| pure | function_block | src/parser/parser.xsh:6209 | 7 | 48 | 87,822,608 | 266.4 ms |
| pure | function_statement | src/parser/parser.xsh:7555 | 2 | 132 | 86,869,020 | 278.1 ms |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 3 | 817 | 71,701,928 | 228.1 ms |
| pure | expression_names | src/emit/names.xsh:47 | 34 | 1,716 | 63,031,320 | 83.5 ms |
| pure | finish | src/project/program.xsh:336 | 1 | 1 | 53,290,528 | 218.6 ms |

### Critical path (run 1, total 656.1 ms)

1. proc directory — src/project/program.xsh:92 — 656.1 ms
2. pure compile — src/project/program.xsh:249 — 653.1 ms
3. pure load — src/project/program.xsh:228 — 430.8 ms
4. pure parse — src/project/program.xsh:38 — 421.8 ms
5. pure parse — src/parser/parser.xsh:10345 — 421.7 ms
6. pure parse_as — src/parser/parser.xsh:10379 — 421.6 ms
7. pure function_block — src/parser/parser.xsh:6209 — 156.6 ms
8. pure function_statement — src/parser/parser.xsh:7555 — 151.5 ms
9. pure variable_statement — src/parser/parser.xsh:6531 — 82.5 ms
10. pure expression — src/parser/parser.xsh:5036 — 72.3 ms
11. pure argument_list — src/parser/parser.xsh:3854 — 24.7 ms
12. pure expression — src/parser/parser.xsh:5036 — 20.2 ms
13. pure merge_marker — src/parser/parser.xsh:3915 — 12.2 ms

### Self time by module (exclusive_ns, median of 3 runs)

| module | exclusive | share |
| --- | ---: | ---: |
| parser | 361.0 ms | 55.0% |
| emit | 106.2 ms | 16.2% |
| core | 88.5 ms | 13.5% |
| scanner | 67.7 ms | 10.3% |
| project | 31.6 ms | 4.8% |
| entry | 0.1 ms | 0.0% |
| total | 656.2 ms | 100.0% |

### XSH method calls (top 8 by exclusive, summed over call sites)

| method | calls | sites | exclusive | alloc_count | alloc_bytes |
| --- | ---: | ---: | ---: | ---: | ---: |
| byte_slice | 6,082 | 15 | 0.7 ms | 6,083 | 159,568 |
| is_empty | 11,966 | 139 | 0.7 ms | 1 | 1,152 |
| glob | 1 | 1 | 0.5 ms | 65 | 3,191 |
| matches | 21 | 3 | 0.3 ms | 10 | 3,320 |
| get | 145 | 11 | 0.1 ms | 382 | 28,813 |
| len | 1,373 | 35 | 0.1 ms | 1 | 288 |
| split | 332 | 9 | 0.1 ms | 720 | 69,240 |
| add | 399 | 13 | 0.1 ms | 731 | 51,704 |

Unobserved (run 1): entry-script preparation (see xsht runtime-stats); fused par-map/reduce workers; external command internals; cross-thread frees debit the freeing thread, not the allocating site; per-worker critical path frames.

## mitt-emit — mitt emit

Command: `xsht profile --quiet --json REPORT src/xts.xsh -- emit .work/tmp/perf/emit-mitt` (and the same argv under `xsht runtime-stats --json REPORT`).

Profile: xsht-profile/1; 727 sites, 1297 edges; complete true/true/true; exit status 0/0/0; completeness run 1: dropped 0, omitted_path_calls 0, opaque_regions 0, overhead 19 ns/hook.

### Runtime stats (medians of 3 runs)

| metric | wall_time_ns | cpu_time_ns |
| --- | ---: | ---: |
| run_inclusive | 14858.6 ms | 4258.8 ms |
| preparation_inclusive | 14593.6 ms | 4186.8 ms |
| project_parse_load_exclusive | 367.0 ms | 87.9 ms |
| check_solve_fact_build_exclusive | 12143.6 ms | 3474.1 ms |
| declaration_publication_exclusive | 232.8 ms | 60.6 ms |
| lower_verify_install_exclusive | 1757.8 ms | 540.1 ms |
| preparation_other_exclusive | 1.0 ms | 0.7 ms |
| execution_exclusive | 83.8 ms | 78.6 ms |
| execution_finish_exclusive | 83.9 ms | 78.7 ms |
| finish_exclusive | 0.1 ms | 0.1 ms |
| unattributed | 0.3 ms | 0.1 ms |

- Preparation share of run_inclusive (median of per-run shares): wall 99.4%, cpu 98.1%; execution_exclusive share: wall 0.6%, cpu 1.9%.
- Execution (median): alloc_count 295,506, alloc_bytes 40,803,907 (40.8 MB), peak_bytes 5,491,532 (5.5 MB), live_bytes 0.
- Construction (median): alloc_count 43,138,685, alloc_bytes 7,359,656,762 (7.36 GB), peak_bytes 690,969,260 (691.0 MB), live_bytes 24,806,526.
- Per-run wall: 19835 / 13031 / 14859 ms; cpu: 4259 / 4156 / 4282 ms; status: 0/0/0.

### Top 15 sites by inclusive_ns (median of 3 runs)

| kind | name | file:line | calls | inclusive | exclusive | alloc_count | alloc_bytes |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| proc | directory | src/project/program.xsh:92 | 1 | 222.9 ms | 0.6 ms | 289,219 | 38,264,776 |
| pure | function_statement | src/parser/parser.xsh:7555 | 20 | 217.4 ms | 5.8 ms | 158,820 | 29,748,732 |
| pure | compile | src/project/program.xsh:249 | 1 | 205.4 ms | 0.2 ms | 288,818 | 37,985,570 |
| pure | load | src/project/program.xsh:228 | 1 | 194.1 ms | 0.3 ms | 169,516 | 29,202,829 |
| pure | begin | src/project/program.xsh:171 | 1 | 193.8 ms | 0.0 ms | 169,023 | 29,129,097 |
| pure | parse | src/project/program.xsh:38 | 1 | 193.7 ms | 0.0 ms | 168,779 | 29,092,045 |
| pure | parse | src/parser/parser.xsh:10345 | 1 | 193.7 ms | 0.0 ms | 168,658 | 29,074,841 |
| pure | parse_as | src/parser/parser.xsh:10379 | 1 | 193.7 ms | 5.4 ms | 168,535 | 29,047,797 |
| pure | expression | src/parser/parser.xsh:5036 | 16 | 126.7 ms | 5.4 ms | 93,135 | 17,155,452 |
| pure | function_block | src/parser/parser.xsh:6209 | 1 | 107.9 ms | 0.3 ms | 86,190 | 14,841,560 |
| pure | sequence | src/parser/parser.xsh:6156 | 1 | 92.0 ms | 0.0 ms | 64,819 | 11,392,292 |
| pure | function_value | src/parser/parser.xsh:2973 | 3 | 82.6 ms | 0.8 ms | 52,813 | 10,386,300 |
| pure | function_block | src/parser/parser.xsh:6209 | 3 | 77.0 ms | 0.5 ms | 41,406 | 8,312,380 |
| pure | variable_statement | src/parser/parser.xsh:6531 | 3 | 39.6 ms | 0.5 ms | 7,623 | 1,473,272 |
| pure | argument_list | src/parser/parser.xsh:3854 | 15 | 39.0 ms | 3.0 ms | 16,815 | 3,838,684 |

### Top 15 sites by alloc_bytes (median of 3 runs)

| kind | name | file:line | calls | alloc_count | alloc_bytes | inclusive |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| proc | directory | src/project/program.xsh:92 | 1 | 289,219 | 38,264,776 | 222.9 ms |
| pure | compile | src/project/program.xsh:249 | 1 | 288,818 | 37,985,570 | 205.4 ms |
| pure | function_statement | src/parser/parser.xsh:7555 | 20 | 158,820 | 29,748,732 | 217.4 ms |
| pure | load | src/project/program.xsh:228 | 1 | 169,516 | 29,202,829 | 194.1 ms |
| pure | begin | src/project/program.xsh:171 | 1 | 169,023 | 29,129,097 | 193.8 ms |
| pure | parse | src/project/program.xsh:38 | 1 | 168,779 | 29,092,045 | 193.7 ms |
| pure | parse | src/parser/parser.xsh:10345 | 1 | 168,658 | 29,074,841 | 193.7 ms |
| pure | parse_as | src/parser/parser.xsh:10379 | 1 | 168,535 | 29,047,797 | 193.7 ms |
| pure | expression | src/parser/parser.xsh:5036 | 16 | 93,135 | 17,155,452 | 126.7 ms |
| pure | function_block | src/parser/parser.xsh:6209 | 1 | 86,190 | 14,841,560 | 107.9 ms |
| pure | sequence | src/parser/parser.xsh:6156 | 1 | 64,819 | 11,392,292 | 92.0 ms |
| pure | function_value | src/parser/parser.xsh:2973 | 3 | 52,813 | 10,386,300 | 82.6 ms |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 99 | 54,484 | 10,104,180 | 21.7 ms |
| pure | finish | src/project/program.xsh:336 | 1 | 118,813 | 8,707,029 | 11.1 ms |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 106 | 47,699 | 8,700,546 | 20.2 ms |

### Top 12 definitions by inclusive alloc_bytes (summed over call sites)

Sums over all call sites of a definition; a recursive definition or one with many call sites over-counts its subtree, so read this as "which definitions see the most allocation traffic", not as a partition.

| kind | name | file:line | call sites | calls | inclusive alloc_bytes | inclusive |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| proc | directory | src/project/program.xsh:92 | 1 | 1 | 38,264,776 | 222.9 ms |
| pure | compile | src/project/program.xsh:249 | 1 | 1 | 37,985,570 | 205.4 ms |
| pure | function_block | src/parser/parser.xsh:6209 | 4 | 13 | 30,509,860 | 220.2 ms |
| pure | function_statement | src/parser/parser.xsh:7555 | 1 | 20 | 29,748,732 | 217.4 ms |
| pure | load | src/project/program.xsh:228 | 1 | 1 | 29,202,829 | 194.1 ms |
| pure | begin | src/project/program.xsh:171 | 1 | 1 | 29,129,097 | 193.8 ms |
| pure | parse | src/project/program.xsh:38 | 1 | 1 | 29,092,045 | 193.7 ms |
| pure | parse | src/parser/parser.xsh:10345 | 1 | 1 | 29,074,841 | 193.7 ms |
| pure | parse_as | src/parser/parser.xsh:10379 | 1 | 1 | 29,047,797 | 193.7 ms |
| pure | expression | src/parser/parser.xsh:5036 | 7 | 42 | 23,081,235 | 167.5 ms |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 3 | 206 | 18,845,278 | 42.0 ms |
| pure | expression_names | src/emit/names.xsh:47 | 17 | 258 | 17,914,744 | 13.9 ms |

### Critical path (run 2, total 222.9 ms)

1. proc directory — src/project/program.xsh:92 — 222.9 ms
2. pure compile — src/project/program.xsh:249 — 205.4 ms
3. pure load — src/project/program.xsh:228 — 194.1 ms
4. pure begin — src/project/program.xsh:171 — 193.8 ms
5. pure parse — src/project/program.xsh:38 — 193.7 ms
6. pure parse — src/parser/parser.xsh:10345 — 193.7 ms
7. pure parse_as — src/parser/parser.xsh:10379 — 193.7 ms
8. pure function_block — src/parser/parser.xsh:6209 — 101.1 ms
9. pure function_statement — src/parser/parser.xsh:7555 — 100.8 ms
10. pure sequence — src/parser/parser.xsh:6156 — 65.0 ms
11. pure expression — src/parser/parser.xsh:5036 — 65.0 ms
12. pure function_value — src/parser/parser.xsh:2973 — 61.7 ms
13. pure function_block — src/parser/parser.xsh:6209 — 57.9 ms
14. pure function_statement — src/parser/parser.xsh:7555 — 57.6 ms
15. pure variable_statement — src/parser/parser.xsh:6531 — 40.7 ms
16. pure expression — src/parser/parser.xsh:5036 — 39.2 ms
17. pure argument_list — src/parser/parser.xsh:3854 — 31.7 ms
18. pure expression — src/parser/parser.xsh:5036 — 4.1 ms
19. pure name_token — src/parser/parser.xsh:246 — 0.1 ms
20. pure scan — src/scanner/scanner.xsh:670 — 0.0 ms
21. method byte_slice — src/scanner/scanner.xsh:771 — 0.0 ms

### Self time by module (exclusive_ns, median of 3 runs)

| module | exclusive | share |
| --- | ---: | ---: |
| parser | 114.5 ms | 51.4% |
| scanner | 74.6 ms | 33.5% |
| emit | 9.1 ms | 4.1% |
| project | 2.7 ms | 1.2% |
| core | 1.6 ms | 0.7% |
| entry | 0.1 ms | 0.0% |
| total | 222.9 ms | 100.0% |

### XSH method calls (top 8 by exclusive, summed over call sites)

| method | calls | sites | exclusive | alloc_count | alloc_bytes |
| --- | ---: | ---: | ---: | ---: | ---: |
| matches | 18 | 4 | 0.3 ms | 20 | 6,640 |
| glob | 1 | 1 | 0.2 ms | 20 | 1,165 |
| byte_slice | 2,086 | 8 | 0.2 ms | 2,087 | 51,896 |
| is_empty | 2,144 | 93 | 0.1 ms | 1 | 2,304 |
| len | 298 | 33 | 0.0 ms | 1 | 288 |
| get | 10 | 4 | 0.0 ms | 45 | 3,683 |
| split | 16 | 6 | 0.0 ms | 32 | 4,224 |
| find | 1 | 1 | 0.0 ms | 1 | 576 |

Unobserved (run 1): entry-script preparation (see xsht runtime-stats); fused par-map/reduce workers; external command internals; cross-thread frees debit the freeing thread, not the allocating site; per-worker critical path frames.

## tinyspy-transpile — tinyspy transpile

Command: `xsht profile --quiet --json REPORT src/xts.xsh -- transpile tests/external/tinyspy .work/tmp/perf/out/tinyspy src/constants.ts src/index.ts src/internal.ts src/restoreAll.ts src/spy.ts src/spyOn.ts src/utils.ts` (and the same argv under `xsht runtime-stats --json REPORT`).

Profile: xsht-profile/1; 1183 sites, 3011 edges; complete true/true/true; exit status 0/0/0; completeness run 1: dropped 0, omitted_path_calls 0, opaque_regions 0, overhead 34 ns/hook.

### Runtime stats (medians of 3 runs)

| metric | wall_time_ns | cpu_time_ns |
| --- | ---: | ---: |
| run_inclusive | 10931.1 ms | 3920.2 ms |
| preparation_inclusive | 9885.7 ms | 3636.7 ms |
| project_parse_load_exclusive | 178.4 ms | 81.9 ms |
| check_solve_fact_build_exclusive | 6737.3 ms | 3038.3 ms |
| declaration_publication_exclusive | 141.8 ms | 48.7 ms |
| lower_verify_install_exclusive | 1090.2 ms | 469.8 ms |
| preparation_other_exclusive | 2.4 ms | 0.7 ms |
| execution_exclusive | 832.3 ms | 300.9 ms |
| execution_finish_exclusive | 832.4 ms | 301.0 ms |
| finish_exclusive | 0.0 ms | 0.0 ms |
| unattributed | 0.1 ms | 0.1 ms |

- Preparation share of run_inclusive (median of per-run shares): wall 90.1%, cpu 92.4%; execution_exclusive share: wall 9.9%, cpu 7.6%.
- Execution (median): alloc_count 1,288,113, alloc_bytes 169,373,806 (169.4 MB), peak_bytes 6,603,868 (6.6 MB), live_bytes 0.
- Construction (median): alloc_count 43,138,711, alloc_bytes 7,359,658,488 (7.36 GB), peak_bytes 690,969,260 (691.0 MB), live_bytes 24,807,070.
- Per-run wall: 10972 / 8360 / 10931 ms; cpu: 3920 / 3908 / 3977 ms; status: 0/0/0.

### Top 15 sites by inclusive_ns (median of 3 runs)

| kind | name | file:line | calls | inclusive | exclusive | alloc_count | alloc_bytes |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| pure | transpile | src/project/library.xsh:33 | 1 | 377.0 ms | 0.6 ms | 1,281,186 | 168,983,505 |
| pure | parse | src/parser/parser.xsh:10345 | 7 | 255.7 ms | 0.1 ms | 578,484 | 115,595,352 |
| pure | parse_as | src/parser/parser.xsh:10379 | 7 | 255.7 ms | 13.1 ms | 578,323 | 115,519,196 |
| pure | function_statement | src/parser/parser.xsh:7555 | 130 | 186.8 ms | 9.5 ms | 407,477 | 85,137,300 |
| pure | expression | src/parser/parser.xsh:5036 | 123 | 109.2 ms | 20.5 ms | 235,835 | 48,736,588 |
| pure | function_block | src/parser/parser.xsh:6209 | 9 | 105.0 ms | 1.2 ms | 218,101 | 45,422,059 |
| pure | emitted | src/project/library.xsh:49 | 1 | 93.9 ms | 0.2 ms | 701,765 | 53,232,577 |
| pure | emit | src/emit/printer.xsh:1308 | 7 | 82.2 ms | 0.2 ms | 641,578 | 46,590,345 |
| pure | emit_lines | src/emit/printer.xsh:1347 | 7 | 82.0 ms | 4.5 ms | 641,018 | 46,526,241 |
| pure | expression_statement | src/parser/parser.xsh:6165 | 47 | 68.3 ms | 0.5 ms | 135,482 | 29,150,128 |
| pure | sequence | src/parser/parser.xsh:6156 | 47 | 67.8 ms | 0.4 ms | 134,611 | 29,061,668 |
| pure | argument_list | src/parser/parser.xsh:3854 | 79 | 62.8 ms | 3.4 ms | 129,811 | 29,722,703 |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 382 | 62.2 ms | 4.6 ms | 189,380 | 35,638,028 |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 426 | 57.5 ms | 4.6 ms | 167,449 | 31,101,388 |
| pure | operator_type | src/parser/parser.xsh:1577 | 430 | 52.1 ms | 3.7 ms | 143,851 | 26,394,096 |

### Top 15 sites by alloc_bytes (median of 3 runs)

| kind | name | file:line | calls | alloc_count | alloc_bytes | inclusive |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| pure | transpile | src/project/library.xsh:33 | 1 | 1,281,186 | 168,983,505 | 377.0 ms |
| pure | parse | src/parser/parser.xsh:10345 | 7 | 578,484 | 115,595,352 | 255.7 ms |
| pure | parse_as | src/parser/parser.xsh:10379 | 7 | 578,323 | 115,519,196 | 255.7 ms |
| pure | function_statement | src/parser/parser.xsh:7555 | 130 | 407,477 | 85,137,300 | 186.8 ms |
| pure | emitted | src/project/library.xsh:49 | 1 | 701,765 | 53,232,577 | 93.9 ms |
| pure | expression | src/parser/parser.xsh:5036 | 123 | 235,835 | 48,736,588 | 109.2 ms |
| pure | emit | src/emit/printer.xsh:1308 | 7 | 641,578 | 46,590,345 | 82.2 ms |
| pure | emit_lines | src/emit/printer.xsh:1347 | 7 | 641,018 | 46,526,241 | 82.0 ms |
| pure | function_block | src/parser/parser.xsh:6209 | 9 | 218,101 | 45,422,059 | 105.0 ms |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 382 | 189,380 | 35,638,028 | 62.2 ms |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 426 | 167,449 | 31,101,388 | 57.5 ms |
| pure | argument_list | src/parser/parser.xsh:3854 | 79 | 129,811 | 29,722,703 | 62.8 ms |
| pure | expression_statement | src/parser/parser.xsh:6165 | 47 | 135,482 | 29,150,128 | 68.3 ms |
| pure | sequence | src/parser/parser.xsh:6156 | 47 | 134,611 | 29,061,668 | 67.8 ms |
| pure | operator_type | src/parser/parser.xsh:1577 | 430 | 143,851 | 26,394,096 | 52.1 ms |

### Top 12 definitions by inclusive alloc_bytes (summed over call sites)

Sums over all call sites of a definition; a recursive definition or one with many call sites over-counts its subtree, so read this as "which definitions see the most allocation traffic", not as a partition.

| kind | name | file:line | call sites | calls | inclusive alloc_bytes | inclusive |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| pure | transpile | src/project/library.xsh:33 | 1 | 1 | 168,983,505 | 377.0 ms |
| pure | expression | src/parser/parser.xsh:5036 | 18 | 445 | 126,463,849 | 263.8 ms |
| pure | parse | src/parser/parser.xsh:10345 | 1 | 7 | 115,595,352 | 255.7 ms |
| pure | parse_as | src/parser/parser.xsh:10379 | 1 | 7 | 115,519,196 | 255.7 ms |
| pure | function_block | src/parser/parser.xsh:6209 | 7 | 48 | 87,949,456 | 200.4 ms |
| pure | function_statement | src/parser/parser.xsh:7555 | 2 | 132 | 86,832,028 | 190.0 ms |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 3 | 817 | 67,186,872 | 120.3 ms |
| pure | expression_names | src/emit/names.xsh:47 | 34 | 1,716 | 62,872,184 | 54.1 ms |
| pure | emitted | src/project/library.xsh:49 | 1 | 1 | 53,232,577 | 93.9 ms |
| pure | sequence | src/parser/parser.xsh:6156 | 5 | 123 | 50,840,696 | 110.7 ms |
| pure | emit | src/emit/printer.xsh:1308 | 1 | 7 | 46,590,345 | 82.2 ms |
| pure | emit_lines | src/emit/printer.xsh:1347 | 1 | 7 | 46,526,241 | 82.0 ms |

### Critical path (run 3, total 377.0 ms)

1. pure transpile — src/project/library.xsh:33 — 377.0 ms
2. pure parse — src/parser/parser.xsh:10345 — 255.7 ms
3. pure parse_as — src/parser/parser.xsh:10379 — 255.7 ms
4. pure function_block — src/parser/parser.xsh:6209 — 105.0 ms
5. pure function_statement — src/parser/parser.xsh:7555 — 103.5 ms
6. pure expression_statement — src/parser/parser.xsh:6165 — 43.2 ms
7. pure sequence — src/parser/parser.xsh:6156 — 43.0 ms
8. pure expression — src/parser/parser.xsh:5036 — 42.8 ms
9. pure argument_list — src/parser/parser.xsh:3854 — 36.6 ms
10. pure expression — src/parser/parser.xsh:5036 — 22.9 ms
11. pure function_value — src/parser/parser.xsh:2973 — 9.8 ms
12. pure arrow_body — src/parser/parser.xsh:2796 — 7.5 ms
13. pure function_block — src/parser/parser.xsh:6209 — 3.6 ms
14. pure function_statement — src/parser/parser.xsh:7555 — 3.3 ms
15. pure expression_statement — src/parser/parser.xsh:6165 — 2.3 ms
16. pure sequence — src/parser/parser.xsh:6156 — 2.3 ms
17. pure expression — src/parser/parser.xsh:5036 — 2.3 ms
18. pure argument_list — src/parser/parser.xsh:3854 — 1.3 ms
19. pure expression — src/parser/parser.xsh:5036 — 1.1 ms
20. pure expression — src/parser/parser.xsh:5036 — 0.3 ms
21. pure name_token — src/parser/parser.xsh:246 — 0.0 ms
22. pure scan — src/scanner/scanner.xsh:670 — 0.0 ms
23. method byte_slice — src/scanner/scanner.xsh:771 — 0.0 ms

### Self time by module (exclusive_ns, median of 3 runs)

| module | exclusive | share |
| --- | ---: | ---: |
| parser | 201.2 ms | 51.7% |
| emit | 73.8 ms | 18.9% |
| scanner | 54.0 ms | 13.9% |
| project | 33.0 ms | 8.5% |
| core | 12.0 ms | 3.1% |
| entry | 1.7 ms | 0.4% |
| total | 389.6 ms | 100.0% |

### XSH method calls (top 8 by exclusive, summed over call sites)

| method | calls | sites | exclusive | alloc_count | alloc_bytes |
| --- | ---: | ---: | ---: | ---: | ---: |
| byte_slice | 6,089 | 16 | 0.6 ms | 6,091 | 159,208 |
| is_empty | 11,966 | 139 | 0.4 ms | 0 | 0 |
| matches | 21 | 3 | 0.2 ms | 10 | 3,320 |
| len | 1,358 | 31 | 0.1 ms | 1 | 288 |
| get | 145 | 11 | 0.1 ms | 382 | 28,813 |
| split | 346 | 10 | 0.1 ms | 944 | 76,120 |
| add | 399 | 13 | 0.1 ms | 731 | 51,704 |
| join | 228 | 19 | 0.0 ms | 439 | 22,376 |

Unobserved (run 1): entry-script preparation (see xsht runtime-stats); fused par-map/reduce workers; external command internals; cross-thread frees debit the freeing thread, not the allocating site; per-worker critical path frames.

## tinyspy-bundle — tinyspy bundle library

Command: `xsht profile --quiet --json REPORT src/xts.xsh -- bundle-library tests/external/tinyspy src/index.ts .work/tmp/perf/out/tinyspy/bundle.mjs` (and the same argv under `xsht runtime-stats --json REPORT`).

Profile: xsht-profile/1; 1259 sites, 3144 edges; complete true/true/true; exit status 0/0/0; completeness run 1: dropped 0, omitted_path_calls 0, opaque_regions 0, overhead 24 ns/hook.

### Runtime stats (medians of 3 runs)

| metric | wall_time_ns | cpu_time_ns |
| --- | ---: | ---: |
| run_inclusive | 9880.6 ms | 4055.0 ms |
| preparation_inclusive | 9241.6 ms | 3753.6 ms |
| project_parse_load_exclusive | 149.3 ms | 87.2 ms |
| check_solve_fact_build_exclusive | 8327.2 ms | 3171.3 ms |
| declaration_publication_exclusive | 73.9 ms | 46.0 ms |
| lower_verify_install_exclusive | 748.3 ms | 464.5 ms |
| preparation_other_exclusive | 2.9 ms | 0.7 ms |
| execution_exclusive | 563.1 ms | 318.8 ms |
| execution_finish_exclusive | 563.2 ms | 318.8 ms |
| finish_exclusive | 0.0 ms | 0.0 ms |
| unattributed | 0.1 ms | 0.1 ms |

- Preparation share of run_inclusive (median of per-run shares): wall 94.6%, cpu 92.2%; execution_exclusive share: wall 5.4%, cpu 7.8%.
- Execution (median): alloc_count 1,492,312, alloc_bytes 185,579,167 (185.6 MB), peak_bytes 6,777,146 (6.8 MB), live_bytes 0.
- Construction (median): alloc_count 43,138,691, alloc_bytes 7,359,657,201 (7.36 GB), peak_bytes 690,969,260 (691.0 MB), live_bytes 24,806,686.
- Per-run wall: 9233 / 9881 / 11353 ms; cpu: 4003 / 4087 / 4055 ms; status: 0/0/0.

### Top 15 sites by inclusive_ns (median of 3 runs)

| kind | name | file:line | calls | inclusive | exclusive | alloc_count | alloc_bytes |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| proc | reachable | src/project/library.xsh:77 | 1 | 320.8 ms | 0.9 ms | 582,263 | 116,040,635 |
| pure | parse | src/parser/parser.xsh:10345 | 7 | 312.4 ms | 0.1 ms | 578,457 | 115,486,356 |
| pure | parse_as | src/parser/parser.xsh:10379 | 7 | 312.2 ms | 15.1 ms | 578,297 | 115,414,872 |
| pure | function_statement | src/parser/parser.xsh:7555 | 130 | 160.2 ms | 11.5 ms | 394,967 | 85,696,808 |
| pure | legacy_function | src/parser/parser.xsh:7786 | 9 | 129.9 ms | 0.4 ms | 112,774 | 22,164,476 |
| pure | bundle | src/project/library.xsh:63 | 1 | 116.5 ms | 0.4 ms | 903,423 | 69,050,894 |
| pure | link | src/project/linking.xsh:416 | 1 | 116.1 ms | 1.8 ms | 903,167 | 69,018,534 |
| pure | function_signature | src/parser/parser.xsh:1959 | 9 | 103.9 ms | 0.6 ms | 53,721 | 10,830,646 |
| pure | function_block | src/parser/parser.xsh:6209 | 9 | 89.7 ms | 1.1 ms | 218,102 | 46,430,607 |
| pure | expression | src/parser/parser.xsh:5036 | 123 | 87.7 ms | 11.3 ms | 223,612 | 48,463,016 |
| pure | emit_hoisted | src/emit/printer.xsh:1323 | 7 | 72.4 ms | 0.1 ms | 639,879 | 45,465,277 |
| pure | emit_lines | src/emit/printer.xsh:1347 | 7 | 72.2 ms | 12.1 ms | 639,567 | 45,417,717 |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 382 | 69.5 ms | 5.7 ms | 192,178 | 36,220,016 |
| pure | signature_type | src/parser/parser.xsh:1704 | 87 | 65.5 ms | 0.6 ms | 56,041 | 10,784,692 |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 426 | 64.0 ms | 5.3 ms | 170,245 | 31,323,512 |

### Top 15 sites by alloc_bytes (median of 3 runs)

| kind | name | file:line | calls | alloc_count | alloc_bytes | inclusive |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| proc | reachable | src/project/library.xsh:77 | 1 | 582,263 | 116,040,635 | 320.8 ms |
| pure | parse | src/parser/parser.xsh:10345 | 7 | 578,457 | 115,486,356 | 312.4 ms |
| pure | parse_as | src/parser/parser.xsh:10379 | 7 | 578,297 | 115,414,872 | 312.2 ms |
| pure | function_statement | src/parser/parser.xsh:7555 | 130 | 394,967 | 85,696,808 | 160.2 ms |
| pure | bundle | src/project/library.xsh:63 | 1 | 903,423 | 69,050,894 | 116.5 ms |
| pure | link | src/project/linking.xsh:416 | 1 | 903,167 | 69,018,534 | 116.1 ms |
| pure | expression | src/parser/parser.xsh:5036 | 123 | 223,612 | 48,463,016 | 87.7 ms |
| pure | function_block | src/parser/parser.xsh:6209 | 9 | 218,102 | 46,430,607 | 89.7 ms |
| pure | emit_hoisted | src/emit/printer.xsh:1323 | 7 | 639,879 | 45,465,277 | 72.4 ms |
| pure | emit_lines | src/emit/printer.xsh:1347 | 7 | 639,567 | 45,417,717 | 72.2 ms |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 382 | 192,178 | 36,220,016 | 69.5 ms |
| pure | block_names | src/emit/names.xsh:182 | 36 | 479,441 | 34,020,248 | 37.3 ms |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 426 | 170,245 | 31,323,512 | 64.0 ms |
| pure | argument_list | src/parser/parser.xsh:3854 | 79 | 124,392 | 30,295,439 | 57.2 ms |
| pure | expression_statement | src/parser/parser.xsh:6165 | 47 | 118,604 | 27,472,992 | 52.5 ms |

### Top 12 definitions by inclusive alloc_bytes (summed over call sites)

Sums over all call sites of a definition; a recursive definition or one with many call sites over-counts its subtree, so read this as "which definitions see the most allocation traffic", not as a partition.

| kind | name | file:line | call sites | calls | inclusive alloc_bytes | inclusive |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| pure | expression | src/parser/parser.xsh:5036 | 18 | 445 | 131,317,421 | 249.8 ms |
| proc | reachable | src/project/library.xsh:77 | 1 | 1 | 116,040,635 | 320.8 ms |
| pure | parse | src/parser/parser.xsh:10345 | 1 | 7 | 115,486,356 | 312.4 ms |
| pure | parse_as | src/parser/parser.xsh:10379 | 1 | 7 | 115,414,872 | 312.2 ms |
| pure | function_block | src/parser/parser.xsh:6209 | 7 | 48 | 88,427,836 | 166.0 ms |
| pure | function_statement | src/parser/parser.xsh:7555 | 2 | 132 | 87,443,796 | 163.6 ms |
| pure | expression_names | src/emit/names.xsh:47 | 34 | 2,288 | 84,329,696 | 90.7 ms |
| pure | bundle | src/project/library.xsh:63 | 1 | 1 | 69,050,894 | 116.5 ms |
| pure | link | src/project/linking.xsh:416 | 1 | 1 | 69,018,534 | 116.1 ms |
| pure | union_or_intersection | src/parser/parser.xsh:1613 | 3 | 817 | 67,909,064 | 134.1 ms |
| pure | block_names | src/emit/names.xsh:182 | 8 | 176 | 60,186,920 | 64.1 ms |
| pure | sequence | src/parser/parser.xsh:6156 | 5 | 123 | 50,504,960 | 91.6 ms |

### Critical path (run 2, total 320.8 ms)

1. proc reachable — src/project/library.xsh:77 — 320.8 ms
2. pure parse — src/parser/parser.xsh:10345 — 312.4 ms
3. pure parse_as — src/parser/parser.xsh:10379 — 312.2 ms
4. pure legacy_function — src/parser/parser.xsh:7786 — 129.9 ms
5. pure function_signature — src/parser/parser.xsh:1959 — 103.9 ms
6. pure parameter_list — src/parser/parser.xsh:1860 — 93.2 ms
7. pure signature_type — src/parser/parser.xsh:1704 — 91.0 ms
8. pure function_or_constructor_type — src/parser/parser.xsh:1682 — 83.5 ms
9. pure return_type — src/parser/parser.xsh:2281 — 82.9 ms
10. pure signature_type — src/parser/parser.xsh:1704 — 82.9 ms
11. pure union_or_intersection — src/parser/parser.xsh:1613 — 0.4 ms
12. pure union_or_intersection — src/parser/parser.xsh:1613 — 0.4 ms
13. pure operator_type — src/parser/parser.xsh:1577 — 0.4 ms
14. pure primary_type — src/parser/parser.xsh:1455 — 0.1 ms
15. pure name_token — src/parser/parser.xsh:246 — 0.1 ms
16. pure scan — src/scanner/scanner.xsh:670 — 0.0 ms
17. method byte_slice — src/scanner/scanner.xsh:771 — 0.0 ms

### Self time by module (exclusive_ns, median of 3 runs)

| module | exclusive | share |
| --- | ---: | ---: |
| parser | 265.5 ms | 44.4% |
| emit | 76.1 ms | 12.7% |
| scanner | 46.8 ms | 7.8% |
| project | 44.4 ms | 7.4% |
| core | 14.9 ms | 2.5% |
| entry | 1.2 ms | 0.2% |
| total | 597.6 ms | 100.0% |

### XSH method calls (top 8 by exclusive, summed over call sites)

| method | calls | sites | exclusive | alloc_count | alloc_bytes |
| --- | ---: | ---: | ---: | ---: | ---: |
| byte_slice | 6,126 | 17 | 0.6 ms | 6,127 | 168,336 |
| is_empty | 11,968 | 140 | 0.3 ms | 1 | 576 |
| split | 813 | 10 | 0.2 ms | 2,371 | 157,728 |
| get | 206 | 17 | 0.2 ms | 523 | 39,158 |
| add | 639 | 18 | 0.2 ms | 1,037 | 73,712 |
| len | 1,576 | 32 | 0.1 ms | 1 | 288 |
| matches | 21 | 3 | 0.1 ms | 10 | 3,320 |
| join | 413 | 17 | 0.1 ms | 810 | 33,432 |

Unobserved (run 1): entry-script preparation (see xsht runtime-stats); fused par-map/reduce workers; external command internals; cross-thread frees debit the freeing thread, not the allocating site; per-worker critical path frames.

## stuff-worker-transpile — stuff-worker transpile (rewriteRelativeImportExtensions)

Command: `xsht profile --quiet --json REPORT src/xts.xsh -- transpile --rewriteRelativeImportExtensions ../../../../stuff/crates/stuff-worker .work/tmp/perf/out/stuff-worker entry.ts src/coordinator.ts src/gateway.ts src/runtime-types.ts src/s3.ts src/sigv4.ts src/telemetry.ts` (and the same argv under `xsht runtime-stats --json REPORT`).

Profile: xsht-profile/1; 1801 sites, 2523 edges; complete false/false/false; exit status 0/0/0; completeness run 1: dropped 224,596, omitted_path_calls 224,596, opaque_regions 0, overhead 22 ns/hook.

This workload exceeded the profiler's attribution capacity: 224,596 hook records were dropped in every run, so site totals are a lower bound and the critical path is partial. Absolute phase totals below come from `runtime-stats`, which is not sampled.

### Runtime stats (medians of 3 runs)

| metric | wall_time_ns | cpu_time_ns |
| --- | ---: | ---: |
| run_inclusive | 24232.4 ms | 7301.7 ms |
| preparation_inclusive | 18902.7 ms | 4265.8 ms |
| project_parse_load_exclusive | 239.6 ms | 113.5 ms |
| check_solve_fact_build_exclusive | 17041.3 ms | 3666.3 ms |
| declaration_publication_exclusive | 106.2 ms | 61.0 ms |
| lower_verify_install_exclusive | 1768.9 ms | 576.2 ms |
| preparation_other_exclusive | 4.3 ms | 1.0 ms |
| execution_exclusive | 7832.6 ms | 2838.1 ms |
| execution_finish_exclusive | 7832.7 ms | 2838.3 ms |
| finish_exclusive | 0.1 ms | 0.1 ms |
| unattributed | 0.7 ms | 0.2 ms |

- Preparation share of run_inclusive (median of per-run shares): wall 70.3%, cpu 63.6%; execution_exclusive share: wall 29.7%, cpu 36.4%.
- Execution (median): alloc_count 12,209,613, alloc_bytes 1,348,178,140 (1348.2 MB), peak_bytes 11,624,588 (11.6 MB), live_bytes 0.
- Construction (median): alloc_count 43,138,715, alloc_bytes 7,359,658,893 (7.36 GB), peak_bytes 690,969,260 (691.0 MB), live_bytes 24,807,278.
- Per-run wall: 24232 / 20591 / 30092 ms; cpu: 6294 / 7302 / 7796 ms; status: 0/0/0.

### Top 15 sites by inclusive_ns (median of 3 runs)

| kind | name | file:line | calls | inclusive | exclusive | alloc_count | alloc_bytes |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| pure | function_statement | src/parser/parser.xsh:7555 | 991 | 5323.2 ms | 113.8 ms | 5,316,636 | 1,075,866,930 |
| pure | transpile | src/project/library.xsh:33 | 1 | 5238.0 ms | 1.7 ms | 12,201,572 | 1,349,213,001 |
| pure | parse | src/parser/parser.xsh:10345 | 7 | 3458.4 ms | 0.2 ms | 3,659,363 | 720,702,413 |
| pure | parse_as | src/parser/parser.xsh:10379 | 7 | 3458.2 ms | 51.9 ms | 3,659,204 | 720,639,409 |
| pure | function_block | src/parser/parser.xsh:6209 | 59 | 2837.0 ms | 13.0 ms | 2,876,913 | 571,501,684 |
| pure | module_statement | src/parser/parser.xsh:9550 | 75 | 2340.6 ms | 1.2 ms | 2,445,768 | 489,133,805 |
| pure | module_body | src/parser/parser.xsh:9564 | 75 | 2339.4 ms | 49.2 ms | 2,444,360 | 488,760,569 |
| pure | function_statement | src/parser/parser.xsh:7555 | 73 | 2221.4 ms | 8.6 ms | 2,385,434 | 478,323,615 |
| pure | if_statement | src/parser/parser.xsh:6463 | 277 | 2164.0 ms | 15.0 ms | 2,318,539 | 447,817,139 |
| pure | function_value | src/parser/parser.xsh:2973 | 43 | 2086.0 ms | 6.5 ms | 2,228,863 | 447,024,826 |
| pure | expression | src/parser/parser.xsh:5036 | 816 | 1872.8 ms | 271.7 ms | 1,662,801 | 338,504,703 |
| pure | function_block | src/parser/parser.xsh:6209 | 159 | 1785.2 ms | 14.2 ms | 1,815,404 | 367,090,962 |
| pure | emitted | src/project/library.xsh:49 | 1 | 1777.2 ms | 1.9 ms | 8,541,254 | 628,347,764 |
| pure | emit | src/emit/printer.xsh:1308 | 7 | 1668.8 ms | 0.2 ms | 8,442,673 | 616,891,063 |
| pure | emit_lines | src/emit/printer.xsh:1347 | 7 | 1668.5 ms | 60.7 ms | 8,442,116 | 616,763,623 |

### Top 15 sites by alloc_bytes (median of 3 runs)

| kind | name | file:line | calls | alloc_count | alloc_bytes | inclusive |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| pure | transpile | src/project/library.xsh:33 | 1 | 12,201,572 | 1,349,213,001 | 5238.0 ms |
| pure | function_statement | src/parser/parser.xsh:7555 | 991 | 5,316,636 | 1,075,866,930 | 5323.2 ms |
| pure | parse | src/parser/parser.xsh:10345 | 7 | 3,659,363 | 720,702,413 | 3458.4 ms |
| pure | parse_as | src/parser/parser.xsh:10379 | 7 | 3,659,204 | 720,639,409 | 3458.2 ms |
| pure | emitted | src/project/library.xsh:49 | 1 | 8,541,254 | 628,347,764 | 1777.2 ms |
| pure | emit | src/emit/printer.xsh:1308 | 7 | 8,442,673 | 616,891,063 | 1668.8 ms |
| pure | emit_lines | src/emit/printer.xsh:1347 | 7 | 8,442,116 | 616,763,623 | 1668.5 ms |
| pure | function_block | src/parser/parser.xsh:6209 | 59 | 2,876,913 | 571,501,684 | 2837.0 ms |
| pure | module_statement | src/parser/parser.xsh:9550 | 75 | 2,445,768 | 489,133,805 | 2340.6 ms |
| pure | module_body | src/parser/parser.xsh:9564 | 75 | 2,444,360 | 488,760,569 | 2339.4 ms |
| pure | function_statement | src/parser/parser.xsh:7555 | 73 | 2,385,434 | 478,323,615 | 2221.4 ms |
| pure | if_statement | src/parser/parser.xsh:6463 | 277 | 2,318,539 | 447,817,139 | 2164.0 ms |
| pure | function_value | src/parser/parser.xsh:2973 | 43 | 2,228,863 | 447,024,826 | 2086.0 ms |
| pure | function_block | src/parser/parser.xsh:6209 | 159 | 1,815,404 | 367,090,962 | 1785.2 ms |
| pure | block_names | src/emit/names.xsh:182 | 228 | 5,078,974 | 355,874,824 | 838.0 ms |

### Top 12 definitions by inclusive alloc_bytes (summed over call sites)

Sums over all call sites of a definition; a recursive definition or one with many call sites over-counts its subtree, so read this as "which definitions see the most allocation traffic", not as a partition.

| kind | name | file:line | call sites | calls | inclusive alloc_bytes | inclusive |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| pure | function_statement | src/parser/parser.xsh:7555 | 4 | 1,224 | 1,607,581,967 | 7723.7 ms |
| pure | transpile | src/project/library.xsh:33 | 1 | 1 | 1,349,213,001 | 5238.0 ms |
| pure | expression | src/parser/parser.xsh:5036 | 22 | 4,446 | 1,114,175,320 | 5620.7 ms |
| pure | function_block | src/parser/parser.xsh:6209 | 7 | 280 | 1,091,850,745 | 5390.4 ms |
| pure | expression_names | src/emit/names.xsh:47 | 46 | 22,746 | 851,033,008 | 1858.5 ms |
| pure | parse | src/parser/parser.xsh:10345 | 1 | 7 | 720,702,413 | 3458.4 ms |
| pure | parse_as | src/parser/parser.xsh:10379 | 1 | 7 | 720,639,409 | 3458.2 ms |
| pure | block_names | src/emit/names.xsh:182 | 13 | 1,407 | 682,129,772 | 1805.1 ms |
| pure | function_value | src/parser/parser.xsh:2973 | 5 | 123 | 671,846,601 | 3305.4 ms |
| pure | emitted | src/project/library.xsh:49 | 1 | 1 | 628,347,764 | 1777.2 ms |
| pure | emit | src/emit/printer.xsh:1308 | 1 | 7 | 616,891,063 | 1668.8 ms |
| pure | emit_lines | src/emit/printer.xsh:1347 | 1 | 7 | 616,763,623 | 1668.5 ms |

### Critical path (run 2, total 5238.0 ms)

1. pure transpile — src/project/library.xsh:33 — 5238.0 ms
2. pure parse — src/parser/parser.xsh:10345 — 3458.4 ms
3. pure parse_as — src/parser/parser.xsh:10379 — 3458.2 ms
4. pure module_statement — src/parser/parser.xsh:9550 — 2340.6 ms
5. pure module_body — src/parser/parser.xsh:9564 — 2339.4 ms
6. pure function_statement — src/parser/parser.xsh:7555 — 2221.4 ms
7. pure function_value — src/parser/parser.xsh:2973 — 2086.0 ms
8. pure function_block — src/parser/parser.xsh:6209 — 2021.2 ms
9. pure function_statement — src/parser/parser.xsh:7555 — 2011.6 ms
10. pure if_statement — src/parser/parser.xsh:6463 — 624.7 ms
11. pure branch — src/parser/parser.xsh:6287 — 394.1 ms
12. pure function_block — src/parser/parser.xsh:6209 — 320.5 ms
13. pure function_statement — src/parser/parser.xsh:7555 — 314.7 ms
14. pure variable_statement — src/parser/parser.xsh:6531 — 100.5 ms
15. pure expression — src/parser/parser.xsh:5036 — 84.0 ms
16. pure signature_type — src/parser/parser.xsh:1704 — 19.8 ms
17. pure union_or_intersection — src/parser/parser.xsh:1613 — 19.7 ms
18. pure union_or_intersection — src/parser/parser.xsh:1613 — 19.6 ms
19. pure operator_type — src/parser/parser.xsh:1577 — 19.4 ms
20. pure primary_type — src/parser/parser.xsh:1455 — 19.4 ms
21. pure name_token — src/parser/parser.xsh:246 — 18.3 ms
22. pure reserved_use — src/parser/parser.xsh:233 — 1.0 ms

### Self time by module (exclusive_ns, median of 3 runs)

| module | exclusive | share |
| --- | ---: | ---: |
| parser | 2693.4 ms | 51.1% |
| emit | 1494.1 ms | 28.3% |
| scanner | 718.3 ms | 13.6% |
| core | 228.0 ms | 4.3% |
| project | 134.5 ms | 2.6% |
| entry | 4.0 ms | 0.1% |
| total | 5272.4 ms | 100.0% |

### XSH method calls (top 8 by exclusive, summed over call sites)

| method | calls | sites | exclusive | alloc_count | alloc_bytes |
| --- | ---: | ---: | ---: | ---: | ---: |
| byte_slice | 40,647 | 25 | 5.8 ms | 40,649 | 1,081,160 |
| is_empty | 80,853 | 184 | 4.5 ms | 0 | 0 |
| split | 4,782 | 15 | 1.5 ms | 10,176 | 999,536 |
| get | 447 | 13 | 0.8 ms | 2,637 | 237,393 |
| add | 3,109 | 14 | 0.7 ms | 3,844 | 272,792 |
| join | 2,003 | 16 | 0.6 ms | 3,830 | 232,936 |
| len | 5,057 | 53 | 0.5 ms | 1 | 288 |
| matches | 562 | 8 | 0.2 ms | 30 | 7,624 |

Unobserved (run 1): entry-script preparation (see xsht runtime-stats); fused par-map/reduce workers; external command internals; cross-thread frees debit the freeing thread, not the allocating site; per-worker critical path frames.

## voxl-bundles — voxl IIFE bundle (client/main.ts)

Command: `xsht profile --quiet --json REPORT src/xts.xsh -- bundle-library --iife ../../../../voxl/web/src client/main.ts .work/tmp/perf/out/voxl/client.js` (and the same argv under `xsht runtime-stats --json REPORT`).

Profile: xsht-profile/1; 1503 sites, 2750 edges; complete false/false/false; exit status 0/0/0; completeness run 1: dropped 125,995, omitted_path_calls 125,995, opaque_regions 0, overhead 33 ns/hook.

This workload exceeded the profiler's attribution capacity: 125,995 hook records were dropped in every run, so site totals are a lower bound and the critical path is partial. Absolute phase totals below come from `runtime-stats`, which is not sampled.

### Runtime stats (medians of 3 runs)

| metric | wall_time_ns | cpu_time_ns |
| --- | ---: | ---: |
| run_inclusive | 17042.6 ms | 5810.0 ms |
| preparation_inclusive | 12221.2 ms | 3938.3 ms |
| project_parse_load_exclusive | 355.2 ms | 88.9 ms |
| check_solve_fact_build_exclusive | 7278.7 ms | 3348.2 ms |
| declaration_publication_exclusive | 87.1 ms | 48.7 ms |
| lower_verify_install_exclusive | 1027.1 ms | 452.2 ms |
| preparation_other_exclusive | 2.5 ms | 0.7 ms |
| execution_exclusive | 4616.5 ms | 1842.9 ms |
| execution_finish_exclusive | 4616.5 ms | 1843.0 ms |
| finish_exclusive | 0.0 ms | 0.0 ms |
| unattributed | 0.3 ms | 0.2 ms |

- Preparation share of run_inclusive (median of per-run shares): wall 72.9%, cpu 67.8%; execution_exclusive share: wall 27.1%, cpu 32.2%.
- Execution (median): alloc_count 10,483,614, alloc_bytes 1,107,718,044 (1107.7 MB), peak_bytes 9,524,868 (9.5 MB), live_bytes 0.
- Construction (median): alloc_count 43,138,695, alloc_bytes 7,359,657,443 (7.36 GB), peak_bytes 690,969,260 (691.0 MB), live_bytes 24,806,742.
- Per-run wall: 17043 / 17328 / 11517 ms; cpu: 5810 / 6189 / 5163 ms; status: 0/0/0.

### Top 15 sites by inclusive_ns (median of 3 runs)

| kind | name | file:line | calls | inclusive | exclusive | alloc_count | alloc_bytes |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| pure | function_statement | src/parser/parser.xsh:7555 | 1,016 | 8821.8 ms | 169.1 ms | 4,373,846 | 915,189,817 |
| proc | reachable | src/project/library.xsh:77 | 1 | 4855.7 ms | 7.8 ms | 2,737,247 | 549,254,446 |
| pure | parse | src/parser/parser.xsh:10345 | 15 | 4782.2 ms | 0.3 ms | 2,730,687 | 548,181,123 |
| pure | parse_as | src/parser/parser.xsh:10379 | 15 | 4781.8 ms | 155.2 ms | 2,730,488 | 548,092,871 |
| pure | function_block | src/parser/parser.xsh:6209 | 14 | 3437.8 ms | 13.1 ms | 1,879,199 | 385,516,693 |
| pure | expression | src/parser/parser.xsh:5036 | 811 | 3014.1 ms | 304.0 ms | 1,627,372 | 342,756,408 |
| pure | function_value | src/parser/parser.xsh:2973 | 64 | 2309.8 ms | 12.9 ms | 1,491,368 | 306,187,696 |
| pure | function_block | src/parser/parser.xsh:6209 | 73 | 2232.7 ms | 26.0 ms | 1,444,832 | 299,335,648 |
| pure | expression_statement | src/parser/parser.xsh:6165 | 476 | 2083.3 ms | 6.1 ms | 1,149,681 | 253,360,182 |
| pure | sequence | src/parser/parser.xsh:6156 | 476 | 2076.8 ms | 18.6 ms | 1,145,589 | 253,086,806 |
| pure | argument_list | src/parser/parser.xsh:3854 | 719 | 2045.5 ms | 52.6 ms | 1,093,275 | 248,543,713 |
| pure | expression | src/parser/parser.xsh:5036 | 889 | 1992.0 ms | 282.4 ms | 996,264 | 212,450,300 |
| pure | function_value | src/parser/parser.xsh:2973 | 125 | 1693.0 ms | 167.8 ms | 760,203 | 164,209,819 |
| pure | if_statement | src/parser/parser.xsh:6463 | 170 | 1612.9 ms | 67.6 ms | 915,693 | 186,632,218 |
| pure | bundle | src/project/library.xsh:63 | 1 | 1475.3 ms | 3.4 ms | 7,735,148 | 559,190,471 |

### Top 15 sites by alloc_bytes (median of 3 runs)

| kind | name | file:line | calls | alloc_count | alloc_bytes | inclusive |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| pure | function_statement | src/parser/parser.xsh:7555 | 1,016 | 4,373,846 | 915,189,817 | 8821.8 ms |
| pure | bundle | src/project/library.xsh:63 | 1 | 7,735,148 | 559,190,471 | 1475.3 ms |
| pure | link | src/project/linking.xsh:416 | 1 | 7,734,925 | 559,161,679 | 1471.8 ms |
| proc | reachable | src/project/library.xsh:77 | 1 | 2,737,247 | 549,254,446 | 4855.7 ms |
| pure | parse | src/parser/parser.xsh:10345 | 15 | 2,730,687 | 548,181,123 | 4782.2 ms |
| pure | parse_as | src/parser/parser.xsh:10379 | 15 | 2,730,488 | 548,092,871 | 4781.8 ms |
| pure | emit_hoisted | src/emit/printer.xsh:1323 | 15 | 6,024,370 | 430,656,741 | 1055.2 ms |
| pure | emit_lines | src/emit/printer.xsh:1347 | 15 | 6,023,930 | 430,584,253 | 1054.9 ms |
| pure | function_block | src/parser/parser.xsh:6209 | 14 | 1,879,199 | 385,516,693 | 3437.8 ms |
| pure | block_names | src/emit/names.xsh:182 | 540 | 4,938,535 | 345,639,624 | 985.5 ms |
| pure | expression | src/parser/parser.xsh:5036 | 811 | 1,627,372 | 342,756,408 | 3014.1 ms |
| pure | block_names | src/emit/names.xsh:182 | 56 | 4,731,520 | 327,233,040 | 817.0 ms |
| pure | function_value | src/parser/parser.xsh:2973 | 64 | 1,491,368 | 306,187,696 | 2309.8 ms |
| pure | function_block | src/parser/parser.xsh:6209 | 73 | 1,444,832 | 299,335,648 | 2232.7 ms |
| pure | expression_statement | src/parser/parser.xsh:6165 | 476 | 1,149,681 | 253,360,182 | 2083.3 ms |

### Top 12 definitions by inclusive alloc_bytes (summed over call sites)

Sums over all call sites of a definition; a recursive definition or one with many call sites over-counts its subtree, so read this as "which definitions see the most allocation traffic", not as a partition.

| kind | name | file:line | call sites | calls | inclusive alloc_bytes | inclusive |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| pure | function_statement | src/parser/parser.xsh:7555 | 3 | 1,207 | 1,088,441,928 | 10125.4 ms |
| pure | function_block | src/parser/parser.xsh:6209 | 7 | 238 | 931,583,925 | 8208.6 ms |
| pure | expression | src/parser/parser.xsh:5036 | 22 | 3,286 | 886,385,223 | 7446.9 ms |
| pure | block_names | src/emit/names.xsh:182 | 11 | 1,668 | 865,145,044 | 2230.3 ms |
| pure | expression_names | src/emit/names.xsh:47 | 46 | 23,288 | 849,495,072 | 2013.5 ms |
| pure | bundle | src/project/library.xsh:63 | 1 | 1 | 559,190,471 | 1475.3 ms |
| pure | link | src/project/linking.xsh:416 | 1 | 1 | 559,161,679 | 1471.8 ms |
| proc | reachable | src/project/library.xsh:77 | 1 | 1 | 549,254,446 | 4855.7 ms |
| pure | parse | src/parser/parser.xsh:10345 | 1 | 15 | 548,181,123 | 4782.2 ms |
| pure | parse_as | src/parser/parser.xsh:10379 | 1 | 15 | 548,092,871 | 4781.8 ms |
| pure | function_value | src/parser/parser.xsh:2973 | 3 | 198 | 482,997,107 | 4076.3 ms |
| pure | emit_hoisted | src/emit/printer.xsh:1323 | 1 | 15 | 430,656,741 | 1055.2 ms |

### Critical path (run 2, total 4855.7 ms)

1. proc reachable — src/project/library.xsh:77 — 4855.7 ms
2. pure parse — src/parser/parser.xsh:10345 — 4782.2 ms
3. pure parse_as — src/parser/parser.xsh:10379 — 4781.8 ms
4. pure function_block — src/parser/parser.xsh:6209 — 3941.5 ms
5. pure function_statement — src/parser/parser.xsh:7555 — 3927.1 ms
6. pure function_value — src/parser/parser.xsh:2973 — 1970.7 ms
7. pure function_block — src/parser/parser.xsh:6209 — 1834.1 ms
8. pure function_statement — src/parser/parser.xsh:7555 — 1807.6 ms
9. pure for_statement — src/parser/parser.xsh:6820 — 483.4 ms
10. pure loop_body — src/parser/parser.xsh:6632 — 471.1 ms
11. pure branch — src/parser/parser.xsh:6287 — 470.9 ms
12. pure function_block — src/parser/parser.xsh:6209 — 458.3 ms
13. pure function_statement — src/parser/parser.xsh:7555 — 454.6 ms
14. pure next_byte — src/scanner/scanner.xsh:794 — 205.4 ms
15. pure next_offset — src/scanner/scanner.xsh:777 — 201.0 ms

### Self time by module (exclusive_ns, median of 3 runs)

| module | exclusive | share |
| --- | ---: | ---: |
| parser | 3847.4 ms | 61.0% |
| emit | 1225.8 ms | 19.4% |
| scanner | 928.0 ms | 14.7% |
| core | 188.0 ms | 3.0% |
| project | 177.0 ms | 2.8% |
| entry | 2.8 ms | 0.0% |
| total | 6307.1 ms | 100.0% |

### XSH method calls (top 8 by exclusive, summed over call sites)

| method | calls | sites | exclusive | alloc_count | alloc_bytes |
| --- | ---: | ---: | ---: | ---: | ---: |
| byte_slice | 40,788 | 27 | 10.5 ms | 40,788 | 1,079,720 |
| is_empty | 59,047 | 162 | 4.9 ms | 0 | 0 |
| matches | 812 | 9 | 1.5 ms | 30 | 7,624 |
| add | 3,116 | 18 | 0.8 ms | 4,641 | 321,712 |
| split | 1,536 | 13 | 0.6 ms | 4,294 | 395,760 |
| join | 1,850 | 14 | 0.5 ms | 3,476 | 164,184 |
| get | 434 | 12 | 0.4 ms | 1,856 | 160,279 |
| len | 2,817 | 42 | 0.3 ms | 1 | 288 |

Unobserved (run 1): entry-script preparation (see xsht runtime-stats); fused par-map/reduce workers; external command internals; cross-thread frees debit the freeing thread, not the allocating site; per-worker critical path frames.

## xsh-frontend — `xsht check --summary --format json src/xts.xsh`

`xsht check` reports `no diagnostics` on stderr and nothing on stdout. `xsht profile` only wraps script runs, so this workload is measured with `/usr/bin/time -l` and the CLI's own stage line (thread time, printed on stderr). One warmup and 3 measured runs:

| run | real | user | sys | max RSS | xsht stage line |
| --- | ---: | ---: | ---: | ---: | --- |
| warm | 17.60 s | 4.29 s | 1.01 s | 622 MB | `xsht check: 1 file in 17.50s (thread time by stage: discover 0.00s, load 0.30s, check 13.17s, lower 3.93s)` |
| check-1 | 14.98 s | 3.40 s | 0.67 s | 805 MB | `xsht check: 1 file in 14.92s (thread time by stage: discover 0.00s, load 0.94s, check 11.00s, lower 2.85s)` |
| check-2 | 13.45 s | 3.38 s | 0.60 s | 795 MB | `xsht check: 1 file in 13.34s (thread time by stage: discover 0.00s, load 0.26s, check 11.93s, lower 1.01s)` |
| check-3 | 12.34 s | 3.36 s | 0.61 s | 796 MB | `xsht check: 1 file in 12.26s (thread time by stage: discover 0.00s, load 0.53s, check 10.32s, lower 1.33s)` |

Stage line from the measured runs: load 0.26–0.94 s, check 10.32–11.93 s, lower 1.01–2.85 s of thread time; the real time is dominated by the check stage of the XTS program itself.

## Bench workloads

### `xsh bench/external.xsh -- tests/external/tinyspy/src/constants.ts … utils.ts`

Each run prints a JSON array of per-file phase timings (`scan_ns`, `parse_ns`, `emit_ns`). Medians of 3 runs:

| file | bytes | tokens | statements | scan | parse_including_scan | emit |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| constants.ts | 43 | 10 | 1 | 1.3 ms | 4.0 ms | 1.3 ms |
| index.ts | 224 | 35 | 10 | 1.0 ms | 2.1 ms | 1.3 ms |
| internal.ts | 4,369 | 1,190 | 22 | 15.3 ms | 84.2 ms | 22.5 ms |
| restoreAll.ts | 132 | 32 | 2 | 0.4 ms | 1.6 ms | 0.6 ms |
| spy.ts | 397 | 132 | 5 | 1.7 ms | 6.4 ms | 0.9 ms |
| spyOn.ts | 4,889 | 1,120 | 23 | 15.4 ms | 80.5 ms | 19.5 ms |
| utils.ts | 876 | 199 | 9 | 2.5 ms | 8.7 ms | 2.7 ms |
| total | 10,930 | 2,718 | | 36.7 ms | 228.8 ms | 50.3 ms |

Run-to-run totals varied widely under host load (`scan` 35.5 / 36.7 / 78.5 ms; `parse` 228.8 / 192.5 / 397.6 ms; `emit` 86.1 / 49.1 / 50.3 ms), so only the shape (parse dominates, emit next) is meaningful.

### `xsh bench/tinyspy.xsh`

All 3 runs exit 1 with `tests/external/tinyspy/src/internal.ts emitted code or source map changed`. The script's expected `internal.ts` output differs from the current emitter in spacing only (`function(...args)` vs `function (...args)` and `['called', …` vs `[ 'called', …`); the bench appears stale relative to the emitter. Recorded as-is; not changed here.

## Synthesis: where XTS time and allocations go

### XSH preparation vs XTS execution

For every workload the largest part of wall time is XSH preparing the XTS program, not XTS running it:

| workload | check/solve/fact-build | lower/verify/install | project parse/load | execution | preparation share of wall |
| --- | ---: | ---: | ---: | ---: | ---: |
| tinyspy-emit | 8958.7 ms | 877.5 ms | 176.4 ms | 768.1 ms | 93.2% |
| mitt-emit | 12143.6 ms | 1757.8 ms | 367.0 ms | 83.8 ms | 99.4% |
| tinyspy-transpile | 6737.3 ms | 1090.2 ms | 178.4 ms | 832.3 ms | 90.1% |
| tinyspy-bundle | 8327.2 ms | 748.3 ms | 149.3 ms | 563.1 ms | 94.6% |
| stuff-worker-transpile | 17041.3 ms | 1768.9 ms | 239.6 ms | 7832.6 ms | 70.3% |
| voxl-bundles | 7278.7 ms | 1027.1 ms | 355.2 ms | 4616.5 ms | 72.9% |

- Preparation (check/solve/fact-build) is 6.7–17.0 s wall per run; lower/verify/install is 0.7–1.8 s; the XTS execution itself is 0.1–7.8 s.
- Construction allocation is identical in every run: ≈ 43.1 M allocations, ≈ 7.36 GB, peak ≈ 691 MB (the counter) — that is XSH preparing `src/*.xsh` and the stdlib, and it dwarfs the execution allocation traffic below.
- Execution allocation traffic: 40.8 MB (mitt emit) to 1.35 GB (stuff-worker transpile).

### Inside XTS execution: self time by module

| workload | parser | scanner | emit | project | core | total self |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| tinyspy-emit | 55.0% | 10.3% | 16.2% | 4.8% | 13.5% | 656.2 ms |
| mitt-emit | 51.4% | 33.5% | 4.1% | 1.2% | 0.7% | 222.9 ms |
| tinyspy-transpile | 51.7% | 13.9% | 18.9% | 8.5% | 3.1% | 389.6 ms |
| tinyspy-bundle | 44.4% | 7.8% | 12.7% | 7.4% | 2.5% | 597.6 ms |
| stuff-worker-transpile | 51.1% | 13.6% | 28.3% | 2.6% | 4.3% | 5272.4 ms |
| voxl-bundles | 61.0% | 14.7% | 19.4% | 2.8% | 3.0% | 6307.1 ms |

- Parsing owns the majority of self time on every workload (44.4%–61.0%): the critical path of the emit and transpile workloads is `parse → parse_as → function_block → function_statement → variable_statement → expression → argument_list` with `union_or_intersection`, `signature_type`, `operator_type` and `primary_type` under type-heavy inputs.
- Scanning is 7.8%–33.5% of self time across the workloads; the high end is the single-file mitt emit, where scanner self time is about a third of the run.
- Emit is 4.1%–28.3% of self time, highest on the bundle and transpile workloads where the name-analysis passes (`block_names`, `expression_names`, `function_names`, `function_references`) run.
- `core` is 0.7%–13.5% of self time; most of it is `locations.locate` and position bookkeeping (`locate` 7.4 ms on tinyspy emit). `project` is 1.2%–8.5% (`statement_meaning`, `proven_bindings`, `module_scope`; on the bundle workloads the second root is library linking, `link` 1.47 s inclusive on voxl, beside the parse root on the critical path).
- The non-script `xsht check src/xts.xsh` run shows the same split from the check side: check 10–12 s, lower 1–2.9 s of thread time per 12–15 s real.

### Allocation traffic inside XTS execution

- Root attribution from the profiles (the root site's inclusive `alloc_bytes` matches `runtime-stats` execution `alloc_bytes` to within ~0.1%): emit/transpile run under `directory` (169.4 MB on tinyspy emit); bundle runs under `bundle` + `reachable` (559.2 MB + 549.3 MB ≈ 1.108 GB on voxl, matching the 1.108 GB measured); stuff-worker runs under `transpile` (1.349 GB).
- The parser subtree is the largest allocation consumer on the small inputs: `parse_as` 115.5 MB inclusive (tinyspy emit), of which `function_block` 87.8 MB, `function_statement` 86.9 MB, `union_or_intersection` 71.7 MB, `signature_type` 47.3 MB; `expression` sees 126.2 MB summed over its 18 call sites, `argument_list` 30.2 MB, `sequence` 51.1 MB. Those are AST/statement/type construction costs (records and lists built per node), not token text.
- On the big inputs the emit-side name analysis is the largest subtree: voxl `emit_lines` 430.6 MB inclusive (6.02 M allocations) with `block_names` 345.6 MB + 327.2 MB at its two hot call sites and `expression_names` 212.5 MB at its largest call site; stuff-worker `emit_lines` 616.8 MB (8.44 M allocations) with `block_names` 355.9 MB, `statements_code` 278.8 MB, `collision_references` 273.9 MB, `function_names` 263.3 MB. `link` accounts for another 559.2 MB on voxl.
- The scanner subtree: `scan` (`src/scanner/scanner.xsh:670`) totals 44.9 MB inclusive and 143,485 allocations over 3,932 calls across 58 call sites on the 7 tinyspy files (2,718 tokens) — about 26% of the execution allocation bytes on that input, or ~11.4 KB and ~36 allocations per `scan` call including its callees. Its largest child rows are `scan_string` 6.46 MB, `byte_slice` 5.44 MB, `trivia` 3.09 MB, `scan_number` 0.35 MB.
- `byte_slice` as an XSH method is cheap in isolation: 6,082 calls, 0.7 ms exclusive, 160 KB on tinyspy emit (40,788 calls, 10.5 ms, 1.08 MB on voxl). `is_empty` is the most-called method (11,966 calls, 0.7 ms, 1 allocation). `split` (332 calls, 69 KB), `add` (399 calls, 52 KB), `join` (228 calls, 21 KB), `get` (145 calls, 29 KB) are all negligible next to the AST/list traffic at parser and emit sites. `type_name` is not hot: the parser `type_name` definition (parser.xsh:6178) shows 7 calls, 0.1 ms, no allocation on tinyspy emit; `exports.xsh:46` `type_name` 68 calls, 0.1 ms, ≤0.1 MB.
- Small `pure` lookahead helpers (await_follows, yield_follows, async_function_follows, async_arrow_follows, using_follows) and the small helpers `operator_text` and `meaning_rank` report about 7.7–8.7 allocations and 2.6–2.8 KB per call, with no observed callees:
  - `await_follows` 436 calls → 3,358 allocations, 1,198,256 B; `async_function_follows` 401 calls → 3,100, 1,100,960 B; `async_arrow_follows` 352 → 2,718, 966,360 B; `yield_follows` 332 + 245 → 2,577 + 1,960, 911,768 + 674,240 B; `using_follows` 130 → 1,291, 368,864 B; `operator_text` 1,897 calls over its call sites → 16,469 allocations, 4,925,144 B; `meaning_rank` 369 → 2,898, 1,015,256 B.
  - Together these helpers account for roughly 11 MB of the 169.6 MB execution allocation traffic on the 10.9 KB tinyspy input (≈ 6.5%). Each of them evaluates an enum equality in a condition (`state.kind == .Word`, `s.kind == .Punctuation`, `found == .Absent`), and the micro-probes below reproduce that cost in isolation.
- Micro-probes (`xsht profile --quiet --json … .work/tmp/perf/probe/<name>.xsh`, scratch, not committed): 10,000 calls each of small pure functions in the same build:
  - `pure ident(x: Int) -> Int { x }`: 0 allocations, 250,853 ns exclusive. `pure g4(a: Int) -> Bool { a == 1 }`: 0 allocations. `pure g1(a: Int) -> Bool { return false unless a == 1; true }`: 6 allocations total. So trivial calls, Int comparisons and guarded returns of literals allocate nothing.
  - Enum equality in a returned Bool expression — `a == .A`, `let b = a == .A; return b`, `(a == .A) and true`: 3 allocations and 136 B per call (30,017 allocations, 1.36 MB, 12.5 ms for 10,000 calls).
  - Enum equality as an `if` condition — `if a == .A { 1 } else { 2 }`, `if a == .A { return true }; return false`: 6 allocations and 2,656 B per call (60,007 allocations, 26.6 MB, 11.6–35.0 ms for 10,000 calls).
  - An enum equality in a guarded return, the `meaning_rank` shape — 5 comparisons with `return next when found == .Absent` / `return found when next == .Absent`: 7 allocations and 2,712 B per call (70,026 allocations, 27.1 MB, 9.5 ms for 10,000 calls).
  - String membership: `s in ["+", "-", "*"]` (inline list literal) 1 allocation and 24 B per call, 60.5 ms for 10,000 calls; `s in leads` with a `const` list 1 allocation in 10,000 calls, 4.0 ms.
  - Conclusion from the probes: the ~2.6–2.8 KB per call of those helpers is the cost of evaluating an enum equality inside a condition or guard in this XSH build (6–7 allocations and ~2,650–2,750 B per evaluation), not call-frame overhead; a returned Bool comparison costs 136 B and an Int comparison nothing.

### To the XSH captain

The top candidate producer-level optimizations this evidence points at, in order of payload:

1. **Preparation dominates end-to-end time** (check/solve/fact-build 6.7–17.0 s and lower/verify/install 0.75–1.77 s per run, versus XTS execution 0.08–7.8 s; construction allocation ≈ 43.1 M / 7.36 GB / 691 MB peak every run, 70–99% of wall). Any improvement in XSH preparation or lowering of the XTS modules moves every workload; profile targets: `check_solve_fact_build_exclusive` and `lower_verify_install_exclusive` from `xsht runtime-stats`.
2. **Enum equality in conditions allocates ~2.6–2.7 KB per evaluation**: `if a == .A { … }` costs 6 allocations and 2,656 B per evaluation (vs 136 B and 3 allocations when the comparison is returned directly, and 0 for Int comparisons) in a micro-probe. XTS evaluates enum comparisons in conditions everywhere (`state.kind == .Word`, `stmt.kind is .Import(_)`, `mode == .Bundler`, `kind in [scanner.Word, …]`); the lookahead helpers (`await_follows`, `yield_follows`, `async_function_follows`, `async_arrow_follows`, `using_follows`, `operator_text`, `meaning_rank`) all show it at ~2.6–2.8 KB per call, ≈ 11 MB on a 10.9 KB input. Removing this allocation in XSH would reach every XTS parse/scan/check pass.
3. **Speculative lookahead scans**: the lookahead helpers call `scanner.scan` once per candidate token (`await_follows` 436 calls → 3,358 allocations; `yield_follows` 577 → 4,537; `async_function_follows` 488 → 3,793; `async_arrow_follows` 352 → 2,718; `using_follows` 130 → 1,291; `operator_text` 1,897 → 16,469). A cheaper next-token-kind query that does not build a full `Cursor` (or caching the lookahead token) would cut the scan work in half on the small inputs.
4. **Scanner `scan` allocation volume**: 3,932 calls → 143,485 allocations and 44.9 MB on 2,718 tokens (≈ 36 allocations and 11.4 KB per call including callees; `scan_string` 6.46 MB, `byte_slice` 5.44 MB, `trivia` 3.09 MB). A `Cursor`/token representation that allocates less per token (token text slices, trivia buffers) would cut scanner-side allocation on every input.
5. **Emit-side name analysis list building**: on the large inputs `emit_lines` carries 430.6 MB (voxl) and 616.8 MB (stuff-worker) inclusive — `block_names` (345.6 + 327.2 MB at its two hot call sites on voxl; 355.9 MB stuff-worker), `expression_names` (212.5 MB at one call site), `function_names` (263.3 MB stuff-worker), `collision_references` (273.9 MB stuff-worker), `function_references` (413.2 MB summed over call sites in voxl), `statements_code` 250.0–278.8 MB. These are `collect`-built lists (declared/referenced names) per block; list construction/concatenation cost dominates this side.
6. **Parser AST list/record construction**: on the small inputs the parser module owns 55% of exclusive time (`function_block` 87.8 MB inclusive, `function_statement` 86.9 MB, `union_or_intersection` 71.7 MB, `expression` 126.2 MB summed over call sites, `argument_list` 30.2 MB, `signature_type` 47.3 MB). Each parsed node builds Statement/Expression records and lists; cheaper list/tuple construction or in-place accumulation on the XSH side would reach this.

XTS-side changes these profiles suggest (not made here): a cheaper lookahead path that does not re-scan a full Cursor per token, set/map caches for emit name analysis, and trivially skipping `meaning_rank` calls when a file has no module-level exported meanings.

## Reproduce

From the repository root with the pinned pair acquired (`dev/acquire`):

```sh
export XSH_MODULE_PATH=. PATH="$PWD/.work/tools:$PATH" TMPDIR="$PWD/.work/tmp" XSH_PREPARED_CACHE=off
mkdir -p .work/tmp/perf/emit-tinyspy .work/tmp/perf/emit-mitt .work/tmp/perf/out/voxl .work/tmp/perf/out/stuff-worker
cp tests/external/tinyspy/src/*.ts .work/tmp/perf/emit-tinyspy/ && mv .work/tmp/perf/emit-tinyspy/index.ts .work/tmp/perf/emit-tinyspy/main.ts
cp tests/external/mitt/src/index.ts .work/tmp/perf/emit-mitt/main.ts
mkdir -p .work/tmp/perf/profiles .work/tmp/perf/raw
# per workload: warmup profile, 3 measured profile runs, 3 runtime-stats runs (fresh out dirs for transpile/bundle)
xsht profile --quiet --json .work/tmp/perf/profiles/tinyspy-emit.json src/xts.xsh -- emit .work/tmp/perf/emit-tinyspy
xsht profile --quiet --json .work/tmp/perf/profiles/mitt-emit.json src/xts.xsh -- emit .work/tmp/perf/emit-mitt
xsht profile --quiet --json .work/tmp/perf/profiles/tinyspy-transpile.json src/xts.xsh -- transpile tests/external/tinyspy .work/tmp/perf/out/tinyspy src/constants.ts src/index.ts src/internal.ts src/restoreAll.ts src/spy.ts src/spyOn.ts src/utils.ts
xsht profile --quiet --json .work/tmp/perf/profiles/tinyspy-bundle.json src/xts.xsh -- bundle-library tests/external/tinyspy src/index.ts .work/tmp/perf/out/tinyspy/bundle.mjs
xsht profile --quiet --json .work/tmp/perf/profiles/stuff-worker-transpile.json src/xts.xsh -- transpile --rewriteRelativeImportExtensions ../../../../stuff/crates/stuff-worker .work/tmp/perf/out/stuff-worker entry.ts src/coordinator.ts src/gateway.ts src/runtime-types.ts src/s3.ts src/sigv4.ts src/telemetry.ts
xsht profile --quiet --json .work/tmp/perf/profiles/voxl-bundles.json src/xts.xsh -- bundle-library --iife ../../../../voxl/web/src client/main.ts .work/tmp/perf/out/voxl/client.js
xsht runtime-stats --json .work/tmp/perf/profiles/tinyspy-emit-rs.json src/xts.xsh -- emit .work/tmp/perf/emit-tinyspy
/usr/bin/time -l xsht check --summary --format json src/xts.xsh
xsh bench/external.xsh -- tests/external/tinyspy/src/constants.ts tests/external/tinyspy/src/index.ts tests/external/tinyspy/src/internal.ts tests/external/tinyspy/src/restoreAll.ts tests/external/tinyspy/src/spy.ts tests/external/tinyspy/src/spyOn.ts tests/external/tinyspy/src/utils.ts
xsh bench/tinyspy.xsh
```

The driver scripts used for the runs are scratch: `.work/tmp/perf/run.mjs` (warmup + 3 profile + 3 runtime-stats per script workload, 3 bench runs), `.work/tmp/perf/run-check.sh` (xsht check with `/usr/bin/time -l`), `.work/tmp/perf/summarize.mjs`, `.work/tmp/perf/attrib.mjs`, `.work/tmp/perf/assemble.mjs`. Raw JSON per workload: `.work/tmp/perf/raw/<workload>/profile-{1..3}.json`, `runtime-{1..3}.json`, `run.log`.
