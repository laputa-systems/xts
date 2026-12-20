interface A { next: B; value: number }
interface B { next: A; value: number }
interface C { next: D; value: number }
interface D { next: C; value: string }
declare const a: A;
const bad: C = a;
