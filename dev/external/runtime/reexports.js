import * as main from './main.EXT';
import * as barrel from './barrel.EXT';
console.log('total', JSON.stringify(main.total(1)));
console.log('counter', JSON.stringify(main.counter()));
console.log('barrel', JSON.stringify(Object.keys(barrel).filter((key) => key !== '__esModule').sort()));
console.log('default', JSON.stringify(new barrel.default().bump(3)));
console.log('base', JSON.stringify(barrel.base));
