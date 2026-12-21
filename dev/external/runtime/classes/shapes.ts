export class Counter {
  static created = 0;
  static label = "counter";
  readonly tag: string = "c";
  count = 0;
  step: number;
  private log: string[] = [];
  note?: string;
  declare marker: number;
  handler = () => this.count;
  constructor(step: number) {
    this.step = step;
    Counter.created++;
  }
  bump(): number {
    this.count += this.step;
    this.log.push("b" + this.count);
    return this.count;
  }
  get total(): number {
    return this.count * 10;
  }
  set total(value: number) {
    this.count = value / 10;
  }
  static make(step: number): Counter {
    return new Counter(step);
  }
  history(): string {
    return this.log.join(",");
  }
  ["dyn1"](): string {
    return "dyn" + this.count;
  }
  "quoted"(): string {
    return "q" + this.step;
  }
  42(): number {
    return this.step + 42;
  }
}

export class Doubler extends Counter {
  constructor(step: number) {
    super(step * 2);
  }
  bump(): number {
    super.bump();
    return super.bump();
  }
}

export class Failure extends Error {
  code: number;
  constructor(message: string, code: number) {
    super(message);
    this.name = "Failure";
    this.code = code;
  }
}

export default class Registry<T> {
  items: T[] = [];
  add(item: T): number {
    this.items.push(item);
    return this.items.length;
  }
  static of<T>(first: T): Registry<T> {
    const registry: Registry<T> = new Registry();
    registry.add(first);
    return registry;
  }
}

export function drive(n: number): string[] {
  const a = new Counter(2);
  const b = new Doubler(3);
  for (let i = 0; i < n; i++) {
    a.bump();
    b.bump();
  }
  const before = a.total;
  a.total = 70;
  return [
    a.history(),
    b.history(),
    String(before),
    String(a.count),
    String(a.handler()),
    a["dyn1"](),
    a.quoted(),
    String(a[42]()),
    a.tag,
    String(Counter.created),
    Counter.label,
  ];
}

export function inherit(step: number): number {
  const made = Doubler.make(step);
  return made.bump() + Doubler.created;
}

export function fail(code: number): string {
  try {
    throw new Failure("boom", code);
  } catch (e) {
    if (e instanceof Failure) {
      return e.name + ":" + e.message + ":" + e.code + ":" + (e instanceof Error);
    }
    return "other";
  }
}

export function read(c: Counter): number {
  return c.count;
}
