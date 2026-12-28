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
the first unsupported construct per file. All seven files now parse with no
diagnostics. This probe cannot qualify native checking or bundling.

The phase probe times scanning, parsing including scanning, and printing.
It checks token counts for all seven sources, the parser baseline and
the exact JavaScript and mappings for all seven sources.
On Apple silicon, the second command runs the five exports of `utils.ts`
and the emitted JavaScript in separate directories under interim Bun 1.5.0.
The third command checks each source against its recorded SHA-256, then runs a
probe against all seven Tinyspy sources, the mitt source, the operator and
loop fixtures, an import-elision fixture whose type-only imports are shadowed
by hoisted vars (the emitted module must link), a labels fixture, a classes fixture, a spreading fixture, a numeric literals fixture, a module-level statements fixture (default and namespace imports of Node built-ins, local exports, `export default`, expression statements and a directive), an async fixture (async functions, arrows and methods, `await`, `for await` and top-level await, awaiting timers from Node), a call type arguments fixture (generic calls, optional calls, instantiation expressions and the `<` comparison ambiguity), a regular expression fixture (flags, classes holding a slash, named groups, lookbehind, property escapes, and division against regex position), a type members fixture (interfaces with readonly, optional, method, accessor and index signature members, `extends` lists, `typeof` and `unique symbol` types, all erased from the emit), a generic arrows fixture (generic, constrained, defaulted, `const` and async arrows, composed and called), a quoted keys fixture (quoted, numeric and computed keys, methods and async methods with such keys, spread mixed in, and key order), a constructions fixture (`new` through member, indexed, called and nested callees, with and without arguments, and block-body arrows as object property values), an ambient fixture (erased `declare let`, `declare var`, `declare const`, `export declare` and `declare global` declarations over runtime globals, with two JSON modules imported through `with { type: "json" }` attributes), a type-only imports fixture (a module of interfaces over imported names that must erase to `export {};`, re-exported from a value module), a scripts fixture (two files with no import or export, one with a shebang line and one that opens with a `'use strict'` directive, imported for their effects on `globalThis`, run under Node as well), a re-exports fixture (a barrel module that re-exports an interface, a type alias and a class and a constant from a sibling through `export { name }`, `export { name } from` and `export *`, emitted with the project's sibling sources, so the type re-exports must be erased for the run to link; its Bun-runnable source twin under `reexports/twin` uses `export type` for the same names and Node is not run on it, because Node cannot resolve its extensionless siblings), a forms fixture (generators and async generators, tagged templates, private names, static blocks, abstract classes, overloads, destructuring assignment and keys, comma sequences, array holes, `satisfies`, `import.meta` and `import()`), a lowered fixture (enums, parameter properties, decorators, `using` and `await using`, under Bun only, because Node strips types and cannot lower them), the switch and optional-chain fixture and the multi-line template fixture (the same functions with LF and CRLF line endings), as
TypeScript and as XTS-emitted JavaScript, and requires identical output equal
to the committed `runtime/*.expected` files. It also rejects a deliberately
corrupted mitt, operator-fixture and switch-fixture emit, and decodes every source map, one segment per generated
line, with an independent checker that has negative controls. Run it with a CPU
limit and, where available, a network-denying sandbox. It accepts the pinned
darwin-arm64 Bun or Bun 1.5.0 linux-x64-musl (zip SHA-256
`f8fbc2b0bdb495733e70306a627e4ea86d82ae6d4193b7f0a1c941a7c33f7d71`, listed in
the release `SHASUMS256.txt` beside the pinned darwin zip; executable SHA-256
`f3566d9efae4ec00f41bf7d827fb062b160d25ae25200d47ecd5ec0beaabb916`).
An optional second argument is a Node 26 executable: the switch and optional-chain fixture, whose sources need no import elision, then also runs as TypeScript source and as emitted JavaScript under Node and must print the same output. A fixture may name a `reference` directory: the TypeScript source run then uses those twin files, for sources such as the barrel that Bun cannot run until its type re-exports are erased, and the emitted run must still print the same output.
`bench/external.xsh` prints per-file scan, parse and emit times as JSON for
any list of files.

```sh
xsh bench/tinyspy.xsh
(ulimit -t 15 && sandbox-exec -p '(version 1)(allow default)(deny network*)' xsh dev/external/tinyspy-utils.xsh -- .work/tmp/bun-darwin-aarch64/bun)
(ulimit -t 60 && sandbox-exec -p '(version 1)(allow default)(deny network*)' xsh dev/external/runtime.xsh -- .work/tmp/bun-darwin-aarch64/bun)
(ulimit -t 60 && xsh dev/external/runtime.xsh -- "$BUN" "$NODE")
xsh bench/external.xsh -- tests/external/mitt/src/index.ts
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

# mitt upstream tests

[mitt 3.0.1](https://github.com/developit/mitt/tree/b240473b5707857ba2c6a8e6d707c28d1e39da49) is the first library taken through checking, transpile, bundle and test execution. [tests/external/mitt](../../tests/external/mitt) holds its `src/index.ts`, `test/index_test.ts`, `test/test-types-compilation.ts`, `package.json`, `tsconfig.json` and LICENSE byte for byte; the harness checks each SHA-256.

```sh
mkdir -p .work/tmp/mitt-deps
cp dev/external/mitt-upstream/package.json dev/external/mitt-upstream/bun.lock .work/tmp/mitt-deps/
(cd .work/tmp/mitt-deps && "$BUN" install --frozen-lockfile)
(ulimit -t 120 && xsh dev/external/mitt-upstream.xsh -- "$BUN" "$NODE" .work/tmp/mitt-deps)
```

The harness runs `xts config` on the unmodified tsconfig.json and requires tsc 7.1.2's one diagnostic ([tsconfig.expected](mitt-upstream/tsconfig.expected)). It then bundles `src/index.ts` to `dist/mitt.mjs` with `xts bundle-library`, transpiles `test/index_test.ts` with `xts transpile`, requires that their tokens (layout and comments aside) equal tsc 7.1.2's emit of the same files, recorded under [tsc-emit](mitt-upstream/tsc-emit) with its digests, and runs the 19 mocha tests of the emitted test under Node (mocha 11.7.5, through [hook.mjs](mitt-upstream/hook.mjs)) and Bun (`bun test`). Three corrupted bundles (`handlers.push` to `handlers.unshift`, the wildcard lookup emptied, and the first handler not stored) must each fail them on both. The Opus reviewer could not run the Bun half; Bun 1.5.0 ran only in the XTS worker's tools. Checking the project and `test-types-compilation.ts` is blocked on the bulk checker ([XTS-18](../../TODO.md)): in a derived project (bundler resolution, strict, `--types mocha`, the declaration file tsc writes for `src` as the root `index.d.ts`) tsc 7.1.2 reports no diagnostics, and 10 when the `@ts-expect-error` lines are removed.

# mitt type-check qualification

[mitt-types.xsh](mitt-types.xsh) qualifies the native checker on mitt's type-level tests (`test/test-types-compilation.ts`, 10 `@ts-expect-error` negative controls) against Microsoft tsc 7.1.2. It checks the five fixture SHA-256s under [tests/external/mitt](../../tests/external/mitt) (`src/index.ts`, `test/test-types-compilation.ts`, `package.json`, `tsconfig.json`, `LICENSE`) and the checker binary's SHA-256 (`e3da09cd5f0df936cc6d15af4ec891be4cddcfe1787d4657afd576847cf45d29` darwin-arm64 or `0adaee78a80a98212ef25e0d85ebcb73ab94e18384decb7a57a79608006d2502` linux-x64) and `--version` before running anything; a hash, digest or argument mismatch exits 2.

```sh
(ulimit -t 60 && sandbox-exec -p '(version 1)(allow default)(deny network*)' xsh dev/external/mitt-types.xsh -- .work/tmp/climb/package/lib/tsc)
```

The tsc oracle runs first and must self-check. The harness copies the unmodified bytes into a scratch project under `.work/tmp`, emits a root `index.d.ts` from `src/index.ts` (`tsc src/index.ts --ignoreConfig --declaration --emitDeclarationOnly --strict --skipLibCheck --esModuleInterop --moduleResolution bundler --module esnext --target es2015 --outDir .`, SHA-256 `b55d63cfd2ba5cc013980284fe155690573fe48511bf33ea07acd71280736478`), writes a derived `tsconfig.json` (`target: es2015`, `module: esnext`, `moduleResolution: bundler`, `strict`, `skipLibCheck`, `esModuleInterop`, `types: []`, `noEmit`, `files: ["src/index.ts", "test/test-types-compilation.ts"]`) and requires:

- clean: exit 0 and no output;
- blanked markers (`// @ts-expect-error` replaced by `//`, all 10): exit 2 and exactly 10 diagnostics in `test/test-types-compilation.ts` — TS2769 at (27,20), (32,20), (38,13), (46,21), (51,21), (57,14) and TS2345 at (65,28), (69,15), (71,22), (77,22);
- unused-marker control (line 27 `barHandler` changed to `fooHandler`, marker kept): exit 2 and TS2578 at (26,2), the marker's line;
- single-marker-removed control (only the first marker blanked): exit 2 and TS2769 at (27,20).

Any oracle or control mismatch exits 1.

The XTS side builds a scratch check project from the unmodified test bytes as `main.ts` with `src/index.ts`, a `{"moduleResolution":"bundler","target":"esnext"}` `tsconfig.json` and an ambient `declare function print(x: number): void;`. It points `XTS_LIB_DIR` at the lib directory beside TSC (`dirname(TSC)`), requires that directory's esnext declaration closure to hold 100 files and records its SHA-256 over sorted `name:sha256` lines in the receipt, so both the CLI and `program.directory` load the same declarations tsc uses. It points `XTS_LIB_DIR` at the lib directory beside TSC (`dirname(TSC)`), requires that directory's esnext declaration closure to hold 100 files and records its SHA-256 over sorted `name:sha256` lines in the receipt, so both the CLI and `program.directory` load the same declarations tsc uses. Both reuse the closure's scanned global-name environment artifact instead of rescanning on each run: `XTS_ENV_CACHE` names the cache directory, and when it is unset the harness uses `.work/tmp/envcache`. The receipt's `env_cache` entry records the directory, the closure key, the artifact path and whether the artifact was already warm before the run; artifacts are keyed by the closure's file names and contents, so another library directory or a changed lib file misses and rescans, and deleting the directory forces a rescan. It runs both `xsh src/xts.xsh check <dir>` (its exit code and printed codes must agree) and the in-process `program.directory(root, .Check)` with `locations.locate` rendering `path(line,col): error CODE: message`, and compares the clean, blanked, unused-marker and single-marker-removed projects against the tsc oracle positions and codes. A diagnostic in the Unsupported category is reported as `blocked: XTS check unsupported at <file>:<line>:<col>` and exits 1. On this checkout the checker links `src/index.ts` through the default import `import mitt from '..'`, accepts its union (`EventType`), function type (`Handler<T = unknown>`) and keyed (`WildcardHandler`, `EventHandlerList`, `WildCardEventHandlerList`, `EventHandlerMap`) aliases and its generic `Emitter<Events>` interface, its default-exported `mitt<Events>(all?: EventHandlerMap<Events>): Emitter<Events>` function (signature and body checked structurally), and its entry generic call `const emitter = mitt<{...}>()` (type arguments checked against the `Record<EventType, unknown>` constraint), its entry handler arrow declarations, and entry blocks of method calls on the `Emitter` instance (overload resolution over the interface's generic `on`, `off` and `emit` signatures with TS2769 and TS2345 diagnostics at tsc's positions, plus TS2344 constraints, TS2558 type-argument count and TS2554 argument count), so the clean project reports no diagnostics and the blanked, unused-marker and single-marker-removed controls match the oracle with no unsupported diagnostic.

Every run prints a receipt JSON line plus a short summary: the git HEAD and SHA-256 of each dirty tracked path, every input SHA-256, the derived `index.d.ts` and `tsconfig.json` hashes, the tsc path, version and SHA-256, the lib closure (directory, target, file count and digest), the lib closure (directory, target, file count and digest), the oracle counts (clean 0, blanked 10 = TS2769 ×6 and TS2345 ×4, unused-marker 1, single-marker 1), the XTS CLI exit code, diagnostic count and first diagnostic, and the verdict. Exit 0 means qualified: all oracle and control expectations and all four XTS projects match tsc with no unsupported diagnostic; 1 a qualification failure (including blocked); 2 a usage, input or hash mismatch; 3 an unexpected error.

Negative control on the harness itself: `xsh dev/external/mitt-types.xsh -- TSC --tamper` replaces the first expected blanked-marker code (TS2769 at 27,20) with TS2345 and must exit 1 at the oracle comparison with `oracle mismatch: blanked markers give 10 diagnostics: ...`, which shows the expectation check can fail.

# Tinyspy upstream tests

[Tinyspy 3.0.2](https://github.com/tinylibs/tinyspy/tree/2650a4a2cc68e68c245f82da1fcb6351f4f8fe6c) is the second library taken through the ladder. [tests/external/tinyspy](../../tests/external/tinyspy) holds its seven `src` files, `test/class.test.ts`, `test/index.test.ts`, `test/mod/mod.test.ts`, `test/mod/mod.ts`, `test/mod/other.ts`, `package.json`, `tsconfig.json`, LICENCE and AUTHORS byte for byte; the harness checks each SHA-256. The tests use vitest 1.6.1 and happy-dom 14.12.3, locked in [bun.lock](tinyspy-upstream/bun.lock).

```sh
mkdir -p .work/tmp/tinyspy-deps
cp dev/external/tinyspy-upstream/package.json dev/external/tinyspy-upstream/bun.lock .work/tmp/tinyspy-deps/
(cd .work/tmp/tinyspy-deps && "$BUN" install --frozen-lockfile)
(ulimit -t 300 && xsh dev/external/tinyspy-upstream.xsh -- "$BUN" "$NODE" .work/tmp/tinyspy-deps)
```

The harness runs `xts config` on the unmodified tsconfig.json and requires tsc 7.1.2's three lines ([tsconfig.expected](tinyspy-upstream/tsconfig.expected)): TS5108 for `moduleResolution: node` and TS5102 for `baseUrl` with its `paths` suggestion. It transpiles the twelve `.ts` files with `xts transpile` and requires that their tokens (layout, comments and the `.js` suffix XTS adds to a relative specifier aside) equal tsc 7.1.2's emit of the same files, recorded under [tsc-emit](tinyspy-upstream/tsc-emit) with its digests. It then runs the 40 tests (one more is a todo) of the three test files against the XTS emit under Node (vitest 1.6.1 with `--no-isolate`) and Bun (`bun test`, which runs the `vitest` imports as `bun:test`). Four corrupted emits (the call count incremented twice, the call arguments not stored, the accessor descriptor value replaced and the `typeof` check negated) must each fail them on both. `xts bundle-library` of `src/index.ts` must then link the entry and its six local modules into one module (the entry only re-exports them) that exports the same names as the emitted `src/index.js`, and the same 40 tests must pass against that bundle, placed as the only `src` file beside the emitted tests, under both runtimes. Three corrupted bundles (the call count, the call arguments and the `typeof` check, as above) and one with `restoreAll` dropped from the export clause must each fail them on both. The linker scope-hoists the modules in dependency order, renames no source text, wraps modules whose top-level names clash ([shared names](#stuff-catalog-and-worker-bundles)) and fails closed (Unsupported) on an import cycle, a namespace binding, a changing binding it would have to copy, a top-level `await` or `for await` in a module other than the entry (sibling modules do not wait for it), and a package import in a module that follows a module whose body runs code (the bundle imports packages first; modules whose statements are all function, type or import and export declarations do not count as running code, and Tinyspy imports no package) ([linking tests](../../tests/linking.xsh)). After the tests the runner emits and bundles a three-module fixture with a package import, a live binding, an aliased export and module side effects, and requires that both print and export the same under Node.

The tsconfig.json include is `src/**/*` and `tests/**/*`, and the tests live in `test/`, so upstream's own project never checks them. tsc 7.1.2 reports no diagnostics for `src` in a derived project (bundler resolution, strict, `--esModuleInterop`, `--noUncheckedIndexedAccess`) and 23 for `test/` under the same options (TS7009, TS2683, TS2532, TS2322 and others); checking stays with the bulk checker ([XTS-18](../../TODO.md)). The `../src` specifiers of the tests keep their written form under the pending specifier decision ([XTS-20](../../TODO.md)).

# Tinyspy type-check qualification

[tinyspy-types.xsh](tinyspy-types.xsh) qualifies the native checker on Tinyspy's type-level tests against Microsoft tsc 7.1.2. It checks the sixteen fixture SHA-256s under [tests/external/tinyspy](../../tests/external/tinyspy) and the checker binary's SHA-256 (`e3da09cd5f0df936cc6d15af4ec891be4cddcfe1787d4657afd576847cf45d29` darwin-arm64 or `0adaee78a80a98212ef25e0d85ebcb73ab94e18384decb7a57a79608006d2502` linux-x64) and `--version` before running anything; a hash, digest or argument mismatch exits 2.

```sh
(ulimit -t 60 && sandbox-exec -p '(version 1)(allow default)(deny network*)' xsh dev/external/tinyspy-types.xsh -- .work/tmp/climb/package/lib/tsc)
```

The tests import `vitest` and `happy-dom`, which the fixture does not ship, so the derived project writes `stubs.d.ts` with ambient module declarations for both (`test` including `todo`, `describe`, `expect(actual: unknown)` so its argument is checked, and a `Window` with a `document` property). The derived `tsconfig.json` sets target `esnext`, module `esnext`, `moduleResolution: bundler`, `strict` with `noImplicitAny`, `noImplicitThis`, `useUnknownInCatchVariables` and `noUncheckedIndexedAccess` off, `skipLibCheck`, `esModuleInterop`, `noEmit` and `types: []` over the twelve fixture sources plus `stubs.d.ts`. The four off flags are what upstream's untouched test files fail: a strict probe with `strict` and `noUncheckedIndexedAccess` on must report exactly 23 diagnostics (5 TS7009, 9 TS2683, 7 TS2532, 1 TS2322, 1 TS18046), matching the upstream harness note, which anchors why the oracle relaxes them while the markers keep guarding real errors.

The tsc oracle requires:

- clean: exit 0 and no output;
- blanked `@ts-expect-error` markers (all 3 replaced by `//`): exit 2 and exactly 3 diagnostics, TS2339 at `test/index.test.ts` (14,16), (20,22) and (22,13) (`_isMockFunction` is not a public property);
- unused-marker control (the first call's `spy()._isMockFunction` changed to `spy().called`, marker kept): exit 2 and TS2578 at (13,3), the marker's line;
- single-marker-removed control (only the first marker blanked): exit 2 and TS2339 at (14,16);
- ignores-removed control (all 5 `// @ts-ignore` directives replaced by `//`): exit 2 and exactly 4 diagnostics — TS2345 at (317,9), TS2554 at (322,5), TS2554 at (327,5) and TS2769 at (332,15); the directive before `test('asserts', ...)` is inert because tsc does not report an unused `@ts-ignore`.

Any oracle or control mismatch exits 1.

The XTS side builds a scratch check project from the unmodified test bytes as `main.ts` with the seven `src` files, a `{"moduleResolution":"bundler","target":"esnext"}` `tsconfig.json`, an ambient `declare function print(x: number): void;` and the same `stubs.d.ts` ambient module declarations. It points `XTS_LIB_DIR` at the lib directory beside TSC (`dirname(TSC)`), requires that directory's esnext declaration closure to hold 100 files and records its SHA-256 over sorted `name:sha256` lines in the receipt, so both the CLI and `program.directory` load the same declarations tsc uses. Both reuse the closure's scanned global-name environment artifact instead of rescanning on each run: `XTS_ENV_CACHE` names the cache directory, and when it is unset the harness uses `.work/tmp/envcache`. The receipt's `env_cache` entry records the directory, the closure key, the artifact path and whether the artifact was already warm before the run; artifacts are keyed by the closure's file names and contents, so another library directory or a changed lib file misses and rescans, and deleting the directory forces a rescan. It runs both `xsh src/xts.xsh check <dir>` (its exit code and printed codes must agree) and the in-process `program.directory(root, .Check)` with `locations.locate` rendering `path(line,col): error CODE: message`, and compares the clean, blanked, unused-marker, single-marker-removed and ignores-removed projects against the tsc oracle positions and codes. XTS check reads every root `.d.ts` of a project whose configuration lists no roots and resolves a bare specifier that matches an ambient module declaration to that module's exports, so `vitest` and `happy-dom` bind their imported names. A linked library module's `export * from` and named `export { ... } from` re-exports resolve through the modules they name to the target's exported bindings, and its exported declarations are checked: interface members (computed names, `this` and derived bases), type aliases, variables and arrow lets, functions and overloads, and classes validate their annotations and bodies over the module's own names. A diagnostic's file is named through `ResultSet.sources`, so a non-entry diagnostic is located in its own source text. Exported declarations in a linked library module are checked: variables and arrow lets, functions, procedures and overload sets, classes, interfaces (computed names, `this`, derived bases), type aliases (mapped types, intersections, tuples, conditional types with `infer`, type predicates and assertion signatures, and the standard utility types `Required`, `Partial`, `Readonly`, `Pick`, `Omit`, `Exclude`, ...), object type literals in parameter annotations, `as const`, `try`/`catch`/`finally`, `new.target`, standard ECMAScript globals, and type names imported from other linked modules (including type-only imports) or named from the standard library. All seven `src` modules of the fixture now check without an unsupported diagnostic. In the entry test file, declarations and arrow factories bind and check (`const ok = resultFactory('ok')`), expression statements call the `vitest` ambient callables (`test(...)`, `test.todo(...)`, `describe(...)`, `expect(...)`, `expect.fail(...)`) with type arguments, arity, argument types and named members checked, and an arrow body passed to an ambient callable checks its statements (expression statements, `const`/`let` declarations and reassignment with literal widening, object literals with method members, member calls, returns and throws). Entry calls to overloaded library functions resolve the overload set: type arguments are inferred from the argument types, constraints over the mapped `Methods`/`Getters`/`Constructors<Required<T>>` aliases are evaluated and the conditional `infer` result type is substituted, with tsc's TS2554 and TS2769 diagnostics when no overload applies. Top-level arrow handlers are callable inside test bodies, a constructed `Error` carries its string `name`, `message` and `stack` members, object literal getters and setters infer the property type from the getter's returned expression (or the setter's parameter), object literal methods infer their result from the body, `this` in an object literal accessor or method is the members built so far, an `as` assertion keeps a comparable asserted type, and the modeled `Object` global resolves its static members (`create`, `setPrototypeOf`, `getPrototypeOf`, `getOwnPropertyDescriptor`, `defineProperty`) through the declaration environment, while an overload call whose type argument is inferred as `any` satisfies its constraints with the conditional result bound to unknown. XTS is qualified at `verdict: qualified` with exit 0: the clean case reports 0 diagnostics with CLI exit 0, the blanked case 3 TS2339 diagnostics, the unused-marker case TS2578 at 13:3, the single-marker-removed case TS2339 at 14:16 and the ignores-removed case 4 diagnostics (TS2345, TS2554 x2, TS2769), matching Microsoft 7.1.2 for every case. Entry bodies model local class declarations (fields with widened initializers or written annotations, methods and accessors with `this` bound to the instance, constructor parameters and `new`), async object literal methods, `await`, `new Promise` executors and promise members, indexed and optional access, `try`/`catch` with a catch binding typed `any` and built-in error annotations, function declarations and arrows inferring their results, apparent function members (`name`, `length`, `bind`, `call`, `apply`, `toString`) on callable values and callable interface instances, the `Symbol` global, opaque computed-key object literals, imported ambient class construction and generic named-type assignability. A diagnostic in the Unsupported category is reported as `blocked: XTS check unsupported at <file>:<line>:<col>`. The cached environment and declarations artifacts only accelerate checking: a warm hit, a cache miss and cache-disabled execution resolve the same declarations and must produce identical diagnostics, which `tests/environment_cache.xsh` enforces.

Every run prints a receipt JSON line plus a short summary: the git HEAD and SHA-256 of each dirty tracked path, every input SHA-256, the derived `tsconfig.json`, `strict.tsconfig.json` and `stubs.d.ts` hashes, the tsc path, version and SHA-256, the lib closure (directory, target, file count and digest), the lib closure (directory, target, file count and digest), the oracle counts (clean 0, blanked 3 = TS2339 x3, unused-marker 1, single-marker 1, ignores-removed 4, strict probe 23 and its code counts), the XTS CLI exit code, diagnostic count and first diagnostic, and the verdict. Exit 0 means qualified: all oracle and control expectations and all five XTS projects match tsc with no unsupported diagnostic; 1 a qualification failure (including blocked); 2 a usage, input or hash mismatch; 3 an unexpected error.

Negative control on the harness itself: `xsh dev/external/tinyspy-types.xsh -- TSC --tamper` replaces the first expected blanked-marker code (TS2339 at 14,16) with TS2345 and must exit 1 at the oracle comparison with `oracle mismatch: blanked markers give 3 diagnostics: ...`, which shows the expectation check can fail.

# Stuff Worker type-check qualification

[stuff-types.xsh](stuff-types.xsh) qualifies the native checker on the Stuff 3.0.2 Worker project (`crates/stuff-worker`) against Microsoft tsc 7.1.2. It checks the nineteen fixture SHA-256s under [tests/external/stuff](../../tests/external/stuff) and the checker binary's SHA-256 (`e3da09cd5f0df936cc6d15af4ec891be4cddcfe1787d4657afd576847cf45d29` darwin-arm64 or `0adaee78a80a98212ef25e0d85ebcb73ab94e18384decb7a57a79608006d2502` linux-x64) and `--version` before running anything; a hash, digest or argument mismatch exits 2. The fixture is pinned to stuff revision `43c9b4a25fcca0cb055d3e087ea59b0b1b2a8278`: `entry.ts`, `tsconfig.json`, the six `src` TypeScript modules, `src/globals.d.ts` (the ambient `*.wasm` module declares `WebAssembly.Module`) and `vendor/stats-producer` are that revision's bytes, and the three generated `build/wasm` bindings (`stuff_worker.d.ts`, `stuff_worker.js`, `stuff_worker_bg.wasm.d.ts`), which git does not track, are the gate snapshot's bytes; the harness records all of them and the source revision in the receipt.

```sh
(ulimit -t 600 && xsh dev/external/stuff-types.xsh -- .work/tmp/climb/package/lib/tsc)
```

The Worker's tsconfig selects target ES2022 with lib ES2022, DOM and DOM.Iterable, so the harness loads that union's reference closure from the lib directory beside TSC (`dirname(TSC)`), requires it to hold 59 files, records the SHA-256 over sorted `name:sha256` lines, and points `XTS_LIB_DIR` at the directory. Upstream's options are kept for the tsc oracle, with `noEmit: true` and explicit `files` (`entry.ts`, `src/globals.d.ts`, `build/wasm/stuff_worker.d.ts`, `build/wasm/stuff_worker_bg.wasm.d.ts`) in place of the `include`; tsc 7.1.2 reports no diagnostics for the pristine project under them.

The tsc oracle requires:

- clean: exit 0 and no output;
- entry-control (an intentional `export const stuffTypeControl: number = "x";` appended to `entry.ts`): exit 2 and exactly one diagnostic, TS2322 at `entry.ts` (1179,14);
- module-control (an intentional `export const stuffModuleControl: number = "y";` appended to `src/coordinator.ts`): exit 2 and exactly one diagnostic, TS2322 at `src/coordinator.ts` (416,14).

Any oracle or control mismatch exits 1. `--tamper` replaces the entry-control expected code (TS2322) with TS2345 and must exit 1 at the oracle guard.

The XTS side builds a scratch check project from the unmodified entry bytes as `main.ts` with `src/`, `build/wasm/` and `vendor/` at their real relative paths, a root `globals.d.ts` copy of `src/globals.d.ts` (the directory check reads root-level declarations only, so the ambient `*.wasm` module needs one at the root), an `ambient.d.ts` holding `declare function print(x: number): void;`, and a `{"moduleResolution":"bundler","target":"es2022","lib":["ES2022","DOM","DOM.Iterable"]}` `tsconfig.json`. It runs both `xsh src/xts.xsh check <dir>` (its exit code and printed codes must agree) and the in-process `program.directory(root, .Check)` with `locations.locate` rendering `path(line,col): error CODE: message`, and compares the clean, entry-control and module-control projects against the tsc oracle. A diagnostic in the Unsupported category is reported as `blocked: XTS check unsupported at <file>:<line>:<col>` with exit 1; a clean project that reports a diagnostic is reported as `blocked: XTS check reports CODE at <file>:<line>:<col>`; a clean and all-controls match is `verdict: qualified` with exit 0.

XTS is blocked at `main.ts:2:1` (`import type { ExecutionContext } from "./src/runtime-types.js";`, a type-only binding in the entry that `advance` refuses), reported as `blocked: XTS check unsupported at main.ts:2:1` with exit 1.

# Voxl web type-check qualification

[voxl-types.xsh](voxl-types.xsh) qualifies the native checker on Voxl's web TypeScript projects (`web/` at voxl `11102c1`, the page, worker and worklet tsconfigs) against Microsoft tsc 7.1.2. It reads the pinned sources from the sibling `../voxl` checkout (or `VOXL_DIR`), checks the twenty-four fixture SHA-256s (`web/src/**/*.ts` and `web/tsconfig*.json`) and the checker binary's SHA-256 (`e3da09cd5f0df936cc6d15af4ec891be4cddcfe1787d4657afd576847cf45d29` darwin-arm64 or `0adaee78a80a98212ef25e0d85ebcb73ab94e18384decb7a57a79608006d2502`), records the checkout's git revision in the receipt, and runs only when `tsc --version` prints 7.1.2.

```sh
(ulimit -t 600 && xsh dev/external/voxl-types.xsh -- .work/tmp/climb/package/lib/tsc)
```

The page selects lib ES2022, DOM and DOM.Iterable (59 declaration files, sha256 `e386a0cbffce5eba1f2c914635ebe65898a3f9061ca8dc01caf3cc5926019edc`); the worker and worklet select ES2022 and WebWorker (58 files, sha256 `b3ec77a13c2f901519906339d20853f6890394c386830a74b92eb9dd54c6b605`). Both closures are loaded from the lib directory beside TSC and recorded on the receipt. The copied web tree is run through each project's own tsconfig for the tsc oracle; the tsc oracle requires:

- clean: exit 0 and no output for all three projects;
- page control (an intentional `export const voxlTypeControl: number = "x";` appended to `src/client/app.ts`): exit 2 and exactly one diagnostic, TS2322 at `src/client/app.ts` (32,14);
- worker control (the same line appended to `src/worker.ts`): TS2322 at `src/worker.ts` (402,14);
- worklet control (the same line appended to `src/worklets/audio.ts`): TS2322 at `src/worklets/audio.ts` (67,14).

Any oracle or control mismatch exits 1. `--tamper` replaces the page control's expected code (TS2322) with TS2345 and must exit 1 at the oracle guard.

The XTS side builds one scratch check project per project as a copy of the web tree with a root `main.ts` importing the project's entry modules (`./src/client/main` for the page, `./src/worker` for the worker, `./src/worklets/audio` and `./src/worklets/mic` for the worklet), a root copy of the project's ambient declaration file (`dom-extra.d.ts` for the page, `worklet.d.ts` for the worklet), and a check `tsconfig.json` whose `files` are `main.ts` and those declaration roots with the project's lib. XTS must match tsc's diagnostics (path, line, column and code) and CLI exit on the clean and control projects.

Qualification (round 14): all three projects check clean against tsc 7.1.2 — the page, worker and worklet each report zero diagnostics on the clean tree and their control diagnostic at the appended line, with matching CLI exit codes. The baseline run at voxl `11102c1` blocked first at `src/client/clipboard.ts:5:1` (page) and `src/protocol.ts:7:1` (worker, worklet); the checker took `export const ... as const` in exported variable inference, hoisted local function declarations, empty named import lists, module-level expression and invocation statements in linked modules, and `switch` clauses in exported function bodies.

# Voxl web bundles

[voxl-web.xsh](voxl-web.xsh) takes the four bundles of voxl's web build (`client/main.ts`, `worker.ts`, `worklets/audio.ts`, `worklets/mic.ts`, the entries `build.rs` gives esbuild) through `xts bundle-library --iife` and requires that each leaves the same trace as `bun build --format=iife --target=browser` of the same entry under Node. Run it with `xsh dev/external/voxl-web.xsh -- BUN NODE VOXL`: BUN is Bun 1.5.0 (linux-x64-musl, executable SHA-256 `f3566d9efae4ec00f41bf7d827fb062b160d25ae25200d47ecd5ec0beaabb916`, or the darwin-arm64 pin), NODE any Node 26, and VOXL a voxl checkout. Nothing in voxl changes; its build stays esbuild, and switching it is the owner's decision.

[trace.mjs](voxl-web/trace.mjs) evaluates a bundle inside a `with` scope, as a classic script whose `this` is the window stub. Every Web platform name it lists (`window`, `document`, `fetch`, `AudioWorkletProcessor` and about a hundred more) is a recording stub that logs reads, writes, calls and constructions with their arguments, and a stub awaited resolves to a settled stub. Any other name resolves like a real global, so a name nothing declares is a ReferenceError and a sloppy assignment to one leaves a global behind (`implicit-global`), where a strict one throws. The harness then fires every callback the bundle registered, including timers, with a set of synthetic events (messages, keys, pointer fields, an ArrayBuffer and a string) until none is new, drains microtasks between steps so the code after each `await` runs, and, for an AudioWorklet bundle, constructs the registered processor and runs it for fourteen 128-sample frames. Two bundles must print the identical event list (4,266 events for the client, 9,827 for the worker, 71 for audio, 34 for mic), none may hold a ReferenceError, a leaked global or an unhandled rejection, and the client's drained trace must be longer than its undrained one (3,274 events). Five corrupted XTS bundles (a renamed function, a different Worker URL, a different message event name, a different processor name and a dropped transfer list) must each change the trace. Five handwritten pairs that differ in meaning and not in the names they call (sloppy and strict assignment to an undeclared name, top-level `this` and `undefined`, two calls in either order, a declared and an undeclared name, and code after an `await` against none) must each change it too, and two linked projects that import the same two modules in either order must swap their calls.

The iife wrapper is `(() => {`, the module bodies in dependency order and `})();`, as Bun prints it. It differs from Bun's in three ways: the bodies are not indented (indenting would change a template literal that spans lines), there is no `// path` comment before each module, and statements keep XTS's one line per statement layout. Like Bun, it adds no `"use strict"`, so a script entry stays sloppy unless its source starts with the directive; the top-level `var` and function declarations of a script entry become locals of the iife, as in Bun. An iife bundle keeps no exports and no package import, and a top-level `await` is refused, as is a `this` outside every function and class in any linked module, since an iife would turn it into the global object where Bun and the module give `undefined`. There is no `--minify`: voxl's esbuild build minifies, so the byte size differs by that and by the layout above (43,967 bytes against Bun's 54,459 for the client).

# Stuff catalog and Worker bundles

[stuff-web.xsh](stuff-web.xsh) takes the stuff catalog's `entry.ts` (`crates/stuff-catalog/web`) through `xts bundle-library --iife` and the Worker's `entry.ts` (`crates/stuff-worker`) through `xts bundle-library` (ESM), and requires each to behave as `bun build` of the same entry does. Run it with `xsh dev/external/stuff-web.xsh -- BUN NODE STUFF`: BUN is Bun 1.5.0 as for voxl, NODE any Node 26, and STUFF a stuff checkout whose `crates/stuff-worker/build/wasm` is built (the files are git-ignored). Nothing in stuff changes: the catalog is still built by vite (the committed `assets/search.js` is a plain `(function(){…})();`, so its `packageSearch` global is unused and no `--global-name` is needed), and the Worker is still built per file by tsrs.

[stuff-web/catalog.mjs](stuff-web/catalog.mjs) runs a bundle as a function of `document` and `location` over a fake page of ninety package rows (accented names, several registries and sources, rows that tie on a term) and a recording fake element for each of the six elements the entry queries. It types twenty-three queries (empty, fuzzy, prefix, accented, multi-term, no match, a page of more than twenty), clicks `Show N more`, presses `/` with each modifier, in and out of the input and with each hash, and repeats the run with the key target inside an input, a `#find` hash and the more button missing. Both bundles must print the same page states (rows shown, their order, the empty and more flags, the label, the hash, the focus and `preventDefault` calls). Eight corrupted XTS bundles (prefix search off, `OR` for `AND`, the boost on another field, `NFC` for `NFKD`, a first page of ten, no fuzzy distance and each of the two `last` helpers that two MiniSearch files declare, one of which the linker wraps) and three handwritten pairs of programs that differ in meaning and not in the calls they make must each change the states.

[stuff-web/worker.mjs](stuff-web/worker.mjs) stages a bundle with the real generated glue and wasm module (the `.wasm` specifier is rewritten to a module that exports the compiled module, the one change both bundles get) and the vendored producer, and calls its `fetch` with an in-memory bucket for each of the six R2 bindings seeded from stuff's own test fixtures. It issues sixty-odd requests (the unified index, each registry's catalog, wheel and tarball ranges, conditional requests, the OCI read API, writes without and with a token, unknown hosts and paths) and records each status, header, body digest and every bucket call in order. Bun's bundle keeps `./build/wasm/*` external (`--external`) and bundles the vendored producer; the XTS bundle keeps both as imports, since neither is a `.ts` source. The two outputs must match, include 206, 304, 416 and 404 answers, and the exported names must be the same. Two corrupted XTS entry bundles (the 304 test and the index cache lifetime) and three pairs of Workers that differ in status, a header and the order of two bucket reads must each change the output.

The Worker bundles are written to `out/` of a copy of the Worker's sources (`.ts` files, `src/`, `vendor/`, and empty stand-ins for the generated glue and wasm module, which the linker only needs to find), so that the bundle's externals read `../build/wasm/stuff_worker.js`; the harness maps `../build/` and `../vendor/` back to its stage. Six more small projects print the same from the per-file emit evaluated module by module under Node, from Bun's bundle and from the XTS bundle, or are refused where the bundle would read differently: an alias beside a local of the same name (linked), a default of a binding changed later and the same through `export { default } from` (the snapshot both modules and Bun print), a function assigned after an alias (refused), a function assigned in a module that shares names (linked, as the other module is wrapped), and a function never assigned (linked).

[shared-names.xsh](shared-names.xsh) does the same with Node alone for modules that share top-level names. Run it with `xsh dev/external/shared-names.xsh -- NODE`. Of its 36 projects, 31 must print and export the same from their modules and from the bundle: names shared with the entry, equal exports, globals that another module declares, shadowed names, shorthand properties and patterns, names a renamed export would take, function and class names, state behind functions, and shared package imports, also of bindings called `from` or `as`. Five must be refused.

Two small projects run through the trace harness of the Voxl web bundles as iife bundles against Bun's: five default forms (an object, a class, a function, a default re-exported through a module, an export alias read under another name) in an evaluation order the trace records, and two modules that each declare `helper` (one is wrapped). Reading the same values in another order must change the trace of each.

# Stuff dashboard scripts and Worker emit

[stuff-dashboard.xsh](stuff-dashboard.xsh) takes the four repomod dashboard scripts (`repomod/dependencies/assets/{app,search,weight,atlas}.ts`, which stuff builds with `make ts-assets` and commits beside their sources) through `xts transpile --script` (without the rewrite option, as the dashboard's tsconfig does not set it), the per-file emit of classic scripts (a module in the list, or a script without `--script`, is Unsupported). Run it with `xsh dev/external/stuff-dashboard.xsh -- NODE STUFF DEPS`: DEPS is the Tinyspy dependency install, which holds happy-dom and acorn. [tokens.mjs](tokens.mjs) tokenizes with acorn and requires each emit to equal the committed `.js` token for token (layout and comments are not compared, and a string holding `//` is not mistaken for a comment). The gate then renders the frozen dashboard with stuff's own pinned `fleet/xsh xsh/repomod/preview.xsh` (31 pages), checks that the rendered `app.js`, `weight.js` and `atlas.js` are the committed files and `search.js` is the committed template with the index filled in, and loads eight pages in happy-dom (`index`, `repositories`, `outdated`, `world`, `packages`, `weight`, `explore`, `lines`) once with the shipped scripts and once with the XTS emit. [stuff-dashboard/harness.mjs](stuff-dashboard/harness.mjs) types ten search queries and calls `searchDeps`, presses ten keys, filters tables, hovers tips, copies, follows package, ecosystem, Weight and repository hashes, clicks the Weight toggles and calls its helpers (`formatBytes`, `parseHash`, `formatHash`), and on Explore runs the atlas controller against a recording stand-in for the vendored Graph and Sigma (the real one needs WebGL), firing node enter, leave and click events and evaluating every node and edge reducer after each step. Each step records a digest of the page, the hash, the scroll and copy effects and the timers that ran. Both runs must print the same trace, with cases the gate requires by name. Seventeen corrupted XTS scripts (for example the byte unit, the result limit, the tip offset, an edge size) and three pairs of handwritten scripts that differ in meaning each change the trace; a trace counts only when the harness ran to its closing `lines N` line, so a crash is not a catch.

[stuff-emit.xsh](stuff-emit.xsh) compares the Worker's per-file emit with what stuff ships: tsrs 0.25.0 run as `tsrs -p tsconfig.json --fast` (the registry Worker, seven files), against `xts transpile --rewriteRelativeImportExtensions` of the same files, token for token (its tsconfig.json sets the option). No Worker source imports a `.ts` specifier, so [tests/library.xsh](../../tests/library.xsh) covers the rewrite. A changed constant must differ and a change of layout and comments alone must not; each control requires the token comparison to answer `differ at token` or `equal`, so a crash is not a catch. Run it with `xsh dev/external/stuff-emit.xsh -- NODE STUFF DEPS`.

`xsh dev/external/voxl-web.xsh -- BUN NODE VOXL ESBUILD` also compares each entry's trace with the minified bundle that voxl's `build.rs` asks esbuild for (`--bundle --format=iife --target=es2022 --minify`) when ESBUILD is esbuild 0.21.5 (the version the comparison was qualified with; `build.rs` pins none), and prints `skipped` with the reason when it is missing or another version, and [stuff-web.xsh](stuff-web.xsh) compares the catalog's page states with the committed, vite-minified `assets/search.js`.

[docs/tier1-readiness.md](../../docs/tier1-readiness.md) puts these gates, the commands they replace and the known differences in one table.

# Tier 1 emit census

[dev/external/tier1.xsh](tier1.xsh) is the executable gate for the Tier 1 sources. It reads each given checkout in place (every `.ts` file outside node_modules, target and dist, declaration files excluded), parses all of them, and emits each file with the import bindings the project proves, as `xts transpile` does. It exits 1 and names each file that does not parse or emit, and prints the count of files that emit.

```sh
xsh dev/external/tier1.xsh ../stuff ../voxl
```

The expected result is 24 of 24 for stuff and 18 of 18 for voxl. The checkout layout matters: a copy that flattens the directories (so that `./MiniSearch.js` and `./build/wasm/stuff_worker.js` no longer resolve) leaves `crates/stuff-worker/entry.ts` and `crates/stuff-catalog/web/minisearch/index.ts` unsupported, because an import or re-export whose exports the project cannot read fails closed.

# Shadow builds of Voxl and Stuff

[shadow-builds.xsh](shadow-builds.xsh) is the repeatable shadow build of the two Tier 1 consumers. It exports the committed `origin/main` tree of each checkout with `git archive` into `.work/tmp/shadow/<name>`, records the revisions, and never writes in either checkout. It builds each consumer's production artifacts once with the incumbent tool and once with XTS, runs each consumer's own tests against both outputs, and prints one row per artifact with the raw and `gzip -9` bytes of both tools, the median build time over five alternating warm runs (the range is printed under the table), and the consumer test result.

```sh
export TMPDIR="$PWD/.work/tmp" XSH_MODULE_PATH=.
bin=$(dev/acquire)
export PATH="$bin:$PATH"
xsh dev/external/shadow-builds.xsh -- NODE ESBUILD VOXL STUFF [NODE_IMAGE]
```

NODE is any Node 26 and ESBUILD is esbuild 0.21.5, the version qualified by [voxl-web.xsh](voxl-web.xsh). VOXL and STUFF are the consumer checkouts; STUFF needs its installed `crates/stuff-worker/node_modules`. The Stuff tests run directly on macOS and on glibc Linux. On a host whose Node is musl, the optional NODE_IMAGE (default `node:26.14.0-trixie-slim`) names a local glibc Node 26 image because workerd is glibc-only. The Stuff tests then run in that container; the native server parity test gets a `stuff-server` built on the host through `STUFF_SERVER_BIN`.

Voxl: [voxl-esbuild-adapter.xsh](voxl-esbuild-adapter.xsh) is an executable `ESBUILD` replacement that accepts exactly the four entries, five flags and `--outdir` that voxl's `build.rs` passes and refuses every other argument; it produces each bundle with `xts bundle-library --iife`. The harness runs the exact bundling call from `build.rs` with esbuild and with the adapter on the unmodified source copy, and leaves both sets of bundles in `.work/tmp/shadow/voxl-incumbent` and `.work/tmp/shadow/voxl-xts` for a later browser smoke test. Voxl's own `cargo test --locked` cannot build on this host because the native `x264`, `libyuv` and `opus` packages are absent, so the binary is not built and only the build.rs bundling call runs. No Voxl test observes the client bundle in any case: the trace harness of [voxl-web.xsh](voxl-web.xsh) is the only behavioural check, and the negative control corrupts `function el(id)` in the XTS `client.js` and requires the trace harness to distinguish it rather than inventing a consumer-test failure.

Stuff: the harness copies the generated `build/wasm` glue from the STUFF checkout (or runs `scripts/build-wasm.sh` in the copy when it is absent) and produces the registry Worker layout with `tsrs -p tsconfig.json --fast` and with `xts transpile --rewriteRelativeImportExtensions` of the same files. It runs the package's three `test:runtime` files (`runtime`, `body-lifecycle` and `render-cache`) under `node --test` against each layout. The negative control corrupts the `304` status test in the XTS registry `entry.js` and requires `body-lifecycle.test.mjs` to fail. The table has one row per emitted JS file (the registry Worker's seven); tsrs also emits `.js.map` files that XTS does not, so maps are excluded from the raw and gzip size columns.

What it does not prove: it does not check types, does not minify the XTS output, does not compare performance (the XTS step includes XSH startup), and does not produce source maps. The sizes record the honest difference between minified esbuild bundles and unminified XTS bundles and between the two tools' emitted JavaScript. 

[voxl-web/smoke.mjs](voxl-web/smoke.mjs) is the browser check of the bundles the harness leaves behind. It serves Voxl's page with one set of bundles from a stub server, drives Chromium over its debugging protocol, and prints as JSON the socket commands for pointer, wheel and key input, the toolbar and files panel, microphone packets, the reconnect after a dropped socket, the requests, and every exception and console error. Run it once per bundle directory in an image that has Chromium and Node, and compare the two outputs:

```sh
docker run --rm --network none -v "$VOXL/web:/web:ro" -v "$PWD/.work/tmp/shadow:/shadow:ro" -v "$PWD/dev/external/voxl-web:/smoke:ro" PLAYWRIGHT_IMAGE \
  sh -c 'node /smoke/smoke.mjs /web /shadow/voxl-xts /ms-playwright/chromium-*/chrome-linux*/chrome'
```

On 2026-12-22 (voxl `50b402dd`, Chromium 1254) the esbuild and XTS outputs were identical, with no exceptions or console errors. The stub sends no video or audio, so decoding and painting H.264 and playing Opus are not covered.
