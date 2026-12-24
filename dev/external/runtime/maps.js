import { readFileSync } from 'node:fs';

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

function encode(values) {
  let text = '';
  for (const value of values) {
    let rest = value < 0 ? (-value << 1) | 1 : value << 1;
    do {
      let digit = rest & 31;
      rest >>>= 5;
      if (rest > 0) digit |= 32;
      text += alphabet[digit];
    } while (rest > 0);
  }
  return text;
}

function lineStarts(source) {
  const starts = [0];
  for (let index = 0; index < source.length; index++) {
    const unit = source[index];
    if (unit === '\r' && source[index + 1] === '\n') index++;
    if (unit === '\r' || unit === '\n' || unit === '\u2028' || unit === '\u2029') starts.push(index + 1);
  }
  return starts;
}

function escape(name) {
  return name.replace(/[$]/g, '\\$&');
}

function sourcePattern(code) {
  let match;
  if ((match = /^import \{ (?:\w+ as )?(\w+) \} from /.exec(code))) return new RegExp('^import\\b[^;]*\\b' + escape(match[1]) + '\\b');
  if (/^import "/.test(code)) return /^import\s*['"]/;
  if (/^export \* from /.test(code)) return /^export\s*\*/;
  if (/^export \{ .* \} from /.test(code)) return /^export\s*\{/;
  if ((match = /^export default function (\w+)\(/.exec(code))) return new RegExp('^export\\s+default\\s+function\\s+' + escape(match[1]) + '\\b');
  if ((match = /^(export )?async function (\w+)\(/.exec(code))) return new RegExp('^(?:export\\s+)?async\\s+function\\s+' + escape(match[2]) + '\\b');
  if ((match = /^export function (\w+)\(/.exec(code))) return new RegExp('^export\\s+function\\s+' + escape(match[1]) + '\\b');
  if (/^export default class (?:extends\b|\{)/.test(code)) return /^export\s+default\s+class\b/;
  if ((match = /^(export )?(default )?class (\w+)/.exec(code))) return new RegExp('^(?:export\\s+(?:default\\s+)?)?(?:abstract\\s+)?class\\s+' + escape(match[3]) + '\\b');
  if ((match = /^(?:export )?var (\w+);$/.exec(code))) return new RegExp('^(?:export\\s+)?(?:var|(?:const\\s+)?enum|namespace)\\s+' + escape(match[1]) + '\\b');
  if ((match = /^\(function ?\((\w+)\) .*\(\1 \|\| \(\1 = \{\}\)\);$/.exec(code))) return new RegExp('^(?:export\\s+)?(?:(?:const\\s+)?enum|namespace)\\s+' + escape(match[1]) + '\\b');
  if ((match = /^(?:export )?(async )?function\* (\w+)\(/.exec(code))) return new RegExp('^(?:export\\s+)?' + (match[1] ? 'async\\s+' : '') + 'function\\s*\\*\\s*' + escape(match[2]) + '\\b');
  if ((match = /^(export )?(?:let|const|var) (\w+)/.exec(code))) return new RegExp('^(?:export\\s+)?(?:let|const|var)\\s+' + escape(match[2]) + '\\b');
  if (/^(?:export )?(?:let|const|var) /.test(code)) return /^(?:export\s+)?(?:let|const|var)\s*[{[]/;
  if ((match = /^function (\w+)\(/.exec(code))) return new RegExp('^function\\s+' + escape(match[1]) + '\\b');
  if ((match = /^import (\w+) from /.exec(code))) return new RegExp('^import\\s+(?:type\\s+)?' + escape(match[1]) + '\\b');
  if ((match = /^import \* as (\w+) from /.exec(code))) return new RegExp('^import\\b[^{;]*\\*\\s*as\\s+' + escape(match[1]) + '\\b');
  if (/^export \{ .* \};$/.test(code)) return /^export\s*(?:type\s*)?\{/;
  if (/^export default /.test(code)) return /^export\s+default\b/;
  if (/^(['"])use strict\1;$/.test(code)) return /^(['"])use strict\1/;
  return null;
}

function check(entry, mappings) {
  try {
    return inspect(entry, mappings);
  } catch (error) {
    return error.message;
  }
}

function inspect(entry, mappings) {
  const code = entry.code === '' ? [] : entry.code.split(/\r\n|[\n\r\u2028\u2029]/);
  const segments = mappings === '' ? [] : mappings.split(';');
  if (segments.length !== code.length) return 'line count ' + code.length + ' != segment count ' + segments.length;
  const starts = lineStarts(entry.source);
  let line = 0;
  let column = 0;
  let previous = -1;
  for (let index = 0; index < segments.length; index++) {
    const values = decode(segments[index]);
    if (values.length !== 4 || values[0] !== 0 || values[1] !== 0) return 'segment ' + index + ' is not a single source position';
    line += values[2];
    column += values[3];
    if (line < 0 || line >= starts.length) return 'segment ' + index + ' leaves the source';
    const offset = starts[line] + column;
    if (offset < previous) return 'segment ' + index + ' moves backwards';
    const advanced = offset > previous;
    previous = offset;
    if (code[index] === 'export {};' && index === segments.length - 1 && offset === entry.source.length) continue;
    const hashbang = code[0].startsWith('#!') && entry.source.startsWith('#!');
    if (index === 0 && hashbang && offset === 0 && code[0] === entry.source.split(/\r\n|[\n\r\u2028\u2029]/)[0]) continue;
    if (code[index] === '"use strict";' && offset === 0 && index === (hashbang ? 1 : 0) && !entry.source.startsWith('"use strict"', 0)) continue;
    const pattern = sourcePattern(code[index]);
    if (pattern === null) {
      const head = /^[A-Za-z_$][\w$]*/.exec(code[index]);
      if (head !== null && advanced && entry.source.startsWith(head[0], offset) && !/[\w$]/.test(entry.source[offset + head[0].length] ?? '')) continue;
      if (index === 0 || column !== 0) return 'line ' + index + ' has no source pattern and is not a continuation at a line start';
      const interpolation = code[index].indexOf('${');
      const stops = [interpolation, code[index].indexOf(' ')].filter((stop) => stop > 0);
      const width = interpolation === 0 ? 2 : Math.min(code[index].length, ...stops);
      if (width === 0 || entry.source.slice(offset, offset + width) !== code[index].slice(0, width)) return 'continuation ' + index + ' maps to ' + JSON.stringify(entry.source.slice(offset, offset + 24)) + ' for ' + JSON.stringify(code[index].slice(0, 32));
      continue;
    }
    if (!pattern.test(entry.source.slice(offset))) return 'segment ' + index + ' maps to ' + JSON.stringify(entry.source.slice(offset, offset + 24)) + ' for ' + JSON.stringify(code[index].slice(0, 32));
  }
  return '';
}

if (check({code: '"use strict";\nf(1);', source: 'f(1);'}, 'AAAA;AAAA') !== '') throw new Error('synthetic prologue rejected');
if (check({code: '#!x\n"use strict";\nf(1);', source: '#!x\nf(1);'}, 'AAAA;AAAA;AACA') !== '') throw new Error('synthetic shebang rejected');
if (check({code: 'f(1);\n"use strict";', source: 'f(1);\ng(2);'}, 'AAAA;AAAA') === '') throw new Error('late prologue accepted');
if (check({code: '"use strict";\nf(1);', source: 'g();\nf(1);'}, 'AACA;AAAA') === '') throw new Error('moved prologue accepted');
if (check({code: 'var E;\n(function (E) { })(E || (E = {}));', source: 'enum E { }'}, 'AAAA;AAAA') !== '') throw new Error('enum rejected');
if (check({code: 'var E;\n(function (E) { })(E || (E = {}));', source: 'enum F { }'}, 'AAAA;AAAA') === '') throw new Error('enum of another name accepted');
if (check({code: 'var E;\n(function (E) { })(E || (E = {}));', source: 'enum E { }\nenum F { }'}, 'AAAA;AACA') === '') throw new Error('enum body of another name accepted');
if (check({code: 'function* g() { }', source: 'function g() { }'}, 'AAAA') === '') throw new Error('generator over a plain function accepted');
const repeated = 'const a = 1;\nf(1);\nf(2);\nexport {};';
if (check({code: repeated, source: repeated}, 'AAAA;AACA;AAAA;AAEA') === '') throw new Error('repeated head accepted');
if (check({code: 'f(1);\nexport {};', source: 'f(1);\n'}, 'AAAA;AACA') !== '') throw new Error('synthetic module marker rejected');
if (check({code: 'f(1);\nexport {};', source: 'f(1);\nexport {};\nf(2);'}, 'AAAA;AAAA') === '') throw new Error('unmoved marker accepted');

const entries = JSON.parse(readFileSync(process.argv[2], 'utf8'));
let lines = 0;
for (const entry of entries) {
  const problem = check(entry, entry.mappings);
  if (problem) throw new Error(entry.name + ': ' + problem);
  lines += entry.code === '' ? 0 : entry.code.split(/\r\n|[\n\r\u2028\u2029]/).length;
  const segments = entry.mappings.split(';');
  if (segments.length > 1) {
    const moved = segments.slice();
    const last = decode(moved[moved.length - 1]);
    last[3] += 1;
    moved[moved.length - 1] = encode(last);
    if (check(entry, moved.join(';')) === '') throw new Error(entry.name + ': moved segment accepted');
    if (check(entry, segments.slice(0, -1).join(';')) === '') throw new Error(entry.name + ': missing segment accepted');
    if (check(entry, entry.mappings + ';AAAA') === '') throw new Error(entry.name + ': extra segment accepted');
    if (check(entry, '!' + entry.mappings.slice(1)) === '') throw new Error(entry.name + ': malformed VLQ accepted');
  }
}
console.log(entries.length + ' maps, ' + lines + ' statement positions');
