interface A { next: B }
interface B { next: C }
interface C { back: A; payload: number }
interface X { next: Y }
interface Y { next: Z }
interface Z { back: X; payload: number }
interface Independent { next: Independent; data: string }
interface Copy { next: Copy; data: string }
declare const a: A;
declare const x: X;
declare const stable: Independent;
const forward: X = a;
const reverse: A = x;
const either: X | string = a;
const good: Copy = stable;
const bad: number = stable;
