interface Optional { id: number; note?: string }
interface Required { id: number; note: string }
declare const optional: Optional;
const required: Required = optional;
