import * as main from './main.EXT';
const show = (value) => JSON.stringify(value === undefined ? 'undefined' : value);
console.log('total', show(main.total({ a: 1, b: 2 })));
console.log('total-empty', show(main.total({})));
console.log('last', show(main.last(['x', 'y'])));
console.log('last-empty', show(main.last([])));
console.log('once', show(main.once()));
