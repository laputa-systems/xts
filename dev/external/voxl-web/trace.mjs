import { readFileSync } from 'node:fs';

const intrinsics = new Set(['Object', 'Function', 'Array', 'Number', 'Boolean', 'String', 'Symbol', 'Date', 'Promise', 'RegExp', 'Error', 'EvalError', 'RangeError', 'ReferenceError', 'SyntaxError', 'TypeError', 'URIError', 'AggregateError', 'JSON', 'Math', 'Reflect', 'Proxy', 'Map', 'Set', 'WeakMap', 'WeakSet', 'WeakRef', 'BigInt', 'ArrayBuffer', 'SharedArrayBuffer', 'DataView', 'Atomics', 'Int8Array', 'Uint8Array', 'Uint8ClampedArray', 'Int16Array', 'Uint16Array', 'Int32Array', 'Uint32Array', 'Float32Array', 'Float64Array', 'BigInt64Array', 'BigUint64Array', 'Intl', 'isNaN', 'isFinite', 'parseInt', 'parseFloat', 'encodeURIComponent', 'decodeURIComponent', 'encodeURI', 'decodeURI', 'globalThis', 'undefined', 'NaN', 'Infinity', 'eval', 'arguments']);
const [, , path, limit = '20000'] = process.argv;
const events = [];
const note = (...parts) => {
  events.push(parts.join(' '));
  if (events.length > Number(limit)) throw new RangeError('trace limit');
};
const stubs = new Map();
const callbacks = [];
let registered = null;

function digest(values) {
  let hash = 7;
  for (const value of values) hash = (Math.imul(hash, 31) + Math.round(Number(value) * 1e6)) | 0;
  return hash;
}

function describe(value, depth = 0) {
  if (typeof value === 'function') return value.__path ?? 'function';
  if (value === null || typeof value !== 'object') return typeof value === 'string' ? JSON.stringify(value) : String(value);
  if (value.__path) return value.__path;
  if (value instanceof ArrayBuffer) return 'ArrayBuffer(' + value.byteLength + ')#' + digest(new Uint8Array(value));
  if (ArrayBuffer.isView(value)) return value.constructor.name + '(' + value.length + ')#' + digest(value);
  if (depth > 3) return 'deep';
  if (Array.isArray(value)) return '[' + value.map((item) => describe(item, depth + 1)).join(',') + ']';
  return '{' + Object.keys(value).sort().map((key) => key + ':' + describe(value[key], depth + 1)).join(',') + '}';
}

function stub(name) {
  if (stubs.has(name)) return stubs.get(name);
  const target = function () {};
  const proxy = new Proxy(target, {
    get(held, key) {
      if (key === 'prototype') return held.prototype;
      if (key === '__path') return name;
      if (key === Symbol.toPrimitive) return () => 0;
      if (key === Symbol.iterator) return function* () { yield stub(name + '[0]'); };
      if (typeof key === 'symbol') return undefined;
      note('get', name + '.' + key);
      return stub(name + '.' + key);
    },
    has: () => true,
    set(held, key, value) {
      note('set', name + '.' + String(key), describe(value));
      return true;
    },
    apply(held, self, args) {
      note('call', name, args.map((arg) => describe(arg)).join(','));
      for (const arg of args) if (typeof arg === 'function' && !arg.__path) callbacks.push([name, arg]);
      if (name === 'registerProcessor') registered = args;
      return stub(name + '()');
    },
    construct(held, args, derived) {
      note('new', name, args.map((arg) => describe(arg)).join(','));
      if (derived === proxy) return stub(name + '#new');
      const made = Reflect.construct(function () {}, [], derived);
      made.port = stub(name + '#port');
      return made;
    },
  });
  stubs.set(name, proxy);
  return proxy;
}

const scope = new Proxy({}, {
  has: (held, key) => typeof key === 'string' && !intrinsics.has(key),
  get: (held, key) => (key === Symbol.unscopables ? undefined : stub(String(key))),
  set(held, key, value) {
    note('assign', String(key), describe(value));
    return true;
  },
});

function attempt(label, action) {
  try {
    const result = action();
    note(label, 'returned', describe(result));
  } catch (error) {
    note(label, 'threw', error && error.constructor ? error.constructor.name : typeof error);
    if (process.env.TRACE_ERRORS) console.error(label, error && error.stack ? error.stack.split('\n').slice(0, 3).join(' | ') : error);
  }
}

const buffer = Uint8Array.from({ length: 64 }, (_, index) => (index * 7) % 256).buffer;
const sine = (length) => Float32Array.from({ length }, (_, index) => Math.sin(index / 9));
const shapes = [
  { data: { port: stub('data.port'), l: sine(4800), r: sine(4800), type: 'x' } },
  { data: { t: 'init', canvas: stub('canvas'), url: 'ws://host/ws', presentToMain: false } },
  { data: { t: 'video', on: true } },
  { data: { t: 'send', d: 'hello' } },
  { data: { t: 'sendBin', d: new ArrayBuffer(8) } },
  { data: { t: 'audioPort', port: stub('data.port') } },
  { data: buffer },
  { data: '{"t":"ping"}' },
  { key: 'a', code: 'KeyA', clientX: 10, clientY: 20, button: 0, buttons: 1, deltaY: 3, pointerId: 1, touches: [] },
];
const event = (shape) => ({ type: 'x', key: 'a', code: 'KeyA', clientX: 10, clientY: 20, button: 0, buttons: 1, deltaY: 3, pointerId: 1, touches: [], target: stub('event.target'), preventDefault() {}, stopPropagation() {}, ...shape });

function fire() {
  for (let round = 0; round < 4 && callbacks.length > 0; round++) {
    for (const [owner, callback] of callbacks.splice(0)) {
      shapes.forEach((shape, index) => attempt('callback-' + owner + '-' + index, () => callback(event(shape))));
    }
  }
}

const source = readFileSync(path, 'utf8');
const run = new Function('scope', 'with (scope) {\n' + source + '\n}');
attempt('load', () => run(scope));
if (registered) {
  const [name, processor] = registered;
  note('registered', describe(name));
  const instance = new processor();
  fire();
  const frame = (offset) => Float32Array.from({ length: 128 }, (_, index) => ((index + offset) % 17) / 17 - 0.5);
  for (let round = 0; round < 14; round++) {
    const inputs = [[frame(round), frame(round + 3)]];
    const outputs = [[new Float32Array(128), new Float32Array(128)]];
    attempt('process-' + round, () => (processor.prototype.process.length === 1 ? instance.process(inputs) : instance.process(inputs, outputs)));
    note('outputs', describe(outputs));
  }
} else {
  fire();
}
console.log(events.join('\n'));
console.log('events ' + events.length);
