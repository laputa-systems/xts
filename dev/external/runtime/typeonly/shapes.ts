import { Measure, origin } from './types'

export interface Anchored extends Measure {
  readonly at: typeof origin
}
