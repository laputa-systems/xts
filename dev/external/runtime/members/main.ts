interface Named {
  readonly name: string
  nickname?: string
  'kebab-case': number
  42: string
}

interface Shape<in out T> extends Named {
  readonly [key: string]: unknown
  area(): number
  scale?<U extends number>(factor: U): Shape<T>
  get label(): string
  set label(value: string)
  (input: T): Shape<T>
  new (side: number): Shape<T>
}

interface Counter {
  count: number
  readonly step: typeof defaultStep
  bump(this: Counter, by?: number): Counter
  values(): number[]
}

interface Source {
  [Symbol.iterator](): Iterator<number>
}

function total(source: Source): number {
  let sum = 0
  for (const value of source as Iterable<number>) sum += value
  return sum
}

interface Tag {
  readonly id: unique symbol
}

interface Describe {
  describe(x: unknown): x is string
  check(x: unknown): asserts x is number
  self(): this
}

const defaultStep = 2

function area(shape: Shape<number>): number {
  return shape.area()
}

function makeSquare(side: number) {
  interface Local {
    side: number
    area(): number
  }
  const square: Local = { side, area() { return this.side * this.side } }
  return square
}

function makeCounter(): Counter {
  const counter: Counter = {
    count: 0,
    step: defaultStep,
    bump(by = defaultStep) {
      this.count += by
      return this
    },
    values() {
      const values: number[] = []
      for (let value = 0; value < this.count; value += this.step) values.push(value)
      return values
    },
  }
  return counter
}

const named = { name: 'ada' } as Named
const counter = makeCounter().bump().bump(4)

export const results = {
  square: area({ area: () => makeSquare(3).area() } as Shape<number>),
  named: [named.name, named.nickname ?? null, named['kebab-case'] ?? 0, named[42] ?? ''],
  counter: [counter.count, counter.values(), total(counter.values())],
  step: counter.step,
}
