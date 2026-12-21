export { live as current, update } from './bridge';
export let value = 1;
export function change() { value += 3; }
print(value);
