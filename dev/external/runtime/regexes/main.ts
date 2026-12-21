const wordPattern = /\b[a-z]+\b/gi
const slashClass = /[/\\]+/
const classes = /[^/]*\/[/]/u

function words(text: string): string[] {
  return text.match(wordPattern) ?? []
}

function splitPath(path: string): string[] {
  return path.split(slashClass).filter((part: string) => part.length > 0)
}

const total = 84
const parts = 4
const share = total / parts / 3

const isoDate = /(?<year>\d{4})-(?<month>\d{2})-(?<day>\d{2})/u
const lookbehind = /(?<=\$)\d+(?:\.\d+)?/
const negated = /(?<!un)happy/
const unicode = /\p{Lu}\p{Ll}+/gu
const sticky = /ab/y
const dotAll = /a.b/s
const multi = /^\w+$/gm
const indices = /b+/d

function pick(flag: boolean) {
  return flag ? /yes/ : /no/
}

function early(text: string) {
  if (text.length > 3) return /long/.test(text)
  return /short/.test(text)
}

const table = [/a/, /b/g, /c/i].map((pattern) => pattern.flags)
const fromTemplate = `${/x+/.source}-${/y*/.flags}`
const typeofRegex = typeof /z/
const instanceTest = /q/ instanceof RegExp
const compared = 1 < 2 && /m/.test("m")
const divided = [8 / 2 / 2, 9 / 3 / 1]
const lazyBraces = /a{2,3}?b/.exec("aaab")
const escapes = /\x41\u0042\u{43}\cJ\0\//u
const nestedGroups = /((a)|(b))+/.exec("ab")
const backReference = /(["'])x\1/.test("'x'")
const emptyClass = /[]/.test("a")
const caret = /[\^\]\-]/.test("-")

export const results = {
  words: words("Hello, brave new World"),
  path: splitPath("/usr//local\\bin/"),
  share,
  date: isoDate.exec("on 2026-12-21")?.groups,
  price: lookbehind.exec("cost $12.50")?.[0],
  negated: [negated.test("unhappy"), negated.test("happy")],
  names: "Ada Lovelace and Grace Hopper".match(unicode),
  sticky: [sticky.test("ab"), sticky.lastIndex],
  dotAll: [dotAll.test("a\nb"), /a.b/.test("a\nb")],
  multi: "one\ntwo\nthree".match(multi),
  indices: indices.exec("abbbc")?.indices?.[0],
  picked: [pick(true).source, pick(false).source],
  early: [early("long text"), early("abc")],
  table,
  fromTemplate,
  typeofRegex,
  instanceTest,
  compared,
  divided,
  lazy: lazyBraces?.[0],
  escapes: escapes.test("AB" + "C" + "\n" + "\0" + "/"),
  nested: nestedGroups?.slice(0, 4),
  backReference,
  emptyClass,
  caret,
  classes: classes.test("a//b"),
}
