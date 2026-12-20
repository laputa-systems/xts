interface Left { value: number; next: Left }
interface Right { value: number; next: Right }
declare const left: Left;
const valid: Right = left;
