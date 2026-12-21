import Counter, { base } from "./barrel";
import type { Shape, Id } from "./barrel";
const shape: Shape = { sides: 3 };
const id: Id = 7;
export const total = (n: number) => base + n + shape.sides + id;
export const counter = () => new Counter().bump(2);
