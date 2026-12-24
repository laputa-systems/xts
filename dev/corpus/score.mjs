import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { evaluator } from './judge.mjs';
import { lines, pool, run, sha256 } from './lib.mjs';

const usage = 'usage: node dev/corpus/score.mjs WORK ACORN XSH [--update] [--top N] [--next N] [--list PROFILE STATUS]';
const [work, acornPath, xsh, ...rest] = process.argv.slice(2);
if (xsh === undefined) {
  console.error(usage);
  process.exit(2);
}
let update = false;
let top = 15;
let list = null;
let next = 0;
while (rest.length > 0) {
  const option = rest.shift();
  if (option === '--update') update = true;
  else if (option === '--top' && /^[0-9]+$/.test(rest[0] ?? '')) top = Number(rest.shift());
  else if (option === '--next' && /^[1-9][0-9]*$/.test(rest[0] ?? '')) next = Number(rest.shift());
  else if (option === '--list' && rest.length >= 2) list = [rest.shift(), rest.shift()];
  else {
    console.error(usage);
    process.exit(2);
  }
}
const acorn = await import(pathToFileURL(acornPath));
const baselinePath = new URL('./baseline.tsv', import.meta.url);

const { judge, controls } = evaluator(acorn);
const checked = controls();

const pins = JSON.parse(readFileSync(new URL('./pins.json', import.meta.url), 'utf8'));
const oracleText = readFileSync(join(work, 'oracle.jsonl'));
if (sha256(oracleText) !== pins.oracle_sha256) throw new Error('oracle.jsonl is not the pinned oracle; run dev/corpus/oracle.mjs');
const oracle = oracleText.toString('utf8').trimEnd().split('\n').map((line) => JSON.parse(line));
const cases = JSON.stringify(oracle.map(({ id, units }) => ({ id, units: units.map(({ name, kind }) => ({ name, kind })) })));
const casesPath = join(work, 'cases.json');
if (!existsSync(casesPath) || readFileSync(casesPath, 'utf8') !== cases) writeFileSync(casesPath, cases);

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

const settled = (status) => status === 'pass' || status === 'rejected';
const rank = (status) => (status === 'pass' ? 2 : status === 'rejected' ? 1 : 0);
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
      if (list !== null && list[0] === profile && list[1] === status) console.log(record.id + '#' + unit.name + '\t' + detail.replace(/\s+/g, ' ').slice(0, 200));
      if (settled(status)) continue;
      const key = profile + ' ' + status + ': ' + detail.replace(/\s+/g, ' ').slice(0, 150);
      if (!signatures.has(key)) signatures.set(key, []);
      signatures.get(key).push(record.id + '#' + unit.name);
    }
  }
}
for (const [profile, counts] of Object.entries(totals).sort()) {
  const total = Object.values(counts).reduce((sum, count) => sum + count, 0);
  console.log(profile + ': ' + (counts.pass ?? 0) + ' of ' + total + ' pass; ' + Object.entries(counts).filter(([status]) => status !== 'pass').map(([status, count]) => status + ' ' + count).join(', '));
}
for (const [key, ids] of [...signatures].sort((a, b) => b[1].length - a[1].length).slice(0, top)) console.log(String(ids.length).padStart(5) + '  ' + key + '  e.g. ' + ids.reduce((best, id) => (id.length < best.length ? id : best)));

if (next > 0) {
  const parked = lines(new URL('./parked.tsv', import.meta.url)).map((line) => line.split('\t'));
  const waits = (id) => parked.some(([pattern]) => new RegExp(pattern).test(id));
  const urgency = (key) => (/^\S+ (crashed|hung|missing):/.test(key) ? 0 : /^emit incorrect:/.test(key) ? 1 : /^\S+ incorrect:/.test(key) ? 3 : 2);
  const units = [...signatures].map(([key, ids]) => [key, ids.filter((id) => !waits(id))]).filter(([key, ids]) => ids.length > 0 && !/^\S+ reference-failure:/.test(key));
  units.sort((a, b) => urgency(a[0]) - urgency(b[0]) || b[1].length - a[1].length || (a[0] < b[0] ? -1 : 1));
  for (const [key, ids] of units.slice(0, next)) {
    console.log('\nunit ' + sha256(key).slice(0, 8) + '  ' + ids.length + ' cases  ' + key);
    for (const id of [...ids].sort((a, b) => a.length - b.length || (a < b ? -1 : 1)).slice(0, 5)) console.log('  ' + id);
  }
}

const current = [...verdicts].map(([id, status]) => status + '\t' + id).sort();
const previous = new Map(existsSync(baselinePath) ? lines(baselinePath).map((line) => [line.slice(line.indexOf('\t') + 1), line.slice(0, line.indexOf('\t'))]) : []);
const lost = [...previous].filter(([id, status]) => rank(verdicts.get(id)) < rank(status)).map(([id]) => id);
const worse = [...previous].filter(([id, status]) => status === 'unsupported' && ['incorrect', 'crashed', 'hung', 'missing', undefined].includes(verdicts.get(id))).map(([id]) => id);
const gained = [...verdicts].filter(([id, status]) => rank(status) > rank(previous.get(id))).length;
console.log('controls ' + checked + '; gained ' + gained + ', lost ' + lost.length + ', refusals that became wrong ' + worse.length);
for (const id of [...lost, ...worse].slice(0, 40)) console.log('regressed: ' + id + ' ' + (verdicts.get(id) ?? 'missing'));
if (update) writeFileSync(baselinePath, current.join('\n') + '\n');
if (lost.length > 0 || worse.length > 0) process.exitCode = 1;
