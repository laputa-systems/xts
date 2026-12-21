import { value as n, change } from './right';
const before: number = n;
change();
const after: number = n;
const saved: number = before;
print(saved);
print(after);
