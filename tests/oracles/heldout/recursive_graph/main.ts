interface LeafNumber { value: number }
interface LeafString { value: string }
interface Source { left: LeafNumber; right: LeafNumber; next: Source }
interface Target { left: LeafNumber; right: LeafString; next: Target }
interface Compatible { left: LeafNumber; right: LeafNumber; next: Compatible }
declare const source: Source;
const good: Compatible = source;
const first: Target = source;
const second: Target = source;
interface OuterSource { child: Source }
interface OuterTarget { child: Target }
declare const outer: OuterSource;
const third: OuterTarget = outer;
