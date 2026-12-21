interface GoodLeaf { count: number }
interface BadLeaf { count: string }
interface Source { left: GoodLeaf; right: BadLeaf }
interface Target { left: GoodLeaf; right: GoodLeaf }
declare const source: Source;
const first: Target = source;
const second: number = 'wrong';
