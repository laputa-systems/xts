export function evaluator(acorn) {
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
  const module_position = (left, at) =>
    left[at - 1] === 'name:from' ||
    left[at - 1] === 'import:import' ||
    (left[at - 1] === '(:' && left[at - 2] === 'import:import' && left[at - 3] !== '.:' && left[at - 3] !== '?.:?.');

  function difference(expected, actual) {
    const left = tokens(expected);
    const right = tokens(actual);
    let at = 0;
    while (at < left.length && at < right.length) {
      const suffixed = left[at] !== right[at] && specifier(left[at]) && right[at] === left[at] + '.js' && module_position(left, at);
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
    else if (typeof row.output === 'string') {
      const differs = difference(unit.code, row.output);
      if (differs === '') verdicts.push([profile, 'pass', '']);
      else if (at !== '' && unit.all.includes(at)) verdicts.push([profile, 'rejected', (unit.all[0] ?? 'accepted').split('@')[0] + ' | ' + row.code]);
      else verdicts.push([profile, 'incorrect', differs]);
    }
    else if (at !== '') verdicts.push([profile, unit.all.includes(at) ? 'rejected' : 'incorrect', (unit.all[0] ?? 'accepted').split('@')[0] + ' | ' + row.code]);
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
      [status({ code: 'TS1100', start: 4, output: null }), 'rejected'],
      [status({ code: 'TS1100', start: 5, output: null }), 'incorrect'],
      [status({ code: 'TS1100', start: 4, output: null }, { ...unit, all: null }), 'reference-failure'],
      [status({ code: 'TS1100', start: 4 }), 'pass'],
      [judge(record, unit, { ...row, code: 'TS1100', start: 4 }, source)[1][1], 'pass'],
      [status({ code: 'TS1100', start: 4, output: 'let a=2; export{};' }), 'rejected'],
      [status({ code: 'TS1100', start: 5, output: 'let a=2; export{};' }), 'incorrect'],
      [status({ code: 'TS1100', start: 4, output: 'let a=2; export{};' }, { ...unit, all: null }), 'reference-failure'],
      [status({}, broken), 'incorrect'],
      [status({ code: 'TS1005', start: 11 }, broken), 'pass'],
      [status({ code: 'TS1005', start: 12 }, broken), 'incorrect'],
      [status({}, { ...unit, code: 'import "./b";' }), 'incorrect'],
      [status({ output: 'import "./b.js";' }, { ...unit, code: 'import "./b";' }), 'pass'],
      [status({ output: 'f("./b.jsx");' }, { ...unit, code: 'f("./b");' }), 'incorrect'],
      [status({ output: 'f("./b.js");' }, { ...unit, code: 'f("./b");' }), 'incorrect'],
      [status({ output: 'obj.import("./b.js");' }, { ...unit, code: 'obj.import("./b");' }), 'incorrect'],
      [status({ output: 'a?.import("./b.js");' }, { ...unit, code: 'a?.import("./b");' }), 'incorrect'],
      [status({ output: 'import("./b.js");' }, { ...unit, code: 'import("./b");' }), 'pass'],
      [status({ output: 'import x from "./b.js";' }, { ...unit, code: 'import x from "./b";' }), 'pass'],
      [status({ output: 'export { x } from "./b.js";' }, { ...unit, code: 'export { x } from "./b";' }), 'pass'],
      [status({ output: 'x = "./b.js";' }, { ...unit, code: 'x = "./b";' }), 'incorrect'],
      [judge(record, unit, row, source)[1][1], 'incorrect'],
      [judge(record, { ...unit, all: ['TS2300@1:5', 'TS1100@1:5'] }, { ...row, code: 'TS2300', start: 4 }, source)[1][1], 'unsupported'],
      [judge(record, unit, { ...row, code: 'TS2300', start: 4 }, source)[1][1], 'incorrect'],
    ];
    const wrong = expected.findIndex(([found, wanted]) => found !== wanted);
    if (wrong !== -1) throw new Error('control ' + wrong + ' gave ' + expected[wrong][0]);
    return expected.length;
  }

  return { judge, controls };
}
