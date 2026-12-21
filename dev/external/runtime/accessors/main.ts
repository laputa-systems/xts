let reads = 0;
const key = "dyn";

const counter = {
  count: 1,
  get double(): number {
    reads += 1;
    return this.count * 2;
  },
  set double(value: number) {
    this.count = value / 2;
  },
  get "quoted-key"(): string {
    return "quoted:" + this.count;
  },
  get 7(): number {
    return this.count + 7;
  },
  get [key](): string {
    return "dynamic";
  },
  set [key](value: string) {
    this.count = value.length;
  },
  get default(): string {
    return "keyword";
  },
  get: "plain-get",
  set: "plain-set",
};

const proto = {
  get greeting(): string {
    return "hello";
  },
};

const child = {
  __proto__: proto,
  get greeting(): string {
    return super.greeting + " child";
  },
};

function local(seed: number): { total: number; label: string; made: string } {
  class Box {
    value: number;
    constructor(value: number) {
      this.value = value;
    }
    get doubled(): number {
      return this.value * 2;
    }
    static of(value: number): Box {
      return new Box(value);
    }
  }
  class Tagged extends Box {
    label(): string {
      return "tagged:" + this.doubled;
    }
  }
  const made = (class Named {
    static kind = "named";
    describe(): string {
      return Named.kind + ":" + seed;
    }
  });
  const tagged = new Tagged(seed);
  return { total: Box.of(seed).doubled + tagged.doubled, label: tagged.label(), made: new made().describe() };
}

const make = (n: number) => {
  class Inner {
    n = n;
  }
  return new Inner().n + 1;
};

const anonymous = class {
  static answer = 42;
  read(): number {
    return (this.constructor as { answer: number }).answer;
  }
};

(function() { reads += 100; });

(async function() { reads += 1000; });

counter.double = 10;
const afterSet = counter.count;
counter[key] = "abcd";

export const results = {
  double: counter.double,
  afterSet,
  quoted: counter["quoted-key"],
  numeric: counter[7],
  dynamic: counter[key],
  count: counter.count,
  keyword: counter.default,
  plain: [counter.get, counter.set],
  reads,
  child: child.greeting,
  local: local(5),
  make: make(4),
  anonymous: new anonymous().read(),
  descriptor: Object.keys(Object.getOwnPropertyDescriptor(counter, "double") ?? {}).sort(),
};
