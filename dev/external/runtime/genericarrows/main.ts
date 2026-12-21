export const identity = <T>(value: T): T => value

export const pair = <A, B = A>(first: A, second?: B): [A, B | A] => [first, second ?? first]

export const head = <const T extends readonly unknown[]>(items: T) => items[0]

export const wait = async <T,>(value: T): Promise<T> => value

const compose = <A, B, C>(f: (a: A) => B, g: (b: B) => C) => (a: A): C => g(f(a))

const increment = (n: number) => n + 1
const label = (n: number) => `n=${n}`

export const mapAll = <T, U>(items: T[], f: (item: T) => U): U[] => {
  const out: U[] = []
  for (const item of items) out.push(f(item))
  return out
}

export const results = {
  identity: identity(3),
  pair: [pair('a'), pair(1, 'b')],
  head: head([7, 8]),
  composed: compose(increment, label)(4),
  mapped: mapAll([1, 2, 3], (n) => n * 2),
  waited: await wait(5),
}
