# XTS

XTS is an experimental TypeScript 7.1 toolchain written in XSH. It checks, erases and links the small [two-module project](tests/project) in this repository. The [roadmap](docs/roadmap.md) describes the intended Bun surface, open qualification work and performance goals. Development follows the [Fleet Creed](https://github.com/laputa-systems/stuff/blob/main/docs/charter.md), [XSH charter](https://github.com/laputa-systems/xsh/blob/master/docs/charter.md) and [agent guide](AGENTS.md).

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
```

[tools.toml](tools.toml) locks the per-platform pair at 702157aa and Buildlib at c92aedf9. The offline command verifies sizes and SHA-256 before use. The conformance profile runs the local suite, including negative controls. Performance runs small correctness probes only. Native sources, tests and benchmarks must pass `xsht lint --runless`. The Go reference and Bun runs are development-only.

The CLI reads main.ts, lib.ts, ambient.d.ts and tsconfig.json. It supports one named relative import of an exported identity function, one number or string literal call assigned to a typed constant and one ambient print call. It expects the fixture's bundler/noLib config. Successful checks exit 0. Diagnostics exit 1 and unsupported syntax or invocation exits 2. Host failures use XSH's status. Emit prints one JSON object per module with code, digest and serialized v3 map. Bundle writes linked JS to stdout. No code runs during compilation. Only statement starts are mapped. General TS semantics, unrestricted package inputs and compatibility with arbitrary projects remain unqualified.

## Independent execution

Use the macOS arm64 interim Bun release and the Microsoft 7.1.2 package pinned at 715a8bf8 in an isolated fixture environment. The reference profile verifies both executable digests, denies network access, supplies a print host, runs both artifacts and compares diagnostics with `bun check --no-script` and `tsc --noEmit`. Each oracle gets [minimal global declarations](tests/globals.d.ts) to satisfy its noLib prerequisites. XTS loads the ambient function declaration and models the two primitive types directly.

```sh
curl -fsSL https://registry.npmjs.org/@typescript/typescript-darwin-arm64/-/typescript-darwin-arm64-7.1.2.tgz -o .work/tmp/tsc.tgz
printf '%s  %s\n' 2b7fe05be9042551561fe37c9e5e9056d2dd44682593e236246a99c45698e673 .work/tmp/tsc.tgz | sha256sum -c - &&
  tar -xzf .work/tmp/tsc.tgz -C .work/tmp package/lib
curl -fsSL https://github.com/oven-sh/bun/releases/download/bun-v1.5.0/bun-darwin-aarch64.zip -o .work/tmp/bun.zip
printf '%s  %s\n' f194c2c97c18cf3b1e55b5be86bcc6f31d8fb614e196da266986df44027e6e67 .work/tmp/bun.zip | sha256sum -c - &&
  unzip -qo .work/tmp/bun.zip -d .work/tmp
xsh "$bin/buildlib/buildlib.xsh" check reference --json
```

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

The kernel prints nodes, resolved aliases, inferences, union alternatives visited, recursive pair visits, cache misses, hits, diagnostic count and ordered checksum. Run `timeout 120 xsh bench/workload.xsh -- resolve 1000` for a module ring, then 10000. Use `intern` with 100000 and 1000000 to build and verify a symbol map and node handles. Use `frontend` with 1, 10 and 100 for aggregate MiB of repeated fixture parsing and source-map emission. Stop on timeout or memory pressure. These are separate workloads. For the map boundary control, compare `xsh bench/map-call.xsh -- 10000 local` with `xsh bench/map-call.xsh -- 10000 call`. To distinguish preparation, set XSH_PREPARED_CACHE_RECEIPT to an absolute writable file and run the project check once with XSH_PREPARED_CACHE=off and twice with an initially empty absolute cache directory. Verify the disabled, miss and hit receipts.
