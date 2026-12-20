import { identity as id } from "./lib";

interface Source<T> { value: T; next: Source<T> }
interface Target<T> { value: T; next: Target<T> }

declare const source: Source<number>;
const compatible: Target<number> = id(source);
const either: number | string = id(compatible.next.value);
const first: number = id("one");
const second: number = id("three");
