interface A { next: B; label: string }
interface B { next: A; flag: number }
interface C { next: D; label: string }
interface D { next: C; flag: boolean }
declare const source: A;
const target: C = source;
