interface A { next: B; value: number }
interface B { next: A; value: number }
interface C { next: D; value: number }
interface D { next: C; value: string }
declare const a: A;
declare const c: C;
const badForward: C = a;
const badReverse: A = c;
const good: A = a;
const repeated: C = a;
