import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const [, , deps, left, right] = process.argv;
const acorn = await import(pathToFileURL(join(deps, 'node_modules/acorn/dist/acorn.mjs')));
const tokens = (file) => {
  const out = [];
  for (const token of acorn.tokenizer(readFileSync(file, 'utf8'), { ecmaVersion: 'latest', sourceType: 'module', allowHashBang: true })) {
    out.push(token.type.label + ':' + (token.value === undefined ? '' : String(token.value)));
  }
  return out;
};
const a = tokens(left);
const b = tokens(right);
let at = 0;
while (at < a.length && at < b.length && a[at] === b[at]) at++;
if (at === a.length && at === b.length) {
  console.log('equal ' + a.length);
} else {
  console.log('differ at token ' + at + ' of ' + a.length + ' and ' + b.length + ': ' + JSON.stringify(a.slice(Math.max(0, at - 3), at + 6)) + ' against ' + JSON.stringify(b.slice(Math.max(0, at - 3), at + 6)));
  process.exitCode = 1;
}
