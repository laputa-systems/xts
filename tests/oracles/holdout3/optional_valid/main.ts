interface Item { id: number; note?: string }
interface Complete { id: number; note: string }
declare const complete: Complete;
const item: Item = complete;
