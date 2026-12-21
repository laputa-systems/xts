export function pick(o: any, k: string) {
  return o?.[k];
}

export function deep(o: any) {
  return o?.a?.b?.c;
}

export function call(o: any) {
  return o?.f?.(3);
}

export function bound(o: any) {
  return o?.who();
}

export function length(o: any) {
  return o?.items.length;
}

export function lazy(o: any) {
  let n = 0;
  const first = o?.[n++];
  const second = o?.f(n++, n++);
  return [first, second, n];
}

export function parenthesised(o: any) {
  try {
    return (o?.a).b;
  } catch (e) {
    return "threw";
  }
}

export function fallback(o: any) {
  return o?.a ?? "none";
}

export function kind(o: any) {
  return typeof o?.a;
}

export function removed(o: any) {
  return delete o?.a;
}

export function asserted(o: any) {
  return o?.a!.b;
}

export function chained(o: any, k: string) {
  return o?.a?.[k]?.(k) ?? k;
}
