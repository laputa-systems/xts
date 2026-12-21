interface A { value: number; next: A }
interface B { value: string; next: B }
declare const a: A;
declare const b: B;
const first: B = a;
const valid: A = a;
const second: A = b;
const repeat: B = a;
