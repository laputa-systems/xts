import { Measure, Unit } from './types'

export * from './shapes'

const ruler: Measure = {
  meters: 3,
  scale(by: Unit) {
    return { meters: this.meters * by, scale: this.scale }
  },
}

export const results = {
  ruler: ruler.scale(2).meters,
  scaled: ruler.scale(3).scale(2).meters,
}
