import { mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { dirname, join, posix, relative } from 'node:path';
import { pool, run, sha256 } from './lib.mjs';
import { answer, kind } from './reference.mjs';

const usage = 'usage: node dev/corpus/oracle.mjs ARCHIVE TSC WORK [JOBS]';
const [archive, tsc, work, jobs = '4'] = process.argv.slice(2);
if (work === undefined || !/^[1-9][0-9]*$/.test(jobs)) {
  console.error(usage);
  process.exit(2);
}
const pins = JSON.parse(readFileSync(new URL('./pins.json', import.meta.url), 'utf8'));
if (sha256(readFileSync(archive)) !== pins.archive_sha256) throw new Error('the archive is not the pinned TypeScript archive');
const version = (await run(tsc, ['--version'], { timeout: 20000 })).stdout.trim();
if (version !== pins.tsc_version) throw new Error('unexpected tsc: ' + version);

const suites = join(work, 'suites');
const cases = join(work, 'cases');
rmSync(suites, { recursive: true, force: true });
rmSync(cases, { recursive: true, force: true });
mkdirSync(suites, { recursive: true });
const root = 'TypeScript-' + pins.commit + '/tsc/testdata/tests/cases';
const unpacked = await run('tar', ['-xzf', archive, '-C', suites, '--strip-components', '5', ...pins.suites.map((suite) => root + '/' + suite)], { timeout: 300000 });
if (unpacked.code !== 0) throw new Error(unpacked.stderr);

function walk(directory) {
  return readdirSync(directory, { withFileTypes: true }).flatMap((entry) => {
    const path = join(directory, entry.name);
    return entry.isDirectory() ? walk(path) : [path];
  });
}

function split(id, bytes) {
  const text = bytes.toString('utf8');
  if (!/^\/\/\s*@filename\s*:/im.test(text)) return [{ name: posix.basename(id), data: bytes }];
  const units = [];
  for (const line of text.split(/(?<=\n)/)) {
    const directive = /^\/\/\s*@filename\s*:\s*(.+?)\s*$/i.exec(line);
    if (directive) units.push({ name: directive[1], data: '' });
    else if (units.length > 0) units.at(-1).data += line;
  }
  return units;
}

const manifest = walk(suites).sort().map((path) => {
  const id = relative(suites, path).split('\\').join('/');
  const taken = new Set();
  const units = split(id, readFileSync(path)).map((unit) => {
    let name = posix.normalize('/' + unit.name.replaceAll('\\', '/').replace(/^[a-z]:/i, '')).slice(1);
    while (taken.has(name.toLowerCase())) name = 'again/' + name;
    taken.add(name.toLowerCase());
    return { name, kind: kind(name), data: unit.data };
  });
  return { id, units };
});

const records = [];
await pool(manifest, Number(jobs), async (entry) => {
  const home = join(cases, entry.id);
  for (const unit of entry.units) {
    if (posix.basename(unit.name) === 'tsconfig.json') continue;
    const path = join(home, 'src', unit.name);
    mkdirSync(dirname(path), { recursive: true });
    writeFileSync(path, unit.data);
  }
  records.push(await answer(tsc, pins.flags, entry, home));
});
records.sort((a, b) => (a.id < b.id ? -1 : 1));
const text = records.map((record) => JSON.stringify(record)).join('\n') + '\n';
writeFileSync(join(work, 'oracle.jsonl'), text);
const digest = sha256(text);
console.log(records.length + ' cases, ' + records.reduce((total, record) => total + record.units.length, 0) + ' units, oracle sha256 ' + digest);
if (pins.oracle_sha256 !== digest) {
  console.log('the pinned oracle digest is ' + (pins.oracle_sha256 || 'not recorded'));
  process.exitCode = 1;
}
