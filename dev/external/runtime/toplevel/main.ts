'use strict'
import path from 'node:path'
import * as util from 'node:util'
import unused from 'node:os'

const limit = 3
let counter = 0
var log: string[] = []
const { a, b } = { a: 1, b: 2 }
const [first, second] = [10, 20]
const double = (n: number) => n * 2
const make = function (n: number) {
  return n + limit
}

function bump(by = 1): number {
  counter += by
  log.push(path.join('x', String(counter)))
  return counter
}

function describe<T>(value: T): string {
  return util.format('%s', value)
}

export let live = 0
bump()
bump(2)
log.push(describe(double(first)))
if (counter > limit) {
  log.push('over')
}
for (const k of [1, 2]) {
  bump(k)
}
live = bump(0)
log.push(describe(make(counter)))

export const total = a + b + second + make(counter)
export function readLog(): string[] {
  return log
}
export { bump, describe as format, limit }
export default { double, limit, count: () => counter }
