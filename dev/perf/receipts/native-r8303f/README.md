# Native-execution and ladder receipts for pin 8303f25fb (XSH-739 hit-prep/decode, XSH-756, XSH-752 residual)

Receipts for the "Milestone 2 ladder v3" section of [docs/roadmap.md](../../../../docs/roadmap.md#milestone-2-ladder-v3--xsh-pin-8303f25fb-xsh-739-hit-prepdecode-xsh-756-xsh-752-residual-linux-arm64--2027-01-01).

Full-mode gate (threadripper, x86_64 Linux, pinned test image, XTS_REV `cfde06d219a4f3529c707e4ff76c764035162077`, kit at `8303f25fb`):

- `xts-emit-project.json`, `xts-emit-tinyspy.json`, `xts-transpile-tinyspy.json`, `xts-bundle-tinyspy.json`, `stuff-worker-transpile.json`, `stuff-dashboard-transpile.json`, `voxl-bundles.json` — one `dev/perf/consumers.xsh --modes cold,warm,precompiled --workload <row> --native-kit-plan plan.json --rounds 3 --warmup 1 --json <file>` per row, fresh install cache before each row (installation `publish`). Each file carries the cold/warm/precompiled samples, artifacts and `native_evidence` (dispatch, phase receipts, package members).

Arm64 campaign (sentry ctrs engine, container `r61`, ubuntu:26.04, kernel 7.3.7 aarch64, pinned `8303f25fb` linux-aarch64 pair):

- `parser-bench-arm64.json` — `dev/perf/xsh-parser-bench.xsh --json`.
- `bun-equiv-warm-arm64.json` — `dev/perf/xsh-bun-equivalent.xsh --bun /ws/bun/bun --only warm --rounds 3 --json` (Bun 1.5.0 linux-aarch64 exe sha256 `7f88e16a…`, 142,603,096 B).
- `consumers-three-mode-arm64.json` — `dev/perf/consumers.xsh --modes cold,warm,precompiled --rounds 1 --warmup 1 --json` (no native-kit plan: precompiled unavailable for all 17 rows).

Run identity: XSH revision `8303f25fb8bbb90a7e740ec895511c4a959f67ad`; kit archive `4a210fcb1f2aeebc2429358033d264330e3b14b85a8f0d397bbd5ca137965e72` (111,386,856 B); manifest `04e64adfcfadebc5f470526576627f02942d8921023d487014f5f3c1723dbb4f`; envelope `f44d12bd29a963834fed63c9e8c06cd0ea66fbc9654f327418baba29043743e8`; translator `7fcc8a7f0775725acdc1041c57a854ec87fe7ebc1ef659ed1b849eb89d974378`; buildlib `e0bbbd71e5cd40cd2f9ae8e6d2f4e126bd73233e`. Host load is recorded in each report (`host_before` / `host_after`); the gate ran on threadripper at load 19–49 and the arm64 campaign in the container at container load 0.0–1.1.
