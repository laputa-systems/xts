import { cpSync, existsSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { basename, dirname, join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { evaluator } from './judge.mjs';
import { run } from './lib.mjs';
import { answer, kind } from './reference.mjs';

const usage = 'usage: node dev/corpus/probe.mjs WORK ACORN XSH TSC SCRATCH case CASE[#FILE] | why CASE[#FILE] | try FILE...';
const [work, acornPath, xsh, tsc, scratch, action, ...inputs] = process.argv.slice(2);
if (inputs.length === 0 || !['case', 'why', 'try'].includes(action) || (action !== 'try' && inputs.length !== 1)) {
  console.error(usage);
  process.exit(2);
}
const { judge } = evaluator(await import(pathToFileURL(acornPath)));
const pins = JSON.parse(readFileSync(new URL('./pins.json', import.meta.url), 'utf8'));
const place = join(resolve(scratch), 'probe-' + process.pid);

function records() {
  return readFileSync(join(work, 'oracle.jsonl'), 'utf8').trimEnd().split('\n').map((line) => JSON.parse(line));
}

async function candidate(root, tree, index) {
  const ended = await run(xsh, ['dev/corpus/candidate.xsh', '--', resolve(root), String(index), '1'], { cwd: tree, env: { ...process.env, XSH_MODULE_PATH: '.' }, timeout: 120000 });
  if (ended.expired || ended.code !== 0) throw new Error(ended.expired ? 'XTS gave no result in 120 s' : ended.stderr);
  return JSON.parse(ended.stdout).units;
}

function instrumented() {
  const tree = join(place, 'tree');
  mkdirSync(join(tree, 'dev/corpus'), { recursive: true });
  cpSync('src', join(tree, 'src'), { recursive: true });
  const printer = join(tree, 'src/emit/printer.xsh');
  const lines = readFileSync(printer, 'utf8').split('\n').map((line, at) => line.replaceAll('Err(Unsupported)', 'Err(Refused(' + (at + 1) + '))'));
  const text = lines.join('\n');
  const declared = text.replace('InvalidSpan, Unsupported }', 'InvalidSpan, Unsupported, Refused(Int) }');
  if (declared === text) throw new Error('printer.xsh no longer declares its failures as this probe expects');
  writeFileSync(printer, declared);
  const runner = readFileSync('dev/corpus/candidate.xsh', 'utf8');
  const traced = runner
    .replace('type Row =', 'pure origin(result: Result[printer.Output, printer.Failure]) -> Str {\n  match result {\n    Err(.Refused(line)) => f"refused at src/emit/printer.xsh:{line}"\n    else => ""\n  }\n}\n\ntype Row =')
    .replace('code: "unprinted", start: 0, output: null)', 'code: "unprinted", start: 0, output: null, message: origin(printer.emit(file, false, exports.proven_bindings(project, file))))');
  if (traced.split('origin(').length !== 3) throw new Error('candidate.xsh no longer has the rows this probe expects');
  writeFileSync(join(tree, 'dev/corpus/candidate.xsh'), traced);
  return tree;
}

function report(record, rows, root, only) {
  let passed = true;
  for (const unit of record.units) {
    if (!['source', 'jsx', 'declaration'].includes(unit.kind) || (only !== undefined && unit.name !== only)) continue;
    const path = join(root, 'cases', record.id, 'src', unit.name);
    const bytes = existsSync(path) ? readFileSync(path) : Buffer.alloc(0);
    const row = rows.find(({ name }) => name === unit.name);
    const verdicts = judge(record, unit, row, bytes);
    passed &&= verdicts.every(([, status]) => status === 'pass' || status === 'rejected');
    console.log('== ' + record.id + '#' + unit.name + '\n' + verdicts.map(([profile, status, detail]) => profile + ' ' + status + (detail === '' ? '' : ': ' + detail)).join('\n'));
    console.log('source: ' + path);
    console.log('tsc syntax errors: ' + (unit.syntax.join(' ') || 'none') + '\ntsc errors: ' + (unit.all === null ? 'not checked' : unit.all.join(' ') || 'none'));
    if (row.code !== '') {
      const before = bytes.subarray(0, row.start).toString('utf8');
      const from = before.lastIndexOf('\n') + 1;
      const rest = bytes.subarray(row.start).toString('utf8').split('\n')[0];
      console.log('XTS: ' + row.code + (row.message === '' ? '' : ' ' + row.message) + ' at ' + (before.split('\n').length) + ':' + (before.length - from + 1) + '\n  ' + before.slice(from) + '>>>' + rest);
    } else if (unit.kind !== 'declaration') {
      console.log('--- tsc prints\n' + (unit.code ?? '(nothing)') + '\n--- XTS prints\n' + row.output);
    } else {
      console.log('XTS: accepts it');
    }
  }
  return passed;
}

try {
  if (action === 'try') {
    const entries = inputs.map((path, at) => ({ id: String(at), units: [{ name: basename(path), kind: kind(basename(path)) }], path }));
    const answers = [];
    for (const entry of entries) {
      const home = join(place, 'cases', entry.id);
      const target = join(home, 'src', entry.units[0].name);
      mkdirSync(dirname(target), { recursive: true });
      writeFileSync(target, readFileSync(entry.path));
      answers.push(await answer(tsc, pins.flags, entry, home));
    }
    writeFileSync(join(place, 'cases.json'), JSON.stringify(entries.map(({ id, units }) => ({ id, units }))));
    for (const [at, record] of answers.entries()) if (!report(record, await candidate(place, '.', at), place)) process.exitCode = 1;
  } else {
    const [id, only] = inputs[0].split('#');
    const oracle = records();
    const index = oracle.findIndex((record) => record.id === id);
    if (index === -1) throw new Error('no case is called ' + id);
    const root = resolve(work);
    if (!existsSync(join(root, 'cases.json'))) throw new Error('run the score once first');
    if (!report(oracle[index], await candidate(root, action === 'why' ? instrumented() : '.', index), root, only)) process.exitCode = 1;
  }
} catch (error) {
  console.error(error.message);
  process.exitCode = 2;
} finally {
  rmSync(place, { recursive: true, force: true });
}
