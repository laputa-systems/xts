# Native-execution and ladder receipts for pin 9dd90cb1 (M3: #1900 verified executable-byte cache, #1899 darwin.hv)

Receipts for the "Milestone 2 ladder v4" section of [docs/roadmap.md](../../../../docs/roadmap.md#milestone-2-ladder-v4--xsh-pin-9dd90cb1-m3-1900-verified-executable-byte-cache-1899-darwinhv-linux-arm64--2027-01-01).

Arm64 campaign (sentry ctrs engine, container `r62`, ubuntu:26.04, kernel 7.3.7 aarch64, 16:53:34–17:04:15Z, container load 0.24 → 1.06; XTS tree `git archive 4399014a`; pinned `9dd90cb1` linux-aarch64 pair xsh `83c6d1f7…` 25,337,800 B, xsht `e1ea61ce…` 36,334,024 B; Bun 1.5.0 linux-aarch64 `7f88e16a…` 142,603,096 B):

- `parser-bench-arm64.json` — `dev/perf/xsh-parser-bench.xsh --json`.
- `bun-equiv-warm-arm64.json` — `dev/perf/xsh-bun-equivalent.xsh --bun /ws/bun/bun --only warm --rounds 3 --json`.
- `consumers-three-mode-arm64.json` — `dev/perf/consumers.xsh --modes cold,warm,precompiled --rounds 1 --warmup 1 --json` (no native-kit plan: precompiled unavailable for all 17 rows on aarch64).

macOS parser bench (`dev/perf/xsh-parser-bench.xsh --json`, 16:23–16:25Z, host load ~10–19):

- `parser-bench-mac.json`.

Full-mode gate (threadripper, x86_64 Linux, pinned test image, XTS_REV `4399014a2f331b28065d4ab8ad03a23904970550`, kit at `9dd90cb1`):

- the seven per-row gate reports (one `consumers.xsh --modes cold,warm,precompiled --workload <row> --native-kit-plan plan.json --rounds 3 --warmup 1 --json <file>` per row, fresh install cache before each row), named as in `native-r8303f/`.
