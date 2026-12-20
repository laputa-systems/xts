interface Source { value: number }
interface Target { value: number; label: string }
declare const source: Source;
const result: Target = source;
