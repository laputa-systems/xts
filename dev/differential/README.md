# Held-out differential harness

Generated TypeScript programs compared between native XTS and Microsoft tsc 7.1.2, outside the
pinned corpus. The corpus is a regression gate; this harness measures generalization and reports
mismatch classes honestly. Nothing here is tuned to the generator or copied from the corpus.

## Commands

    xsh dev/differential/generate.xsh -- SEED COUNT OUTDIR
    dev/differential/run --work OUTDIR [--tsc PATH] [--xsh PATH] [--batch N] [--report PATH]

Run both from the repository root. `generate.xsh` writes `OUTDIR/cases/<id>/src/<file>`,
`OUTDIR/cases.json` (the corpus candidate manifest shape) and `OUTDIR/manifest.json` with the seed,
the generator digests, and each case's template, file, kind and mutations.

`dev/differential/run` is a POSIX wrapper that resolves the local toolchain like `dev/corpus/climb`
and runs `run.mjs`. The harness runs the pinned tsc from `XTS_CLIMB_HOME` (default
`.work/tmp/climb`) with the flags in `dev/corpus/pins.json` through `dev/corpus/reference.mjs`, runs
`dev/corpus/candidate.xsh` over the same cases in batches, writes `OUTDIR/report.jsonl` and
`OUTDIR/summary.json`, and prints the summary.

Cases are checked in chunks by one tsc invocation per pass with the pinned flags unchanged.
Every generated program ends with `export {};` appended after mutation, so each case is a module and
cases in the same tsc invocation cannot collide on global names. Each `.tsx` case is checked in its
own invocation: the jsx template declares global JSX intrinsic elements, and two cases with different
declarations in one invocation conflict (TS2717) and poison every later file in the chunk.

## Determinism

Generation is pure over the seed in `dev/differential/generator.xsh` (a 32-bit LCG); the same seed
and generator bytes produce identical files. `manifest.json` records `seed`,
`generator_sha256` (`generator.xsh`) and `script_sha256` (`generate.xsh`); the summary re-hashes
`generator.xsh` and reports `generator_matches`. `tests/differential.xsh` checks repeatability,
coverage and id/file conventions directly.

## Templates and mutations

Templates, none copied from the corpus: `function-decl`, `class`, `interface-type`,
`enum-namespace`, `statements`, `expressions`, `destructuring`, `ts-forms`, `jsx` (`.tsx`),
`module-syntax`, `escapes`. Every program gets `export {};` appended after mutation so each case is
its own module for tsc's checker and XTS's emit.

Mutations are seeded token edits: 50% none, 40% one, 10% two, drawn from delete token, duplicate
token, replace (keyword pool for words, soft-name pool otherwise), operator swap, swap adjacent
tokens, inserted newline (ASI shapes), comment removal or newline, and truncate at a token.

## Comparison

Per case the harness records tsc's first diagnostic (syntax first, else the first checker
diagnostic for syntax-clean files), XTS's first diagnostic from `dev/corpus/candidate.xsh`
(`checking: true`), and for accepted programs the emitted JavaScript compared by acorn token
stream (same tokenizer approach as `dev/corpus/judge.mjs`; JSX output falls back to whitespace-split
tokens).

Verdicts: `match` (same first code@line:col, or both accept with equal tokens), `mismatch` (class
`diagnostic-differs`, `accepted-tsc-error`, `reported-tsc-accepted` or `emit-differs`),
`xts-unsupported` (XTS refused with `unsupported`, `unprinted` or `unreadable`; counted separately,
never as a match), `tsc-reference-failure`, `xts-missing`.

Rows in `report.jsonl` carry `{id, template, file, mutations, verdict, class, detail, tsc, xts}`;
`summary.json` aggregates totals, agreement rate, accepted token match, diagnostic code@pos match,
per-template counts and the top mismatch classes with one example each.

## Limits

- Single-file modules only: no imports between generated files and no DOM or React declarations
  beyond the ES libraries.
- First diagnostic only; message text is not compared (code and line:col are).
- The pinned `--strict --types ""` flags apply; XTS is invoked through the corpus candidate with
  `checking: true`, so only diagnostics that path reports are visible.
- Emit equality is token equality, not byte layout; JSX emit falls back to whitespace-split tokens.
- Refusals are not agreement; the summary reports them separately.
- Programs are grammar-shaped, not type- or corpus-shaped: this measures parser and emitter
  generalization, not full type checker coverage.
