# Native-kit trial qualification and the strict R procedure

The installed native-kit consumer route is on main since PR #106 (`ca65e6cb`): `dev/perf/consumers.xsh --mode precompiled --workload xts-emit-project --native-kit-plan /abs/plan.json` runs `dev/perf/native_acceptance.xsh` `qualify()`, which installs a revision-bound kit with Buildlib `native_kit_install.acquire_installed`, builds `src/xts.xsh` with the canonical builder (`--kit-dir/--kit-manifest/--kit-envelope/--kit-revision/--kit-translator`), checks the same-kit interpreter against the native binary, checks the unchanged rebuild, and checks the trusted/full/oracle dispatch and phase receipts (`dev/perf/native_acceptance_receipts.xsh`). It requires the R kit: `package_format: "embedded-proof"` with a `proof` member, and an `xsh_checkout` whose HEAD equals `runtime_revision`.

## Trial kit (pre-R, 2026-12-30 20:50–20:56 UTC, threadripper)

XSH's "Native runtime kit" workflow run 52822472640 produced a trial kit at revision `28e065d137a65db9a7a876141abf6187c333473d` (master `3a32bd48a` + PR #1850 head `3a1296f31`). It predates the embedded-proof change (#1846), so its receipt is `package_format: "full-verification"` with members `compiled.rs`, `image`, `sources` and no `proof`; `qualify()` refuses it by design, so the same steps were run by hand.

Identity (downloaded from run 52822472640 and re-hashed):

- runtime_revision `28e065d137a65db9a7a876141abf6187c333473d`; target `x86_64-unknown-linux-musl`; profile `verification`
- toolchain_envelope `67f5cbd88291093f06ce9f5cd04ce140ecbba82305cb215bf359c3119fb81721`
- translator_sha256 `2082d8a25076f3c76f23c9e2609827b74f0b70f0da429d9e1f5c6f3cb943e3ac` (`bin/native-lex`, 42,566,536 B)
- manifest_sha256 `9ef722582c8e6beca8fb03c6f2eca8409b287d5c62601a3b61e1a929d54958f5`
- archive_sha256 `b96340db3fc1e5966029799f42e1761882b94c0afe756046e1ff222953e8b5f5`, 110,490,304 B
- producer_descriptor_sha256 `5f51def2e92794081dbe059cdbeec413e6c68e85b9ab0f92a264c37cbee68859`

Inputs: clean worktrees `xts` at `ca65e6cb`, `xsh` at PR #1847 head `67e1c7685a` (the builder), `buildlib` at PR #203 head `c15fe0ec5c` (`native_kit`, `native_kit_install`); the pinned test image `oci.17166969.xyz/xsh/test@sha256:f06533e6ddd73826ee85c0aa19eee72bbebd63284a70bc22c5e2428c0b79f497` (rustc 1.102.0-nightly 2026-11-08 at `/root/.rustup/toolchains/nightly-2026-11-09-x86_64-unknown-linux-musl`, `/opt/laputa/mold`, git 2.54.1); Forge from `.github/tools.lock.json` release `a64817340a324123b77c432f0c6c04350fe098a2` (x86_64 asset sha `c38f2b0cea2433f31f6460716baa6c8ac4d7245aa4aeb106bf0b50bd9dd57a68`, 37,388,296 B) mounted at `/opt/forge`; Crabc from `dev/crabc.lock` row sha `f71ca9c5ab44dbc151fcfc5541214d9066946088128bac1be0945d1b9c1a6297` (2,006,896 B) at `/opt/crabc`; linux xsh/xsht from `release-72cf45b24` (`xsh` sha `a0a332d4…`, `xsht` sha `3c94380c…`) in `.work/tools`.

Results:

- Installer (`native_kit_install.acquire_installed`, offline, via the bridge from `dev/perf/native_acceptance.xsh`): rc 0, `acquisition: "hit"`, `installation: "publish"`, identity/archive/manifest exact, 616-member tree verified, `bin/xsh --version` = `xsh 0.0.1 (28e065d1…)`.
- Builder inside a container of the pinned image (kit read-only, forge and crabc at the manifest's `/opt/forge` and `/opt/crabc`, forge/crabc from the locks; work dir fresh): `dev/main.xsh -- native --target x86_64-unknown-linux-musl /xts/src/xts.xsh --out … --kit-dir … --kit-manifest 9ef7… --kit-envelope 67f5… --kit-revision 28e0… --kit-translator 2082…` rc 0 in 27 s, output 89,633,680 B. Receipt: `route: prebuilt-kit`, `rustc_units: 1`, `package_format: full-verification`, members `compiled.rs` 1,120,958 B, `image` 44,402,324 B, `sources` 2,192,519 B; `output_sha256` `472728f33192b48703050420f99b3ef4c426241a025201cca99cd1c9ef95e920` = sha256 of the binary; `program_sha256` `966f07a2830abe27df16f7cebcd289331c14f85b1ce85ac2544f695b96943a70` = sha256 of `src/xts.xsh`.
- Unchanged rebuild in a fresh work dir: byte-identical binary (`472728f3…`).
- Parity: kit `bin/xsh src/xts.xsh -- emit tests/project` vs `xts-native emit tests/project` — rc 0/0, stdout identical (560 B), stderr identical (empty).
- Diagnostics (`XSH_NATIVE_TEST_DISPATCH=1`, `XSH_PREPARED_CACHE_RECEIPT`): trusted/full/oracle each rc 0, stdout identical to the interpreter, 68 valid `xsh-native-dispatch` lines (e.g. `/xts/src/checker/environment.xsh.empty` 251, `/xts/src/parser/parser.xsh.binary_diagnostic` 1032, `/xts/src/scanner/scanner.xsh.first` 349), no other stderr. Phases in all three modes: decode count 1 (~37 ms), structure count 1 (~6.7 ms), proof count 0, full count 1 (~393–420 ms) — the mode-specific proof routing needs the #1846 embedded-proof kit (R).

## R qualification — XSH `2df4dca7e2…`, 2026-12-31 20:55–20:56 UTC, threadripper

R is xsh master `2df4dca7e2a9e27c3242062aef79462f9366a17a` (after #1856, #1848 and #1868 merged at 20:29–20:40Z; the native-kit stack #1846 → #1850 → #1847 → #1848 → #1856 is all on it; the `release-2df4dca7e…` tag follows R's test run). The kit is workflow run 53035127136, artifact `xsh-native-kit-2df4dca7e2a9e27c3242062aef79462f9366a17a-x86_64-unknown-linux-musl-verification-53035127136-1`, producer `completed/success` at 20:53Z.

Identity (downloaded from the run and re-hashed; matches `descriptor.json`, `pack.txt`, the manifest and the CoS/captain block):

- runtime_revision `2df4dca7e2a9e27c3242062aef79462f9366a17a`; target `x86_64-unknown-linux-musl`; profile `verification`
- toolchain_envelope `be7d42e2e574bedfd6c2e5e4a72368e5d87449e11ca0cd18074e790f11303226`
- translator_sha256 `d0269be42a0ee7925ef8db6215793fb18d9768067003aae63ffb9b84dd37ab98` (`bin/native-lex`, 43,368,656 B)
- manifest_sha256 `ad6eab1a306a841b13d1b0b5dd4b621948015ff3e2e57a4ca94efe6e50cc0461`, 616 members
- archive_sha256 `71fee1c48cc269ecce9d3d21f6d307da95468acd27bd13e16f0d8cb03271e89a`, 111,213,264 B
- producer_descriptor_sha256 `3026b030a1c35efc28b1dedbb8a7aaad00f4819cac14a2a1c0b6975d7e72c89e`
- `xts_revision` `9ab396f108d7ba8083473231c46e6a1a6f76e5da` (main at qualification), `buildlib_revision` `e0bbbd71e5cd40cd2f9ae8e6d2f4e126bd73233e` (buildlib master, includes the #202/#203 merges `83de3dc`), `xsh_checkout` at R

**Buildlib revision note.** The envelope records `buildlib=c15befa75a744f5b6f6e3b48de2b0691a8894096`, the 0.16.1 release commit, which predates #202/#203 and has no `native_kit` / `native_kit_install` modules; the first strict attempt with `BUILDLIB_REV=c15befa75…` failed at the installer (`canonical native kit installer failed`, consumers.xsh:1285). Setting `BUILDLIB_REV=e0bbbd71e…` (buildlib master, the merged #203 line) passes. The kit itself is built against the release commit; only the consumer's Buildlib checkout needs the merged modules.

Result — `gate: ok`, consumer rc 0, stderr 0 B, 20:55:13–20:56:29Z (76 s), host load 8.86/9.12/10.79 → 7.35/8.67/10.51 (busy host; load recorded), output JSON 25,616 B:

- `xts-emit-project: precompiled actual installed execution gate=ok rounds=3`; `precompiled: 1 workloads qualified; 0 workloads unavailable; 0 failed`; `differences: []`; `precompiled: {available: true, reason: "actual installed native proof and parity"}`.
- Acquisition `hit`, installation `publish`: 8.56 s wall / 8.52 s cpu. Cold build: 28.11 s wall / 61.72 s cpu. Unchanged rebuild: 27.39 s wall / 63.16 s cpu. Cold run 98.50 ms, unchanged run 104.70 ms.
- Binary `artifact_sha256` `d8bf875758aaaea7a9ae88fec84a66a3c7284769117a21f878bf17c5b962fc72` = sha256 of the built executable; `program_sha256` `966f07a2830abe27df16f7cebcd289331c14f85b1ce85ac2544f695b96943a70` = sha256 of `src/xts.xsh`.
- Package members (`package_format: embedded-proof`): `compiled.rs` 1,158,080 B `e213e47838034164b99a0eb3674cba38148fa60b78089402a7d8b9a2c6b8ced4`, `image` 44,417,657 B `e97d3a88909f6754facf9ae94a983d425c2428821bd60e27945c04dc51f90f1b`, **`proof` 1,443,747 B `a1c788830f940b70a6ef8abf874c64a2fef7506c3806753f98bed343811618e6`**, `sources` 2,193,419 B `0047342855aa496228b3a564bcc12492b98ffd1d59572805477b24c33c19b243`.
- Diagnostics (validated by `check_phases`): trusted 68 dispatch lines, phases decode 1 (42.8 ms), structure 1 (7.5 ms), **proof 1 (5.0 ms)**, full 0; full 68 lines, decode 1, structure 1, proof 0, **full 1 (459.0 ms)**; oracle 68 lines, decode 2, structure 2, proof 1 (4.9 ms), full 1 (454.8 ms) — the mode-specific proof routing works with the embedded proof.
- Measured runs (3 after 1 warmup): exit 0, stdout 560 B sha256 `6f799699b6b0cda35ceab49ce22a012c3ec7229a5d878a68a0cd02ce0a19ab2a` identical to the interpreter, stderr 0 B; wall median 100.6 ms (99.4–101.1 ms), cpu median 100.0 ms, max RSS 1,514,954,752 B.

The `xts-emit-project` row is therefore native-qualified on R: opt-in `--mode precompiled --workload xts-emit-project --native-kit-plan <plan>` passes `qualify()` on the pinned OCI image with `xts` at `9ab396f1`, `xsh` at R and `buildlib` at `e0bbbd71e`. The evidence JSON (`strict-out.json`, 25,616 B) and `strict.out` were kept on sentry during the run; the identity block above is the durable record.

## Admitted rows on R

The native-kit route admits rows through a map in `dev/perf/consumers.xsh`: row id → the steps' arguments after `--` (each row is a list of steps). `qualify()` takes those steps (each non-empty) and the row's artifact root; for a multi-step row it runs each executable over the steps in order (`run_steps`: status, stdout, stderr, wall, cpu and max RSS accumulate), the diagnostics loop runs each step with its own receipt path (each checked by `check_phases`, the phases summed in the Diagnostic) and concatenates the dispatch lines and kept stderr; for a row with an artifact root the directory is cleared before every interpreter and native run, the interpreter's produced files (name, sha256, bytes) are listed, every native run must reproduce the same artifacts, and the list feeds the gate comparison. Consumers stages the row's inputs under `.work/tmp/perf/out/` and requires the workload's single step to equal `xsh src/xts.xsh -- <argv>`. Admitted rows:

| row | argv | gate | rounds | wall median | cpu median | max RSS | stdout |
|---|---|---|---:|---:|---:|---:|---|
| `xts-emit-project` | `emit tests/project` | ok | 3 | 100.6 ms | 100.0 ms | 1,514,954,752 B | 560 B `6f799699…` |
| `xts-emit-tinyspy` | `emit .work/tmp/perf/out/emit-tinyspy` | ok | 3 | 242.0 ms | 241.2 ms | 1,514,795,008 B | 7,486 B `bf24acf7…` |
| `xts-transpile-tinyspy` | `transpile tests/external/tinyspy .work/tmp/perf/out/tinyspy src/constants.ts … test/mod/other.ts` | ok | 3 | 482.9 ms | 481.8 ms | 1,513,181,184 B | 3 B `a1fb50e6…`, 12 artifacts |
| `xts-bundle-tinyspy` | `bundle-library tests/external/tinyspy src/index.ts .work/tmp/perf/out/tinyspy/tinyspy.mjs` | ok | 3 | 238.8 ms | 238.1 ms | 1,514,176,512 B | 2 B `4355a46b…`, 1 artifact |
| `stuff-worker-transpile` | `transpile --rewriteRelativeImportExtensions ../stuff/crates/stuff-worker .work/tmp/perf/out/stuff-worker entry.ts src/coordinator.ts src/gateway.ts src/runtime-types.ts src/s3.ts src/sigv4.ts src/telemetry.ts` | ok | 3 | 848.6 ms | 846.6 ms | 1,516,593,152 B | 2 B `10159baf…`, 7 artifacts |
| `stuff-dashboard-transpile` | `transpile --script ../stuff/repomod/dependencies/assets .work/tmp/perf/out/dashboard app.ts search.ts weight.ts atlas.ts` | ok | 3 | 912.9 ms | 910.8 ms | 1,517,105,152 B | 2 B `7de1555d…`, 4 artifacts |
| `voxl-bundles` | 4 × `bundle-library --iife ../voxl/web/src <entry> .work/tmp/perf/out/voxl/<name>.js` (client/main.ts, worker.ts, worklets/audio.ts, worklets/mic.ts) | ok | 3 | 1,157.0 ms | 1,153.2 ms | 1,514,283,008 B | 8 B `a0db8280…`, 4 artifacts |

`xts-emit-tinyspy` qualified on R at `xts_revision` `2d550aabe537ba292a223d28a60ec86b253b8e0f` (the row-map commit) on 2026-12-31 21:05:36–21:06:51Z (75 s): gate=ok, exit 0, differences `[]`, stderr 0 B; samples 253.7 / 241.1 / 242.0 ms; acquisition hit, installation hit (0.77 s); cold build 26.36 s wall, unchanged rebuild 32.50 s wall, binary `d8bf8757…` (the same built program as the project row), `program_sha256` `966f07a2…`; 134 valid `xsh-native-dispatch` lines per mode (the project row records 68); phases trusted decode 1 (42.5 ms), structure 1 (8.0 ms), proof 1 (4.96 ms), full 0; full full 1 (458.9 ms); oracle decode 2, structure 2, proof 1, full 1. Host load 4.27/4.59/7.49 → 11.22/6.56/7.96. `xts-emit-project` re-ran with the generalised row map at the same xts revision (21:07:02–21:08:10Z): gate=ok, 68 dispatch lines.

`xts-transpile-tinyspy` and `xts-bundle-tinyspy` qualified on R at `xts_revision` `e3046b43c87f1edbbf773928a16291f1895c9573` (the artifact-root commit) on 2026-12-31 21:21:38–21:22:45Z and 21:22:50–21:23:51Z: gate=ok, exit 0, differences `[]`, stderr 0 B. Transpile: samples 482.4 / 483.4 / 482.9 ms; 12 artifacts identical to the baseline (src/constants.js 43 B `058f32f7…` … test/mod/other.js); 157 valid dispatch lines per mode; phases trusted decode 1 (36.9 ms), structure 1 (6.7 ms), proof 1 (4.26 ms), full 0; full full 1 (381.1 ms); oracle decode 2, structure 2, proof 1, full 1; acquisition hit, installation hit (1.08 s), cold build 25.62 s, unchanged rebuild 24.94 s, binary `d8bf8757…`; load 6.06/8.10/8.32 → 5.90/7.62/8.14. Bundle: samples 238.1 / 241.0 / 238.8 ms; 1 artifact `tinyspy.mjs` 5,254 B `68e54d8f…`; 144 dispatch lines per mode; phases trusted decode 1 (36.7 ms), structure 1 (7.2 ms), proof 1 (4.19 ms), full 0; full full 1 (405.5 ms); oracle both; acquisition hit, installation hit (0.46 s), cold build 24.59 s, unchanged rebuild 23.96 s; load 6.34/7.65/8.14 → 6.33/7.36/8.01.

`stuff-worker-transpile` and `stuff-dashboard-transpile` qualified on R at `xts_revision` `47937e179b3e3e744fe004dc3b71714ed3f6543c` (the stuff-rows commit) on 2026-12-31 21:35:31–21:36:43Z and 21:36:48–21:38:01Z. Their inputs come from the sibling `stuff` checkout, which must be at a commit whose files hash to the baseline inputs (`2de6d5a96fddd3605aeab7b28277e227e6de7368`), staged at `$R/stuff` so `../stuff/...` resolves inside the container. Worker: gate=ok, exit 0, differences `[]`, stderr 0 B, stdout 2 B identical; samples 848.6 / 848.2 / 859.9 ms; 7 artifacts identical to the baseline (entry.js 31,851 B `72d516e1…` … telemetry.js 2,461 B); 171 valid dispatch lines per mode; phases trusted decode 1 (36.3 ms), structure 1 (6.9 ms), proof 1 (4.32 ms), full 0; full full 1 (396.6 ms); oracle decode 2, structure 2, proof 1, full 1; acquisition hit, installation hit (0.82 s), cold build 27.17 s, unchanged rebuild 24.57 s, binary `d8bf8757…`; load 3.33/8.10/8.61 → 3.88/7.32/8.31. Dashboard: gate=ok, exit 0, differences `[]`, stderr 0 B, stdout 2 B identical; samples 903.4 / 922.8 / 912.9 ms; 4 artifacts identical (app.js 6,751 B `674ed424…`, atlas.js 38,699 B, search.js 524 B, weight.js 17,544 B); 130 valid dispatch lines per mode; phases trusted decode 1 (38.3 ms), structure 1 (7.3 ms), proof 1 (4.85 ms), full 0; full full 1 (427.5 ms); oracle both; acquisition hit, installation hit (0.43 s), cold build 24.03 s, unchanged rebuild 29.04 s; load 3.73/7.23/8.27 → 5.66/6.97/8.10.

`voxl-bundles` qualified on R at `xts_revision` `06923e362e16c7c69ee744f190d7a9103f7cc75c` (the multi-step commit) on 2026-12-31 22:00:06–22:01:33Z (87 s): gate=ok, exit 0, differences `[]`, stderr 0 B, stdout 8 B identical to the baseline (`a0db8280…`); samples 1,150.9 / 1,157.0 / 1,170.0 ms (sum of the four steps per run); 4 artifacts identical (audio.js 1,150 B, client.js 43,973 B `84df4d8d…`, mic.js 442 B, worker.js 7,550 B `e8371c81…`); 566 valid dispatch lines per mode; phases summed over the four steps: trusted decode 4 (134.5 ms), structure 4 (25.3 ms), proof 4 (16.1 ms), full 0; full full 4 (1,433.8 ms); oracle decode 8, structure 8, proof 4, full 4 (1,461.6 ms); acquisition hit, installation hit (0.53 s), cold build 24.48 s, unchanged rebuild 22.57 s, binary `d8bf8757…`; load 7.79/5.49/5.31 → 6.62/5.58/5.35. Inputs are the sibling `voxl` checkout at `0bc92e483bd36d24ff8afbfeaba975ffb7c12bf3` staged at `$R/voxl` (all 20 files match the baseline).

All seven rows of the equivalent-work table that have a verified native run are admitted. No default switch and no tool-lock change beyond the pinned binaries.

## Strict qualification for R

R is the xsh master SHA after the native-kit stack merges (#1846 → #1850 → #1847 → #1848 → #1856; #1846 carries the embedded `proof` member bound to the revision via `XSH_SOURCE_REVISION`), with the `release-<R>` tag and a kit produced by the "Native runtime kit" workflow dispatched at `revision = R`. Its identity block (archive name, `archive_sha256`, `archive_size`, `manifest_sha256`, `envelope_sha256`, `translator_sha256`, producer descriptor) comes from the XSH captain. The host needs the pinned image (present on threadripper), forge and crabc extracted to the manifest's absolute paths, and clean checkouts of xts at the current main, xsh at R and buildlib at the merged master.

`qualify()` runs with `env -i`, so git inside the container needs an `/etc/gitconfig` with `[safe] directory = *`, and the worktree `.git` files point into the main repos' `.git/worktrees/`, so the three main `.git` directories must be mounted alongside the scratch root. The script used to stage and run the strict qualification on threadripper (paths under `~/native-trial-28e065`):

```sh
# ~/native-trial-28e065/kit.env: R_REV, ARCHIVE_SHA, ARCHIVE_SIZE, MANIFEST_SHA, ENVELOPE, TRANSLATOR, XTS_REV, BUILDLIB_REV
#!/bin/sh
set -eu
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
R=/home/josh/native-trial-28e065
. "$R/kit.env"
IMG=oci.17166969.xyz/xsh/test@sha256:f06533e6ddd73826ee85c0aa19eee72bbebd63284a70bc22c5e2428c0b79f497
FORGE=$R/forge/forge-0.2.4.nightly20261109-x86_64-unknown-linux-musl
CRABC=$R/crabc-extract/crabc-static-x86_64-unknown-linux-musl
ARCH="$R/archive_cache/$ARCHIVE_SHA"
test "$(sha256sum "$ARCH" | cut -d ' ' -f 1)" = "$ARCHIVE_SHA"
test "$(wc -c < "$ARCH" | tr -d ' ')" = "$ARCHIVE_SIZE"
python3 - "$R" <<'PY'
import json, os, sys, hashlib
R = sys.argv[1]
env = dict(l.strip().split('=', 1) for l in open(os.path.join(R, 'kit.env')) if '=' in l and not l.startswith('#'))
identity = {"runtime_revision": env["R_REV"], "target": "x86_64-unknown-linux-musl", "profile": "verification",
            "toolchain_envelope": env["ENVELOPE"], "translator_sha256": env["TRANSLATOR"]}
pin = {"schema": 1, "identity": identity,
       "archive": {"name": "xsh-native-kit-%s-x86_64-unknown-linux-musl-verification.tar.xz" % env["R_REV"],
                   "version": env["R_REV"], "sha256": env["ARCHIVE_SHA"], "urls": [], "size": int(env["ARCHIVE_SIZE"]),
                   "role": "native-kit", "target": "x86_64-unknown-linux-musl", "license": None, "purpose": None, "extra": {}},
       "manifest_sha256": env["MANIFEST_SHA"]}
pin_path = os.path.join(R, "pin.json")
open(pin_path, "w").write(json.dumps(pin, indent=2) + "\n")
plan = {"expected": identity, "manifest_sha256": env["MANIFEST_SHA"], "archive_sha256": env["ARCHIVE_SHA"],
        "pin_file": pin_path, "pin_sha256": hashlib.sha256(open(pin_path, "rb").read()).hexdigest(),
        "archive_cache": os.path.join(R, "archive_cache-strict"), "installed_cache": os.path.join(R, "installed_cache-strict"),
        "offline": True, "buildlib_checkout": os.path.join(R, "buildlib-R"), "buildlib_revision": env["BUILDLIB_REV"],
        "xsh_checkout": os.path.join(R, "xsh-R"), "xts_revision": env["XTS_REV"]}
open(os.path.join(R, "plan.json"), "w").write(json.dumps(plan, indent=2) + "\n")
PY
mkdir -p "$R/archive_cache-strict" "$R/installed_cache-strict"
cp -f "$ARCH" "$R/archive_cache-strict/$ARCHIVE_SHA"
git -C "$HOME/repos/laputa-systems/xsh" fetch -q origin "$R_REV" || git -C "$HOME/repos/laputa-systems/xsh" fetch -q origin
git -C "$HOME/repos/laputa-systems/xsh" worktree add --detach "$R/xsh-R" "$R_REV"   # after removing any stale "$R/xsh-R"
git -C "$HOME/repos/laputa-systems/buildlib" fetch -q origin "$BUILDLIB_REV" || git -C "$HOME/repos/laputa-systems/buildlib" fetch -q origin
git -C "$HOME/repos/laputa-systems/buildlib" worktree add --detach "$R/buildlib-R" "$BUILDLIB_REV"
test "$(git -C "$R/xts" rev-parse HEAD)" = "$XTS_REV" && test -z "$(git -C "$R/xts" status --porcelain --untracked-files=all)"
docker run --rm --platform linux/amd64 \
  -v "$R:$R" \
  -v "$HOME/repos/laputa-systems/xts/.git:$HOME/repos/laputa-systems/xts/.git" \
  -v "$HOME/repos/laputa-systems/xsh/.git:$HOME/repos/laputa-systems/xsh/.git" \
  -v "$HOME/repos/laputa-systems/buildlib/.git:$HOME/repos/laputa-systems/buildlib/.git" \
  -v "$FORGE:/opt/forge:ro" -v "$CRABC:/opt/crabc:ro" -v "$R/container-gitconfig:/etc/gitconfig:ro" \
  -e XSH_PREPARED_CACHE=off -e LC_ALL=C -e TMPDIR="$R/work-strict" -w "$R/xts" "$IMG" /bin/bash -euc \
  "export PATH=/root/.rustup/toolchains/nightly-2026-11-09-x86_64-unknown-linux-musl/bin:/opt/laputa/mold/bin:/opt/laputa/bin:/root/.cargo/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin; $R/xts/.work/tools/xsh $R/xts/dev/perf/consumers.xsh --mode precompiled --workload xts-emit-project --native-kit-plan $R/plan.json --rounds 3 --warmup 1 --json $R/strict-out.json"
```

(`container-gitconfig` holds `[safe]` / `directory = *`; `$R/xts/.work/tools/{xsh,xsht}` are the linux binaries from `release-72cf45b24`; `$R` is a gitignored scratch-root plus clean detached worktrees.)

`xts-emit-project`, `xts-emit-tinyspy`, `xts-transpile-tinyspy`, `xts-bundle-tinyspy`, `stuff-worker-transpile`, `stuff-dashboard-transpile` and `voxl-bundles` are admitted on R through the row map — see the Admitted rows on R section above. Rows with sibling inputs need the matching checkout staged next to the xts worktree (`$R/stuff` at `2de6d5a9`, `$R/voxl` at `0bc92e4`). No default switch and no tool-lock change beyond the pinned binaries.
