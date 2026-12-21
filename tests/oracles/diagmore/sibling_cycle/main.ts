interface A { next: A; left: number; right: string }
interface B { next: B; left: number; right: number }
declare const a: A;
const bad: B = a;
