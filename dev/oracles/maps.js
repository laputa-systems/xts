import { mkdtempSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

function decode(segment) {
  const result = [];
  let value = 0;
  let factor = 1;
  for (const char of segment) {
    const digit = alphabet.indexOf(char);
    if (digit < 0) throw new Error('invalid base64 digit');
    value += (digit % 32) * factor;
    if (digit < 32) {
      result.push(value % 2 ? -Math.floor(value / 2) : value / 2);
      value = 0;
      factor = 1;
    } else {
      factor *= 32;
      if (factor > 2 ** 35) throw new Error('VLQ overflow');
    }
  }
  if (factor !== 1) throw new Error('unterminated VLQ');
  return result;
}

function position(source, marker) {
  const offset = source.indexOf(marker);
  if (offset < 0 || source.indexOf(marker, offset + 1) >= 0) throw new Error('ambiguous marker');
  const prefix = source.slice(0, offset).split(/\r\n|[\r\n\u2028\u2029]/);
  return [prefix.length - 1, prefix[prefix.length - 1].length];
}

function matches(map, code, source, expectedCode, markers) {
  try {
    if (map.version !== 3 || map.file !== 'main.js' || JSON.stringify(map.sources) !== '["main.ts"]' || JSON.stringify(map.names) !== '[]') return false;
    if (code !== expectedCode.join('\n')) return false;
    const segments = map.mappings.split(';');
    if (segments.length !== expectedCode.length || segments.length !== markers.length) return false;
    let line = 0;
    let column = 0;
    for (let index = 0; index < segments.length; index++) {
      const values = decode(segments[index]);
      if (values.length !== 4 || values[0] !== 0 || values[1] !== 0) return false;
      line += values[2];
      column += values[3];
      const [expectedLine, expectedColumn] = position(source, markers[index]);
      if (line !== expectedLine || column !== expectedColumn) return false;
    }
    return true;
  } catch {
    return false;
  }
}

const cases = [
  {
    name: 'unicode-breaks',
    source: '/* 😀 */\u2028const left: number = 4;\u2029 /* 🚀 */ print(left);',
    markers: ['const left', 'print(left)'],
    code: ['const left = 4;', 'print(left);'],
  },
  {
    name: 'crlf-astral',
    source: '/* 😀 */ const first: number = 1;  const second: number = 2;\r\n\r\nprint(second);\r\n',
    markers: ['const first', 'const second', 'print(second)'],
    code: ['const first = 1;', 'const second = 2;', 'print(second);'],
  },
  {
    name: 'mixed-lines',
    source: '// 😀 comment\rconst left: number = 4;\n  const right: number = 5;\r\nprint(left);',
    markers: ['const left', 'const right', 'print(left)'],
    code: ['const left = 4;', 'const right = 5;', 'print(left);'],
  },
];

mkdirSync('.work/tmp', { recursive: true });
const root = mkdtempSync('.work/tmp/maps-');
try {
  for (const item of cases) {
    const project = join(root, item.name);
    mkdirSync(project);
    writeFileSync(join(project, 'main.ts'), item.source);
    const result = Bun.spawnSync(['xsh', 'src/xts.xsh', '--', 'emit', project], { stdout: 'pipe', stderr: 'pipe' });
    if (result.exitCode !== 0 || result.stderr.length) throw new Error(`${item.name}: emit failed: ${result.stderr.toString()}`);
    const artifact = JSON.parse(result.stdout.toString());
    const map = JSON.parse(artifact.sourceMap);
    if (artifact.name !== 'main' || !matches(map, artifact.code, item.source, item.code, item.markers)) throw new Error(`${item.name}: source map mismatch`);
    const changed = { ...map, mappings: `AAAA;${map.mappings.split(';').slice(1).join(';')}` };
    if (matches(changed, artifact.code, item.source, item.code, item.markers)) throw new Error(`${item.name}: wrong location accepted`);
    if (matches({ ...map, mappings: map.mappings + ';' }, artifact.code, item.source, item.code, item.markers)) throw new Error(`${item.name}: extra line accepted`);
    if (matches({ ...map, mappings: `!;${map.mappings.split(';').slice(1).join(';')}` }, artifact.code, item.source, item.code, item.markers)) throw new Error(`${item.name}: malformed VLQ accepted`);
    if (matches(map, artifact.code + '\nprint(0);', item.source, item.code, item.markers)) throw new Error(`${item.name}: changed output accepted`);
    console.log(`${item.name}: emitted map and four corruption controls passed`);
  }
} finally {
  rmSync(root, { recursive: true, force: true });
}
