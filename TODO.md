Prefix: XTS
Next: 33

### XTS-21 · P2 · Two emit choices need the owner

- **Area:** Emitter
- **Where:** src/emit/printer.xsh; dev/corpus/judge.mjs `difference`; dev/corpus/parked.tsv
- **Problem:** (1) XTS adds `.js` to an extensionless relative specifier, and tsc keeps it as written. It is the only cause that keeps 7 of the 46 Tier 1 files from token identity, and it turns `./` into `./.js`, `./sub/` into `./sub/.js` and `./data?raw` into `./data?raw.js`. The evaluator accepts the suffix today. (2) Settled 2026-12-26: the CommonJS printer for `.cts` files landed (prologue, exports chain, require bindings, helpers, re-exports, dynamic import, exported enums/namespaces, default re-exports, destructured exports; 78 corpus rows gained, residuals in XTS-29).
- **Recommendation:** Keep specifiers as written, and drop the tolerance from the evaluator in the same change. The `.cts` choice is settled: the CommonJS printer exists (XTS-29).
- **Blocked by:** owner: decision:XTS-21/specifier
- **Fix with:** none
- **Effort:** S

### XTS-7 · P3 · An exported function whose body starts with an assignment is rejected unless it is a setter

- **Area:** Parser, linker
- **Where:** src/parser/parser.xsh parse (the exported function branch and setter_operation), tests/modules.xsh; verified on ee585c0
- **Problem:** A body that starts with `name = ...`, `name += ...` or `name -= ...` is read as an ExportSetter. Any other shape (`export function f(a: any) { a = 1 }`, a body of two parameters, a right side that is not a decimal integer, or more than one statement) now parses as a general module statement and emits, but the linker, the bundler and the checker report Unsupported for it.
- **Recommendation:** Teach the linker to bundle a general function body that writes an exported binding, with the binding renamed, and link module-level statements in an entry or dependency. The rows in tests/modules.xsh and tests/toplevel.xsh assert the fail-closed contract and must become linker-level expectations with a bundle test.
- **Fix with:** none
- **Effort:** M

### XTS-17 · P3 · Re-exports whose module the compile does not hold are refused

- **Area:** Emitter, project
- **Where:** src/emit/printer.xsh `erased_export`; src/project/exports.xsh
- **Problem:** Whether `export { name }` of an import and `export { name } from "m"` print depends on what the module exports. The project decides it only for relative specifiers among the sources of the same compile, so a package, a `paths` specifier, an `export *` cycle and a JSON or CSS module are refused, where tsc keeps a name it cannot resolve. A barrel that re-exports from a subdirectory needs that source in the same compile, which `program.directory` does not load for emit. A comment before the first statement of a script is dropped, where tsc keeps it.
- **Recommendation:** Let the caller say that a compile holds the whole program. A specifier that then does not resolve keeps its names, as in tsc, and the corpus runner can say it for every case.
- **Fix with:** none
- **Effort:** M

### XTS-18 · P3 · The mitt 3.0.1 and Tinyspy 3.0.2 ladders stop at checking, and the library bundle cannot rename a binding that changes

- **Area:** Checker, bundler and project configuration
- **Where:** src/checker/, src/project/program.xsh `directory`, src/project/library.xsh `bundle`, src/resolve/resolver.xsh `removed_options`; verified on dev/external/mitt-upstream.xsh against tsc 7.1.2
- **Problem:** (1) `xts check` cannot check mitt: the entry must be `main.ts` and the project `noLib`, `program.compile` reports "Unsupported statement in entry module" and "Unsupported project configuration", and the checker has no `lib` declarations, generic or conditional types, `keyof` and indexed access, overload resolution, assertions or non-null, the `..` package specifier, or the chai, mocha and sinon declarations. The oracle is 0 diagnostics for `src/index.ts`, `test/index_test.ts` and `test/test-types-compilation.ts` in a derived project (bundler resolution, strict, `--types mocha`, the declaration file tsc writes for `src` as the root `index.d.ts`), and exactly 10 (TS2769 six times, TS2345 four times) when the ten `@ts-expect-error` lines are removed. (2) `xts config` reports TS5102 and TS5108 for the options TypeScript 7 removed, as tsc 7.1.2 does for the unmodified upstream tsconfig.json (TS5108 at 7,23, nothing else, exit 2), and exits 2 Unsupported for every configuration it does not read in full: an `extends`, a top-level field other than compilerOptions, compileOnSave, files, include and exclude, an option outside its table (strict, noEmit, skipLibCheck, declaration, noUncheckedIndexedAccess, noImplicitAny, the removed boolean options, outFile, target, module and moduleResolution, so unknown names such as TS5023 and TS5025, `declarationDir` TS5069 are Unsupported; `baseUrl` is read when its value is `.` or a plain relative directory of `[A-Za-z0-9_-]` segments, with tsc's TS5102 and the `Use '"paths": {"*": ["./*"]}' instead.` continuation, and Unsupported otherwise), a value outside the table or of the wrong type (TS6046, TS5024), the removed `module` kinds and Classic resolution (tsc adds TS5095), a Node16 or NodeNext resolution that disagrees with its module (TS5109, TS5110) and any option name in another case. It also requires that tsc finds a root file: `files` must name existing `.ts` files (TS6504, TS6053, TS18002), and without `files` the `include` patterns (default `**/*`), made of plain segments, `*` and `**`, must match a `.ts`, `.tsx`, `.mts` or `.cts` file that `exclude`, dot paths and the package directories leave (TS18003); any other pattern, or no match, exits 2 Unsupported rather than reproducing tsc's text. The 852-row [matrix](tests/config-matrix.tsv) of tsc 7.1.2 option outputs and the 165-row [file list matrix](tests/config-inputs.tsv) (XTS finds a file only where tsc does) gate it. (3) `xts bundle-library` links the local modules that an entry's live imports and re-exports reach into one scope-hoisted module (src/project/linking.xsh), in dependency order, without renaming a declaration. An import that binds a name under another one (`import { a as b }`, a default import, a name read through an export alias) becomes `const b = a;` at the top of the importing module when `a` is a `const`, or a function or class declaration its module never assigns to (a syntactic scan of the module text for an assignment, update, `for` head or destructuring target of the name; tsc rejects such an assignment, TS2629 and TS2630, but the linker does not rely on it; a copy of a `let` or `var` would go stale), a default export is a function or class declaration under its own name, `export default x` of a binding is a snapshot `const default_N = x;` written at the export (as modules take it, not a live read), or any other `export default` expression is bound to `default_N` (an entry keeps its own default as written; `default_N` is a name no module of the bundle declares or reads free), and a module that declares a name an earlier module also declares is wrapped in an arrow function that returns its exports (`const { a } = (() => { …; return { a }; })();`) when every one of them is a `const` or an unassigned function or class. Where names still clash, or a module reads a global that another module declares, modules are wrapped until none do: the entry too, when it does not wait for a top-level `await` and what it exports does not change. A binding another module reads leaves its wrapper under a free name when the bundle uses its own (`const { a: a_1 } = (() => { …; return { a }; })();`), so no source text is renamed; exports that nobody reads stay inside, and two modules that import one binding of a package share the import. [dev/external/shared-names.xsh](dev/external/shared-names.xsh) compares such bundles with their modules under Node. It is Unsupported for a clash that only a copy of a `let`, `var` or assigned function could avoid, for a clash with a package import of another binding, for a clash in a bundle with a direct `eval`, for an import cycle, a namespace binding, `export * as ns`, an anonymous default (`export default () => 1`, `export default class {}`, which would take the name of its binding) or a default of a name the module neither declares nor imports, a name that a `let` or `var` export binds under another name, an import with attributes, a specifier that names no file of the project (`..`, a directory, `index.ts` resolution), and a module that is a script. A type-only import and a re-export of a type are not edges, as tsc elides them. A top-level `await` or `for await` in a non-entry module, which sibling modules do not wait for. The bundle puts package imports first, so a package import in a module that follows a module whose body runs code (anything but function, type and import and export declarations) is Unsupported, unless names clash too and an earlier module already imports every package it names. tsc 7.1.2 keeps an import that is only assigned to (`count = 1`, TS2632) as XTS does, so its module is linked. A module that holds `import()`, `import.meta` or a top-level `using` is Unsupported to link, so a dynamic import of a relative specifier cannot pass unlinked. A script (a file with no import or export) is Unsupported to bundle as a module and to transpile unless `xts transpile --script` is given (then every file must be a script, emitted one at a time with `"use strict";` added when absent, as the stuff dashboard scripts are; `--moduleDetection=force` with it is Unsupported, as tsc then makes each file a module; `--rewriteRelativeImportExtensions` rewrites `.ts`, `.mts` and `.cts` specifiers as tsc does, leaves declaration files alone and refuses a `.tsx` specifier, as the `jsx` option decides its suffix), and a name that is absolute or has a `.` or `..` segment is refused; an iife bundle accepts a script as its entry (voxl's mic worklet). A linked module that exports only a declaration (`export declare const x: number`) is Unsupported, where Bun reports no matching export. A relative import of an existing file that is not a `.ts` source (the generated `./build/wasm/stuff_worker.js` and `stuff_worker_bg.wasm`, a vendored `.js`) is not bundled: the import stays a line of the bundle, hoisted with the package imports, written relative to the bundle's own directory (`bundle-library` takes the path from the output to the project root, and an output that is not below the root is Unsupported when the bundle has one; only `.js` and `.wasm` files qualify, so a JSON, CSS or `.mts` import is Unsupported), and, as Bun's `--external` does, it may follow a module that runs code (stuff's Worker `entry.ts` needs this: `telemetry.ts`, `sigv4.ts`, `gateway.ts` and `coordinator.ts` run top-level code before the module that imports the generated glue, so the package rule of refusing code before an import cannot apply to these files); a re-export from it, and an iife that holds one, are Unsupported. `bundle-library --iife` keeps no export and no package import, refuses a top-level `this`, does not minify, and does not indent or comment its modules as Bun does (dev/external/README.md, Voxl web bundles). The Tier 1 bundle census (2026-12-21): voxl's four web entries link and match Bun's iife traces, and stuff's catalog `entry.ts` (an iife, with MiniSearch's default import and one wrapped module for the `last` helper two files declare) and the Worker's `entry.ts`, `cloudflare.ts` and `src/failover-worker.ts` (ESM, with the generated wasm modules and the vendored producer kept as imports) link and match Bun ([dev/external/stuff-web.xsh](dev/external/stuff-web.xsh)); the repomod dashboard assets are scripts. The vite search build names its iife global (`packageSearch`), but the catalog entry has no exports and the committed `assets/search.js` is a plain `(function(){…})();`, so no `--global-name` is needed. (4) A function expression under an assertion as an operand (`(function () {} as any) || a`, which tsc prints `(function () { } || a)`) and an identifier written with a Unicode escape fail closed at emit. (5) `test-types-compilation.ts` is a type-level test, not executable; it belongs to the checking stage. (6) Tinyspy 3.0.2 (second on the ladder, [dev/external/tinyspy-upstream.xsh](dev/external/tinyspy-upstream.xsh)) stops at the same two places: `xts config` reproduces tsc's TS5108 and TS5102 for its unmodified tsconfig.json, and its twelve files transpile to tsc's tokens and pass the 40 upstream tests under Node and Bun, and `xts bundle-library src/index.ts` links its six local modules into a bundle that passes the same 40 tests under both runtimes, but checking is blocked on the bulk checker (the oracle is 0 diagnostics for `src` and 23 for `test` in a derived strict project; upstream's own `include` never checks `test`). (7) Qualification harnesses exist: `dev/external/mitt-types.xsh` (tsc 7.1.2 oracle with `@ts-expect-error` controls) — **qualified on main 502eb92** (clean 0, blanked 10 = TS2769×6 + TS2345×4, unused TS2578@26:2, single-marker TS2769@27:20; exit 0) — and `dev/external/tinyspy-types.xsh` (oracle with `@ts-expect-error`/`@ts-ignore` controls), still blocked at `main.ts:1:1` (TS2307 `vitest`: no ambient `declare module` resolution of package specifiers yet).
- **Recommendation:** Hold until the bulk checker is admitted: then check the derived project and require the 0 and 10 diagnostics above, and add the option name table from tsc's declarations for TS5023 and TS5025. Make `xts check` read multi-root projects (default imports as graph edges, `..`/package/directory specifiers, ambient declarations) so the mitt and tinyspy qualification harnesses pass their blocked verdicts. Rename a changing binding in its own module, with its scopes, when a library reads a `let` export under another name.
- **Fix with:** none
- **Effort:** L


### XTS-23 · P3 · TS1361 and TS1362 on type-only alias value uses are checker diagnostics, parked

- **Area:** Checker, parser model
- **Where:** src/checker/checker.xsh, src/parser/parser.xsh, src/core/model.xsh, src/project/exports.xsh, dev/corpus/candidate.xsh; dev/corpus/parked.tsv; probes under `.work/tmp/scout-typeonly/`
- **Problem:** tsc reports TS1361 ("'A' cannot be used as a value because it was imported using 'import type'.") or TS1362 (the same for `export type`) only on a value-position identifier whose resolved symbol is a type-only alias, direct or through an import/export alias chain; unresolved modules often give only TS2307. XTS reports nothing on the 32 grammar units (18 first TS1361, 14 first TS1362), and some units expect several occurrences at exact identifier positions. A parser heuristic is unsound: unresolved default type-only imports give only TS2307, merging a local value cancels the diagnostic, a local re-export or `export default` of a type-only import gives none, and `export type *` does not taint a real value of the same name. Expressions in `model.ValueExpression` are span-less, so even a later phase cannot report the identifier columns without a model change; `project/exports.xsh` folds type-only aliases into `Type` beside genuine type declarations, and the checker has no symbol table. The candidate runner also turns any parse diagnostic into a diagnostic-only row, so reporting these during parse would preempt emit and lose the 28 emit-pass units among the 32.
- **Recommendation:** Park until the checker has a binder symbol table with type-only alias taint and a check-only diagnostic channel separate from no-check emit (a second row or field in `candidate.xsh` and `judge.mjs`). Then record value-use identifier spans in the parser model, resolve alias chains across project modules, report TS1361 or TS1362 at the identifier start for value positions only (not type positions, `typeof` type queries, `implements`, interface `extends`, or type-valid computed property names), and leave merged local values, local re-exports and `export default` of a type-only import alone. The 54 probes and findings are in `.work/tmp/scout-typeonly/NOTES.md`; the 32 rows are recorded in `dev/corpus/parked.tsv`. TS1192 ("Module ... has no default export") is a separate 13-row grammar signature.
- **Fix with:** none
- **Effort:** L

### XTS-25 · P3 · No version output to name the installed build

- **Area:** Owned-tool CLI
- **Where:** `src/xts.xsh`; the `xts` gap in Stuff `fleet/policy/owned-tools.toml`; https://github.com/joshuarli/usr/blob/728d4a2b/dotfiles/base/.agents/standards/design-cli.md#owned-tools
- **Problem:** `xts` has no `--version`, and its help has no maintainer footer, so nothing on the command line says which build is installed.
- **Recommendation:** End the help with the maintainer footer. Print the name, the version and the source revision embedded at build time for `--version`, and end it with the maintainer footer once when stdout is a terminal. Keep the redirected output one plain line. Test both on a PTY and redirected.
- **Acceptance:** A PTY test and a redirected test cover the version output, and the next release prints it.
- **Fix with:** none
- **Effort:** S

### XTS-26 · P3 · TS1192 (no default export) needs a check-only diagnostic channel

- **Area:** Project exports, corpus harness
- **Where:** dev/corpus/candidate.xsh, dev/corpus/judge.mjs, src/project/exports.xsh; probes under `.work/tmp/scout-ts1192/`
- **Problem:** 13 grammar units report TS1192 (`Module '...' has no default export.`) at the default binding name and pass emit today, so grammar shows `TS1192 | accepted`. The candidate runner reports only `parser.parse` diagnostics; there is no check-only diagnostic field in `Row` or `judge.mjs`, and a parser heuristic would preempt emit and lose those 13 emit passes. `src/project/exports.xsh` already resolves default meanings (`export default`, re-exports, `export *` exclusion) but exposes no diagnostics, maps `.ExportEquals` to `Unknown`, returns `Absent` on a depth cap, and has no local span for `.DefaultImport`. Declaration files allow synthetic defaults except on ESNext targets (`.d.mts` or `type: module` package), `export *` never provides a default, `export =` is not a real default, and package `type` metadata is absent from `exports.Project`. Ranked slices in the scout notes: slice 1 (project default check + local default-binding span + check-only channel in `candidate.xsh`/`judge.mjs`) recovers 11 of 13; slice 2 (package/format and `ExportEquals` synthetic-default rules) reaches 13 of 13; product `program.Check` stays blocked on declaration resolution and default-import graph edges.
- **Recommendation:** Add a check-only diagnostic channel separate from no-check emit (a second field in `Row` and `judge.mjs`), then report TS1192 at the default binding name when the resolved module has no default meaning. Do it after the checker binder exists so the default-binding span comes from the model rather than source scanning.
- **Fix with:** none
- **Effort:** L

### XTS-20 · P4 · Small sources that tsc 7.1.2 decides and XTS does not

- **Area:** Parser, printer
- **Where:** src/parser/parser.xsh, src/parser/regexp.xsh; compare each with `dev/corpus/climb try FILE`
- **Problem:** The corpus does not hold every form. Each source below is followed by what tsc does with it; XTS refuses it unless the line says otherwise. Columns count from 1. In a file that contains `@ts-ignore`, `with` is refused too, because the parser does not model which report the comment hides. The checker, the linker and the bundler still refuse most of what the frontend now prints.
- **Recommendation:** Take one after the corpus unit that touches the same function, and delete its line here.
- **Fix with:** none
- **Effort:** M

  - `x = (class {} as any).x;` · accepted
  - `class B {} class A extends B { constructor(private x: number) { if (1) { super(); } } }` · accepted
  - `class C { "\x63onstructor"() {} }` · accepted
  - `class C { m(): void; "m"() {} }` · accepted, XTS reports TS2389
  - `class C { declare m() {} }` · TS1031 at 11
  - `class C { static constructor() {} }` · accepted; `async` gives TS1089
  - `class C { readonly m() {} }` · TS1024 at 11, XTS accepts it
  - `class C { x!: number = 1 }` · TS1263 at 12, XTS accepts it
  - `class C { public constructor(); }` · TS2390 at 11, XTS reports 18
  - `class C { async readonly m() {} }` · TS1024 at 17, XTS reports TS1029
  - `[x, 1] = [];` · TS2364 at the `1`
  - `({ x }) = o;` · TS2364 at the pattern
  - `[x?.y] = [];` · TS2779 at the element
  - `[...x, b] = [];` · TS2462 at the `...` operand
  - `[...x = 1] = [];` · TS1186 at the `=`
  - `[...x,] = [];` · TS1013 at the comma
  - `[eval] = [];` · TS2630 at the name
  - `let { [a, b]: x } = o;` · TS2695, and prints
  - `(...a);` · TS1005 at the `;`, XTS reports TS1109 at the dots
  - `a + ;` · TS1109 at the `;`
  - `[a b];` · TS1005 at the `b`
  - `1 .toString();` · accepted
  - `0b11n;` · accepted
  - `0x1g;` · TS1005 at 4
  - `x = { a: };` · TS1109 at the `}`
  - `x = { []: 1 };` · TS1109 at the `]`
  - `enum E { A = 1.5 }` · accepted
  - `import { a, a } from "q"; a;` · TS2300 at 10, XTS accepts it
  - `export default async function [f]() {}` · TS1005 at 31, XTS reports TS1003
  - `a < (b > (c));` · TS1005, XTS accepts it
  - `f<unique>(1);` · TS1110 at the `>`
  - `interface I extends B[] {}` · TS1011 at 23
  - `type T<U extends> = U;` · TS1109 at 17, XTS reports TS1110
  - `interface I { a?? }` · TS1131 at 15, XTS reports TS1005
  - `interface I { get x(a: number): any }` · TS1054 at 19
  - `interface I { set x(v?: any) }` · TS1051 at 22
  - `interface I { 0x1: any; 1e3: any; 1_0: any; .5: any }` · accepted
  - `interface I { 1n: any }` · TS1539 at 15
  - `interface I { [k: Foo]: any }` · TS1268 at 16, XTS accepts it
  - `type T = -a;` · TS1110 at 10
  - `a || <T>(x: T) => x;` · TS1005 at 23 with `let a: any; ` before it
  - `function f<const const T>() {}` · accepted
  - `const f = <T,,>(x: T) => x;` · TS1139 at 14
  - `const f = <T U>(x: T) => x;` · TS1005 at 14
  - `function f<in extends X>() {}` · TS1359 at 15
  - `import d from "q" assert { type: "json" };` · TS2880 at 19
  - `import d from "q" with { type: 1 };` · TS2858 at 32
  - `-(-n as number);` · accepted
  - `(function () {} as any)();` · accepted
  - `new (1 as any)();` · accepted
  - `/[[a]--[b]]/v;` · accepted
  - `/[\q{ab}]/v;` · accepted
  - `/(?<\u0061>a)/;` · accepted
  - `/[😀-😁]/;` · TS1517 at 3

### XTS-24 · P4 · Escaped identifiers print decoded, and TS1451 is missing

- **Area:** Emitter, parser, model
- **Where:** src/emit/printer.xsh `escaped_keywords` refusal; src/parser/parser.xsh `scan_word`; src/core/model.xsh
- **Problem:** `scan_word` flags a word whose decoded text is a keyword, and the printer refuses the whole file while that flag is set. Retiring the refusal turns three tsc-accepted units `incorrect` (`conformance/scanner/ecmascript5/scannerUnicodeEscapeInKeyword2.ts#a.ts`, `#e.ts`): XTS prints decoded names (`in`, `default`, `class`) where tsc keeps the raw spelling (`\u{69}n`, `def\u0061ult`, `\u0063lass`), one class-field-name position diverges, and `#e.ts` needs TS1451 (`'#a'` as a bare field value) which XTS does not report. The measured removal patch is `.work/tmp/escaped-keywords-removal.patch` in the primary checkout (scratch).
- **Recommendation:** Carry the raw spelling of an escaped identifier name through the model and print it verbatim; add TS1451 for a private name in expression position; then delete the `escaped_keywords` flag, the printer refusal and its scanner setter together.
- **Fix with:** none
- **Effort:** M

### XTS-28 · P3 · Three JSON-import emit rows are unjudgeable in the corpus oracle

- **Area:** Corpus
- **Where:** dev/corpus/reference.mjs `answer` (`unchecked`), dev/corpus/judge.mjs (`unit.all === null`); compiler/requireOfJsonFileWithComputedPropertyName.ts#file1.ts, compiler/requireOfJsonFileWithErrors.ts#file1.ts, compiler/requireOfJsonFileWithoutResolveJsonModule.ts#file1.ts
- **Problem:** Each case imports an invalid `b.json` asset (`import b1 = require('./b.json')`). tsc 7.1.2 parses the JSON as a source file and reports its syntax errors under `b.json(…)` (TS1327 at 2:5 for the first two cases, TS1005/TS1136 at 1:1–1:18 for the third) in both the `--noCheck` emit pass and the `--noEmit` check pass. reference.mjs's `unchecked` test (`Object.keys(syntactic).some((name) => every[name] !== undefined)`) sees `b.json` in both maps and sets `all = null` for every unit of the case, so judge.mjs classifies any diagnostic on `file1.ts` as `reference-failure: tsc did not check it`. XTS emits the same tokens as tsc and reports TS1202@1:1, the same check tsc reports for the same file when `b.json` is valid; tsc skips semantic checks after the b.json syntax errors, so file1.ts records no tsc error at all.
- **Recommendation:** Restrict `unchecked` to program inputs (ignore error keys that are not roots such as `b.json` assets), or record asset syntax errors separately, then regenerate the oracle and baseline. These three rows are corpus debt, not XTS defects.
- **Fix with:** none
- **Effort:** S

### XTS-29 · P3 · CommonJS emitter residuals

- **Area:** Emitter
- **Where:** src/emit/printer.xsh CommonJS emitter, tests/commonjs.xsh; verified on e2816d0
- **Problem:** After the CommonJS emitter and its residuals landed (`e2816d0`, `420aff1`: exported destructuring, default re-exports, default named imports, exported enums and namespaces via `exports.E = E = {}`; 0 corpus rows moved, since these shapes are outside the corpus) what remains: `export { a as default } from "m"`, namespace+named import mixes, `import.meta` in `.cts`, and the one emit incorrect row `moduleDetectionIsolatedModulesCjsFileScope.ts#filename.cts` (helper ordering/format diff).
- **Recommendation:** Add the default getter through `__importDefault(m_1).default`, then the remaining import/export mixes and the moduleDetection diff.
- **Fix with:** none
- **Effort:** M

### XTS-30 · P3 · Differential harness shares one global JSX declaration across cases

- **Area:** Differential harness
- **Where:** dev/differential/ generator (jsx template) and runner; verified on seed 20 report (`632` classes: 14 `accepted-tsc-error TS2717`)
- **Problem:** Every generated jsx case declares `declare global { namespace JSX { interface IntrinsicElements { ... } } }`. When a mutated case changes a property (e.g. `id` mutated to `idasync`), every later syntax-clean jsx case in the same 200-file tsc check pass reports TS2717 (`Subsequent property declarations must have the same type`), so 14 rows mismatch even though each file checks clean alone.
- **Recommendation:** Check jsx cases per file (or give each case local JSX types instead of `declare global`), then re-baseline the seed-20 numbers. Harness artifact, not an XTS defect.
- **Fix with:** none
- **Effort:** S

### XTS-31 · P3 · Differential seed-20 parser diagnostic classes still differing from tsc

- **Area:** Parser
- **Where:** src/parser/parser.xsh; seed 20 (800 generated cases) after `aa5f0e6`: match 679, mismatch 85 (47 checker diagnostics XTS accepts, 14 jsx TS2717 harness artifact, 24 parser diagnostic-differs), xts-unsupported 36
- **Problem:** The 24 parser diagnostic-differs rows, by tsc code: TS1134 vs TS1003 (3: missing binding name in a declaration list, tsc `Variable declaration expected.`), TS1068 position (2, unclosed class then `export {};` at 2:1 vs 2:8), TS1193 vs TS1030 (2, `export\nexport {};`), TS1435 vs TS1434 (2, tsc suggests a keyword), TS1440 vs TS1127 (2, `let \{62} source 2;`), and singletons: TS1359 vs TS1005 (reserved word in parameter list), TS2657 vs TS1005 (one JSX parent), TS17008 vs TS1005 (truncated `<`), TS1005 vs TS1359, TS1128 vs TS1109 (`.superm()`), TS1005 vs TS1003 (`... ,v`), TS1005 vs TS1138 (`...: unknown[]`), TS1005 `'}'` vs TS1109, TS1005 `']'` vs TS1110, TS1005 position (2), TS2451 before TS2391, TS2695 before TS1107 (checker-first rows).
- **Recommendation:** Work the largest general rules first (TS1134 for a missing declaration name; then TS1193/TS1435/TS1440/TS1068 position), probing pinned tsc 7.1.2 on the exact shapes and rerunning the seed-20 harness after each fix; leave the 36 honest refusals parked.
- **Fix with:** none
- **Effort:** M
