let reset = (state: any) => { state.ok = false; state.n = 0; state.list = [] }
let get = (obj: any, key: string) => obj.read(obj, key)
export function attach(obj: any) { obj.use(reset); obj.use(get) }
