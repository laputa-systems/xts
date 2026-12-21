interface Node<T> { value: T; next: Node<T> }
declare const text: Node<string>;
const wrong: Node<number> = text;
