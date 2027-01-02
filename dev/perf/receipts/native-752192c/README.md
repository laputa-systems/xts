# Native-execution and ladder receipts for pin 752192c27 (checker nested record mismatch labels; tickets XSH-730/XSH-742 closed)

Receipts for the "Milestone 2 ladder v7" section of [docs/roadmap.md](../../../../docs/roadmap.md#milestone-2-ladder-v7--xsh-pin-752192c27-checker-nested-record-mismatch-labels-f5272d9c9-tickets-xsh-730xsh-742-closed-linux-arm64--2027-01-02).

Arm64 campaign (sentry ctrs engine, container `r65`, ubuntu:26.04, kernel 7.3.7 aarch64, 08:28:57–08:49:48Z; container load 0.19 → 4.77; XTS tree `git archive fd6e7bac`; pinned `752192c27` linux-aarch64 pair xsh `12d86080…` 25,413,448 B, xsht `b82c8d6f…` 36,498,248 B):

- `parser-bench-arm64.json` — `dev/perf/xsh-parser-bench.xsh --json`.
- `bun-equiv-warm-arm64.json` — `dev/perf/xsh-bun-equivalent.xsh --bun /ws/bun/bun --only warm --rounds 3 --json`.
- `consumers-three-mode-arm64.json` — `dev/perf/consumers.xsh --modes cold,warm,precompiled --rounds 1 --warmup 1 --json` (no native-kit plan: precompiled unavailable for all 17 rows on aarch64). The run used the `fd6e7bac` baseline, which predates the `xsh-frontend` baseline refresh committed alongside this pin (`5927286f`, only the `inputs.src/xts.xsh` digest of the XTS-25 CLI change): 16/17 cold and 16/17 warm rows `gate=ok`, `xsh-frontend` cold and warm `gate=failed` on that digest alone. After copying the refreshed baseline row into the container, `xsh-frontend` cold re-ran `gate=ok` — `consumers-xsh-frontend-rerun-arm64.json`.

macOS parser bench (`dev/perf/xsh-parser-bench.xsh --json`, 08:26–08:30Z, host load ~50; the wall numbers are load-inflated, the allocation counters are deterministic):

- `parser-bench-mac.json`.

Full-mode gate (threadripper, x86_64 Linux, pinned test image, XTS_REV `fd6e7bac2c5c3e2d2005663f95090f20322cf1dc`, kit at `752192c27`, rows 08:27:43–08:55:40Z at host load 12.6–75.8):

- `xts-emit-project.json`, `xts-emit-tinyspy.json`, `xts-transpile-tinyspy.json`, `xts-bundle-tinyspy.json`, `stuff-worker-transpile.json`, `stuff-dashboard-transpile.json`, `voxl-bundles.json` — one `dev/perf/consumers.xsh --modes cold,warm,precompiled --workload <row> --native-kit-plan plan.json --rounds 3 --warmup 1 --json <file>` per row, fresh install cache before each row. 21/21 cells `gate=ok`, `differences: []`.

Run identity: XSH revision `752192c2733f0380790147aa02eeaa6665a4dbb3`; kit archive `607003dba24e1f95fae845df9a5bed8f25165fe1cb8161d45e308771bae21088` (111,743,924 B); manifest `dcb2fdd4a62db1fd69bc1e2917c2c78aa488c9a1b892d8e1cbf6d426f831e85d`; envelope `8e442a512e607f4cc2c2447c81ca306df54790716e48c14ccae0fe362e21471d`; translator `f9aab33947c8f16c13bd5fbc578d1045b1d2118d28bc0821cef91d9c85a5a1ee`; producer descriptor `42b0e04cf855e913956e1f4c349654e0bec28251a15adf033da70f85de050f0e`; native-kit run 53270832071:
xsh aarch64-apple-darwin `9d09a682c77cb61481977663fa2aaa08ecc81122b55b14e2ff766b6f0f1fd22b` 24,593,680 B;
xsht aarch64-apple-darwin `8d9c9d9389f184cf6fc1d11eff70fa22120d0509274757419d9c28af6cc71052` 34,770,384 B;
xsh aarch64-unknown-linux-musl `12d860807ad0ae6e93c8faea6bfef065cf564c7f0541e8287f4387c0afbfc7e6` 25,413,448 B;
xsht aarch64-unknown-linux-musl `b82c8d6facf9634d1530844baebeab026309cb2a63681f0d5cde215bfcac51e7` 36,498,248 B;
xsh x86_64-unknown-linux-musl `f240c2dd24050eb665606ef7a941219e95a6ec46fd9b0fdc7bd9b6294b1cd009` 32,190,056 B;
xsht x86_64-unknown-linux-musl `870fdb0ebeeb58e749c7c276a9c47f20430d5d3c8565cb03664a7e87c0002593` 48,619,496 B.

**RSS note.** `max_rss_bytes` in the gate reports is the Linux `ru_maxrss` fork-inheritance artifact of the harness parent, not the native XSH process (see the RSS note in `dev/perf/receipts/native-m3/README.md` and `dev/perf/README.md`); unchanged from the previous gates.
