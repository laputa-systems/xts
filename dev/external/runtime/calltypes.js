import * as main from './main.EXT';
const show = (value) => JSON.stringify(value);
console.log('calls', show([main.explicit, main.tuple, main.nested, main.wrapped, main.chained, main.optional]));
console.log('ambiguous', show([main.compared, main.called, main.loose]));
console.log('instantiated', show([main.applied, main.instantiated(8)]));
console.log('names', show(Object.keys(main).sort()));
