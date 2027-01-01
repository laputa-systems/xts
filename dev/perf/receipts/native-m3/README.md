# Native-execution and ladder receipts for pin 9dd90cb1 (M3: #1900 verified executable-byte cache, #1899 darwin.hv)

Receipts for the "Milestone 2 ladder v4" section of [docs/roadmap.md](../../../../docs/roadmap.md#milestone-2-ladder-v4--xsh-pin-9dd90cb1-m3-1900-verified-executable-byte-cache-1899-darwinhv-linux-arm64--2027-01-01).

Arm64 campaign (sentry ctrs engine, container `r62`, ubuntu:26.04, kernel 7.3.7 aarch64, 16:53:34–17:04:15Z, container load 0.24 → 1.06; XTS tree `git archive 4399014a`; pinned `9dd90cb1` linux-aarch64 pair xsh `83c6d1f7…` 25,337,800 B, xsht `e1ea61ce…` 36,334,024 B; Bun 1.5.0 linux-aarch64 `7f88e16a…` 142,603,096 B):

- `parser-bench-arm64.json` — `dev/perf/xsh-parser-bench.xsh --json`.
- `bun-equiv-warm-arm64.json` — `dev/perf/xsh-bun-equivalent.xsh --bun /ws/bun/bun --only warm --rounds 3 --json`.
- `consumers-three-mode-arm64.json` — `dev/perf/consumers.xsh --modes cold,warm,precompiled --rounds 1 --warmup 1 --json` (no native-kit plan: precompiled unavailable for all 17 rows on aarch64).

macOS parser bench (`dev/perf/xsh-parser-bench.xsh --json`, 16:23–16:25Z, host load ~10–19):

- `parser-bench-mac.json`.

Full-mode gate (threadripper, x86_64 Linux, pinned test image, XTS_REV `4399014a2f331b28065d4ab8ad03a23904970550`, kit at `9dd90cb1`):

- `xts-emit-project.json`, `xts-emit-tinyspy.json`, `xts-transpile-tinyspy.json`, `xts-bundle-tinyspy.json`, `stuff-worker-transpile.json`, `stuff-dashboard-transpile.json`, `voxl-bundles.json` — one `dev/perf/consumers.xsh --modes cold,warm,precompiled --workload <row> --native-kit-plan plan.json --rounds 3 --warmup 1 --json <file>` per row, fresh install cache before each row (installation `publish`), at XTS_REV `4399014a`; 21/21 cells `gate=ok`, `differences: []`, host load 5.9–16.2 per row recorded in `host_before`.

Run identity: XSH revision `9dd90cb10f2abd04420fc06fe99a5418b279f99a`; kit archive `1aaab82ad31312d08242ad0dff57bd406ce0c153019b7388d942d1efbba55267` (111,508,648 B); manifest `f8990e73ded3c3542e478deca74b736c4751bb22e5f03b04051419f3d16d7ff2`; envelope `e9fee4fad53c8de7bf025ada26f7400afda442fa60faff0b6f4100e063d1be9f`; translator `c12ef6611ebd5550ff5bd4fdce7676d8941ac719358b77bb89c29384a4bbfb77`; buildlib `e0bbbd71e5cd40cd2f9ae8e6d2f4e126bd73233e`.

**RSS note.** `max_rss_bytes` in the gate reports (about 1.45 GB in every mode) is a Linux `ru_maxrss` artifact: a forked child inherits the parent's resident set at fork even after `execve`, and the harness imports checker/environment_cache whose preparation peaks about 1.29 GB live. It is not the native XSH process's own memory: measured on macOS the native run uses 83.7 MB (34.5 MB mapped executable including the 23.93 MB embedded image plus 41 MB malloc).
