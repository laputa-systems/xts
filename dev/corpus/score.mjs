import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { lines, pool, run, sha256 } from './lib.mjs';

const usage = 'usage: node dev/corpus/score.mjs WORK ACORN XSH [--update] [--top N] [--list PROFILE STATUS]';
const [work, acornPath, xsh, ...rest] = process.argv.slice(2);
if (xsh === undefined) {
  console.error(usage);
  process.exit(2);
}
let update = false;
let top = 15;
let list = null;
while (rest.length > 0) {
  const option = rest.shift();
  if (option === '--update') update = true;
  else if (option === '--top' && /^[0-9]+$/.test(rest[0] ?? '')) top = Number(rest.shift());
  else if (option === '--list' && rest.length >= 2) list = [rest.shift(), rest.shift()];
  else {
    console.error(usage);
    process.exit(2);
  }
}
const acorn = await import(pathToFileURL(acornPath));
const baselinePath = new URL('./baseline.tsv', import.meta.url);

class Tokenizer extends acorn.Parser {
  getTokenFromCode(code) {
    if (code !== 64) return super.getTokenFromCode(code);
    this.pos++;
    return this.finishToken(acorn.tokTypes.name, '@');
  }
}

function tokens(text) {
  const out = [];
  try {
    for (const token of Tokenizer.tokenizer(text, { ecmaVersion: 'latest', sourceType: 'module', allowHashBang: true })) {
      const value = token.value instanceof Object ? text.slice(token.start, token.end) : token.value;
      out.push(token.type.label + ':' + (value === undefined ? '' : String(value)));
    }
    return out;
  } catch (error) {
    if (!(error instanceof SyntaxError)) throw error;
    return text.split(/\s+/).filter((word) => word !== '');
  }
}

const specifier = (value) => /^string:\.\.?\//.test(value);

function difference(expected, actual) {
  const left = tokens(expected);
  const right = tokens(actual);
  let at = 0;
  while (at < left.length && at < right.length) {
    const suffixed = left[at] !== right[at] && specifier(left[at]) && right[at] === left[at] + '.js' && ['name:from', 'from:', 'import:import', 'import:', '(:'].includes(left[at - 1]);
    if (left[at] !== right[at] && !suffixed) break;
    at++;
  }
  if (at === left.length && at === right.length) return '';
  return (left.slice(at, at + 3).join(' ') || 'end') + ' | ' + (right.slice(at, at + 3).join(' ') || 'end');
}

function locate(bytes, offset) {
  const before = bytes.subarray(0, offset).toString('utf8').replace(/^\uFEFF/, '');
  const rows = before.split(/\r\n|[\n\r\u2028\u2029]/);
  return rows.length + ':' + (rows.at(-1).length + 1);
}

const refused = (code) => ['unsupported', 'unprinted', 'unreadable'].includes(code);

function judge(record, unit, row, bytes) {
  if (record.failure !== '') return [['emit', 'reference-failure', record.failure]];
  const syntax = unit.syntax.length > 0;
  const profile = unit.kind === 'jsx' ? 'jsx' : syntax ? 'syntax' : unit.kind === 'declaration' ? 'declaration' : 'emit';
  if (row === undefined) return [[profile, 'missing', 'no result']];
  if (row.code === 'crashed' || row.code === 'hung') return [[profile, row.code, row.message]];
  const at = row.code === '' || refused(row.code) ? '' : row.code + '@' + locate(bytes, row.start);
  const word = bytes.subarray(row.start).toString('utf8').match(/^(?:[\w$]+|[^\s\w])/)?.[0] ?? 'end';
  const grammar = (unit.all ?? []).filter((entry) => /^TS1[0-9]{3}@/.test(entry));
  const verdicts = [];
  if (refused(row.code)) verdicts.push([profile, 'unsupported', row.message + ' at ' + word]);
  else if (syntax) verdicts.push([profile, at === unit.syntax[0] ? 'pass' : 'incorrect', unit.syntax[0].split('@')[0] + ' | ' + (at === '' ? 'accepted' : row.code)]);
  else if (at !== '' && unit.all === null) verdicts.push([profile, 'reference-failure', 'tsc did not check it']);
  else if (at !== '') verdicts.push([profile, unit.all.includes(at) ? 'pass' : 'incorrect', (unit.all[0] ?? 'accepted').split('@')[0] + ' | ' + row.code]);
  else if (unit.kind === 'declaration') verdicts.push([profile, 'pass', '']);
  else if (unit.code === null) verdicts.push([profile, 'reference-failure', 'no output']);
  else {
    const differs = difference(unit.code, row.output);
    verdicts.push([profile, differs === '' ? 'pass' : 'incorrect', differs]);
  }
  if (!syntax && grammar.length > 0 && unit.kind !== 'jsx') {
    if (refused(row.code)) verdicts.push(['grammar', 'unsupported', row.message + ' at ' + word]);
    else if (at !== '' && !grammar.includes(at) && unit.all.includes(at)) verdicts.push(['grammar', 'unsupported', 'another error first | ' + row.code]);
    else verdicts.push(['grammar', grammar.includes(at) ? 'pass' : 'incorrect', grammar[0].split('@')[0] + ' | ' + (at === '' ? 'accepted' : row.code)]);
  }
  return verdicts;
}

function controls() {
  const unit = { name: 'a.ts', kind: 'source', syntax: [], all: ['TS1100@1:5'], code: 'let a = 1;\nexport {};\n' };
  const record = { failure: '' };
  const source = Buffer.from('let a = 1;\nexport {};\n');
  const row = { name: 'a.ts', code: '', start: 0, output: 'let a=1; export{};', message: '' };
  const status = (changes, base = unit) => judge(record, base, changes === null ? undefined : { ...row, ...changes }, source)[0][1];
  const broken = { ...unit, syntax: ['TS1005@2:1'] };
  const expected = [
    [status({}), 'pass'],
    [status({ output: 'let a=2; export{};' }), 'incorrect'],
    [status({ output: 'let a=1;' }), 'incorrect'],
    [status({ output: '' }), 'incorrect'],
    [status(null), 'missing'],
    [status({ code: 'hung' }), 'hung'],
    [status({ code: 'unsupported' }), 'unsupported'],
    [status({ code: 'TS1100', start: 4 }), 'pass'],
    [status({ code: 'TS1100', start: 5 }), 'incorrect'],
    [status({ code: 'TS1100', start: 4 }, { ...unit, all: null }), 'reference-failure'],
    [status({}, broken), 'incorrect'],
    [status({ code: 'TS1005', start: 11 }, broken), 'pass'],
    [status({ code: 'TS1005', start: 12 }, broken), 'incorrect'],
    [status({}, { ...unit, code: 'import "./b";' }), 'incorrect'],
    [status({ output: 'import "./b.js";' }, { ...unit, code: 'import "./b";' }), 'pass'],
    [status({ output: 'f("./b.jsx");' }, { ...unit, code: 'f("./b");' }), 'incorrect'],
    [judge(record, unit, row, source)[1][1], 'incorrect'],
    [judge(record, { ...unit, all: ['TS2300@1:5', 'TS1100@1:5'] }, { ...row, code: 'TS2300', start: 4 }, source)[1][1], 'unsupported'],
    [judge(record, unit, { ...row, code: 'TS2300', start: 4 }, source)[1][1], 'incorrect'],
  ];
  const wrong = expected.findIndex(([found, wanted]) => found !== wanted);
  if (wrong !== -1) throw new Error('control ' + wrong + ' gave ' + expected[wrong][0]);
  return expected.length;
}
const checked = controls();

const pins = JSON.parse(readFileSync(new URL('./pins.json', import.meta.url), 'utf8'));
const oracleText = readFileSync(join(work, 'oracle.jsonl'));
if (sha256(oracleText) !== pins.oracle_sha256) throw new Error('oracle.jsonl is not the pinned oracle; run dev/corpus/oracle.mjs');
const oracle = oracleText.toString('utf8').trimEnd().split('\n').map((line) => JSON.parse(line));
writeFileSync(join(work, 'cases.json'), JSON.stringify(oracle.map(({ id, units }) => ({ id, units: units.map(({ name, kind }) => ({ name, kind })) }))));

const results = new Map();
const width = 60;
const chunks = [];
for (let first = 0; first < oracle.length; first += width) chunks.push([first, Math.min(width, oracle.length - first)]);
const environment = { ...process.env, XSH_MODULE_PATH: '.' };
async function evaluate([first, count]) {
  while (count > 0) {
    const ended = await run(xsh, ['dev/corpus/candidate.xsh', '--', work, String(first), String(count)], { env: environment, timeout: 120000 });
    const rows = ended.stdout.split('\n').slice(0, -1);
    for (const text of rows) {
      const row = JSON.parse(text);
      results.set(row.id, row.units);
    }
    first += rows.length;
    count -= rows.length;
    if (count === 0) return;
    const { id, units } = oracle[first];
    const message = ended.expired ? 'no result in 120 s' : (ended.stderr.split('\n').find((line) => line !== '') ?? 'exit ' + ended.code);
    results.set(id, units.map(({ name }) => ({ name, code: ended.expired ? 'hung' : 'crashed', start: 0, output: null, message })));
    first++;
    count--;
  }
}
const started = await run(xsh, ['dev/corpus/candidate.xsh', '--', work, '0', '0'], { env: environment, timeout: 120000 });
if (started.code !== 0) throw new Error('the candidate runner does not start: ' + started.stderr);
await pool(chunks, 4, evaluate);

const verdicts = new Map();
const signatures = new Map();
const totals = {};
for (const record of oracle) {
  const rows = results.get(record.id) ?? [];
  for (const unit of record.units) {
    if (!['source', 'jsx', 'declaration'].includes(unit.kind)) continue;
    const path = join(work, 'cases', record.id, 'src', unit.name);
    const row = rows.find(({ name }) => name === unit.name);
    for (const [profile, status, detail] of judge(record, unit, row, existsSync(path) ? readFileSync(path) : Buffer.alloc(0))) {
      const id = profile + '\t' + record.id + '#' + unit.name;
      verdicts.set(id, status);
      (totals[profile] ??= {})[status] = (totals[profile][status] ?? 0) + 1;
      if (status === 'pass') continue;
      const key = profile + ' ' + status + ': ' + detail.replace(/\s+/g, ' ').slice(0, 150);
      if (!signatures.has(key)) signatures.set(key, []);
      signatures.get(key).push(record.id + '#' + unit.name);
      if (list !== null && list[0] === profile && list[1] === status) console.log(record.id + '#' + unit.name + '\t' + detail.replace(/\s+/g, ' ').slice(0, 200));
    }
  }
}
for (const [profile, counts] of Object.entries(totals).sort()) {
  const total = Object.values(counts).reduce((sum, count) => sum + count, 0);
  console.log(profile + ': ' + (counts.pass ?? 0) + ' of ' + total + ' pass; ' + Object.entries(counts).filter(([status]) => status !== 'pass').map(([status, count]) => status + ' ' + count).join(', '));
}
for (const [key, ids] of [...signatures].sort((a, b) => b[1].length - a[1].length).slice(0, top)) console.log(String(ids.length).padStart(5) + '  ' + key + '  e.g. ' + ids.reduce((best, id) => (id.length < best.length ? id : best)));

const current = [...verdicts].map(([id, status]) => status + '\t' + id).sort();
const previous = new Map(existsSync(baselinePath) ? lines(baselinePath).map((line) => [line.slice(line.indexOf('\t') + 1), line.slice(0, line.indexOf('\t'))]) : []);
const lost = [...previous].filter(([id, status]) => status === 'pass' && verdicts.get(id) !== 'pass').map(([id]) => id);
const worse = [...previous].filter(([id, status]) => status === 'unsupported' && ['incorrect', 'crashed', 'hung', 'missing', undefined].includes(verdicts.get(id))).map(([id]) => id);
const gained = [...verdicts].filter(([id, status]) => status === 'pass' && previous.get(id) !== 'pass').length;
console.log('controls ' + checked + '; gained ' + gained + ', lost ' + lost.length + ', refusals that became wrong ' + worse.length);
for (const id of [...lost, ...worse].slice(0, 40)) console.log('regressed: ' + id + ' ' + (verdicts.get(id) ?? 'missing'));
if (update) writeFileSync(baselinePath, current.join('\n') + '\n');
if (lost.length > 0 || worse.length > 0) process.exitCode = 1;
