export function assert(condition, message) {
    if (!condition) {
        throw new Error(message);
    }
}
export function isType(type, value) {
    return typeof value === type;
}
export function isPromise(value) {
    return value instanceof Promise;
}
export function define(obj, key, descriptor) {
    Object.defineProperty(obj, key, descriptor);
}
export function defineValue(obj, key, value) {
    Object.defineProperty(obj, key, { value });
}
