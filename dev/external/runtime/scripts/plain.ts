#!/usr/bin/env node
const seed: number = 5;
type Pair = { left: number; right: number };
interface Marked { marked: boolean }
function twice(n: number): number { return n * 2; }
const pair: Pair = { left: twice(seed), right: seed };
globalThis.plain = pair.left + pair.right;
