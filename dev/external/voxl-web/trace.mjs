import { readFileSync } from 'node:fs';

const intrinsics = new Set(['Object', 'Function', 'Array', 'Number', 'Boolean', 'String', 'Symbol', 'Date', 'Promise', 'RegExp', 'Error', 'EvalError', 'RangeError', 'ReferenceError', 'SyntaxError', 'TypeError', 'URIError', 'AggregateError', 'JSON', 'Math', 'Reflect', 'Proxy', 'Map', 'Set', 'WeakMap', 'WeakSet', 'WeakRef', 'BigInt', 'ArrayBuffer', 'SharedArrayBuffer', 'DataView', 'Atomics', 'Int8Array', 'Uint8Array', 'Uint8ClampedArray', 'Int16Array', 'Uint16Array', 'Int32Array', 'Uint32Array', 'Float32Array', 'Float64Array', 'BigInt64Array', 'BigUint64Array', 'Intl', 'isNaN', 'isFinite', 'parseInt', 'parseFloat', 'encodeURIComponent', 'decodeURIComponent', 'encodeURI', 'decodeURI', 'globalThis', 'undefined', 'NaN', 'Infinity', 'eval', 'arguments']);
// Web platform names a bundle may use: each is a recording stub. Any other name resolves like a real global, so a name nothing declares is a ReferenceError and a sloppy assignment to one leaves a global behind.
const platform = new Set(['window', 'self', 'document', 'location', 'navigator', 'history', 'screen', 'console', 'performance', 'localStorage', 'sessionStorage', 'indexedDB', 'crypto', 'caches', 'fetch', 'XMLHttpRequest', 'WebSocket', 'Worker', 'SharedWorker', 'MessageChannel', 'MessagePort', 'BroadcastChannel', 'URL', 'URLSearchParams', 'Blob', 'File', 'FileReader', 'FormData', 'Headers', 'Request', 'Response', 'TextEncoder', 'TextDecoder', 'AbortController', 'Event', 'EventTarget', 'CustomEvent', 'KeyboardEvent', 'MouseEvent', 'PointerEvent', 'TouchEvent', 'WheelEvent', 'ResizeObserver', 'MutationObserver', 'IntersectionObserver', 'DOMException', 'DOMRect', 'OffscreenCanvas', 'ImageData', 'ImageBitmap', 'createImageBitmap', 'VideoDecoder', 'VideoFrame', 'EncodedVideoChunk', 'AudioDecoder', 'AudioData', 'EncodedAudioChunk', 'AudioContext', 'AudioWorkletNode', 'AudioWorkletProcessor', 'registerProcessor', 'MediaStream', 'MediaStreamTrack', 'MediaStreamTrackGenerator', 'MediaRecorder', 'ClipboardItem', 'setTimeout', 'clearTimeout', 'setInterval', 'clearInterval', 'requestAnimationFrame', 'cancelAnimationFrame', 'requestIdleCallback', 'matchMedia', 'getComputedStyle', 'devicePixelRatio', 'innerWidth', 'innerHeight', 'sampleRate', 'currentTime', 'currentFrame', 'structuredClone', 'atob', 'btoa', 'alert', 'confirm', 'prompt', 'queueMicrotask', 'postMessage', 'addEventListener', 'removeEventListener', 'Notification', 'Image', 'Audio', 'HTMLElement', 'Element', 'Node', 'CSS']);
const [, , path, mode = 'drain', limit = '20000'] = process.argv;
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

function stub(name, settled = false) {
  const id = settled ? name + '=>' : name;
  if (stubs.has(id)) return stubs.get(id);
  const target = function () {};
  const proxy = new Proxy(target, {
    get(held, key) {
      if (key === 'prototype') return held.prototype;
      if (key === '__path') return name;
      if (key === 'then') {
        if (settled) return undefined;
        return (resolve) => {
          note('await', name);
          resolve(stub(name, true));
        };
      }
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
  stubs.set(id, proxy);
  return proxy;
}

const scope = new Proxy({}, {
  has: (held, key) => typeof key === 'string' && platform.has(key) && !intrinsics.has(key),
  get: (held, key) => (key === Symbol.unscopables ? undefined : stub(String(key))),
  set(held, key, value) {
    note('assign', String(key), describe(value));
    return true;
  },
});

process.on('unhandledRejection', (reason) => note('rejected', reason && reason.constructor ? reason.constructor.name : typeof reason));

async function drain(rounds) {
  if (mode === 'nodrain') return;
  for (let round = 0; round < rounds; round++) await new Promise((resolve) => setImmediate(resolve));
}

async function attempt(label, action) {
  try {
    const result = action();
    note(label, 'returned', describe(result));
    await drain(5);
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

async function fire() {
  for (let round = 0; round < 4 && callbacks.length > 0; round++) {
    for (const [owner, callback] of callbacks.splice(0)) {
      for (const [index, shape] of shapes.entries()) await attempt('callback-' + owner + '-' + index, () => callback(event(shape)));
    }
    await drain(25);
  }
}

const source = readFileSync(path, 'utf8');
const run = new Function('scope', 'with (scope) {\n' + source + '\n}');
const before = new Set(Object.getOwnPropertyNames(globalThis));
await attempt('load', () => run.call(stub('window'), scope));
await drain(25);
if (registered) {
  const [name, processor] = registered;
  note('registered', describe(name));
  const instance = new processor();
  await fire();
  const frame = (offset) => Float32Array.from({ length: 128 }, (_, index) => ((index + offset) % 17) / 17 - 0.5);
  for (let round = 0; round < 14; round++) {
    const inputs = [[frame(round), frame(round + 3)]];
    const outputs = [[new Float32Array(128), new Float32Array(128)]];
    await attempt('process-' + round, () => (processor.prototype.process.length === 1 ? instance.process(inputs) : instance.process(inputs, outputs)));
    note('outputs', describe(outputs));
  }
} else {
  await fire();
}
await drain(25);
for (const name of Object.getOwnPropertyNames(globalThis).filter((key) => !before.has(key)).sort()) note('implicit-global', name);
console.log(events.join('\n'));
console.log('events ' + events.length);
