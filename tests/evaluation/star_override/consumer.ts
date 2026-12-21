import * as ns from './main.ts';
print(Object.keys(ns).sort().join(','));
print(ns.value);
ns.update();
print(ns.value);
print('clash' in ns ? ns.clash : 'absent');
