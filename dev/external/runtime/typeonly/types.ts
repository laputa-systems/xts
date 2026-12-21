export type Unit = number

export interface Measure {
  readonly meters: Unit
  scale(by: Unit): Measure
}

export const origin = 0
