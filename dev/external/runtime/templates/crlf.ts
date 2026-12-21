export function banner(name: string) {
  return `line one
line ${name} two
line three`;
}
export let shout = (word: string) => `${word}!
${word}!!`;
export function pair(n: number) {
  const t = `a
b`;
  return [t, `c${n}
d`];
}
export function separator() {
  return `x y`;
}
export function after() { return 1 }
