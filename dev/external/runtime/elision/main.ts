import { Item, Label } from "./types"

export function total(o: Record<string, number>) {
  let sum = 0
  var Item = ""
  for (var Item in o) {
    sum += o[Item]
  }
  return [sum, Item]
}

export function last(xs: string[]) {
  if (xs.length > 0) {
    var Label: any = xs[xs.length - 1]
  }
  return Label
}

export function once() {
  do {
    var Item: any = 7
  } while (false)
  const read = () => Item
  return read()
}
