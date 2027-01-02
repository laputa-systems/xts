# Native-execution and ladder receipts for pin 24f205798 (native-lex Tensor handles, XSH-722 mTLS client certs, XSH-788 kill_group EPERM, macOS link without Xcode, XSH-734 warm-hit preparation)

Receipts for the "Milestone 2 ladder v8" section of [docs/roadmap.md](../../../../docs/roadmap.md#milestone-2-ladder-v8--xsh-pin-24f205798-native-lex-tensor-handles-xsh-722-mtls-client-certs-xsh-788-kill_group-eperm-macos-link-without-xcode-xsh-734-warm-hit-preparation-linux-arm64--2027-01-02).

Arm64 campaign (sentry ctrs engine, container `r67`, debian:trixie-slim, kernel 7.3.7 aarch64, 13:09:28–13:29:41Z; container load 0.19 → 1.64; XTS tree `git archive 2f82713f`, the consumers rerun after the baseline refresh at `86b9cf90`; pinned `24f205798` linux-aarch64 pair):

- `parser-bench-arm64.json` — `dev/perf/xsh-parser-bench.xsh --json`.
- `bun-equiv-warm-arm64.json` — `dev/perf/xsh-bun-equivalent.xsh --bun /ws/bun/bun --only warm --rounds 3 --json`.
- `consumers-three-mode-arm64.json` — `dev/perf/consumers.xsh --modes cold,warm,precompiled --rounds 1 --warmup 1 --json` (no native-kit plan: precompiled unavailable for all 17 rows on aarch64 — 0 qualified, 17 unavailable). Cold 17/17 `gate=ok`, warm 17/17 `gate=ok` after the baseline refresh below; the first run failed only the `xsh-frontend` row on the `src/xts.xsh` input digest (#145).

macOS parser bench (`dev/perf/xsh-parser-bench.xsh --json`, 13:02–13:04Z, host load ~3; allocation counters are deterministic):

- `parser-bench-mac.json`.

Full-mode gate (threadripper, x86_64 Linux, pinned test image, XTS_REV `2f82713ff6a2ef2644e13faebc248252d6bd161c`, kit at `24f205798`, rows 13:09:26–13:25:05Z at host load 1.4–16.8):

- `xts-emit-project.json`, `xts-emit-tinyspy.json`, `xts-transpile-tinyspy.json`, `xts-bundle-tinyspy.json`, `stuff-worker-transpile.json`, `stuff-dashboard-transpile.json`, `voxl-bundles.json` — one full-mode `consumers.xsh --json` per row (cold, warm, precompiled). 21/21 cells `gate=ok`, `differences: []`. The final pin head `86b9cf90` differs from the gate tree `2f82713f` only in the `dev/perf/consumers.baseline.jsonl` `xts-check-project` row (not one of the seven rows).

Run identity: XSH revision `24f205798d298f28b1c53629a21cb17062f90676`; kit archive `818be9a462a2558c7d31dca96b54090e89fc6b144dff2780d57d43fe7913ee7b` (111,806,484 B); manifest `7e446684286fd6574eefbd8b1de2d7991a37ef2d72216cdcd878b1a7cc71d1a7`; envelope `adb9ebac24e8bfdceb11d135ce7adcd2aeef5c2f1baf1f78d4aa870c7ca24353`; translator `06395ce74e13e70b29a81924f087232aed5999e5669060ca92c6576ef210979a`; producer descriptor `9e3e09da0226ae3594005265bdf46b594833ecd7b9970cca23cf980ea8fee56c`. Release binaries:

xsh aarch64-apple-darwin `50503369e77a49428a70342a60be21b02b2a58b8e170a00edd13752f1d03bd9c` 24,643,008 B;
xsht aarch64-apple-darwin `63c7706c796ea4145072e0e1e8523f28183bdf9adc4b6e63797401fdc3d41cb7` 34,803,184 B;
xsh aarch64-unknown-linux-musl `18eeaed604890f209c4dca8075061bda0cfdefaec5fa55ddf157558081efed83` 25,427,016 B;
xsht aarch64-unknown-linux-musl `8413b1e1ccd773b857432311991922b05de1f72fface876527009ae30bc570f4` 36,522,824 B;
xsh x86_64-unknown-linux-musl `5d32a8b698f0357d11892781cacb699f933c6207f74c341deaed94121cc345dd` 32,206,824 B;
xsht x86_64-unknown-linux-musl `5b5893ed1d32878dc800c948b7d6d4cae47f0177f98a7d479cc2f57948208234` 48,657,384 B.

Sentry gates at the pin head (`86b9cf90`): `dev/corpus/climb guard af3100c3` rc 0; harnesses mitt, tinyspy, stuff (9/9), voxl (18/18) qualified; held-out differential seeds 20–26 30/30 match each, mismatch 0; cold drift 17/17 `gate=ok` against the refreshed baselines (ten emit/transpile/bundle rows, the `xsh-frontend` input digest, and the `xts-check-project` row); warm smoke `xts-emit-mitt` `gate: ok`.

**RSS note.** `max_rss_bytes` in the gate reports (about 1.45–1.5 GB in every mode) is a Linux `ru_maxrss` artifact: a forked child inherits the parent's resident set high-water mark, not its own footprint.
