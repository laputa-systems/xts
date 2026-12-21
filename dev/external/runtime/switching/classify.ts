export function kind(n: number) {
  switch (n) {
    case 0:
      return "zero";
    case 1:
    case 2:
      return "small";
    default:
      return "large";
  }
}

export function fall(n: number) {
  const out: string[] = [];
  switch (n) {
    case 1:
      out.push("one");
    case 2:
      out.push("two");
      break;
    default:
      out.push("other");
    case 3:
      out.push("three");
  }
  return out;
}

export function ranges(n: number) {
  switch (true) {
    case n < 0:
      return "negative";
    case n < 10:
      return "digit";
    case n < 100:
      return "tens";
  }
  return "many";
}

export function words(s: string) {
  let count = 0;
  switch (s) {
    case "a":
    case "b":
      count += 1;
    case "c":
      count += 10;
      break;
    case "1":
      count += 100;
  }
  return count;
}

export function tally(xs: number[]) {
  let ones = 0;
  let twos = 0;
  let skipped = 0;
  let after = 0;
  for (const x of xs) {
    switch (x % 3) {
      case 0:
        skipped++;
        continue;
      case 1:
        ones++;
        break;
      default:
        twos++;
    }
    after++;
  }
  return [ones, twos, skipped, after];
}

export function scoped(n: number) {
  const out: number[] = [];
  switch (n) {
    case 1: {
      let x = n * 10;
      out.push(x);
      break;
    }
    case 2: {
      let x = n * 100;
      out.push(x);
      break;
    }
    default:
      out.push(-1);
  }
  {
    let x = 7;
    out.push(x);
    {
      let x = 8;
      out.push(x);
    }
    out.push(x);
  }
  return out;
}

export function shared(n: number) {
  let out = "";
  switch (n) {
    case 1:
      let value = "first";
      out += value;
    case 2:
      value = "second";
      out += value;
      break;
    case 3:
      function twice(k: string) {
        return k + k;
      }
      out += twice("z");
  }
  return out;
}

export function nested(a: number, b: number) {
  let out = "";
  switch (a) {
    case 1:
      switch (b) {
        case 1:
          out += "11";
          break;
        default:
          out += "1x";
      }
      out += "!";
      break;
    default:
      out += "x";
  }
  return out;
}
