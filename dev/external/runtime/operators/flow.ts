export function sum(n: number) {
  let total = 0;
  for (let i = 1; i <= n; i++) {
    total += i;
  }
  return total;
}

export function collatz(start: number) {
  let n = start;
  let steps = 0;
  while (n !== 1) {
    n = n % 2 === 0 ? n / 2 : 3 * n + 1;
    steps++;
  }
  return steps;
}

export function digits(start: number) {
  let n = start;
  const out: number[] = [];
  do {
    out.push(n % 10);
    n = Math.floor(n / 10);
  } while (n > 0);
  return out;
}

export function evens(xs: number[]) {
  const kept: number[] = [];
  for (const x of xs) {
    if (x % 2 !== 0) {
      continue;
    }
    if (x > 8) {
      break;
    }
    kept.push(x);
  }
  return kept;
}

export function pairs(n: number) {
  const out: string[] = [];
  for (var i = 0, j = n; i < j; i++, j--) {
    out.push(i + ":" + j);
  }
  return out;
}

export function keys(o: Record<string, number>) {
  let out = "";
  for (const k in o) {
    out += k + "=" + o[k] + ";";
  }
  return out;
}

export function grid(n: number) {
  let out = 0;
  for (let i = 0; i < n; i++) {
    for (let j = 0; j < n; j++) {
      if (j > i) {
        break;
      }
      if ((i + j) % 2 === 1) {
        continue;
      }
      out += i * j;
    }
  }
  return out;
}

export function closures(n: number) {
  const fns: Array<() => number> = [];
  for (let i = 0; i < n; i++) {
    fns.push(() => i * i);
  }
  return fns.map((f) => f());
}

export function compound(start: number) {
  let x = start;
  x += 3;
  x -= 1;
  x *= 4;
  x /= 2;
  x %= 7;
  x **= 2;
  x <<= 1;
  x >>= 1;
  x >>>= 0;
  x &= 255;
  x |= 1;
  x ^= 3;
  return x;
}

export function logical(a: number | null, b: number) {
  let c = a;
  c ??= b;
  let d = 0;
  d ||= 5;
  let e = 1;
  e &&= 9;
  return [c, d, e];
}

export function asi(n: number) {
  let a = n
  let b = 0
  let c = 0
  const log: number[] = []
  b = a
  ++b
  log.push(b)
  b = a
  --b
  log.push(b)
  while (c < 3) c++
  ++a
  log.push(a, c)
  const s = a
    + b
  log.push(s);
  (b as any)++
  ++(a as any)
  log.push(a, b)
  return log
}

export function prefix() {
  let i = 0;
  const j = ++i + i++;
  const k = --i - i--;
  return [i, j, k];
}
