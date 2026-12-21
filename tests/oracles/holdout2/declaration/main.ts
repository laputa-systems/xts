interface Box<T> { item: T }
declare const source: Box<string>;
const wrong: Box<number> = source;
