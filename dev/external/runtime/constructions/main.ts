class Counter<T = unknown> {
  count: number;
  tag: T | undefined = undefined;
  constructor(start: number = 0) {
    this.count = start;
  }
  bump(): number {
    this.count += 1;
    return this.count;
  }
}

class Plain {
  label = "plain";
}

class Maker {
  Counter = Counter;
}

const lib = {
  Counter,
  nested: { Counter, deep: { Counter } },
  Plain,
};

let made = 0;
const factory = (): typeof Counter => {
  made += 1;
  return Counter;
};

const key = "Counter";
const registry: { [name: string]: typeof Counter } = { Counter };

const direct = new lib.Counter(1);
const deep = new lib.nested.deep.Counter(10);
const typed = new lib.nested.Counter<string>(5);
const called = new (factory())(100);
const indexed = new lib[key](7);
const dynamic = new registry["Counter"](9);
const bare = new lib.Plain;
const chained = new lib.Counter(3).bump();
const viaMaker = new (new Maker().Counter)(4);
const viaNew = new new Maker().Counter(6);

const events: string[] = [];
const handlers = {
  open: () => {
    events.push("open");
  },
  close: (reason: string) => {
    events.push("close:" + reason);
  },
  async later(): Promise<void> {
    events.push("later");
  },
  nested: {
    fire: () => {
      handlers.open();
      handlers.close("nested");
    },
  },
  counter: () => {
    const c = new lib.Counter(0);
    c.bump();
    return c.count;
  },
};

handlers.open();
handlers.close("done");
handlers.nested.fire();
await handlers.later();

export const results = {
  direct: direct.bump(),
  deep: deep.bump(),
  typed: typed.bump(),
  called: called.bump(),
  made,
  indexed: indexed.bump(),
  dynamic: dynamic.bump(),
  bare: bare.label,
  chained,
  viaMaker: viaMaker.bump(),
  viaNew: viaNew.bump(),
  events,
  counter: handlers.counter(),
};
