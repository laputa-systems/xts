type Row = { id: number; "full name": string; tags: string[] };

const log: string[] = [];
function note(text: string): string { log.push(text); return text; }

export function* countdown(from: number): Generator<number, string, void> {
  for (let n = from; n > 0; n--) yield n;
  return "liftoff";
}
export function* nested(): Generator<number | string, void, void> {
  const end = yield* countdown(2);
  yield end;
}
export function* conversation(): Generator<string, number, string> {
  const name = yield "name?";
  const age = Number(yield `age of ${name}?`);
  return age * 2;
}
export async function* ticks(count: number): AsyncGenerator<number> {
  for (let n = 0; n < count; n++) yield await Promise.resolve(n * n);
}
export const series = {
  *[Symbol.iterator](): Generator<number> { yield 1; yield 2; },
  async *later(): AsyncGenerator<string> { yield "late"; },
};

export function tag<T>(strings: TemplateStringsArray, ...values: T[]): string {
  return strings.raw.join("|") + "#" + values.map(String).join(",");
}
export const tagged = tag<number | string>`a\n${1 + 1}b${"x"}`;

export abstract class Account {
  static #opened = 0;
  static label: string;
  static { this.label = "acct-" + (Account.#opened += 10); }
  #balance = 0;
  #limit(): number { return 100; }
  get #free(): number { return this.#limit() - this.#balance; }
  static opened(): number { return Account.#opened; }
  static owns(value: object): boolean { return #balance in value; }
  abstract kind(): string;
  constructor(start: number) { this.#balance = start; Account.#opened++; }
  add(amount: number): this { this.#balance += amount; return this; }
  describe(): string { return this.kind() + ":" + this.#balance + "/" + this.#free; }
}
export class Savings extends Account { kind(): string { return "savings"; } }

export function widen(value: string): string;
export function widen(value: number): number;
export function widen(value: any): any { return typeof value === "number" ? value + 1 : value + "!"; }

export function swap(rows: Row[]): string[] {
  const out: string[] = [];
  const key = "id";
  for (const { "full name": name, [key]: id, tags: [first = "none", ...others] } of rows) out.push(`${id}:${name}:${first}:${others.length}`);
  let a = 1, b = 2;
  [a, b] = [b, a];
  const box: { x: number; list: number[]; rest?: object } = { x: 0, list: [0, 0] };
  ({ x: box.x, y: box.list[1] = 7, ...box.rest } = { x: 5, z: 9 } as any);
  out.push(`${a}${b} ${box.x} ${box.list} ${JSON.stringify(box.rest)}`);
  return out;
}

export function sequences(): string {
  let total = 0, step = 0;
  while (step++, step < 4) total += step;
  switch (note("head"), total) { case (note("label"), 6): total *= 2; }
  const holes = [1, , 3];
  (total as number) += holes.length;
  return total + " " + (1 in holes) + " " + log.join("/");
}

const settings = { depth: 2 } satisfies Record<string, number>;
export const depth = settings.depth;
export const here = typeof import.meta.url;
export const lazily = import("node:path").then((path) => path.posix.join("a", "b"));
export default function (): string { return "anonymous"; }
