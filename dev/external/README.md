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
