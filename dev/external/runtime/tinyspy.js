import * as lib from './index.EXT';
const out = [];
const show = (value) => {
  if (typeof value === 'symbol') return 'symbol';
  if (typeof value === 'function') return 'function';
  if (value instanceof Error) return 'Error:' + value.message;
  return JSON.stringify(value);
};
const log = (...values) => out.push(values.map(show).join(' '));
const attempt = (label, work) => {
  try { log(label, work()); } catch (error) { log(label, 'threw', error); }
};

const adder = lib.spy((a, b) => a + b);
log('call', adder(1, 2), adder.called, adder.callCount, adder.calls, adder.results);
adder.nextResult(10);
log('next result', adder(5, 5), adder.results.length);
adder.nextError(new Error('queued'));
attempt('next error', () => adder(1, 1));
log('results', adder.results.map((entry) => entry[0]), adder.returns, adder.length, adder.name);
adder.reset();
log('reset', adder.called, adder.callCount, adder.calls, adder.results);
adder.impl = undefined;
log('no impl', adder(1, 2));
const plain = lib.spy();
log('plain', plain.name, plain.length, plain(7));
attempt('non-function', () => lib.spy(3));

const target = {
  base: 3,
  scale(x) { return x * this.base; },
  get size() { return 11; },
  set size(value) { this.stored = value; },
};
const scale = lib.spyOn(target, 'scale');
log('spyOn', target.scale(4), scale.calls, scale.results, typeof scale.getOriginal());
scale.willCall((x) => x + 100);
log('willCall', target.scale(4), scale.callCount);
scale.restore();
log('restored', target.scale(4), lib.spies.size);
const getter = lib.spyOn(target, { getter: 'size' }, () => 99);
log('getter', target.size, getter.callCount);
getter.restore();
log('getter restored', target.size);
const setter = lib.spyOn(target, { setter: 'size' });
target.size = 5;
log('setter', setter.calls, target.stored);
setter.restore();
attempt('both', () => lib.spyOn(target, { getter: 'size', setter: 'size' }));
attempt('neither', () => lib.spyOn(target, {}));
attempt('missing', () => lib.spyOn(target, 'absent'));
attempt('undefined', () => lib.spyOn(undefined, 'x'));
attempt('primitive', () => lib.spyOn(3, 'x'));

class Box {
  constructor(value) { this.value = value; }
}
const namespace = { Box };
const boxed = lib.spyOn(namespace, 'Box');
const instance = new namespace.Box(8);
log('constructor', instance instanceof Box, instance.value, boxed.calls, boxed.callCount);
lib.restoreAll();
log('restoreAll', namespace.Box === Box, lib.spies.size);

const later = lib.spy(async (x) => x + 1);
log('promise', await later(1), later.results.length);
await Promise.resolve();
log('resolves', later.resolves);
const failing = lib.spy(async () => { throw new Error('late'); });
await failing().catch(() => {});
await Promise.resolve();
log('rejects', failing.resolves);
const internal = lib.createInternalSpy(() => 1);
log('internal', lib.getInternalState(internal).called, internal(), lib.getInternalState(internal).callCount);
console.log(out.join('\n'));
