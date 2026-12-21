declare function identity<T>(value: T): T;
const correct: number = identity(3);
const incorrect: number = identity('three');
