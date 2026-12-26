##! Seeded grammar-shaped TypeScript program generator for the held-out differential harness.
##!
##! Generation is deterministic for a seed: the same seed and generator bytes produce
##! byte-identical sources. Programs come from grammar-shaped templates and seeded token
##! mutations; none are copied from the pinned corpus. dev/differential/generate.xsh is
##! the command-line writer; tests/differential.xsh checks this module directly.

type Rng = {state: Int}
type PickInt = {rng: Rng, value: Int}
type PickStr = {rng: Rng, value: Str}
type Tok = {kind: Str, text: Str}
type TokStep = {tok: Tok, next: Int}
type MutOut = {rng: Rng, tokens: List[Tok], name: Str}
type Gen = {rng: Rng, template: Str, code: Str}
## One generated program. id, file and kind match the corpus candidate manifest shape.
export type OutCase = {id: Str, template: Str, file: Str, kind: Str, code: Str, mutations: List[Str]}

const template_names = ["function-decl", "class", "interface-type", "enum-namespace", "statements", "expressions", "destructuring", "ts-forms", "jsx", "module-syntax", "escapes"]

const plain_names = ["x", "y", "value", "item", "data", "count", "total", "result", "name", "key", "temp", "out", "left", "right", "first", "next", "index", "flag", "obj", "arr", "fn", "input", "output", "acc", "row", "node", "box", "pair", "state", "holder", "cfg", "buf", "text", "num", "limit", "start", "end"]

const soft_names = ["type", "from", "of", "get", "set", "static", "as", "using", "accessor", "override", "out", "require", "defer", "source", "global", "is", "keyof", "infer", "unknown", "never", "symbol", "bigint", "object", "readonly", "declare", "abstract", "namespace", "module", "async", "await", "yield"]

const keyword_names = ["let", "const", "var", "in", "instanceof", "function", "class", "return", "if", "else", "new", "delete", "void", "this", "super", "default", "extends", "implements", "typeof", "for", "while", "do", "switch", "case", "break", "continue", "try", "catch", "finally", "throw", "export", "import"]

const param_lists = ["a: number", "a: number, b: string", "a: number, b?: string", "a: number, ...rest: number[]", "a = 1, b: string = \"s\"", "{ a, b }: { a: number; b: string }", "[a, b]: [number, string]", "a: number, b: unknown"]

const return_types = ["number", "string", "boolean", "void", "number | string"]

const class_names = ["Box", "Node", "Store", "Widget", "Counter", "Shape", "Square", "Config", "Base", "Child", "Holder", "Pair", "Item", "Entry", "Handle", "Cell"]

const generic_types = ["<T>", "<T extends number>", "<T, U = string>", "<const T>", "<T extends object = {}>"]

const name_pool_mutation = ["value", "item", "data", "count", "result", "name", "key", "out", "x", "y", "z", "type", "from", "of", "get", "set", "as", "using", "async", "await", "yield", "static", "readonly", "override", "accessor", "auto"]

const op_swaps = [["+", "-"], ["-", "+"], ["*", "/"], ["/", "*"], ["<", ">"], [">", "<"], ["<=", ">="], [">=", "<="], ["===", "!=="], ["!==", "==="], ["==", "!="], ["&&", "||"], ["||", "&&"], ["??", "||"], ["+=", "-="], ["=", "=="], ["==", "="], ["++", "--"], ["!", "~"]]

const statement_lines = [
  "if (x > 0) { total += x; } else { total -= 1; }",
  "for (let i = 0; i < 3; i++) { total += i; }",
  "for (const v of arr) { total += v; }",
  "for (const k in o) { total += k.length; }",
  "while (total < 10) { total += 1; }",
  "do { total += 1; } while (false);",
  "switch (x) {",
  "  case 1:",
  "    total += 1;",
  "    break;",
  "  default:",
  "    break;",
  "}",
  "try { total += 1; } catch (e) { total -= 1; } finally { }",
  "if (y.length > 0) { total += y.length; }",
  "total = x > 0 ? total + x : total - x;",
  "label: for (let i = 0; i < 2; i++) { if (i === 1) { break label; } }",
  "total += typeof x === \"number\" ? 1 : 0;",
  "total += (x, 1);",
  "const arrow = (n: number): number => n + 1; total += arrow(x);",
]

const expr_texts = [
  "x + y * 2",
  "(x + y) * 2",
  "x - y",
  "y / x",
  "y % x",
  "x ** y",
  "x << 1",
  "y >> 1",
  "x >>> 1",
  "x & y",
  "x | y",
  "x ^ y",
  "x && y",
  "x || y",
  "x ?? y",
  "x < y",
  "x > y",
  "x <= y",
  "x >= y",
  "x === y",
  "x !== y",
  "x == y",
  "x != y",
  "\"a\" in o",
  "a instanceof Array",
  "!x",
  "~x",
  "-x",
  "+x",
  "typeof x",
  "void 0",
  "delete o.a",
  "++i",
  "i++",
  "--i",
  "i--",
  "x ? y : b",
  "(x, y)",
  "x = 3",
  "x += 1",
  "i ||= 1",
  "i &&= 2",
  "i ??= 3",
  "o.a",
  "o[\"a\"]",
  "a[0]",
  "a?.[1]",
  "o?.b",
  "f(x)",
  "f?.(x)",
  "new Box(x)",
  "new Box(x).v",
  "(v: number) => v + 1",
  "((v: number): number => v * 2)(x)",
  "function (v: number) { return v; }",
  "x as number",
  "x satisfies number",
  "x!",
  "[x, y, ...a]",
  "({ a: x, b: y })",
  r"`t${x}`",
  r"tag`a${x}b`",
  "String(x)",
  "Number(\"2\")",
  "Boolean(x)",
  "Math.max(x, y)",
  "Math.floor(1.5)",
  "Array.isArray(a)",
  "Object.keys(o)",
  "JSON.stringify(o)",
  "new Set([x, y])",
  "new Map([[\"a\", 1]])",
  "Promise.resolve(x)",
  "x as unknown as string",
  "({ a: 1 } as const)",
  "<number>1",
]

const pattern_lines = [
  "const { a, b: renamed, c = 1, ...rest } = { a: 1, b: 2, c: 3, d: 4 };",
  "const [p, q = 2, ...others] = [1, 2, 3];",
  "const { a: { b: deep } } = { a: { b: 1 } };",
  "const [[m], [n]] = [[1], [2]];",
  "let swapped = 0; [swapped] = [1];",
  "function d1({ a, b = 2 }: { a: number; b?: number }, [c, d]: [number, number]): number { return a + b + c + d; }",
  "for (const { a, b } of [{ a: 1, b: 2 }]) { const s = a + b; }",
  "const k = \"a\"; const { [k]: viaKey } = { a: 1 };",
  "const { length } = \"abc\";",
  "function d2([first, ...tail]: number[]): number { return first + tail.length; }",
  "let u = 0; let v = 0; ({ a: u, b: v } = { a: 1, b: 2 });",
]

const ts_form_blocks = [
  "const asserted = (1 as unknown) as number;",
  "const sat = { a: 1 } satisfies Record<string, number>;",
  "const literal = { a: 1 } as const;",
  "const angle = <number>1;",
  "function isStr(v: unknown): v is string { return typeof v === \"string\"; }",
  "function assertNum(v: unknown): asserts v is number { if (typeof v !== \"number\") { throw new Error(\"n\"); } }",
  "function over(a: number): number;\nfunction over(a: string): string;\nfunction over(a: number | string): number | string { return a; }",
  "declare function ext(x: number): string;\ndeclare const config: { a: number };",
  "function dec<T extends abstract new (...args: never[]) => unknown>(target: T, context: ClassDecoratorContext): void {}\nfunction mdec(target: unknown, context: ClassMethodDecoratorContext): void {}\n@dec\nclass Decorated {\n  @mdec\n  m(): void {}\n}",
  "{\n  using res = { [Symbol.dispose](): void {} };\n}",
  "abstract class ShapeLike { abstract m(): void; }",
  "class Props { constructor(public readonly x: number) {} }",
  "const sym: unique symbol = Symbol();",
  "let late!: number;",
  "type Boxed<T> = { value: T };\nconst boxed: Boxed<number> = { value: 1 };",
  "class Base2 { m(): void {} }\nclass Derived2 extends Base2 { override m(): void { super.m(); } }",
  "const inst = (function f<T>(x: T): T { return x; });\nconst inst2 = inst<number>;",
  "interface Opt { a?: { b?: number } }\nconst opt: Opt = {};\nconst got = opt.a?.b ?? 0;",
  "const fnExpr = function (this: { v: number }, n: number): number { return this.v + n; };",
  "const getter = { get v(): number { return 1; }, set v(x: number) {} };",
]

const jsx_children = [
  "<span title={props.title}>{props.title}</span>",
  "<ul>{props.items.map((item) => <li key={item}>{item}</li>)}</ul>",
  "<button onClick={() => undefined} disabled>ok</button>",
  "<input value=\"v\" placeholder=\"p\" />",
  "<>{props.title}</>",
  "{props.title.length > 0 ? <span>{props.title}</span> : <div />}",
  "<div id=\"inner\" className=\"nested\"><span title=\"t\">text</span></div>",
  "<div {...{ id: \"spread\" }} />",
  "text child",
  "{\"expr child\"}",
]

const export_blocks = [
  "export const answer = 42;",
  "export let counter = 0;\nexport function bump(): number { counter += 1; return counter; }",
  "export class Widget { constructor(public name: string) {} label(): string { return this.name; } }",
  "export enum Mode { A, B }",
  "export interface Props { title: string; }",
  "export type Id = string | number;",
  "export namespace Util { export const v = 1; }",
  "export default class DefaultWidget { m(): void {} }",
  "export default function main(): number { return 1; }",
  "const local = 1;\nexport { local as alias };",
  "const hidden = \"h\";\nexport { hidden };",
]

const escape_lines = [
  "const \\u0061 = 1;",
  "let \\u{62} = 2;",
  "const obj = { \\u0061: 1, \"b\": 2 };",
  "class Esc { \\u006d(): number { return 1; } #\\u0078 = 1; }",
  "const café = 1;",
  "const π = 3;",
  "const str = \"\\u0061\\u{62}\";",
  "function \\u0066n(\\u0076: number): number { return \\u0076; }",
]


pure rng_seed(seed: Int) -> Rng {
  Rng(seed % 2147483646 + 1)
}

pure rng_next(r: Rng) -> Rng {
  Rng(r.state * 48271 % 2147483647)
}

pure rng_below(r: Rng, bound: Int) -> PickInt {
  let next = rng_next(r)
  PickInt(next, next.state % bound)
}

pure pick_str(r: Rng, options: List[Str]) -> PickStr {
  let draw = rng_below(r, options.len())
  PickStr(draw.rng, options[draw.value])
}

pure is_word_start(b: Int) -> Bool {
  (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b == 95 or b == 36 or b >= 128
}

pure is_digit(b: Int) -> Bool {
  b >= 48 and b <= 57
}

pure is_word_part(b: Int) -> Bool {
  is_word_start(b) or is_digit(b)
}

pure multiple_punct(text: Str, at: Int) -> Str {
  let n = text.byte_len()
  for length in [3, 2] {
    if at + length <= n {
      let slice = text.byte_slice(at, length)
      if slice in ["===", "!==", ">>>", "**=", "&&=", "||=", "??=", "<<=", ">>=", "...", "=>", "==", "!=", "<=", ">=", "&&", "||", "??", "?.", "++", "--", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=", "<<", ">>", "**", "?."] {
        return slice
      }
    }
  }
  ""
}

pure next_token(text: Str, at: Int) -> TokStep {
  let n = text.byte_len()
  let b = text.byte_at(at) ?? 0
  if b == 32 or b == 9 or b == 10 or b == 13 {
    var end = at + 1
    while end < n and ((text.byte_at(end) ?? 0) == 32 or (text.byte_at(end) ?? 0) == 9 or (text.byte_at(end) ?? 0) == 10 or (text.byte_at(end) ?? 0) == 13) {
      end += 1
    }
    return TokStep(Tok(kind: "ws", text: text.byte_slice(at, end - at)), end)
  }
  if b == 47 and (text.byte_at(at + 1) ?? 0) == 47 {
    var end = at + 2
    while end < n and (text.byte_at(end) ?? 0) != 10 { end += 1 }
    return TokStep(Tok(kind: "comment", text: text.byte_slice(at, end - at)), end)
  }
  if b == 47 and (text.byte_at(at + 1) ?? 0) == 42 {
    var end = at + 2
    var closed = false
    while end + 1 < n {
      if (text.byte_at(end) ?? 0) == 42 and (text.byte_at(end + 1) ?? 0) == 47 {
        end += 2
        closed = true
        break
      }
      end += 1
    }
    end = n when !closed
    return TokStep(Tok(kind: "comment", text: text.byte_slice(at, end - at)), end)
  }
  if b == 34 or b == 39 or b == 96 {
    var end = at + 1
    var done = false
    while end < n and !done {
      let c = text.byte_at(end) ?? 0
      if c == 92 {
        end += 2
        done = end >= n
        continue
      }
      end += 1
      done = c == b
    }
    end = n when end > n
    let kind = if b == 96 { "tpl" } else { "str" }
    return TokStep(Tok(kind:, text: text.byte_slice(at, end - at)), end)
  }
  if is_word_start(b) {
    var end = at + 1
    while end < n and is_word_part(text.byte_at(end) ?? 0) { end += 1 }
    return TokStep(Tok(kind: "word", text: text.byte_slice(at, end - at)), end)
  }
  if is_digit(b) {
    var end = at + 1
    while end < n {
      let c = text.byte_at(end) ?? 0
      break unless is_word_part(c) or c == 46
      end += 1
    }
    return TokStep(Tok(kind: "num", text: text.byte_slice(at, end - at)), end)
  }
  let punct = multiple_punct(text, at)
  let size = if punct == "" { 1 } else { punct.byte_len() }
  TokStep(Tok(kind: "punct", text: text.byte_slice(at, size)), at + size)
}

pure tokenize(text: Str) -> List[Tok] {
  let n = text.byte_len()
  collect {
    var at = 0
    while at < n {
      let step = next_token(text, at)
      yield step.tok
      at = step.next
    }
  }
}

pure code_indices(tokens: List[Tok]) -> List[Int] {
  collect {
    for i in range(tokens.len()) {
      yield i when tokens[i].kind not in ["ws", "comment"]
    }
  }
}

pure replace_at(tokens: List[Tok], index: Int, text: Str) -> List[Tok] {
  collect {
    for i in range(tokens.len()) {
      if i == index {
        yield Tok(kind: tokens[i].kind, text:)
      } else {
        yield tokens[i]
      }
    }
  }
}

pure remove_at(tokens: List[Tok], index: Int) -> List[Tok] {
  collect {
    for i in range(tokens.len()) {
      yield tokens[i] when i != index
    }
  }
}

pure insert_after(tokens: List[Tok], index: Int, extra: Tok) -> List[Tok] {
  collect {
    for i in range(tokens.len()) {
      yield tokens[i]
      yield extra when i == index
    }
  }
}

pure truncate_at(tokens: List[Tok], index: Int) -> List[Tok] {
  collect {
    for i in range(tokens.len()) {
      yield tokens[i] when i <= index
    }
  }
}

pure mutate_once(rng: Rng, tokens: List[Tok]) -> MutOut {
  let indices = code_indices(tokens)
  return MutOut(rng, tokens, "none") when indices.is_empty()
  let d_pick = rng_below(rng, indices.len())
  let index = indices[d_pick.value]
  let d_kind = rng_below(d_pick.rng, 8)
  var r = d_kind.rng
  let token = tokens[index]
  if d_kind.value == 0 {
    let next = replace_at(tokens, index, "")
    return MutOut(r, next, "delete")
  }
  if d_kind.value == 1 {
    let d_extra = pick_str(r, name_pool_mutation)
    r = d_extra.rng
    let next = insert_after(tokens, index, Tok(kind: "ws", text: " " + token.text))
    return MutOut(r, next, "duplicate")
  }
  if d_kind.value == 2 {
    let pool = if token.kind == "word" { keyword_names } else { soft_names }
    let d_word = pick_str(r, pool)
    r = d_word.rng
    let next = replace_at(tokens, index, d_word.value)
    return MutOut(r, next, "replace")
  }
  if d_kind.value == 3 {
    var replacement = ""
    for pair in op_swaps {
      replacement = pair[1] when token.text == pair[0]
    }
    if replacement == "" {
      let d_word = pick_str(r, soft_names)
      r = d_word.rng
      replacement = d_word.value
    }
    let next = replace_at(tokens, index, replacement)
    return MutOut(r, next, "operator")
  }
  if d_kind.value == 4 {
    let next_index = if indices.len() > 1 { indices[(d_pick.value + 1) % indices.len()] } else { index }
    let next = replace_at(replace_at(tokens, index, tokens[next_index].text), next_index, token.text)
    return MutOut(r, next, "swap")
  }
  if d_kind.value == 5 {
    let next = insert_after(tokens, index, Tok(kind: "ws", text: "\n"))
    return MutOut(r, next, "newline")
  }
  if d_kind.value == 6 {
    let comments = collect {
      for i in range(tokens.len()) {
        yield i when tokens[i].kind == "comment"
      }
    }
    if !comments.is_empty() {
      let d_comment = rng_below(r, comments.len())
      r = d_comment.rng
      let next = remove_at(tokens, comments[d_comment.value])
      return MutOut(r, next, "comment")
    }
    let next = insert_after(tokens, index, Tok(kind: "ws", text: "\n"))
    return MutOut(r, next, "newline")
  }
  let next = truncate_at(tokens, index)
  MutOut(r, next, "truncate")
}

pure body_for(ret: Str) -> List[Str] {
  return ["  if (1 > 0) {", "    return;", "  }"] when ret == "void"
  return ["  const s = \"v\";", "  return s;"] when ret == "string"
  return ["  const ok = true;", "  return ok;"] when ret == "boolean"
  return ["  const v: number | string = 1;", "  return v;"] when ret == "number | string"
  ["  const n = 1;", "  return n;"]
}

pure t_function(rng: Rng) -> Gen {
  var r = rng
  let d_name = pick_str(r, plain_names)
  r = d_name.rng
  let name = d_name.value
  let d_variant = rng_below(r, 4)
  r = d_variant.rng
  let lines = collect {
    yield "// decl"
    if d_variant.value == 0 {
      let d_generic = pick_str(r, generic_types)
      r = d_generic.rng
      let d_params = pick_str(r, param_lists)
      r = d_params.rng
      let d_ret = pick_str(r, return_types)
      r = d_ret.rng
      yield f"function {name}{d_generic.value}({d_params.value}): {d_ret.value} {{"
      yield @body_for(d_ret.value)
      yield "}"
    } else if d_variant.value == 1 {
      yield f"async function {name}(a: number): Promise<number> {{"
      yield "  const r = await Promise.resolve(a);"
      yield "  return r + 1;"
      yield "}"
    } else if d_variant.value == 2 {
      yield f"function* {name}(n: number): Generator<number> {{"
      yield "  for (let i = 0; i < n; i++) {"
      yield "    yield i;"
      yield "  }"
      yield "}"
    } else {
      yield f"function {name}(a: number): number;"
      yield f"function {name}(a: string): string;"
      yield f"function {name}(a: number | string): number | string {{"
      yield "  return a;"
      yield "}"
    }
  }
  Gen(rng: r, template: "function-decl", code: lines.join("\n"))
}

pure t_class(rng: Rng) -> Gen {
  var r = rng
  let d_variant = rng_below(r, 6)
  r = d_variant.rng
  let lines = collect {
    if d_variant.value == 0 {
      let d_name = pick_str(r, class_names)
      r = d_name.rng
      let name = d_name.value
      let d_method = pick_str(r, plain_names)
      r = d_method.rng
      yield f"class {name} {{"
      yield "  id: number;"
      yield "  private count: number = 0;"
      yield "  constructor(id: number) {"
      yield "    this.id = id;"
      yield "  }"
      yield f"  {d_method.value}(a: number): number {{"
      yield "    return this.id + a;"
      yield "  }"
      yield "  get value(): number {"
      yield "    return this.id;"
      yield "  }"
      yield "  set value(v: number) {"
      yield "    this.id = v;"
      yield "  }"
      yield f"  static create(): {name} {{"
      yield f"    return new {name}(1);"
      yield "  }"
      yield "}"
    } else if d_variant.value == 1 {
      yield @[
        "interface Named {",
        "  name(): string;",
        "}",
        "class Base {",
        "  constructor(readonly id: number) {}",
        "  m(): number {",
        "    return this.id;",
        "  }",
        "}",
        "class Child extends Base implements Named {",
        "  name(): string {",
        "    return \"c\";",
        "  }",
        "  override m(): number {",
        "    return super.m() + 1;",
        "  }",
        "  constructor(id: number) {",
        "    super(id);",
        "  }",
        "  static kind = \"child\";",
        "}",
      ]
    } else if d_variant.value == 2 {
      yield @[
        "abstract class Shape {",
        "  abstract area(): number;",
        "  describe(): string {",
        "    return \"shape\";",
        "  }",
        "}",
        "class Square extends Shape {",
        "  constructor(private side: number) {",
        "    super();",
        "  }",
        "  area(): number {",
        "    return this.side * this.side;",
        "  }",
        "}",
      ]
    } else if d_variant.value == 3 {
      yield @[
        "class Store<T> {",
        "  private items: T[] = [];",
        "  add(item: T): this {",
        "    this.items.push(item);",
        "    return this;",
        "  }",
        "  get size(): number {",
        "    return this.items.length;",
        "  }",
        "  first(): T | undefined {",
        "    return this.items[0];",
        "  }",
        "  static of<T>(item: T): Store<T> {",
        "    return new Store<T>().add(item);",
        "  }",
        "}",
      ]
    } else if d_variant.value == 4 {
      yield @[
        "class Config {",
        "  readonly id: number = 1;",
        "  name?: string;",
        "  active!: boolean;",
        "  private secret = \"s\";",
        "  protected level = 0;",
        "  public static readonly kind = \"c\";",
        "  constructor(public label: string) {}",
        "  method(): string {",
        "    return this.label;",
        "  }",
        "}",
      ]
    } else {
      yield @[
        "class Counter {",
        "  #count = 0;",
        "  accessor step: number = 1;",
        "  bump(): number {",
        "    this.#count += this.step;",
        "    return this.#count;",
        "  }",
        "  static #zero(): number {",
        "    return 0;",
        "  }",
        "  static reset(c: Counter): void {",
        "    c.#count = Counter.#zero();",
        "  }",
        "}",
      ]
    }
  }
  Gen(rng: r, template: "class", code: lines.join("\n"))
}

pure t_interface_type(rng: Rng) -> Gen {
  var r = rng
  let d_variant = rng_below(r, 5)
  r = d_variant.rng
  let lines = collect {
    if d_variant.value == 0 {
      yield @[
        "interface Shape<T extends object = {}> {",
        "  readonly id: number;",
        "  name?: string;",
        "  map<U>(fn: (value: T) => U): U[];",
        "  [key: string]: unknown;",
        "}",
        "interface Callable {",
        "  (x: number): string;",
        "  new (x: number): object;",
        "}",
      ]
    } else if d_variant.value == 1 {
      yield @[
        "type Maybe<T> = T | null | undefined;",
        "type Pair<A, B = string> = [first: A, second: B];",
        "type Keys<T> = { [K in keyof T]-?: T[K] };",
        "type Lookup = Keys<{ a: number }>[\"a\"];",
        "type Cond<T> = T extends string ? \"s\" : T extends number ? \"n\" : never;",
        "type Unpack<T> = T extends (infer U)[] ? U : T;",
        "type Fn = (a: number, b?: string) => void;",
        "type Ctor = abstract new (a: number) => object;",
      ]
    } else if d_variant.value == 2 {
      yield @[
        r"type EventName<T extends string> = `on${Capitalize<T>}`;",
        "type Both = { a: 1 } & { b: 2 };",
        "type Tup = readonly [head: string, ...rest: number[]];",
        "type KeysOf = keyof { a: number; b: string };",
        "type Values = { a: number; b: string }[keyof { a: number; b: string }];",
        "type ReadonlyMap = { readonly [K in \"a\" | \"b\"]?: number };",
      ]
    } else if d_variant.value == 3 {
      yield @[
        "declare interface Ambient {",
        "  x: number;",
        "  readonly y?: string;",
        "}",
        "declare type Key = keyof Ambient;",
        "declare function amb(x: number): string;",
        "declare const glob: number;",
        "declare class AmbientClass {",
        "  m(): void;",
        "}",
      ]
    } else {
      yield @[
        "interface Source<out T> {",
        "  get(): T;",
        "}",
        "interface Sink<in T> {",
        "  put(v: T): void;",
        "}",
        "interface Both<in out T> {",
        "  relay(v: T): T;",
        "}",
        "type Alias<T> = T extends { value: infer U } ? U : never;",
      ]
    }
  }
  Gen(rng: r, template: "interface-type", code: lines.join("\n"))
}

pure t_enum_namespace(rng: Rng) -> Gen {
  var r = rng
  let d_variant = rng_below(r, 4)
  r = d_variant.rng
  let lines = collect {
    if d_variant.value == 0 {
      let d_name = pick_str(r, ["Color", "Mode", "Level", "State", "Kind"])
      r = d_name.rng
      yield @[
        f"enum {d_name.value} {{",
        "  Red,",
        "  Green = 2,",
        "  Blue = Green + 1,",
        "}",
        "const enum Flags {",
        "  None = 0,",
        "  A = 1 << 0,",
        "  B = 1 << 1,",
        "}",
      ]
    } else if d_variant.value == 1 {
      let d_name = pick_str(r, ["Color", "Mode", "Level", "State", "Kind"])
      r = d_name.rng
      yield @[
        f"enum {d_name.value} {{",
        "  Up = \"UP\",",
        "  Down = \"DOWN\",",
        "}",
        "declare enum AmbientEnum {",
        "  One,",
        "  Two = \"two\",",
        "}",
      ]
    } else if d_variant.value == 2 {
      yield @[
        "namespace Inner {",
        "  export const value = 1;",
        "  export function get(): number {",
        "    return value;",
        "  }",
        "  export namespace Nested {",
        "    export type T = string;",
        "  }",
        "}",
        "namespace Outer.Child {",
        "  export const x = 2;",
        "}",
        "module Legacy {",
        "  export const y = 3;",
        "}",
      ]
    } else {
      yield @[
        "declare namespace Amb {",
        "  const x: number;",
        "  function f(a: number): string;",
        "}",
        "namespace WithEnum {",
        "  export enum E {",
        "    A,",
        "    B,",
        "  }",
        "  export const v = E.B;",
        "}",
      ]
    }
  }
  Gen(rng: r, template: "enum-namespace", code: lines.join("\n"))
}

pure t_statements(rng: Rng) -> Gen {
  var r = rng
  let d_count = rng_below(r, 3)
  r = d_count.rng
  let picks = collect {
    for _ in range(d_count.value + 2) {
      let d_pick = rng_below(r, statement_lines.len())
      r = d_pick.rng
      yield d_pick.value
    }
  }
  let lines = collect {
    yield "// flow"
    yield "function flow(x: number, y: string): number {"
    yield "  const o = { a: 1, b: \"s\" };"
    yield "  const arr = [1, 2, 3];"
    yield "  let total = 0;"
    for index in picks { yield "  " + statement_lines[index] }
    yield "  return total;"
    yield "}"
  }
  Gen(rng: r, template: "statements", code: lines.join("\n"))
}

pure t_expressions(rng: Rng) -> Gen {
  var r = rng
  let d_count = rng_below(r, 3)
  r = d_count.rng
  let picks = collect {
    for _ in range(d_count.value + 3) {
      let d_pick = rng_below(r, expr_texts.len())
      r = d_pick.rng
      yield d_pick.value
    }
  }
  let lines = collect {
    yield "class Box {"
    yield "  constructor(public v: number) {}"
    yield "}"
    yield "function tag(s: TemplateStringsArray, ...v: unknown[]): string {"
    yield "  return s.join(\"\");"
    yield "}"
    yield "function f(n: number): number {"
    yield "  return n;"
    yield "}"
    yield "const x = 1;"
    yield "const y = 2;"
    yield "let i = 0;"
    yield "const b = 3;"
    yield "const o = { a: 1, b: \"s\" };"
    yield "const a = [1, 2, 3];"
    for index in range(picks.len()) {
      yield f"const r{index} = {expr_texts[picks[index]]};"
    }
  }
  Gen(rng: r, template: "expressions", code: lines.join("\n"))
}

pure t_destructuring(rng: Rng) -> Gen {
  var r = rng
  let d_count = rng_below(r, 4)
  r = d_count.rng
  var seen: Set[Int] = set.empty()
  let lines = collect {
    for _ in range(d_count.value + 3) {
      let d_pick = rng_below(r, pattern_lines.len())
      r = d_pick.rng
      yield pattern_lines[d_pick.value] when d_pick.value not in seen
      seen = seen.add(d_pick.value)
    }
  }
  Gen(rng: r, template: "destructuring", code: lines.join("\n"))
}

pure t_ts_forms(rng: Rng) -> Gen {
  var r = rng
  let d_count = rng_below(r, 3)
  r = d_count.rng
  let lines = collect {
    for _ in range(d_count.value + 2) {
      let d_pick = rng_below(r, ts_form_blocks.len())
      r = d_pick.rng
      yield @ts_form_blocks[d_pick.value].split("\n")
    }
  }
  Gen(rng: r, template: "ts-forms", code: lines.join("\n"))
}

pure t_jsx(rng: Rng) -> Gen {
  var r = rng
  let d_count = rng_below(r, 3)
  r = d_count.rng
  let lines = collect {
    yield @[
      "declare global {",
      "  namespace JSX {",
      "    interface Element {}",
      "    interface IntrinsicElements {",
      "      div: { id?: string; className?: string; children?: unknown };",
      "      span: { title?: string; children?: unknown };",
      "      button: { onClick?: () => void; disabled?: boolean; children?: unknown };",
      "      input: { value?: string; placeholder?: string; disabled?: boolean };",
      "      ul: { children?: unknown };",
      "      li: { key?: string; children?: unknown };",
      "    }",
      "  }",
      "}",
      "function Card(props: { title?: string; children?: unknown }) {",
      "  return <div>{props.children}</div>;",
      "}",
      "function App(props: { title: string; items: string[] }) {",
      "  return (",
      "    <div id=\"app\" className=\"root\">",
    ]
    for _ in range(d_count.value + 2) {
      let d_pick = rng_below(r, jsx_children.len())
      r = d_pick.rng
      yield "      " + jsx_children[d_pick.value]
    }
    yield @[
      "    </div>",
      "  );",
      "}",
      "const custom = <Card title=\"c\"><span>child</span></Card>;",
    ]
  }
  Gen(rng: r, template: "jsx", code: lines.join("\n"))
}

pure t_module_syntax(rng: Rng) -> Gen {
  var r = rng
  let d_count = rng_below(r, 4)
  r = d_count.rng
  var seen: Set[Int] = set.empty()
  let lines = collect {
    for _ in range(d_count.value + 2) {
      let d_pick = rng_below(r, export_blocks.len())
      r = d_pick.rng
      yield @export_blocks[d_pick.value].split("\n") when d_pick.value not in seen
      seen = seen.add(d_pick.value)
    }
  }
  Gen(rng: r, template: "module-syntax", code: lines.join("\n"))
}

pure t_escapes(rng: Rng) -> Gen {
  var r = rng
  let d_count = rng_below(r, 3)
  r = d_count.rng
  var seen: Set[Int] = set.empty()
  let lines = collect {
    for _ in range(d_count.value + 2) {
      let d_pick = rng_below(r, escape_lines.len())
      r = d_pick.rng
      yield escape_lines[d_pick.value] when d_pick.value not in seen
      seen = seen.add(d_pick.value)
    }
  }
  Gen(rng: r, template: "escapes", code: lines.join("\n"))
}

pure pad_number(value: Int, width: Int) -> Str {
  let digits = "0123456789"
  var out = ""
  var rest = value
  while rest > 0 or out.byte_len() < width {
    let digit = rest % 10
    out = digits.byte_slice(digit, 1) + out
    rest = rest / 10
    break when rest == 0 and out.byte_len() >= width
  }
  out
}


## Generate count deterministic programs from seed. Case ids run c0001.. and every program gets
## a trailing module marker after mutations so each case is an isolated module for tsc and XTS.
export pure generate(seed: Int, count: Int) -> List[OutCase] {
  var rng = rng_seed(seed)
  var records: List[OutCase] = []
  for index in range(count) {
    let d_template = pick_str(rng, template_names)
    rng = d_template.rng
    let grown = match d_template.value {
      "function-decl" => t_function(rng)
      "class" => t_class(rng)
      "interface-type" => t_interface_type(rng)
      "enum-namespace" => t_enum_namespace(rng)
      "statements" => t_statements(rng)
      "expressions" => t_expressions(rng)
      "destructuring" => t_destructuring(rng)
      "ts-forms" => t_ts_forms(rng)
      "jsx" => t_jsx(rng)
      "module-syntax" => t_module_syntax(rng)
      "escapes" => t_escapes(rng)
      else => t_function(rng)
    }
    rng = grown.rng
    var tokens = tokenize(grown.code)
    let d_mutations = rng_below(rng, 100)
    rng = d_mutations.rng
    let mutation_count = if d_mutations.value < 50 { 0 } else if d_mutations.value < 90 { 1 } else { 2 }
    let applied = collect {
      for _ in range(mutation_count) {
        let mutated = mutate_once(rng, tokens)
        rng = mutated.rng
        tokens = mutated.tokens
        yield mutated.name
      }
    }
    var code = ""
    for token in tokens { code += token.text }
    code += "\nexport {};\n"
    let id = "c" + pad_number(index + 1, 4)
    let jsx = grown.template == "jsx"
    let file = id + (if jsx { ".tsx" } else { ".ts" })
    let kind = if jsx { "jsx" } else { "source" }
    records += [OutCase(id:, template: grown.template, file:, kind:, code:, mutations: applied)]
  }
  records
}
