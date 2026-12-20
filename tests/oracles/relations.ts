interface Left { value: number; next: Left }
interface Right { value: number; next: Right }
interface Wrong { value: string; next: Wrong }
declare const left: Left;
declare const wrong: Wrong;
const valid: Right = left;
const invalid: Right = wrong;
const first: number = "wrong";
const second: string = 42;
interface A { next: B; value: number }
interface B { next: A; value: number }
interface C { next: D; value: number }
interface D { next: C; value: number }
interface E { next: F; value: number }
interface F { next: E; value: string }
declare const a: A;
const cycle: C = a;
const cycleBad: E = a;
const unionGood: C | E = a;
declare const sourceUnion: number | string;
const wider: boolean | string | number = sourceUnion;
const narrower: number | boolean = sourceUnion;
