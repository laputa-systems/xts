type G = number

function twice<T = number>(x: number): number {
  return x * 2
}

function identity<T>(value: T): T {
  return value
}

function pair<A, B>(a: A, b: B): [A, B] {
  return [a, b]
}

const holder = {
  wrap<T>(value: T) {
    return { value }
  },
}

class Tally {
  count = 0
  add<T extends number>(n: T) {
    this.count += n
    return this
  }
}

const lo: any = 1
const hi: any = 5

export const explicit = identity<number>(41) + 1
export const tuple = pair<string, number[]>('a', [1])
export const nested = identity<Array<Map<string, number>>>([new Map<string, number>([['k', 1]])])[0].get('k')
export const wrapped = holder.wrap<string>('w').value
export const chained = new Tally().add<1>(1).add<2>(2).count
export const optional = holder.wrap?.<number>(3)?.value
export const compared = lo < hi && hi > (lo)
export const called = twice < G > (21)
export const instantiated = identity<number>
export const applied = instantiated(7)
export const loose = lo < hi > lo
