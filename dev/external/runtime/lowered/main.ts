const log: string[] = [];

export enum Level { Low, Mid = 5, High, Mask = 1 << 3 | Low, Name = "level-" + "x" }
enum Local { A = "a", B = 2 + 3 }
export const levels = [Level.Low, Level[5], Level.High, Level.Mask, Level.Name, Object.keys(Level).length, Local.A, Local.B];

class Base { constructor(readonly origin: string) { log.push("base " + origin); } }
export class Point extends Base {
  sum = (): number => this.x + this.y;
  constructor(public x: number, private y = 2, protected readonly unit?: string) {
    super("grid");
    log.push(`point ${this.x} ${this.y} ${this.unit}`);
  }
}

function traced(label: string) {
  return (value: any, context: any): any => {
    log.push(`${label} ${context.kind} ${String(context.name)}`);
    if (context.kind === "method") return function (this: any, ...args: any[]) { return "<" + value.apply(this, args) + ">"; };
  };
}
@traced("class")
export class Widget {
  @traced("field") size = 3;
  @traced("method") render(by: number): number { return this.size * by; }
  @traced("getter") get area(): number { return this.size ** 2; }
}

function resource(name: string): Disposable {
  return { [Symbol.dispose]() { log.push("close " + name); } };
}
export function scoped(): string {
  using first = resource("first"), second = resource("second");
  log.push("body");
  return first === second ? "same" : "different";
}
export async function later(): Promise<void> {
  await using slow = { async [Symbol.asyncDispose]() { log.push("close slow"); } };
  log.push(typeof slow);
}
export { log };
