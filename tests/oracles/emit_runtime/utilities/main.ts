export function ensure(condition: any, message: string): asserts condition {
  if (!condition) { throw new Error(message) }
}
export function isType(type: 'string', value: any): value is string;
export function isType(type: 'number', value: any): value is number;
export function isType(type: string, value: any) { return typeof value === type }
export function defineValue(obj: any, key: string, value: unknown) {
  Object.defineProperty(obj, key, { value });
}
