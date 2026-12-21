export default function collect<T>(value: T, read: () => number) {
  return { value, first: read(), nested: { next: read() }, later: () => read(), }
}
