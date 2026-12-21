interface Options { color?: string; size?: number }
interface Unrelated { count: number }
declare const input: Unrelated;
const options: Options = input;
