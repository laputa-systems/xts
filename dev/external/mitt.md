# mitt syntax coverage

This fixture contains `src/index.ts` and the MIT `LICENSE` from
[mitt 3.0.1](https://github.com/developit/mitt/tree/b240473b5707857ba2c6a8e6d707c28d1e39da49),
commit `b240473b5707857ba2c6a8e6d707c28d1e39da49`. The codeload archive
has SHA-256 `5bfb7ae1c8674759d31684141a37e64914ac024b441dccda76775fc236039ced`.
Source, license, package.json, tsconfig.json and the two upstream test files are
byte-for-byte copies; tooling and packaging are excluded. The fixture is
executed only by the [upstream tests harness](README.md#mitt-upstream-tests).

Run `XSH_MODULE_PATH=. xsh dev/external/mitt.xsh -- TSC` with a pinned
Microsoft 7.1.2 compiler and network denied. The project retains upstream
strictness, skipLibCheck and esModuleInterop. Its fixed source-only scope
uses ES2015 libraries, ESNext modules, bundler resolution and no ambient
packages; it excludes upstream tests and does not claim the upstream build
configuration was reproduced. The probe checks source and license hashes,
requires exactly one source file, records parser diagnostics and compares them
to the baseline. An unchanged unsupported result is a passing baseline, not
semantic, bundling or runtime parity. Microsoft checking may be omitted and
is reported as skipped when the compiler argument is absent.

XTS parses and emits the whole file: eight statements, no diagnostics, and a
611-byte emit with one statement-level mapping segment per line. The default
export's object methods `on`, `off` and `emit` carry their own type
parameters. `dev/external/runtime.xsh` runs the original and the emit under
Bun and requires identical output.
