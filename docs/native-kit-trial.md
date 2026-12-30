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

After the strict qualification passes, the next rows are admitted one PR each: `xts-emit-tinyspy` (then `xts-transpile-tinyspy`, `xts-bundle-tinyspy`), `stuff-worker-transpile` and `stuff-dashboard-transpile`, then `voxl-bundles`; the `xts-emit-project` special case in `dev/perf/consumers.xsh` generalises into a row map. No default switch and no tool-lock change beyond the pinned binaries.
