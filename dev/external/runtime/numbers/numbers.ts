export function integers(): number[] {
  return [0, 10, 0x1F, 0XfF, 0b101, 0B11, 0o17, 0O7, 1_000, 1_0_0]
}

export function fractions(): number[] {
  return [0.5, .25, 5., 1.5e3, 1E-3, 2e+2, 0.0, 5.e1, .5e-1]
}

export function big(): string[] {
  return [String(1n), String(9007199254740993n), String(1_000n + 1n), String(0n), String(-5n * 2n), String(2n ** 70n)]
}

export function members(): string[] {
  return [1..toString(), 1.5.toFixed(1), 0x10.toString(), (255).toString(16), 1e3.toString(), 0b11.toString(2)]
}

export function arithmetic(n: number): number[] {
  return [n * 0x10, n ** 2, -0b11, n % 0o7, 1e3 / 4, - -1.5, +.5, ~0xF, n << 2, 0xFF & n, 2 ** 0.5 > 1 ? 1 : 0]
}

export function scale(): number[] {
  const apply = (x: number, k: number) => x * k + 0.5
  return [apply(2, 1.5), apply(0x4, 1e-1), apply(0, 1e21), apply(1, 5e-324)]
}
