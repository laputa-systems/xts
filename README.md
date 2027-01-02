# XTS

XTS is an experimental TypeScript 7.1 toolchain written in XSH. It checks, erases and links the [original project](tests/project) and [multiple-import project](tests/multiple) in this repository. The [roadmap](docs/roadmap.md) describes the intended Bun surface, open qualification work and performance goals. Development follows the [Fleet Creed](https://github.com/laputa-systems/stuff/blob/main/docs/charter.md), [XSH charter](https://github.com/laputa-systems/xsh/blob/master/docs/charter.md) and [agent guide](AGENTS.md).

## Install a release

Releases are tagged `release-<sha>` and attach `xts-release-<sha>.tar.gz`, `SHA256SUMS` and `RELEASE`. Extract the archive into an install directory and run `./xts`; symlink it onto `PATH` if you want `xts` from any directory. The launcher resolves its own location, so it also works through a symlink and from any working directory.

```sh
sha=<40-character-revision>
tag=release-$sha
curl -fsSL "https://github.com/laputa-systems/xts/releases/download/$tag/xts-release-$sha.tar.gz" -o "xts-release-$sha.tar.gz"
curl -fsSL "https://github.com/laputa-systems/xts/releases/download/$tag/SHA256SUMS" -o SHA256SUMS
sha256sum -c SHA256SUMS
mkdir -p "$HOME/.local/xts"
tar -xzf "xts-release-$sha.tar.gz" -C "$HOME/.local/xts"
ln -s "$HOME/.local/xts/xts" "$HOME/.local/bin/xts"
xts --version
```

The first run downloads and verifies the pinned `xsh` for the host target into `<install>/.work/tools` through `dev/acquire xsh`. Bootstrap needs curl, sha256sum and jaq; Linux hosts without jaq also need tar and xz so acquisition can install its pinned jaq. `dev/acquire --offline` re-verifies the pinned files without network access.

The archive contains `src/`, `dev/acquire`, `tools.toml`, the `xts` launcher, `README.md`, `LICENSE`, `LICENSING.md` and `RELEASE`. `RELEASE` records the tag, the XTS source revision, the xsh revision and the size and SHA-256 of the xsh and xsht pins for all three targets. `xts --version` prints `xts 0.0.1 (xsh <revision>)`. `xsht` and `buildlib` are development and CI tools: `dev/acquire` with no tool names installs all three for a checkout, and `dev/acquire xsh` installs only the runtime.

Build the archive from a clean checkout at the release commit:

```sh
xsh dev/release.xsh -- release-<sha> OUT
```

`.github/workflows/release.yml` runs this script on a `release-<sha>` tag push and attaches the archive, `SHA256SUMS` and `RELEASE` to the GitHub release. The release gate installs the archive into an empty directory, checks `xts --version` and `dev/acquire --offline`, and requires `xts transpile` and `xts bundle-library` to match the checkout at the same revision byte for byte.

## Run locally

Use Linux amd64 or arm64, or an Apple silicon Mac. Bootstrap requires curl, sha256sum, unzip and jaq with TOML support. On Linux without jaq, acquisition also uses tar and xz to install the fleet pin locally. Run from the repository root.

```sh
mkdir -p .work/tmp
export TMPDIR="$PWD/.work/tmp" XSH_MODULE_PATH=.
bin=$(dev/acquire)
export PATH="$bin:$PATH"
dev/acquire --offline
xsht lint src dev tests bench
xsh "$bin/buildlib/buildlib.xsh" check smoke --json
xsh "$bin/buildlib/buildlib.xsh" check conformance --json
xsh "$bin/buildlib/buildlib.xsh" check performance --json
xsh src/xts.xsh -- check tests/project
xsh src/xts.xsh -- emit tests/project
xsh src/xts.xsh -- bundle tests/project
xsh src/xts.xsh -- check tests/multiple
xsh src/xts.xsh -- bundle --check tests/multiple
```

[tools.toml](tools.toml) locks the per-platform pair at 752192c27 and Buildlib at c92aedf9. `dev/acquire [--offline] [xsh] [xsht] [buildlib]` installs the named tools, or all three when none is named. The offline command verifies sizes and SHA-256 before use. The conformance profile runs the local suite, including negative controls. Performance runs small correctness probes only. Native sources, tests and benchmarks must pass `xsht lint --runless`. The Go reference and Bun runs are development-only.

The CLI accepts `check [--json] PROJECT`, `emit [--check] PROJECT` and `bundle [--check] PROJECT`. `check --json` prints `{"diagnostics": [...codes], "unresolved": N}` and exits as `check` does. Ordinary emit and bundle skip checking. Checked failures publish no artifacts. Check and bundle start at main.ts, use the bundler/noLib tsconfig and probe sibling .ts files for extensionless and .js imports. Checking imported identity functions requires ambient.d.ts. Standalone checked scripts can declare their own inputs. Standalone emit reads the directory's non-declaration TypeScript files independently. Each emitted line is a JSON object with code, digest and serialized source map v3. Bundle writes linked JavaScript. Statement starts use UTF-16 columns.

The selected grammar supports named imports, per-specifier aliases, identity functions, typed calls, primitive unions, single-parameter covariant property interfaces and member reads. The entry linker binds named identity exports and requires a print effect. For integer exports, unchecked bundling follows reachable aliased imports and re-exports through cycles. The [graph fixture](tests/graph) prints 42 then 1. Structural checks cover direct assignments between selected recursive declarations and primitive unions. The host supplies print and any declared values such as the cyclic input in tests/multiple. The compiler never runs the input. Checks exit 0 on success, 1 on diagnostics, 2 on unsupported input or invocation and 3 on internal errors. The CLI prints diagnostic codes. The program API also carries categories, messages, file IDs and half-open byte spans.

With `noLib: true`, explicit `files` may list `main.ts` and global interface declarations. The checker reads every listed declaration and validates global arities, simple inheritance and numeric array members. It rejects unsupported roots and declaration merging. Relative project paths can refer to declarations in ancestor directories beneath the working directory. Absolute project paths support local declarations only. Without explicit files the existing fixture convention loads `ambient.d.ts` when present. Relative resolution supports the implicit default. Package resolution requires explicit `moduleResolution: "bundler"`.

The global environment that check operations consult for names comes from declaration files: the tsconfig declaration roots or top-level ambient declarations, the library sources passed to `program.compile`/`program.directory`/`program.recheck`, and the standard library closure. Set `XTS_LIB_DIR` to the Microsoft 7.1.2 declaration directory (the `package/lib` folder beside the pinned tsc) and `program.directory` scans the closure the configuration's `target` and `lib` options select (`lib.esnext.full.d.ts` and its references for `target: "esnext"`). Set `XTS_ENV_CACHE` to a directory to cache that closure's scanned global-name environment as a content-addressed JSON artifact, keyed by the environment format version and each selected lib file's name and SHA-256; an unset variable or a missing, corrupt or differently versioned artifact scans the closure and rewrites the artifact. The same key names a declarations artifact (`stdlib-types-<key>.json`, format version 6; earlier versions are misses) holding each lib file's interface templates, type aliases and typed global value declarations in the shared type model, including the parser's generic interface forms (`Array<T>`, `Promise<T>`, `Map<K, V>`); `environment_cache.cached_declarations` reads it as a name index whose templates, aliases and values decode only when a lookup asks for that name, one declaration at a time, through `interface_named`/`alias_named`/`value_named`. When `program.directory` runs a check with `XTS_LIB_DIR` set, the checker resolves standard-library global values, constructors and members from those templates (for example `Array` methods, `String` methods, `JSON.parse`, `Promise.then`, `Map.get`, `Error.message`, and non-member TS2339 diagnostics), and the noLib global interface shape gate is lifted. A warm declarations artifact is decoded by name; a cache miss or disabled `XTS_ENV_CACHE` parses the selected lib sources through the same codec, and a cache directory writes the artifact. The artifact only accelerates checking: warm, cold and cache-disabled runs must produce identical diagnostics, never change which programs the checker understands, and `tests/environment_cache.xsh` asserts that equivalence. `environment_cache.cached_types` still decodes the whole declarations file for tools that need every template. Without `XTS_LIB_DIR`, or with `noLib: true`, only the project's own declarations name globals. The environment also records every declared global interface's own member names and written base interface names (scanned from the closure text or read from parsed declarations), so the entry checker checks `name.member` reads on typed receivers against the declared interface members: array and tuple receivers read `Array` or `ReadonlyArray`, primitive aliases read their wrapper interface, and named types read the interface of that name together with its declared bases (an interface over an interface the scan cannot index stays unchecked). The declared `Object` and `Function` interfaces give every class instance and constructor their prototype members, which the entry checker consults for `this.<name>` and `super.<name>` lookups inside declared classes; a class member missing from the class, its locally declared bases and those prototype members reports TS2339, or TS2551 with the closest member when one is within tsc's spelling distance. Destructured parameter and variable patterns take their element and property types from the annotation, destructuring declarations and `for...of` heads over plain object literals check each pattern property against the literal's shape and report TS2339 for a missing one, member reads that miss also offer a spelling suggestion as TS2551 when a declared member is close enough, and an overload signature incompatible with its immediately following implementation reports TS2394. Array destructuring over a non-iterable source reports TS2488 at the array pattern, `keyof` indexed access over object type literals reports TS2339 for a missing property, `override` members missing from a locally declared base report TS4113, and get accessors without a return report TS2378. JSX attributes report TS17001 for repeated names, and a tag opener in attribute position reports TS1003 there and leaves the opener for the enclosing parse. The environment records declared names and whether each is a value, a type or both. Checks record the resolutions they could not model as unresolved operations: an unmodeled declared shape is refused as unsupported (exit 2), other unmodeled resolutions are counted, and the harness receipts record the unresolved count for the qualified projects.

Offline archive tests use scoped and unscoped local packages, stable versions with exact, partial, wildcard, caret, tilde, comparator, hyphen or `||` ranges, SHA-256 and optional lock replay, refuse links and lifecycle scripts, and publish into a new node_modules directory only after validating the transitive graph. Package names accept one optional `@scope/` prefix and ASCII components beginning with a letter or digit. Components are limited to 255 bytes each. The installer writes `node_modules/.xts-lock.json` in the same rename as the packages. This XTS-specific array contains the reachable name, version and SHA-256 pins sorted by name. Replay validates the complete graph and archive digests. `archive.update` replays the installed pins, verifies the existing tree and exchanges it with a complete staged tree. It requires both archive sets, cooperative writers and filesystem exchange support. Retrying ignores abandoned staging directories. Power-loss durability, orphan cleanup, registry access and arbitrary untrusted archives remain open.

## Use a local XSH build

**XTS development, testing and qualification can proceed without waiting for an XSH release.** Build both tools from the same clean XSH checkout at the revision under test. Keep the pinned pair for comparison. After the initial bootstrap above, run this from XTS with `XSH_SRC` set to the absolute path of that checkout.

```sh
(
  set -eu
  git -C "$XSH_SRC" rev-parse HEAD
  (cd "$XSH_SRC" && cargo dev build)
  pair="$XSH_SRC/target/debug"
  sha256sum "$pair/xsh" "$pair/xsht"
  export PATH="$pair:$PATH" XSH_MODULE_PATH=.
  xsht lint src dev tests bench
  for profile in smoke conformance performance; do
    xsh .work/tools/buildlib/buildlib.xsh check "$profile" --json
  done
)
```

This uses XSH’s default host build directory. Adjust `pair` if you override Cargo’s target directory. The subshell keeps the override local. Record the source commit, target, build command, binary hashes and results. For performance comparisons, build both revisions with matching optimized profiles and rerun the affected workloads. Keep the same correctness and performance gates for local builds. Updating the downloadable defaults in [tools.toml](tools.toml) is a separate step.

## Independent execution

Use the macOS arm64 interim Bun release and the Microsoft 7.1.2 package pinned at 715a8bf8 in an isolated fixture environment. The reference profile verifies both executable digests, denies network access, supplies a print host, runs both artifacts and compares diagnostics with `bun check --no-script` and `tsc --noEmit`. Each oracle gets [minimal global declarations](tests/globals.d.ts) to satisfy its noLib prerequisites. XTS loads the ambient function declaration and models the two primitive types directly. Run the profile from an ordinary shell or with a cleared environment (`env -i`): Bun prints diagnostics in another format when it detects a coding agent, and every comparison of its errors then fails.

```sh
curl -fsSL https://registry.npmjs.org/@typescript/typescript-darwin-arm64/-/typescript-darwin-arm64-7.1.2.tgz -o .work/tmp/tsc.tgz
printf '%s  %s\n' 2b7fe05be9042551561fe37c9e5e9056d2dd44682593e236246a99c45698e673 .work/tmp/tsc.tgz | sha256sum -c - &&
  tar -xzf .work/tmp/tsc.tgz -C .work/tmp package/lib
curl -fsSL https://github.com/oven-sh/bun/releases/download/bun-v1.5.0/bun-darwin-aarch64.zip -o .work/tmp/bun.zip
printf '%s  %s\n' f194c2c97c18cf3b1e55b5be86bcc6f31d8fb614e196da266986df44027e6e67 .work/tmp/bun.zip | sha256sum -c - &&
  unzip -qo .work/tmp/bun.zip -d .work/tmp
xsh "$bin/buildlib/buildlib.xsh" check reference --json
```

## Compare diagnostics

On Linux arm64, set `BUN_SEMA_TS_LIB` to the Microsoft 7.1.2 declaration directory. Follow [the standalone build recipe](https://github.com/laputa-systems/xts/commit/219c229) and use the exact executable hashes recorded in [the harness](dev/oracles/stratified.xsh). In a network-disabled environment, run

```sh
XSH_MODULE_PATH=. xsh dev/oracles/stratified.xsh -- "$BUN_SEMA" "$TSC" "$TSRS"
# The second suite exits nonzero while any case is unsupported.
XSH_MODULE_PATH=. xsh dev/oracles/stratified.xsh -- "$BUN_SEMA" "$TSC" "$TSRS" --holdout2
XSH_MODULE_PATH=. xsh dev/oracles/stratified.xsh -- "$BUN_SEMA" "$TSC" "$TSRS" --holdout3
XSH_MODULE_PATH=. xsh dev/oracles/stratified.xsh -- "$BUN_SEMA" "$TSC" "$TSRS" --oracle4
XSH_MODULE_PATH=. xsh dev/oracles/stratified.xsh -- "$BUN_SEMA" "$TSC" "$TSRS" --diagmore
XSH_MODULE_PATH=. xsh dev/oracles/stratified.xsh -- "$BUN_SEMA" "$TSC" "$TSRS" --projectsuite
XSH_MODULE_PATH=. xsh dev/oracles/stratified.xsh -- "$BUN_SEMA" "$TSC" "$TSRS" --unicode
```

The default invocation compares sixteen small projects against the standalone Bun checker, Microsoft and both tsrs modes. The two-argument Apple silicon invocation uses interim Bun 1.5.0 and Microsoft. These include typed number exports, aliased missing members and a library diagnostic. Each of `--holdout2` and `--holdout3` compares five additional cases and exits nonzero on unsupported input or mismatch. The `--oracle4` suite adds six property diagnostics. `--diagmore` adds five recursive and union cases. `--projectsuite` adds five import and declaration collisions. `--unicode` checks five identifier and diagnostic span cases. All 47 cases are now visible regressions.

## Measure declaration syntax coverage

Set `TSRS_SRC` to a clean checkout of tsrs at `6afe14935b68a2d61e71cbeb7307605a4590d003`. Use the [frozen inventory](dev/external/README.md#tsrs-declaration-syntax-inventory) to verify all 69 paths and hashes and test rejection of trailing invalid syntax. The second command reports statement counts and first diagnostic offsets.

```sh
xsh dev/external/tsrs-declarations.xsh -- "$TSRS_SRC"
rg --files --hidden --no-ignore "$TSRS_SRC/testdata" -g '*.d.ts' -0 |
  xargs -0 xsh bench/declarations.xsh --
```

The probe reports complete parses, unsupported files and other diagnostics separately. It rejects partial statement lists. Parsing a declaration file does not establish binding or type correctness.

## Score the frontend against Microsoft's test corpus

The corpus is every `.ts`, `.mts`, `.cts`, `.tsx` and declaration file of the `compiler` and `conformance` suites in the pinned [TypeScript archive](https://codeload.github.com/microsoft/TypeScript/tar.gz/715a8bf8d11b6ffac48be74167ea8caefa09e7a7), split at its `@filename` lines. `prepare` fetches the pinned inputs and runs Microsoft 7.1.2 twice on each case, with the fixed flags in [pins.json](dev/corpus/pins.json) and not the options a test names, and checks the result against the pinned digest. It takes about four minutes once. `score` emits each case with XTS and compares it.

```sh
dev/corpus/climb prepare
dev/corpus/climb next
dev/corpus/climb score
```

The inputs and the oracle go to `.work/tmp/climb` of the primary checkout, so every worktree of a clone shares them. `climb case CASE#FILE` shows one case with both answers, `climb why` also names the printer line that refused it, `climb try FILE` asks tsc and XTS about a file of your own, `climb check` runs the type check, the lint and every test of the conformance profile, and `climb guard` fails when a branch changed anything under `dev/corpus`. A score takes about 30 s and four processes, so run at most two at once on one host.

- `emit` holds sources without a syntax error: `pass` means XTS printed tsc's tokens. A semantic diagnostic does not block emit, as tsc still emits when it reports one, so the candidate prints the output and returns the diagnostic together; a matching diagnostic costs nothing when the tokens match. `rejected` counts rows whose emit failed or differed while tsc reports the same error, beside `pass`, not with it. The `.js` suffix XTS adds to a relative specifier is accepted only where a module specifier is read (after `from`, after `import`, or inside `import(...)`), and only as an added `.js`; layout and comments are not compared.
- `syntax` holds files with a syntax error: the first diagnostic must have tsc's code and position.
- `grammar` holds the `TS1xxx` errors that only a check reports: XTS must report one of them at tsc's code and position. The candidate computes the project-side default-import check (`default_diagnostics`) alongside emit, so a missing default export (TS1192) is reported at the binding name while emit still passes when the tokens match.
- `declaration` holds declaration files, which only have to parse, and `jsx` holds `.tsx` files.

`unsupported` is a refusal and `incorrect` is a wrong answer. JavaScript inputs are not scored. `reference-failure` is a case tsc gave no answer for: it checks no file of a program that has a syntax error. The command fails when a case in [baseline.tsv](dev/corpus/baseline.tsv) goes from `pass` to `rejected` or lower, from `rejected` to lower, or when a refusal turns into a wrong answer. `--update` rewrites the baseline, in the commit that moved it. `--list PROFILE STATUS` prints the cases behind a count. `next` skips the cases that [parked.tsv](dev/corpus/parked.tsv) names; they still count as not passing.

## Compare parsed recursive projects

Generate the same project for each checker. Each group declares two eight-node cycles and assigns one root to the other. Use `valid` for matching payloads or `mismatch` for one incompatible leaf per group. Supported group counts are 1, 16 and 64.

```sh
project=.work/tmp/parsed-16-mismatch
mkdir -p "$project"
xsh bench/project.xsh -- 16 mismatch > "$project/main.ts"
cp tests/globals.d.ts "$project"
printf '%s\n' '{"compilerOptions":{"noLib":true},"files":["globals.d.ts","main.ts"]}' > "$project/tsconfig.json"
xsh bench/check-project.xsh -- "$project"
```

Compare stdout byte for byte against the same reference commands as the diagnostic harness with this tsconfig. Expect 16 ordered TS2322 errors here. XTS and standalone Bun exit 1 on these errors, Microsoft and both tsrs modes exit 2. Valid projects exit 0 with empty stdout. XTS checks the generated entry directly with built-in primitive types. Reference checkers also load the minimal global declarations.

### Compare edits with fresh checks

Generate a valid project and alternate one payload between number and string. Each process parses both versions once and computes the expected diagnostics before the loop.

```sh
xsh bench/project.xsh -- 64 valid > .work/tmp/valid.ts
xsh bench/edits.xsh -- .work/tmp/valid.ts fresh 16
xsh bench/edits.xsh -- .work/tmp/valid.ts reuse 16
```

Reuse retains the entry arena for library edits and rebuilds changed interface members when declaration layout stays stable. Reuse must retain 63 of 64 assignment decisions per edit and match fresh diagnostics, including their locations. The hit count alone cannot establish a speedup.

To test changes in the dependency graph, use the same valid input with
16 or 64 groups. Each round redirects one edge into another cycle, changes
the shared payload and restores the original graph. The probe compares
each check to fresh diagnostics and verifies the restored snapshot. It
reports elapsed nanoseconds excluding parsing. The fixed fresh-first order
is for correctness comparisons and exploratory profiling.

```sh
xsh bench/rewire.xsh -- .work/tmp/valid.ts random 8
xsh bench/rewire.xsh -- .work/tmp/valid.ts clustered 8
```

### Recheck an in-memory project

Call `program.recheck(files, program.empty_snapshot())` for the first check. Pass the returned update's `snapshot` to the next call with a complete filename-to-source map. Every call resolves imports again. It reuses a parsed file only if its path, file slot and contents match. An update includes semantic diagnostics and the number of reused assignment decisions. Loading or unsupported-input errors return no new snapshot. The caller can retain the last successful snapshot and retry.

Use the valid input above to compare eight changes to an imported identity function. All modes alternate between a valid import and TS2305. The syntax mode retains parsed sources and discards the semantic snapshot before each edit. It requires zero decision hits. The reuse mode checks that all unrelated assignment decisions survive.

```sh
xsh bench/module-edits.xsh -- .work/tmp/valid.ts fresh 8
xsh bench/module-edits.xsh -- .work/tmp/valid.ts syntax 8
xsh bench/module-edits.xsh -- .work/tmp/valid.ts reuse 8
```

### Verify recursive graph snapshots

The independent Go reference copies whole assignment slices on every edit and cache fill. Use it for correctness only. Both programs check snapshots and report the hit, miss and error counts and an ordered error checksum. The recursive comparison traverses required `next` and `value` fields. The cross-page `peer` field is retained but absent from the comparison target.

```sh
GO111MODULE=off CGO_ENABLED=0 go test ./bench/reference/relations
GO111MODULE=off CGO_ENABLED=0 go build -o .work/tmp/ref-graph ./bench/reference/relations
for size in 1000 10000; do
  for mode in random clustered; do
    .work/tmp/ref-graph "$size" 32 "$mode" 500 graph > .work/tmp/graph-expected || exit 1
    xsh bench/relations.xsh -- "$size" 32 "$mode" 500 graph > .work/tmp/graph-actual || exit 1
    cmp .work/tmp/graph-expected .work/tmp/graph-actual || exit 1
    xsh bench/relations.xsh -- "$size" 32 "$mode" 500 graph indexed > .work/tmp/graph-actual || exit 1
    cmp .work/tmp/graph-expected .work/tmp/graph-actual || exit 1
  done
done
```

The default graph seeds all pages. The `indexed` variant retains the same immutable type pairs in a list and creates pages only for edits and cache entries. Use zero steps to measure preparation separately.

## Reproduce feasibility probes

Use a disposable, network-disabled Linux environment with the verified tools, a 2 GiB memory limit, two CPUs and a 120 s watchdog per invocation. The measured image was `alpine@sha256:d9e853e87e55526f6b2917df91a2115c36dd7c696a35be12163d44e6e2a4b6bc`. Build the independent control with Go 1.27.5 for the target architecture before entering the environment. It models the synthetic relation workload. Its timings do not measure Microsoft TypeScript or tsrs.

```sh
GO111MODULE=off go test ./bench/reference
GO111MODULE=off CGO_ENABLED=0 go build -o .work/tmp/reference ./bench/reference
set -eu
for n in 1000 10000 100000 1000000; do
  timeout 120 /usr/bin/time -f '%e %U %S %M' xsh bench/graph.xsh -- "$n"
  timeout 120 /usr/bin/time -f '%e %U %S %M' xsh bench/kernel.xsh -- "$n" > .work/tmp/native
  timeout 120 .work/tmp/reference "$n" > .work/tmp/expected
  cmp .work/tmp/native .work/tmp/expected
done
```

The kernel prints nodes, resolved aliases, inferences, union alternatives visited, recursive pair visits, cache misses, hits, diagnostic count and ordered checksum. Run `timeout 120 xsh bench/workload.xsh -- resolve 1000` for a module ring, then 10000. Use `intern` with 100000 and 1000000 to build and verify a symbol map and node handles. The old repeated-fixture `frontend` mode combines parsing and printing. Keep the 100 MiB timeout parked. Stop on timeout or memory pressure. These are separate workloads. For the map boundary control, compare `xsh bench/map-call.xsh -- 10000 local` with `xsh bench/map-call.xsh -- 10000 call`. To distinguish preparation, set XSH_PREPARED_CACHE_RECEIPT to an absolute writable file and run the project check once with XSH_PREPARED_CACHE=off and twice with an initially empty absolute cache directory. Verify the disabled, miss and hit receipts.

For the import workload, extract the single-name imports described in commit b8935bd. Run `xsh bench/frontend.xsh -- scan combined imports.ts`, substituting `parse` for scanning plus parsing and `split` for one source per line. For relation snapshots run `xsh bench/relations.xsh -- 1000 32 random 100` and vary size (1000 or 10000), width (32 or 128), access (random or clustered) and steps (0 for preparation). Append `dense` to prepopulate alternating assignments before edits. With even sizes, append `graph` instead to add one object per assignment, paired cycles, retained peer references and union targets of width two or three. The default shares one initial assignment. The smaller `xsh bench/page-call.xsh -- 10000 call` reproduces 100 paged record updates with retained snapshots. Compare `prepare`, `local` and `call` at 1000 and 10000 cells with the same tool and cache policy.
