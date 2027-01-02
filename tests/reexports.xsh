use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.exports
use src.project.program

const shapes = "export default class M<T> { x?: T }\nexport type Opt = { a: number }\nexport interface I { b: string }\nexport const v = 1;\nexport class C {}\n"
const alias_message = "An import alias cannot reference a declaration that was imported using 'import type'."
let nested: Map[Str] = {"main.ts": "import {a} from \"./sub/A.ts\";\nexport {a};", "sub/A.ts": "export * from \"../M.ts\";", "M.ts": "export type a = number;"}
let suffixed: Map[Str] = {"main.ts": "import {I} from \"./M.js\";\nexport {I};", "M.ts": shapes}
let bare: Map[Str] = {"main.ts": "import {I} from \"./M\";\nexport {I};", "M.ts": shapes}
let outside: Map[Str] = {"main.ts": "import {I} from \"../M.ts\";\nexport {I};", "M.ts": shapes}
const index: Map[Str] = {"main.ts": "export { T } from \"./m\";", "m/index.ts": "export interface T {}"}
let absent: Map[Str] = {"main.ts": "import {a} from \"./M.ts\";\nexport {a};", "M.ts": "export const b = 1;"}
const unresolved: List[Map[Str]] = [
  {"main.ts": "export { T } from \"./m.ts\";", "m/index.ts": "export interface T {}"},
  {"main.ts": "export { T } from \"./nowhere.ts\";"},
  {"main.ts": "export { T } from \"./m.ts\";", "m.d.ts": "export interface T {}"},
  {"main.ts": "export { Opt } from \"./Gone.ts\";\nexport const k = 1;"},
]

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "reexports.ts", text:))
}

pure emitted(text: Str) -> Str {
  let result = printer.emit(parse(text), false)
  if let Ok(output) = result { output.code } else { "emit error" }
}

## A default or local export of a type declared in the same module is dropped as tsc drops it, together with an import type or an inline type specifier, and a type that merges with a value keeps its export. A type of the same name as an ambient variable, function, class or namespace is not erased, and without the project a local export keeps a name the module does not declare or resolve while a default export keeps the expression it prints.
type Printed = {source: Str, code: Str}
for row in [
  Printed(source: "interface Q { a: number }\nexport default Q;", code: "export {};"),
  Printed(source: "declare class Q {}\ninterface Q {}\nexport { Q };", code: "export { Q };"),
  Printed(source: "declare function Q(): void;\ninterface Q {}\nexport { Q };", code: "export { Q };"),
  Printed(source: "declare let Q: number;\ntype Q = number;\nexport default Q;", code: "export default Q;"),
  Printed(source: "declare const Q: number;\ninterface Q {}\nexport { Q };", code: "export { Q };"),
  Printed(source: "interface Q { a: number }\nexport { Q };", code: "export {};"),
  Printed(source: "interface Q { a: number }\nexport { Q as W };\nexport const k = 1;", code: "export const k = 1;"),
  Printed(source: "type Q = number;\nexport { Q };", code: "export {};"),
  Printed(source: "type Q = number;\nexport default Q;", code: "export {};"),
  Printed(source: "import type { M } from \"./m.ts\";\nexport { M };", code: "export {};"),
  Printed(source: "import { type M, N } from \"./m.ts\";\nexport { M };", code: "export {};"),
  Printed(source: "interface Q<T> { a: T }\nexport { Q };\nexport const k = 1;", code: "export const k = 1;"),
  Printed(source: "interface Q { a: number }\nexport { Q };\nexport { Q as R };", code: "export {};"),
  Printed(source: "const Q = 1;\ninterface Q { a: number }\nexport { Q };", code: "const Q = 1;\nexport { Q };"),
  Printed(source: "export { undefined };", code: "export { undefined };"),
  Printed(source: "export { X };", code: "export { X };"),
] {
  assert parse(row.source).diagnostics.is_empty(), row.source
  assert emitted(row.source) == row.code, row.source
}
for row in [
  Printed(source: "import { M } from \"./m.ts\";\nexport { M };", code: "import { M } from \"./m.ts\";\nexport { M };"),
  Printed(source: "import { M as N } from \"./m.ts\";\nexport { N as O };", code: "import { M as N } from \"./m.ts\";\nexport { N as O };"),
  Printed(source: "import * as ns from \"./m.ts\";\nexport { ns };", code: "import * as ns from \"./m.ts\";\nexport { ns };"),
] {
  assert emitted(row.source) == row.code, row.source
}
assert emitted("import M from \"./m.ts\";\nexport default M;") == "import M from \"./m.ts\";\nexport default M;"

## A local export of a global keeps a value and drops a type or a const enum, as tsc reports and still emits it.
for row in [
  Case({"main.ts": "export { X };", "a.d.ts": "declare class X {}"}, "export { X };"),
  Case({"main.ts": "export { X };", "a.d.ts": "declare interface X {}"}, "export {};"),
  Case({"main.ts": "export { E };", "a.d.ts": "declare enum E { A }"}, "export { E };"),
  Case({"main.ts": "export { E };", "a.d.ts": "declare const enum E { A }"}, "export {};"),
  Case({"main.ts": "export { N };", "a.d.ts": "declare namespace N { export var x: number; }"}, "export { N };"),
  Case({"main.ts": "export { N };", "a.d.ts": "declare namespace N { export interface I {} }"}, "export {};"),
  Case({"main.ts": "export { a, b };", "a.d.ts": "declare let { a, b }: { a: number, b: number };"}, "export { a, b };"),
  Case({"main.ts": "export { m, I, missing };", "a.d.ts": "declare var m: number;\ndeclare interface I {}"}, "export { m, missing };"),
] {
  assert whole_emit(row.files) == row.code, row.files["main.ts"]
}

## The project settles an imported or re-exported name from the exports of its own sources: a class, function, variable or default expression is a value and an interface, type alias or type-only export is a type, followed through re-exports and `export *`. A type is dropped with its import, an import nothing uses is dropped whether it names a value or a type, and the output matches tsc.
type Case = {files: Map[Str], code: Str}
for row in [
  Case({"main.ts": "import M from \"./M.ts\";\nexport * from \"./M.ts\";\nexport default M;", "M.ts": shapes}, "import M from \"./M.ts\";\nexport * from \"./M.ts\";\nexport default M;"),
  Case({"main.ts": "import M from \"./M.ts\";\nexport default M;", "M.ts": "export default interface M { a: number }"}, "export {};"),
  Case({"main.ts": "import {I} from \"./M.ts\";\nexport {I};", "M.ts": shapes}, "export {};"),
  Case({"main.ts": "import {I, Opt} from \"./M.ts\";\nexport {I, Opt};", "M.ts": shapes}, "export {};"),
  Case({"main.ts": "import {I as J} from \"./M.ts\";\nexport {J as K};", "M.ts": shapes}, "export {};"),
  Case({"main.ts": "import * as ns from \"./M.ts\";\nexport {ns};", "M.ts": "export const a = 1;"}, "import * as ns from \"./M.ts\";\nexport { ns };"),
  Case({"main.ts": "import { A } from \"./M.ts\";\nA;\nexport {};", "M.ts": "export type * from \"./N.ts\";", "N.ts": "export class A {}"}, "A;\nexport {};"),
  Case({"main.ts": "import {v} from \"./M.ts\";\nexport {v};", "M.ts": shapes}, "import { v } from \"./M.ts\";\nexport { v };"),
  Case({"main.ts": "import {v as w} from \"./M.ts\";\nexport {w as default};", "M.ts": shapes}, "import { v as w } from \"./M.ts\";\nexport { w as default };"),
  Case({"main.ts": "import M, {I} from \"./M.ts\";\nexport {M, I};", "M.ts": shapes}, "import M from \"./M.ts\";\nexport { M };"),
  Case({"main.ts": "import {X} from \"./R.ts\";\nexport {X};", "R.ts": "export { I as X } from \"./M.ts\";", "M.ts": shapes}, "export {};"),
  Case({"main.ts": "import {I} from \"./R.ts\";\nexport {I};", "R.ts": "export * from \"./M.ts\";", "M.ts": shapes}, "export {};"),
  Case({"main.ts": "import {C} from \"./R.ts\";\nexport {C};", "R.ts": "export * from \"./M.ts\";", "M.ts": shapes}, "import { C } from \"./R.ts\";\nexport { C };"),
  Case({"main.ts": "import X from \"./M.ts\";\nexport {X};", "M.ts": "const k = 1;\nexport default k;"}, "import X from \"./M.ts\";\nexport { X };"),
  Case({"main.ts": "import X from \"./M.ts\";\nexport {X};", "M.ts": "interface Q { a: number }\nexport default Q;"}, "export {};"),
  Case({"main.ts": "import X from \"./M.ts\";\nexport default X;", "M.ts": "export default class {}"}, "import X from \"./M.ts\";\nexport default X;"),
  Case({"main.ts": "import X from \"./M.ts\";\nexport default X;", "M.ts": "export default 1 + 2;"}, "import X from \"./M.ts\";\nexport default X;"),
  Case({"main.ts": "import {Q} from \"./M.ts\";\nexport {Q};", "M.ts": "export type { Q };\ntype Q = number;"}, "export {};"),
  Case({"main.ts": "import {Q} from \"./M.ts\";\nexport {Q};", "M.ts": "interface Q { a: number }\nexport { Q };"}, "export {};"),
  Case({"main.ts": "import {Q} from \"./M.ts\";\nexport {Q};", "M.ts": "class Q { }\ninterface Q { a: number }\nexport { Q };"}, "import { Q } from \"./M.ts\";\nexport { Q };"),
  Case({"main.ts": "import {Q} from \"./M.ts\";\nexport {Q};\nexport const z = 1;", "M.ts": "export interface Q { a: number }"}, "export const z = 1;"),
  Case({"main.ts": "import {Q} from \"./M.ts\";\nexport {Q};\nexport const z = Q;", "M.ts": "export const Q = 1;"}, "import { Q } from \"./M.ts\";\nexport { Q };\nexport const z = Q;"),
  Case({"main.ts": "import F from \"./M.ts\";\nexport {F};", "M.ts": "export default function f() {}"}, "import F from \"./M.ts\";\nexport { F };"),
  Case({"main.ts": "import {g} from \"./M.ts\";\nexport {g};", "M.ts": "export function g() {}"}, "import { g } from \"./M.ts\";\nexport { g };"),
  Case({"main.ts": "import {a} from \"./A.ts\";\nexport {a};", "A.ts": "import {b} from \"./B.ts\";\nexport {b as a};", "B.ts": "export interface b { x: 1 }"}, "export {};"),
  Case({"main.ts": "import {a} from \"./A.ts\";\nexport {a};", "A.ts": "import {b} from \"./B.ts\";\nexport {b as a};", "B.ts": "export const b = 1;"}, "import { a } from \"./A.ts\";\nexport { a };"),
  Case({"main.ts": "import {a} from \"./M.ts\";\nexport {a};\nexport {a as b};", "M.ts": "export type a = number;"}, "export {};"),
  Case({"main.ts": "import {a} from \"./M.ts\";\nexport {a};\nexport const q: a = 1;", "M.ts": "export type a = number;"}, "export const q = 1;"),
  Case({"main.ts": "export { I } from \"./M.ts\";", "M.ts": shapes}, "export {};"),
  Case({"main.ts": "export { I as J, v } from \"./M.ts\";", "M.ts": shapes}, "export { v } from \"./M.ts\";"),
  Case({"main.ts": "export { v } from \"./M.ts\";", "M.ts": shapes}, "export { v } from \"./M.ts\";"),
  Case({"main.ts": "import { a } from \"./M.ts\";\nexport { a };", "M.ts": "export enum a { X }"}, "import { a } from \"./M.ts\";\nexport { a };"),
  Case({"main.ts": "export { X } from \"./m.ts\";", "m.ts": "export interface X {}\nexport declare function X(): void;"}, "export { X } from \"./m.ts\";"),
  Case({"main.ts": "export { default } from \"./M.ts\";", "M.ts": shapes}, "export { default } from \"./M.ts\";"),
  Case({"main.ts": "export { default } from \"./M.ts\";", "M.ts": "export default interface Z {}"}, "export {};"),
  Case({"main.ts": "export { default as Z } from \"./M.ts\";\nexport const k = 1;", "M.ts": "export default interface Z {}"}, "export const k = 1;"),
  Case({"main.ts": "export { Opt } from \"./M.ts\";\nexport const k = 1;", "M.ts": shapes}, "export const k = 1;"),
  Case({"main.ts": "export { Opt } from \"./R.ts\";\nexport const k = 1;", "R.ts": "export { Opt } from \"./M.ts\";", "M.ts": shapes}, "export const k = 1;"),
  Case({"main.ts": "export { Opt } from \"./M.ts\";", "M.ts": "export type Opt = {a: number}; export interface Opt2 {}"}, "export {};"),
  Case({"main.ts": "export { Opt } from \"./M.ts\";", "M.ts": "export class Opt {}\nexport interface Opt { a: number }"}, "export { Opt } from \"./M.ts\";"),
  Case({"main.ts": "export { Opt } from \"./M.ts\";", "M.ts": "export declare const Opt: number;\nexport interface Opt { a: number }"}, "export { Opt } from \"./M.ts\";"),
  Case({"main.ts": "import { a } from \"./x.ts\";\nexport { T } from \"./m.ts\";\na();", "m.ts": "export interface T { b: string }\nexport const v = 1;\n", "x.ts": "export const a = () => 1;"}, "import { a } from \"./x.ts\";\na();"),
  Case({"main.ts": "import { a } from \"./x.ts\";\nexport { T } from \"./m.ts\";\nexport const c = a.b();", "m.ts": "export interface T { b: string }\nexport const v = 1;\n", "x.ts": "export const a = { b: () => 1 };"}, "import { a } from \"./x.ts\";\nexport const c = a.b();"),
  Case({"main.ts": "import { T } from \"./m.ts\";", "m.ts": "export interface T { b: string }\nexport const v = 1;\n"}, "export {};"),
  Case({"main.ts": "import { T } from \"./m.ts\";\nexport {};", "m.ts": "export interface T { b: string }\nexport const v = 1;\n"}, "export {};"),
  Case({"main.ts": "import { v } from \"./m.ts\";\nexport {};", "m.ts": "export interface T { b: string }\nexport const v = 1;\n"}, "export {};"),
  Case({"main.ts": "import { v } from \"./m.ts\";", "m.ts": "export interface T { b: string }\nexport const v = 1;\n"}, "export {};"),
  Case({"main.ts": "import { T } from \"./nowhere.ts\";"}, "export {};"),
  Case({"main.ts": "export * from \"./m.ts\";", "m.ts": "export interface T {}"}, "export * from \"./m.ts\";"),
  Case({"main.ts": "export * as ns from \"./m.ts\";", "m.ts": "export interface T {}"}, "export * as ns from \"./m.ts\";"),
  Case({"main.ts": "export * as ns from \"./m.ts\";", "m.ts": "export const v = 1;"}, "export * as ns from \"./m.ts\";"),
  Case({"main.ts": "import { T } from \"./m\";\nexport {};", "m/index.ts": "export interface T {}"}, "export {};"),
  Case({"main.ts": "export { T } from \"./m.ts\";", "m.ts": "export type T = number;\nexport declare const T: number;"}, "export { T } from \"./m.ts\";"),
  Case({"main.ts": "import { a } from \"./x.ts\";\nexport { T } from \"./m.ts\";\nexport {};", "m.ts": "export interface T { b: string }\nexport const v = 1;\n", "x.ts": "export const a = 1;"}, "export {};"),
  Case({"main.ts": "import { a } from \"./x.ts\";\nimport { T } from \"./m.ts\";\nexport { T };\nprint(a);\ndeclare function print(x: unknown): void;", "m.ts": "export interface T { b: string }\nexport const v = 1;\n", "x.ts": "export const a = 1;"}, "import { a } from \"./x.ts\";\nprint(a);"),
  Case({"main.ts": "import { a } from \"./x.ts\";\nconsole.log(a);", "x.ts": "export const a = 1;"}, "import { a } from \"./x.ts\";\nconsole.log(a);"),
  Case({"main.ts": "import { a } from \"./x.ts\";\nexport function f() { return a; }", "x.ts": "export const a = 1;"}, "import { a } from \"./x.ts\";\nexport function f() { return a; }"),
  Case({"main.ts": "import a from \"./x.ts\";\nimport * as b from \"./y.ts\";\nexport {};", "x.ts": "export default 1;", "y.ts": "export const y = 1;"}, "export {};"),
  Case({"main.ts": "import \"./x.ts\";\nimport { a } from \"./x.ts\";", "x.ts": "export const a = 1;"}, "import \"./x.ts\";"),
  Case({"main.ts": "export { T } from \"pkg\";"}, "export { T } from \"pkg\";"),
  Case({"main.ts": "import data from \"./data.json\";\nexport { data };", "data.json": "{\"a\": 1}\n"}, "import data from \"./data.json\";\nexport { data };"),
] {
  let result = program.compile(row.files, .Emit)
  assert result.diagnostics.is_empty(), row.files["main.ts"]
  var main = ""
  for artifact in result.artifacts {
    if artifact.name == "main" { main = artifact.output.code }
  }
  assert main == row.code, row.files["main.ts"]
}

## A name its module does not export stays an export, as tsc reports the name and still emits it.
assert program.compile(absent, .Emit).artifacts[0].output.code == "import { a } from \"./M.ts\";\nexport { a };"

## A specifier is followed in a subdirectory, with a .js suffix, without a suffix or as a directory index, and one outside the project is not followed and keeps its names as written.
assert program.compile(nested, .Emit).artifacts[0].output.code == "export {};"
assert program.compile(suffixed, .Emit).artifacts[0].output.code == "export {};"
assert program.compile(index, .Emit).artifacts[0].output.code == "export {};"
assert program.compile(bare, .Emit).artifacts[0].output.code == "export {};"
assert program.compile(outside, .Emit).artifacts[0].output.code == "import { I } from \"../M.ts\";\nexport { I };"

## A local export whose import the sources do not decide keeps the import and the export as written, as tsc emits a missing module, a cycle and an `export *` it cannot follow.
for row in [
  Whole({"main.ts": "import {a} from \"./Missing.ts\";\nexport {a};"}, "import { a } from \"./Missing.ts\";\nexport { a };"),
  Whole({"main.ts": "import {a} from \"./A.ts\";\nexport {a};", "A.ts": "import {a as b} from \"./B.ts\";\nexport {b as a};", "B.ts": "import {a as b} from \"./A.ts\";\nexport {b as a};"}, "import { a } from \"./A.ts\";\nexport { a };"),
  Whole({"main.ts": "import {a} from \"./R.ts\";\nexport {a};", "R.ts": "export * from \"./Missing.ts\";"}, "import { a } from \"./R.ts\";\nexport { a };"),
] {
  let result = program.compile(row.files, .Emit)
  assert result.diagnostics.is_empty(), row.files["main.ts"]
  assert result.artifacts[0].output.code == row.code, row.files["main.ts"]
}

## A re-export from a module the compile does not resolve keeps its names, as tsc emits an unresolved module, while a declaration sibling the project holds decides the name.
for row in [
  Case(unresolved[0], "export { T } from \"./m.ts\";"),
  Case(unresolved[1], "export { T } from \"./nowhere.ts\";"),
  Case(unresolved[2], "export {};"),
  Case(unresolved[3], "export { Opt } from \"./Gone.ts\";\nexport const k = 1;"),
] {
  let result = program.compile(row.files, .Emit)
  assert result.diagnostics.is_empty(), row.files["main.ts"]
  assert result.artifacts[0].output.code == row.code, row.files["main.ts"]
}

pure whole_project(files: Map[Str], esm_packages: List[Str] = [], manifests: Map[Str] = {}) -> exports.Project {
  var sources: Map[model.Parsed] = {}
  var at = 0
  for name in files.keys() |> sort {
    sources[name] = parser.parse(model.Source(id: model.FileId(index: at), name:, text: files[name]), checking: true)
    at += 1
  }
  exports.Project(sources:, whole: true, esm_packages:, manifests:)
}

pure whole_emit(files: Map[Str]) -> Str {
  let project = whole_project(files)
  guard let main = project.sources.get("main.ts") else { return "" }
  if let Ok(output) = printer.emit(main, false, exports.proven_bindings(project, main)) { output.code } else { "emit error" }
}

## When the compile holds the whole program, a specifier the project does not resolve keeps the names it imports and exports as written, while a specifier it resolves still drops a type.
type Whole = {files: Map[Str], code: Str}
for row in [
  Whole({"main.ts": "import { X } from \"./Missing.ts\";\nexport { X };"}, "import { X } from \"./Missing.ts\";\nexport { X };"),
  Whole({"main.ts": "export { T } from \"./nowhere.ts\";"}, "export { T } from \"./nowhere.ts\";"),
  Whole({"main.ts": "import { T } from \"pkg\";\nexport { T };"}, "import { T } from \"pkg\";\nexport { T };"),
  Whole({"main.ts": "export { T } from \"pkg\";"}, "export { T } from \"pkg\";"),
  Whole({"main.ts": "import { X } from \"./m.ts\";\nexport { X };", "m.ts": "export interface X {}"}, "export {};"),
  Whole({"main.ts": "import { X } from \"./m.ts\";\nexport { X };", "m.ts": "export const y = 1;"}, "import { X } from \"./m.ts\";\nexport { X };"),
  Whole({"main.ts": "import { E } from \"pkg\";\nexport { E };", "node_modules/pkg/index.d.ts": "export declare const enum E { A }"}, "export {};"),
  Whole({"main.ts": "export { T } from \"./m.ts\";", "m.d.ts": "export interface T {}"}, "export {};"),
  Whole({"main.ts": "export { T } from \"./m.ts\";", "m.d.ts": "export declare const T: number;"}, "export { T } from \"./m.ts\";"),
  Whole({"main.ts": "export { T } from \"./m.tsx\";", "m.ts": "export interface T {}"}, "export {};"),
  Whole({"main.ts": "export { T } from \"./m.jsx\";", "m.d.ts": "export interface T {}"}, "export {};"),
  Whole({"main.ts": "export { T } from \"./m.mts\";", "m.d.mts": "export interface T {}"}, "export {};"),
  Whole({"main.ts": "export { T } from \"./m.cts\";", "m.d.cts": "export interface T {}"}, "export {};"),
  Whole({"main.ts": "export { T } from \"./m\";", "m.d.mts": "export interface T {}"}, "export { T } from \"./m.js\";"),
] {
  let printed = whole_emit(row.files)
  assert printed == row.code, row.files["main.ts"]
}

## A re-export of a circular merged type alias is dropped as tsc drops it, while a circular alias with no type meaning and an `export =` target keep their names as written.
for row in [
  Whole({"main.ts": "export { B as A } from \"./b.ts\";\nexport declare namespace A { export type FromA = number; }\nexport const v = 1;", "b.ts": "export { A as B } from \"./main.ts\";\nexport declare namespace B { export type FromB = string; }"}, "export const v = 1;"),
  Whole({"main.ts": "export { B as A } from \"./b.ts\";\nexport const v = 1;", "b.ts": "export { A as B } from \"./main.ts\";"}, "export { B as A } from \"./b.ts\";\nexport const v = 1;"),
  Whole({"main.ts": "export { default } from \"./M.ts\";", "M.ts": "const m = 1;\nexport = m;"}, "export { default } from \"./M.ts\";"),
] {
  let printed = whole_emit(row.files)
  assert printed == row.code, row.files["main.ts"]
}

## An entity import alias is elided when its target is proved type-only across modules and kept when it names a value, as tsc decides from the module exports.
for row in [
  Whole({"main.ts": "import * as ns from \"./a.ts\";\nexport import A = ns.A;", "a.ts": "export interface A {}"}, "export {};"),
  Whole({"main.ts": "import * as ns from \"./a.ts\";\nexport import A = ns.A;", "a.ts": "export class A {}"}, "import * as ns from \"./a.ts\";\nexport var A = ns.A;"),
  Whole({"main.ts": "import { Enum } from \"./enum.ts\";\nimport EnumA = Enum.A;\nexport type EnumA = string;", "enum.ts": "export enum Enum { A, B }"}, "export {};"),
  Whole({"main.ts": "import { JSXInternal } from \"./jsx.ts\";\nexport import JSX = JSXInternal;\nexport const k = 1;", "jsx.ts": "export namespace JSXInternal { export type A = string; }"}, "export const k = 1;"),
  Whole({"main.ts": "import { ns } from \"./a.ts\";\nimport A = ns.A;\nexport {};", "a.ts": "export namespace ns { export const A = 1; }"}, "export {};"),
  Whole({"main.ts": "import * as ns from \"./a.ts\";\nexport import A = ns.A;", "a.ts": "export namespace A { export interface X {} }"}, "export {};"),
] {
  let printed = whole_emit(row.files)
  assert printed == row.code, row.files["main.ts"]
}

## An entity import alias of a script that names no value is printed as a var only when a later script in the program declares the same name as a value, as tsc emits it.
type ScriptAlias = {files: Map[Str], unit: Str, code: Str}
for row in [
  ScriptAlias(files: {"a.ts": "namespace P { }\nimport p = P;\nvar q;\n", "b.ts": "var p;\n"}, unit: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptAlias(files: {"a.ts": "namespace P { }\nimport p = P;\nvar q;\n", "b.ts": "var p;\n"}, unit: "b.ts", code: "\"use strict\";\nvar p;"),
  ScriptAlias(files: {"a.ts": "namespace P { }\nimport p = P;\nvar q;\n", "b.ts": "function p() {}\n"}, unit: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptAlias(files: {"a.ts": "namespace P { }\nimport p = P;\nvar q;\n", "b.ts": "interface p {}\n"}, unit: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptAlias(files: {"a.ts": "var p;\n", "b.ts": "namespace P { }\nimport p = P;\nvar q;\n"}, unit: "b.ts", code: "\"use strict\";\nvar q;"),
  ScriptAlias(files: {"a.ts": "namespace P { }\nimport p = P;\nvar p;\n"}, unit: "a.ts", code: "\"use strict\";\nvar p;"),
] {
  let project = whole_project(row.files)
  guard let file = project.sources.get(row.unit) else { assert false, row.unit; continue }
  if let Ok(output) = printer.emit(file, false, exports.proven_bindings(project, file)) { assert output.code == row.code, row.unit } else { assert false, row.unit }
}

## An enum member initializer folds members of a same-named enum and constants declared by another script in the program, as tsc does across scripts.
type CrossEnum = {files: Map[Str], unit: Str, code: Str}
for row in [
  CrossEnum(files: {"a.ts": "enum E { A, B }\n", "b.ts": "enum E { C = E.A }\n"}, unit: "b.ts", code: "\"use strict\";\nvar E;\n(function (E) { E[E[\"C\"] = 0] = \"C\"; })(E || (E = {}));"),
  CrossEnum(files: {"a.ts": "enum E { A, B }\n", "b.ts": "enum E { C = E.A }\n"}, unit: "a.ts", code: "\"use strict\";\nvar E;\n(function (E) { E[E[\"A\"] = 0] = \"A\"; E[E[\"B\"] = 1] = \"B\"; })(E || (E = {}));"),
  CrossEnum(files: {"c.ts": "const d = 'd';\n", "d.ts": "enum F { D = d }\n"}, unit: "d.ts", code: "\"use strict\";\nvar F;\n(function (F) { F[\"D\"] = \"d\"; })(F || (F = {}));"),
] {
  let project = whole_project(row.files)
  guard let file = project.sources.get(row.unit) else { assert false, row.unit; continue }
  if let Ok(output) = printer.emit(file, false, exports.proven_bindings(project, file)) { assert output.code == row.code, row.unit } else { assert false, row.unit }
}

## An export specifier naming a require import alias stays printed even though the alias declaration is erased.
for row in [
  Whole({"main.ts": "import x = require(\"something\");\nexport { x };\n"}, "export { x };"),
  Whole({"main.ts": "import B = require(\"./b\");\nexport { B };\n"}, "export { B };"),
  Whole({"main.ts": "import n2 = require('file2');\nexport { n2 };\nexport { n2 as n3 };\n"}, "export { n2 };\nexport { n2 as n3 };"),
] {
  let printed = whole_emit(row.files)
  assert printed == row.code, row.files["main.ts"]
}

## An import alias merged with a local uninstantiated namespace keeps a value meaning when its target is a const enum, so an export specifier and an importing module keep the name.
for row in [
  Whole({"main.ts": "import { Enum } from \"./merge.ts\";\nEnum.One;\n", "merge.ts": "import { Enum } from \"./enum.ts\";\nnamespace Enum { export type Foo = number; }\nexport { Enum };\n", "enum.ts": "export const enum Enum { One = 1 }"}, "import { Enum } from \"./merge.ts\";\n1;"),
  Whole({"main.ts": "import { Enum } from \"./enum.ts\";\nnamespace Enum { export type Foo = number; }\nexport { Enum };\n", "enum.ts": "export const enum Enum { One = 1 }"}, "export { Enum };"),
] {
  let printed = whole_emit(row.files)
  assert printed == row.code, row.files["main.ts"]
}

## A type-only import of a const enum still inlines its member values and erases the import.
assert whole_emit({"main.ts": "import type { SymbolFlags } from \"./a.ts\";\nSymbolFlags.Type;\n", "a.ts": "const enum SymbolFlags { Type = \"Type\" }\nexport { SymbolFlags };\n"}) == "\"Type\";\nexport {};"

## A module whose export assignment resolves to a type-only alias has no value, so a default or namespace import of it is elided.
for row in [
  Whole({"main.ts": "import types from \"./b.d.ts\";\nnew types.A();\n", "b.d.ts": "import type * as types from \"./a.d.ts\";\nexport = types;\n", "a.d.ts": "export declare class A {}\n"}, "new types.A();\nexport {};"),
  Whole({"main.ts": "import * as types from \"./b.d.ts\";\nnew types.A();\n", "b.d.ts": "import type * as types from \"./a.d.ts\";\nexport = types;\n", "a.d.ts": "export declare class A {}\n"}, "new types.A();\nexport {};"),
  Whole({"main.ts": "import a from \"./a.js\";\na();\n", "a.d.ts": "import mod = require(\"./mod\");\nexport = mod;\n", "mod.d.ts": "declare function fun(): void;\nexport default fun;\n"}, "import a from \"./a.js\";\na();"),
] {
  let printed = whole_emit(row.files)
  assert printed == row.code, row.files["main.ts"]
}

## An export assignment of a const enum or of an uninstantiated namespace carries the members of its module into the importer, and a type-only export assignment leaves nothing to keep.
for row in [
  Whole({"main.ts": "import K = require(\"./k\");\nK.One;\n", "k.ts": "const enum K { One, Two }\nexport = K;\n"}, "0;\nexport {};"),
  Whole({"main.ts": "import * as Foo from \"./foo\";\nexport = Foo.ConstEnumOnlyModule;\n", "foo.ts": "export namespace ConstEnumOnlyModule { export const enum ConstFooEnum { Some } }\n"}, "export {};"),
  Whole({"main.ts": "import Foo = require(\"./reexport\");\nfunction check(x: Foo.ConstFooEnum): void {\n  switch (x) { case Foo.ConstFooEnum.Some: break; }\n}\n", "reexport.ts": "import * as Foo from \"./foo\";\nexport = Foo.ConstEnumOnlyModule;\n", "foo.ts": "export namespace ConstEnumOnlyModule { export const enum ConstFooEnum { Some, Values } }\n"}, "function check(x) { switch (x) { case 0: break; } }\nexport {};"),
  Whole({"main.ts": "import * as ns from \"./m\";\nexport = ns;\n", "m.ts": "export interface T { a: number }\n"}, "import * as ns from \"./m.js\";"),
] {
  let printed = whole_emit(row.files)
  assert printed == row.code, row.files["main.ts"]
}

## A const enum declared inside an ambient global block in another file is inlined where it is referenced.
for row in [
  Whole({"main.ts": "export {};\nF.A;\n", "pkg.d.ts": "export {};\ndeclare global { const enum F { A, B } }\n"}, "0;\nexport {};"),
  Whole({"main.ts": "export {};\nF.B;\n", "pkg.d.ts": "export {};\ndeclare global { const enum F { A, B } }\n"}, "1;\nexport {};"),
] {
  let printed = whole_emit(row.files)
  assert printed == row.code, row.files["main.ts"]
}

## An import alias that references a type-only import resolves the member it names: a value member prints the alias where it is used or exported, and a type, const enum or bare namespace target is erased.
for row in [
  Whole({"main.ts": "import type * as a from \"./a.ts\";\nimport A = a.A;", "a.ts": "export class A {}"}, "export {};"),
  Whole({"main.ts": "import type * as a from \"./a.ts\";\nimport A = a.A;\nexport { A };", "a.ts": "export class A {}"}, "var A = a.A;\nexport { A };"),
  Whole({"main.ts": "import type * as a from \"./a.ts\";\nimport A = a.A;\nA;", "a.ts": "export class A {}"}, "var A = a.A;\nA;\nexport {};"),
  Whole({"main.ts": "import type * as a from \"./a.ts\";\nimport A = a.I;\nexport { A };", "a.ts": "export interface I {}"}, "export {};"),
  Whole({"main.ts": "import type * as a from \"./a.ts\";\nimport A = a.E;\nexport { A };", "a.ts": "export const enum E { One }"}, "export {};"),
  Whole({"main.ts": "import type * as a from \"./a.ts\";\nimport aa = a;\nexport { aa };", "a.ts": "export class A {}"}, "export {};"),
  Whole({"main.ts": "import type * as a from \"./a.ts\";\nimport A = a.A;\nimport aa = a;\nconst x = 0;\nexport { a, A, aa, x };", "a.ts": "export class A {}"}, "var A = a.A;\nconst x = 0;\nexport { A, x };"),
  Whole({"main.ts": "import * as b from \"./b\";\nimport A = b.a.A;\nexport { A };", "b.ts": "import type * as a from \"./a\";\nexport { a };\n", "a.ts": "export class A {}"}, "import * as b from \"./b.js\";\nvar A = b.a.A;\nexport { A };"),
  Whole({"main.ts": "import * as b from \"./b\";\nimport A = b.a.A;\nimport AA = b.A;\nimport x = b.x;\nconsole.log(x);\n", "b.ts": "import type * as a from \"./a\";\nimport A = a.A;\nconst x = 0;\nexport { a, A, x };\n", "a.ts": "export class A {}\n"}, "import * as b from \"./b.js\";\nvar x = b.x;\nconsole.log(x);"),
  Whole({"main.ts": "import * as b from \"./b\";\nimport A = b.A;\nexport { A };", "b.ts": "import type { A } from \"./a\";\nexport { A };\n", "a.ts": "export class A {}"}, "export {};"),
  Whole({"main.ts": "import * as b from \"./b\";\nimport A = b.A;\nexport { A };", "b.ts": "import type { A } from \"./a\";\nexport { A };\n", "c.ts": "export { A } from \"./b\";\n", "a.ts": "export class A {}"}, "export {};"),
  Whole({"main.ts": "import * as b from \"./b\";\nimport A = b.I;\nexport { A };", "b.ts": "import type { I } from \"./a\";\nexport { I };\n", "a.ts": "export interface I {}"}, "export {};"),
  Whole({"main.ts": "import * as b from \"./b\";\nexport import A = b.I;", "b.ts": "import type { I } from \"./a\";\nexport { I };\n", "a.ts": "export interface I {}"}, "export {};"),
  Whole({"main.ts": "import * as b from \"./b\";\nimport A = b.a;\nexport { A };", "b.ts": "import type * as a from \"./a\";\nexport { a };\n", "a.ts": "export class A {}"}, "export {};"),
  Whole({"main.ts": "import { A } from \"./b\";\nimport B = A;\nexport { B };", "b.ts": "import type { A } from \"./a\";\nexport { A };\n", "a.ts": "export class A {}"}, "var B = A;\nexport { B };"),
  Whole({"main.ts": "import { a } from \"./b\";\nimport A = a;\nexport { A };", "b.ts": "import type * as a from \"./a\";\nexport { a };\n", "a.ts": "export class A {}"}, "export {};"),
  Whole({"main.ts": "import { a } from \"./b\";\nimport A = a.A;\nexport { A };", "b.ts": "import type * as a from \"./a\";\nexport { a };\n", "a.ts": "export class A {}"}, "var A = a.A;\nexport { A };"),
  Whole({"main.ts": "import type { A } from \"./a.ts\";\nimport B = A;\nexport { B };", "a.ts": "export class A {}"}, "var B = A;\nexport { B };"),
  Whole({"main.ts": "import * as c from \"./c\";\nimport A = c.A;\nexport { A };", "b.ts": "import type { A } from \"./a\";\nexport { A };\n", "c.ts": "export { A } from \"./b\";\n", "a.ts": "export class A {}"}, "export {};"),
  Whole({"main.ts": "import * as y from \"interface\";\ny.a;\n", "modules.d.ts": "declare module \"interface\" {\n  interface Foo { x: number; }\n  export = Foo;\n}\n"}, "y.a;\nexport {};"),
  Whole({"main.ts": "import * as y from \"variable\";\ny.a;\n", "modules.d.ts": "declare module \"variable\" {\n  var Foo: { a: number; };\n  export = Foo;\n}\n"}, "import * as y from \"variable\";\ny.a;"),
  Whole({"main.ts": "import * as y from \"module\";\ny.a;\n", "modules.d.ts": "declare module \"module\" {\n  namespace Foo { export var a: number; }\n  export = Foo;\n}\n"}, "import * as y from \"module\";\ny.a;"),
  Whole({"main.ts": "import * as y from \"function\";\ny.a;\n", "modules.d.ts": "declare module \"function\" {\n  function foo(): void;\n  export = foo;\n}\n"}, "import * as y from \"function\";\ny.a;"),
] {
  let printed = whole_emit(row.files)
  assert printed == row.code, row.files["main.ts"]
}

## A default import records the name token span the project check anchors at.
let default_import = parse("import d, { a } from \"./b\";")
assert default_import.diagnostics.is_empty()
assert default_import.statements[0].name_span == model.Span(start: 7, end: 8)

## A default import reports TS1192 when its resolved target has no default export; synthetic defaults on declaration targets, explicit default exports, re-exports of default, export = and unresolved specifiers do not report.
type DefaultCase = {files: Map[Str], esm_packages: List[Str], reported: List[exports.DefaultDiagnostic]}
for row in [
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.ts": "export const a = 1;\n"}, esm_packages: [], reported: [exports.DefaultDiagnostic(unit: "main.ts", code: "TS1192", start: 7, message: "Module '\"./b\"' has no default export.")]),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.ts": "export default 1;\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.ts": "export default class A {}\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.ts": "export default function f() {}\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.ts": "export default interface I { a: number }\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.ts": "export default missing;\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d, { a } from \"./b\";\n", "b.ts": "export const a = 1;\n"}, esm_packages: [], reported: [exports.DefaultDiagnostic(unit: "main.ts", code: "TS1192", start: 7, message: "Module '\"./b\"' has no default export.")]),
  DefaultCase(files: {"main.ts": "import d, * as ns from \"./b\";\n", "b.ts": "export const a = 1;\n"}, esm_packages: [], reported: [exports.DefaultDiagnostic(unit: "main.ts", code: "TS1192", start: 7, message: "Module '\"./b\"' has no default export.")]),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.ts": "export * from \"./c\";\n", "c.ts": "export default 1;\n"}, esm_packages: [], reported: [exports.DefaultDiagnostic(unit: "main.ts", code: "TS1192", start: 7, message: "Module '\"./b\"' has no default export.")]),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.ts": "export { default } from \"./c\";\n", "c.ts": "export default 1;\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.ts": "export { x as default } from \"./c\";\n", "c.ts": "export const x = 1;\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.ts": "const x = 1;\nexport { x as default };\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.ts": "export * as default from \"./c\";\n", "c.ts": "export const x = 1;\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.ts": "export type { X as default } from \"./c\";\n", "c.ts": "export interface X { a: number }\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.d.ts": "export const a: number;\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.d.ts": "import d from \"./b\";\nexport declare const y: d;\n", "b.ts": "export const a = 1;\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.d.ts": "declare const z: number;\nexport = z;\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.d.ts": "export const __esModule: boolean;\nexport const a: number;\n"}, esm_packages: [], reported: [exports.DefaultDiagnostic(unit: "main.ts", code: "TS1192", start: 7, message: "Module '\"./b\"' has no default export.")]),
  DefaultCase(files: {"main.ts": "import d from \"./b.mjs\";\n", "b.d.mts": "export const a: number;\n"}, esm_packages: [], reported: [exports.DefaultDiagnostic(unit: "main.ts", code: "TS1192", start: 7, message: "Module '\"./b.mjs\"' has no default export.")]),
  DefaultCase(files: {"main.ts": "import d from \"./b.mjs\";\n", "b.d.mts": "declare const z: number;\nexport = z;\n"}, esm_packages: [], reported: [exports.DefaultDiagnostic(unit: "main.ts", code: "TS1192", start: 7, message: "Module '\"./b.mjs\"' has no default export.")]),
  DefaultCase(files: {"main.ts": "import d from \"./b.mjs\";\n", "b.mts": "export const a = 1;\n"}, esm_packages: [], reported: [exports.DefaultDiagnostic(unit: "main.ts", code: "TS1192", start: 7, message: "Module '\"./b.mjs\"' has no default export.")]),
  DefaultCase(files: {"main.ts": "import d from \"./b.cjs\";\n", "b.cts": "export const a = 1;\n"}, esm_packages: [], reported: [exports.DefaultDiagnostic(unit: "main.ts", code: "TS1192", start: 7, message: "Module '\"./b.cjs\"' has no default export.")]),
  DefaultCase(files: {"main.ts": "import d from \"./b.cjs\";\n", "b.d.cts": "export const a: number;\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d from \"./b\";\n", "b.ts": "declare const z: number;\nexport = z;\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d from \"pkg\";\n", "node_modules/pkg/index.d.ts": "export const a: number;\n"}, esm_packages: ["node_modules/pkg"], reported: [exports.DefaultDiagnostic(unit: "main.ts", code: "TS1192", start: 7, message: "Module '\"pkg\"' has no default export.")]),
  DefaultCase(files: {"main.ts": "import d from \"pkg\";\n", "node_modules/pkg/index.d.ts": "export const a: number;\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import d from \"./missing\";\n"}, esm_packages: [], reported: []),
  DefaultCase(files: {"main.ts": "import a from \"./b\";\nimport b, { c } from \"./b\";\n", "b.ts": "export const c = 1;\n"}, esm_packages: [], reported: [
    exports.DefaultDiagnostic(unit: "main.ts", code: "TS1192", start: 7, message: "Module '\"./b\"' has no default export."),
    exports.DefaultDiagnostic(unit: "main.ts", code: "TS1192", start: 28, message: "Module '\"./b\"' has no default export."),
  ]),
] {
  let project = whole_project(row.files, esm_packages: row.esm_packages)
  assert exports.default_diagnostics(project) == row.reported, row.files["main.ts"]
}

## A named specifier keeps the span of its imported or exported member name.
let named_import = parse("import { absent as x } from \"./b\";")
assert named_import.diagnostics.is_empty()
assert named_import.statements[0].name_span == model.Span(start: 9, end: 15)
let named_export = parse("export { absent as r } from \"./b\";")
assert named_export.diagnostics.is_empty()
assert named_export.statements[0].name_span == model.Span(start: 9, end: 15)

## A named import or re-export reports TS2305 at its member name when the resolved target module positively lacks that export.
type NamedCase = {files: Map[Str], manifests: Map[Str], reported: List[exports.NamedDiagnostic]}
for row in [
  NamedCase(files: {"main.ts": "import { absent } from \"./b\";\n", "b.ts": "export const a = 1;\n"}, manifests: {}, reported: [
    exports.NamedDiagnostic(unit: "main.ts", code: "TS2305", start: 9, message: "Module '\"./b\"' has no exported member 'absent'."),
  ]),
  NamedCase(files: {"main.ts": "import { absent as x } from \"./b\";\n", "b.ts": "export const a = 1;\n"}, manifests: {}, reported: [
    exports.NamedDiagnostic(unit: "main.ts", code: "TS2305", start: 9, message: "Module '\"./b\"' has no exported member 'absent'."),
  ]),
  NamedCase(files: {"main.ts": "import { default as d } from \"./b\";\n", "b.ts": "export const a = 1;\n"}, manifests: {}, reported: [
    exports.NamedDiagnostic(unit: "main.ts", code: "TS2305", start: 9, message: "Module '\"./b\"' has no exported member 'default'."),
  ]),
  NamedCase(files: {"main.ts": "import d, { absent } from \"./b\";\n", "b.ts": "export const a = 1;\n"}, manifests: {}, reported: [
    exports.NamedDiagnostic(unit: "main.ts", code: "TS2305", start: 12, message: "Module '\"./b\"' has no exported member 'absent'."),
  ]),
  NamedCase(files: {"main.ts": "import { a } from \"./b\";\n", "b.ts": "export const a = 1;\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "import { a as x } from \"./b\";\n", "b.ts": "export const a = 1;\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "import { T } from \"./b\";\nexport type A = T;\n", "b.ts": "export interface T { a: number }\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "import { a } from \"./b\";\n", "b.ts": "export { a } from \"./c\";\n", "c.ts": "export const a = 1;\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "import { a } from \"./b\";\n", "b.ts": "export * from \"./c\";\n", "c.ts": "export const a = 1;\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "import { absent } from \"./b\";\n", "b.ts": "export * from \"./c\";\n", "c.ts": "export const a = 1;\n"}, manifests: {}, reported: [
    exports.NamedDiagnostic(unit: "main.ts", code: "TS2305", start: 9, message: "Module '\"./b\"' has no exported member 'absent'."),
  ]),
  NamedCase(files: {"main.ts": "import type { absent } from \"./b\";\n", "b.ts": "export const a = 1;\n"}, manifests: {}, reported: [
    exports.NamedDiagnostic(unit: "main.ts", code: "TS2305", start: 14, message: "Module '\"./b\"' has no exported member 'absent'."),
  ]),
  NamedCase(files: {"main.ts": "import { type absent as x } from \"./b\";\n", "b.ts": "export const a = 1;\n"}, manifests: {}, reported: [
    exports.NamedDiagnostic(unit: "main.ts", code: "TS2305", start: 14, message: "Module '\"./b\"' has no exported member 'absent'."),
  ]),
  NamedCase(files: {"main.ts": "export { absent as r } from \"./b\";\n", "b.ts": "export const a = 1;\n"}, manifests: {}, reported: [
    exports.NamedDiagnostic(unit: "main.ts", code: "TS2305", start: 9, message: "Module '\"./b\"' has no exported member 'absent'."),
  ]),
  NamedCase(files: {"main.ts": "export { default } from \"./b\";\n", "b.ts": "export const a = 1;\n"}, manifests: {}, reported: [
    exports.NamedDiagnostic(unit: "main.ts", code: "TS2305", start: 9, message: "Module '\"./b\"' has no exported member 'default'."),
  ]),
  NamedCase(files: {"main.ts": "export type { absent as r } from \"./b\";\n", "b.ts": "export const a = 1;\n"}, manifests: {}, reported: [
    exports.NamedDiagnostic(unit: "main.ts", code: "TS2305", start: 14, message: "Module '\"./b\"' has no exported member 'absent'."),
  ]),
  NamedCase(files: {"main.ts": "export { a as r } from \"./b\";\n", "b.ts": "export const a = 1;\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "import * as ns from \"./b\";\n", "b.ts": "export {};\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "import { absent } from \"./missing\";\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "import { absent } from \"./b\";\n", "b.ts": "const a = 1;\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "export const a = 1;\n", "main.d.ts": "import { absent } from \"./main\";\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "export { absent };\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "import type d from \"./b\";\n", "b.ts": "export const a = 1;\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "import { absent } from \"pkg\";\n", "node_modules/pkg/index.d.ts": "export const a: number;\n"}, manifests: {}, reported: [
    exports.NamedDiagnostic(unit: "main.ts", code: "TS2305", start: 9, message: "Module '\"pkg\"' has no exported member 'absent'."),
  ]),
  NamedCase(files: {"main.ts": "import { default as d } from \"./b\";\n", "b.d.ts": "export const a: number;\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "import { default as d } from \"./b.mjs\";\n", "b.d.mts": "export const a: number;\n"}, manifests: {}, reported: [
    exports.NamedDiagnostic(unit: "main.ts", code: "TS2305", start: 9, message: "Module '\"./b.mjs\"' has no exported member 'default'."),
  ]),
  NamedCase(files: {"main.ts": "import { absent } from \"./b\";\n", "b.ts": "const absent = 1;\nexport const a = 1;\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "import { fooBar } from \"./b\";\n", "b.ts": "export const fooBaz = 1;\n"}, manifests: {}, reported: []),
  NamedCase(files: {"main.ts": "import { a } from \"./b\";\n", "b.ts": "export const a = 1;\ndeclare module \"x\" { export const y: number; }\n"}, manifests: {}, reported: []),
  NamedCase(files: {
    "main.ts": "import type { RequireInterface } from \"pkg\" with { \"resolution-mode\": \"require\" };\nimport type { RequireInterface as R } from \"pkg\" with { \"resolution-mode\": \"foobar\" };\nimport {type RequireInterface as Req} from \"pkg\" with { \"resolution-mode\": \"require\" };\n",
    "node_modules/pkg/import.d.ts": "export interface ImportInterface {}\n",
    "node_modules/pkg/require.d.ts": "export interface RequireInterface {}\n",
  }, manifests: {"node_modules/pkg/package.json": "{\"name\":\"pkg\",\"exports\":{\"import\":\"./import.js\",\"require\":\"./require.js\"}}"}, reported: [
    exports.NamedDiagnostic(unit: "main.ts", code: "TS2305", start: 97, message: "Module '\"pkg\"' has no exported member 'RequireInterface'."),
    exports.NamedDiagnostic(unit: "main.ts", code: "TS2305", start: 183, message: "Module '\"pkg\"' has no exported member 'RequireInterface'."),
  ]),
] {
  let project = whole_project(row.files, manifests: row.manifests)
  assert exports.named_diagnostics(project) == row.reported, row.files["main.ts"]
}

## An import alias that resolves to a declaration imported using import type reports TS1380 at its root name.
type ImportEqualsCase = {files: Map[Str], reported: List[exports.ImportEqualsDiagnostic]}
for row in [
  ImportEqualsCase({"a.ts": "export class A {}\n", "b.ts": "import type * as a from \"./a\";\nimport A = a.A;\nimport aa = a;\nexport { a, A };\n"}, [
    exports.ImportEqualsDiagnostic(unit: "b.ts", code: "TS1380", start: 42, message: alias_message),
    exports.ImportEqualsDiagnostic(unit: "b.ts", code: "TS1380", start: 59, message: alias_message),
  ]),
  ImportEqualsCase({"a.ts": "export class A {}\n", "b.ts": "import type * as a from \"./a\";\nimport A = a.A;\nconst x = 0;\nexport { a, A, x };\n", "c.ts": "import * as b from \"./b\";\nimport A = b.a.A;\nimport AA = b.A;\nimport x = b.x;\n"}, [
    exports.ImportEqualsDiagnostic(unit: "b.ts", code: "TS1380", start: 42, message: alias_message),
    exports.ImportEqualsDiagnostic(unit: "c.ts", code: "TS1380", start: 37, message: alias_message),
  ]),
  ImportEqualsCase({"main.ts": "import type { X } from \"./a\";\nimport Y = X;\n", "a.ts": "export interface X {}\n"}, [
    exports.ImportEqualsDiagnostic(unit: "main.ts", code: "TS1380", start: 41, message: alias_message),
  ]),
  ImportEqualsCase({"main.ts": "import * as ns from \"./a\";\nimport A = ns.A;\n", "a.ts": "export class A {}\n"}, []),
  ImportEqualsCase({"main.ts": "namespace N { export type T = 1; }\nimport t = N.T;\nexport {};\n"}, []),
  ImportEqualsCase({"main.ts": "import * as b from \"./b\";\nimport x = b.x;\n", "b.ts": "export const x = 1;\n"}, []),
  ImportEqualsCase({"main.ts": "import type * as a from \"./missing\";\nimport A = a.A;\n"}, []),
] {
  let project = whole_project(row.files)
  assert exports.import_equals_diagnostics(project) == row.reported, row.files["main.ts"] ?? row.files["b.ts"]
}

## Script files share one global scope in file name order: an entity alias whose type-only target a value declaration turns into a value prints as a `var` binding, while a same-file value with the alias name or an earlier value with it keeps the alias erased.
type ScriptCase = {files: Map[Str], file: Str, code: Str}
for row in [
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "namespace Q {}\nimport q = Q;\nvar p;\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "namespace Q {}\nimport q = Q;\nvar p;\n"}, file: "b.ts", code: "\"use strict\";\nvar p;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\n", "b.ts": "var p;\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
  ScriptCase({"a.ts": "var p;\n", "b.ts": "namespace P {}\nimport p = P;\n"}, file: "b.ts", code: "\"use strict\";"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar p;\n"}, file: "a.ts", code: "\"use strict\";\nvar p;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar P = 1;\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar P = 1;"),
  ScriptCase({"a.ts": "const enum E { A }\nimport e = E;\n", "b.ts": "var e = 1;\n"}, file: "a.ts", code: "\"use strict\";"),
  ScriptCase({"a.ts": "namespace P { export namespace Q {} }\nimport q = P.Q;\n", "b.ts": "var q = 1;\n"}, file: "a.ts", code: "\"use strict\";\nvar q = P.Q;"),
  ScriptCase({"a.ts": "namespace P { export namespace Q {} }\nimport q = P.Q;\n", "b.ts": "var Q = 1;\n"}, file: "a.ts", code: "\"use strict\";"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\n", "b.ts": "namespace p {}\n"}, file: "a.ts", code: "\"use strict\";"),
  ScriptCase({"a.ts": "namespace P {}\nvar P = 1;\n", "b.ts": "import s = P;\n"}, file: "b.ts", code: "\"use strict\";\nvar s = P;"),
  ScriptCase({"a.ts": "namespace P { export namespace Q {} }\nimport q = P.Q;\n", "b.ts": "var q = 1;\n", "c.ts": "import s = P.Q;\n"}, file: "c.ts", code: "\"use strict\";\nvar s = P.Q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "declare namespace p { var x: number; }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "declare module p { var x: number; }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.ts": "declare namespace P { var x: number; }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\n", "b.ts": "declare module P { var x: number; }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "declare namespace p { interface I {} }\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "declare namespace p { }\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\n", "b.ts": "import p = P;\nvar q;\n"}, file: "b.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "declare namespace P { interface I {} }\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\nvar q;\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\nvar q;\n", "b.ts": "declare namespace P { interface I {} }\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "type P = number;\nimport p = P;\nvar q;\n", "b.ts": "declare namespace P { interface I {} }\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\nvar q;\n", "b.ts": "namespace P { export interface I {} }\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "declare namespace P { const enum E { A } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "declare namespace P { const enum E { A } }\n", "b.ts": "import p = P;\nvar q;\n"}, file: "b.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "declare namespace P { const enum E { A } }\n", "b.ts": "namespace P {}\n", "c.ts": "import p = P;\nvar q;\n"}, file: "c.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\n", "b.ts": "declare namespace P { const enum E { A } }\n", "c.ts": "import p = P;\nvar q;\n"}, file: "c.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "interface P {}\n", "b.ts": "declare namespace P { const enum E { A } }\n", "c.ts": "import p = P;\nvar q;\n"}, file: "c.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "declare namespace P { const enum E { A } }\n", "b.ts": "interface P {}\n", "c.ts": "import p = P;\nvar q;\n"}, file: "c.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P { const enum E { A } }\n", "b.ts": "import p = P;\nvar q;\n"}, file: "b.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "declare namespace P { const enum E { A } }\nimport p = P;\nvar q;\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P { export namespace Q {} }\nimport p = P.Q;\nvar q;\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P { export namespace Q {} }\nimport p = P.Q;\nvar q;\n", "b.ts": "namespace P { export namespace Q { export var x = 1; } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P.Q;\nvar q;"),
  ScriptCase({"a.ts": "namespace P { export namespace Q { const enum E { A } } }\nimport p = P.Q;\nvar q;\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P { export namespace Q {} }\n", "b.ts": "import p = P.Q;\nvar q;\n"}, file: "b.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "declare namespace P { namespace Q { var x: number } }\n", "b.ts": "import p = P.Q;\nvar q;\n"}, file: "b.ts", code: "\"use strict\";\nvar p = P.Q;\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "declare namespace p { const enum E { A } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "namespace p { const enum E { A } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "namespace p { export const enum E { A } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "namespace p { namespace q { const enum E { A } } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "namespace p { const enum E { A } }\n", "b.ts": "namespace P {}\nimport p = P;\nvar q;\n"}, file: "b.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "namespace p { }\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "namespace p { type T = number }\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.ts": "namespace P { const enum E { A } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "export {};\ndeclare global { namespace p { var x: number; } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "export {};\ndeclare global { var p: number; }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "export {};\ndeclare global { namespace p { const enum E { A } } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "export {};\ndeclare global { enum p { A } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "export {};\ndeclare global { function p(): void; }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "export {};\ndeclare global { class p {} }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.d.ts": "export {};\ndeclare global { namespace p { var x: number; } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "export {};\ndeclare global { namespace p { interface I {} } }\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "export {};\ndeclare global { const enum p { A } }\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "b.ts": "declare global { namespace p { var x: number; } }\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.ts": "export {};\ndeclare global { namespace P { var x: number; } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.ts": "export {};\ndeclare global { var P: number; }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.ts": "export {};\ndeclare global { namespace P { interface I {} } }\n"}, file: "a.ts", code: "\"use strict\";"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.ts": "export {};\ndeclare global { const enum P { A } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.ts": "export {};\ndeclare global { namespace P { const enum E { A } } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.d.ts": "export {};\ndeclare global { namespace P { const enum E { A } } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
  ScriptCase({"a.ts": "type P = number;\nimport p = P;\n", "b.ts": "export {};\ndeclare global { namespace P { interface I {} } }\n"}, file: "a.ts", code: "\"use strict\";"),
  ScriptCase({"a.ts": "import p = P;\nvar q;\n", "b.ts": "export {};\ndeclare global { const enum P { A } }\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.d.ts": "declare namespace P { interface I {} }\n"}, file: "a.ts", code: "\"use strict\";"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.d.ts": "declare namespace P { }\n"}, file: "a.ts", code: "\"use strict\";"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.d.ts": "declare namespace P { export interface I {} }\n"}, file: "a.ts", code: "\"use strict\";"),
  ScriptCase({"a.ts": "type P = number;\nimport p = P;\n", "b.d.ts": "declare namespace P { interface I {} }\n"}, file: "a.ts", code: "\"use strict\";"),
  ScriptCase({"a.ts": "import p = P;\nvar q;\n", "b.d.ts": "declare namespace P { interface I {} }\n"}, file: "a.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.d.ts": "declare namespace P { var x: number }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.d.ts": "declare namespace P { const enum E { A } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.d.ts": "declare namespace P { export const x: number }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.d.ts": "declare namespace P { export const enum E { A } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
  ScriptCase({"a.ts": "declare namespace P { interface I {} }\n", "b.ts": "interface P {}\nimport p = P;\n"}, file: "b.ts", code: "\"use strict\";"),
  ## Script globals follow sorted file names, so z.ts is the later file.
  ScriptCase({"z.ts": "namespace P {}\nimport p = P;\nvar q;\n", "a.ts": "var p;\n"}, file: "z.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "z.ts": "var p;\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"z.ts": "namespace P {}\nimport p = P;\nvar q;\n", "a.ts": "declare namespace p { var x: number; }\n"}, file: "z.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P {}\nimport p = P;\nvar q;\n", "z.ts": "declare namespace p { var x: number; }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ## A const-enum-only namespace target merged before another script's values elides the alias as tsc does.
  ScriptCase({"a.ts": "namespace P { const enum E { A } }\n", "b.ts": "var P = 1;\n", "c.ts": "import p = P;\nvar q;\n"}, file: "c.ts", code: "\"use strict\";\nvar q;"),
  ScriptCase({"a.ts": "namespace P { const enum E { A } }\n", "b.ts": "var P = 1;\n", "c.ts": "interface P {}\nimport p = P;\n"}, file: "c.ts", code: "\"use strict\";"),
  ScriptCase({"a.ts": "namespace P { const enum E { A } }\n", "b.ts": "class P {}\n", "c.ts": "interface P {}\nimport p = P;\n"}, file: "c.ts", code: "\"use strict\";"),
  ScriptCase({"a.ts": "namespace P { const enum E { A } }\n", "b.ts": "interface P {}\nimport p = P;\n", "c.ts": "var P = 1;\n"}, file: "b.ts", code: "\"use strict\";"),
  ScriptCase({"a.ts": "namespace P { const enum E { A } }\n", "b.ts": "declare namespace P { var x: number }\n", "c.ts": "import p = P;\nvar q;\n"}, file: "c.ts", code: "\"use strict\";\nvar p = P;\nvar q;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.ts": "var P = 1;\n", "c.ts": "namespace P { const enum E { A } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
  ScriptCase({"a.ts": "interface P {}\nimport p = P;\n", "b.ts": "class P {}\n", "c.ts": "namespace P { const enum E { A } }\n"}, file: "a.ts", code: "\"use strict\";\nvar p = P;"),
] {
  let project = whole_project(row.files)
  guard let file = project.sources.get(row.file) else { assert false, row.file; continue }
  if let Ok(output) = printer.emit(file, false, exports.proven_bindings(project, file)) {
    assert output.code == row.code, row.file + ": " + output.code
  } else {
    assert false, row.file
  }
}

print "re-export tests passed"
