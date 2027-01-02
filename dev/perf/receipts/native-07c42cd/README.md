# Native-execution and ladder receipts for pin 07c42cdad (M_fix: #1949/#1950 macOS non-UTF-8 gate fix; #1936–#1948 on top of M3)

Receipts for the "Milestone 2 ladder v5" section of [docs/roadmap.md](../../../../docs/roadmap.md#milestone-2-ladder-v5--xsh-pin-07c42cdad-m_fix-19491950-macos-non-utf-8-gate-fix-19361948-linux-arm64--2027-01-02).

Arm64 campaign (sentry ctrs engine, container `r63`, ubuntu:26.04, kernel 7.3.7 aarch64, 01:51:15–02:05:28Z quiet re-run; container load 0.80 → 1.48, macOS host load ~19–30 from another lane's rustc build and a headless browser, so the arm64 walls are load-inflated and reported as measured; XTS tree `git archive eafc8fa4`; pinned `07c42cdad` linux-aarch64 pair xsh `79651dcc…` 25,407,432 B, xsht `4637d893…` 36,482,248 B; Bun 1.5.0 linux-aarch64 `7f88e16a…` 142,603,096 B):

- `parser-bench-arm64.json` — `dev/perf/xsh-parser-bench.xsh --json`.
- `bun-equiv-warm-arm64.json` — `dev/perf/xsh-bun-equivalent.xsh --bun /ws/bun/bun --only warm --rounds 3 --json`.
- `consumers-three-mode-arm64.json` — `dev/perf/consumers.xsh --modes cold,warm,precompiled --rounds 1 --warmup 1 --json` against the refreshed cold baseline (`eafc8fa4`; no native-kit plan: precompiled unavailable for all 17 rows on aarch64). A first run at 01:44Z against the stale `afd7fbed` baseline failed the cold counter gate 22 cells; the baseline was refreshed on sentry with the `07c42cdad` pair (`dev/perf/consumers.baseline.jsonl`, commit `eafc8fa4`) and both the sentry cold-drift check and this container run then passed 17/17 cold and 17/17 warm.

macOS parser bench (`dev/perf/xsh-parser-bench.xsh --json`, 01:36–01:38Z, host load ~19–24):

- `parser-bench-mac.json`.

Full-mode gate (threadripper, x86_64 Linux, pinned test image, XTS_REV `eafc8fa4e31f6a3e20d8a3b2a7e35e504111c537`, kit at `07c42cdad`):

- `xts-emit-project.json`, `xts-emit-tinyspy.json`, `xts-transpile-tinyspy.json`, `xts-bundle-tinyspy.json`, `stuff-worker-transpile.json`, `stuff-dashboard-transpile.json`, `voxl-bundles.json` — one `dev/perf/consumers.xsh --modes cold,warm,precompiled --workload <row> --native-kit-plan plan.json --rounds 3 --warmup 1 --json <file>` per row, fresh install cache before each row (installation `publish`), at XTS_REV `eafc8fa4`; 21/21 cells `gate=ok`, `differences: []`, host load 19–43 per row recorded in `host_before` (xvmm and xnet stood down only at the end; the gate is parity-gated on alloc counters, so the load inflates walls, not cells).

Run identity: XSH revision `07c42cdadc5a6ecb4aacf157fa3355d5ab8137fb`; kit archive `e69c6ad8d1214082d2f228f9d778c89e20dcee6c9f841b32bbf6892c14494366` (111,781,704 B); manifest `073b765048092f13a22b66a1735733b41f15784e67add2b9d4c453d7f47f0125`; envelope `8ef71bdb8b3f5c00a9e6a30dedb778bfb62a24ba0f65f906839d943049ef3df3`; translator `fe309e307fc3eac4922ec07b0fd034ef6935b7b2940fbe07ba6fdf0314b05c0d`; buildlib `e0bbbd71e5cd40cd2f9ae8e6d2f4e126bd73233e`.

**RSS note.** `max_rss_bytes` in the gate reports (about 1.45 GB in every mode) is a Linux `ru_maxrss` fork-inheritance artifact of the harness parent, not the native XSH process (see the RSS note in `dev/perf/receipts/native-m3/README.md` and `dev/perf/README.md`); it is unchanged from the M3 gate.
