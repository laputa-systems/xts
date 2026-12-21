export interface Shape { sides: number }
export type Id = number;
export const base: number = 10;
export default class Counter {
  count = 0;
  bump(by: number) { this.count += by; return this.count; }
}
