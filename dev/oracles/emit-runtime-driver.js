import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const module = await import(pathToFileURL(resolve(Bun.argv[2])).href);
if (Bun.argv[3] === 'utilities') {
  const object = {};
  module.defineValue(object, 'item', 7);
  let error = '';
  try { module.ensure(false, 'required'); } catch (caught) { error = caught.message; }
  module.ensure(true, 'unused');
  console.log(JSON.stringify([module.isType('string', 'x'), module.isType('number', 'x'), object.item, Object.keys(object).length, error]));
} else if (Bun.argv[3] === 'arrows') {
  const functions = [];
  const obj = { use(fn) { functions.push(fn); }, read(receiver, key) { return receiver[key]; }, value: 41 };
  module.attach(obj);
  const state = { ok: true, n: 5, list: [1] };
  functions[0](state);
  console.log(JSON.stringify([state, functions[1](obj, 'value')]));
} else if (Bun.argv[3] === 'asi') {
  console.log(String(module.value(17)));
} else if (Bun.argv[3] === 'precedence') {
  console.log(JSON.stringify([module.differs(1, 1), module.differs(1, 2)]));
} else if (Bun.argv[3] === 'objects') {
  let calls = 0;
  const result = module.default(42, () => ++calls);
  console.log(JSON.stringify([Object.keys(result), result.value, result.first, result.nested.next, calls, result.later(), calls]));
} else {
  throw new Error('unknown fixture');
}
