import { identity as left } from "./left";
import { identity as right } from "./right.js";
interface Source<T> { item: T; next: Source<T> }
interface Target<U> { item: U; next: Target<U> }
declare const input: Source<number>;
const compatible: Target<number> = left(input);
const answer: number = right(compatible.next.item);
print(answer);
