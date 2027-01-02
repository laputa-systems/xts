import { existsSync, readFileSync, rmSync } from 'node:fs';
import { join, posix } from 'node:path';
import { run } from './lib.mjs';

const position = /^(.*)\((\d+),(\d+)\): error (TS\d+): /;

export function kind(name) {
  if (/\.d\.([^/]+\.)?[mc]?ts$/.test(name)) return 'declaration';
  if (name.endsWith('.tsx')) return 'jsx';
  if (/\.[mc]?ts$/.test(name)) return 'source';
  if (/\.[mc]?jsx?$/.test(name)) return 'javascript';
  return 'asset';
}

export async function answer(tsc, pinned, entry, home) {
  const flags = ['--ignoreConfig', '--pretty', 'false', ...pinned];
  const inputs = entry.units.filter((unit) => ['source', 'jsx', 'declaration'].includes(unit.kind)).map((unit) => unit.name);
  const record = { id: entry.id, units: entry.units.map(({ name, kind }) => ({ name, kind })), failure: '' };
  if (inputs.length === 0) return record;
  const options = { cwd: join(home, 'src'), timeout: 60000 };
  const syntax = await run(tsc, [...flags, '--noCheck', '--rootDir', '.', '--outDir', '../out', ...inputs.map((name) => './' + name)], options);
  const collect = (text) => {
    const found = {};
    for (const line of text.split('\n')) {
      const match = position.exec(line);
      if (match) (found[posix.normalize(match[1])] ??= []).push(match[4] + '@' + match[2] + ':' + match[3]);
    }
    return found;
  };
  const syntactic = collect(syntax.stdout);
  const clean = inputs.filter((name) => syntactic[name] === undefined);
  const checked = clean.length === 0 ? { ...syntax, stdout: '' } : await run(tsc, [...flags, '--noEmit', '--rootDir', '.', ...clean.map((name) => './' + name)], options);
  for (const [label, result] of [['emit', syntax], ['check', checked]]) {
    if (result.expired || result.signal !== null || /^(panic|fatal error):/m.test(result.stderr)) record.failure ||= label + (result.expired ? ' timed out' : ' crashed');
  }
  const every = collect(checked.stdout);
  // tsc did not check a program whose root input's syntax errors reappear in the check pass. An
  // imported asset with syntax errors (a .json file) reports them under its own name, not as a
  // root input, so it does not mark the clean roots unchecked.
  const unchecked = inputs.some((name) => syntactic[name] !== undefined && every[name] !== undefined);
  for (const unit of record.units) {
    if (!inputs.includes(unit.name)) continue;
    unit.syntax = syntactic[unit.name] ?? [];
    unit.all = unit.syntax.length > 0 || unchecked ? null : every[unit.name] ?? [];
    const output = join(home, 'out', unit.name.replace(/\.([mc]?)tsx?$/, unit.kind === 'jsx' ? '.jsx' : '.$1js'));
    unit.code = unit.kind !== 'declaration' && existsSync(output) ? readFileSync(output, 'utf8') : null;
  }
  rmSync(join(home, 'out'), { recursive: true, force: true });
  return record;
}
