# Stuff snapshot provenance

This directory pins the current Stuff TypeScript build inputs for the offline
differential in [dev/external/stuff-current.xsh](../../../dev/external/stuff-current.xsh).

- Repository: `https://github.com/laputa-systems/stuff`
- Revision: `806c47a641a52d3c086ab6e3023a9f4dc46ded0a`
- Copied sources: `crates/stuff-worker` (TypeScript sources, `src/globals.d.ts`,
  `tsconfig.json`, `package.json`, `vendor/stats-producer`, `test/fixtures.mjs`)
  and `crates/stuff-catalog/web` (including `minisearch`).
- Copied test fixture: `tests/fixtures/oci/layout`.
- Extracted the same revision into a detached worktree at
  `.work/wt/xts34-wasm` in the Stuff checkout (`git worktree add --detach
  .work/wt/xts34-wasm 806c47a641a52d3c086ab6e3023a9f4dc46ded0a`), then ran the
  documented `crates/stuff-worker/scripts/build-wasm.sh` there. The worktree was
  retired after copying the four generated files:
  - Toolchain: `nightly-2026-11-09-x86_64-unknown-linux-musl` (`cargo
    1.102.0-nightly (c07ac2c4d 2026-11-06)`, `rustc 1.102.0-nightly (5b7b37aef
    2026-11-08)`) with the `wasm32-unknown-unknown` target, `wasm-bindgen
    0.2.131`, `wasm-opt` 129 from Binaryen 129-r1, and
    `CARGO_BUILD_RUSTC_WRAPPER=` in the environment.
  - Command (from `crates/stuff-worker`):
    `sh scripts/build-wasm.sh` (which runs `cargo build --target
    wasm32-unknown-unknown --profile wasm-release -p stuff-worker`,
    `wasm-bindgen --target web --out-dir build/wasm
    ../../target/wasm32-unknown-unknown/wasm-release/stuff_worker.wasm`,
    `wasm-opt -O3 --strip-debug --strip-producers
    build/wasm/stuff_worker_bg.wasm -o build/wasm/stuff_worker_bg.opt.wasm`,
    and `mv` to `build/wasm/stuff_worker_bg.wasm`).
  - Generated file SHA-256s:
    - `stuff_worker.d.ts` `7f795925dd1ade7f5a69c10bcb24f4d90ef0454bd2d58b0b726dedb7fed85ae0`
    - `stuff_worker.js` `ba66ac1e473d6f35288675aaac63b55751460717cc70c7599292d1ae141b1403`
    - `stuff_worker_bg.wasm.d.ts` `653fa74fee0c6390b174f6118a7f3239fa7551ee89dac161a3e5d31dc6da875a`
    - `stuff_worker_bg.wasm` `91b28e23417e0f7c21eddc0f165fac9e87dd4490ec3ced7cf0e9bb18e22c27f1`
- License and notice files are Stuff's [LICENSE](LICENSE) and [NOTICE](NOTICE);
  `minisearch` keeps its own [notice](crates/stuff-catalog/web/minisearch/NOTICE.md)
  and [license](crates/stuff-catalog/web/minisearch/LICENSE.txt).

The snapshot is read-only input. Never edit the Stuff checkout or these files
to make a comparison pass.
