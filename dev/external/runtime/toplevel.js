import * as main from './main.EXT';
const show = (value) => JSON.stringify(value);
console.log('values', show([main.total, main.live, main.limit]));
console.log('log', show(main.readLog()));
console.log('format', show([main.format('hi'), main.format(7)]));
console.log('default', show([main.default.double(4), main.default.limit, main.default.count()]));
console.log('bump', show([main.bump(), main.bump(5), main.default.count()]));
console.log('names', show(Object.keys(main).sort()));
