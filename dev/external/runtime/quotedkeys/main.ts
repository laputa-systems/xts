const prefix = "item";
const method = "itemMethod";
let calls = 0;

const next = (): string => {
  calls += 1;
  return `k${calls}`;
};

const base = { 'plain': 1, "with space": 2, 3: "three", 1: "one", 1.5: "float", "007": "padded" };

const hex = { 0x10: "sixteen" };

const computed = {
  [prefix + "-a"]: 1,
  [prefix + "-b"]: 2,
  [next()]: "first",
  [next()]: "second",
  [1 + 2]: "sum",
  ["lit"]: "literal",
};

const methods = {
  'quoted'(): string {
    return "q";
  },
  "two words"(x: number): number {
    return x * 2;
  },
  [method](): string {
    return prefix;
  },
  async ["later"](): Promise<number> {
    return 5;
  },
  async 'slow'(x: number): Promise<number> {
    return x + 1;
  },
  [Symbol.toStringTag]: "Keyed",
};

const merged = { ...base, 'plain': 10, ...{ [prefix]: true }, ["x"]: 9, ...computed, "with space": 0 };

export const results = {
  base,
  hex,
  computed,
  baseKeys: Object.keys(base),
  mergedKeys: Object.keys(merged),
  merged,
  calls,
  quoted: methods.quoted(),
  twice: methods["two words"](21),
  named: methods.itemMethod(),
  names: [methods.quoted.name, methods["two words"].name, methods.itemMethod.name, methods.later.name, methods.slow.name],
  tag: Object.prototype.toString.call(methods),
  later: await methods.later(),
  slow: await methods.slow(41),
};
