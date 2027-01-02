# Native-execution and ladder receipts for pin 41cbb6462 (XSH-785 kill-group EPERM fix, #1950–#1957; xsht prepared-program release)

Receipts for the "Milestone 2 ladder v6" section of [docs/roadmap.md](../../../../docs/roadmap.md#milestone-2-ladder-v6--xsh-pin-41cbb6462-xsh-785-kill-group-eperm-fix-19501957-xsht-prepared-program-release-linux-arm64--2027-01-02).

Arm64 campaign (sentry ctrs engine, container `r64`, ubuntu:26.04, kernel 7.3.7 aarch64, 06:27:24–06:40:12Z; container load 0.06 → 1.04; XTS tree `git archive a205fc9e`; pinned `41cbb6462` linux-aarch64 pair xsh `ec932b40…` 25,410,632 B, xsht `881db14b…` 36,490,048 B; Bun 1.5.0 linux-aarch64 `7f88e16a…` 142,603,096 B):

- `parser-bench-arm64.json` — `dev/perf/xsh-parser-bench.xsh --json`.
- `bun-equiv-warm-arm64.json` — `dev/perf/xsh-bun-equivalent.xsh --bun /ws/bun/bun --only warm --rounds 3 --json`.
- `consumers-three-mode-arm64.json` — `dev/perf/consumers.xsh --modes cold,warm,precompiled --rounds 1 --warmup 1 --json` (no native-kit plan: precompiled unavailable for all 17 rows on aarch64).

macOS parser bench (`dev/perf/xsh-parser-bench.xsh --json`, 06:24–06:26Z, host load ~10–12):

- `parser-bench-mac.json`.

Full-mode gate (threadripper, x86_64 Linux, pinned test image, XTS_REV `a205fc9e48cc4cb14d59b2634d07af77510ff18e`, kit at `41cbb6462`):

- `xts-emit-project.json`, `xts-emit-tinyspy.json`, `xts-transpile-tinyspy.json`, `xts-bundle-tinyspy.json`, `stuff-worker-transpile.json`, `stuff-dashboard-transpile.json`, `voxl-bundles.json` — one `dev/perf/consumers.xsh --modes cold,warm,precompiled --workload <row> --native-kit-plan plan.json --rounds 3 --warmup 1 --json <file>` per row, fresh install cache before each row (installation `publish`), at XTS_REV `a205fc9e`; 21/21 cells `gate=ok`, `differences: []`, host load 4.8–10.9 per row recorded in `host_before`.

Run identity: XSH revision `41cbb6462292222b24fbe1f27fd626b5ab5a3263`; kit archive `6e8bc311180be5b29fbcdbbd64b98d9f6aab34600f7e0adf9b412ea072fa90b3` (111,726,760 B); manifest `143be954c0207dd40b35c584ef06d410d2066896d7612d4b57c28b29c35a72eb`; envelope `64b95d793e057bc9cf49d0a95e1bb05ebcf8e49256e1029a7055f79d83a90ebe`; translator `ea25f2bd6f8f2faf9da1d0582ea836dfb7c662e771a79abc8ffa85fd0065ce0d`; producer descriptor `9abd83a9a8c5aabfd055655aeb91358fb14c8a09e43bdb102dbe519da2231dd0`; buildlib `e0bbbd71e5cd40cd2f9ae8e6d2f4e126bd73233e`.

**RSS note.** `max_rss_bytes` in the gate reports is the Linux `ru_maxrss` fork-inheritance artifact of the harness parent, not the native XSH process (see the RSS note in `dev/perf/receipts/native-m3/README.md` and `dev/perf/README.md`); unchanged from the previous gates.
