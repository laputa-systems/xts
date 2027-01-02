# Stuff snapshot provenance

This directory pins the current Stuff TypeScript build inputs for the offline
differential in [dev/external/stuff-current.xsh](../../../dev/external/stuff-current.xsh).

- Repository: `https://github.com/laputa-systems/stuff`
- Revision: `806c47a641a52d3c086ab6e3023a9f4dc46ded0a`
- Copied sources: `crates/stuff-worker` (TypeScript sources, `src/globals.d.ts`,
  `tsconfig.json`, `package.json`, `vendor/stats-producer`, `test/fixtures.mjs`)
  and `crates/stuff-catalog/web` (including `minisearch`).
- Copied test fixture: `tests/fixtures/oci/layout`.
- Copied generated Worker bindings and module from
  `crates/stuff-worker/build/wasm` (untracked in Stuff):
  - `stuff_worker.d.ts` `7f795925dd1ade7f5a69c10bcb24f4d90ef0454bd2d58b0b726dedb7fed85ae0`
  - `stuff_worker.js` `9fd9c45a33bde63731cc6637fb596127074a895ea53a34d8a64ad38fec260865`
  - `stuff_worker_bg.wasm.d.ts` `653fa74fee0c6390b174f6118a7f3239fa7551ee89dac161a3e5d31dc6da875a`
  - `stuff_worker_bg.wasm` `d0cf05486cd9fdf57e9f5fd398ae3c1d2709a46fb8a8043a272a0498b59b660a`
- License and notice files are Stuff's `LICENSE` and `NOTICE`; `minisearch`
  keeps its own notices and license.

The snapshot is read-only input. Never edit the Stuff checkout or these files
to make a comparison pass.
