import * as numbers from './numbers.EXT';
const show = (value) => JSON.stringify(value);
console.log('integers', show(numbers.integers()));
console.log('fractions', show(numbers.fractions()));
console.log('big', show(numbers.big()));
console.log('members', show(numbers.members()));
console.log('arithmetic', show(numbers.arithmetic(7)), show(numbers.arithmetic(0)));
console.log('scale', show(numbers.scale()));
