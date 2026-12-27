import { copyFileSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { answer, kind } from '../corpus/reference.mjs';
import { run, sha256 } from '../corpus/lib.mjs';

const usage = 'usage: node dev/differential/run.mjs --work WORK [--tsc PATH] [--acorn PATH] [--xsh PATH] [--batch N] [--report PATH]';

const repo = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const climbHome = process.env.XTS_CLIMB_HOME ?? join(repo, '.work/tmp/climb');
const pins = JSON.parse(readFileSync(join(repo, 'dev/corpus/pins.json'), 'utf8'));

let work = '';
let tsc = join(climbHome, 'package/lib/tsc');
let acorn = join(climbHome, 'acorn/package/dist/acorn.mjs');
let xsh = process.env.XSH_BIN ?? 'xsh';
let batch = 80;
let report = '';
const argv = process.argv.slice(2);
while (argv.length > 0) {
  const flag = argv.shift();
  const value = argv.shift();
  if (value === undefined) {
    console.error(usage);
    process.exit(2);
  }
  if (flag === '--work') work = value;
  else if (flag === '--tsc') tsc = value;
  else if (flag === '--acorn') acorn = value;
  else if (flag === '--xsh') xsh = value;
  else if (flag === '--batch') batch = Number(value);
  else if (flag === '--report') report = value;
  else {
    console.error(usage);
    process.exit(2);
  }
}
if (work === '' || !Number.isInteger(batch) || batch < 1) {
  console.error(usage);
  process.exit(2);
}
work = resolve(work);
report = report === '' ? join(work, 'report.jsonl') : resolve(report);

const manifest = JSON.parse(readFileSync(join(work, 'manifest.json'), 'utf8'));
const cases = manifest.cases;
for (const entry of cases) {
  const source = join(work, 'cases', entry.id, 'src', entry.file);
  if (!existsSync(source)) {
    console.error('missing generated source: ' + source);
    process.exit(2);
  }
}

async function reference() {
  const results = new Map();
  let failure = '';
  const keep = (record) => {
    for (const unit of record.units) results.set(unit.name, record.failure === '' ? unit : { name: unit.name, failure: record.failure });
    if (record.failure !== '') failure ||= record.failure;
  };
  // A .tsx case declares global JSX intrinsic elements; two cases with different declarations in one
  // tsc invocation conflict (TS2717) and poison every later syntax-clean file in the chunk, so each
  // .tsx case gets its own invocation.
  const isolated = cases.filter((entry) => kind(entry.file) === 'jsx');
  const chunked = cases.filter((entry) => kind(entry.file) !== 'jsx');
  const width = 200;
  for (let start = 0; start < chunked.length; start += width) {
    const chunk = chunked.slice(start, start + width);
    const home = join(work, `tsc-${start / width}`);
    rmSync(home, { recursive: true, force: true });
    mkdirSync(join(home, 'src'), { recursive: true });
    for (const entry of chunk) copyFileSync(join(work, 'cases', entry.id, 'src', entry.file), join(home, 'src', entry.file));
    const node = { id: 'chunk', units: chunk.map((entry) => ({ name: entry.file, kind: kind(entry.file) })) };
    keep(await answer(tsc, pins.flags, node, home));
    rmSync(home, { recursive: true, force: true });
  }
  for (const entry of isolated) {
    const home = join(work, `tsc-${entry.id}`);
    rmSync(home, { recursive: true, force: true });
    mkdirSync(join(home, 'src'), { recursive: true });
    copyFileSync(join(work, 'cases', entry.id, 'src', entry.file), join(home, 'src', entry.file));
    const node = { id: entry.id, units: [{ name: entry.file, kind: kind(entry.file) }] };
    keep(await answer(tsc, pins.flags, node, home));
    rmSync(home, { recursive: true, force: true });
  }
  return { results, failure };
}

async function candidate() {
  const results = new Map();
  const failures = [];
  for (let first = 0; first < cases.length; first += batch) {
    const count = Math.min(batch, cases.length - first);
    const ended = await run(xsh, ['dev/corpus/candidate.xsh', '--', work, String(first), String(count)], {
      cwd: repo,
      env: { ...process.env, XSH_MODULE_PATH: '.', XTS_LIB_DIR: dirname(tsc) },
      timeout: 120000,
    });
    for (const line of ended.stdout.split('\n')) {
      if (line === '') continue;
      try {
        const row = JSON.parse(line);
        results.set(row.id, row);
      } catch {
        process.stderr.write('bad row: ' + line.slice(0, 80) + '\n');
      }
    }
    if (ended.expired) failures.push(`batch ${first}: no result in 120 s`);
    else if (ended.code !== 0) failures.push(`batch ${first}: exit ${ended.code}: ${ended.stderr.split('\n')[0]}`);
  }
  return { results, failures };
}

function locate(bytes, offset) {
  const before = bytes.subarray(0, offset).toString('utf8').replace(/^\uFEFF/, '');
  const rows = before.split(/\r\n|[\n\r\u2028\u2029]/);
  return { line: rows.length, column: rows.at(-1).length + 1 };
}

function tscDiagnostic(unit) {
  if (unit.syntax.length > 0) {
    const [code, position] = unit.syntax[0].split('@');
    const [line, column] = position.split(':').map(Number);
    return { stage: 'syntax', code, line, column };
  }
  if (unit.all === null) return null;
  if (unit.all.length > 0) {
    const [code, position] = unit.all[0].split('@');
    const [line, column] = position.split(':').map(Number);
    return { stage: 'check', code, line, column };
  }
  return null;
}

async function tokenizer() {
  const loaded = await import(pathToFileURL(acorn).href);
  class Tokenizer extends loaded.Parser {
    getTokenFromCode(code) {
      if (code !== 64) return super.getTokenFromCode(code);
      this.pos++;
      return this.finishToken(loaded.tokTypes.name, '@');
    }
  }
  return (text) => {
    try {
      const out = [];
      for (const token of Tokenizer.tokenizer(text, { ecmaVersion: 'latest', sourceType: 'module', allowHashBang: true })) {
        const value = token.value instanceof Object ? text.slice(token.start, token.end) : token.value;
        out.push(token.type.label + ':' + (value === undefined ? '' : String(value)));
      }
      return out;
    } catch (error) {
      if (!(error instanceof SyntaxError)) throw error;
      return text.split(/\s+/).filter((word) => word !== '');
    }
  };
}

const tokens = await tokenizer();
const referenceResult = await reference();
const candidateResult = await candidate();
const generatorCurrent = sha256(readFileSync(join(repo, manifest.generator)));
const rows = [];
const classCounts = new Map();
const classExamples = new Map();
const templateCounts = new Map();
const bump = (table, key, field) => {
  if (!table.has(key)) table.set(key, { total: 0, match: 0, mismatch: 0, xts_unsupported: 0, tsc_reference_failure: 0, xts_missing: 0 });
  table.get(key).total += 1;
  table.get(key)[field] += 1;
};

let acceptedCompared = 0;
let acceptedTokenMatch = 0;
let diagnosticCompared = 0;
let diagnosticMatch = 0;

for (const entry of cases) {
  const bytes = readFileSync(join(work, 'cases', entry.id, 'src', entry.file));
  const unit = referenceResult.results.get(entry.file);
  const row = candidateResult.results.get(entry.id);
  const xtsUnit = row?.units?.find((candidate) => candidate.name === entry.file);
  const tscFirst = unit === undefined || unit.failure !== undefined ? null : tscDiagnostic(unit);
  let verdict = 'match';
  let mismatchClass = '';
  let detail = '';
  let xtsKind = 'missing';
  let xtsCode = '';
  let xtsPos = null;
  let xtsMessage = '';

  if (unit === undefined || unit.failure !== undefined) {
    verdict = 'tsc-reference-failure';
    mismatchClass = 'tsc-reference-failure';
    detail = unit?.failure ?? 'no tsc answer';
    if (xtsUnit !== undefined) {
      xtsKind = xtsUnit.code === '' ? 'accepted' : ['unsupported', 'unprinted', 'unreadable'].includes(xtsUnit.code) ? 'refused' : 'diagnostic';
    }
  } else if (xtsUnit === undefined) {
    verdict = 'xts-missing';
    mismatchClass = 'xts-missing';
    detail = candidateResult.failures[0] ?? 'no XTS row';
  } else {
    xtsMessage = xtsUnit.message ?? '';
    if (xtsUnit.code === '') {
      xtsKind = 'accepted';
    } else if (['unsupported', 'unprinted', 'unreadable'].includes(xtsUnit.code)) {
      xtsKind = 'refused';
      xtsCode = xtsUnit.code;
      xtsPos = locate(bytes, xtsUnit.start);
    } else {
      xtsKind = 'diagnostic';
      xtsCode = xtsUnit.code;
      xtsPos = locate(bytes, xtsUnit.start);
    }
    if (tscFirst === null && unit.syntax.length === 0 && unit.all === null) {
      verdict = 'tsc-reference-failure';
      mismatchClass = 'tsc-reference-failure';
      detail = 'tsc did not check it';
    } else if (tscFirst !== null && xtsKind === 'diagnostic') {
      diagnosticCompared += 1;
      if (tscFirst.code === xtsCode && tscFirst.line === xtsPos.line && tscFirst.column === xtsPos.column) {
        verdict = 'match';
        diagnosticMatch += 1;
      } else {
        verdict = 'mismatch';
        mismatchClass = 'diagnostic-differs';
        detail = `tsc ${tscFirst.code}@${tscFirst.line}:${tscFirst.column} vs xts ${xtsCode}@${xtsPos.line}:${xtsPos.column}`;
      }
    } else if (tscFirst !== null && xtsKind === 'accepted') {
      verdict = 'mismatch';
      mismatchClass = 'accepted-tsc-error';
      detail = `tsc ${tscFirst.stage} ${tscFirst.code}@${tscFirst.line}:${tscFirst.column} accepted by xts`;
    } else if (tscFirst !== null && xtsKind === 'refused') {
      verdict = 'xts-unsupported';
      mismatchClass = 'refused-tsc-error';
      detail = `tsc ${tscFirst.code}@${tscFirst.line}:${tscFirst.column} refused ${xtsCode}`;
    } else if (tscFirst === null && xtsKind === 'diagnostic') {
      verdict = 'mismatch';
      mismatchClass = 'reported-tsc-accepted';
      detail = `tsc accepted, xts ${xtsCode}@${xtsPos.line}:${xtsPos.column}`;
    } else if (tscFirst === null && xtsKind === 'refused') {
      verdict = 'xts-unsupported';
      mismatchClass = 'refused-tsc-accepted';
      detail = `tsc accepted, xts refused ${xtsCode}`;
    } else if (tscFirst === null && xtsKind === 'accepted') {
      if (unit.code === null) {
        verdict = 'tsc-reference-failure';
        mismatchClass = 'tsc-reference-failure';
        detail = 'tsc printed no output';
      } else {
        acceptedCompared += 1;
        const expected = tokens(unit.code);
        const actual = tokens(xtsUnit.output ?? '');
        if (expected.join(' ') === actual.join(' ')) {
          verdict = 'match';
          acceptedTokenMatch += 1;
        } else {
          verdict = 'mismatch';
          mismatchClass = 'emit-differs';
          let at = 0;
          while (at < expected.length && at < actual.length && expected[at] === actual[at]) at += 1;
          detail = `token ${at}: tsc ${expected.slice(at, at + 3).join(' ') || 'end'} | xts ${actual.slice(at, at + 3).join(' ') || 'end'}`;
        }
      }
    }
  }

  const record = {
    id: entry.id,
    template: entry.template,
    file: entry.file,
    mutations: entry.mutations,
    verdict,
    class: mismatchClass,
    detail,
    tsc: tscFirst,
    xts: {
      kind: xtsKind,
      code: xtsCode,
      line: xtsPos?.line ?? null,
      column: xtsPos?.column ?? null,
      message: xtsMessage,
    },
  };
  rows.push(record);
  const bucket = { match: 'match', mismatch: 'mismatch', 'xts-unsupported': 'xts_unsupported', 'tsc-reference-failure': 'tsc_reference_failure', 'xts-missing': 'xts_missing' }[verdict];
  bump(templateCounts, entry.template, bucket);
  if (verdict !== 'match') {
    classCounts.set(mismatchClass, (classCounts.get(mismatchClass) ?? 0) + 1);
    if (!classExamples.has(mismatchClass)) {
      const text = bytes.toString('utf8').trimEnd();
      classExamples.set(mismatchClass, { id: entry.id, template: entry.template, detail, source: text.split('\n').slice(0, 4).join('\n') });
    }
  }
}

writeFileSync(report, rows.map((row) => JSON.stringify(row)).join('\n') + '\n');
const total = rows.length;
const countVerdict = (name) => rows.filter((row) => row.verdict === name).length;
const classes = [...classCounts.entries()].sort((a, b) => b[1] - a[1] || (a[0] < b[0] ? -1 : 1));
const templates = Object.fromEntries([...templateCounts.entries()].sort((a, b) => (a[0] < b[0] ? -1 : 1)));
const summary = {
  seed: manifest.seed,
  count: total,
  generator: manifest.generator,
  generator_sha256: manifest.generator_sha256,
  generator_current_sha256: generatorCurrent,
  generator_matches: manifest.generator_sha256 === generatorCurrent,
  tsc: { path: tsc, flags: pins.flags, pinned_commit: pins.commit, pinned_version: pins.tsc_version },
  totals: {
    cases: total,
    match: countVerdict('match'),
    mismatch: countVerdict('mismatch'),
    xts_unsupported: countVerdict('xts-unsupported'),
    tsc_reference_failure: countVerdict('tsc-reference-failure'),
    xts_missing: countVerdict('xts-missing'),
  },
  agreement_rate: total === 0 ? 0 : countVerdict('match') / total,
  accepted: { compared: acceptedCompared, token_match: acceptedTokenMatch },
  diagnostics: { compared: diagnosticCompared, code_pos_match: diagnosticMatch },
  by_template: templates,
  mismatch_classes: classes.slice(0, 10).map(([name, count]) => ({ class: name, count, example: classExamples.get(name) })),
  failures: { tsc: referenceResult.failure, xts: candidateResult.failures },
};
writeFileSync(join(work, 'summary.json'), JSON.stringify(summary, null, 1) + '\n');

console.log(`cases ${total}; match ${summary.totals.match}; mismatch ${summary.totals.mismatch}; xts-unsupported ${summary.totals.xts_unsupported}; tsc-reference-failure ${summary.totals.tsc_reference_failure}; xts-missing ${summary.totals.xts_missing}`);
console.log(`agreement ${(summary.agreement_rate * 100).toFixed(1)}% (${summary.totals.match}/${total}); accepted token match ${acceptedTokenMatch}/${acceptedCompared}; diagnostic code@pos match ${diagnosticMatch}/${diagnosticCompared}`);
console.log('by template:');
for (const [name, counts] of Object.entries(templates)) {
  console.log(`  ${name}: total ${counts.total} match ${counts.match} mismatch ${counts.mismatch} unsupported ${counts.xts_unsupported}`);
}
console.log('top mismatch classes:');
for (const item of summary.mismatch_classes) {
  console.log(`  ${item.count}  ${item.class}  e.g. ${item.example.id} (${item.example.template}): ${item.example.detail}`);
}
if (!summary.generator_matches) console.log('warning: generator bytes differ from the manifest digest');
