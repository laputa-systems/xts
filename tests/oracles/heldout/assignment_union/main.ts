interface A { value: number }
interface B { value: string }
declare const source: A | B;
const result: A = source;
