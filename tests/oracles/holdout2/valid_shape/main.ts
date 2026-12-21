interface Small { id: number }
interface Large { id: number; label: string }
declare const large: Large;
const small: Small = large;
