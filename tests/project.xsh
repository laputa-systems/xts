use src.core.model
use src.project.program
use tests.diagnostic_output

# The standard library declarations the check path's global environment reads; the earlier built-in name lists moved here as fixture data.
const standard_library_text = """
declare var AggregateError: any;
declare var Array: any;
declare var ArrayBuffer: any;
declare var AsyncFunction: any;
declare var AsyncGenerator: any;
declare var AsyncIterable: any;
declare var Atomics: any;
declare var BigInt: any;
declare var BigInt64Array: any;
declare var BigUint64Array: any;
declare var Boolean: any;
declare var DataView: any;
declare var Date: any;
declare var Error: any;
declare var EvalError: any;
declare var FinalizationRegistry: any;
declare var Float32Array: any;
declare var Float64Array: any;
declare var Function: any;
declare var Generator: any;
declare var Infinity: any;
declare var Int16Array: any;
declare var Int32Array: any;
declare var Int8Array: any;
declare var Intl: any;
declare var JSON: any;
declare var Map: any;
declare var Math: any;
declare var NaN: any;
declare var Number: any;
declare var Object: any;
declare var Promise: any;
declare var Proxy: any;
declare var RangeError: any;
declare var ReferenceError: any;
declare var Reflect: any;
declare var RegExp: any;
declare var Set: any;
declare var SharedArrayBuffer: any;
declare var String: any;
declare var Symbol: any;
declare var SyntaxError: any;
declare var TypeError: any;
declare var URIError: any;
declare var Uint16Array: any;
declare var Uint32Array: any;
declare var Uint8Array: any;
declare var Uint8ClampedArray: any;
declare var WeakMap: any;
declare var WeakRef: any;
declare var WeakSet: any;
declare var decodeURI: any;
declare var decodeURIComponent: any;
declare var encodeURI: any;
declare var encodeURIComponent: any;
declare var escape: any;
declare var eval: any;
declare var globalThis: any;
declare var isFinite: any;
declare var isNaN: any;
declare var parseFloat: any;
declare var parseInt: any;
declare var undefined: any;
declare var unescape: any;
declare var alert: any;
declare var atob: any;
declare var btoa: any;
declare var cancelAnimationFrame: any;
declare var clearInterval: any;
declare var clearTimeout: any;
declare var confirm: any;
declare var console: any;
declare var crypto: any;
declare var document: any;
declare var fetch: any;
declare var history: any;
declare var localStorage: any;
declare var location: any;
declare var navigator: any;
declare var performance: any;
declare var prompt: any;
declare var queueMicrotask: any;
declare var requestAnimationFrame: any;
declare var screen: any;
declare var sessionStorage: any;
declare var setInterval: any;
declare var setTimeout: any;
declare var structuredClone: any;
declare var window: any;
declare var AbortController: any;
declare var AbortSignal: any;
declare var Blob: any;
declare var CSS: any;
declare var CustomEvent: any;
declare var DOMParser: any;
declare var DOMException: any;
declare var Document: any;
declare var DocumentFragment: any;
declare var Element: any;
declare var Event: any;
declare var EventTarget: any;
declare var File: any;
declare var FileList: any;
declare var FileReader: any;
declare var FormData: any;
declare var Headers: any;
declare var HTMLElement: any;
declare var HTMLDivElement: any;
declare var HTMLInputElement: any;
declare var HTMLButtonElement: any;
declare var HTMLCanvasElement: any;
declare var HTMLFormElement: any;
declare var HTMLImageElement: any;
declare var HTMLAnchorElement: any;
declare var HTMLSpanElement: any;
declare var HTMLTemplateElement: any;
declare var HTMLTextAreaElement: any;
declare var HTMLLabelElement: any;
declare var HTMLSelectElement: any;
declare var HTMLParagraphElement: any;
declare var HTMLHeadingElement: any;
declare var HTMLUListElement: any;
declare var HTMLLIElement: any;
declare var HTMLTableElement: any;
declare var HTMLVideoElement: any;
declare var HTMLAudioElement: any;
declare var HTMLIFrameElement: any;
declare var HTMLLinkElement: any;
declare var HTMLScriptElement: any;
declare var HTMLStyleElement: any;
declare var HTMLBodyElement: any;
declare var HTMLHeadElement: any;
declare var HTMLDialogElement: any;
declare var HTMLOutputElement: any;
declare var HTMLProgressElement: any;
declare var HTMLDetailsElement: any;
declare var HTMLUnknownElement: any;
declare var Image: any;
declare var Node: any;
declare var NodeList: any;
declare var ReadableStream: any;
declare var Request: any;
declare var Response: any;
declare var SVGElement: any;
declare var ShadowRoot: any;
declare var Storage: any;
declare var Text: any;
declare var TextDecoder: any;
declare var TextEncoder: any;
declare var URL: any;
declare var URLSearchParams: any;
declare var WebSocket: any;
declare var Window: any;
declare var Worker: any;
declare var XMLHttpRequest: any;
interface Array<T> { length: number; push(...items: T[]): number; }
interface ArrayBuffer {}
interface ArrayBufferView {}
interface ArrayLike {}
interface Awaited {}
interface Capitalize {}
interface ConcatArray {}
interface NoInfer {}
interface AsyncGenerator {}
interface AsyncIterable {}
interface AsyncIterableIterator {}
interface AsyncIterator {}
interface Atomics {}
interface BigInt {}
interface BigInt64Array {}
interface BigUint64Array {}
interface Boolean {}
interface CallableFunction {}
interface ClassDecorator {}
interface ClassDecoratorContext {}
interface ClassFieldDecoratorContext {}
interface ClassGetterDecoratorContext {}
interface ClassMethodDecoratorContext {}
interface ClassSetterDecoratorContext {}
interface DataView {}
interface Date {}
interface DecoratorContext {}
interface DecoratorMetadata {}
interface DecoratorMetadataObject {}
interface Error { name: string; message: string; stack?: string; }
interface EvalError {}
interface Exclude {}
interface Extract {}
interface FinalizationRegistry {}
interface Float32Array {}
interface Float64Array {}
interface Function { apply(thisArg: any, argArray?: any): any; call(thisArg: any, ...argArray: any[]): any; bind(thisArg: any, ...argArray: any[]): any; toString(): string; name: string; length: number; prototype: any; }
interface Generator {}
interface GeneratorFunction {}
interface IArguments {}
interface ImportMeta {}
interface InstanceType {}
interface Int16Array {}
interface Int32Array {}
interface Int8Array {}
interface Iterable {}
interface IterableIterator {}
interface Iterator {}
interface JSON {}
interface Lowercase {}
interface Map<K, V> { get(key: K): V | undefined; set(key: K, value: V): this; has(key: K): boolean; size: number; }
interface Math {}
interface MethodDecorator {}
interface NewableFunction {}
interface NonNullable {}
interface Number { toFixed(digits?: number): string; toString(): string; valueOf(): number; }
interface Object { toString(): string; hasOwnProperty(v: string): boolean; valueOf(): Object; }
interface Omit {}
interface OmitThisParameter {}
interface Parameters {}
interface Partial {}
interface Pick {}
interface Promise<T> { then<TResult1 = T>(onfulfilled?: (value: T) => TResult1): Promise<TResult1>; catch<TResult = never>(onrejected?: (reason: any) => TResult): Promise<T | TResult>; }
interface PromiseLike {}
interface PropertyDecorator {}
interface PropertyDescriptor {}
interface PropertyDescriptorMap {}
interface PropertyKey {}
interface Readonly {}
interface ReadonlyArray<T> { length: number; }
interface ReadonlyMap {}
interface ReadonlySet {}
interface Record {}
interface ReferenceError {}
interface RegExp {}
interface Report {}
interface Required {}
interface ReturnType {}
interface Set<T> { add(value: T): this; has(value: T): boolean; size: number; }
interface SharedArrayBuffer {}
interface String { length: number; slice(start?: number, end?: number): string; normalize(form?: string): string; }
interface Symbol {}
interface SyntaxError {}
interface TemplateStringsArray {}
interface ThisParameterType {}
interface ThisType {}
interface TypeError {}
interface URIError {}
interface Uint16Array {}
interface Uint32Array {}
interface Uint8Array {}
interface Uint8ClampedArray {}
interface Uncapitalize {}
interface Uppercase {}
interface WeakMap {}
interface WeakRef {}
interface WeakSet {}
interface AbortController {}
interface AbortSignal {}
interface Blob {}
interface CSSStyleDeclaration {}
interface CustomEvent {}
interface DOMException {}
interface DOMRect {}
interface DOMTokenList {}
interface Document {}
interface DocumentFragment {}
interface Element {}
interface Event {}
interface EventTarget {}
interface File {}
interface FileList {}
interface FileReader {}
interface FormData {}
interface Headers {}
interface HTMLElement {}
interface HTMLCollection {}
interface HTMLDivElement {}
interface HTMLInputElement {}
interface HTMLButtonElement {}
interface HTMLCanvasElement {}
interface HTMLFormElement {}
interface HTMLImageElement {}
interface HTMLAnchorElement {}
interface HTMLSpanElement {}
interface HTMLTemplateElement {}
interface HTMLTextAreaElement {}
interface HTMLLabelElement {}
interface HTMLSelectElement {}
interface HTMLParagraphElement {}
interface HTMLHeadingElement {}
interface HTMLUListElement {}
interface HTMLLIElement {}
interface HTMLTableElement {}
interface HTMLVideoElement {}
interface HTMLAudioElement {}
interface HTMLIFrameElement {}
interface HTMLLinkElement {}
interface HTMLScriptElement {}
interface HTMLStyleElement {}
interface HTMLBodyElement {}
interface HTMLHeadElement {}
interface HTMLDialogElement {}
interface HTMLOutputElement {}
interface HTMLProgressElement {}
interface HTMLDetailsElement {}
interface HTMLUnknownElement {}
interface Image {}
interface Node {}
interface NodeList {}
interface ReadableStream {}
interface Request {}
interface Response {}
interface SVGElement {}
interface ShadowRoot {}
interface Storage {}
interface Text {}
interface TextDecoder {}
interface TextEncoder {}
interface URL { pathname: string; href: string; origin: string; host: string; hostname: string; protocol: string; port: string; search: string; hash: string; toString(): string; }
interface URLSearchParams {}
interface WebSocket {}
interface Window {}
interface Worker {}
interface XMLHttpRequest {}
"""
let standard_library = [model.Source(id: model.FileId(0), name: "lib.esnext.d.ts", text: standard_library_text)]

const fixture = p"tests/oracles/relations.ts"
const roots = """{"compilerOptions":{"noLib":true},"files":["globals.d.ts","main.ts"]}"""
const union_tsconfig = """{"compilerOptions":{"moduleResolution":"bundler","noLib":true}}"""
const ambient_stubs = "declare module 'vitest' {\n  export const test: {\n    (name: string, fn: () => void | Promise<void>): void\n    todo(name: string, fn: () => void | Promise<void>): void\n  }\n  export function describe(name: string, fn: () => void): void\n  export const expect: {\n    (actual: unknown): any\n    fail(message: string): never\n  }\n}\ndeclare module 'happy-dom' {\n  export class Window {\n    document: any\n  }\n}\n"
const ambient_typed_stubs = "declare module 'typed' {\n  export interface Item { value: string }\n  export type Handler = (code: number) => void\n}\n"
const ambient_box_stubs = "declare module 'cls' {\n  export class Box {\n    value: number\n    read(flag: boolean): string\n  }\n}\n"
const aliased_argument_library = "export type Table<T> = Map<string, T>;\nexport default function f(all?: Table<number>): number { return 1; }\n"
const map_library = "export default function g(all?: Map<string, number>): number { return 1; }\n"
const primitive_constraint_library = "export default function h<T extends string>(x: T): T { return x; }\n"
const handler_project_library = "export default function f(x: number): number { return x; }\n"
const mitt_entry = "import mitt from './m';\ninterface SomeEventData { name: string }\nconst emitter = mitt<{ foo: string; someEvent: SomeEventData; bar?: number }>();\nconst barHandler = (x?: number) => {};\nconst fooHandler = (x: string) => {};\nconst wildcardHandler = (_type: 'foo' | 'bar' | 'someEvent', _event: string | SomeEventData | number | undefined) => {};\n"
const overload_library = "type Procedure = (...args: any[]) => any\ntype Methods<T> = { [K in keyof T]: T[K] extends Procedure ? K : never }[keyof T]\ntype Getters<T> = { [K in keyof T]: T[K] extends Procedure ? never : K }[keyof T]\ninterface SpyBase { called: boolean }\nexport interface SpyResult<A extends any[] = any[], R = any> extends SpyBase { }\nexport function spyOn<T, S extends Getters<Required<T>>>(obj: T, methodName: { setter: S }, mock?: (arg: T[S]) => void): SpyResult<[T[S]], void>\nexport function spyOn<T, G extends Getters<Required<T>>>(obj: T, methodName: { getter: G }, mock?: () => T[G]): SpyResult<[], T[G]>\nexport function spyOn<T, M extends Methods<Required<T>>>(obj: T, methodName: M, mock?: T[M]): Required<T>[M] extends (...args: infer A) => infer R ? SpyResult<A, R> : never\nexport function spyOn<T>(obj: T, methodName: any, mock?: any): any { return null as any }\n"
const spy_result_library = "interface SpyBase { called: boolean }\nexport interface SpyResult<A extends any[] = any[], R = any> extends SpyBase {\n  willCall(cb: (...args: A) => R): this\n  nextResult(result: R): this\n  (...args: A): R\n}\nexport function spy<A extends any[], R>(cb?: (...args: A) => R): SpyResult<A, R> { return null as any }\n"
const promise_pattern_library = "export function wrap<T>(x: T): Promise<T> { return null as any }\nexport function unwrap<R extends Promise<any>>(x: R): R extends Promise<infer V> ? V : never { return null as any }\n"
const callable_instance_library = "type Procedure = (...args: any[]) => any\ntype Methods<T> = { [K in keyof T]: T[K] extends Procedure ? K : never }[keyof T]\ntype Getters<T> = { [K in keyof T]: T[K] extends Procedure ? never : K }[keyof T]\ninterface SpyBase { called: boolean }\nexport interface SpyResult<A extends any[] = any[], R = any> extends SpyBase { }\nexport interface SpyFn<A extends any[] = any[], R = any> extends SpyBase { (...args: A): R }\nexport function spyOn<T, S extends Getters<Required<T>>>(obj: T, methodName: { setter: S }, mock?: (arg: T[S]) => void): SpyResult<[T[S]], void>\nexport function spyOn<T, G extends Getters<Required<T>>>(obj: T, methodName: { getter: G }, mock?: () => T[G]): SpyResult<[], T[G]>\nexport function spyOn<T, M extends Methods<Required<T>>>(obj: T, methodName: M, mock?: T[M]): Required<T>[M] extends (...args: infer A) => infer R ? SpyResult<A, R> : never\nexport function spyOn<T>(obj: T, methodName: any, mock?: any): any { return null as any }\nexport function spy<A extends any[], R>(cb?: (...args: A) => R): SpyFn<A, R> { return null as any }\n"

const mapped_library = "export default function id<T extends readonly unknown[] | []>(values: T): { [P in keyof T]: T[P] } { return null as any }\n"
const awaited_source = "interface PromiseLike<T> {\n  then<TResult1 = T>(onfulfilled: (value: T) => TResult1): PromiseLike<TResult1>;\n}\ninterface Promise<T> {\n  then<TResult1 = T, TResult2 = never>(onfulfilled?: ((value: T) => TResult1 | PromiseLike<TResult1>) | undefined | null, onrejected?: ((reason: any) => TResult2 | PromiseLike<TResult2>) | undefined | null): Promise<TResult1 | TResult2>;\n}\ninterface PromiseConstructor {\n  all<T extends readonly unknown[] | []>(values: T): Promise<{ -readonly [P in keyof T]: Awaited<T[P]> }>;\n}\ndeclare var Promise: PromiseConstructor;\ntype Awaited<T> = T extends null | undefined ? T : T extends object & { then(onfulfilled: infer F, ...args: infer _): any } ? F extends ((value: infer V, ...args: infer _) => any) ? Awaited<V> : never : T;\n"
const indexed_source = "interface Bytes { [index: number]: number }\ninterface NamedBytes extends Bytes { name: string }\n"
const declared_source = "interface Function {\n  apply(this: Function, thisArg: any, argArray?: any): any;\n  call(this: Function, thisArg: any, ...argArray: any[]): any;\n  bind(this: Function, thisArg: any, ...argArray: any[]): any;\n  toString(): string;\n  prototype: any;\n  readonly length: number;\n  readonly name: string;\n  arguments: any;\n  caller: Function;\n  [Symbol.hasInstance](value: any): boolean;\n}\ninterface VoidFn { (): void }\ninterface RegExp { test(text: string): boolean }\ndeclare function start(handler: string | Function, timeout?: number, ...rest: any[]): number;\ndeclare function micro(callback: VoidFn): void;\ndeclare function stop(id: number): void;\n"

let globals_text = p"tests/globals.d.ts".read_text()?
var explicit: Map[Str] = {
  "main.ts": "import { count as n } from './values'; const total: number = n;",
  "values.ts": "export const count: number = 42;",
  "tsconfig.json": roots,
  "globals.d.ts": globals_text,
  "ambient.d.ts": "this unlisted file must not be checked",
}
let clean = check_recheck(explicit, program.empty_snapshot())?
assert clean.diagnostics.is_empty()
var names = explicit
names["values.ts"] = "export const value = 1; export const other = 2;"
names["main.ts"] = "import { value as x, other as y } from './values'; const n: number = x;"
let distinct = check_recheck(names, program.empty_snapshot())?
assert distinct.diagnostics.is_empty()
names["main.ts"] = names["main.ts"].replace("as y", with: "as x")
let collided = check_recheck(names, distinct.snapshot)?
assert collided.diagnostics == check_compile(names, .Check).diagnostics
assert [item.code for item in collided.diagnostics] == ["TS2300", "TS2300"]
assert [item.span for item in collided.diagnostics] == [model.Span(start: 18, end: 19), model.Span(start: 30, end: 31)]
names["main.ts"] = "const x = 2; import { value as x } from './values';"
let shadowed = check_recheck(names, collided.snapshot)?
assert shadowed.diagnostics.len() == 1 and shadowed.diagnostics[0].code == "TS2440"
assert shadowed.diagnostics[0].span == model.Span(start: 22, end: 32)
names["main.ts"] = "import { value as x } from './values'; interface x { value: number }"
assert check_recheck(names, shadowed.snapshot)?.diagnostics.is_empty()
const line_breaks = "/*😀*/\r\n\r\u{2028}/*🚀*/ const one: string = 1;\u{2029} const two: string = 2;"
let positions: Map[Str] = {"main.ts": line_breaks}
let position_errors = check_compile(positions, .Check).diagnostics
assert diagnostic_output.render(p"main.ts", line_breaks, position_errors) == "main.ts(4,14): error TS2322: Type 'number' is not assignable to type 'string'.\nmain.ts(5,8): error TS2322: Type 'number' is not assignable to type 'string'.\n"
var optional: Map[Str] = {"main.ts": """
interface Short { id: number }
interface Item { note?: string; id: number }
declare const short: Short;
const item: Item = short;
const text: string = item.note;
"""}
let read = check_recheck(optional, program.empty_snapshot())?
assert read.diagnostics.len() == 1 and read.diagnostics[0].code == "TS2322"
assert read.diagnostics[0].message == "Type 'string | undefined' is not assignable to type 'string'.\n  Type 'undefined' is not assignable to type 'string'."
assert check_compile(optional, .Emit).diagnostics.is_empty()
var required = optional
required["main.ts"] = optional["main.ts"].replace("note?", with: "note")
let promoted = check_recheck(required, read.snapshot)?
assert promoted.diagnostics == check_compile(required, .Check).diagnostics
assert promoted.diagnostics.len() == 1 and promoted.diagnostics[0].code == "TS2741"
assert check_recheck(optional, promoted.snapshot)?.diagnostics == read.diagnostics
assert check_recheck(optional, read.snapshot)?.hits == 2
const nested_prefix = "interface Link { next?: Link; value: number } declare const node: Link; const result: string = "
var nested_access: Map[Str] = {"main.ts": nested_prefix + "node.next /* gap */ .value;"}
let nullable = check_recheck(nested_access, program.empty_snapshot())?
assert [item.code for item in nullable.diagnostics] == ["TS2322", "TS18048"]
assert nullable.diagnostics[1].span == model.Span(start: nested_prefix.byte_len(), end: nested_prefix.byte_len() + 9)
nested_access["main.ts"] = nested_access["main.ts"].replace("next?", with: "next")
let definite = check_recheck(nested_access, nullable.snapshot)?
assert definite.diagnostics == check_compile(nested_access, .Check).diagnostics
assert [item.code for item in definite.diagnostics] == ["TS2322"]
var changed_export = explicit
changed_export["values.ts"] = "export const count: string = 'one';"
let rebound_export = check_recheck(changed_export, clean.snapshot)?
assert rebound_export.hits == 0 and rebound_export.diagnostics == check_compile(changed_export, .Check).diagnostics
assert rebound_export.diagnostics[0].code == "TS2322" and rebound_export.diagnostics[0].file == model.FileId(0)
changed_export["values.ts"] = "export const count: string = 1;"
let mismatched = check_compile(changed_export, .CheckedEmit)
assert mismatched.artifacts.is_empty() and mismatched.diagnostics.len() == 2
assert mismatched.diagnostics[0].file == model.FileId(0) and mismatched.diagnostics[0].span == model.Span(start: 45, end: 50)
assert mismatched.diagnostics[1].file == model.FileId(1) and mismatched.diagnostics[1].span == model.Span(start: 13, end: 18)
for declaration in ["<T>(x: T): number", "<T>(x?: T): T", "<T extends number>(x: T): T"] {
  let text = f"declare function id{declaration}; const result: string = id(1);"
  assert check_compile({"main.ts": text}, .Check).diagnostics[0].category == .Unsupported
}
for invalid in [
  globals_text.replace("interface RegExp {}", with: ""),
  globals_text.replace("Array<T>", with: "Array"),
  globals_text.replace("extends Function", with: "extends Absent"),
  globals_text.replace("extends Function", with: "extends CallableFunction"),
  globals_text + "interface Number { item: number } interface Number { item: string }",
] {
  var broken = explicit
  broken["globals.d.ts"] = invalid
  assert check_compile(broken, .Check).diagnostics[0].category == .Unsupported
  assert check_recheck(broken, clean.snapshot) is Err(_)
}
for invalid in ["[]", "null", "42"] {
  var broken = explicit
  broken["tsconfig.json"] = roots.replace("""["globals.d.ts","main.ts"]""", with: invalid)
  assert check_compile(broken, .Check).diagnostics[0].category == .Unsupported
}
p".work/tmp".mkdir()
let disk = fs.tempdir_in(p".work/tmp")?
for {key, value} in explicit { disk.write(fp"{key}".require()?, value) }
let base = disk.host_path()?
assert check_directory(base, .Check)?.diagnostics.is_empty()
var declared_only = explicit
declared_only["main.ts"] = explicit["main.ts"].replace("./values", with: "./declared.js")
declared_only["declared.d.ts"] = "export declare const count: number;"
disk.write(p"main.ts", declared_only["main.ts"])
disk.write(p"declared.d.ts", declared_only["declared.d.ts"])
assert check_compile(declared_only, program.Check).diagnostics.is_empty()
assert check_directory(base, program.Check)?.diagnostics.is_empty()
let bundled_declared = check_compile(declared_only, program.Bundle)
assert bundled_declared.diagnostics.len() == 1 and bundled_declared.diagnostics[0].code == "TS2307"
assert check_directory(base, program.Bundle)?.diagnostics == bundled_declared.diagnostics
disk.write(p"main.ts", explicit["main.ts"])
disk.symlink(target: p"globals.d.ts", path: p"linked.d.ts")
for invalid in ["linked.d.ts", "missing.d.ts", "../outside.d.ts", "nested/../globals.d.ts"] {
  disk.write(p"tsconfig.json", roots.replace("globals.d.ts", with: invalid))
  assert check_directory(base, .Check)?.diagnostics[0].category == .Unsupported
}
disk.write(p"tsconfig.json", roots.replace("main.ts", with: "other.ts"))
disk.write(p"other.ts", "const v: number = 'wrong';")
assert check_directory(base, .Check)?.diagnostics[0].category == .Unsupported
disk.write(p"tsconfig.json", roots.replace("\"main.ts\"", with: "\"main.ts\",\"other.ts\""))
assert check_directory(base, .Check)?.diagnostics[0].category == .Unsupported

var files: Map[Str] = {
  name: fp"tests/project/{name}".read_text()?
  for name in ["main.ts", "lib.ts", "ambient.d.ts", "tsconfig.json"]
}
let result = check_compile(files, .CheckedEmit)
let linked = check_compile(files, .CheckedBundle)
exit 1 unless result.diagnostics == [] and result.artifacts[0].output.mappings == "AAAA;AACA;AACA"
exit 1 unless result.artifacts[1].output.code == "export function identity(x) { return x; }"
exit 1 unless linked.bundle == "function identity(x) { return x; }\nconst result = identity(42);\nprint(result);"
let main = files.get("main.ts")?
var checked_source = files
checked_source["main.ts"] = main + "\ntype Factory = new () => any;"
for checked_mode in [program.Check, program.CheckedEmit, program.CheckedBundle] {
  let unsupported = check_compile(checked_source, checked_mode)
  assert unsupported.artifacts.is_empty() and unsupported.bundle == "" and unsupported.diagnostics[0].category == .Unsupported
  assert unsupported.diagnostics[0].span.start == main.byte_len() + 1
}
var aliases = files
aliases["main.ts"] = "import { identity as left, copy as right } from './lib'; const a: number = left(1); const b: number = right(42); print(b);"
aliases["lib.ts"] = files.get("lib.ts")? + "export function copy<T>(n: T): T { return n; }"
let checked_aliases = check_compile(aliases, .CheckedBundle)
exit 36 unless checked_aliases.diagnostics.is_empty() and checked_aliases.bundle == "function left(x) { return x; }\nfunction right(n) { return n; }\nconst a = left(1);\nconst b = right(42);\nprint(b);"
aliases["lib.ts"] = files.get("lib.ts")?
let missing_alias = check_compile(aliases, .CheckedBundle)
exit 37 unless missing_alias.bundle == "" and missing_alias.diagnostics[0].code == "TS2305"
let invalid: Map[Str] = {
  TS2307: main.replace("./lib", with: "./missing"),
  TS2305: main.replace("identity", with: "absent"),
  TS2322: main.replace("42", with: "'wrong'"),
  TS2304: main.replace("print(result)", with: "print(other)"),
  unsupported: main + "\ntype Factory = new () => any;",
}

for {key: code, value: text} in invalid {
  var changed = files
  changed["main.ts"] = text
  for action in [program.Check, program.CheckedEmit, program.CheckedBundle] {
    let rejected = check_compile(changed, action)
    exit 2 unless [item.code for item in rejected.diagnostics] == [code] and rejected.bundle == "" and rejected.artifacts.is_empty()
  }
}

files["ambient.d.ts"] = "declare function print(x: string): void;"
exit 3 unless [item.code for item in check_compile(files, .Check).diagnostics] == ["TS2345"]
let unchecked = check_compile(files, .Emit)
exit 4 unless unchecked == result and check_compile(files, .Bundle) == linked
files["ambient.d.ts"] = "declare function print(x: number): void;"
files["main.ts"] = invalid.get("TS2322")?
let failure = check_compile(files, .Check).diagnostics[0]
exit 5 unless failure.category == .Semantic and failure.file == model.FileId(0)
exit 6 unless failure.message == "Type 'string' is not assignable to type 'number'."
exit 7 unless failure.span == model.Span(start: 40, end: 46)
exit 8 unless "identity('wrong')" in check_compile(files, .Bundle).bundle
exit 9 unless "identity('wrong')" in check_compile(files, .Emit).artifacts[0].output.code
files["main.ts"] = main.replace("print(result);", with: "")
let only = check_compile(files, .Check)
exit 10 unless only.diagnostics.is_empty() and only.artifacts.is_empty() and only.bundle == ""
exit 11 unless check_compile(files, .Bundle).diagnostics[0].category == .Unsupported
let isolated: Map[Str] = {"main.ts": main}
exit 12 unless check_compile(isolated, .Emit).artifacts.len() == 1
files["main.ts"] = p"tests/relation.ts".read_text()?
let recursive = check_compile(files, .Check)
exit 13 unless [item.code for item in recursive.diagnostics] == ["TS2322", "TS2322"]
exit 14 unless [item.span for item in recursive.diagnostics] == [model.Span(start: 292, end: 297), model.Span(start: 325, end: 331)]
for item in recursive.diagnostics {
  exit 15 unless item.file == failure.file and item.message == failure.message and item.category == .Semantic
}
files["main.ts"] = files.get("main.ts")?.replace("Source<number>", with: "Source<string>")
exit 16 unless check_compile(files, .Check).diagnostics[0].span.start == 186

var multiple: Map[Str] = {
  name: fp"tests/multiple/{name}".read_text()?
  for name in ["main.ts", "left.ts", "right.ts", "ambient.d.ts", "tsconfig.json"]
}
let graph = check_compile(multiple, .CheckedBundle)
exit 17 unless graph.diagnostics == [] and graph.bundle == check_compile(multiple, .Bundle).bundle
exit 18 unless "function left(x)" in graph.bundle and "function right(item)" in graph.bundle
exit 19 unless check_compile(multiple, .CheckedEmit).artifacts.len() == 3
var shared = multiple
shared["main.ts"] = shared.get("main.ts")?.replace("./right.js", with: "./left.js")
let artifacts = check_compile(shared, .CheckedEmit).artifacts
exit 22 unless artifacts.len() == 2 and "from \"./left.js\";" in artifacts[0].output.code
exit 23 when ".js.js" in artifacts[0].output.code
multiple["right.ts"] = multiple.get("right.ts")?.replace("identity", with: "missing")
exit 20 unless check_compile(multiple, .Check).diagnostics[0].code == "TS2305"
exit 21 unless check_compile(multiple, .Bundle).bundle == ""

let from_disk = check_directory(p"tests/graph", .Bundle)?
exit 24 unless from_disk.diagnostics == [] and from_disk.bundle == "const m1_0 = 1;\nconst m2_0 = 42;\nprint(m2_0);\nprint(m1_0);\n"
var cycle: Map[Str] = {
  name: fp"tests/graph/{name}".read_text()?
  for name in ["main.ts", "left.ts", "right.ts", "tsconfig.json"]
}
exit 25 unless check_compile(cycle, .Bundle) == from_disk
var combined = cycle
combined["main.ts"] = "import { answer as m1_0, same } from './left'; print(m1_0); print(same);"
exit 33 unless check_compile(combined, .Bundle) == from_disk
combined["left.ts"] = "export { same as answer, extra as same } from './right';"
combined["right.ts"] = "export const same = 42; export const extra = 1;"
let forwarded = check_compile(combined, .Bundle)
exit 34 unless forwarded.diagnostics.is_empty() and forwarded.bundle == "const m2_0 = 42;\nconst m2_1 = 1;\nprint(m2_0);\nprint(m2_1);\n"
let emitted = check_compile(combined, .Emit)
exit 35 unless emitted.artifacts[0].output.code == "import { answer as m1_0, same } from './left.js';\nprint(m1_0);\nprint(same);"
cycle["right.ts"] = "export { same } from './absent';"
let absent = check_compile(cycle, .Bundle)
exit 26 unless absent.bundle == "" and absent.diagnostics[0].file == model.FileId(2) and absent.diagnostics[0].code == "TS2307"
cycle["right.ts"] = "export { answer as same } from './left';"
exit 27 unless check_compile(cycle, .Bundle).diagnostics[0].category == .Unsupported

for name in diagnostic_output.cases {
  let root = fp"tests/oracles/{name}"
  let checked = check_directory(root, .Check)?
  let actual = diagnostic_output.render_project(root, checked.diagnostics)?
  exit 28 unless actual == fp"{root}/expected".read_text()?
}
let text = fixture.read_text()?
let ordered = check_compile({"main.ts": text}, .Check)
exit 29 unless diagnostic_output.render(fixture, text, ordered.diagnostics) == p"tests/oracles/relations.expected".read_text()?
const standalone: Map[Str] = {"main.ts": "interface Box { item: number } declare const box: Box; const x: number = box.item;"}
let plain = check_compile(standalone, .Emit)
exit 30 unless plain.artifacts[0].output.code == "\"use strict\";\nconst x = box.item;"
exit 31 unless check_compile(standalone, .CheckedEmit) == plain
let rejected = check_compile({"main.ts": text}, .CheckedEmit)
exit 32 unless rejected == ordered and rejected.artifacts.is_empty()


const barrel: Map[Str] = {"main.ts": "export * from './data'; export * as ns from 'pkg';"}
let transpiled = check_compile(barrel, .Emit)
assert transpiled.diagnostics.is_empty() and transpiled.artifacts.len() == 1
assert transpiled.artifacts[0].output.code == "export * from './data.js';\nexport * as ns from 'pkg';"
for op in [program.Check, program.Bundle, program.CheckedBundle, program.CheckedEmit] {
  let star_error = check_compile(barrel, op)
  assert star_error.diagnostics.len() == 1 and star_error.diagnostics[0].category == .Unsupported
  assert star_error.artifacts.is_empty() and star_error.bundle == ""
}
let diamond = check_directory(p"tests/stars", .Bundle)?
assert diamond.diagnostics.is_empty() and diamond.bundle == "const m4_0 = 42;\nprint(m4_0);\n"
var stars: Map[Str] = {
  name: fp"tests/stars/{name}".read_text()?
  for name in ["main.ts", "barrel.ts", "left.ts", "right.ts", "origin.ts", "tsconfig.json"]
}
assert check_compile(stars, .Bundle) == diamond
var checked_stars: Map[Str] = stars
checked_stars["ambient.d.ts"] = ""
let stars_cycle = check_compile(checked_stars, .Check).diagnostics
assert stars_cycle.len() == 1 and stars_cycle[0].category == .Unsupported and stars_cycle[0].message == "Re-export cycle"
stars["right.ts"] = "export const answer = 42;"
let ambiguous = check_compile(stars, .Bundle)
assert ambiguous.diagnostics[0].category == .Unsupported and ambiguous.bundle == ""
stars["barrel.ts"] = "export * from './left'; export * from './right'; export const answer = 7;"
let shadow = check_compile(stars, .Bundle)
assert shadow.diagnostics.is_empty() and shadow.bundle.ends_with("print(m1_0);\n")
stars["barrel.ts"] = "export * from './left'; export * from './right'; export { answer } from './right';"
let selected = check_compile(stars, .Bundle)
assert selected.diagnostics.is_empty() and selected.bundle.ends_with("print(m3_0);\n")
stars["barrel.ts"] = "export * from './barrel';"
assert check_compile(stars, .Bundle) == ambiguous
stars["barrel.ts"] = "export * as answer from './origin';"
assert check_compile(stars, .Bundle).diagnostics[0].category == .Unsupported
var public_stars: Map[Str] = {
  "main.ts": "export * from './left'; export * from './right'; print(3);",
  "left.ts": "export * from './main'; export * from './shared'; export const clash = 10; print(1);",
  "right.ts": "export * from './shared'; export const clash = 20; print(2);",
  "shared.ts": "export let value = 1; export function update() { value += 2; } print(value);",
  "tsconfig.json": p"tests/project/tsconfig.json".read_text()?,
}
let star_dir = fs.tempdir_in(p".work/tmp")?
for {key, value} in public_stars { star_dir.write(fp"{key}".require()?, value) }
let star_bundle = check_compile(public_stars, .Bundle)
assert star_bundle.diagnostics.is_empty()
assert check_directory(star_dir.host_path()?, .Bundle)? == star_bundle
assert star_bundle.bundle == "const m1_0 = 10;\nconst m2_0 = 20;\nlet m3_0 = 1;\nfunction m3_1() { m3_0 += 2; }\nprint(m3_0);\nprint(1);\nprint(2);\nprint(3);\nexport { m3_0 as value };\nexport { m3_1 as update };\n"
assert check_compile(public_stars, .CheckedBundle).diagnostics[0].category == .Unsupported
public_stars["main.ts"] += "export const clash = 30;"
let explicit_entry = check_compile(public_stars, .Bundle)
assert explicit_entry.diagnostics.is_empty()
assert explicit_entry.bundle.ends_with("export { m0_0 as clash };\nexport { m3_0 as value };\nexport { m3_1 as update };\n")
var captures: Map[Str] = {
  "main.ts": "import { live } from './bridge'; import { increment } from './state'; const before: number = live; increment(); const after: number = live; print(before); print(after);",
  "bridge.ts": "export { value as live } from './state'; print(2);",
  "state.ts": "export let value = 1; export function increment() { value += 3; } print(value);",
  "tsconfig.json": p"tests/project/tsconfig.json".read_text()?,
}
let capture_dir = fs.tempdir_in(p".work/tmp")?
for {key, value} in captures { capture_dir.write(fp"{key}".require()?, value) }
let capture_path = capture_dir.host_path()?
let captured = check_compile(captures, .Bundle)
assert captured.diagnostics.is_empty() and check_directory(capture_path, .Bundle)? == captured
assert captured.bundle == "let m2_0 = 1;\nfunction m2_1() { m2_0 += 3; }\nprint(m2_0);\nprint(2);\nconst m0_0 = m2_0;\nm2_1();\nconst m0_1 = m2_0;\nprint(m0_0);\nprint(m0_1);\n"
captures["main.ts"] = "import './bridge';"
captures["bridge.ts"] = "import './state'; export let value = 1;"
captures["state.ts"] = "import { value } from './bridge'; const before: number = value; print(before);"
for {key, value} in captures { capture_dir.write(fp"{key}".require()?, value) }
let capture_cycle = check_compile(captures, .Bundle)
assert capture_cycle.bundle == "" and capture_cycle.diagnostics[0].category == .Unsupported
assert check_directory(capture_path, .Bundle)? == capture_cycle
var entry_exports: Map[Str] = {
  "main.ts": "export { live as current, update } from './bridge'; export let value = 1; export function change() { value += 3; } print(value);",
  "bridge.ts": "export { value as live, change as update } from './main'; print(2);",
  "tsconfig.json": p"tests/project/tsconfig.json".read_text()?,
}
let export_dir = fs.tempdir_in(p".work/tmp")?
for {key, value} in entry_exports { export_dir.write(fp"{key}".require()?, value) }
let export_path = export_dir.host_path()?
let exported_graph = check_compile(entry_exports, .Bundle)
assert exported_graph.diagnostics.is_empty()
assert check_directory(export_path, .Bundle)? == exported_graph
assert exported_graph.bundle == "let m0_0 = 1;\nfunction m0_1() { m0_0 += 3; }\nprint(2);\nprint(m0_0);\nexport { m0_0 as current };\nexport { m0_1 as update };\nexport { m0_0 as value };\nexport { m0_1 as change };\n"
entry_exports["bridge.ts"] = "import { value } from './main'; print(value); export { value as live, change as update } from './main';"
export_dir.write(p"bridge.ts", entry_exports["bridge.ts"])
let before_init = check_compile(entry_exports, .Bundle)
assert before_init.bundle == "" and before_init.diagnostics[0].category == .Unsupported
assert check_directory(export_path, .Bundle)? == before_init
var hoisted: Map[Str] = {
  "main.ts": "print(0); bump(); print(live); import { live, bump } from './bridge'; import './state'; export {};",
  "bridge.ts": "print(2); export { value as live, increment as bump } from './state';",
  "state.ts": "export let value = 1; export function increment() { value += 3; } print(value);",
  "tsconfig.json": p"tests/project/tsconfig.json".read_text()?,
}
let before_import = check_compile(hoisted, .Bundle)
assert before_import.diagnostics.is_empty()
assert before_import.bundle == "let m2_0 = 1;\nfunction m2_1() { m2_0 += 3; }\nprint(m2_0);\nprint(2);\nprint(0);\nm2_1();\nprint(m2_0);\n"
hoisted["main.ts"] = "import { live, bump } from './bridge'; import './state'; print(0); bump(); print(live);"
assert check_compile(hoisted, .Bundle) == before_import
hoisted["main.ts"] = "print(0); import './bridge';"
hoisted["bridge.ts"] = "import './state'; export let value = 1;"
hoisted["state.ts"] = "print(value); import { value } from './bridge';"
let early_read = check_compile(hoisted, .Bundle)
assert early_read.bundle == "" and early_read.artifacts.is_empty() and early_read.diagnostics[0].category == .Unsupported
hoisted["main.ts"] = "print(0); import './absent';"
let missing_late = check_compile(hoisted, .Bundle)
assert missing_late.bundle == "" and missing_late.diagnostics[0].code == "TS2307"
var bare_files: Map[Str] = {
  "main.ts": "import './setup'; print(2);",
  "setup.ts": "print(1);",
  "tsconfig.json": p"tests/project/tsconfig.json".read_text()?,
}
let bare_bundle = check_compile(bare_files, .Bundle)
assert bare_bundle.diagnostics.is_empty() and bare_bundle.bundle == "print(1);\nprint(2);\n"
for op in [program.Check, program.CheckedEmit, program.CheckedBundle] {
  let checked_bare = check_compile(bare_files, op)
  assert checked_bare.diagnostics[0].category == .Unsupported and checked_bare.artifacts.is_empty() and checked_bare.bundle == ""
}
bare_files["main.ts"] = "import './missing';"
let missing_bare = check_compile(bare_files, .Bundle)
assert missing_bare.diagnostics[0].code == "TS2307" and missing_bare.bundle == ""
const effects: Map[Str] = {"main.ts": "import './first.js'; import 'second'; export {};"}
let emitted_effects = check_compile(effects, .Emit)
assert emitted_effects.diagnostics.is_empty()
assert emitted_effects.artifacts[0].output.code == "import './first.js';\nimport 'second';"
for op in [program.Bundle, program.CheckedEmit] {
  let blocked = check_compile(effects, op)
  assert blocked.diagnostics[0].category == .Unsupported and blocked.bundle == "" and blocked.artifacts.is_empty()
}
const erased: Map[Str] = {
  "main.ts": "import type { A } from 'missing';\nexport type { B } from 'other';\nexport type * from 'third';\nimport { type C, type as answer } from './lib';\nprint(answer);",
  "lib.ts": "export { type D } from 'missing'; export const type = 42;",
  "tsconfig.json": """{"compilerOptions":{"moduleResolution":"bundler","noLib":true}}""",
}
let erased_js = check_compile(erased, .Emit)
assert erased_js.diagnostics.is_empty()
assert erased_js.artifacts[0].output.code == "import { type as answer } from './lib.js';\nprint(answer);"
assert erased_js.artifacts[0].output.mappings == "AAGA;AACA"
assert erased_js.artifacts[1].output.code == "export const type = 42;"
let erased_bundle = check_compile(erased, .Bundle)
assert erased_bundle.diagnostics.is_empty() and erased_bundle.bundle == "const m1_0 = 42;\nprint(m1_0);\n"
assert check_compile(erased, .CheckedBundle).diagnostics[0].category == .Unsupported
let with_alias: Map[Str] = {
  "main.ts": "type Factory = new (...args: any[]) => any;\nimport { answer } from './lib';\nprint(answer);",
  "lib.ts": "export type Value = number;\nexport const answer = 42;",
  "tsconfig.json": erased.get("tsconfig.json")?,
}
let alias_output = check_compile(with_alias, .Emit)
assert alias_output.diagnostics.is_empty()
assert alias_output.artifacts[0].output.code == "import { answer } from './lib.js';\nprint(answer);"
assert alias_output.artifacts[0].output.mappings == "AACA;AACA"
assert alias_output.artifacts[1].output.code == "export const answer = 42;"
assert check_compile(with_alias, .Bundle) == erased_bundle

# Standard library sources precede the program graph in checked operations: main.ts takes the file id after the libraries, and the snapshot orders libraries, graph sources, then ambient declarations.
let lib_source = model.Source(id: model.FileId(0), name: "lib.test.d.ts", text: globals_text)
let libraries = [lib_source]
const library_files: Map[Str] = {
  "main.ts": "import { count as n } from './values'; const total: number = n;",
  "values.ts": "export const count: number = 42;",
  "tsconfig.json": """{"compilerOptions":{"moduleResolution":"bundler","noLib":true}}""",
  "ambient.d.ts": "",
}
assert "globals.d.ts" not in library_files
let checked_library = check_compile(library_files, .Check, libraries)
assert checked_library.diagnostics == [] and checked_library.artifacts.is_empty() and checked_library.bundle == ""
let first_library = check_recheck(library_files, program.empty_snapshot(), libraries)?
assert first_library.diagnostics == checked_library.diagnostics and first_library.hits == 0
assert [item.source.name for item in first_library.snapshot.sources] == ["lib.test.d.ts", "main.ts", "values.ts", "ambient.d.ts"]
assert [item.source.id.index for item in first_library.snapshot.sources] == [0, 1, 2, 3]
let again_library = check_recheck(library_files, first_library.snapshot, libraries)?
assert again_library.hits > 0 and again_library.diagnostics == checked_library.diagnostics
let second_lib_source = model.Source(id: model.FileId(1), name: "lib.extra.d.ts", text: "interface Extra {}\n")
let two_libraries = [lib_source, second_lib_source]
let two_library_check = check_compile(library_files, .Check, two_libraries)
assert two_library_check.diagnostics == []
let two_library_snapshot = check_recheck(library_files, program.empty_snapshot(), two_libraries)?
assert [item.source.id.index for item in two_library_snapshot.snapshot.sources] == [0, 1, 2, 3, 4]
assert [item.source.name for item in two_library_snapshot.snapshot.sources] == ["lib.test.d.ts", "lib.extra.d.ts", "main.ts", "values.ts", "ambient.d.ts"]

# A wrong entry reports the file id after the supplied libraries, and checked operations publish no artifacts or bundle.
var wrong_library_files: Map[Str] = library_files
wrong_library_files["main.ts"] = "import { count as n } from './values'; const total: string = n;"
for op in [program.Check, program.CheckedEmit, program.CheckedBundle] {
  let wrong_library = check_compile(wrong_library_files, op, libraries)
  assert wrong_library.diagnostics.len() == 1 and wrong_library.diagnostics[0].code == "TS2322"
  assert wrong_library.diagnostics[0].file == model.FileId(1)
  assert wrong_library.artifacts.is_empty() and wrong_library.bundle == ""
}
let wrong_two_libraries = check_compile(wrong_library_files, .CheckedEmit, two_libraries)
assert wrong_two_libraries.diagnostics[0].file == model.FileId(2) and wrong_two_libraries.artifacts.is_empty() and wrong_two_libraries.bundle == ""

# Emit and bundle ignore libraries entirely, even libraries that would fail parsing when checked.
let syntax_library = model.Source(id: model.FileId(0), name: "lib.test.d.ts", text: "declare const x: ;")
let emitted_library = check_compile(library_files, .Emit)
assert check_compile(library_files, .Emit, [syntax_library]) == emitted_library
assert check_compile(library_files, .Emit, libraries) == emitted_library
let bundled_library = check_compile(library_files, .Bundle)
assert bundled_library.diagnostics == []
assert check_compile(library_files, .Bundle, [syntax_library]) == bundled_library
assert check_compile(library_files, .Bundle, libraries) == bundled_library

# A library syntax error fails every checked operation with all library parse diagnostics in source order and no artifacts or bundle.
let bad_library = check_compile(library_files, .Check, [syntax_library])
assert bad_library.artifacts.is_empty() and bad_library.bundle == ""
assert bad_library.diagnostics.len() == 1
assert bad_library.diagnostics[0].code == "TS1110" and bad_library.diagnostics[0].span == model.Span(start: 17, end: 18)
assert bad_library.diagnostics[0].file == model.FileId(0)
for op in [program.Check, program.CheckedEmit, program.CheckedBundle] {
  let failed_library = check_compile(library_files, op, [syntax_library])
  assert failed_library.diagnostics == bad_library.diagnostics and failed_library.artifacts.is_empty() and failed_library.bundle == ""
}
let second_syntax_library = model.Source(id: model.FileId(1), name: "lib.two.d.ts", text: "declare const y: ;")
let both_syntax = check_compile(library_files, .Check, [syntax_library, second_syntax_library])
assert both_syntax.diagnostics.len() == 2
assert [item.file for item in both_syntax.diagnostics] == [model.FileId(0), model.FileId(1)]
assert [item.code for item in both_syntax.diagnostics] == ["TS1110", "TS1110"]
assert [item.span for item in both_syntax.diagnostics] == [model.Span(start: 17, end: 18), model.Span(start: 17, end: 18)]
assert both_syntax.artifacts.is_empty() and both_syntax.bundle == ""

# An unsupported library declaration shape is rejected by the globals gate, not checked semantically.
let unsupported_library = model.Source(id: model.FileId(0), name: "lib.test.d.ts", text: globals_text.replace("interface RegExp {}", with: ""))
let unsupported_result = check_compile(library_files, .Check, [unsupported_library])
assert unsupported_result.diagnostics.len() == 1
assert unsupported_result.diagnostics[0].category == .Unsupported and unsupported_result.diagnostics[0].message == "Unsupported global interface environment"
assert unsupported_result.diagnostics[0].file == model.FileId(0)
assert unsupported_result.artifacts.is_empty() and unsupported_result.bundle == ""
let realish_library = model.Source(id: model.FileId(0), name: "lib.test.d.ts", text: "declare var window: number;\n")
let realish_result = check_compile(library_files, .Check, [realish_library])
assert realish_result.diagnostics.len() == 1 and realish_result.diagnostics[0].category == .Unsupported

# Recheck reuses identical library sources and parses changed text afresh; both agree with compile.
let changed_library = model.Source(id: model.FileId(0), name: "lib.test.d.ts", text: globals_text + "interface Extra {}\n")
let changed_valid = check_recheck(library_files, first_library.snapshot, [changed_library])?
assert changed_valid.diagnostics == check_compile(library_files, .Check, [changed_library]).diagnostics
var changed_shape_diagnostics: List[model.Diagnostic] = []
match check_recheck(library_files, first_library.snapshot, [unsupported_library]) {
  Ok(update) => { changed_shape_diagnostics = update.diagnostics }
  Err(shape_failure) => { changed_shape_diagnostics = shape_failure.diagnostics }
}
assert changed_shape_diagnostics == unsupported_result.diagnostics
var changed_syntax_diagnostics: List[model.Diagnostic] = []
match check_recheck(library_files, first_library.snapshot, [syntax_library]) {
  Ok(update) => { changed_syntax_diagnostics = update.diagnostics }
  Err(syntax_failure) => { changed_syntax_diagnostics = syntax_failure.diagnostics }
}
assert changed_syntax_diagnostics == bad_library.diagnostics

# Library sources extend the tsconfig declaration-root environment rather than replacing it.
var rooted_files: Map[Str] = {
  "main.ts": "import { count as n } from './values'; const total: number = n;",
  "values.ts": "export const count: number = 42;",
  "tsconfig.json": """{"compilerOptions":{"noLib":true},"files":["globals.d.ts","main.ts"]}""",
  "globals.d.ts": globals_text,
}
assert check_compile(rooted_files, .Check).diagnostics == []
let extra_library = model.Source(id: model.FileId(0), name: "lib.extra.d.ts", text: "interface Extra {}\n")
assert check_compile(rooted_files, .Check, [extra_library]).diagnostics == []
let duplicated_library = check_compile(rooted_files, .Check, [lib_source])
assert duplicated_library.diagnostics.len() == 1 and duplicated_library.diagnostics[0].category == .Unsupported

# Directory checks thread libraries through to compile on a disk project.
let library_disk = fs.tempdir_in(p".work/tmp")?
for {key, value} in library_files { library_disk.write(fp"{key}".require()?, value) }
let library_disk_path = library_disk.host_path()?
let library_from_disk = check_directory(library_disk_path, .Check, libraries)?
assert library_from_disk == check_compile(library_files, .Check, libraries) and library_from_disk.diagnostics.is_empty()
library_disk.write(p"main.ts", wrong_library_files["main.ts"])
let wrong_from_disk = check_directory(library_disk_path, .Check, libraries)?
assert wrong_from_disk == check_compile(wrong_library_files, .Check, libraries)
assert wrong_from_disk.diagnostics.len() == 1 and wrong_from_disk.diagnostics[0].file == model.FileId(1)
library_disk.write(p"main.ts", library_files["main.ts"])
let syntax_from_disk = check_directory(library_disk_path, .Check, [syntax_library])?
assert syntax_from_disk == bad_library
library_disk.close()
# Default imports are graph edges in checked operations: the default export binds a primitive value, a wrong assignment reports TS2322 at the declared name, and a module without a default export reports TS1192 at the imported name.
var default_imports: Map[Str] = {
  "main.ts": "import value from './m';\nconst total: number = value;\n",
  "m.ts": "export default 42;\n",
  "tsconfig.json": """{"compilerOptions":{"moduleResolution":"bundler","noLib":true}}""",
  "ambient.d.ts": "",
}
let default_checked = check_compile(default_imports, .Check)
assert default_checked.diagnostics.is_empty()
var default_wrong = default_imports
default_wrong["main.ts"] = "import value from './m';\nconst total: string = value;\n"
let default_mismatch = check_compile(default_wrong, .Check)
assert default_mismatch.diagnostics.len() == 1 and default_mismatch.diagnostics[0].code == "TS2322"
assert default_mismatch.diagnostics[0].file == model.FileId(0)
assert default_mismatch.diagnostics[0].span == model.Span(start: 31, end: 36)
var default_absent = default_imports
default_absent["m.ts"] = "export const other = 1;\n"
let no_default = check_compile(default_absent, .Check)
assert [item.code for item in no_default.diagnostics] == ["TS1192"]
assert no_default.diagnostics[0].span == model.Span(start: 7, end: 12)
var two_defaults: Map[Str] = {
  "main.ts": "import value from './one';\nimport other from './two';\nconst a: number = value;\nconst b: number = other;\n",
  "one.ts": "export default 1;\n",
  "two.ts": "export default 2;\n",
  "tsconfig.json": default_imports["tsconfig.json"]?,
  "ambient.d.ts": "",
}
assert check_compile(two_defaults, .Check).diagnostics.is_empty()

# A library exporting an interface and modeled type aliases keeps their type-only bindings: a union alias, a function type alias with a type parameter default, a generic function type and an alias of a type parameter all check.
var typed_library: Map[Str] = default_imports
typed_library["m.ts"] = "export interface Item { value: string }\nexport type EventType = string | symbol;\nexport type Handler<T = unknown> = (event: T) => void;\nexport type Generic = <T>(x: T) => T;\nexport type Identity<T> = T;\nexport type Defaulted<T extends string = 'a'> = (x: T) => void;\nexport default 42;\n"
typed_library["main.ts"] = "import value from './m';\nimport { Item, Handler } from './m';\nconst total: number = value;\n"
assert check_compile(typed_library, .Check).diagnostics.is_empty()

# An exported type alias the checker cannot model reports the construct at the alias statement.
type AliasProblem = {source: Str, code: Str, span: model.Span}
for row in [
  AliasProblem(source: "export type K = keyof number;\nexport default 42;\n", code: "Unsupported exported type alias: keyed access", span: model.Span(start: 0, end: 29)),
  AliasProblem(source: "export type K = keyof { a: number };\nexport default 42;\n", code: "Unsupported exported type alias: keyed access", span: model.Span(start: 0, end: 36)),
  AliasProblem(source: "export type V = I['foo'];\nexport default 42;\n", code: "Unsupported exported type alias: indexed access", span: model.Span(start: 0, end: 25)),
  AliasProblem(source: "export interface Keyed { foo: number }\nexport type V = Keyed[Missing];\nexport default 42;\n", code: "Unsupported exported type alias: indexed access", span: model.Span(start: 39, end: 70)),
  AliasProblem(source: "export type EventType = string | symbol;\nexport type V = EventType[keyof EventType];\nexport default 42;\n", code: "Unsupported exported type alias: indexed access", span: model.Span(start: 41, end: 84)),
] {
  var alias_library: Map[Str] = default_imports
  alias_library["m.ts"] = row.source
  let alias_result = check_compile(alias_library, .Check)
  assert alias_result.diagnostics.len() == 1, row.source
  assert alias_result.diagnostics[0].category == .Unsupported and alias_result.diagnostics[0].message == row.code, row.source
  assert alias_result.diagnostics[0].file == model.FileId(1) and alias_result.diagnostics[0].span == row.span, row.source
}

# Container type references over modeled arguments check in exported type aliases and interface members: Array<T>, T[], Record<K, V>, Map<K, V> and Set<T>.
var container_library: Map[Str] = default_imports
container_library["m.ts"] = "export type EventType = string | symbol;\nexport type Handler<T = unknown> = (event: T) => void;\nexport type EventHandlerList<T = unknown> = Array<Handler<T>>;\nexport type Arr = string[];\nexport type Table = Record<string, unknown>;\nexport type KeyTable = Record<EventType, unknown>;\nexport type Pairs = Map<string, number>;\nexport type Bag = Set<string>;\nexport type Keyed<T extends string> = Record<T, unknown>;\nexport interface BagShape { items: Array<string>; map: Map<string, number> }\nexport interface ArrShape { items: string[] }\nexport interface RecShape { m: Record<string, unknown> }\nexport interface AliasShape { item: EventType }\nexport default 42;\n"
container_library["main.ts"] = "import value from './m';\nimport { BagShape, AliasShape } from './m';\nconst total: number = value;\n"
assert check_compile(container_library, .Check).diagnostics.is_empty()

# Container references whose arguments or Record key type are not modeled report the construct at the statement; tsc reports TS2344 when the Record key type does not satisfy string | number | symbol.
for row in [
  AliasProblem(source: "export type R = Record<unknown, string>;\nexport default 42;\n", code: "Unsupported exported type alias: Record key type", span: model.Span(start: 0, end: 40)),
  AliasProblem(source: "export type R = Record<boolean, string>;\nexport default 42;\n", code: "Unsupported exported type alias: Record key type", span: model.Span(start: 0, end: 40)),
  AliasProblem(source: "export type R<T> = Record<T, string>;\nexport default 42;\n", code: "Unsupported exported type alias: Record key type", span: model.Span(start: 0, end: 37)),
  AliasProblem(source: "export type A = Array<string, number>;\nexport default 42;\n", code: "Unsupported exported type alias: generic type reference 'Array'", span: model.Span(start: 0, end: 38)),
  AliasProblem(source: "export type A = Array<Missing>;\nexport default 42;\n", code: "Unsupported exported type alias: named type reference 'Missing'", span: model.Span(start: 0, end: 31)),
  AliasProblem(source: "export type B = Box<string>;\nexport default 42;\n", code: "Unsupported exported type alias: generic type reference 'Box'", span: model.Span(start: 0, end: 28)),
  AliasProblem(source: "export interface Bag { items: Array<Missing> }\nexport default 42;\n", code: "Unsupported exported interface: named type reference 'Missing'", span: model.Span(start: 0, end: 46)),
  AliasProblem(source: "export interface Box<T> { value: Missing }\nexport default 42;\n", code: "Unsupported exported interface: named type reference 'Missing'", span: model.Span(start: 0, end: 42)),
  AliasProblem(source: "export interface Box<T> extends Base { value: T }\nexport default 42;\n", code: "Unsupported exported interface: named type reference 'Base'", span: model.Span(start: 0, end: 49)),
  AliasProblem(source: "export interface Box<T> { list<U extends Record<unknown, string>>(x: U): void }\nexport default 42;\n", code: "Unsupported exported interface: Record key type", span: model.Span(start: 0, end: 79)),
  AliasProblem(source: "export interface Box<T> { value: T }\nexport type Boxed = Box<string, number>;\nexport default 42;\n", code: "Unsupported exported type alias: generic type reference 'Box'", span: model.Span(start: 37, end: 77)),
  AliasProblem(source: "export type PickKey<T> = T extends { a: number } ? 1 : 2;\nexport default 42;\n", code: "Unsupported exported type alias: object type", span: model.Span(start: 0, end: 57)),
] {
  var container_case: Map[Str] = default_imports
  container_case["m.ts"] = row.source
  let container_result = check_compile(container_case, .Check)
  assert container_result.diagnostics.len() == 1, row.source
  assert container_result.diagnostics[0].category == .Unsupported and container_result.diagnostics[0].message == row.code, row.source
  assert container_result.diagnostics[0].file == model.FileId(1) and container_result.diagnostics[0].span == row.span, row.source
}
# Interface members may hold nested object type literals and their arrays; unknown names inside still report.
assert exported_function_diags("export interface Box<T> { item: { a: number } }\n").is_empty()
assert exported_function_diags("export interface Box<T> { method(): { a: number } }\n").is_empty()
assert exported_function_diags("export interface Box<T> { items: { key: string; size: number }[] }\n").is_empty()
let interface_nested_missing = exported_function_diags("export interface Box<T> { item: { a: Missing } }\n")
assert interface_nested_missing.len() == 1 and interface_nested_missing[0].message == "Unsupported exported interface: named type reference 'Missing'"
assert interface_nested_missing[0].span == model.Span(start: 0, end: 48)


# keyof and indexed access over type parameters, exported interfaces and key unions check in library aliases: the mitt alias prefix validates.
var keyed_library: Map[Str] = default_imports
keyed_library["m.ts"] = "export type EventType = string | symbol;\nexport type Handler<T = unknown> = (event: T) => void;\nexport type WildcardHandler<T = Record<string, unknown>> = (type: keyof T, event: T[keyof T]) => void;\nexport type EventHandlerList<T = unknown> = Array<Handler<T>>;\nexport type WildCardEventHandlerList<T = Record<string, unknown>> = Array<WildcardHandler<T>>;\nexport type EventHandlerMap<Events extends Record<EventType, unknown>> = Map<keyof Events | '*', EventHandlerList<Events[keyof Events]> | WildCardEventHandlerList<Events>>;\nexport interface Keyed { foo: number; bar: string }\nexport type Keys = keyof Keyed;\nexport type Values = Keyed[keyof Keyed];\nexport type One = Keyed['foo'];\nexport default 42;\n"
keyed_library["main.ts"] = "import value from './m';\nimport { Keys, Values } from './m';\nconst total: number = value;\n"
assert check_compile(keyed_library, .Check).diagnostics.is_empty()

# keyed constructs the checker cannot resolve over a modeled base report at the alias statement; tsc accepts keyof over primitives through lib members and rejects indexed access into a type without keys.
for row in [
  AliasProblem(source: "export type K = keyof number;\nexport default 42;\n", code: "Unsupported exported type alias: keyed access", span: model.Span(start: 0, end: 29)),
  AliasProblem(source: "export type V = string[number];\nexport default 42;\n", code: "Unsupported exported type alias: indexed access", span: model.Span(start: 0, end: 31)),
  AliasProblem(source: "export type R = Record<keyof EventType, unknown>;\nexport type EventType = string | symbol;\nexport default 42;\n", code: "Unsupported exported type alias: Record key type", span: model.Span(start: 0, end: 49)),
] {
  var keyed_case: Map[Str] = default_imports
  keyed_case["m.ts"] = row.source
  let keyed_result = check_compile(keyed_case, .Check)
  assert keyed_result.diagnostics.len() == 1, row.source
  assert keyed_result.diagnostics[0].category == .Unsupported and keyed_result.diagnostics[0].message == row.code, row.source
  assert keyed_result.diagnostics[0].file == model.FileId(1) and keyed_result.diagnostics[0].span == row.span, row.source
}

# Generic exported interfaces and conditional types validate: constraints, methods, overloads, index members and conditional parameter types are checked structurally, and a modeled generic interface accepts type arguments (the mitt Emitter interface).
var emitter_library: Map[Str] = default_imports
emitter_library["m.ts"] = "export type EventType = string | symbol;\nexport type Handler<T = unknown> = (event: T) => void;\nexport type WildcardHandler<T = Record<string, unknown>> = (type: keyof T, event: T[keyof T]) => void;\nexport type EventHandlerList<T = unknown> = Array<Handler<T>>;\nexport type WildCardEventHandlerList<T = Record<string, unknown>> = Array<WildcardHandler<T>>;\nexport type EventHandlerMap<Events extends Record<EventType, unknown>> = Map<keyof Events | '*', EventHandlerList<Events[keyof Events]> | WildCardEventHandlerList<Events>>;\nexport interface Emitter<Events extends Record<EventType, unknown>> {\n  all: EventHandlerMap<Events>;\n  on<Key extends keyof Events>(type: Key, handler: Handler<Events[Key]>): void;\n  on(type: '*', handler: WildcardHandler<Events>): void;\n  off<Key extends keyof Events>(type: Key, handler?: Handler<Events[Key]>): void;\n  off(type: '*', handler: WildcardHandler<Events>): void;\n  emit<Key extends keyof Events>(type: Key, event: Events[Key]): void;\n  emit<Key extends keyof Events>(type: undefined extends Events[Key] ? Key : never): void;\n}\nexport interface Box<T> { value: T; items: T[] }\nexport interface Wrapped<T> { value: T }\nexport interface Pair<A, B> { first: A; second: B }\nexport interface Indexed { foo: string; [key: string]: string | number }\nexport type Boxed = Box<string>;\nexport type HandlerAlias = Handler<string>;\nexport type PickKey<T> = T extends string ? number : never;\nexport default 42;\n"
emitter_library["main.ts"] = "import value from './m';\nimport { Emitter, Boxed, Wrapped } from './m';\nconst total: number = value;\n"
assert check_compile(emitter_library, .Check).diagnostics.is_empty()

# A default-exported library function validates its type parameters, parameter and return types against the modeled aliases, interfaces and containers, and its body structurally: modeled statements and expressions check, while unmodeled constructs and unknown names report at the function statement.
var default_function: Map[Str] = default_imports
default_function["m.ts"] = "export type EventType = string | symbol;\nexport type Handler<T = unknown> = (event: T) => void;\nexport interface Emitter<Events> { all: Map<string, unknown>; on<Key extends keyof Events>(type: Key, handler: Handler<Events[Key]>): void }\nexport default function mitt<Events extends Record<EventType, unknown>>(all?: Map<keyof Events, Handler<Events[keyof Events]>>): Emitter<Events> {\n  type Local = Handler<Events[keyof Events]>;\n  let handlers = all!.get('a');\n  if (handlers) { handlers = handlers; } else { handlers = new Map(); }\n  const next = (value: number): number => value + 1;\n  function inner(flag: boolean): number { return flag ? 1 : 0; }\n  return { all: all!, on(type: 'a', handler: (event: string) => void) { handler(type); } };\n}\n"
default_function["main.ts"] = "import value from './m';\nconst total: number = 1;\n"
assert check_compile(default_function, .Check).diagnostics.is_empty()
var anonymous_default: Map[Str] = default_imports
anonymous_default["m.ts"] = "export default function (x: number): number { return x; }\n"
anonymous_default["main.ts"] = "import value from './m';\nconst total: number = 1;\n"
assert check_compile(anonymous_default, .Check).diagnostics.is_empty()

type DefaultFunctionProblem = {source: Str, code: Str}
for row in [
  DefaultFunctionProblem(source: "export default function f(x: Missing): number { return x; }\n", code: "Unsupported default export: named type reference 'Missing'"),
  DefaultFunctionProblem(source: "export default function f(x: number): number { return y; }\n", code: "Unsupported default export: unknown value 'y'"),
  DefaultFunctionProblem(source: "export default function f<T extends Missing>(x: T): T { return x; }\n", code: "Unsupported default export: named type reference 'Missing'"),
  DefaultFunctionProblem(source: "export default function f(x: number): number { class C {} ; return x; }\n", code: "Unsupported default export: class declaration"),
  DefaultFunctionProblem(source: "export default function f(x: number): number { debugger; return x; }\n", code: "Unsupported default export: debugger statement"),
  DefaultFunctionProblem(source: "export default function (x: Missing): number { return x; }\n", code: "Unsupported default export: named type reference 'Missing'"),
  DefaultFunctionProblem(source: "export default function (): number { return y; }\n", code: "Unsupported default export: unknown value 'y'"),
] {
  var default_problem: Map[Str] = default_imports
  default_problem["m.ts"] = row.source
  let default_result = check_compile(default_problem, .Check)
  assert default_result.diagnostics.len() == 1, row.source
  assert default_result.diagnostics[0].category == .Unsupported and default_result.diagnostics[0].message == row.code, row.source
  assert default_result.diagnostics[0].file == model.FileId(1) and default_result.diagnostics[0].span == model.Span(start: 0, end: row.source.byte_len() - 1), row.source
}
# Switch clauses check their subject and case tests and walk each clause group in order.
assert check_compile({"main.ts": "import f from './m';\n", "m.ts": "export default function f(x: number): number { switch (x) { case 1: return 1; default: return 2; } }\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics.is_empty()
assert exported_function_diags("export function f(x: number): number { switch (x) { case 1: { const y = x; return y; } default: return 2; } }\n").is_empty()
assert exported_function_diags("export function f(x: number): number { let out = 0; switch (x) { case 1: out = 1; break; default: out = 2; } return out; }\n").is_empty()
let switch_clause_scope = exported_function_diags("export function f(x: number): number { switch (x) { case 1: { const y = x; break; } default: return y; } }\n")
assert switch_clause_scope.len() == 1 and switch_clause_scope[0].message == "Unsupported exported function: unknown value 'y'"
let switch_unknown = exported_function_diags("export function f(x: number): number { switch (x) { case 1: return missing; default: return 2; } }\n")
assert switch_unknown.len() == 1 and switch_unknown[0].message == "Unsupported exported function: unknown value 'missing'"
let switch_test_unknown = exported_function_diags("export function f(x: number): void { switch (x) { case missing: break; } }\n")
assert switch_test_unknown.len() == 1 and switch_test_unknown[0].message == "Unsupported exported function: unknown value 'missing'"
# While, do-while and for loops in function bodies check their conditions, initializers and updates and know their loop bindings.
assert check_compile({"main.ts": "import f from './m';\n", "m.ts": "export default function f(): void { while (true) {} }\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics.is_empty()
assert check_compile({"main.ts": "import f from './m';\n", "m.ts": "export default function f(x: number): number { do { } while (x); return x; }\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics.is_empty()
assert check_compile({"main.ts": "import f from './m';\n", "m.ts": "export default function f(x: number): number { for (;;) { break } return x; }\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics.is_empty()
assert check_compile({"main.ts": "import f from './m';\n", "m.ts": "export default function f(xs: number[]): number { for (const x of xs) {} return 1; }\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics.is_empty()
assert exported_function_diags("export function f(xs: number[]): void { for (const x of xs) { const y = x } }\n").is_empty()
assert exported_function_diags("export function f(xs: number[]): void { for (const k in xs) { const y = k } }\n").is_empty()
assert exported_function_diags("export function f(): void { for (let i = 0; i < 10; i++) {} }\n").is_empty()
assert exported_function_diags("export function f(): void { let i = 0; while (i < 10) { i++ } }\n").is_empty()
assert exported_function_diags("export function f(): void { do { const x = 1 } while (false); }\n").is_empty()
assert exported_function_diags("export function f(xs: number[]): void { for (;;) { break } for (const x of xs) { if (x) continue; break } }\n").is_empty()
# Object type annotations on body declarations and array annotations resolve through the same member checks as parameter annotations.
assert exported_function_diags("export function f(): void { const o: { a: number } = { a: 1 } }\n").is_empty()
assert exported_function_diags("export function f(): void { const xs: { key: string }[] = [] }\n").is_empty()
assert exported_function_diags("export function f(): void { const o: { a: number } & { b: string } = { a: 1, b: 'x' } }\n").is_empty()
assert exported_function_diags("export function f(xs: { a: number }[]): void {}\n").is_empty()
let local_object_missing = exported_function_diags("export function f(): void { const o: { a: Missing } = { a: 1 } }\n")
assert local_object_missing.len() == 1 and local_object_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert local_object_missing[0].span == model.Span(start: 0, end: 64)
# Object type annotations accept literal property members alongside optional ones.
assert exported_function_diags("export function f(x: { kind: 'a' }): void {}\n").is_empty()
assert exported_function_diags("export function f(x: { kind: 'a'; n?: number } = { kind: 'a' }): void {}\n").is_empty()
let literal_member_missing = exported_function_diags("export function f(x: { kind: 'a'; n?: Missing }): void {}\n")
assert literal_member_missing.len() == 1 and literal_member_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert literal_member_missing[0].span == model.Span(start: 0, end: 57)
# Generic type arguments of library containers and modeled interfaces accept object type literals, validated member by member, in parameters and results alike.
assert exported_function_diags("export async function f(): Promise<{ key: string; message: string }> { return { key: 'a', message: 'b' } }\n").is_empty()
assert exported_function_diags("export function f(x: Promise<{ a: number }>): void {}\n").is_empty()
let promise_object_missing = exported_function_diags("export function f(): Promise<{ a: Missing }> { return null as any }\n")
assert promise_object_missing.len() == 1 and promise_object_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert promise_object_missing[0].span == model.Span(start: 0, end: 67)
# Deeply nested callbacks inside object literals and optional calls stay within the body walk's nesting limits.
assert exported_function_diags("const producer = 1;\nexport function f(env: number, failure: unknown): void {\n  try { producer(env)?.record({ operation: 'x', outcome: failure === undefined ? 'ok' : 'error', ...(failure instanceof Error ? { diagnostics: { version: 1, frames: (failure.stack ?? '').split('\\n').filter(line => line.length > 0) } } : {}) }); } catch { return; }\n}\n").is_empty()
let loop_iterable = exported_function_diags("export function f(): void { for (const x of missing) {} }\n")
assert loop_iterable.len() == 1 and loop_iterable[0].message == "Unsupported exported function: unknown value 'missing'"
assert loop_iterable[0].span == model.Span(start: 0, end: 57)
let loop_body = exported_function_diags("export function f(xs: number[]): void { for (const x of xs) { const y = missing } }\n")
assert loop_body.len() == 1 and loop_body[0].message == "Unsupported exported function: unknown value 'missing'"
let loop_condition = exported_function_diags("export function f(): void { for (let i = 0; missing; i++) {} }\n")
assert loop_condition.len() == 1 and loop_condition[0].message == "Unsupported exported function: unknown value 'missing'"
let loop_update = exported_function_diags("export function f(): void { for (let i = 0; i < 10; missing()) {} }\n")
assert loop_update.len() == 1 and loop_update[0].message == "Unsupported exported function: unknown value 'missing'"
assert check_compile({"main.ts": "import f from './m';\n", "m.ts": "export default function f(): void { try {} catch {} }\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics.is_empty()
# Standard ECMAScript globals are known values in function bodies.
assert check_compile({"main.ts": "import f from './m';\n", "m.ts": "export default function f(x: number): number { const o = Object.assign({}, {}); try { throw new Error('x') } catch (err) { return Reflect.construct(Array, [x]).length } }\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics.is_empty()
assert exported_function_diags("export function f(): any { return Reflect.construct(Array, []) }\n").is_empty()
assert exported_function_diags("export function f(): void { throw new Error('x') }\n").is_empty()
assert exported_function_diags("export function f(x: number): number { return new Promise(x) }\n").is_empty()
let global_typo = exported_function_diags("export function f(): any { return Reflectt.construct(Array, []) }\n")
assert global_typo.len() == 1 and global_typo[0].message == "Unsupported exported function: unknown value 'Reflectt'"
# Readonly array types validate like array types in annotations, members and aliases.
assert exported_function_diags("export type R = readonly string[];\n").is_empty()
assert exported_function_diags("export interface D { readonly frames: readonly string[] }\nexport function f(d: D): void {}\n").is_empty()
let readonly_missing = exported_function_diags("export function f(x: readonly Missing[]): void {}\n")
assert readonly_missing.len() == 1 and readonly_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert readonly_missing[0].span == model.Span(start: 0, end: 49)
# A `typeof` type query names a value in scope; unknown queried names report at the function.
assert exported_function_diags("export function f(x: typeof fetch): void {}\n").is_empty()
assert exported_function_diags("export interface Options { fetch?: typeof fetch }\nexport function f(o: Options): void {}\n").is_empty()
let type_query_unknown = exported_function_diags("export function f(x: typeof missing): void {}\n")
assert type_query_unknown.len() == 1 and type_query_unknown[0].message == "Unsupported exported function: unknown value 'missing'"
assert type_query_unknown[0].span == model.Span(start: 0, end: 45)
# A `typeof` query resolves through the module's own declared values as well as globals.
assert exported_function_diags("export const VERSION = 1;\nexport interface I { readonly v: typeof VERSION }\nexport function f(i: I): void {}\n").is_empty()
let type_query_module_missing = exported_function_diags("export const VERSION = 1;\nexport interface I { readonly v: typeof ABSENT }\n")
assert type_query_module_missing.len() == 1 and type_query_module_missing[0].message == "Unsupported exported interface: unknown value 'ABSENT'"

# A call to a default-exported library function whose result cannot be inferred reports at the call statement instead of assuming an identity call.
var default_call: Map[Str] = default_imports
default_call["m.ts"] = "export default function f(x: number): number { return x; }\n"
default_call["main.ts"] = "import f from './m';\nconst total: number = f(1);\n"
let default_call_result = check_compile(default_call, .Check)
assert default_call_result.diagnostics.len() == 1 and default_call_result.diagnostics[0].category == .Unsupported
assert default_call_result.diagnostics[0].message == "Unsupported call to imported function"
assert default_call_result.diagnostics[0].span == model.Span(start: 21, end: 48)

# An entry generic call against a library default-exported function checks type arguments against the type parameters' constraints, checks the argument count and argument types against the parameters, and binds the declared name to the substituted return type. Expected diagnostics match Microsoft tsc 7.1.2.
pure default_call_diags(source: Str, library: Str) -> List[model.Diagnostic] {
  check_compile({"main.ts": source, "m.ts": library, "tsconfig.json": """{"compilerOptions":{"moduleResolution":"bundler","noLib":true}}""", "ambient.d.ts": ""}, .Check).diagnostics
}
let mitt_generic = default_function["m.ts"]?
assert default_call_diags("import mitt from './m';\nconst e = mitt<{ foo: string }>();\n", mitt_generic).is_empty()
assert default_call_diags("import mitt from './m';\nconst e = mitt<{}>();\n", mitt_generic).is_empty()
assert default_call_diags("import mitt from './m';\nconst e = mitt<any>();\n", mitt_generic).is_empty()
assert default_call_diags("import mitt from './m';\nconst e = mitt();\n", mitt_generic).is_empty()
assert default_call_diags("import mitt from './m';\nconst e = mitt<{ foo: string }>(new Map());\n", mitt_generic).is_empty()
assert default_call_diags("import mitt from './m';\nconst e = mitt<{ foo: string }>(undefined);\n", mitt_generic).is_empty()
assert default_call_diags("import mitt from './m';\n// @ts-expect-error\nconst e = mitt<number>();\n", mitt_generic).is_empty()
let constraint_number = default_call_diags("import mitt from './m';\nconst e = mitt<number>();\n", mitt_generic)
assert constraint_number.len() == 1 and constraint_number[0].code == "TS2344" and constraint_number[0].span == model.Span(start: 39, end: 45)
assert constraint_number[0].message == "Type 'number' does not satisfy the constraint 'Record<EventType, unknown>'."
let constraint_unknown = default_call_diags("import mitt from './m';\nconst e = mitt<unknown>();\n", mitt_generic)
assert constraint_unknown.len() == 1 and constraint_unknown[0].code == "TS2344" and constraint_unknown[0].span == model.Span(start: 39, end: 46)
assert constraint_unknown[0].message == "Type 'unknown' does not satisfy the constraint 'Record<EventType, unknown>'."
let constraint_literal = default_call_diags("import mitt from './m';\nconst e = mitt<'a'>();\n", mitt_generic)
assert constraint_literal.len() == 1 and constraint_literal[0].code == "TS2344" and constraint_literal[0].span == model.Span(start: 39, end: 42)
assert constraint_literal[0].message == "Type 'string' does not satisfy the constraint 'Record<EventType, unknown>'."
let constraint_union = default_call_diags("import mitt from './m';\nconst e = mitt<string | number>();\n", mitt_generic)
assert constraint_union.len() == 1 and constraint_union[0].code == "TS2344" and constraint_union[0].span == model.Span(start: 39, end: 54)
assert constraint_union[0].message == "Type 'string | number' does not satisfy the constraint 'Record<EventType, unknown>'.\n  Type 'string' is not assignable to type 'Record<EventType, unknown>'."
let constraint_iface = default_call_diags("import mitt from './m';\ninterface E { foo: string }\nconst e = mitt<E>();\n", mitt_generic)
assert constraint_iface.len() == 1 and constraint_iface[0].code == "TS2344" and constraint_iface[0].span == model.Span(start: 67, end: 68)
assert constraint_iface[0].message == "Type 'E' does not satisfy the constraint 'Record<EventType, unknown>'.\n  Index signature for type 'string' is missing in type 'E'."
let constraint_alias_iface = default_call_diags("import mitt from './m';\ninterface I { foo: string }\ntype E = I;\nconst e = mitt<E>();\n", mitt_generic)
assert constraint_alias_iface.len() == 1 and constraint_alias_iface[0].code == "TS2344" and constraint_alias_iface[0].span == model.Span(start: 79, end: 80)
assert constraint_alias_iface[0].message == "Type 'I' does not satisfy the constraint 'Record<EventType, unknown>'.\n  Index signature for type 'string' is missing in type 'I'."
let type_argument_count = default_call_diags("import mitt from './m';\nconst e = mitt<{ foo: string }, number>();\n", mitt_generic)
assert type_argument_count.len() == 1 and type_argument_count[0].code == "TS2558" and type_argument_count[0].span == model.Span(start: 39, end: 54)
assert type_argument_count[0].message == "Expected 1 type arguments, but got 2."
let extra_call_argument = default_call_diags("import mitt from './m';\nconst e = mitt<{ foo: string }>(undefined, 2);\n", mitt_generic)
assert extra_call_argument.len() == 1 and extra_call_argument[0].code == "TS2554" and extra_call_argument[0].span == model.Span(start: 67, end: 68)
assert extra_call_argument[0].message == "Expected 0-1 arguments, but got 2."
let unused_constraint_directive = default_call_diags("import mitt from './m';\n// @ts-expect-error\nconst e = mitt<{ foo: string }>();\n", mitt_generic)
assert unused_constraint_directive.len() == 1 and unused_constraint_directive[0].code == "TS2578" and unused_constraint_directive[0].span == model.Span(start: 24, end: 43)
assert unused_constraint_directive[0].message == "Unused '@ts-expect-error' directive."
assert default_call_diags("import f from './m';\nconst e = f();\n", aliased_argument_library).is_empty()
let unmodeled_argument = default_call_diags("import f from './m';\nconst e = f(1);\n", aliased_argument_library)
assert unmodeled_argument.len() == 1 and unmodeled_argument[0].category == .Unsupported and unmodeled_argument[0].message == "Unsupported default export argument"
assert unmodeled_argument[0].span == model.Span(start: 21, end: 36)
assert default_call_diags("import g from './m';\nconst x = g();\n", map_library).is_empty()
assert default_call_diags("import g from './m';\nconst x = g(undefined);\n", map_library).is_empty()
assert default_call_diags("import g from './m';\nconst x = g(new Map());\n", map_library).is_empty()
let map_null = default_call_diags("import g from './m';\nconst x = g(null);\n", map_library)
assert map_null.len() == 1 and map_null[0].code == "TS2345" and map_null[0].span == model.Span(start: 33, end: 37)
assert map_null[0].message == "Argument of type 'null' is not assignable to parameter of type 'Map<string, number> | undefined'."
let map_number = default_call_diags("import g from './m';\nconst x = g(1);\n", map_library)
assert map_number.len() == 1 and map_number[0].code == "TS2345" and map_number[0].span == model.Span(start: 33, end: 34)
assert map_number[0].message == "Argument of type 'number' is not assignable to parameter of type 'Map<string, number>'."
let map_extra = default_call_diags("import g from './m';\nconst x = g(1, 2);\n", map_library)
assert map_extra.len() == 1 and map_extra[0].code == "TS2554" and map_extra[0].span == model.Span(start: 36, end: 37)
assert map_extra[0].message == "Expected 0-1 arguments, but got 2."
assert default_call_diags("import h from './m';\nconst x = h<string>('a');\n", primitive_constraint_library).is_empty()
assert default_call_diags("import h from './m';\nconst x = h<'a'>('a');\n", primitive_constraint_library).is_empty()
let string_constraint = default_call_diags("import h from './m';\nconst x = h<number>('a');\n", primitive_constraint_library)
assert string_constraint.len() == 1 and string_constraint[0].code == "TS2344" and string_constraint[0].span == model.Span(start: 33, end: 39)
assert string_constraint[0].message == "Type 'number' does not satisfy the constraint 'string'."
let string_union_constraint = default_call_diags("import h from './m';\nconst x = h<string | number>('a');\n", primitive_constraint_library)
assert string_union_constraint.len() == 1 and string_union_constraint[0].code == "TS2344" and string_union_constraint[0].span == model.Span(start: 33, end: 48)
assert string_union_constraint[0].message == "Type 'string | number' does not satisfy the constraint 'string'.\n  Type 'number' is not assignable to type 'string'."
let string_interface_constraint = default_call_diags("import h from './m';\ninterface I { a: string }\nconst x = h<I>('a');\n", primitive_constraint_library)
assert string_interface_constraint.len() == 1 and string_interface_constraint[0].code == "TS2344" and string_interface_constraint[0].span == model.Span(start: 59, end: 60)
assert string_interface_constraint[0].message == "Type 'I' does not satisfy the constraint 'string'."

# An entry function-expression declaration checks its type parameters, parameter annotations, result and body with the same structural rules as a library function: annotated arrows and function expressions with literal unions, entry interfaces and returns are accepted, while an unknown annotation, unknown value or unmodeled statement reports at the declaration.
pure handler_diags(source: Str) -> List[model.Diagnostic] {
  check_compile({"main.ts": source, "m.ts": handler_project_library, "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics
}
assert handler_diags("import f from './m';\nconst h = (x?: number) => {};\n").is_empty()
assert handler_diags("import f from './m';\nconst h = (x: number) => x;\n").is_empty()
assert handler_diags("import f from './m';\nconst h = function (x: number): number { return x; };\n").is_empty()
assert handler_diags("import f from './m';\nconst h = (_type: 'foo' | 'bar' | 'someEvent') => {};\n").is_empty()
assert handler_diags("import f from './m';\ninterface D { name: string }\nconst h = (_event: string | D | number | undefined) => {};\n").is_empty()
assert handler_diags("import f from './m';\nconst h = (x: number): number => { return x; };\n").is_empty()
type HandlerProblem = {source: Str, code: Str, span: model.Span}
for row in [
  HandlerProblem(source: "import f from './m';\nconst h = (x: Missing) => {};\n", code: "Unsupported function declaration: named type reference 'Missing'", span: model.Span(start: 21, end: 50)),
  HandlerProblem(source: "import f from './m';\nconst h = (x: number) => y;\n", code: "Unsupported function declaration: unknown value 'y'", span: model.Span(start: 21, end: 48)),
  HandlerProblem(source: "import f from './m';\nconst h = (x: number) => { debugger; };\n", code: "Unsupported function declaration: debugger statement", span: model.Span(start: 21, end: 60)),
  HandlerProblem(source: "import f from './m';\nconst h = (x: number): Missing => { return x; };\n", code: "Unsupported function declaration: named type reference 'Missing'", span: model.Span(start: 21, end: 69)),
] {
  let handler_result = handler_diags(row.source)
  assert handler_result.len() == 1, row.source
  assert handler_result[0].category == .Unsupported and handler_result[0].message == row.code, row.source
  assert handler_result[0].file == model.FileId(0) and handler_result[0].span == row.span, row.source
}
assert handler_diags("import f from './m';\nconst h = (x: number) => { while (true) {} };\n").is_empty()
assert handler_diags("import f from './m';\nconst h = (x: number) => { switch (x) { default: break; } };\n").is_empty()

# Entry method calls on an interface instance returned by a generic library call resolve the interface's method signatures with the instance's type arguments: a matching signature is accepted, an argument mismatch across overloads reports TS2769 at the failing argument's position, and a single failing signature reports TS2345 with the resolved parameter type. Expected diagnostics match Microsoft tsc 7.1.2.
pure mitt_diags(source: Str, library: Str) -> List[model.Diagnostic] {
  check_compile({"main.ts": source, "m.ts": library, "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics
}
let mitt_library_text = p"tests/external/mitt/src/index.ts".read_text()?
assert mitt_diags(mitt_entry + "{\nemitter.on('foo', fooHandler);\n}\n", mitt_library_text).is_empty()
assert mitt_diags(mitt_entry + "{\nemitter.on('bar', barHandler);\n}\n", mitt_library_text).is_empty()
assert mitt_diags(mitt_entry + "{\nemitter.on('*', wildcardHandler);\n}\n", mitt_library_text).is_empty()
let method_on_foo_bar = mitt_diags(mitt_entry + "{\nemitter.on('foo', barHandler);\n}\n", mitt_library_text)
assert method_on_foo_bar.len() == 1 and method_on_foo_bar[0].code == "TS2769" and method_on_foo_bar[0].span == model.Span(start: 364, end: 374)
assert method_on_foo_bar[0].message == "No overload matches this call."
let method_on_star_bar = mitt_diags(mitt_entry + "{\nemitter.on('*', barHandler);\n}\n", mitt_library_text)
assert method_on_star_bar.len() == 1 and method_on_star_bar[0].code == "TS2769" and method_on_star_bar[0].span == model.Span(start: 357, end: 360)
assert method_on_star_bar[0].message == "No overload matches this call."
assert mitt_diags(mitt_entry + "{\nemitter.off('foo', fooHandler);\n}\n", mitt_library_text).is_empty()
let method_off_foo_bar = mitt_diags(mitt_entry + "{\nemitter.off('foo', barHandler);\n}\n", mitt_library_text)
assert method_off_foo_bar.len() == 1 and method_off_foo_bar[0].code == "TS2769" and method_off_foo_bar[0].span == model.Span(start: 365, end: 375)
assert method_off_foo_bar[0].message == "No overload matches this call."
assert mitt_diags(mitt_entry + "{\nemitter.off('bar', barHandler);\n}\n", mitt_library_text).is_empty()
let method_off_bar_foo = mitt_diags(mitt_entry + "{\nemitter.off('bar', fooHandler);\n}\n", mitt_library_text)
assert method_off_bar_foo.len() == 1 and method_off_bar_foo[0].code == "TS2769" and method_off_bar_foo[0].span == model.Span(start: 365, end: 375)
assert method_off_bar_foo[0].message == "No overload matches this call."
assert mitt_diags(mitt_entry + "{\nemitter.off('*', wildcardHandler);\n}\n", mitt_library_text).is_empty()
let method_off_star_bar = mitt_diags(mitt_entry + "{\nemitter.off('*', barHandler);\n}\n", mitt_library_text)
assert method_off_star_bar.len() == 1 and method_off_star_bar[0].code == "TS2769" and method_off_star_bar[0].span == model.Span(start: 358, end: 361)
assert method_off_star_bar[0].message == "No overload matches this call."
assert mitt_diags(mitt_entry + "{\nemitter.off('foo');\n}\n", mitt_library_text).is_empty()
assert mitt_diags(mitt_entry + "{\nemitter.emit('foo', 'string');\n}\n", mitt_library_text).is_empty()
assert mitt_diags(mitt_entry + "{\nemitter.emit('bar');\n}\n", mitt_library_text).is_empty()
assert mitt_diags(mitt_entry + "{\nemitter.emit('someEvent', { name: 'jack' });\n}\n", mitt_library_text).is_empty()
let method_emit_bad = mitt_diags(mitt_entry + "{\nemitter.emit('someEvent', 'NOT VALID');\n}\n", mitt_library_text)
assert method_emit_bad.len() == 1 and method_emit_bad[0].code == "TS2345" and method_emit_bad[0].span == model.Span(start: 372, end: 383)
assert method_emit_bad[0].message == "Argument of type 'string' is not assignable to parameter of type 'SomeEventData'."
let method_emit_one = mitt_diags(mitt_entry + "{\nemitter.emit('foo');\n}\n", mitt_library_text)
assert method_emit_one.len() == 1 and method_emit_one[0].code == "TS2345" and method_emit_one[0].span == model.Span(start: 359, end: 364)
assert method_emit_one[0].message == "Argument of type '\"foo\"' is not assignable to parameter of type 'never'."
let method_emit_num = mitt_diags(mitt_entry + "{\nemitter.emit('foo', 1);\n}\n", mitt_library_text)
assert method_emit_num.len() == 1 and method_emit_num[0].code == "TS2345" and method_emit_num[0].span == model.Span(start: 366, end: 367)
assert method_emit_num[0].message == "Argument of type 'number' is not assignable to parameter of type 'string'."
let method_emit_bar_str = mitt_diags(mitt_entry + "{\nemitter.emit('bar', 'string');\n}\n", mitt_library_text)
assert method_emit_bar_str.len() == 1 and method_emit_bar_str[0].code == "TS2345" and method_emit_bar_str[0].span == model.Span(start: 366, end: 374)
assert method_emit_bar_str[0].message == "Argument of type 'string' is not assignable to parameter of type 'number'."
let method_unmodeled = mitt_diags(mitt_entry + "{\nemitter.emit('foo', y);\n}\n", mitt_library_text)
assert method_unmodeled.len() == 1 and method_unmodeled[0].category == .Unsupported and method_unmodeled[0].message == "unmodeled method call"
assert method_unmodeled[0].span == model.Span(start: 344, end: 371)
let method_statement = mitt_diags(mitt_entry + "{\nconst x = 1;\n}\n", mitt_library_text)
assert method_statement.len() == 1 and method_statement[0].category == .Unsupported and method_statement[0].message == "Unsupported statement in entry module"
assert method_statement[0].span == model.Span(start: 344, end: 360)

# The qualification fixture's full test file checks clean, reports the ten call-mismatch diagnostics when the markers are blanked, and reports the marker/diagnostic controls at the tsc 7.1.2 positions.
let mitt_test_raw = p"tests/external/mitt/test/test-types-compilation.ts".read_text()?
let mitt_test_text = mitt_test_raw.replace("from '..'", with: "from './m'")
assert mitt_diags(mitt_test_text, mitt_library_text).is_empty()
let mitt_blanked_source = mitt_test_text.replace("// @ts-expect-error", with: "//")
let mitt_blanked = mitt_diags(mitt_blanked_source, mitt_library_text)
assert mitt_blanked.len() == 10
let blanked_codes = [d.code for d in mitt_blanked].join(",")
assert blanked_codes == "TS2769,TS2769,TS2769,TS2769,TS2769,TS2769,TS2345,TS2345,TS2345,TS2345"
let blanked_spans = [f"{d.span.start}:{d.span.end}" for d in mitt_blanked].join(" ")
assert blanked_spans == "528:538 629:639 799:802 901:911 1005:1015 1178:1181 1288:1299 1367:1372 1400:1401 1509:1517"
let blanked_messages = [d.message for d in mitt_blanked].join(" | ")
assert blanked_messages == "No overload matches this call. | No overload matches this call. | No overload matches this call. | No overload matches this call. | No overload matches this call. | No overload matches this call. | Argument of type 'string' is not assignable to parameter of type 'SomeEventData'. | Argument of type '\"foo\"' is not assignable to parameter of type 'never'. | Argument of type 'number' is not assignable to parameter of type 'string'. | Argument of type 'string' is not assignable to parameter of type 'number'."
let mitt_unused_source = mitt_test_text.replace("emitter.on('foo', barHandler);", with: "emitter.on('foo', fooHandler);")
let mitt_unused = mitt_diags(mitt_unused_source, mitt_library_text)
assert mitt_unused.len() == 1 and mitt_unused[0].code == "TS2578" and mitt_unused[0].span == model.Span(start: 506, end: 525)
assert mitt_unused[0].message == "Unused '@ts-expect-error' directive."
let mitt_single_source = mitt_test_text.replace("\t// @ts-expect-error\n\temitter.on('foo', barHandler);", with: "\t//\n\temitter.on('foo', barHandler);")
let mitt_single = mitt_diags(mitt_single_source, mitt_library_text)
assert mitt_single.len() == 1 and mitt_single[0].code == "TS2769" and mitt_single[0].span == model.Span(start: 528, end: 538)
assert mitt_single[0].message == "No overload matches this call."

typed_library["m.ts"] = "export interface Item { value: string }\nexport default 42;\n"
typed_library["main.ts"] = "import value from './m';\nimport { Item } from './m';\nconst total: number = value;\n"
assert check_compile(typed_library, .Check).diagnostics.is_empty()

# Union type aliases of primitives, symbol and literals check like inline unions: each arm is accepted, a value outside the alias reports TS2322 at the declared name, and an alias of an alias shares its type.
pure checked_project(source: Str) -> List[model.Diagnostic] {
  check_compile({"main.ts": source, "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics
}
assert checked_project("type M = 'foo' | 'bar';\nconst m: M = 'foo';\n").is_empty()
assert checked_project("type M = 'foo' | 'bar';\nconst m: M = 'bar';\n").is_empty()
let literal_error = checked_project("type M = 'foo' | 'bar';\nconst m: M = 'baz';\n")
assert literal_error.len() == 1 and literal_error[0].code == "TS2322" and literal_error[0].span == model.Span(start: 30, end: 31)
assert literal_error[0].message == "Type '\"baz\"' is not assignable to type 'M'."
assert checked_project("type M = string | symbol;\nconst m: M = 'foo';\n").is_empty()
let symbol_error = checked_project("type M = string | symbol;\nconst m: M = 1;\n")
assert symbol_error.len() == 1 and symbol_error[0].code == "TS2322" and symbol_error[0].span == model.Span(start: 32, end: 33)
assert symbol_error[0].message == "Type 'number' is not assignable to type 'M'."
let declared_union = checked_project("declare const v: string | symbol;\nconst m: number = v;\n")
assert declared_union.len() == 1 and declared_union[0].code == "TS2322" and declared_union[0].span == model.Span(start: 40, end: 41)
assert declared_union[0].message == "Type 'string | symbol' is not assignable to type 'number'.\n  Type 'string' is not assignable to type 'number'."
assert checked_project("type M = string | number;\ntype N = M;\nconst m: N = 1;\n").is_empty()
let number_literal = checked_project("type N = 1 | 2;\nconst k: N = 3;\n")
assert number_literal.len() == 1 and number_literal[0].code == "TS2322" and number_literal[0].span == model.Span(start: 22, end: 23)
assert number_literal[0].message == "Type '3' is not assignable to type 'N'."
assert checked_project("type N = 1 | 2;\nconst k: N = 2;\n").is_empty()
let union_field = checked_project("type M = string | number;\ninterface I { item: M; }\ndeclare const i: I;\nconst n: string = i.item;\n")
assert union_field.len() == 1 and union_field[0].code == "TS2322"
assert union_field[0].message == "Type 'M' is not assignable to type 'string'.\n  Type 'number' is not assignable to type 'string'."
assert checked_project("type M = string | number;\ninterface I { item: M; }\ndeclare const i: I;\nconst n: M = i.item;\n").is_empty()

# Inline literal unions in variable annotations accept each arm and reject a value outside them with tsc's message and position.
let inline_literal = checked_project("const m: 'a' | 'b' = 'a';\n")
assert inline_literal.is_empty()
let inline_literal_error = checked_project("const m: 'a' | 'b' = 'c';\n")
assert inline_literal_error.len() == 1 and inline_literal_error[0].code == "TS2322" and inline_literal_error[0].span == model.Span(start: 6, end: 7)
assert inline_literal_error[0].message == "Type '\"c\"' is not assignable to type '\"a\" | \"b\"'."
assert checked_project("const m: string | 'b' = 'c';\n").is_empty()
let inline_number_error = checked_project("const n: 1 | 2 = 3;\n")
assert inline_number_error.len() == 1 and inline_number_error[0].code == "TS2322"
assert inline_number_error[0].message == "Type '3' is not assignable to type '1 | 2'."
assert checked_project("const n: 1 | 2 = 2;\n").is_empty()
let declared_literal = checked_project("declare const v: 'a' | 'b';\nconst m: 'a' = v;\n")
assert declared_literal.len() == 1 and declared_literal[0].code == "TS2322" and declared_literal[0].span == model.Span(start: 34, end: 35)
assert declared_literal[0].message == "Type '\"a\" | \"b\"' is not assignable to type '\"a\"'.\n  Type '\"b\"' is not assignable to type '\"a\"'."
assert checked_project("declare const v: 'a' | 'b';\nconst m: 'a' | 'b' = v;\n").is_empty()

# keyof over an entry interface is the union of its property name literals and indexed access over it is the union of its property types.
assert checked_project("interface I { foo: number; bar: string }\ntype K = keyof I;\nconst k: K = 'foo';\n").is_empty()
assert checked_project("interface I { foo: number; bar: string }\ntype K = keyof I;\nconst k: K = 'bar';\n").is_empty()
let keyof_error = checked_project("interface I { foo: number; bar: string }\ntype K = keyof I;\nconst k: K = 'baz';\n")
assert keyof_error.len() == 1 and keyof_error[0].code == "TS2322" and keyof_error[0].span == model.Span(start: 65, end: 66)
assert keyof_error[0].message == "Type '\"baz\"' is not assignable to type 'keyof I'."
let keyof_single = checked_project("interface I { foo: number }\ntype K = keyof I;\nconst k: K = 'bar';\n")
assert keyof_single.len() == 1 and keyof_single[0].code == "TS2322" and keyof_single[0].span == model.Span(start: 52, end: 53)
assert keyof_single[0].message == "Type '\"bar\"' is not assignable to type '\"foo\"'."
let keyof_alias = checked_project("interface I { foo: number; bar: string }\ntype K = keyof I;\ntype L = K;\nconst l: L = 'baz';\n")
assert keyof_alias.len() == 1 and keyof_alias[0].code == "TS2322" and keyof_alias[0].span == model.Span(start: 77, end: 78)
assert keyof_alias[0].message == "Type '\"baz\"' is not assignable to type 'keyof I'."
let keyof_union = checked_project("interface I { foo: number; bar: string }\ntype K = keyof I | 'z';\nconst k: K = 'zz';\n")
assert keyof_union.len() == 1 and keyof_union[0].code == "TS2322" and keyof_union[0].span == model.Span(start: 71, end: 72)
assert keyof_union[0].message == "Type '\"zz\"' is not assignable to type 'K'."
let keyof_later = checked_project("type K = keyof I;\ninterface I { foo: number; bar: string }\nconst k: K = 'baz';\n")
assert keyof_later.len() == 1 and keyof_later[0].code == "TS2322" and keyof_later[0].span == model.Span(start: 65, end: 66)
assert keyof_later[0].message == "Type '\"baz\"' is not assignable to type 'keyof I'."
assert checked_project("interface I { foo: number; bar: string }\ntype V = I[keyof I];\nconst v: V = 'x';\n").is_empty()
assert checked_project("interface I { foo: number; bar: string }\ntype V = I[keyof I];\nconst v: V = 1;\n").is_empty()
let indexed_value = checked_project("interface I { foo: number; bar: string }\ntype V = I['foo'];\nconst v: V = 'x';\n")
assert indexed_value.len() == 1 and indexed_value[0].code == "TS2322" and indexed_value[0].span == model.Span(start: 66, end: 67)
assert indexed_value[0].message == "Type 'string' is not assignable to type 'number'."
let indexed_empty = checked_project("interface I { foo: number; bar: string }\ntype V = I[keyof I];\nconst v: V = {};\n")
assert indexed_empty.len() == 1 and indexed_empty[0].code == "TS2322" and indexed_empty[0].span == model.Span(start: 68, end: 69)
assert indexed_empty[0].message == "Type '{}' is not assignable to type 'V'."
let indexed_same = checked_project("interface I { foo: number; bar: number }\ntype V = I[keyof I];\nconst v: V = 'x';\n")
assert indexed_same.len() == 1 and indexed_same[0].code == "TS2322"
assert indexed_same[0].message == "Type 'string' is not assignable to type 'number'."
let indexed_union = checked_project("interface I { foo: number; bar: string }\ntype V = I[keyof I];\ndeclare const v: V;\nconst n: number = v;\n")
assert indexed_union.len() == 1 and indexed_union[0].code == "TS2322" and indexed_union[0].span == model.Span(start: 88, end: 89)
assert indexed_union[0].message == "Type 'V' is not assignable to type 'number'.\n  Type 'string' is not assignable to type 'number'."
let keyed_alias_index = checked_project("interface I { foo: number; bar: number }\ntype K = keyof I;\ntype V = I[K];\nconst v: V = 'x';\n")
assert keyed_alias_index.len() == 1 and keyed_alias_index[0].code == "TS2322" and keyed_alias_index[0].span == model.Span(start: 80, end: 81)
assert keyed_alias_index[0].message == "Type 'string' is not assignable to type 'number'."

# Comment directives suppress the next code line's diagnostics: @ts-expect-error covers a semantic error and an unused one reports TS2578 at the comment, @ts-ignore suppresses without reporting, and blank or line-comment lines are skipped.
assert checked_project("// @ts-expect-error\nconst x: number = 'a';\n").is_empty()
let directive_second = checked_project("// @ts-expect-error\nconst x: number = 'a';\nconst y: number = 'b';\n")
assert directive_second.len() == 1 and directive_second[0].code == "TS2322" and directive_second[0].span == model.Span(start: 49, end: 50)
let directive_unused = checked_project("// @ts-expect-error\nconst x: number = 1;\n")
assert directive_unused.len() == 1 and directive_unused[0].code == "TS2578" and directive_unused[0].span == model.Span(start: 0, end: 19)
assert directive_unused[0].message == "Unused '@ts-expect-error' directive."
assert directive_unused[0].category == .Semantic and directive_unused[0].file == model.FileId(0)
assert checked_project("// @ts-ignore\nconst x: number = 'a';\n").is_empty()
assert checked_project("// @ts-ignore\nconst x: number = 1;\n").is_empty()
assert checked_project("// @ts-expect-error\n\n// note\nconst x: number = 'a';\n").is_empty()
let directive_blank = checked_project("// @ts-expect-error\n\nconst a = 1;\nconst x: number = 'a';\n")
assert directive_blank.len() == 2 and directive_blank[0].code == "TS2578" and directive_blank[1].code == "TS2322"
assert directive_blank[0].span == model.Span(start: 0, end: 19) and directive_blank[1].span == model.Span(start: 40, end: 41)
assert checked_project("const a = 1; // @ts-expect-error\nconst x: number = 'a';\n").is_empty()
assert checked_project("/* @ts-expect-error */\nconst x: number = 'a';\n").is_empty()
assert checked_project("/*\n@ts-expect-error */\nconst x: number = 'a';\n").is_empty()
let directive_block_unused = checked_project("/*\n@ts-expect-error */\nconst x: number = 1;\n")
assert directive_block_unused.len() == 1 and directive_block_unused[0].code == "TS2578" and directive_block_unused[0].span == model.Span(start: 3, end: 22)
assert checked_project("// @ts-ignore\n// @ts-expect-error\nconst x: number = 'a';\n").is_empty()
let directive_shadowed = checked_project("// @ts-expect-error\n// @ts-ignore\nconst x: number = 'a';\n")
assert directive_shadowed.len() == 1 and directive_shadowed[0].code == "TS2578" and directive_shadowed[0].span == model.Span(start: 0, end: 19)
let directive_own_line = checked_project("const y: number = 'b'; // @ts-expect-error\nconst x: number = 'a';\n")
assert directive_own_line.len() == 1 and directive_own_line[0].code == "TS2322" and directive_own_line[0].span == model.Span(start: 6, end: 7)
let directive_double = checked_project("// @ts-expect-error\n// @ts-expect-error\nconst x: number = 'a';\n")
assert directive_double.len() == 1 and directive_double[0].code == "TS2578" and directive_double[0].span == model.Span(start: 0, end: 19)
assert checked_project("// @ts-expect-error\nconst x: number = 1; const x: number = 2;\n").is_empty()
let directive_unmodeled = checked_project("// @ts-expect-error\nconst x = 1; x();\n")
assert directive_unmodeled.len() == 1 and directive_unmodeled[0].category == .Unsupported and directive_unmodeled[0].span == model.Span(start: 33, end: 37)

# Entry-module semantic diagnostics decided by the entry checker surface through the product check and recheck paths: assigning to a const reports TS2588, an unresolved callee TS2304, redeclaring a block-scoped binding TS2451, and an unused comma operand TS2695. Directives suppress them like other semantic diagnostics.
pure entry_diag(source: Str) -> List[model.Diagnostic] {
  check_compile({"main.ts": source, "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics
}
let entry_assign = entry_diag("const x = 1;\nx = 2;\n")
assert entry_assign.len() == 1 and entry_assign[0].code == "TS2588" and entry_assign[0].span == model.Span(start: 13, end: 14)
assert entry_assign[0].message == "Cannot assign to 'x' because it is a constant." and entry_assign[0].category == .Semantic
let entry_missing = entry_diag("missing();\n")
assert entry_missing.len() == 1 and entry_missing[0].code == "TS2304" and entry_missing[0].span == model.Span(start: 0, end: 7)
assert entry_missing[0].message == "Cannot find name 'missing'."
# An exported function declaration in the entry module walks like a local function declaration.
assert entry_diag("export function f(x: number): number { return x; }\n").is_empty()
let entry_export_return = entry_diag("export function f(): number { return \"x\"; }\n")
assert entry_export_return.len() == 1 and entry_export_return[0].code == "TS2322"
let entry_dup = entry_diag("let x = 1;\nlet x = 2;\n")
assert [item.code for item in entry_dup] == ["TS2451", "TS2451"] and [item.span.start for item in entry_dup] == [4, 15]
let entry_comma = entry_diag("const r = (1, 2);\n")
assert entry_comma.len() == 1 and entry_comma[0].code == "TS2695" and entry_comma[0].span == model.Span(start: 11, end: 12)
assert entry_diag("const x = 1;\n// @ts-expect-error\nx = 2;\n").is_empty()
assert entry_diag("// @ts-expect-error\nlet x = 1; let x = 2;\n").is_empty()
# Entry top-level function declarations model their parameters, result annotations and bodies through the entry expression engine, and later functions call them by name.
assert entry_diag("function add(a: number, b: number): number { return a + b; }\n").is_empty()
assert entry_diag("function helper(a: number): number { return a; }\nfunction caller(): number { return helper(1); }\n").is_empty()
let entry_function_missing = entry_diag("function add(a: Missing, b: number): number { return a + b; }\n")
assert entry_function_missing.len() == 1 and entry_function_missing[0].category == .Unsupported and entry_function_missing[0].message == "Unsupported function declaration: named type reference 'Missing'"
assert entry_function_missing[0].span == model.Span(start: 0, end: 61)
let entry_function_unknown = entry_diag("function add(a: number): number { return y; }\n")
assert entry_function_unknown.len() == 1 and entry_function_unknown[0].category == .Unsupported and entry_function_unknown[0].message == "unknown value 'y'"
assert entry_function_unknown[0].span == model.Span(start: 41, end: 42)
let entry_function_arity = entry_diag("function helper(a: number): number { return a; }\nfunction caller(): number { return helper(); }\n")
assert entry_function_arity.len() == 1 and entry_function_arity[0].code == "TS2554" and entry_function_arity[0].span == model.Span(start: 84, end: 90)
assert entry_function_arity[0].message == "Expected 1 arguments, but got 0."
# Interface-typed parameters expand through the entry's interface declarations: readonly members unwrap and method members resolve.
assert entry_diag("interface Box { a: number }\nfunction f(x: Box): number { return x.a; }\n").is_empty()
assert entry_diag("interface Box { readonly a: number }\nfunction f(x: Box): number { return x.a; }\n").is_empty()
assert entry_diag("interface Box { readonly a: number; run(x: number): void }\nfunction f(x: Box): void { x.run(1); }\n").is_empty()
# Entry expressions evaluate logical `||`, `&&` and `??` by combining operand types (dropping nullability from the left side) and `!` yields boolean.
assert entry_diag("function f(x: any): boolean { return !x; }\n").is_empty()
assert entry_diag("function f(a: number, b: number): boolean { return a > b || a < b; }\n").is_empty()
assert entry_diag("function f(x: number): number { const v: number = x || 0; return v; }\n").is_empty()
assert entry_diag("function f(x: string | undefined): string { const v: string = x ?? \"d\"; return v; }\n").is_empty()
assert entry_diag("function f(x: any): boolean { return !!x && typeof x === \"string\"; }\n").is_empty()
let entry_logical = entry_diag("function f(): void { const v: number = true || false; }\n")
assert entry_logical.len() == 1 and entry_logical[0].code == "TS2322" and entry_logical[0].span == model.Span(start: 27, end: 28)
assert entry_logical[0].message == "Type 'boolean' is not assignable to type 'number'."
# Entry bodies handle `if` without an else branch: the condition checks and the branch runs in the enclosing scope.
assert entry_diag("function f(x: number): number { if (x > 0) { return 1; } return 0; }\n").is_empty()
let entry_conditional = entry_diag("function f(x: number): void { if (x > 0) { const y: number = \"a\"; } }\n")
assert entry_conditional.len() == 1 and entry_conditional[0].code == "TS2322" and entry_conditional[0].span == model.Span(start: 49, end: 50)
assert entry_conditional[0].message == "Type 'string' is not assignable to type 'number'."
let entry_conditional_unknown = entry_diag("function f(x: number): void { if (x > 0) { missing(); } }\n")
assert entry_conditional_unknown.len() == 1 and entry_conditional_unknown[0].category == .Unsupported and entry_conditional_unknown[0].message == "unknown value 'missing'"
# Entry top-level `let` declarations check their annotations and initializers through the entry expression engine and stay visible to later statements and functions.
assert entry_diag("let x = 1;\n").is_empty()
assert entry_diag("let x: number = 1;\n").is_empty()
let entry_let_mismatch = entry_diag("let x: number = \"a\";\n")
assert entry_let_mismatch.len() == 1 and entry_let_mismatch[0].code == "TS2322" and entry_let_mismatch[0].span == model.Span(start: 4, end: 5)
assert entry_let_mismatch[0].message == "Type 'string' is not assignable to type 'number'."
let entry_let_unknown = entry_diag("let x = missing();\n")
assert entry_let_unknown.len() == 1 and entry_let_unknown[0].code == "TS2304" and entry_let_unknown[0].span == model.Span(start: 8, end: 15)
assert entry_let_unknown[0].message == "Cannot find name 'missing'."
assert entry_diag("let seed = 1;\nfunction f(): number { return seed; }\n").is_empty()
# A `const` assertion in an entry expression keeps the asserted value's type.
assert entry_diag("let xs = [\"a\", \"b\"] as const;\n").is_empty()
assert entry_diag("function f() { const xs = [1, 2] as const; }\n").is_empty()
# `Record<string, V>` accepts object literals whose property types assign to V, and indexing a Record yields V.
assert entry_diag("let r: Record<string, string> = { a: \"b\" };\n").is_empty()
let entry_record_mismatch = entry_diag("let r: Record<string, number> = { a: \"b\" };\n")
assert entry_record_mismatch.len() == 1 and entry_record_mismatch[0].code == "TS2322" and entry_record_mismatch[0].span == model.Span(start: 4, end: 5)
assert entry_record_mismatch[0].message == "Type '{ a: \"b\"; }' is not assignable to type 'Record<string, number>'."
assert entry_diag("let r: Record<string, string> = { a: \"b\" };\nlet s: string = r[\"a\"];\n").is_empty()
let entry_record_index = entry_diag("let r: Record<string, string> = { a: \"b\" };\nlet s: number = r[\"a\"];\n")
assert entry_record_index.len() == 1 and entry_record_index[0].code == "TS2322" and entry_record_index[0].span == model.Span(start: 48, end: 49)
assert entry_record_index[0].message == "Type 'string' is not assignable to type 'number'."
# Interface-typed receivers resolve nested interface types through the entry declaration templates when their members are read or called.
assert entry_diag("interface Inner { run(): number }\ninterface Outer { inner: Inner }\nfunction f(o: Outer): number { return o.inner.run(); }\n").is_empty()
assert entry_diag("interface Inner { value: number }\ninterface Outer { inner: Inner }\nfunction f(o: Outer): number { return o.inner.value; }\n").is_empty()
let entry_nested_interface = entry_diag("interface Inner { value: number }\ninterface Outer { inner: Inner }\nfunction f(o: Outer): number { return o.inner.nope; }\n")
assert entry_nested_interface.len() == 1 and entry_nested_interface[0].code == "TS2339" and entry_nested_interface[0].span == model.Span(start: 113, end: 117)
assert entry_nested_interface[0].message == "Property 'nope' does not exist on type '{ value: number; }'."
let entry_nested_interface_arg = entry_diag("interface Inner { run(n: number): number }\ninterface Outer { inner: Inner }\nfunction f(o: Outer): number { return o.inner.run(\"x\"); }\n")
assert entry_nested_interface_arg.len() == 1 and entry_nested_interface_arg[0].code == "TS2345" and entry_nested_interface_arg[0].span == model.Span(start: 126, end: 129)
assert entry_nested_interface_arg[0].message == "Argument of type 'string' is not assignable to parameter of type 'number'."
# Declared global values and types without modeled checker support evaluate as `any` in entry expressions: member reads and constructors check their operands and yield `any`.
assert entry_diag("function f(): string { return JSON.stringify(1); }\n").is_empty()
assert entry_diag("function f(u: URL): string { return u.pathname; }\n").is_empty()
assert entry_diag("function f(): any { return new URL(\"https://x\"); }\n").is_empty()
let entry_global_call = entry_diag("function f(): any { return JSON(); }\n")
assert entry_global_call.len() == 1 and entry_global_call[0].category == .Unsupported and entry_global_call[0].message == "Unsupported global value 'JSON'"
assert entry_global_call[0].span == model.Span(start: 27, end: 31)
# Readonly array annotations evaluate and accept mutable array initializers; mismatches report the readonly type.
assert entry_diag("let xs: readonly number[] = [1, 2];\n").is_empty()
let entry_readonly_array = entry_diag("let xs: readonly number[] = [\"a\"];\n")
assert entry_readonly_array.len() == 1 and entry_readonly_array[0].code == "TS2322" and entry_readonly_array[0].span == model.Span(start: 4, end: 6)
assert entry_readonly_array[0].message == "Type '\"a\"[]' is not assignable to type 'readonly number[]'."
# Homomorphic mapped types over array type arguments evaluate per element: the generic call binds T to the array type and its mapped result yields the element-indexed array type.
assert default_call_diags("import id from './m';\nconst xs: number[] = id([1, 2]);\n", mapped_library).is_empty()
let entry_mapped_result = default_call_diags("import id from './m';\nconst xs: number[] = id([\"a\"]);\n", mapped_library)
assert entry_mapped_result.len() == 1 and entry_mapped_result[0].code == "TS2322"
assert entry_mapped_result[0].message == "Type '\"a\"[]' is not assignable to type 'number[]'."
# A declared overload candidate whose parameter type cannot be evaluated is skipped so a modeled candidate still applies.
let overload_root = fs.tempdir_in(p".work/tmp")?
let overload_lib = fp"{overload_root.host_path()?}/lib"
overload_lib.mkdir()
let _ = fp"{overload_lib}/lib.es5.d.ts".write_atomic("interface ArrayBufferTypes { ArrayBuffer: number }\ninterface Thing { fix(x: ArrayBufferTypes[keyof any]): string; fix(x: number): number }\ndeclare var thing: Thing;\n")
let overload_project = fp"{overload_root.host_path()?}/project"
overload_project.mkdir()
let _ = fp"{overload_project}/ambient.d.ts".write_atomic("")
let _ = fp"{overload_project}/tsconfig.json".write_atomic("{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"lib\":[\"es5\"]}}\n")
let _ = fp"{overload_project}/main.ts".write_atomic("const n: number = thing.fix(1);\n")
var entry_overload_clean = false
var entry_overload_code = ""
env ({XTS_LIB_DIR: f"{overload_lib}"}) {
  let overload_ok = program.directory(overload_project, .Check)?
  entry_overload_clean = overload_ok.diagnostics.is_empty()
  let _ = fp"{overload_project}/main.ts".write_atomic("const s: string = thing.fix(\"x\");\n")
  let bad = program.directory(overload_project, .Check)?
  if bad.diagnostics.len() == 1 { entry_overload_code = bad.diagnostics[0].code }
}
overload_root.close()
assert entry_overload_clean, "the modeled overload applies past an unmodeled candidate"
assert entry_overload_code == "TS2769", entry_overload_code
# Awaited-style conditional types match declared interface instances through the generic `then` signature and its rest parameter, distribute over bound unions, and resolve the mapped array element for Promise.all.
let awaited_root = fs.tempdir_in(p".work/tmp")?
let awaited_lib = fp"{awaited_root.host_path()?}/lib"
awaited_lib.mkdir()
let _ = fp"{awaited_lib}/lib.es5.d.ts".write_atomic(awaited_source)
let awaited_project = fp"{awaited_root.host_path()?}/project"
awaited_project.mkdir()
let _ = fp"{awaited_project}/ambient.d.ts".write_atomic("")
let _ = fp"{awaited_project}/tsconfig.json".write_atomic("{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"lib\":[\"es5\"]}}\n")
let _ = fp"{awaited_project}/main.ts".write_atomic("async function f(p: Promise<string | null>) { const ys = await Promise.all([p]); const ok: (string | null)[] = ys; }\n")
var entry_awaited_clean = false
var entry_awaited_code = ""
var entry_awaited_message = ""
env ({XTS_LIB_DIR: f"{awaited_lib}"}) {
  let awaited_ok = program.directory(awaited_project, .Check)?
  entry_awaited_clean = awaited_ok.diagnostics.is_empty()
  let _ = fp"{awaited_project}/main.ts".write_atomic("async function f(p: Promise<string | null>) { const ys = await Promise.all([p]); const bad: number[] = ys; }\n")
  let awaited_bad = program.directory(awaited_project, .Check)?
  if awaited_bad.diagnostics.len() == 1 {
    entry_awaited_code = awaited_bad.diagnostics[0].code
    entry_awaited_message = awaited_bad.diagnostics[0].message
  }
}
awaited_root.close()
assert entry_awaited_clean, "conditional infer resolves through declared Promise instances"
assert entry_awaited_code == "TS2322", entry_awaited_code
assert entry_awaited_message == "Type '(string | null)[]' is not assignable to type 'number[]'.", entry_awaited_message
# Declared interface index signatures resolve entry indexing through the interface instance, including inherited signatures.
let indexed_root = fs.tempdir_in(p".work/tmp")?
let indexed_lib = fp"{indexed_root.host_path()?}/lib"
indexed_lib.mkdir()
let _ = fp"{indexed_lib}/lib.es5.d.ts".write_atomic(indexed_source)
let indexed_project = fp"{indexed_root.host_path()?}/project"
indexed_project.mkdir()
let _ = fp"{indexed_project}/ambient.d.ts".write_atomic("")
let _ = fp"{indexed_project}/tsconfig.json".write_atomic("{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"lib\":[\"es5\"]}}\n")
let _ = fp"{indexed_project}/main.ts".write_atomic("function f(b: NamedBytes): number { const n: number = b[0]; return n; }\n")
var entry_indexed_clean = false
var entry_indexed_code = ""
var entry_indexed_message = ""
env ({XTS_LIB_DIR: f"{indexed_lib}"}) {
  let indexed_ok = program.directory(indexed_project, .Check)?
  entry_indexed_clean = indexed_ok.diagnostics.is_empty()
  let _ = fp"{indexed_project}/main.ts".write_atomic("function f(b: Bytes): string { const s: string = b[0]; return \"x\"; }\n")
  let indexed_bad = program.directory(indexed_project, .Check)?
  if indexed_bad.diagnostics.len() == 1 {
    entry_indexed_code = indexed_bad.diagnostics[0].code
    entry_indexed_message = indexed_bad.diagnostics[0].message
  }
}
indexed_root.close()
assert entry_indexed_clean, "declared interface index signatures resolve indexed reads"
assert entry_indexed_code == "TS2322", entry_indexed_code
assert entry_indexed_message == "Type 'number' is not assignable to type 'string'.", entry_indexed_message
# Global function declarations in the standard library index as function-typed values: calls check their arguments and arity, function values satisfy Function-like interfaces, and callback interfaces check the callback's own shape.
let declared_root = fs.tempdir_in(p".work/tmp")?
let declared_lib = fp"{declared_root.host_path()?}/lib"
declared_lib.mkdir()
let _ = fp"{declared_lib}/lib.es5.d.ts".write_atomic(declared_source)
let declared_project = fp"{declared_root.host_path()?}/project"
declared_project.mkdir()
let _ = fp"{declared_project}/ambient.d.ts".write_atomic("")
let _ = fp"{declared_project}/tsconfig.json".write_atomic("{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"lib\":[\"es5\"]}}\n")
let _ = fp"{declared_project}/main.ts".write_atomic("function f(): number { return start(() => {}, 1000); }\n")
var entry_declared_clean = false
var entry_declared_code = ""
var entry_declared_message = ""
var entry_declared_arity = ""
var entry_declared_callback = ""
var entry_declared_plain = ""
var entry_declared_stop = ""
var entry_declared_regex = ""
var entry_declared_regex_bad = ""
env ({XTS_LIB_DIR: f"{declared_lib}"}) {
  let declared_ok = program.directory(declared_project, .Check)?
  entry_declared_clean = declared_ok.diagnostics.is_empty()
  let _ = fp"{declared_project}/main.ts".write_atomic("function f(): number { return start(1, 1000); }\n")
  let declared_bad = program.directory(declared_project, .Check)?
  if declared_bad.diagnostics.len() == 1 {
    entry_declared_code = declared_bad.diagnostics[0].code
    entry_declared_message = declared_bad.diagnostics[0].message
  }
  let _ = fp"{declared_project}/main.ts".write_atomic("function f(): number { return start(); }\n")
  let declared_arity = program.directory(declared_project, .Check)?
  if declared_arity.diagnostics.len() == 1 { entry_declared_arity = declared_arity.diagnostics[0].message }
  let _ = fp"{declared_project}/main.ts".write_atomic("function f(): void { micro((x: number) => {}); }\n")
  let declared_callback = program.directory(declared_project, .Check)?
  if declared_callback.diagnostics.len() == 1 { entry_declared_callback = declared_callback.diagnostics[0].message }
  let _ = fp"{declared_project}/main.ts".write_atomic("function f(): void { micro(() => {}); }\n")
  let declared_plain = program.directory(declared_project, .Check)?
  entry_declared_plain = if declared_plain.diagnostics.is_empty() { "clean" } else { declared_plain.diagnostics[0].message }
  let _ = fp"{declared_project}/main.ts".write_atomic("function f(): void { stop(\"x\"); }\n")
  let declared_stop = program.directory(declared_project, .Check)?
  if declared_stop.diagnostics.len() == 1 { entry_declared_stop = declared_stop.diagnostics[0].message }
  let _ = fp"{declared_project}/main.ts".write_atomic("function f(s: string): boolean { return /^a$/.test(s); }\n")
  let declared_regex = program.directory(declared_project, .Check)?
  entry_declared_regex = if declared_regex.diagnostics.is_empty() { "clean" } else { declared_regex.diagnostics[0].message }
  let _ = fp"{declared_project}/main.ts".write_atomic("function f(): boolean { return /^a$/.test(1); }\n")
  let declared_regex_bad = program.directory(declared_project, .Check)?
  if declared_regex_bad.diagnostics.len() == 1 { entry_declared_regex_bad = declared_regex_bad.diagnostics[0].message }
}
declared_root.close()
assert entry_declared_clean, "a declared global function accepts a string-or-Function handler and optional timeout"
assert entry_declared_code == "TS2345", entry_declared_code
assert entry_declared_message == "Argument of type 'number' is not assignable to parameter of type 'string | Function'.", entry_declared_message
assert entry_declared_arity == "Expected at least 1 arguments, but got 0.", entry_declared_arity
assert entry_declared_callback == "Argument of type '(x: number) => void' is not assignable to parameter of type 'VoidFn'.", entry_declared_callback
assert entry_declared_plain == "clean", entry_declared_plain
assert entry_declared_stop == "Argument of type 'string' is not assignable to parameter of type 'number'.", entry_declared_stop
assert entry_declared_regex == "clean", entry_declared_regex
assert entry_declared_regex_bad == "Argument of type 'number' is not assignable to parameter of type 'string'.", entry_declared_regex_bad
# Regular expression literals carry the RegExp interface type when the declaration environment names it (and stay unsupported in projects without that declaration, as tests/regex.xsh covers), and array literals spread arrays, tuples and strings into their element types; unary numeric operators yield number.
assert entry_diag("function f(): RegExp { const r: RegExp = /a/; return r; }\n").is_empty()
let entry_regex_typed = entry_diag("function f(): void { const n: number = /a/; }\n")
assert entry_regex_typed.len() == 1 and entry_regex_typed[0].code == "TS2322" and entry_regex_typed[0].message == "Type 'RegExp' is not assignable to type 'number'."
assert entry_diag("function f(xs: number[]): number[] { return [...xs, 1]; }\n").is_empty()
assert entry_diag("function f(p: [number, string]): (number | string)[] { return [...p]; }\n").is_empty()
assert entry_diag("function f(s: string): string[] { return [...s]; }\n").is_empty()
let entry_spread_bad = entry_diag("function f(xs: number[]): void { const bad: string[] = [...xs]; }\n")
assert entry_spread_bad.len() == 1 and entry_spread_bad[0].code == "TS2322" and entry_spread_bad[0].span == model.Span(start: 39, end: 42)
assert entry_spread_bad[0].message == "Type 'number[]' is not assignable to type 'string[]'."
assert entry_diag("function f(x: any): number { const n: number = -x; return n; }\n").is_empty()
let entry_unary_bad = entry_diag("function f(x: any): void { const bad: string = -x; }\n")
assert entry_unary_bad.len() == 1 and entry_unary_bad[0].code == "TS2322" and entry_unary_bad[0].span == model.Span(start: 33, end: 36)
assert entry_unary_bad[0].message == "Type 'number' is not assignable to type 'string'."
# Promise static combinators check their argument and yield Promise results: all and allSettled yield arrays and race yields any.
assert entry_diag("function f(): Promise<number[]> { return Promise.all([1, 2]); }\n").is_empty()
assert entry_diag("async function f(): Promise<number> { const xs = await Promise.all([1, 2]); return xs[0]; }\n").is_empty()
assert entry_diag("function f(): any { return Promise.allSettled([1]); }\n").is_empty()
assert entry_diag("function f(): any { return Promise.race([1, 2]); }\n").is_empty()
# Entry declarations with several declarators check each in order, and array patterns destructure array and tuple sources.
assert entry_diag("function f(): number { let a = 1, b = 2; return a + b; }\n").is_empty()
let entry_multi_decl = entry_diag("function f(): number { let a: number = \"x\", b = 2; return b; }\n")
assert entry_multi_decl.len() == 1 and entry_multi_decl[0].code == "TS2322" and entry_multi_decl[0].span == model.Span(start: 27, end: 28)
assert entry_multi_decl[0].message == "Type 'string' is not assignable to type 'number'."
assert entry_diag("function f(xs: number[]): number { const [a, b] = xs; return a + b; }\n").is_empty()
assert entry_diag("function f(pair: [number, string]): number { const [a, b] = pair; return a; }\n").is_empty()
assert entry_diag("function f(xs: string[]): string { const [a] = xs; const s: string = a; return s; }\n").is_empty()
let entry_destructure = entry_diag("function f(xs: string[]): number { const [a] = xs; const n: number = a; return 1; }\n")
assert entry_destructure.len() == 1 and entry_destructure[0].code == "TS2322" and entry_destructure[0].span == model.Span(start: 57, end: 58)
assert entry_destructure[0].message == "Type 'string' is not assignable to type 'number'."
# Entry bodies evaluate loops: while, do-while, for and for-of check conditions, updates, iterables and bodies in sequence.
assert entry_diag("function f(xs: number[]): number { let n = 0; while (n < xs.length) { n += 1; } return n; }\n").is_empty()
assert entry_diag("function f(n: number): number { let total = 0; for (let i = 0; i < n; i += 1) { total += i; } return total; }\n").is_empty()
assert entry_diag("function f(xs: number[]): number { let n = 0; for (const x of xs) { n += x; } return n; }\n").is_empty()
assert entry_diag("function f(): void { do { const x = 1 } while (false); }\n").is_empty()
assert entry_diag("function f(): void { while (true) { break; } }\n").is_empty()
assert entry_diag("function f(xs: string[]): string { let out = \"\"; for (const x of xs) { out = x; } return out; }\n").is_empty()
assert entry_diag("function f(xs: number[]): number { let n = 0; for (const x of xs) { if (x > 0) { break; } n += 1; } return n; }\n").is_empty()
assert entry_diag("function f(xs: number[]): number { for (const x of xs) { return x; } return 0; }\n").is_empty()
let entry_loop_unknown = entry_diag("function f(n: number): number { let total = 0; for (let i = 0; i < n; i += 1) { total += missing; } return total; }\n")
assert entry_loop_unknown.len() == 1 and entry_loop_unknown[0].category == .Unsupported and entry_loop_unknown[0].message == "unknown value 'missing'"
assert entry_loop_unknown[0].span == model.Span(start: 56, end: 80)
# Bitwise operators yield number for numeric and any operands alike, and compound assignments keep their modeled result type.
assert entry_diag("function f(x: any, y: any): number { return x ^ y; }\n").is_empty()
assert entry_diag("function f(x: any, y: any): number { return x & y; }\n").is_empty()
assert entry_diag("function f(x: any, y: any): number { return x >> y; }\n").is_empty()
assert entry_diag("function f(x: any, y: any): number { let d = 0; d |= x ^ y; return d; }\n").is_empty()
assert entry_diag("function f(x: any): number { let d = 0; d += x; return d; }\n").is_empty()
let entry_bitwise_any = entry_diag("function f(x: any, y: any): number { let s: string = x | y; return 1; }\n")
assert entry_bitwise_any.len() == 1 and entry_bitwise_any[0].code == "TS2322" and entry_bitwise_any[0].span == model.Span(start: 41, end: 42)
assert entry_bitwise_any[0].message == "Type 'number' is not assignable to type 'string'."
let entry_bitwise_literal = entry_diag("function f(): string { let n: string = 1 ^ 2; return 1; }\n")
assert entry_bitwise_literal.len() == 2 and entry_bitwise_literal[0].code == "TS2322" and entry_bitwise_literal[0].span == model.Span(start: 27, end: 28)
assert entry_bitwise_literal[0].message == "Type 'number' is not assignable to type 'string'."
assert entry_bitwise_literal[1].code == "TS2322" and entry_bitwise_literal[1].span == model.Span(start: 46, end: 52)
assert entry_bitwise_literal[1].message == "Type 'number' is not assignable to type 'string'."
# Array callbacks check through the modeled array API: map yields an array, some and every return boolean, and the callback body checks in its own scope.
assert entry_diag("function f(): number { const xs = [1, 2]; return xs.map((x) => x).length; }\n").is_empty()
assert entry_diag("function f(): boolean { const xs = [1, 2]; return xs.some((x) => x === 2); }\n").is_empty()
assert entry_diag("function f(): boolean { const xs = [1, 2]; return xs.every((x) => x === 2); }\n").is_empty()
let entry_array_callback = entry_diag("function f(): any { const xs = [1, 2]; return xs.map((x) => missing); }\n")
assert entry_array_callback.len() == 1 and entry_array_callback[0].category == .Unsupported and entry_array_callback[0].message == "unknown value 'missing'"
assert entry_array_callback[0].span == model.Span(start: 60, end: 67)
# Top-level literal constants bind in the entry scope with their literal types and stay visible inside functions; a copy constant keeps the source constant's type.
assert entry_diag("const CACHE = \"no-store\";\nfunction f(): string { return CACHE; }\n").is_empty()
assert entry_diag("const COUNT = 64;\nfunction f(n: number): number { return n + COUNT; }\n").is_empty()
assert entry_diag("const LIMIT = 4;\nfunction f(xs: number[]): boolean { return xs.length >= LIMIT; }\n").is_empty()
assert entry_diag("const BASE = 8;\nconst DOUBLE = BASE;\nfunction f(): number { return DOUBLE; }\n").is_empty()
let entry_const_mismatch = entry_diag("const CACHE = \"no-store\";\nfunction f(): number { const n: number = CACHE; return 1; }\n")
assert entry_const_mismatch.len() == 1 and entry_const_mismatch[0].code == "TS2322" and entry_const_mismatch[0].span == model.Span(start: 55, end: 56)
assert entry_const_mismatch[0].message == "Type 'string' is not assignable to type 'number'."
# Entry parameter calls report the accepted argument range when optional parameters widen it.
let entry_call_range = entry_diag("function f(): any { const xs = [1, 2]; return xs.map(); }\n")
assert entry_call_range.len() == 1 and entry_call_range[0].code == "TS2554" and entry_call_range[0].span == model.Span(start: 49, end: 52)
assert entry_call_range[0].message == "Expected 1-2 arguments, but got 0."
let entry_call_range_extra = entry_diag("function f(): any { const xs = [1, 2]; return xs.slice(0, 1, 2); }\n")
assert entry_call_range_extra.len() == 1 and entry_call_range_extra[0].code == "TS2554" and entry_call_range_extra[0].span == model.Span(start: 61, end: 62)
assert entry_call_range_extra[0].message == "Expected 0-2 arguments, but got 3."
# The global conversion functions String, Number and Boolean take one optional value and yield their primitive type.
assert entry_diag("function f(x: any): string { return String(x); }\n").is_empty()
assert entry_diag("function f(x: any): number { return Number(x); }\n").is_empty()
assert entry_diag("function f(x: any): boolean { return Boolean(x); }\n").is_empty()
assert entry_diag("function f(x: any): string { return String(); }\n").is_empty()
let entry_string_conversion = entry_diag("function f(x: any): number { const n: number = String(x); return 1; }\n")
assert entry_string_conversion.len() == 1 and entry_string_conversion[0].code == "TS2322" and entry_string_conversion[0].span == model.Span(start: 35, end: 36)
assert entry_string_conversion[0].message == "Type 'string' is not assignable to type 'number'."
let entry_number_conversion_arity = entry_diag("function f(x: any): number { return Number(x, x); }\n")
assert entry_number_conversion_arity.len() == 1 and entry_number_conversion_arity[0].code == "TS2554" and entry_number_conversion_arity[0].span == model.Span(start: 46, end: 47)
assert entry_number_conversion_arity[0].message == "Expected 0-1 arguments, but got 2."
# Entry expressions evaluate optional calls and optional indexing: `any` evaluates arguments, nullable callables strip null, and optional indexing strips null from the receiver.
assert entry_diag("function f(req: any): any { const reader = req.body?.getReader(); return reader; }\n").is_empty()
assert entry_diag("function f(obj: { fn?: () => number }): number { return obj.fn?.() ?? 0; }\n").is_empty()
assert entry_diag("function f(xs: number[] | null): any { return xs?.[0]; }\n").is_empty()
let entry_optional_call = entry_diag("function f(obj: { fn?: (n: number) => number }): number { return obj.fn?.(missing) ?? 0; }\n")
assert entry_optional_call.len() == 1 and entry_optional_call[0].category == .Unsupported and entry_optional_call[0].message == "unknown value 'missing'"
assert entry_optional_call[0].span == model.Span(start: 74, end: 81)
# An async entry function with a result annotation keeps the annotated promise type instead of wrapping it twice; unannotated async results still wrap.
assert entry_diag("async function f(): Promise<number> { return 1; }\nasync function g(): Promise<number> { const n = await f(); const m: number = n; return m; }\n").is_empty()
assert entry_diag("async function f() { return 1; }\nasync function g(): Promise<number> { const n = await f(); const m: number = n; return m; }\n").is_empty()
# Top-level function declarations are hoisted: functions declared later in the module are callable by name from earlier ones.
assert entry_diag("function b(): number { return a(); }\nfunction a(): number { return 1; }\n").is_empty()
assert entry_diag("function b(): Promise<number> { return a(); }\nasync function a(): Promise<number> { return 1; }\n").is_empty()
let entry_forward_arity = entry_diag("function b(): number { return a(); }\nfunction a(n: number): number { return n; }\n")
assert entry_forward_arity.len() == 1 and entry_forward_arity[0].code == "TS2554" and entry_forward_arity[0].span == model.Span(start: 30, end: 31)
assert entry_forward_arity[0].message == "Expected 1 arguments, but got 0."
# Top-level variable declarations are visible to functions declared before them: annotated and typed-initializer variables bind before function bodies walk.
assert entry_diag("function f(): string { return LATER; }\nconst LATER = \"x\";\n").is_empty()
assert entry_diag("function f(): number { return LIMIT; }\nconst LIMIT = 4;\n").is_empty()
assert entry_diag("function f(): number { return box.value; }\nconst box = { value: 1 };\n").is_empty()
assert entry_diag("function f(): number { return n; }\nlet n: number = 1;\n").is_empty()
# Entry interfaces with optional or method members model as ambient templates: optional and method members resolve, assertions accept them, and missing members report TS2339.
assert entry_diag("interface Opt { kind: string; value?: number }\nfunction f(o: Opt): string { return o.kind; }\n").is_empty()
assert entry_diag("interface Opt { kind: string; value?: number }\nfunction f(o: Opt): any { return o.value; }\n").is_empty()
assert entry_diag("interface Opt { kind: string; value?: number }\nfunction f(x: any): string { const o = x as Opt; return o.kind; }\n").is_empty()
assert entry_diag("interface NS { id(name: string): unknown }\nfunction f(ns: NS): any { return ns.id(\"x\"); }\n").is_empty()
let entry_ambient_missing = entry_diag("interface Opt { kind: string; value?: number }\nfunction f(o: Opt): any { return o.nope; }\n")
assert entry_ambient_missing.len() == 1 and entry_ambient_missing[0].code == "TS2339" and entry_ambient_missing[0].span == model.Span(start: 82, end: 86)
assert entry_ambient_missing[0].message == "Property 'nope' does not exist on type '{ kind: string; value?: number; }'."
# Entry class declarations bind constructor types: subclasses of Error inherit name, message and stack members, accept the base constructor arguments, and resolve in annotations.
assert entry_diag("class Conf extends Error {}\nfunction f(): string { const e = new Conf(\"x\"); return e.message; }\n").is_empty()
assert entry_diag("class Conf extends Error {}\nfunction f(): Conf { return new Conf(); }\n").is_empty()
assert entry_diag("class Conf extends Error {}\nfunction f(e: unknown): boolean { return e instanceof Conf; }\n").is_empty()
assert entry_diag("class Conf extends Error { code = 1; describe(): string { return this.message; } }\nfunction f(): string { return new Conf(\"x\").describe(); }\n").is_empty()
assert entry_diag("class Plain { value = 1; }\nfunction f(): number { return new Plain().value; }\n").is_empty()
let entry_class_unknown = entry_diag("class Bad extends Missing {}\nfunction f(): number { return 1; }\n")
assert entry_class_unknown.len() == 1 and entry_class_unknown[0].code == "TS2304" and entry_class_unknown[0].span == model.Span(start: 18, end: 25)
assert entry_class_unknown[0].message == "Cannot find name 'Missing'."
# Top-level generic function declarations bind their type parameters for annotation checks and bodies; calls substitute supplied type arguments into the parameters and result, and unbound parameters become any.
assert entry_diag("async function cj<T>(env: any, op: string, body?: unknown): Promise<T> { return null as any; }\nasync function f(): Promise<number> { const n = await cj<number>(1, \"x\"); return n; }\n").is_empty()
assert entry_diag("async function cj<T>(env: any, op: string): Promise<T> { const x = env as Promise<T>; return x; }\n").is_empty()
assert entry_diag("async function cj<T>(env: any): Promise<T> { return null as any; }\nasync function f(): Promise<number> { const cur = await cj<{ revision: number }>(1); const r: number = cur.revision; return r; }\n").is_empty()
let entry_generic_arity = entry_diag("async function cj<T>(env: any, op: string): Promise<T> { return null as any; }\nfunction f(): any { return cj<number>(1); }\n")
assert entry_generic_arity.len() == 1 and entry_generic_arity[0].code == "TS2554" and entry_generic_arity[0].span == model.Span(start: 106, end: 108)
assert entry_generic_arity[0].message == "Expected 2 arguments, but got 1."
let entry_generic_result = entry_diag("async function cj<T>(env: any): Promise<T> { return null as any; }\nasync function f(): Promise<number> { const cur = await cj<number>(1); const bad: string = cur; return 1; }\n")
assert entry_generic_result.len() == 1 and entry_generic_result[0].code == "TS2322" and entry_generic_result[0].span == model.Span(start: 144, end: 147)
assert entry_generic_result[0].message == "Type 'number' is not assignable to type 'string'."
let entry_generic_member = entry_diag("async function cj<T>(env: any): Promise<T> { return null as any; }\nasync function f(): Promise<number> { const cur = await cj<{ revision: number }>(1); const r: string = cur.revision; return 1; }\n")
assert entry_generic_member.len() == 1 and entry_generic_member[0].code == "TS2322" and entry_generic_member[0].span == model.Span(start: 158, end: 159)
assert entry_generic_member[0].message == "Type 'number' is not assignable to type 'string'."
# Flow guards narrow locals and object members: nullish comparisons, typeof strings, optional-chain truthiness, early-exit conditionals and assignments.
assert entry_diag("function f(x: string | undefined): string { if (x === undefined) { return \"\"; } return x; }\n").is_empty()
assert entry_diag("function f(d: unknown): void { if (typeof d !== \"string\") throw new Error(\"x\"); const s: string = d; }\n").is_empty()
assert entry_diag("function f(o: { d?: unknown }): void { if (typeof o.d !== \"string\") throw new Error(\"x\"); const s: string = o.d; }\n").is_empty()
assert entry_diag("function f(o: { n?: string }): void { if (o.n?.startsWith(\"a\")) { const s: string = o.n; } }\n").is_empty()
assert entry_diag("function f(): string { let x: string | undefined; x = \"a\"; return x; }\n").is_empty()
assert entry_diag("function f(): void { let x: string | undefined; x = \"a\"; x = undefined; }\n").is_empty()
let entry_guard_bad = entry_diag("function f(x: string | undefined): void { const s: string = x; }\n")
assert entry_guard_bad.len() == 1 and entry_guard_bad[0].code == "TS2322" and entry_guard_bad[0].span == model.Span(start: 48, end: 49)
assert entry_guard_bad[0].message == "Type 'string | undefined' is not assignable to type 'string'."
# Object types with literal-valued properties expand through aliases and read their literal types over unions.
assert entry_diag("type L = { a: number; t: true } | { a: number; t: false };\nfunction f(l: L): void { const x = l.a; }\n").is_empty()
assert entry_diag("type L = { a: number; t: true };\nfunction f(l: L): boolean { const b: boolean = l.t; return b; }\n").is_empty()
# An entry module's default export object checks its methods, optional parameters accept undefined, and an object literal satisfies an interface parameter.
assert entry_diag("export default { async fetch(x: number): Promise<number> { return x; } };\n").is_empty()
assert entry_diag("function g(x?: number): void {}\nfunction f(): void { g(undefined); }\n").is_empty()
assert entry_diag("interface Opt { kind: string; value?: number }\nfunction g(o: Opt): void {}\nfunction f(): void { g({ kind: \"a\", value: 1 }); }\n").is_empty()
let entry_disk = fs.tempdir_in(p".work/tmp")?
entry_disk.write(p"main.ts", "const x = 1;\nx = 2;\n")
entry_disk.write(p"tsconfig.json", union_tsconfig)
entry_disk.write(p"ambient.d.ts", "")
let entry_dir = entry_disk.host_path()?
let entry_directory = check_directory(entry_dir, .Check)?
assert entry_directory.diagnostics.len() == 1 and entry_directory.diagnostics[0].code == "TS2588"
entry_disk.close()
let entry_clean = check_recheck({"main.ts": "const x = 1;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, program.empty_snapshot())?
assert entry_clean.diagnostics.is_empty()
let entry_broken = check_recheck({"main.ts": "const x = 1;\nmissing();\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, entry_clean.snapshot)?
assert [item.code for item in entry_broken.diagnostics] == ["TS2304"] and entry_broken.diagnostics[0].span == model.Span(start: 13, end: 20)
assert entry_broken.diagnostics == entry_diag("const x = 1;\nmissing();\n")
let entry_fixed = check_recheck({"main.ts": "const x = 1;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, entry_broken.snapshot)?
assert entry_fixed.diagnostics.is_empty()
let entry_repeat = check_recheck({"main.ts": "const x = 1;\nx = 2;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, program.empty_snapshot())?
assert [item.code for item in entry_repeat.diagnostics] == ["TS2588"]
let entry_reused = check_recheck({"main.ts": "const x = 1;\nx = 2;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, entry_repeat.snapshot)?
assert entry_reused.diagnostics == entry_repeat.diagnostics

# The qualification check project shape places main.ts at the root and the package module under src/: a parent-relative specifier from main.ts names the project root, so `..` is the root directory import and `../src/index` names the module.
let check_shape = fs.tempdir_in(p".work/tmp")?
check_shape.mkdir(p"src")
check_shape.write(p"main.ts", "import value from '..';\nconst total: number = value;\n")
check_shape.write(p"src/index.ts", "export default 42;\n")
check_shape.write(p"tsconfig.json", default_imports["tsconfig.json"]?)
check_shape.write(p"ambient.d.ts", "")
let check_shape_path = check_shape.host_path()?
assert check_directory(check_shape_path, .Check)?.diagnostics.is_empty()
check_shape.write(p"main.ts", "import value from '../src/index';\nconst total: number = value;\n")
assert check_directory(check_shape_path, .Check)?.diagnostics.is_empty()
check_shape.write(p"src/index.ts", "export interface Item { value: string }\nexport type EventType = string | symbol;\nexport default 42;\n")
assert check_directory(check_shape_path, .Check)?.diagnostics.is_empty()
check_shape.write(p"src/index.ts", "export default 42;\nexport type EventType = string | symbol;\nexport function f() { debugger; }\n")
let blocked_shape = check_directory(check_shape_path, .Check)?
assert blocked_shape.diagnostics.len() == 1
assert blocked_shape.diagnostics[0].category == .Unsupported and blocked_shape.diagnostics[0].message == "Unsupported exported function: debugger statement"
assert blocked_shape.diagnostics[0].file == model.FileId(1)
assert blocked_shape.diagnostics[0].span == model.Span(start: 60, end: 93)
check_shape.close()


## Ambient module declarations in a project's root declaration files satisfy bare specifier imports and keep the exported shapes the stubs need.
pure ambient_check(source: Str, stubs = ambient_stubs) -> List[model.Diagnostic] {
  check_compile({"main.ts": source, "tsconfig.json": union_tsconfig, "ambient.d.ts": "declare function print(x: number): void;\n", "stubs.d.ts": stubs}, .Check).diagnostics
}
assert ambient_check("import { test, expect } from 'vitest';\nimport { Window } from 'happy-dom';\nconst value: number = 1;\nprint(value);\n").is_empty()
let ambient_missing = ambient_check("import { absent } from 'vitest';\n")
assert ambient_missing.len() == 1 and ambient_missing[0].code == "TS2305" and ambient_missing[0].span == model.Span(start: 9, end: 15)
assert ambient_missing[0].message == "Module '\"vitest\"' has no exported member 'absent'."
let ambient_default = ambient_check("import value from 'vitest';\n")
assert ambient_default.len() == 1 and ambient_default[0].code == "TS1192" and ambient_default[0].span == model.Span(start: 7, end: 12)
let ambient_unresolved = ambient_check("import { value } from 'absent';\n")
assert ambient_unresolved.len() == 1 and ambient_unresolved[0].code == "TS2307" and ambient_unresolved[0].span == model.Span(start: 0, end: 31)
assert ambient_check("import { Item, Handler } from 'typed';\n", ambient_typed_stubs).is_empty()
assert ambient_check("import { Box } from 'cls';\n", ambient_box_stubs).is_empty()
let ambient_split = check_compile({"main.ts": "import { first, second } from 'split';\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": "declare module 'split' {\n  export const first: number\n}\n", "stubs.d.ts": "declare module 'split' {\n  export const second: string\n}\n"}, .Check)
assert ambient_split.diagnostics.is_empty()
let ambient_enum = ambient_check("import { Kind } from 'bad';\n", "declare module 'bad' {\n  export enum Kind { A }\n}\n")
assert ambient_enum.len() == 1 and ambient_enum[0].category == .Unsupported and ambient_enum[0].message == "Unsupported ambient module export"
assert ambient_enum[0].file == model.FileId(2) and ambient_enum[0].span == model.Span(start: 25, end: 47)
let ambient_unknown = ambient_check("import { f } from 'm';\n", "declare module 'm' {\n  export function f(x: Missing): void\n}\n")
assert ambient_unknown.len() == 1 and ambient_unknown[0].category == .Unsupported
assert ambient_unknown[0].message == "Unsupported ambient module: named type reference 'Missing'"
assert ambient_unknown[0].file == model.FileId(2) and ambient_unknown[0].span == model.Span(start: 39, end: 58)
let ambient_ctor = ambient_check("import { Made } from 'cls';\n", "declare module 'cls' {\n  export class Made { constructor(x: number) }\n}\n")
assert ambient_ctor.len() == 1 and ambient_ctor[0].category == .Unsupported and ambient_ctor[0].message == "Unsupported ambient module export"
assert ambient_ctor[0].span == model.Span(start: 32, end: 69)
let ambient_call = ambient_check("import { expect } from 'vitest';\nconst value: number = expect(1);\n")
assert ambient_call.len() == 1 and ambient_call[0].category == .Unsupported and ambient_call[0].message == "Unsupported call to imported function"
assert ambient_call[0].span == model.Span(start: 33, end: 65)
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {});\n").is_empty()
let ambient_statement = ambient_check("import { test } from 'vitest';\nwhile (true) { break; }\n")
assert ambient_statement.len() == 1 and ambient_statement[0].message == "Unsupported statement in entry module"
assert ambient_statement[0].span == model.Span(start: 31, end: 54)
# An entry expression statement calling an imported ambient callable checks type arguments, arity and argument types against its call signature at the tsc positions.
assert ambient_check("import { describe } from 'vitest';\ndescribe('a', () => {});\n").is_empty()
let ambient_call_arity = ambient_check("import { test } from 'vitest';\ntest('name');\n")
assert ambient_call_arity.len() == 1 and ambient_call_arity[0].code == "TS2554" and ambient_call_arity[0].message == "Expected 2 arguments, but got 1."
assert ambient_call_arity[0].span == model.Span(start: 31, end: 35)
let ambient_call_extra = ambient_check("import { test } from 'vitest';\ntest('name', () => {}, 1);\n")
assert ambient_call_extra.len() == 1 and ambient_call_extra[0].code == "TS2554" and ambient_call_extra[0].message == "Expected 2 arguments, but got 3."
assert ambient_call_extra[0].span == model.Span(start: 54, end: 55)
let ambient_call_name = ambient_check("import { test } from 'vitest';\ntest(1, () => {});\n")
assert ambient_call_name.len() == 1 and ambient_call_name[0].code == "TS2345"
assert ambient_call_name[0].message == "Argument of type 'number' is not assignable to parameter of type 'string'."
assert ambient_call_name[0].span == model.Span(start: 36, end: 37)
let ambient_call_fn = ambient_check("import { test } from 'vitest';\ntest('name', 1);\n")
assert ambient_call_fn.len() == 1 and ambient_call_fn[0].code == "TS2345"
assert ambient_call_fn[0].message == "Argument of type 'number' is not assignable to parameter of type '() => void | Promise<void>'."
assert ambient_call_fn[0].span == model.Span(start: 44, end: 45)
let ambient_call_types = ambient_check("import { test } from 'vitest';\ntest<{a: number}>('name', () => {});\n")
assert ambient_call_types.len() == 1 and ambient_call_types[0].code == "TS2558" and ambient_call_types[0].message == "Expected 0 type arguments, but got 1."
assert ambient_call_types[0].span == model.Span(start: 36, end: 47)
# A callable object export resolves both its call signature and named method members, and reports TS2339 for a missing member with the declared object type.
assert ambient_check("import { test } from 'vitest';\ntest.todo('name', () => {});\n").is_empty()
let ambient_member_arity = ambient_check("import { test } from 'vitest';\ntest.todo('name');\n")
assert ambient_member_arity.len() == 1 and ambient_member_arity[0].code == "TS2554" and ambient_member_arity[0].message == "Expected 2 arguments, but got 1."
assert ambient_member_arity[0].span == model.Span(start: 36, end: 40)
assert ambient_check("import { expect } from 'vitest';\nexpect.fail('x');\n").is_empty()
let ambient_fail_arg = ambient_check("import { expect } from 'vitest';\nexpect.fail(1);\n")
assert ambient_fail_arg.len() == 1 and ambient_fail_arg[0].code == "TS2345" and ambient_fail_arg[0].message == "Argument of type 'number' is not assignable to parameter of type 'string'."
assert ambient_fail_arg[0].span == model.Span(start: 45, end: 46)
let ambient_missing_member = ambient_check("import { test } from 'vitest';\ntest.missing;\n")
assert ambient_missing_member.len() == 1 and ambient_missing_member[0].code == "TS2339"
assert ambient_missing_member[0].message == "Property 'missing' does not exist on type '{ (name: string, fn: () => void | Promise<void>): void; todo(name: string, fn: () => void | Promise<void>): void; }'."
assert ambient_missing_member[0].span == model.Span(start: 36, end: 43)
# A chain through an ambient callable whose result is any stays unchecked; an arrow body passed to an ambient callable checks its statements.
assert ambient_check("import { expect } from 'vitest';\nexpect(1).toBe(1);\n").is_empty()
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const target = { method() {} };\n  target.method();\n});\n").is_empty()
let ambient_body_member = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const target = { method() {} };\n  target.missing();\n});\n")
assert ambient_body_member.len() == 1 and ambient_body_member[0].code == "TS2339" and ambient_body_member[0].message == "Property 'missing' does not exist on type '{ method: () => void; }'."
assert ambient_body_member[0].span == model.Span(start: 95, end: 102)
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  let count = 1;\n  count = 2;\n});\n").is_empty()
let ambient_body_reassign = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  let count = 1;\n  count = 'x';\n});\n")
assert ambient_body_reassign.len() == 1 and ambient_body_reassign[0].code == "TS2322" and ambient_body_reassign[0].message == "Type 'string' is not assignable to type 'number'."
assert ambient_body_reassign[0].span == model.Span(start: 71, end: 76)
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const value: number = 1;\n});\n").is_empty()
let ambient_body_declare = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const value: number = 'x';\n});\n")
assert ambient_body_declare.len() == 1 and ambient_body_declare[0].code == "TS2322" and ambient_body_declare[0].message == "Type 'string' is not assignable to type 'number'."
assert ambient_body_declare[0].span == model.Span(start: 60, end: 65)
# Entry calls to overloaded library functions resolve the overload set: type arguments are inferred from the argument types, constraints over mapped and utility aliases (`Methods<Required<T>>`, `Getters<Required<T>>`) are evaluated, the conditional `infer` result type is substituted, and an inapplicable call reports tsc's arity or overload diagnostic. Expected diagnostics and positions match Microsoft tsc 7.1.2.
pure overload_diags(body: Str) -> List[model.Diagnostic] {
  program.compile({"main.ts": "import { test } from 'vitest';\nimport { spyOn } from './m';\ntest('a', () => {\n" + body + "\n});\n", "m.ts": overload_library, "tsconfig.json": union_tsconfig, "ambient.d.ts": "", "stubs.d.ts": ambient_stubs}, .Check).diagnostics
}
pure spy_result_diags(body: Str) -> List[model.Diagnostic] {
  program.compile({"main.ts": "import { test } from 'vitest';\nimport { spy } from './m';\ntest('a', () => {\n" + body + "\n});\n", "m.ts": spy_result_library, "tsconfig.json": union_tsconfig, "ambient.d.ts": "", "stubs.d.ts": ambient_stubs}, .Check).diagnostics
}
pure library_diags(entry_text: Str, library_text: Str) -> List[model.Diagnostic] {
  check_compile({"main.ts": entry_text, "m.ts": library_text, "tsconfig.json": union_tsconfig, "ambient.d.ts": "", "stubs.d.ts": ambient_stubs}, .Check).diagnostics
}
assert overload_diags("  const target = { method() {} };\n  const fn = spyOn(target, 'method');\n  fn.called;").is_empty()
let entry_overload_missing = overload_diags("  const target = { method() {} };\n  const fn = spyOn(target, 'method');\n  fn.missing;")
assert entry_overload_missing.len() == 1 and entry_overload_missing[0].code == "TS2339"
assert entry_overload_missing[0].message == "Property 'missing' does not exist on type 'SpyResult<[], void>'."
assert entry_overload_missing[0].span == model.Span(start: 155, end: 162)
let overload_arity_one = overload_diags("  spyOn(0);")
assert overload_arity_one.len() == 1 and overload_arity_one[0].code == "TS2554" and overload_arity_one[0].message == "Expected 2-3 arguments, but got 1."
assert overload_arity_one[0].span == model.Span(start: 80, end: 85)
let overload_arity_zero = overload_diags("  spyOn();")
assert overload_arity_zero.len() == 1 and overload_arity_zero[0].code == "TS2554" and overload_arity_zero[0].message == "Expected 2-3 arguments, but got 0."
assert overload_arity_zero[0].span == model.Span(start: 80, end: 85)
let overload_none = overload_diags("  spyOn({}, 'test');")
assert overload_none.len() == 1 and overload_none[0].code == "TS2769" and overload_none[0].message == "No overload matches this call."
assert overload_none[0].span == model.Span(start: 90, end: 96)
let overload_getter = overload_diags("  const o = { count: 1 };\n  const g = spyOn(o, { getter: 'count' });\n  g.missing;")
assert overload_getter.len() == 1 and overload_getter[0].code == "TS2339" and overload_getter[0].message == "Property 'missing' does not exist on type 'SpyResult<[], number>'."
assert overload_getter[0].span == model.Span(start: 151, end: 158)
let overload_setter = overload_diags("  const o = { count: 1 };\n  const s = spyOn(o, { setter: 'count' });\n  s.missing;")
assert overload_setter.len() == 1 and overload_setter[0].code == "TS2339" and overload_setter[0].message == "Property 'missing' does not exist on type 'SpyResult<[number], void>'."
assert overload_setter[0].span == model.Span(start: 151, end: 158)
let overload_method_member = overload_diags("  const target = { method() {} };\n  target.method.missing;")
assert overload_method_member.len() == 1 and overload_method_member[0].code == "TS2339" and overload_method_member[0].message == "Property 'missing' does not exist on type '() => void'."
assert overload_method_member[0].span == model.Span(start: 128, end: 135)
let overload_method_arg = overload_diags("  const o = { method(arg: string) {} };\n  o.method('a');\n  o.method(1);")
assert overload_method_arg.len() == 1 and overload_method_arg[0].code == "TS2345" and overload_method_arg[0].message == "Argument of type 'number' is not assignable to parameter of type 'string'."
assert overload_method_arg[0].span == model.Span(start: 146, end: 147)
# A named argument in a single-signature library call checks its type against the parameter, and an overload set resolves through a star re-export with the module's type models.
var overload_reexported: Map[Str] = {"main.ts": "import { test } from 'vitest';\nimport { spyOn } from './b';\ntest('a', () => {\n  const target = { method() {} };\n  const fn = spyOn(target, 'method');\n  fn.called;\n});\n", "b.ts": "export * from './a';\n", "a.ts": overload_library, "tsconfig.json": union_tsconfig, "ambient.d.ts": "", "stubs.d.ts": ambient_stubs}
assert program.compile(overload_reexported, .Check).diagnostics.is_empty()
# A top-level arrow handler is callable inside a test body: its argument type checks against the handler's parameter, while a returned handler from an arrow factory accepts its argument and flows through expect.
let handler_call_ok = ambient_check("import { test, expect } from 'vitest';\nconst factory = (type: string) => (result: any) => [type, result];\nconst ok = factory('ok');\ntest('name', () => {\n  expect(ok('a!')).toEqual(['ok', 'a!']);\n});\n")
assert handler_call_ok.is_empty()
let handler_call_bad = ambient_check("import { test } from 'vitest';\nconst double = (x: number) => x;\ntest('name', () => {\n  double('x');\n});\n")
assert handler_call_bad.len() == 1 and handler_call_bad[0].code == "TS2345" and handler_call_bad[0].message == "Argument of type 'string' is not assignable to parameter of type 'number'."
assert handler_call_bad[0].span == model.Span(start: 94, end: 97)
# A constructed standard error object carries its string `name`, `message` and `stack` members; its message argument checks as an optional string, and constructing another global class stays unsupported.
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  let err = new Error('test');\n  const message: string = err.message;\n});\n").is_empty()
let error_member = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  let err = new Error('test');\n  err.missing;\n});\n")
assert error_member.len() == 1 and error_member[0].code == "TS2339"
assert error_member[0].message == "Property 'missing' does not exist on type '{ name: string; message: string; stack: string; }'."
assert error_member[0].span == model.Span(start: 89, end: 96)
let promise_constructor_argument = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  let err = new Promise(1);\n});\n")
assert promise_constructor_argument.len() == 1 and promise_constructor_argument[0].code == "TS2345"
assert promise_constructor_argument[0].message == "Argument of type 'number' is not assignable to parameter of type '(resolve: (value: unknown) => void, reject: (reason?: any) => void) => void'."
assert promise_constructor_argument[0].span == model.Span(start: 76, end: 77)
# Object literal getters and setters infer the property type from the getter's returned expression, or from the setter's parameter when there is no getter; object literal methods infer their result from their body. Arrays model `push`, numeric operators yield numbers and `undefined` reads as the undefined type. Expected diagnostics and positions match Microsoft tsc 7.1.2.
let getter_infer = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const obj = { get apples() { return 1 } };\n  const x: string = obj.apples;\n});\n")
assert getter_infer.len() == 1 and getter_infer[0].code == "TS2322" and getter_infer[0].message == "Type 'number' is not assignable to type 'string'."
assert getter_infer[0].span == model.Span(start: 105, end: 106)
let getter_increment = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  let count = 0;\n  const obj = { get apples() { return ++count } };\n  const x: string = obj.apples;\n});\n")
assert getter_increment.len() == 1 and getter_increment[0].code == "TS2322" and getter_increment[0].message == "Type 'number' is not assignable to type 'string'."
assert getter_increment[0].span == model.Span(start: 128, end: 129)
let getter_push = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  let calls: string[] = [];\n  let count = 0;\n  const obj = { get apples() { calls.push('called'); return ++count } };\n  const x: string = obj.apples;\n});\n")
assert getter_push.len() == 1 and getter_push[0].code == "TS2322" and getter_push[0].message == "Type 'number' is not assignable to type 'string'."
assert getter_push[0].span == model.Span(start: 178, end: 179)
let method_infer = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const obj = { method(arg: string) { return arg + '!' } };\n  const y: number = obj.method('a');\n});\n")
assert method_infer.len() == 1 and method_infer[0].code == "TS2322" and method_infer[0].message == "Type 'string' is not assignable to type 'number'."
assert method_infer[0].span == model.Span(start: 120, end: 121)
let setter_only = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const obj = { set apples(v: number) {} };\n  const z: string = obj.apples;\n});\n")
assert setter_only.len() == 1 and setter_only[0].code == "TS2322" and setter_only[0].message == "Type 'number' is not assignable to type 'string'."
assert setter_only[0].span == model.Span(start: 104, end: 105)
let accessor_pair = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const obj = { get apples() { return 0 }, set apples(v: number) {} };\n  const z: string = obj.apples;\n});\n")
assert accessor_pair.len() == 1 and accessor_pair[0].code == "TS2322" and accessor_pair[0].message == "Type 'number' is not assignable to type 'string'."
assert accessor_pair[0].span == model.Span(start: 131, end: 132)
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const obj = { get apples() { return 1 }, set apples(v: number) {} };\n  const x: number = obj.apples;\n});\n").is_empty()
let array_push_bad = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const calls: string[] = [];\n  calls.push(1);\n});\n")
assert array_push_bad.len() == 1 and array_push_bad[0].code == "TS2345" and array_push_bad[0].message == "Argument of type 'number' is not assignable to parameter of type 'string'."
assert array_push_bad[0].span == model.Span(start: 95, end: 96)
let array_push_result = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const calls: string[] = [];\n  const n: string = calls.push('a');\n});\n")
assert array_push_result.len() == 1 and array_push_result[0].code == "TS2322" and array_push_result[0].message == "Type 'number' is not assignable to type 'string'."
assert array_push_result[0].span == model.Span(start: 90, end: 91)
let method_member = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const obj = { method() { return 1 } };\n  obj.method.missing;\n});\n")
assert method_member.len() == 1 and method_member[0].code == "TS2339" and method_member[0].message == "Property 'missing' does not exist on type '() => number'."
assert method_member[0].span == model.Span(start: 106, end: 113)
let getter_member = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const obj = { get apples() { return 1 } };\n  obj.apples.missing;\n});\n")
assert getter_member.len() == 1 and getter_member[0].code == "TS2339" and getter_member[0].message == "Property 'missing' does not exist on type 'number'."
assert getter_member[0].span == model.Span(start: 110, end: 117)
# A declaration whose initializer call has no applicable overload reports the call's diagnostic instead of an unsupported declaration.
let declaration_overload = overload_diags("  const fn = spyOn(0);")
assert declaration_overload.len() == 1 and declaration_overload[0].code == "TS2554" and declaration_overload[0].message == "Expected 2-3 arguments, but got 1."
assert declaration_overload[0].span == model.Span(start: 91, end: 96)
# A method whose result is `this` chains as the receiver's interface instance, and a local holding an interface with a call signature is callable with its parameters (a tuple-typed rest parameter expands into the tuple's elements). Expected diagnostics and positions match Microsoft tsc 7.1.2.
assert spy_result_diags("  const a = spy();\n  a.called;").is_empty()
assert spy_result_diags("  const a = spy();\n  a.willCall(() => {}).called;").is_empty()
assert spy_result_diags("  const a = spy();\n  a(1, 'x');").is_empty()
assert spy_result_diags("  const f = spy((n: number): string => '');\n  f.called;").is_empty()
let chained_missing = spy_result_diags("  const a = spy();\n  a.willCall(() => {}).missing;")
assert chained_missing.len() == 1 and chained_missing[0].code == "TS2339" and chained_missing[0].message == "Property 'missing' does not exist on type 'SpyResult<any[], unknown>'."
assert chained_missing[0].span == model.Span(start: 118, end: 125)
let chained_local = spy_result_diags("  const a = spy();\n  const b = a.nextResult(1);\n  b.missing;")
assert chained_local.len() == 1 and chained_local[0].code == "TS2339" and chained_local[0].message == "Property 'missing' does not exist on type 'SpyResult<any[], unknown>'."
assert chained_local[0].span == model.Span(start: 128, end: 135)
let instance_missing = spy_result_diags("  const a = spy();\n  a.missing;")
assert instance_missing.len() == 1 and instance_missing[0].code == "TS2339" and instance_missing[0].message == "Property 'missing' does not exist on type 'SpyResult<any[], unknown>'."
assert instance_missing[0].span == model.Span(start: 99, end: 106)
let instance_call_arg = spy_result_diags("  const f = spy((n: number): string => '');\n  f('x');")
assert instance_call_arg.len() == 1 and instance_call_arg[0].code == "TS2345" and instance_call_arg[0].message == "Argument of type 'string' is not assignable to parameter of type 'number'."
assert instance_call_arg[0].span == model.Span(start: 124, end: 127)
let instance_call_result = spy_result_diags("  const f = spy((n: number): string => '');\n  const s: number = f(1);")
assert instance_call_result.len() == 1 and instance_call_result[0].code == "TS2322" and instance_call_result[0].message == "Type 'string' is not assignable to type 'number'."
assert instance_call_result[0].span == model.Span(start: 128, end: 129)
let instance_call_zero = spy_result_diags("  const f = spy((n: number): string => '');\n  f();")
assert instance_call_zero.len() == 1 and instance_call_zero[0].code == "TS2554" and instance_call_zero[0].message == "Expected 1 arguments, but got 0."
assert instance_call_zero[0].span == model.Span(start: 122, end: 123)
let instance_call_extra = spy_result_diags("  const f = spy((n: number): string => '');\n  f(1, 2);")
assert instance_call_extra.len() == 1 and instance_call_extra[0].code == "TS2554" and instance_call_extra[0].message == "Expected 1 arguments, but got 2."
assert instance_call_extra[0].span == model.Span(start: 127, end: 128)
# Global values resolve through the declaration environment: the modeled `Object` constructor carries its static members (`create` returns any, `setPrototypeOf` and `getOwnPropertyDescriptor` take any and an object-or-null prototype plus a property key), a global value the checker does not model reports as unsupported, and an overload call whose type argument is inferred as `any` satisfies its constraints with the conditional result bound to unknown. Expected diagnostics and positions match Microsoft tsc 7.1.2.
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const obj = Object.create(null);\n  obj.missing;\n});\n").is_empty()
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const obj = Object.create(null);\n  Object.setPrototypeOf(obj, {\n    method() {\n      return '123'\n    },\n  });\n});\n").is_empty()
assert ambient_check("import { test, expect } from 'vitest';\ntest('name', () => {\n  const obj = Object.create(null);\n  const descriptor = Object.getOwnPropertyDescriptor(obj, 'method');\n  expect(descriptor).toBeUndefined();\n});\n").is_empty()
let object_create_bad = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const obj = Object.create(1);\n});\n")
assert object_create_bad.len() == 1 and object_create_bad[0].code == "TS2345"
assert object_create_bad[0].message == "Argument of type 'number' is not assignable to parameter of type 'object | null'."
assert object_create_bad[0].span == model.Span(start: 80, end: 81)
let object_global_unsupported = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const s = JSON();\n});\n")
assert object_global_unsupported.len() == 1 and object_global_unsupported[0].category == .Unsupported and object_global_unsupported[0].message == "Unsupported global value 'JSON'"
assert object_global_unsupported[0].span == model.Span(start: 64, end: 68)
assert library_diags("import { test } from 'vitest';\nimport { spyOn } from './m';\ntest('name', () => {\n  const obj = Object.create(null);\n  const fn = spyOn(obj, 'method');\n  fn.called;\n});\n", overload_library).is_empty()
let overload_any_missing = library_diags("import { test } from 'vitest';\nimport { spyOn } from './m';\ntest('name', () => {\n  const obj = Object.create(null);\n  const fn = spyOn(obj, 'method');\n  fn.missing;\n});\n", overload_library)
assert overload_any_missing.len() == 1 and overload_any_missing[0].code == "TS2339"
assert overload_any_missing[0].message == "Property 'missing' does not exist on type 'SpyResult<unknown[], unknown>'."
assert overload_any_missing[0].span == model.Span(start: 156, end: 163)
# An `as` assertion keeps the asserted type when the expression's type and the asserted type are comparable in either direction, and reports an unsupported expression otherwise; inside an object literal accessor or method, `this` is the members built so far. Expected diagnostics and positions match Microsoft tsc 7.1.2.
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const a = 1 as number;\n  const b: number = a;\n});\n").is_empty()
let assertion_type = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const value = { num: 3 } as { num: number };\n  const x: string = value.num;\n});\n")
assert assertion_type.len() == 1 and assertion_type[0].code == "TS2322" and assertion_type[0].message == "Type 'number' is not assignable to type 'string'."
assert assertion_type[0].span == model.Span(start: 107, end: 108)
let assertion_literal = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const b = 1 as string;\n});\n")
assert assertion_literal.len() == 1 and assertion_literal[0].category == .Unsupported and assertion_literal[0].message == "entry expression"
assert assertion_literal[0].span == model.Span(start: 60, end: 80)
let assertion_objects = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const value = { num: 3 } as { num: string };\n});\n")
assert assertion_objects.len() == 1 and assertion_objects[0].category == .Unsupported and assertion_objects[0].message == "entry expression"
assert assertion_objects[0].span == model.Span(start: 60, end: 102)
let this_getter = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const obj = { num: 3, get count() { return this.num + 1 } };\n  const x: string = obj.count;\n});\n")
assert this_getter.len() == 1 and this_getter[0].code == "TS2322" and this_getter[0].message == "Type 'number' is not assignable to type 'string'."
assert this_getter[0].span == model.Span(start: 123, end: 124)
let this_method = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const obj = { num: 3, method() { return this.num } };\n  const x: string = obj.method();\n});\n")
assert this_method.len() == 1 and this_method[0].code == "TS2322" and this_method[0].message == "Type 'number' is not assignable to type 'string'."
assert this_method[0].span == model.Span(start: 116, end: 117)
# A local class declaration in an entry body models its fields (widened initializers or written annotations), its methods and accessors with `this` bound to the instance, and its constructor's parameters; `new` on the class name checks arguments against the constructor and yields the instance type. Expected diagnostics and positions match Microsoft tsc 7.1.2.
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  class Test {\n    props = 0\n    method() {\n      return this.props\n    }\n  }\n  const t = new Test();\n  const n: number = t.method();\n  t.props = 2;\n  t.method();\n});\n").is_empty()
let class_method = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  class Test {\n    props = 0\n    method() {\n      return this.props\n    }\n  }\n  const t = new Test();\n  const x: string = t.method();\n});\n")
assert class_method.len() == 1 and class_method[0].code == "TS2322" and class_method[0].message == "Type 'number' is not assignable to type 'string'."
assert class_method[0].span == model.Span(start: 162, end: 163)
let class_field_missing = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  class Test {\n    props = 0\n  }\n  const t = new Test();\n  t.props.missing;\n});\n")
assert class_field_missing.len() == 1 and class_field_missing[0].code == "TS2339" and class_field_missing[0].message == "Property 'missing' does not exist on type 'number'."
assert class_field_missing[0].span == model.Span(start: 119, end: 126)
let class_ctor_arity = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  class Test {\n    props = 0\n  }\n  const t = new Test(1);\n});\n")
assert class_ctor_arity.len() == 1 and class_ctor_arity[0].code == "TS2554" and class_ctor_arity[0].message == "Expected 0 arguments, but got 1."
assert class_ctor_arity[0].span == model.Span(start: 106, end: 107)
let class_ctor_arg = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  class A {\n    x: number\n    constructor(x: number) {\n      this.x = x\n    }\n  }\n  const a = new A('s');\n});\n")
assert class_ctor_arg.len() == 1 and class_ctor_arg[0].code == "TS2345" and class_ctor_arg[0].message == "Argument of type 'string' is not assignable to parameter of type 'number'."
assert class_ctor_arg[0].span == model.Span(start: 152, end: 155)
let class_ctor_field = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  class A {\n    x: number\n    constructor(x: number) {\n      this.x = x\n    }\n  }\n  const a = new A(1);\n  const y: string = a.x;\n});\n")
assert class_ctor_field.len() == 1 and class_ctor_field[0].code == "TS2322" and class_ctor_field[0].message == "Type 'number' is not assignable to type 'string'."
assert class_ctor_field[0].span == model.Span(start: 164, end: 165)
let class_getter_this = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  class Box {\n    value = 1\n    get doubled() {\n      return this.value * 2\n    }\n  }\n  const b = new Box();\n  const s: string = b.doubled;\n});\n")
assert class_getter_this.len() == 1 and class_getter_this[0].code == "TS2322" and class_getter_this[0].message == "Type 'number' is not assignable to type 'string'."
assert class_getter_this[0].span == model.Span(start: 169, end: 170)
let class_annotated_field = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  class A {\n    name: string = 'a'\n    count = 0\n  }\n  const a = new A();\n  const s: number = a.name;\n});\n")
assert class_annotated_field.len() == 1 and class_annotated_field[0].code == "TS2322" and class_annotated_field[0].message == "Type 'string' is not assignable to type 'number'."
assert class_annotated_field[0].span == model.Span(start: 134, end: 135)
# Async object literal methods yield Promise<R>; `await` unwraps a promise; indexed access types arrays, tuples and objects; a `!= null` assertion on a null literal is the never type; a local typed `any` is callable; and a conditional type matches a named generic pattern against a named generic value to bind `infer`. Expected diagnostics and positions match Microsoft tsc 7.1.2.
let async_method = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const obj = { async method() { return 1 } };\n  const r = obj.method();\n  const x: string = r;\n});\n")
assert async_method.len() == 1 and async_method[0].code == "TS2322" and async_method[0].message == "Type 'Promise<number>' is not assignable to type 'string'."
assert async_method[0].span == model.Span(start: 133, end: 134)
let awaited_method = ambient_check("import { test } from 'vitest';\ntest('name', async () => {\n  const obj = { async method() { return 1 } };\n  const n: string = await obj.method();\n});\n")
assert awaited_method.len() == 1 and awaited_method[0].code == "TS2322" and awaited_method[0].message == "Type 'number' is not assignable to type 'string'."
assert awaited_method[0].span == model.Span(start: 113, end: 114)
let index_array = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const arr: number[] = [1];\n  const s: string = arr[0];\n});\n")
assert index_array.len() == 1 and index_array[0].code == "TS2322" and index_array[0].message == "Type 'number' is not assignable to type 'string'."
assert index_array[0].span == model.Span(start: 89, end: 90)
let index_object = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const o = { a: 'x' };\n  const n: number = o['a'];\n});\n")
assert index_object.len() == 1 and index_object[0].code == "TS2322" and index_object[0].message == "Type 'string' is not assignable to type 'number'."
assert index_object[0].span == model.Span(start: 84, end: 85)
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  let f: any;\n  f(1);\n});\n").is_empty()
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  let g: () => void = null!;\n  g();\n});\n").is_empty()
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const p = new Promise<number>((resolve) => resolve());\n});\n").is_empty()
let awaited_promise = ambient_check("import { test } from 'vitest';\ntest('name', async () => {\n  const p = new Promise<number>((resolve) => 1);\n  const x: string = await p;\n});\n")
assert awaited_promise.len() == 1 and awaited_promise[0].code == "TS2322" and awaited_promise[0].message == "Type 'number' is not assignable to type 'string'."
assert awaited_promise[0].span == model.Span(start: 115, end: 116)
assert library_diags("import { test } from 'vitest';\nimport { wrap, unwrap } from './m';\ntest('name', () => {\n  const n: number = unwrap(wrap(1));\n});\n", promise_pattern_library).is_empty()
let promise_pattern = library_diags("import { test } from 'vitest';\nimport { wrap, unwrap } from './m';\ntest('name', () => {\n  const n: string = unwrap(wrap(1));\n});\n", promise_pattern_library)
assert promise_pattern.len() == 1 and promise_pattern[0].code == "TS2322" and promise_pattern[0].message == "Type 'number' is not assignable to type 'string'."
assert promise_pattern[0].span == model.Span(start: 96, end: 97)
# Entry bodies model try/catch with a catch binding typed any and built-in error annotations resolved to the error instance shape; function declarations and arrows infer their result from returned expressions and expose `name`, `length`, `bind`, `call`, `apply` and `toString`; a local `symbol` value comes from the `Symbol` global accepting a string or number description; object literals with computed keys are opaque; constructing a plain function, a callable instance or an imported ambient class yields any; and a callable interface instance used as a value carries its call signature. Expected diagnostics and positions match Microsoft tsc 7.1.2.
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  let n = 0;\n  try {\n    n = 1\n  } catch (e) {\n    n = 2\n  }\n});\n").is_empty()
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  try {\n    throw new Error('x')\n  } catch (err) {\n    const s: number = err.anything\n  }\n});\n").is_empty()
let error_annotated = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  let e: Error = new Error('x');\n  const n: number = e.message;\n});\n")
assert error_annotated.len() == 1 and error_annotated[0].code == "TS2322" and error_annotated[0].message == "Type 'string' is not assignable to type 'number'."
assert error_annotated[0].span == model.Span(start: 93, end: 94)
let local_function = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  function add(a: number, b: number) {\n    return a + b\n  }\n  const s: string = add(1, 2);\n});\n")
assert local_function.len() == 1 and local_function[0].code == "TS2322" and local_function[0].message == "Type 'number' is not assignable to type 'string'."
assert local_function[0].span == model.Span(start: 120, end: 121)
let local_function_arity = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  function add(a: number, b: number) {\n    return a + b\n  }\n  add(1);\n});\n")
assert local_function_arity.len() == 1 and local_function_arity[0].code == "TS2554" and local_function_arity[0].message == "Expected 2 arguments, but got 1."
assert local_function_arity[0].span == model.Span(start: 114, end: 117)
let constructed_function = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  function Names() {\n    this.array = []\n  }\n  const n = new Names();\n  n.array;\n});\n")
assert constructed_function.len() == 1 and constructed_function[0].code == "TS7009" and constructed_function[0].message == "'new' expression, whose target lacks a construct signature, implicitly has an 'any' type."
assert constructed_function[0].span == model.Span(start: 105, end: 124)
let constructed_instance = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  class C {}\n  const c = new C();\n  new c();\n});\n")
assert constructed_instance.len() == 1 and constructed_instance[0].code == "TS2351" and constructed_instance[0].message == "This expression is not constructable.\n  Type '{}' has no construct signatures."
assert constructed_instance[0].span == model.Span(start: 92, end: 93)
let arrow_result = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const f = (x: number) => x + 1;\n  const s: string = f(1);\n});\n")
assert arrow_result.len() == 1 and arrow_result[0].code == "TS2322" and arrow_result[0].message == "Type 'number' is not assignable to type 'string'."
assert arrow_result[0].span == model.Span(start: 94, end: 95)
let function_members = ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const f = (x: number) => x + 1;\n  const a: number = f.name;\n  const b: number = f.length;\n  f.missing;\n});\n")
assert function_members.len() == 2 and function_members[0].code == "TS2322" and function_members[0].message == "Type 'string' is not assignable to type 'number'."
assert function_members[0].span == model.Span(start: 94, end: 95)
assert function_members[1].code == "TS2339" and function_members[1].message == "Property 'missing' does not exist on type '(x: number) => number'."
assert function_members[1].span == model.Span(start: 148, end: 155)
assert ambient_check("import { test } from 'vitest';\ntest('name', () => {\n  const sym = Symbol();\n  const x: symbol = sym;\n  Symbol(1);\n});\n").is_empty()
assert ambient_check("import { test } from 'vitest';\nimport { Window } from 'happy-dom';\ntest('name', () => {\n  const w = new Window();\n  w.document.head.appendChild;\n});\n").is_empty()
assert library_diags("import { test } from 'vitest';\nimport { spyOn } from './m';\ntest('a', () => {\n  const sym = Symbol();\n  const obj = { [sym]: () => {} };\n  const spy = spyOn(obj, sym);\n  spy.called;\n});\n", overload_library).is_empty()
let computed_missing = library_diags("import { test } from 'vitest';\nimport { spyOn } from './m';\ntest('a', () => {\n  const sym = Symbol();\n  const obj = { [sym]: () => {} };\n  const spy = spyOn(obj, sym);\n  spy.missing;\n});\n", overload_library)
assert computed_missing.len() == 1 and computed_missing[0].code == "TS2339" and computed_missing[0].message == "Property 'missing' does not exist on type 'SpyResult<[], void>'."
assert computed_missing[0].span == model.Span(start: 174, end: 181)
let callable_instance_name = library_diags("import { test } from 'vitest';\nimport { spy } from './m';\ntest('a', () => {\n  const a = spy();\n  const s: number = a.name;\n  const n: number = a.length;\n});\n", callable_instance_library)
assert callable_instance_name.len() == 1 and callable_instance_name[0].code == "TS2322" and callable_instance_name[0].message == "Type 'string' is not assignable to type 'number'."
assert callable_instance_name[0].span == model.Span(start: 103, end: 104)
let ambient_printed = ambient_check("import { expect } from 'vitest';\nprint(expect);\n")
assert ambient_printed.len() == 1 and ambient_printed[0].message == "Unsupported print of imported value"
assert ambient_printed[0].span == model.Span(start: 33, end: 47)
let ambient_wrong_name = ambient_check("import { value } from 'missing';\n", "declare module 'm' { export const value: number }\n")
assert ambient_wrong_name.len() == 1 and ambient_wrong_name[0].code == "TS2307"
let ambient_mixed = check_compile({"main.ts": "import value from './m';\nimport { test } from 'vitest';\nconst total: number = value;\n", "m.ts": "export default 42;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": "", "stubs.d.ts": ambient_stubs}, .Check)
assert ambient_mixed.diagnostics.is_empty()
let promise_library = check_compile({"main.ts": "import value from './m';\nconst total: number = value;\n", "m.ts": "export type Later = Promise<void>;\nexport default 42;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check)
assert promise_library.diagnostics.is_empty()
let ambient_disk = fs.tempdir_in(p".work/tmp")?
ambient_disk.write(p"main.ts", "import { test, expect } from 'vitest';\n")
ambient_disk.write(p"tsconfig.json", union_tsconfig)
ambient_disk.write(p"ambient.d.ts", "declare function print(x: number): void;\n")
ambient_disk.write(p"stubs.d.ts", ambient_stubs)
let ambient_disk_path = ambient_disk.host_path()?
assert check_directory(ambient_disk_path, .Check)?.diagnostics.is_empty()
ambient_disk.close()


# Re-export linking: a linked module's export surface resolves through `export *` and named re-exports to the target module's bindings.
pure reexport_check(units: Map[Str]) -> List[model.Diagnostic] {
  var all: Map[Str] = units
  if "tsconfig.json" not in all { all["tsconfig.json"] = union_tsconfig }
  if "ambient.d.ts" not in all { all["ambient.d.ts"] = "" }
  check_compile(all, .Check).diagnostics
}
assert reexport_check({"main.ts": "import { x } from './b';\nconst n: number = x;\n", "b.ts": "export * from './a';\n", "a.ts": "export const x: number = 42;\n"}).is_empty()
let reexport_star_bad = reexport_check({"main.ts": "import { x } from './b';\nconst s: string = x;\n", "b.ts": "export * from './a';\n", "a.ts": "export const x: number = 42;\n"})
assert reexport_star_bad.len() == 1 and reexport_star_bad[0].code == "TS2322" and reexport_star_bad[0].file == model.FileId(0)
assert reexport_star_bad[0].span == model.Span(start: 31, end: 32)
assert reexport_star_bad[0].message == "Type 'number' is not assignable to type 'string'."
assert reexport_check({"main.ts": "import { y } from './b';\nconst n: number = y;\n", "b.ts": "export { x as y } from './a';\n", "a.ts": "export const x: number = 42;\n"}).is_empty()
let reexport_missing = reexport_check({"main.ts": "import { x } from './b';\nconst n: number = x;\n", "b.ts": "export { x } from './a';\nexport { z as y } from './a';\n", "a.ts": "export const x: number = 42;\n"})
assert reexport_missing.len() == 1 and reexport_missing[0].code == "TS2305" and reexport_missing[0].file == model.FileId(1)
assert reexport_missing[0].span == model.Span(start: 34, end: 35)
assert reexport_missing[0].message == "Module '\"./a\"' has no exported member 'z'."
let reexport_missing_used = reexport_check({"main.ts": "import { y } from './b';\nconst n: number = y;\n", "b.ts": "export { z as y } from './a';\n", "a.ts": "export const x: number = 42;\n"})
assert reexport_missing_used.len() == 2
assert reexport_missing_used[0].file == model.FileId(1) and reexport_missing_used[0].span == model.Span(start: 9, end: 10)
assert reexport_missing_used[0].code == "TS2305" and reexport_missing_used[0].message == "Module '\"./a\"' has no exported member 'z'."
assert reexport_missing_used[1].file == model.FileId(0) and reexport_missing_used[1].span == model.Span(start: 9, end: 10)
assert reexport_missing_used[1].code == "TS2305" and reexport_missing_used[1].message == "Module '\"./b\"' has no exported member 'y'."
let reexport_default_excluded = reexport_check({"main.ts": "import value from './b';\n", "b.ts": "export * from './a';\n", "a.ts": "export default 42;\nexport const x: number = 1;\n"})
assert reexport_default_excluded.len() == 1 and reexport_default_excluded[0].code == "TS1192" and reexport_default_excluded[0].span == model.Span(start: 7, end: 12)
assert reexport_default_excluded[0].message == "Module '\"./b\"' has no default export."
assert reexport_check({"main.ts": "import value from './b';\nconst n: number = value;\n", "b.ts": "export { default } from './a';\n", "a.ts": "export default 42;\n"}).is_empty()
assert reexport_check({"main.ts": "import f from './b';\nconst n = f(1);\n", "b.ts": "export { default } from './a';\n", "a.ts": "export default function f(x: number): number { return x; }\n"}).is_empty()
let reexport_default_call_bad = reexport_check({"main.ts": "import f from './b';\nconst n = f('x');\n", "b.ts": "export { default } from './a';\n", "a.ts": "export default function f(x: number): number { return x; }\n"})
assert reexport_default_call_bad.len() == 1 and reexport_default_call_bad[0].code == "TS2345" and reexport_default_call_bad[0].span == model.Span(start: 33, end: 36)
assert reexport_default_call_bad[0].message == "Argument of type 'string' is not assignable to parameter of type 'number'."
assert reexport_check({"main.ts": "import { Item } from './b';\nconst total: number = 1;\n", "b.ts": "export type { Item } from './a';\n", "a.ts": "export interface Item { value: string }\n"}).is_empty()
assert reexport_check({"main.ts": "import { Item } from './b';\nconst total: number = 1;\n", "b.ts": "export type * from './a';\n", "a.ts": "export interface Item { value: string }\nexport const x: number = 1;\n"}).is_empty()
assert reexport_check({"main.ts": "import { x } from './c';\nconst n: number = x;\n", "c.ts": "export * from './b';\n", "b.ts": "export * from './a';\n", "a.ts": "export const x: number = 1;\n"}).is_empty()
let reexport_chain_bad = reexport_check({"main.ts": "import { x } from './c';\nconst s: string = x;\n", "c.ts": "export * from './b';\n", "b.ts": "export * from './a';\n", "a.ts": "export const x: number = 1;\n"})
assert reexport_chain_bad.len() == 1 and reexport_chain_bad[0].code == "TS2322" and reexport_chain_bad[0].file == model.FileId(0) and reexport_chain_bad[0].span == model.Span(start: 31, end: 32)
assert reexport_check({"main.ts": "import { y } from './c';\nconst n: number = y;\n", "c.ts": "export * from './b';\n", "b.ts": "export { x as y } from './a';\n", "a.ts": "export const x: number = 1;\n"}).is_empty()
let reexport_ambiguous = reexport_check({"main.ts": "import { x } from './b';\nconst n: number = x;\n", "b.ts": "export * from './a';\nexport * from './c';\n", "a.ts": "export const x: number = 1;\n", "c.ts": "export const x: number = 2;\n"})
assert reexport_ambiguous.len() == 1 and reexport_ambiguous[0].code == "TS2308" and reexport_ambiguous[0].file == model.FileId(1)
assert reexport_ambiguous[0].span == model.Span(start: 21, end: 41)
assert reexport_ambiguous[0].message == "Module \"./a\" has already exported a member named 'x'. Consider explicitly re-exporting to resolve the ambiguity."
let reexport_local_wins = reexport_check({"main.ts": "import { x } from './b';\nconst n: number = x;\n", "b.ts": "export * from './a';\nexport const x: string = 'local';\n", "a.ts": "export const x: number = 1;\n"})
assert reexport_local_wins.len() == 1 and reexport_local_wins[0].code == "TS2322" and reexport_local_wins[0].span == model.Span(start: 31, end: 32)
assert reexport_local_wins[0].message == "Type 'string' is not assignable to type 'number'."
let reexport_cycle = reexport_check({"main.ts": "import { x } from './a';\nconst n: number = x;\n", "a.ts": "export * from './b';\nexport const x: number = 1;\n", "b.ts": "export * from './a';\n"})
assert reexport_cycle.len() == 1 and reexport_cycle[0].category == .Unsupported and reexport_cycle[0].file == model.FileId(2)
assert reexport_cycle[0].span == model.Span(start: 0, end: 20) and reexport_cycle[0].message == "Re-export cycle"
let reexport_aliased = reexport_check({"main.ts": "import { x } from './b';\nconst n: number = x;\n", "b.ts": "export * as ns from './a';\n", "a.ts": "export const x: number = 1;\n"})
assert reexport_aliased.len() == 1 and reexport_aliased[0].category == .Unsupported and reexport_aliased[0].file == model.FileId(1)
assert reexport_aliased[0].span == model.Span(start: 0, end: 26) and reexport_aliased[0].message == "Aliased star re-export is unsupported"
let reexport_duplicate = reexport_check({"main.ts": "import { y } from './b';\nconst n: number = y;\n", "b.ts": "export { x as y } from './a';\nexport { x as y } from './a';\n", "a.ts": "export const x: number = 1;\n"})
assert reexport_duplicate.len() == 1 and reexport_duplicate[0].category == .Unsupported and reexport_duplicate[0].file == model.FileId(1)
assert reexport_duplicate[0].span == model.Span(start: 30, end: 59) and reexport_duplicate[0].message == "Duplicate export"
let reexport_duplicate_local = reexport_check({"main.ts": "import { y } from './b';\nconst n: number = y;\n", "b.ts": "export const y: number = 3;\nexport { x as y } from './a';\n", "a.ts": "export const x: number = 1;\n"})
assert reexport_duplicate_local.len() == 1 and reexport_duplicate_local[0].category == .Unsupported and reexport_duplicate_local[0].span == model.Span(start: 28, end: 57)
assert reexport_check({"main.ts": "import { x } from './b';\nconst n: number = x;\n", "b.ts": "export * from './a';\n", "a.ts": "import { h } from './helper';\nconst q = 1;\ninterface Local { a: number }\nfunction localFn() {}\nexport const x: number = 1;\n", "helper.ts": "export function h() {}\n"}).is_empty()
let reexport_missing_target = reexport_check({"main.ts": "import { x } from './b';\n", "b.ts": "export * from './missing';\n"})
assert reexport_missing_target.len() == 1 and reexport_missing_target[0].code == "TS2307" and reexport_missing_target[0].file == model.FileId(1)
assert reexport_missing_target[0].span == model.Span(start: 0, end: 26)
assert reexport_missing_target[0].message == "Cannot find module './missing' or its corresponding type declarations."
let reexport_type_missing_target = reexport_check({"main.ts": "import { x } from './b';\n", "b.ts": "export type { x } from './missing';\n"})
assert reexport_type_missing_target.len() == 1 and reexport_type_missing_target[0].code == "TS2307" and reexport_type_missing_target[0].span == model.Span(start: 0, end: 35)
assert reexport_check({"main.ts": "import { y } from './b';\n", "b.ts": "export { test as y } from 'vitest';\n", "stubs.d.ts": "declare module 'vitest' {\n  export function test(name: string): void\n}\n"}).is_empty()
# An empty named import list (import {} from) loads its module without naming an export.
assert reexport_check({"main.ts": "import {} from './b';\nconst n: number = 1;\n", "b.ts": "export const x: number = 1;\n"}).is_empty()
assert reexport_check({"main.ts": "import type {} from './b';\nconst n: number = 1;\n", "b.ts": "export const x: number = 1;\n"}).is_empty()


# Exported variables in linked library modules: literals, function expressions, object and array literals and constructor calls validate their types and initializers, while unmodeled initializers report at the statement.
pure exported_variable_diags(library: Str) -> List[model.Diagnostic] {
  check_compile({"main.ts": "import { thing } from './m';\n", "m.ts": library + "export const thing: number = 1;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics
}
assert exported_variable_diags("export interface SpyImpl { restore(): void }\nexport let spies = new Set<SpyImpl>();\n").is_empty()
assert exported_variable_diags("export let x = new Map();\n").is_empty()
let constructed_missing = exported_variable_diags("export let spies = new Set<Missing>();\n")
assert constructed_missing.len() == 1 and constructed_missing[0].category == .Unsupported
assert constructed_missing[0].message == "Unsupported exported variable: named type reference 'Missing'"
assert constructed_missing[0].file == model.FileId(1) and constructed_missing[0].span == model.Span(start: 0, end: 38)
let constructed_arity = exported_variable_diags("export let x = new Map<number>();\n")
assert constructed_arity.len() == 1 and constructed_arity[0].message == "Unsupported exported variable: generic type reference 'Map'"
assert constructed_arity[0].span == model.Span(start: 0, end: 33)
let constructed_unknown = exported_variable_diags("export let x = new Thing();\n")
assert constructed_unknown.len() == 1 and constructed_unknown[0].message == "Unsupported exported variable: named type reference 'Thing'"
# Exported variables initialized by calls model as ambient values, with their callee and arguments checked.
assert exported_variable_diags("export const id = Symbol('x');\n").is_empty()
let call_initializer_missing = exported_variable_diags("export const id = missing();\n")
assert call_initializer_missing.len() == 1 and call_initializer_missing[0].message == "Unsupported exported variable: unknown value 'missing'"
assert call_initializer_missing[0].span == model.Span(start: 0, end: 28)
assert exported_variable_diags("export let f = (x: number): number => x;\n").is_empty()
assert exported_variable_diags("interface Facade { (x: number): number }\nexport let f: Facade = (x: number) => x;\n").is_empty()
let arrow_missing = exported_variable_diags("export let f = (x: Missing): number => x;\n")
assert arrow_missing.len() == 1 and arrow_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert arrow_missing[0].span == model.Span(start: 0, end: 41)
let arrow_value = exported_variable_diags("export let f = (x: number) => y;\n")
assert arrow_value.len() == 1 and arrow_value[0].message == "Unsupported exported function: unknown value 'y'"
assert arrow_value[0].span == model.Span(start: 0, end: 32)
let arrow_block = exported_variable_diags("export let f = (x: number) => { return y; };\n")
assert arrow_block.len() == 1 and arrow_block[0].message == "Unsupported exported function: unknown value 'y'"
let arrow_target = exported_variable_diags("export let f: Missing = (x: number) => x;\n")
assert arrow_target.len() == 1 and arrow_target[0].message == "Unsupported exported function: named type reference 'Missing'"
assert exported_variable_diags("export const o = { a: 1, b: 'x' };\n").is_empty()
let object_unknown = exported_variable_diags("export const o = { a: missing };\n")
assert object_unknown.len() == 1 and object_unknown[0].message == "Unsupported exported variable: unknown value 'missing'"
assert object_unknown[0].span == model.Span(start: 0, end: 32)
let shorthand_unknown = exported_variable_diags("export const o = { missing };\n")
assert shorthand_unknown.len() == 1 and shorthand_unknown[0].message == "Unsupported exported variable: unknown value 'missing'"
assert exported_variable_diags("export const s = 'x';\n").is_empty()
assert exported_variable_diags("export const t = `hi`;\n").is_empty()
assert exported_variable_diags("export const xs = [1, 2, 3];\n").is_empty()
assert exported_variable_diags("export const v = 1 as number;\n").is_empty()
assert exported_variable_diags("export const o = { a: 1 } as const;\n").is_empty()
assert exported_variable_diags("export const g = function (x: number): number { return x; };\n").is_empty()
let function_unknown = exported_variable_diags("export const g = function (x: Missing): number { return x; };\n")
assert function_unknown.len() == 1 and function_unknown[0].message == "Unsupported exported variable: named type reference 'Missing'"
assert function_unknown[0].span == model.Span(start: 0, end: 61)
assert exported_variable_diags("export const c = new Set<number>();\n").is_empty()
assert exported_variable_diags("export const S = Symbol.for('tinyspy:spy');\n").is_empty()
let member_call = exported_variable_diags("export const S = Object.freeze('x');\n")
assert member_call.len() == 1 and member_call[0].message == "Unsupported exported variable: member call 'Object.freeze'"
assert member_call[0].span == model.Span(start: 0, end: 36)
assert exported_variable_diags("export const a = 1, b = 'x';\n").is_empty()
let call_initializer = exported_variable_diags("export const v = helper(1);\n")
assert call_initializer.len() == 1 and call_initializer[0].message == "Unsupported exported variable: unknown value 'helper'"
assert exported_variable_diags("export const v: number = 1;\n").is_empty()
let annotated_missing = exported_variable_diags("export const v: Missing = 1;\n")
assert annotated_missing.len() == 1 and annotated_missing[0].message == "Unsupported exported variable: named type reference 'Missing'"
let number_export = check_compile({"main.ts": "import { n } from './m';\nconst total: number = n;\n", "m.ts": "export let n = 1;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics
assert number_export.is_empty()
let number_wrong = check_compile({"main.ts": "import { n } from './m';\nconst total: string = n;\n", "m.ts": "export let n = 1;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics
assert number_wrong.len() == 1 and number_wrong[0].code == "TS2322" and number_wrong[0].span == model.Span(start: 31, end: 36)
let symbol_export = check_compile({"main.ts": "import { S } from './m';\nconst s: symbol = S;\n", "m.ts": "export const S = Symbol.for('tinyspy:spy');\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics
assert symbol_export.is_empty()


# Exported functions, overloads and interface members in linked library modules: signatures and bodies validate over the module's types and values; overload sets combine into one callable export; derived interfaces resolve their bases.
pure exported_function_diags(library: Str) -> List[model.Diagnostic] {
  check_compile({"main.ts": "import { thing } from './m';\n", "m.ts": library + "export const thing: number = 1;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics
}
assert exported_function_diags("export function add(a: number, b: number): number { return a + b; }\n").is_empty()
assert exported_function_diags("export function f() { g(); function g() { return 1 } }\n").is_empty()
assert exported_function_diags("export function first<T>(xs: T[]): T { return xs[0]; }\n").is_empty()
let function_missing = exported_function_diags("export function f(x: Missing): number { return x; }\n")
assert function_missing.len() == 1 and function_missing[0].category == .Unsupported and function_missing[0].file == model.FileId(1)
assert function_missing[0].message == "Unsupported exported function: named type reference 'Missing'" and function_missing[0].span == model.Span(start: 0, end: 51)
let exported_function_unknown = exported_function_diags("export function f(x: number): number { return y; }\n")
assert exported_function_unknown.len() == 1 and exported_function_unknown[0].message == "Unsupported exported function: unknown value 'y'" and exported_function_unknown[0].span == model.Span(start: 0, end: 50)
assert exported_function_diags("export function f(x: number): void { while (true) {} }\n").is_empty()
let function_constraint = exported_function_diags("export function first<T extends Missing>(xs: T[]): T { return xs[0]; }\n")
assert function_constraint.len() == 1 and function_constraint[0].message == "Unsupported exported function: named type reference 'Missing'" and function_constraint[0].span == model.Span(start: 0, end: 70)
assert exported_function_diags("const items = 1;\nexport function clearAll() { for (const item of items) { item.dispose() } items.clear() }\n").is_empty()
let procedure_unknown = exported_function_diags("export function clearAll() { items.clear() }\n")
assert procedure_unknown.len() == 1 and procedure_unknown[0].message == "Unsupported exported function: unknown value 'items'" and procedure_unknown[0].span == model.Span(start: 0, end: 44)
let procedure_iterable = exported_function_diags("export function clearAll() { for (const item of items) { item.dispose() } }\n")
assert procedure_iterable.len() == 1 and procedure_iterable[0].message == "Unsupported exported function: unknown value 'items'" and procedure_iterable[0].span == model.Span(start: 0, end: 75)
assert exported_function_diags("const apply = 1;\nconst finish = 1;\nexport function run<T>(x: T): T { const out = apply(x); finish(out); return out as any }\n").is_empty()
let export_function_missing = exported_function_diags("const apply = 1;\nconst finish = 1;\nexport function run<T>(x: T): Missing { const out = apply(x); finish(out); return out as any }\n")
assert export_function_missing.len() == 1 and export_function_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert export_function_missing[0].span == model.Span(start: 35, end: 129)
let export_function_call = exported_function_diags("export function run<T>(x: T): any { unknownCall(x); return x }\n")
assert export_function_call.len() == 1 and export_function_call[0].message == "Unsupported exported function: unknown value 'unknownCall'" and export_function_call[0].span == model.Span(start: 0, end: 62)
let export_function_return = exported_function_diags("const other = 1;\nexport function run<T>(x: T): any { other(x); return out }\n")
assert export_function_return.len() == 1 and export_function_return[0].message == "Unsupported exported function: unknown value 'out'" and export_function_return[0].span == model.Span(start: 17, end: 75)
let export_function_assertion = exported_function_diags("const other = 1;\nexport function run<T>(x: T): any { other(x); return x as Missing }\n")
assert export_function_assertion.len() == 1 and export_function_assertion[0].message == "Unsupported exported function: named type reference 'Missing'" and export_function_assertion[0].span == model.Span(start: 17, end: 84)
assert exported_function_diags("export function pick(x: number): number;\nexport function pick(x: string): string;\nexport function pick(x: number | string): number | string { return x }\n").is_empty()
let overload_missing = exported_function_diags("export function pick(x: Missing): number;\nexport function pick(x: number): number;\nexport function pick(x: number): number { return x }\n")
assert overload_missing.len() == 1 and overload_missing[0].message == "Unsupported exported function: named type reference 'Missing'" and overload_missing[0].span == model.Span(start: 0, end: 41)
let overload_impl = exported_function_diags("export function pick(x: number): number;\nexport function pick(x: Missing): number { return 1 }\n")
assert overload_impl.len() == 1 and overload_impl[0].message == "Unsupported exported function: named type reference 'Missing'" and overload_impl[0].span == model.Span(start: 41, end: 94)
assert exported_function_diags("export interface It { [Symbol.iterator](): number }\n").is_empty()
let computed_method = exported_function_diags("export interface It { [Symbol.iterator](): Missing }\n")
assert computed_method.len() == 1 and computed_method[0].message == "Unsupported exported interface: named type reference 'Missing'" and computed_method[0].span == model.Span(start: 0, end: 52)
let computed_property = exported_function_diags("export interface K { [Symbol.iterator]: Missing }\n")
assert computed_property.len() == 1 and computed_property[0].message == "Unsupported exported interface: named type reference 'Missing'" and computed_property[0].span == model.Span(start: 0, end: 49)
assert exported_function_diags("export interface Base { value: number }\nexport interface Child extends Base { extra: string }\n").is_empty()
let derived_missing = exported_function_diags("export interface Child extends Missing { value: number }\n")
assert derived_missing.len() == 1 and derived_missing[0].message == "Unsupported exported interface: named type reference 'Missing'" and derived_missing[0].span == model.Span(start: 0, end: 56)
assert exported_function_diags("export interface Chain { next(): this }\n").is_empty()


# Exported classes in linked library modules: generic parameters, heritage, field initializers, accessors, methods, constructors and static blocks validate; unmodeled members and bases report at the class.
pure exported_class_diags(library: Str) -> List[model.Diagnostic] {
  check_compile({"main.ts": "import { thing } from './m';\n", "m.ts": library + "export const thing: number = 1;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics
}
assert exported_class_diags("export class Counter { count: number = 0; constructor(start: number) { this.count = start } increment(by: number): number { return this.count + by } }\n").is_empty()
assert exported_class_diags("export class Box { value: number = 1; get<T>(x: T): T { return x } }\n").is_empty()
assert exported_class_diags("export class C { get v(): number { return 1 } set v(x: number) {} }\n").is_empty()
assert exported_class_diags("export class Base { value: number = 1 }\nexport class Child extends Base { read(): number { return this.value } }\n").is_empty()
assert exported_class_diags("export default class C { x: number = 1 }\n").is_empty()
assert exported_class_diags("export default class { m() {} }\n").is_empty()
assert exported_class_diags("export interface I { a: number }\nexport class C implements I { a: number = 1 }\n").is_empty()
let class_base = exported_class_diags("export class Child extends Missing { read(): number { return 1 } }\n")
assert class_base.len() == 1 and class_base[0].category == .Unsupported and class_base[0].file == model.FileId(1)
assert class_base[0].message == "Unsupported exported class: unknown value 'Missing'" and class_base[0].span == model.Span(start: 0, end: 66)
let class_method_value = exported_class_diags("export class C { read(): number { return y } }\n")
assert class_method_value.len() == 1 and class_method_value[0].message == "Unsupported exported class: unknown value 'y'" and class_method_value[0].span == model.Span(start: 0, end: 46)
let class_method_type = exported_class_diags("export class C { read(x: Missing): number { return 1 } }\n")
assert class_method_type.len() == 1 and class_method_type[0].message == "Unsupported exported class: named type reference 'Missing'" and class_method_type[0].span == model.Span(start: 0, end: 56)
let class_field = exported_class_diags("export class C { value = missing }\n")
assert class_field.len() == 1 and class_field[0].message == "Unsupported exported class: unknown value 'missing'" and class_field[0].span == model.Span(start: 0, end: 34)
let class_static = exported_class_diags("export class C { static { y } }\n")
assert class_static.len() == 1 and class_static[0].message == "Unsupported exported class: unknown value 'y'" and class_static[0].span == model.Span(start: 0, end: 31)
let class_constraint = exported_class_diags("export class C<T extends Missing> { value: T = null as any }\n")
assert class_constraint.len() == 1 and class_constraint[0].message == "Unsupported exported class: named type reference 'Missing'" and class_constraint[0].span == model.Span(start: 0, end: 60)
let class_constructor = exported_class_diags("export class C { constructor() { y() } }\n")
assert class_constructor.len() == 1 and class_constructor[0].message == "Unsupported exported class: unknown value 'y'" and class_constructor[0].span == model.Span(start: 0, end: 40)
# Class members accept object type literals in method parameters and results, fields and nested object members; unknown names inside still report.
assert exported_class_diags("export class C { m(cb: { a: { b: number } }): void {} }\n").is_empty()
assert exported_class_diags("export class C { m(): { a: number } { return { a: 1 } } }\n").is_empty()
assert exported_class_diags("export class C { m(): Promise<{ identity: string; objects: { key: string; size: number; etag: string }[] }> { return null as any } }\n").is_empty()
assert exported_class_diags("export class C { field?: { a: number; b: { c: string } }; m(): Promise<{ identity: string; objects: { key: string; size: number; etag: string }[] }> { return null as any } }\n").is_empty()
let class_result_missing = exported_class_diags("export class C { m(): Promise<{ a: Missing }> { return null as any } }\n")
assert class_result_missing.len() == 1 and class_result_missing[0].message == "Unsupported exported class: named type reference 'Missing'"
assert class_result_missing[0].span == model.Span(start: 0, end: 70)
let class_nested_param_missing = exported_class_diags("export class C { m(cb: { a: { b: Missing } }): void {} }\n")
assert class_nested_param_missing.len() == 1 and class_nested_param_missing[0].message == "Unsupported exported class: named type reference 'Missing'"
assert class_nested_param_missing[0].span == model.Span(start: 0, end: 56)
let class_import = check_compile({"main.ts": "import { Counter } from './m';\n", "m.ts": "export class Other { count: number = 0 }\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics
assert class_import.len() == 1 and class_import[0].code == "TS2305" and class_import[0].span == model.Span(start: 9, end: 16)
assert check_compile({"main.ts": "import C from './m';\n", "m.ts": "export default class Counter { count: number = 0 }\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics.is_empty()


# Callable, constructable and nested object type literals in parameter annotations: `{ (...args): R }`, `{ new (...args): R }` and nested `{ a: { b: T } }` validate in exported function, arrow-let and class-member parameters, including inside unions.
assert exported_function_diags("export function f(cb: { (...args: number[]): string }): void {}\n").is_empty()
assert exported_function_diags("export function f(cb: { new (a: number, b: string): number }): void {}\n").is_empty()
assert exported_function_diags("export function f(cb: { new <T extends string>(...args: T[]): T }): void {}\n").is_empty()
assert exported_function_diags("export function f(cb: { new (...args: any[]): number; prop: number }): void {}\n").is_empty()
assert exported_function_diags("export function f(cb: { new (...args: any[]): number } | string): void {}\n").is_empty()
assert exported_function_diags("export function f(cb?: ((...args: any[]) => number) | { new (...args: any[]): number }): void {}\n").is_empty()
assert exported_function_diags("export function f(cb?: number): void {}\n").is_empty()
assert exported_function_diags("export const g = (cb: { new (...args: any[]): number }) => {};\n").is_empty()
assert exported_class_diags("export class C { m(cb: { new (...args: number[]): string }): void {} }\n").is_empty()
let object_param_missing = exported_function_diags("export function f(cb: { new (x: Missing): number }): void {}\n")
assert object_param_missing.len() == 1 and object_param_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert object_param_missing[0].span == model.Span(start: 0, end: 60)
let object_param_constraint = exported_function_diags("export function f(cb: { new <T extends Missing>(...args: T[]): T }): void {}\n")
assert object_param_constraint.len() == 1 and object_param_constraint[0].message == "Unsupported exported function: named type reference 'Missing'"
assert object_param_constraint[0].span == model.Span(start: 0, end: 76)
assert exported_function_diags("export function f(cb: { a: number }): void {}\n").is_empty()
assert exported_function_diags("export function f(cb: { getter: string } | { setter: string }): void {}\n").is_empty()
assert exported_class_diags("export class C { m(cb: { getter: string }): void {} }\n").is_empty()
assert exported_function_diags("export function f(cb: { a: { b: number } }): void {}\n").is_empty()
let nested_object_missing = exported_function_diags("export function f(cb: { a: { b: Missing } }): void {}\n")
assert nested_object_missing.len() == 1 and nested_object_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert nested_object_missing[0].span == model.Span(start: 0, end: 53)
assert exported_function_diags("export function f(cb: { new (...args: any[]): { a: number } }): void {}\n").is_empty()
let object_result_missing = exported_function_diags("export function f(cb: { new (...args: any[]): { a: Missing } }): void {}\n")
assert object_result_missing.len() == 1 and object_result_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert object_result_missing[0].span == model.Span(start: 0, end: 72)
assert exported_function_diags("export type X = { new (...args: any[]): number };\n").is_empty()
assert exported_function_diags("export interface I { x: { new (...args: any[]): number } }\n").is_empty()
let object_property_missing = exported_function_diags("export interface I { x: { new (a: Missing): number } }\n")
assert object_property_missing.len() == 1 and object_property_missing[0].message == "Unsupported exported interface: named type reference 'Missing'"
assert object_property_missing[0].span == model.Span(start: 0, end: 54)
let object_missing_return = check_compile({"main.ts": "import { thing } from './m';\n", "m.ts": "export function f(cb: { new (...args: any[]): }): void {}\nexport const thing: number = 1;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics
assert object_missing_return.len() == 1 and object_missing_return[0].code == "TS1110" and object_missing_return[0].span == model.Span(start: 46, end: 47)


# Try, catch and finally statements and `new.target` in exported function bodies: every branch validates and scopes its own bindings.
assert exported_function_diags("export function f(x: number): number { try { return x } catch (err) { return 1 } }\n").is_empty()
assert exported_function_diags("export function f(): number { try { return 1 } catch (err) { return err } }\n").is_empty()
assert exported_function_diags("export function f(x: number): number { try { return x } catch { return 0 } finally { x } }\n").is_empty()
assert exported_function_diags("export function f(x: number): number { try { return x } finally { x } }\n").is_empty()
assert exported_function_diags("export function f(): any { try { return 1 } catch ({ message }) { return message } }\n").is_empty()
let try_throw = exported_function_diags("export function f(): void { try { throw missing } catch { } }\n")
assert try_throw.len() == 1 and try_throw[0].category == .Unsupported and try_throw[0].message == "Unsupported exported function: unknown value 'missing'"
assert try_throw[0].span == model.Span(start: 0, end: 61)
let try_body = exported_function_diags("export function f(): number { try { return y } catch { return 1 } }\n")
assert try_body.len() == 1 and try_body[0].message == "Unsupported exported function: unknown value 'y'" and try_body[0].span == model.Span(start: 0, end: 67)
let catch_body = exported_function_diags("export function f(): number { try { return 1 } catch (err) { return z } }\n")
assert catch_body.len() == 1 and catch_body[0].message == "Unsupported exported function: unknown value 'z'" and catch_body[0].span == model.Span(start: 0, end: 73)
let finally_body = exported_function_diags("export function f(): number { try { return 1 } finally { return q } }\n")
assert finally_body.len() == 1 and finally_body[0].message == "Unsupported exported function: unknown value 'q'" and finally_body[0].span == model.Span(start: 0, end: 69)
assert exported_function_diags("export function f(): any { const g = function () { return new.target }; return g() }\n").is_empty()
let new_target_value = exported_function_diags("export function f(): any { const g = function () { return new.target + y }; return g() }\n")
assert new_target_value.len() == 1 and new_target_value[0].message == "Unsupported exported function: unknown value 'y'" and new_target_value[0].span == model.Span(start: 0, end: 88)


# Local type aliases stay in scope with their arity, function parameters may bind destructuring patterns, and `as const` assertions are accepted.
assert exported_function_diags("type Result<R> = R | null;\nexport function f(x: Result<number>): number { return 1 }\n").is_empty()
assert exported_function_diags("type Pair<T> = [T, T];\ntype Outer<T> = Pair<T>;\nexport function f(x: Outer<number>): number { return 1 }\n").is_empty()
let local_alias_arity = exported_function_diags("type One<T> = T;\nexport function f(x: One<number, string>): number { return 1 }\n")
assert local_alias_arity.len() == 1 and local_alias_arity[0].message == "Unsupported exported function: generic type reference 'One'"
assert local_alias_arity[0].span == model.Span(start: 17, end: 79)
assert exported_function_diags("export function f(): number { const g = ([a, b]) => a; return g([1, 2]) }\n").is_empty()
assert exported_function_diags("export function f(): number { const g = ({ a }) => a; return g({ a: 1 }) }\n").is_empty()
assert exported_function_diags("export function f(): number { const g = ({ a: [x] }) => x; return g({ a: [1] }) }\n").is_empty()
assert exported_function_diags("export function f(): number { const h = function ([a]) { return a }; return h([1]) }\n").is_empty()
let destructured_default = exported_function_diags("export function f(): number { const g = ({ a } = missing) => a; return g({ a: 1 }) }\n")
assert destructured_default.len() == 1 and destructured_default[0].message == "Unsupported exported function: unknown value 'missing'"
assert destructured_default[0].span == model.Span(start: 0, end: 84)
let destructured_key = exported_function_diags("export function f(): number { const g = ({ [k]: a }) => a; return g({ a: 1 }) }\n")
assert destructured_key.len() == 1 and destructured_key[0].message == "Unsupported exported function: unknown value 'k'"
assert destructured_key[0].span == model.Span(start: 0, end: 79)
assert exported_function_diags("export function f(): void { const xs = ['a', 'b'] as const }\n").is_empty()
assert exported_function_diags("export function f(): void { const o = { a: 1 } as const }\n").is_empty()
let as_missing = exported_function_diags("export function f(): void { const x = 1 as Missing }\n")
assert as_missing.len() == 1 and as_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert as_missing[0].span == model.Span(start: 0, end: 52)
# Object type literals in `as` assertions of exported function bodies validate like entry assertions: each member resolves, and the asserted type is modeled.
assert exported_function_diags("export function f(x: any): void { const c = x as { generation: string | null } }\n").is_empty()
assert exported_function_diags("export function f(x: any): any { return x as { a: number } }\n").is_empty()
assert exported_function_diags("export function f(x: any): void { const m = x as Record<string, unknown>; const xs = x as unknown[] }\n").is_empty()
let as_object_missing = exported_function_diags("export function f(x: any): void { const c = x as { generation: Missing } }\n")
assert as_object_missing.len() == 1 and as_object_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert as_object_missing[0].span == model.Span(start: 0, end: 74)
let as_object_return_missing = exported_function_diags("export function f(x: any): any { return x as { a: Missing } }\n")
assert as_object_return_missing.len() == 1 and as_object_return_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert as_object_return_missing[0].span == model.Span(start: 0, end: 61)
assert exported_function_diags("export function f(): number { const out = [1].map(([, r]) => r); return out.length }\n").is_empty()


# Type names imported from another linked library module resolve through its exported interfaces and aliases, including type-only imports.
assert reexport_check({"main.ts": "import { thing } from './a';\n", "a.ts": "import type { Base } from './b';\nexport interface Derived extends Base { extra: number }\nexport const thing: number = 1;\n", "b.ts": "export interface Base { value: number }\n"}).is_empty()
assert reexport_check({"main.ts": "import { thing } from './a';\n", "a.ts": "import { Base } from './b';\nexport interface Derived extends Base { extra: number }\nexport const thing: number = 1;\n", "b.ts": "export interface Base { value: number }\n"}).is_empty()
assert reexport_check({"main.ts": "import { thing } from './a';\n", "a.ts": "import type { Handler } from './b';\nexport function f(h: Handler<number>): void { h(1) }\nexport const thing: number = 1;\n", "b.ts": "export type Handler<T> = (x: T) => void;\n"}).is_empty()
assert reexport_check({"main.ts": "import { thing } from './a';\n", "a.ts": "import type { Base as Root } from './b';\nexport interface Derived extends Root { extra: number }\nexport const thing: number = 1;\n", "b.ts": "export interface Base { value: number }\n"}).is_empty()
let imported_missing = reexport_check({"main.ts": "import { thing } from './a';\n", "a.ts": "import type { Missing } from './b';\nexport interface Derived extends Missing { extra: number }\nexport const thing: number = 1;\n", "b.ts": "export interface Base { value: number }\n"})
assert imported_missing.len() == 1 and imported_missing[0].code == "TS2305" and imported_missing[0].file == model.FileId(1)
assert imported_missing[0].message == "Module '\"./b\"' has no exported member 'Missing'." and imported_missing[0].span == model.Span(start: 14, end: 21)
let imported_hidden = reexport_check({"main.ts": "import { thing } from './a';\n", "a.ts": "import type { Hidden } from './b';\nexport function f(x: Hidden): void {}\nexport const thing: number = 1;\n", "b.ts": "interface Hidden { a: number }\n"})
assert imported_hidden.len() == 1 and imported_hidden[0].code == "TS2305" and imported_hidden[0].file == model.FileId(1)
assert imported_hidden[0].message == "Module '\"./b\"' has no exported member 'Hidden'." and imported_hidden[0].span == model.Span(start: 14, end: 20)
let imported_arity = reexport_check({"main.ts": "import { thing } from './a';\n", "a.ts": "import type { Base } from './b';\nexport interface Derived extends Base<number> { extra: number }\nexport const thing: number = 1;\n", "b.ts": "export interface Base { value: number }\n"})
assert imported_arity.len() == 1 and imported_arity[0].message == "Unsupported exported interface: generic type reference 'Base'"

# Entry type-only imports bind the linked module's exported interfaces and aliases: annotations and `as` assertions resolve them, an unknown member reports TS2305 at its name, and a value import of an interface stays a type.
let entry_type_import_clean = library_diags("import { test } from 'vitest';\nimport type { Shape } from './m';\ntest('a', () => {\n  const s: Shape = { a: 1 };\n});\n", "export interface Shape { a: number }\n")
assert entry_type_import_clean.is_empty()
let entry_type_import_alias = library_diags("import { test } from 'vitest';\nimport type { Shape as S } from './m';\ntest('a', () => {\n  const s: S = { a: 1 };\n});\n", "export interface Shape { a: number }\n")
assert entry_type_import_alias.is_empty()
let entry_type_import_missing = library_diags("import { test } from 'vitest';\nimport type { Missing } from './m';\ntest('a', () => {\n  const s: number = 1;\n});\n", "export interface Shape { a: number }\n")
assert entry_type_import_missing.len() == 1 and entry_type_import_missing[0].code == "TS2305"
assert entry_type_import_missing[0].message == "Module '\"./m\"' has no exported member 'Missing'."
assert entry_type_import_missing[0].span == model.Span(start: 45, end: 52)
let entry_type_import_alias_missing = library_diags("import { test } from 'vitest';\nimport type { Missing as M } from './m';\ntest('a', () => {\n  const s: number = 1;\n});\n", "export interface Shape { a: number }\n")
assert entry_type_import_alias_missing.len() == 1 and entry_type_import_alias_missing[0].code == "TS2305" and entry_type_import_alias_missing[0].span == model.Span(start: 45, end: 52)
let entry_type_import_assertion = library_diags("import { test } from 'vitest';\nimport type { Alias } from './m';\ntest('a', () => {\n  const s: number = 'a' as Alias;\n});\n", "export type Alias = string;\n")
assert entry_type_import_assertion.len() == 1 and entry_type_import_assertion[0].code == "TS2322"
assert entry_type_import_assertion[0].message == "Type 'string' is not assignable to type 'number'."
assert entry_type_import_assertion[0].span == model.Span(start: 91, end: 92)
let entry_value_import_interface = library_diags("import { test } from 'vitest';\nimport { Shape } from './m';\ntest('a', () => {\n  const s: Shape = { a: 1 };\n});\n", "export interface Shape { a: number }\n")
assert entry_value_import_interface.is_empty()

# A `.js` specifier links to a sibling declaration module: declared and ambient functions model as exported functions, interface exports as types, and unknown members report TS2305.
let declaration_function_clean = reexport_check({"main.ts": "import { helper } from './lib/m.js';\nconst n = helper(1);\n", "lib/m.d.ts": "export declare function helper(x: number): number;\n"})
assert declaration_function_clean.is_empty()
let declaration_function_arg = reexport_check({"main.ts": "import { helper } from './lib/m.js';\nconst n = helper('x');\n", "lib/m.d.ts": "export declare function helper(x: number): number;\n"})
assert declaration_function_arg.len() == 1 and declaration_function_arg[0].code == "TS2345"
assert declaration_function_arg[0].message == "Argument of type 'string' is not assignable to parameter of type 'number'."
assert declaration_function_arg[0].span == model.Span(start: 54, end: 57)
let declaration_function_arity = reexport_check({"main.ts": "import { helper } from './lib/m.js';\nconst n = helper();\n", "lib/m.d.ts": "export declare function helper(x: number): number;\n"})
assert declaration_function_arity.len() == 1 and declaration_function_arity[0].code == "TS2554"
assert declaration_function_arity[0].message == "Expected 1 arguments, but got 0."
assert declaration_function_arity[0].span == model.Span(start: 47, end: 53)
assert reexport_check({"main.ts": "import { helper } from './lib/m.js';\nconst n = helper(1);\n", "lib/m.d.ts": "export function helper(x: number): number;\n"}).is_empty()
let declaration_missing = reexport_check({"main.ts": "import { missing } from './lib/m.js';\nconst n = 1;\n", "lib/m.d.ts": "export declare function helper(x: number): number;\n"})
assert declaration_missing.len() == 1 and declaration_missing[0].code == "TS2305"
assert declaration_missing[0].message == "Module '\"./lib/m.js\"' has no exported member 'missing'."
assert declaration_missing[0].span == model.Span(start: 9, end: 16)
assert reexport_check({"main.ts": "import type { Shape } from './lib/m.js';\nconst n: number = 1;\n", "lib/m.d.ts": "export interface Shape { a: number }\n"}).is_empty()
# An ambient module wildcard `declare module '*.wasm'` matches a relative specifier by its prefix and suffix and binds its default export.
assert reexport_check({"main.ts": "import wasm from './asset.wasm';\n", "ambient.d.ts": "declare module '*.wasm' {\n  const module: number;\n  export default module;\n}\n"}).is_empty()

# Entry interface declarations model their members: readonly, optional, array and method members check, and declarations resolve their properties through the relation arena.
assert check_compile({"main.ts": "interface Shape { readonly a: number; b?: string; c?: number[]; run(x: number): void }\nconst x: number = 1;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics.is_empty()
assert check_compile({"main.ts": "interface Box { item: number }\ndeclare const box: Box;\nconst x: number = box.item;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics.is_empty()
assert check_compile({"main.ts": "interface NS { id(name: string): unknown; get(id: unknown): { fetch(request: number): number } }\nconst x: number = 1;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics.is_empty()

# Entry re-exports check that the written name exists in the linked module; an unknown member reports TS2305 at the specifier.
assert reexport_check({"main.ts": "export { value } from './lib';\n", "lib.ts": "export const value: number = 1;\n"}).is_empty()
assert reexport_check({"main.ts": "export { value as other } from './lib';\n", "lib.ts": "export const value: number = 1;\n"}).is_empty()
assert reexport_check({"main.ts": "export type { Shape } from './lib';\n", "lib.ts": "export interface Shape { a: number }\n"}).is_empty()
let entry_reexport_missing = reexport_check({"main.ts": "export { Missing } from './lib';\n", "lib.ts": "export const value: number = 1;\n"})
assert entry_reexport_missing.len() == 1 and entry_reexport_missing[0].code == "TS2305"
assert entry_reexport_missing[0].message == "Module '\"./lib\"' has no exported member 'Missing'."
assert entry_reexport_missing[0].span == model.Span(start: 9, end: 16)
let entry_reexport_alias = reexport_check({"main.ts": "export { Absent as other } from './lib';\n", "lib.ts": "export const value: number = 1;\n"})
assert entry_reexport_alias.len() == 1 and entry_reexport_alias[0].code == "TS2305" and entry_reexport_alias[0].span == model.Span(start: 9, end: 15)
let entry_reexport_type = reexport_check({"main.ts": "export type { Shape } from './lib';\n", "lib.ts": "export interface Item { a: number }\n"})
assert entry_reexport_type.len() == 1 and entry_reexport_type[0].code == "TS2305" and entry_reexport_type[0].span == model.Span(start: 14, end: 19)
# A value import that names no export reports TS2305 at the import name only: using the unresolved binding in a const initializer adds no TS2304.
let entry_import_missing_used = reexport_check({"main.ts": "import { missing } from './lib';\nexport const v = missing;\n", "lib.ts": "export const value: number = 1;\n"})
assert entry_import_missing_used.len() == 1 and entry_import_missing_used[0].code == "TS2305"
assert entry_import_missing_used[0].message == "Module '\"./lib\"' has no exported member 'missing'."
assert entry_import_missing_used[0].span == model.Span(start: 9, end: 16)

# Linked modules run the body checks against their own declarations and the bindings their imports provide: member access, returns, calls and generic constraints report at the module's file, and a missing import reports TS2305 at its name.
pure linked_check(extra: Map[Str]) -> List[model.Diagnostic] {
  var all: Map[Str] = {"main.ts": "import { thing } from './m';\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}
  for {key: extra_name, value: source_text} in extra { all[extra_name] = source_text }
  check_compile(all, .Check).diagnostics
}
let linked_member = linked_check({"m.ts": "interface App { x: number }\nexport function f(app: App): boolean { return app.bogus; }\nexport const thing: number = 1;\n"})
assert linked_member.len() == 1 and linked_member[0].code == "TS2339" and linked_member[0].file == model.FileId(1)
assert linked_member[0].span == model.Span(start: 78, end: 83) and linked_member[0].message == "Property 'bogus' does not exist on type 'App'."
let linked_return = linked_check({"m.ts": "export function f(): number { return \"s\"; }\nexport const thing: number = 1;\n"})
assert linked_return.len() == 1 and linked_return[0].code == "TS2322" and linked_return[0].file == model.FileId(1)
assert linked_return[0].span == model.Span(start: 30, end: 36) and linked_return[0].message == "Type 'string' is not assignable to type 'number'."
let linked_call = linked_check({"m.ts": "export const cmd = { resize: (w: number, h: number) => \"x\" } as const;\nexport const thing = cmd.resize(\"wide\", 2);\n"})
assert linked_call.len() == 1 and linked_call[0].code == "TS2345" and linked_call[0].file == model.FileId(1)
assert linked_call[0].span == model.Span(start: 103, end: 109) and linked_call[0].message == "Argument of type 'string' is not assignable to parameter of type 'number'."
let linked_imported_call = linked_check({"m.ts": "import { cmd } from './a';\nexport const thing = cmd.resize(\"wide\", 2);\n", "a.ts": "export const cmd = { resize: (w: number, h: number) => \"x\" } as const;\n"})
assert linked_imported_call.len() == 1 and linked_imported_call[0].code == "TS2345" and linked_imported_call[0].file == model.FileId(1)
assert linked_imported_call[0].span == model.Span(start: 59, end: 65)
let linked_generic = linked_check({"m.ts": "interface Base { x: number }\nexport function el<T extends Base>(id: string): T { throw 1; }\nexport const thing = el<number>(\"screen\");\n"})
assert linked_generic.len() == 1 and linked_generic[0].code == "TS2344" and linked_generic[0].file == model.FileId(1)
assert linked_generic[0].span == model.Span(start: 116, end: 122) and linked_generic[0].message == "Type 'number' does not satisfy the constraint 'Base'."
let linked_missing_type = linked_check({"m.ts": "import type { Missing } from './n';\nexport type Alias = Missing;\nexport const thing: number = 1;\n", "n.ts": "export const n: number = 1;\n"})
assert linked_missing_type.len() == 1 and linked_missing_type[0].code == "TS2305" and linked_missing_type[0].file == model.FileId(1)
assert linked_missing_type[0].span == model.Span(start: 14, end: 21)
let linked_missing_value = linked_check({"m.ts": "import { nope } from './n';\nexport const thing: number = 1;\n", "n.ts": "export const n: number = 1;\n"})
assert linked_missing_value.len() == 1 and linked_missing_value[0].code == "TS2305" and linked_missing_value[0].file == model.FileId(1)
assert linked_missing_value[0].span == model.Span(start: 9, end: 13)
# Every reachable module runs the same audit as the entry: parser-side checks report in linked modules and a two-hop leaf is reached.
let linked_comma = linked_check({"m.ts": "export function f(): number { const x = (1, 2); return 1; }\nexport const thing: number = 1;\n"})
assert linked_comma.len() == 1 and linked_comma[0].code == "TS2695" and linked_comma[0].file == model.FileId(1)
let linked_leaf = linked_check({"m.ts": "export { leaf as thing } from './leaf';\n", "leaf.ts": "export function g(): number { return \"s\"; }\nexport const leaf: number = 1;\n"})
assert linked_leaf.len() == 1 and linked_leaf[0].code == "TS2322" and linked_leaf[0].file == model.FileId(2)
# A linked module's unresolved operations roll into the program result count.
let leaf_refused = program.compile({"main.ts": "import { thing } from './m';\n", "m.ts": "export const thing: Missing = 1;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check, [], standard_library)
assert !leaf_refused.diagnostics.is_empty() and leaf_refused.unresolved.len() == 1
# Two linked modules with errors report both at their defining module positions.
let linked_attribution = linked_check({"main.ts": "import { thing } from './m';\nimport { other } from './n';\n", "m.ts": "export function f(): number { return \"s\"; }\nexport const thing: number = 1;\n", "n.ts": "export const other: number = \"t\";\n"})
assert linked_attribution.len() == 2
let attributed_m = [item for item in linked_attribution if item.file == model.FileId(1)]
let attributed_n = [item for item in linked_attribution if item.file == model.FileId(2)]
assert attributed_m.len() == 1 and attributed_m[0].code == "TS2322" and attributed_m[0].span == model.Span(start: 30, end: 36)
assert attributed_n.len() == 1 and attributed_n[0].code == "TS2322" and attributed_n[0].span == model.Span(start: 13, end: 18)

# An entry argument expands a named type alias from the module's imported types before comparing members.
var alias_argument_project: Map[Str] = {"tsconfig.json": union_tsconfig, "ambient.d.ts": "", "protocol.ts": "export type FromWorker = { t: 'status'; s: 'open' | 'closed' } | { t: 'log'; s: string };\n", "main.ts": "import type { FromWorker } from './protocol';\nfunction post(m: FromWorker) {}\npost({ t: 'status', s: 'open' });\n"}
assert check_compile(alias_argument_project, .Check).diagnostics.is_empty()
alias_argument_project["main.ts"] = "import type { FromWorker } from './protocol';\nfunction post(m: FromWorker) {}\npost({ t: 'status', s: 'nope' });\n"
let alias_argument_bad = check_compile(alias_argument_project, .Check).diagnostics
assert alias_argument_bad.len() == 1 and alias_argument_bad[0].code == "TS2345"

# A local class may extend a declared ambient class from a root declaration file: it inherits the ambient instance members and its constructor calls super().
let ambient_base_root = fs.tempdir_in(p".work/tmp")?
let ambient_base_lib = fp"{ambient_base_root.host_path()?}/lib"
ambient_base_lib.mkdir()
let _ = fp"{ambient_base_lib}/lib.es5.d.ts".write_atomic("")
let ambient_base_directory = fp"{ambient_base_root.host_path()?}/project"
ambient_base_directory.mkdir()
let _ = fp"{ambient_base_directory}/tsconfig.json".write_atomic("{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"lib\":[\"es5\"]},\"files\":[\"main.ts\",\"worklet.d.ts\"]}\n")
let _ = fp"{ambient_base_directory}/worklet.d.ts".write_atomic("declare abstract class AudioWorkletProcessor {\n  readonly port: MessagePort;\n  constructor();\n}\ninterface MessagePort {\n  start(): void;\n}\ninterface Float32Array {}\n")
let _ = fp"{ambient_base_directory}/main.ts".write_atomic("class PcmPlayer extends AudioWorkletProcessor {\n  private cap = 48000;\n  constructor() {\n    super();\n    this.port.start();\n  }\n  process(_: Float32Array[][], outputs: Float32Array[][]): boolean {\n    return true;\n  }\n}\n")
var ambient_base_diags: List[model.Diagnostic] = []
env ({XTS_LIB_DIR: f"{ambient_base_lib}"}) {
  let checked = check_directory(ambient_base_directory, .Check)?
  ambient_base_diags = checked.diagnostics
}
ambient_base_root.close()
assert ambient_base_diags.is_empty()

# A generic call's explicit type argument checks its constraint against declared global interfaces when the shapes table is unmodeled.
# A generic call's explicit type argument checks its constraint against declared interfaces from a root declaration file when the shapes table is unmodeled.
let constraint_root = fs.tempdir_in(p".work/tmp")?
let constraint_lib = fp"{constraint_root.host_path()?}/lib"
constraint_lib.mkdir()
let _ = fp"{constraint_lib}/lib.es5.d.ts".write_atomic("")
let constraint_directory = fp"{constraint_root.host_path()?}/project"
constraint_directory.mkdir()
let _ = fp"{constraint_directory}/tsconfig.json".write_atomic("{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"lib\":[\"es5\"]},\"files\":[\"main.ts\",\"dom.d.ts\"]}\n")
let _ = fp"{constraint_directory}/dom.d.ts".write_atomic("interface HTMLElement { id: string; }\ninterface HTMLCanvasElement extends HTMLElement { width: number; }\n")
let _ = fp"{constraint_directory}/app.ts".write_atomic("export function el<T extends HTMLElement = HTMLElement>(id: string): T { throw 1; }\n")
let _ = fp"{constraint_directory}/main.ts".write_atomic("import { el } from './app';\nfunction main() {\n  const canvas = el<HTMLCanvasElement>('screen');\n}\n")
var constraint_clean: List[model.Diagnostic] = []
env ({XTS_LIB_DIR: f"{constraint_lib}"}) {
  let checked = check_directory(constraint_directory, .Check)?
  constraint_clean = checked.diagnostics
}
assert constraint_clean.is_empty()
constraint_root.close()

# Ambient value imports (a default export of a wildcard ambient module) resolve as values in entry expressions.
proc wildcard_diags(source: Str) -> List[model.Diagnostic] {
  check_compile({"main.ts": source, "tsconfig.json": union_tsconfig, "ambient.d.ts": "declare function print(x: number): void;\ndeclare module '*.wasm' {\n  const value: number;\n  export default value;\n}\n"}, .Check).diagnostics
}
assert wildcard_diags("import data from './asset.wasm';\nprint(data);\n").is_empty()
let ambient_wildcard_unknown = wildcard_diags("import data from './asset.wasm';\nprint(nope);\n")
assert ambient_wildcard_unknown.len() == 1 and ambient_wildcard_unknown[0].code == "TS2304" and ambient_wildcard_unknown[0].span == model.Span(start: 39, end: 43)

# Entry type aliases beyond the relation arena validate their referenced names, allowing nested object type literals.
assert check_compile({"main.ts": "type Listing = { key: string } | { items: { k: number }[]; done: true };\nconst x: number = 1;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics.is_empty()
let entry_alias_unknown = check_compile({"main.ts": "type Listing = { key: Missing };\nconst x: number = 1;\n", "tsconfig.json": union_tsconfig, "ambient.d.ts": ""}, .Check).diagnostics
assert entry_alias_unknown.len() == 1 and entry_alias_unknown[0].category == .Unsupported and entry_alias_unknown[0].message == "Unsupported statement in entry module"
assert entry_alias_unknown[0].span == model.Span(start: 0, end: 32)
# Alias object members may hold nested object type literals and arrays of them; unknown names inside still report.
assert exported_function_diags("export type ExportData = { schemaVersion: 1; registry: string; receipts: { key: string }[] };\n").is_empty()
let alias_nested_missing = exported_function_diags("export type ExportData = { receipts: { key: Missing }[] };\n")
assert alias_nested_missing.len() == 1 and alias_nested_missing[0].message == "Unsupported exported type alias: named type reference 'Missing'"
assert alias_nested_missing[0].span == model.Span(start: 0, end: 58)


# Intersection types validate every part in constraints, aliases and annotations; unmodeled parts still report.
assert exported_function_diags("export function f<T extends object, K extends string & keyof T>(obj: T, key: K): void {}\n").is_empty()
assert exported_function_diags("export interface A { a: number }\nexport interface B { b: number }\nexport type Both = A & B;\n").is_empty()
assert exported_function_diags("export interface A { a: number }\nexport interface B { b: number }\nexport function f(x: A & B): void {}\n").is_empty()
assert exported_function_diags("export type P = string & number;\n").is_empty()
let intersection_missing = exported_function_diags("export type Bad = Missing & number;\n")
assert intersection_missing.len() == 1 and intersection_missing[0].message == "Unsupported exported type alias: named type reference 'Missing'"
assert intersection_missing[0].span == model.Span(start: 0, end: 35)
assert exported_function_diags("export interface B { b: number }\nexport type C = { a: number } & B;\n").is_empty()
let intersection_object_missing = exported_function_diags("export interface B { b: number }\nexport type C = { a: Missing } & B;\n")
assert intersection_object_missing.len() == 1 and intersection_object_missing[0].message == "Unsupported exported type alias: named type reference 'Missing'"
assert intersection_object_missing[0].span == model.Span(start: 33, end: 68)


# Tuple types validate every element type in results, aliases, parameters, constraints and labelled or rest tuples.
assert exported_function_diags("export function f(): [number, string] { return [1, 'a'] }\n").is_empty()
assert exported_function_diags("export type Pair = [number, string];\n").is_empty()
assert exported_function_diags("export function f(x: [number, string]): void {}\n").is_empty()
assert exported_function_diags("export function f<T extends [number, string]>(x: T): void {}\n").is_empty()
assert exported_function_diags("export function f(): any { const g = (): [string, 'a' | 'b'] => ['x', 'a']; return g() }\n").is_empty()
assert exported_function_diags("export type Named = [count: number, label: string];\n").is_empty()
assert exported_function_diags("export type Rest = [first: string, ...rest: number[]];\n").is_empty()
let tuple_missing = exported_function_diags("export function f(): [number, Missing] { return null as any }\n")
assert tuple_missing.len() == 1 and tuple_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert tuple_missing[0].span == model.Span(start: 0, end: 61)


# Type predicate and assertion return types validate their narrowed type.
assert exported_function_diags("export function isStr(x: any): x is string { return typeof x === 'string' }\n").is_empty()
assert exported_function_diags("export function assertOk(x: any): asserts x { if (!x) throw new Error('no') }\n").is_empty()
assert exported_function_diags("export function assertStr(x: any): asserts x is string {}\n").is_empty()
assert exported_function_diags("export interface Box { has(x: any): x is number }\n").is_empty()
let predicate_missing = exported_function_diags("export function f(x: any): x is Missing { return false }\n")
assert predicate_missing.len() == 1 and predicate_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert predicate_missing[0].span == model.Span(start: 0, end: 56)
let assertion_missing = exported_function_diags("export function g(x: any): asserts x is Missing {}\n")
assert assertion_missing.len() == 1 and assertion_missing[0].message == "Unsupported exported function: named type reference 'Missing'"
assert assertion_missing[0].span == model.Span(start: 0, end: 50)


# Standard library type names are known in annotations without modelling their shapes; unknown names still report.
assert exported_function_diags("export function define(obj: any, key: string | number | symbol, descriptor: PropertyDescriptor) { Object.defineProperty(obj, key, descriptor) }\n").is_empty()
assert exported_function_diags("export function f(map: PropertyDescriptorMap): void {}\n").is_empty()
assert exported_function_diags("export type Args = IArguments;\n").is_empty()
let lib_type_missing = exported_function_diags("export function g(x: MissingDescriptor): void {}\n")
assert lib_type_missing.len() == 1 and lib_type_missing[0].message == "Unsupported exported function: named type reference 'MissingDescriptor'"
assert lib_type_missing[0].span == model.Span(start: 0, end: 48)


# Mapped types, standard utility types and conditional types with infer validate structurally in library aliases and signatures.
assert exported_function_diags("type Procedure = (...args: any[]) => any;\nexport type Getters<T> = { [K in keyof T]: T[K] extends Procedure ? never : K }[keyof T];\n").is_empty()
assert exported_function_diags("export type Names<T> = { [K in keyof T]: K }[keyof T];\n").is_empty()
assert exported_function_diags("export type Dict<T> = { [K in string]: T };\n").is_empty()
assert exported_function_diags("export type Flags<T, K extends keyof T> = { [K in keyof T]: boolean };\n").is_empty()
let mapped_key = exported_function_diags("export interface Widget { a: number }\nexport type Bad<T> = { [K in Widget]: K };\n")
assert mapped_key.len() == 1 and mapped_key[0].category == .Unsupported and mapped_key[0].message == "Unsupported exported type alias: mapped key type"
assert mapped_key[0].span == model.Span(start: 38, end: 80)
let mapped_value = exported_function_diags("export type Bad2<T> = { [K in keyof T]: Missing };\n")
assert mapped_value.len() == 1 and mapped_value[0].message == "Unsupported exported type alias: named type reference 'Missing'"
# Type alias targets may be object type literals: members resolve through the shared annotation member checks.
assert exported_function_diags("export type O = { a: number };\n").is_empty()
assert exported_function_diags("export type V = { a: Array<string> };\n").is_empty()
let alias_object_missing = exported_function_diags("export type O = { a: Missing };\n")
assert alias_object_missing.len() == 1 and alias_object_missing[0].message == "Unsupported exported type alias: named type reference 'Missing'"
assert alias_object_missing[0].span == model.Span(start: 0, end: 31)
assert exported_function_diags("type Local = { a: number };\n").is_empty()
let local_alias_missing = exported_function_diags("type Local = { a: Missing };\n")
assert local_alias_missing.len() == 1 and local_alias_missing[0].message == "Unsupported type alias: named type reference 'Missing'" and local_alias_missing[0].span == model.Span(start: 0, end: 28)
assert exported_function_diags("export function f<T>(x: Required<T>): void {}\n").is_empty()
assert exported_function_diags("export function f<T>(x: Partial<T>, y: Readonly<T>, z: NonNullable<T>): void {}\n").is_empty()
assert exported_function_diags("export function f<T, K extends keyof T>(x: Pick<T, K>): void {}\n").is_empty()
assert exported_function_diags("export type E<T> = Exclude<T, string>;\n").is_empty()
assert exported_function_diags("export function f<T>(k: keyof Required<T>): void {}\n").is_empty()
assert exported_function_diags("export function f<T, K extends keyof T>(x: Required<T>[K]): void {}\n").is_empty()
assert exported_function_diags("export function f(cb: new (x: number) => string): void {}\n").is_empty()
let required_arity = exported_function_diags("export function f<T>(x: Required<T, T>): void {}\n")
assert required_arity.len() == 1 and required_arity[0].message == "Unsupported exported function: generic type reference 'Required'"
assert required_arity[0].span == model.Span(start: 0, end: 48)
let pick_key = exported_function_diags("export function f<T>(x: Pick<T, T>): void {}\n")
assert pick_key.len() == 1 and pick_key[0].message == "Unsupported exported function: utility key type" and pick_key[0].span == model.Span(start: 0, end: 44)
let infer_conditional = exported_function_diags("export function f<T, M extends keyof T>(): Required<T>[M] extends new (...args: infer A) => infer R ? [A, R] : never { return null as any }\n")
assert infer_conditional.is_empty()
let infer_function = exported_function_diags("export function f<T, M extends keyof T>(): Required<T>[M] extends (...args: infer A) => infer R ? [A, R] : never { return null as any }\n")
assert infer_function.is_empty()
assert exported_function_diags("export type Unwrap<T> = T extends Promise<infer V> ? V : never;\n").is_empty()
let infer_unbound = exported_function_diags("export function f<T>(x: Missing): void {}\n")
assert infer_unbound.len() == 1 and infer_unbound[0].message == "Unsupported exported function: named type reference 'Missing'" and infer_unbound[0].span == model.Span(start: 0, end: 41)


# A const initialized by a call to a locally declared arrow handler checks the call's arity and argument types, and its result binds a returned arrow as a handler.
assert checked_project("const factory = (type: string) => (result: any) => [type, result];\nconst ok = factory('ok');\nconst error = factory('error');\n").is_empty()
let handler_argument = checked_project("const factory = (type: string) => (result: any) => [type, result];\nconst ok = factory(1);\n")
assert handler_argument.len() == 1 and handler_argument[0].code == "TS2345" and handler_argument[0].span == model.Span(start: 86, end: 87)
assert handler_argument[0].message == "Argument of type 'number' is not assignable to parameter of type 'string'."
let handler_missing = checked_project("const factory = (type: string) => (result: any) => [type, result];\nconst ok = factory();\n")
assert handler_missing.len() == 1 and handler_missing[0].code == "TS2554" and handler_missing[0].span == model.Span(start: 78, end: 85)
assert handler_missing[0].message == "Expected 1 arguments, but got 0."
let handler_extra = checked_project("const factory = (type: string) => (result: any) => [type, result];\nconst ok = factory('a', 'b');\n")
assert handler_extra.len() == 1 and handler_extra[0].code == "TS2554" and handler_extra[0].span == model.Span(start: 91, end: 94)
assert handler_extra[0].message == "Expected 1 arguments, but got 2."
assert checked_project("const greet = (name: string, flag?: boolean) => name;\nconst g = greet('a');\n").is_empty()
let handler_optional = checked_project("const greet = (name: string, flag?: boolean) => name;\nconst g = greet('a', true, 1);\n")
assert handler_optional.len() == 1 and handler_optional[0].code == "TS2554" and handler_optional[0].span == model.Span(start: 81, end: 82)
assert handler_optional[0].message == "Expected 1-2 arguments, but got 3."
let handler_unknown_callee = checked_project("const x = missing('a');\n")
assert handler_unknown_callee.len() == 1 and handler_unknown_callee[0].code == "TS2304" and handler_unknown_callee[0].message == "Cannot find name 'missing'."

# A check records unresolved operations on its result: none for a clean modeled program, one unsupported refusal when the check refuses the program.
let audit_root = fs.tempdir_in(p".work/tmp")?
let audit_lib = fp"{audit_root.host_path()?}/lib"
audit_lib.mkdir()
let _ = fp"{audit_lib}/lib.es5.d.ts".write_atomic("interface Array<T> {}\ninterface ArrayConstructor {}\ndeclare var Array: ArrayConstructor;\n")
let audit_project = fp"{audit_root.host_path()?}/project"
audit_project.mkdir()
let _ = fp"{audit_project}/tsconfig.json".write_atomic("{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"lib\":[\"es5\"]}}\n")
let _ = fp"{audit_project}/ambient.d.ts".write_atomic("")
let _ = fp"{audit_project}/main.ts".write_atomic("const ok: number = 1;\n")
var audit_clean = -1
var audit_refused = -1
var audit_code = ""
var audit_kind = ""
var audit_message = ""
env ({XTS_LIB_DIR: f"{audit_lib}"}) {
  let audit_clean_run = check_directory(audit_project, .Check)?
  audit_clean = audit_clean_run.unresolved.len() + audit_clean_run.diagnostics.len()
  let _ = fp"{audit_project}/ambient.d.ts".write_atomic("declare const opaqueValue: number;\n")
  let refused = check_directory(audit_project, .Check)?
  audit_refused = refused.unresolved.len()
  if !refused.diagnostics.is_empty() { audit_code = refused.diagnostics[0].code }
  if !refused.unresolved.is_empty() {
    audit_kind = refused.unresolved[0].kind
    audit_message = refused.unresolved[0].reason
  }
}
audit_root.close()
assert audit_clean == 0, "a clean program records no unresolved ops"
assert audit_refused == 1 and audit_kind == "check", f"expected one unresolved op, got {audit_refused} {audit_kind}"
assert audit_code == "unsupported", audit_code
assert audit_message == "Unsupported ambient declaration", audit_message

# An import-only synthetic main.ts (the shape the voxl harness used before real entries) stays clean with no unresolved operations.
let synthetic_entry = check_compile({
  "main.ts": "import {} from \"./a\";\nimport {} from \"./b\";\n",
  "a.ts": "export const a: number = 1;\n",
  "b.ts": "export function b(x: number): number { return x; }\n",
  "tsconfig.json": union_tsconfig,
  "ambient.d.ts": "",
}, .Check)
assert synthetic_entry.diagnostics.is_empty(), "synthetic import-only main stays clean"
assert synthetic_entry.unresolved.is_empty(), "synthetic import-only main records no unresolved operations"

# A typeof guard narrows a union parameter after an early return, and a typeof guard on a member narrows a declared interface property.
const roots_tsconfig = """{"compilerOptions":{"moduleResolution":"bundler","noLib":true},"files":["main.ts","globals.d.ts"]}"""
var typeof_project: Map[Str] = {
  "tsconfig.json": roots_tsconfig,
  "globals.d.ts": "interface ArrayBuffer { readonly byteLength: number; }\ndeclare function takeBuffer(b: ArrayBuffer): void;\n",
  "main.ts": "function f(e: string | ArrayBuffer) {\n  if (typeof e === 'string') return;\n  takeBuffer(e);\n}\n",
}
assert check_compile(typeof_project, .Check).diagnostics.is_empty(), "typeof guard narrows a union parameter"
typeof_project["main.ts"] = "interface MessageEvent<T> { data: T; }\nfunction f(e: MessageEvent<string | ArrayBuffer>) {\n  if (typeof e.data === 'string') return;\n  takeBuffer(e.data);\n}\n"
assert check_compile(typeof_project, .Check).diagnostics.is_empty(), "typeof guard narrows an interface property"
typeof_project["main.ts"] = "function f(e: string | ArrayBuffer) {\n  takeBuffer(e);\n}\n"
assert !check_compile(typeof_project, .Check).diagnostics.is_empty(), "an unnarrowed union argument is refused"

# A destructured object parameter binds its properties with their annotation types.
var destructure_project: Map[Str] = {
  "tsconfig.json": roots_tsconfig,
  "globals.d.ts": "declare function takeNumber(x: number): void;\n",
  "main.ts": "interface Chunk { l: Float32Array; r?: Float32Array; }\ninterface Float32Array { length: number; }\nfunction push({ l, r }: Chunk) {\n  takeNumber(l.length);\n  if (r) takeNumber(r.length);\n}\n",
}
assert check_compile(destructure_project, .Check).diagnostics.is_empty(), "destructured parameter properties bind"

# A switch on a discriminated union member narrows the local in each clause.
var switch_case_project: Map[Str] = {
  "tsconfig.json": roots_tsconfig,
  "globals.d.ts": "declare function takeNumber(x: number): void;\ndeclare function takeString(x: string): void;\n",
  "main.ts": "type Msg = { t: 'a'; n: number } | { t: 'b'; s: string };\nfunction f(m: Msg) {\n  switch (m.t) {\n    case 'a':\n      takeNumber(m.n);\n      break;\n    case 'b':\n      takeString(m.s);\n      break;\n  }\n}\n",
}
assert check_compile(switch_case_project, .Check).diagnostics.is_empty(), "switch clauses narrow the discriminated union local"

# Early returns after discriminant comparisons narrow a union local for the following statements.
let discriminant_flow = check_compile({
  "tsconfig.json": roots_tsconfig,
  "globals.d.ts": "declare function takePing(p: { t: 'ping'; s: number }): void;\ndeclare function takeRest(r: { t: 'hello'; w: number } | { t: 'clip'; d: string }): void;\n",
  "main.ts": "type Msg = { t: 'ping'; s: number } | { t: 'hello'; w: number } | { t: 'clip'; d: string };\nfunction f(m: Msg) {\n  if (m.t === 'ping') { takePing(m); return; }\n  takeRest(m);\n}\n",
}, .Check).diagnostics
assert discriminant_flow.is_empty(), "discriminant early return narrows the union local"

# A root declaration function's arguments check against its signature.
let root_call_bad = check_compile({
  "tsconfig.json": roots_tsconfig,
  "globals.d.ts": "declare function register(name: string, n: number): void;\n",
  "main.ts": "register('x', 'y');\n",
}, .Check).diagnostics
assert root_call_bad.len() == 1 and root_call_bad[0].code == "TS2345", "root declared function arguments check"

# Contextual typing keeps tuple literal shapes under a declared array target, including ternary branches.
var tuple_flow_project: Map[Str] = {
  "tsconfig.json": roots_tsconfig,
  "globals.d.ts": "declare function takeStripes(s: [number, number][]): void;\n",
  "main.ts": "let layout: [number, number][] = [];\nfunction f(h: number, ok: boolean) {\n  layout = ok ? [[0, h]] : [[0, 1]];\n  takeStripes(layout);\n}\n",
}
assert check_compile(tuple_flow_project, .Check).diagnostics.is_empty(), "tuple literals check under a declared array target"

# A typed object literal checks its method and arrow members, including an arrow default parameter against an optional member type.
var typed_literal_project: Map[Str] = {
  "tsconfig.json": roots_tsconfig,
  "globals.d.ts": "declare function takeString(s: string): void;\ndeclare function takeNumber(n: number): void;\n",
  "main.ts": "interface App { worker: number; send(command: string): void; post(m: string, t?: number): void; }\nconst app: App = { worker: 1, send: (d) => { takeString(d); }, post: (m, t = 0) => { takeString(m); takeNumber(t); } };\n",
}
assert check_compile(typed_literal_project, .Check).diagnostics.is_empty(), "typed object literal members check"

# A top-level bare call parses as Invoke and still checks its arity against a declared root function.
let invoke_arity = check_compile({
  "tsconfig.json": roots_tsconfig,
  "globals.d.ts": "declare function register(name: string, n: number): void;\n",
  "main.ts": "register();\n",
}, .Check).diagnostics
assert invoke_arity.len() == 1 and invoke_arity[0].code == "TS2554", "root Invoke statement checks arity"

print "project passed"

pure check_compile(project_files: Map[Str], check_operation: program.Operation, check_libraries: List[model.Source] = []) -> program.ResultSet {
  program.compile(project_files, check_operation, check_libraries, standard_library)
}

pure check_recheck(project_files: Map[Str], prior_snapshot: program.Snapshot, check_libraries: List[model.Source] = []) -> Result[program.Update, program.ResultSet] {
  program.recheck(project_files, prior_snapshot, check_libraries, standard_library)
}

proc check_directory(project_root: Path, check_operation: program.Operation, check_libraries: List[model.Source] = []) -> Result[program.ResultSet, Error] {
  program.directory(project_root, check_operation, check_libraries, standard_library)
}
