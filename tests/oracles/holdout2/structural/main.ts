interface InnerNumber { count: number }
interface InnerString { count: string }
interface Source { inner: InnerNumber }
interface Target { inner: InnerString }
declare const source: Source;
const mismatch: Target = source;
const missing: Source = {};
