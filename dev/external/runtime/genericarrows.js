import * as main from './main.EXT';
const show = (value) => JSON.stringify(value);
for (const [key, value] of Object.entries(main.results)) console.log(key, show(value));
console.log('names', show(Object.keys(main).sort()));
