import mitt from './index.EXT';
const out = [];
const log = (...values) => out.push(values.map((value) => JSON.stringify(value)).join(' '));

const emitter = mitt();
const seen = [];
const first = (event) => seen.push(['first', event]);
const second = (event) => seen.push(['second', event]);
const everything = (type, event) => seen.push(['all', type, event]);
emitter.on('a', first);
emitter.on('a', second);
emitter.on('b', first);
emitter.on('*', everything);
emitter.emit('a', 1);
emitter.emit('b', { n: 2 });
emitter.emit('c');
log('emitted', seen);
log('registered', [...emitter.all.keys()], emitter.all.get('a').length, emitter.all.get('*').length);

seen.length = 0;
emitter.off('a', first);
emitter.emit('a', 3);
log('off one', seen);
seen.length = 0;
emitter.off('a');
emitter.emit('a', 4);
log('off all', seen, emitter.all.get('a'));
seen.length = 0;
emitter.off('*', everything);
emitter.emit('b', 5);
log('off wildcard', seen);
emitter.off('missing', first);
emitter.off('a', first);
log('off missing', [...emitter.all.keys()]);

const marker = Symbol('marker');
const symbols = mitt();
const heard = [];
symbols.on(marker, (event) => heard.push(event));
symbols.emit(marker, 'symbol payload');
log('symbol', heard);

const registry = new Map();
const shared = mitt(registry);
shared.on('x', () => heard.push('shared'));
log('map shared', shared.all === registry, registry.has('x'));
shared.emit('x');
log('after shared', heard);

const reentrant = mitt();
const order = [];
reentrant.on('r', () => { order.push('one'); reentrant.off('r', second); });
reentrant.on('r', second);
reentrant.on('r', () => order.push('three'));
reentrant.emit('r');
log('snapshot', order, reentrant.all.get('r').length);
console.log(out.map((line) => line).join('\n'));
