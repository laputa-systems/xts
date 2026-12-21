# Tinyspy coverage

[The npm 3.0.2 release](https://registry.npmjs.org/tinyspy/3.0.2) identifies
[commit 2650a4a2](https://github.com/tinylibs/tinyspy/tree/2650a4a2cc68e68c245f82da1fcb6351f4f8fe6c).
The [source archive](https://codeload.github.com/tinylibs/tinyspy/tar.gz/2650a4a2cc68e68c245f82da1fcb6351f4f8fe6c)
has SHA-256 `7ea90397929743f20de2f8432075078a1e4df09ab14a2a9dc574ed0b55b71438`.
The [fixture](../../tests/external/tinyspy) preserves all seven src files,
AUTHORS and the MIT LICENCE byte for byte. It excludes packaging, tests and
tooling. No installation or execution of Tinyspy is needed.

From the checkout root with the [pinned tools](../../README.md) on PATH,
run the offline parser probe. On macOS arm64 the second invocation adds
the Microsoft 7.1.2 checker using the README's verified package.

```sh
export XSH_MODULE_PATH=.
xsht check dev/external/tinyspy.xsh
xsh dev/external/tinyspy.xsh
(ulimit -t 15 && sandbox-exec -p '(version 1)(allow default)(deny network*)' xsh dev/external/tinyspy.xsh -- .work/tmp/package/lib/tsc)
```

[The project](../../tests/external/tsconfig.json) retains upstream strict
checking, unchecked-index checks and ESNext target. It uses bundler resolution
and ESNext modules for extensionless imports, omits legacy baseUrl, excludes
ambient packages and disables emit. Microsoft reports no diagnostics.
The [baseline](../../tests/external/baseline.jsonl) records observed XTS
coverage, including source hashes and half-open UTF-8 byte spans. A change
requires inspecting the rows and rechecking Microsoft before updating them.
An unchanged baseline passes even with unsupported files. Parsing stops at
the first unsupported construct per file. This probe cannot qualify native
checking or bundling.

The phase probe times scanning, parsing including scanning, and printing.
It checks token counts for all seven sources, the parser baseline and
the exact JavaScript and mappings for the five complete sources.
On Apple silicon, the second command runs the five exports of `utils.ts`
and the emitted JavaScript in separate directories under interim Bun 1.5.0.

```sh
xsh bench/tinyspy.xsh
(ulimit -t 15 && sandbox-exec -p '(version 1)(allow default)(deny network*)' xsh dev/external/tinyspy-utils.xsh -- .work/tmp/bun-darwin-aarch64/bun)
```

# tsrs declaration syntax inventory

`tsrs-declarations.tsv` freezes all 69 `.d.ts` files under `testdata` in
tsrs commit `6afe14935b68a2d61e71cbeb7307605a4590d003`, including hidden
and package fixture paths. Paths are relative to the tsrs root and each row
contains a SHA-256 digest. The codeload source archive used to freeze the
inventory has SHA-256
`bd53fe20dea37ca0b59ece6348de33921c17b8d05d4801b18f77ee9de62e197c`.

Run `XSH_MODULE_PATH=. xsh dev/external/tsrs-declarations.xsh -- "$TSRS_SRC"`
with that source tree. The probe validates the pinned inventory and every
file before reporting the full denominator. For accepted files it appends
an invalid trailing token and requires a diagnostic and no partial output.
This control catches a parser that stops before the end; it does not prove
every syntax node is represented correctly. Unsupported files are counted,
and the result measures syntax acceptance only, not semantic or oracle
correctness.
