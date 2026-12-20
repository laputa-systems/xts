interface Source { shared: string }
interface One { shared: number; absent: number }
interface Five { z: string; a: string; c: number; d: number; e: number }
interface Six { z: string; a: string; c: number; d: number; e: number; f: number }
interface Inner { nested: One }
interface Given { nested: Source }
declare const source: Source;
declare const given: Given;
const one: One = source;
const five: Five = source;
const six: Six = source;
const nested: Inner = given;
