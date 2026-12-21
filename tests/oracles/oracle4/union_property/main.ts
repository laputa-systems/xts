interface Source { value: number | string }
interface Target { value: number }
declare const source: Source;
const target: Target = source;
