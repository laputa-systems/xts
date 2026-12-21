export class Pair {
  readonly items: number[]
  constructor(...items: number[]) {
    this.items = items
  }
}

export class Triple extends Pair {
  constructor(first: number, ...rest: number[]) {
    super(first, ...rest, first)
  }
}

export function join(first: number[], rest: number[]): number[] {
  return [0, ...first, 9, ...rest]
}

export function merge(base: any, patch: any): any {
  return { ...base, ...patch, tag: 1, ...{ extra: base.value } }
}

export function largest(values: number[]): number {
  return Math.max(...values, 0)
}

export function build(values: number[]): Triple {
  return new Triple(values[0], ...values.slice(1))
}

export function apply(f: any, values: number[]): any {
  return f?.(...values, 100)
}

export function trace(log: string[], items: string[]): string[] {
  const note = (tag: string, list: string[]) => {
    log.push(tag)
    return list
  }
  return [...note('a', items), ...note('b', items.slice(1)), ...note('c', [])]
}

export function characters(text: string): string[] {
  return [...text, ...new Set(text)]
}

export function nested(x: number[]): any {
  return { list: [...x, [...x]], call: Math.min(...x, ...[...x]), copy: { ...{ ...{ x: 1 } } } }
}
