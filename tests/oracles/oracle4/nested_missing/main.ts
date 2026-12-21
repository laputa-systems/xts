interface SourceLeaf { id: number }
interface TargetLeaf { id: number; name: string }
interface Source { leaf: SourceLeaf }
interface Target { leaf: TargetLeaf }
declare const source: Source;
const target: Target = source;
