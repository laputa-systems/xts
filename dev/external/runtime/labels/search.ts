export function find(grid: number[][], target: number) {
  let found = "none";
  rows: for (let r = 0; r < grid.length; r++) {
    for (let c = 0; c < grid[r].length; c++) {
      if (grid[r][c] === target) {
        found = r + "," + c;
        break rows;
      }
    }
  }
  return found;
}

export function skip(n: number) {
  const out: number[] = [];
  outer: for (let i = 0; i < n; i++) {
    for (let j = 0; j < n; j++) {
      if (j > i) continue outer;
      if ((i + j) % 2 === 1) continue;
      out.push(i * 10 + j);
    }
  }
  return out;
}

export function stacked(n: number) {
  let steps = "";
  first: second: while (n > 0) {
    n--;
    if (n % 3 === 0) continue first;
    if (n === 1) break second;
    steps += n;
  }
  return steps + "|" + n;
}

export function counted(n: number) {
  let out = 0;
  loop: do {
    out++;
    if (out >= n) break loop;
    continue loop;
  } while (out < 100);
  return out;
}

export function keys(o: Record<string, number>) {
  let out = "";
  each: for (const k in o) {
    for (const v of [1, 2, 3]) {
      if (o[k] === v) {
        out += k;
        continue each;
      }
      if (o[k] > 5) break each;
    }
    out += "-";
  }
  return out;
}

export function guard(n: number) {
  let out = "";
  skip: if (n > 0) {
    if (n > 1) break skip;
    out += "one";
  }
  tidy: try {
    if (n > 2) break tidy;
    out += "t";
  } finally {
    out += "f";
  }
  return out + n;
}

export function reuse(n: number) {
  let out = "";
  pass: for (let i = 0; i < n; i++) {
    out += i;
    if (i === 1) break pass;
  }
  pass: for (let j = 0; j < n; j++) {
    out += "ab"[j];
    if (j === 0) continue pass;
    out += "!";
  }
  return out;
}

export function blocks(n: number) {
  let out = "";
  found: {
    if (n < 0) break found;
    out += "a";
    inner: {
      if (n === 0) break inner;
      out += "b";
      if (n === 1) break found;
    }
    out += "c";
  }
  return out + n;
}

export function dispatch(n: number) {
  let out = "";
  pick: switch (n) {
    case 0:
      out += "z";
      break pick;
    case 1:
      for (let i = 0; i < 3; i++) {
        if (i === 1) break pick;
        out += i;
      }
      out += "x";
      break;
    default:
      out += "d";
  }
  return out;
}

export function route(items: number[]) {
  let out = "";
  outer: for (const k of items) {
    pick: switch (k) {
      case 0:
        continue outer;
      case 1:
        break pick;
      default:
        out += "d";
        break outer;
    }
    out += k;
  }
  return out;
}
