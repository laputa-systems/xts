import { setTimeout as wait } from 'node:timers/promises'

const log: string[] = []

const pause = async (n: number): Promise<number> => {
  await wait(1)
  return n
}

export async function sum(values: number[]): Promise<number> {
  let total = 0
  for (const v of values) {
    total += await pause(v)
  }
  return total
}

export const double = async (n: number) => (await pause(n)) * 2

export async function guarded(n: number): Promise<string> {
  try {
    if (n < 0) {
      throw new Error('negative')
    }
    return 'ok ' + (await pause(n))
  } catch (e) {
    return 'caught ' + (e as Error).message
  } finally {
    log.push('done ' + n)
  }
}

export class Queue {
  items: number[] = []
  async push(n: number) {
    this.items.push(await pause(n))
    return this
  }
  static async from(values: number[]) {
    const queue = new Queue()
    for (const v of values) {
      await queue.push(v)
    }
    return queue
  }
}

export const methods = {
  async twice(n: number) {
    return (await pause(n)) * 2
  },
  plain: async (n: number) => n + 1,
  slow: async function (n: number) {
    return await pause(n + 10)
  },
}

export const collected = await sum([1, 2, 3])
export const awaited = await Promise.all([pause(4), pause(5)])
for await (const v of [pause(6), 7]) {
  log.push('v' + v)
}
if (collected > 5) {
  log.push('top ' + (await pause(collected)))
}

export async function readLog() {
  return log
}
