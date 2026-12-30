use src.checker.environment
use src.checker.environment_cache
use src.checker.environment_codec
use src.core.model
use src.parser.parser
use src.project.program

const index_key = "index-key"
let whole_box: Map[Any] = {n: "Box", k: "iface"}
let whole_box2: Map[Any] = {n: "Box", k: "iface2"}
let whole_fn: Map[Any] = {n: "fn", k: "fn"}
let whole_file: Map[Any] = {n: "lib.a.d.ts", t: [whole_box, whole_box2], a: [], d: [whole_fn]}

const lib_text = "declare var alpha: number;\ninterface Beta {}\ntype Gamma = string;\n"
const heritage_text = "interface Base { base(): void; }\ninterface Derived extends Base { extra: number; }\ninterface Loose extends Missing { own: number; }\n"
const member_text = "interface Object {\n  toString(): string;\n  hasOwnProperty(v: string): boolean;\n}\ninterface Function {\n  apply(thisArg: any): any;\n  readonly name: string;\n}\ninterface Box<T> {\n  value: T;\n  label?: string;\n  get(key: string): T;\n  put(item: T): void;\n  readonly items: T[];\n  [key: string]: T;\n  (item: T): void;\n  new (item: T): Box<T>;\n  map<U>(fn: (value: T) => U): Box<U>;\n  readonly: string;\n}\n"
const project_lib_text = "declare var Error: any;\n"
const project_stubs = "declare module 'v' {\n  export function run(fn: () => void): void;\n}\n"
const project_main = "import { run } from 'v';\nrun(() => {\n  const e = new Error('x');\n  const m: string = e.message;\n});\n"
const typed_lib_text = r"""interface String {
  length: number;
  slice(start?: number, end?: number): string;
  normalize(form?: string): string;
}
interface Array<T> {
  length: number;
  push(...items: T[]): number;
  map<U>(callbackfn: (value: T, index: number, array: T[]) => U): U[];
}
interface Promise<T> {
  then<TResult1 = T>(onfulfilled?: (value: T) => TResult1): Promise<TResult1>;
}
interface PromiseConstructor {
  resolve<T>(value: T): Promise<T>;
}
interface JSON {
  parse(text: string): any;
}
interface Error {
  name: string;
  message: string;
  stack?: string;
}
interface ErrorConstructor {
  new (message?: string): Error;
  (message?: string): Error;
}
interface Map<K, V> {
  get(key: K): V | undefined;
  set(key: K, value: V): this;
}
interface MapConstructor {
  new <K, V>(): Map<K, V>;
}
declare var JSON: JSON;
declare var Error: ErrorConstructor;
declare var Promise: PromiseConstructor;
declare var Map: MapConstructor;
"""
const typed_stubs = "declare module 'v' {\n  export function run(fn: () => void): void;\n}\n"
const typed_clean = "import { run } from 'v';\nrun(() => {\n  let s = 'abc';\n  const part: string = s.normalize();\n  const xs: number[] = [];\n  xs.push(1);\n  const ys: string[] = xs.map((v: number): string => 'x');\n  JSON.parse('{}');\n  const e = new Error('x');\n  const m: string = e.message;\n  const p: Promise<string> = Promise.resolve('x');\n  const q: Promise<number> = p.then((v: string): number => v.length);\n  const m2 = new Map<string, number>();\n  const got: number | undefined = m2.get('a');\n});\n"
const typed_bad_member = "import { run } from 'v';\nrun(() => {\n  let s = 'abc';\n  const n: number = s.normalize();\n});\n"
const typed_bad_nonmember = "import { run } from 'v';\nrun(() => {\n  let s = 'abc';\n  s.nope;\n});\n"
const typed_bad_push = "import { run } from 'v';\nrun(() => {\n  const xs: number[] = [];\n  xs.push('x');\n});\n"
const typed_bad_json = "import { run } from 'v';\nrun(() => {\n  JSON.parse(1);\n});\n"
const typed_bad_error = "import { run } from 'v';\nrun(() => {\n  const e = new Error('x');\n  const m: number = e.message;\n});\n"
const typed_bad_promise = "import { run } from 'v';\nrun(() => {\n  const p: Promise<string> = Promise.resolve('x');\n  const q: Promise<number> = p.then((v: string): string => v);\n});\n"
const typed_bad_map = "import { run } from 'v';\nrun(() => {\n  const m = new Map<string, number>();\n  m.get(1);\n});\n"
const typed_unchecked = "import { run } from 'v';\nrun(() => {\n  const m = new Map<string, number>();\n  const z: number = m.get('a');\n});\n"

const shaped_lib_text = r"""interface Base<T> { tag: T }
interface Box<T extends number> extends Base<T> {
  value: T;
  label?: string;
  get(key: string): T | null;
  readonly list: ReadonlyArray<T>;
  new (x: number): Box<T>;
  (value: T): void;
  [key: string]: T;
}
type Pair<T> = [T, T?];
type Fn = <U>(u: U) => U;
type Map<T> = { [K in keyof T]?: T[K] };
type Cond<T> = T extends string ? "yes" : never;
type Lit = "a" | 1 | true | null;
type Tpl = `a${string}b`;
declare function id(x: number): number;
interface Window { readonly self: Window }
"""

pure sourced(name: Str, text: Str) -> model.Source {
  model.Source(id: model.FileId(0), name:, text:)
}

pure sorted_members(env: environment.Environment, name: Str) -> List[Str] {
  environment.members_of(env, name) ?? [] |> sort()
}
let lib_shaped = [sourced("lib.a.d.ts", shaped_lib_text)]
let lib_a = [sourced("lib.a.d.ts", lib_text)]
let lib_same = [sourced("lib.a.d.ts", lib_text)]
let lib_renamed = [sourced("lib.b.d.ts", lib_text)]
let lib_changed = [sourced("lib.a.d.ts", "declare var alpha: number;\ntype Delta = string;\n")]
let lib_pair = [sourced("lib.a.d.ts", "declare var alpha: number;\n"), sourced("lib.b.d.ts", "declare let beta: number;\n")]
let lib_swapped = [sourced("lib.b.d.ts", "declare let beta: number;\n"), sourced("lib.a.d.ts", "declare var alpha: number;\n")]

let key_a = environment_cache.key(lib_a)
assert key_a == environment_cache.key(lib_same), "same closure names and contents share a key"
assert key_a.byte_len() == 64, "the key is a sha256 hex digest"
assert key_a != environment_cache.key(lib_renamed), "a renamed lib file changes the key"
assert key_a != environment_cache.key(lib_changed), "changed lib content changes the key"
assert environment_cache.key(lib_pair) != environment_cache.key(lib_swapped), "library order is part of the key"
assert environment_cache.key([]) == environment_cache.key([]), "an empty closure has one key"

let scope_env = environment.scan(lib_a)
let encoded = environment_cache.encode(scope_env, key_a)?
let decoded = environment_cache.decode(encoded, key_a)
if let back = decoded {
  assert environment.value_known(back, "alpha") and environment.type_known(back, "Beta") and environment.type_known(back, "Gamma")
  assert (back.values.keys() |> sort()) == ["alpha"]
  assert (back.types.keys() |> sort()) == ["Beta", "Gamma"]
  assert back.values.keys().len() == scope_env.values.keys().len()
  assert back.types.keys().len() == scope_env.types.keys().len()
} else {
  assert false, "an artifact decodes under its own key"
}
assert environment_cache.encode(environment.scan(lib_same), key_a)? == encoded, "identical environments encode identically"
assert environment_cache.decode(encoded, environment_cache.key(lib_changed)) == null, "an artifact under another key is a miss"
assert environment_cache.decode("not json", key_a) == null
assert environment_cache.decode("{}", key_a) == null
assert environment_cache.decode("{\"format\":1,\"key\":\"" + key_a + "\",\"values\":[\"alpha\"]}", key_a) == null
let current_format = f"\"format\":{environment_cache.format_version}"
let stale_format = encoded.replace(current_format, with: "\"format\":999")
let previous_format = encoded.replace(current_format, with: "\"format\":2")
assert previous_format != encoded and environment_cache.decode(previous_format, key_a) == null, "a v2 environment artifact on disk is a miss"
let v3_format = encoded.replace(current_format, with: "\"format\":3")
assert v3_format != encoded and environment_cache.decode(v3_format, key_a) == null, "a v3 environment artifact on disk is a miss"
let v4_format = encoded.replace(current_format, with: "\"format\":4")
assert v4_format != encoded and environment_cache.decode(v4_format, key_a) == null, "a v4 environment artifact on disk is a miss"
let v5_format = encoded.replace(current_format, with: "\"format\":5")
assert v5_format != encoded and environment_cache.decode(v5_format, key_a) == null, "a v5 environment artifact on disk is a miss"

## The environment indexes every declared interface's member names; a scan and a parsed model agree and the artifact round-trips them.
let member_lib = [sourced("lib.members.d.ts", member_text)]
let member_env = environment.scan(member_lib)
assert sorted_members(member_env, "Object") == ["hasOwnProperty", "toString"], "Object interface members are scanned"
assert sorted_members(member_env, "Function") == ["apply", "name"], "Function interface members are scanned"
assert sorted_members(member_env, "Box") == ["get", "items", "label", "map", "put", "readonly", "value"], "generic interface members skip modifiers and nested signatures"
assert environment.members_of(member_env, "Absent") == null, "an undeclared interface has no member table"
let member_key = environment_cache.key(member_lib)
let member_encoded = environment_cache.encode(member_env, member_key)?
let member_back = environment_cache.decode(member_encoded, member_key)
if let restored = member_back {
  assert (restored.type_members.keys() |> sort()) == (member_env.type_members.keys() |> sort()), "the artifact round-trips the indexed interface names"
  assert (environment.members_of(restored, "Box") ?? []) == (environment.members_of(member_env, "Box") ?? []), "the artifact round-trips interface member lists"
} else {
  assert false, "an environment with interface members decodes"
}
let parsed_member_roots = [parser.parse(sourced("lib.members.d.ts", member_text))]
let parsed_member_env = environment.from_parsed(parsed_member_roots)
assert sorted_members(parsed_member_env, "Object") == sorted_members(member_env, "Object"), "parsed declarations and text scanning agree on Object members"
assert sorted_members(parsed_member_env, "Box") == sorted_members(member_env, "Box"), "parsed declarations and text scanning agree on interface members"

## Interface heritage: complete_members walks declared base interfaces and refuses an interface whose base is not indexed.
let heritage_env = environment.scan([sourced("lib.heritage.d.ts", heritage_text)])
let heritage_members = environment.complete_members(heritage_env, "Derived")
if let found = heritage_members {
  assert "base" in found and "extra" in found, "complete_members walks declared base interfaces"
} else {
  assert false, "a declared base interface resolves"
}
assert environment.complete_members(heritage_env, "Loose") == null, "an interface over an unindexed base is incomplete"
let heritage_parsed = environment.from_parsed([parser.parse(sourced("lib.heritage.d.ts", heritage_text))])
let parsed_derived = environment.complete_members(heritage_parsed, "Derived")
if let found = parsed_derived {
  assert "base" in found and "extra" in found, "parsed declarations walk base interfaces"
} else {
  assert false, "parsed declarations resolve a declared base interface"
}
assert environment.complete_members(heritage_parsed, "Loose") == null, "parsed declarations refuse an unindexed base"
assert stale_format != encoded
assert environment_cache.decode(stale_format, key_a) == null, "a differently versioned artifact is a miss"
let wrong_key = encoded.replace(key_a, with: environment_cache.key(lib_changed))
assert wrong_key != encoded
assert environment_cache.decode(wrong_key, key_a) == null

## The declarations artifact holds the parsed interface templates and type aliases and decodes back to equal model values.
let shaped_files = environment_codec.files(lib_shaped)
assert shaped_files.len() == 1 and shaped_files[0].interfaces.len() == 3 and shaped_files[0].aliases.len() == 6
let shaped_key = environment_cache.key(lib_shaped)
let shaped_types = environment_cache.encode_types(shaped_files, shaped_key)?
assert !shaped_types.is_empty()
if let back = environment_cache.decode_types(shaped_types, shaped_key) {
  assert back.len() == shaped_files.len() and back[0] == shaped_files[0], "decoded declarations equal the parsed model"
  assert environment_cache.template_of(back, "Box") == environment_cache.template_of(shaped_files, "Box")
  assert environment_cache.alias_of(back, "Cond") == environment_cache.alias_of(shaped_files, "Cond")
  assert environment_cache.template_of(back, "Missing") == null and environment_cache.alias_of(back, "Missing") == null
  assert environment_cache.interfaces(back).keys().len() == 3 and environment_cache.aliases(back).keys().len() == 6
  assert environment_cache.template_of(back, "Window") == environment_cache.template_of(shaped_files, "Window")
} else {
  assert false, "a declarations artifact decodes under its own key"
}
assert environment_cache.encode_types(shaped_files, shaped_key)? == shaped_types, "identical declarations encode identically"
assert environment_cache.decode_types(shaped_types, key_a) == null, "a declarations artifact under another key is a miss"
assert environment_cache.decode_types(shaped_types.replace(current_format, with: "\"format\":2"), shaped_key) == null, "a v2 declarations artifact on disk is a miss"
if let decls = environment_cache.index_files(environment_codec.encode_files(shaped_files)) {
  assert environment_cache.interface_named(decls, "Box") == environment_cache.template_of(shaped_files, "Box")
  assert environment_cache.alias_named(decls, "Cond") == environment_cache.alias_of(shaped_files, "Cond")
  assert environment_cache.type_named(decls, "Window") and !environment_cache.type_named(decls, "Missing")
  assert environment_cache.interface_named(decls, "Missing") == null and environment_cache.alias_named(decls, "Missing") == null and environment_cache.value_named(decls, "Missing") == null
} else {
  assert false, "the encoded declarations index by name"
}
let shaped_artifact = environment_cache.encode_types(shaped_files, shaped_key)?
if let decoded_decls = environment_cache.decode_declarations(shaped_artifact, shaped_key) {
  assert environment_cache.interface_named(decoded_decls, "Box") == environment_cache.template_of(shaped_files, "Box"), "a decoded declarations index reproduces the parsed template"
  assert environment_cache.alias_named(decoded_decls, "Cond") == environment_cache.alias_of(shaped_files, "Cond")
} else {
  assert false, "the declarations artifact decodes into an index"
}
assert environment_cache.decode_declarations(shaped_artifact, key_a) == null, "the declarations index enforces the key"
assert environment_cache.decode_declarations(shaped_artifact.replace("\"kind\":\"types\"", with: "\"kind\":\"env\""), shaped_key) == null
## Declaration files index declared functions as function-typed global values, round-tripping through the declarations artifact.
let function_lib = [model.Source(id: model.FileId(0), name: "lib.functions.d.ts", text: "declare function tick(handler: () => void, timeout?: number): number;\ndeclare function tick(handler: string): number;\n")]
let function_files = environment_codec.files(function_lib)
assert function_files.len() == 1 and function_files[0].values.len() == 2
let function_decls = environment_cache.parsed_declarations(function_lib)
let function_values = environment_cache.value_types(function_decls, "tick")
assert function_values.len() == 2
if let first = function_values.get(0) ?? null {
  assert first is .FunctionType(_, _, _)
  if let .FunctionType(_, parameters, _) = first { assert parameters.len() == 2 } else { assert false, "declared functions index as function types" }
} else {
  assert false, "declared functions index under their names"
}
if let function_index = environment_cache.index_files(environment_codec.encode_files(function_files)) {
  assert environment_cache.value_types(function_index, "tick").len() == 2
  assert environment_cache.value_named(function_index, "tick") != null
} else {
  assert false, "encoded declared functions index by name"
}
assert environment_cache.value_types(function_decls, "Missing").is_empty()
assert environment_cache.decode_declarations("not json", shaped_key) == null
assert environment_cache.decode_declarations(shaped_artifact.replace("\"k\":\"N\"", with: "\"k\":\"?\""), shaped_key) != null, "the index reads only row names"
assert environment_cache.decode_types(shaped_artifact.replace("\"k\":\"N\"", with: "\"k\":\"?\""), shaped_key) == null, "a malformed row invalidates full decoding"
assert environment_cache.decode_declarations(shaped_artifact.replace("\"n\":\"Box\"", with: "\"n\":7"), shaped_key) == null, "a row without a name invalidates the index"
assert environment_cache.decode_types(shaped_types, environment_cache.key(lib_changed)) == null
assert environment_cache.decode_types("not json", shaped_key) == null
assert environment_cache.decode_types("{}", shaped_key) == null
assert environment_cache.decode_types(encoded, key_a) == null, "an environment artifact is not a declarations artifact"
assert environment_cache.decode(shaped_types, shaped_key) == null, "a declarations artifact is not an environment artifact"
assert environment_cache.decode(encoded.replace("\"kind\":\"env\"", with: "\"kind\":\"types\""), key_a) == null, "an artifact of another kind is a miss"
assert environment_cache.decode(encoded.replace(",\"kind\":\"env\"", with: ""), key_a) == null, "an artifact without a kind is a miss"
assert environment_cache.decode_types(shaped_types.replace("\"kind\":\"types\"", with: "\"kind\":\"env\""), shaped_key) == null
let stale_types = shaped_types.replace(current_format, with: "\"format\":999")
assert stale_types != shaped_types and environment_cache.decode_types(stale_types, shaped_key) == null, "a differently versioned declarations artifact is a miss"
let wrong_types_key = shaped_types.replace(shaped_key, with: key_a)
assert wrong_types_key != shaped_types and environment_cache.decode_types(wrong_types_key, shaped_key) == null
let broken_row = shaped_types.replace("\"k\":\"N\"", with: "\"k\":\"?\"")
assert broken_row != shaped_types and environment_cache.decode_types(broken_row, shaped_key) == null, "a malformed declaration row is a miss"
let broken_field = shaped_types.replace("\"p\":[\"Base\"]", with: "\"p\":7")
assert broken_field != shaped_types and environment_cache.decode_types(broken_field, shaped_key) == null, "a malformed field is a miss"

p".work/tmp".mkdir()
let dir = fs.tempdir_in(p".work/tmp")?
let root = dir.host_path()?
let cache = fp"{root}/cache"
let entry = environment_cache.entry_path(cache, key_a)
let first = environment_cache.cached(cache, lib_a)?
assert environment.value_known(first, "alpha") and environment.type_known(first, "Beta")
assert entry.exists()?, "a miss stores the artifact"
assert entry.is_file()?
let stored = entry.read_text()?
assert environment_cache.decode(stored, key_a) != null

let second = environment_cache.cached(cache, lib_a)?
assert environment.value_known(second, "alpha") and environment.type_known(second, "Beta") and environment.type_known(second, "Gamma"), "a hit returns the scanned names"
assert entry.read_text()? == stored, "a hit leaves the artifact untouched"

let _ = entry.write_atomic("{\"format\":1")
let third = environment_cache.cached(cache, lib_a)?
assert environment.value_known(third, "alpha") and environment.type_known(third, "Beta"), "a corrupt artifact misses and scans"
let healed = entry.read_text()?
assert healed != "{\"format\":1" and environment_cache.decode(healed, key_a) != null, "a corrupt artifact is rewritten"

let stale = "{\"format\":999,\"key\":\"" + key_a + "\",\"values\":[],\"types\":[]}"
let _ = entry.write_atomic(stale)
let fourth = environment_cache.cached(cache, lib_a)?
assert environment.value_known(fourth, "alpha") and environment.type_known(fourth, "Beta"), "a mismatched artifact misses and scans"
let rewritten = entry.read_text()?
assert rewritten != stale and environment_cache.decode(rewritten, key_a) != null, "a mismatched artifact is rewritten"

## The declarations cache writes its own artifact on a miss, serves hits without rewriting and heals corrupt or differently versioned files.
let types_entry = environment_cache.declarations_path(cache, key_a)
let first_types = environment_cache.cached_types(cache, lib_a)?
assert first_types.len() == 1 and first_types[0].interfaces.len() == 1 and first_types[0].aliases.len() == 1
assert types_entry.exists()? and types_entry.is_file()?, "a declarations miss stores the artifact"
assert types_entry != entry
let stored_types = types_entry.read_text()?
assert environment_cache.decode_types(stored_types, key_a) != null
let second_types = environment_cache.cached_types(cache, lib_a)?
assert second_types.len() == 1 and second_types[0] == first_types[0], "a declarations hit returns the decoded model"
assert types_entry.read_text()? == stored_types, "a declarations hit leaves the artifact untouched"
let _ = types_entry.write_atomic("{\"format\":3")
let third_types = environment_cache.cached_types(cache, lib_a)?
assert third_types.len() == 1 and environment_cache.template_of(third_types, "Beta") != null, "a corrupt declarations artifact misses and parses"
let healed_types = types_entry.read_text()?
assert healed_types != "{\"format\":3" and environment_cache.decode_types(healed_types, key_a) != null, "a corrupt declarations artifact is rewritten"
let v2_declarations = "{\"format\":2,\"key\":\"" + key_a + "\",\"kind\":\"types\",\"values\":[],\"types\":[],\"declarations\":[]}"
let _ = types_entry.write_atomic(v2_declarations)
let fourth_types = environment_cache.cached_types(cache, lib_a)?
assert fourth_types.len() == 1 and environment_cache.template_of(fourth_types, "Beta") != null, "a v2 declarations artifact misses and parses"
let rewritten_types = types_entry.read_text()?
assert rewritten_types != v2_declarations and environment_cache.decode_types(rewritten_types, key_a) != null, "a v2 declarations artifact is rewritten as v3"
assert rewritten_types.find(f"\"format\":{environment_cache.format_version}") != null
let stored_env = json.decode(entry.read_text()?)?.require(Map[Any])?
assert environment_cache.decode(entry.read_text()?, key_a) != null and (stored_env.get("declarations") ?? null) == null, "the environment artifact carries no declarations"

let other_key = environment_cache.key(lib_changed)
let other_entry = environment_cache.entry_path(cache, other_key)
let other = environment_cache.cached(cache, lib_changed)?
assert other_key != key_a and other_entry.exists()? and other_entry != entry, "a different closure has its own artifact"
let other_types_entry = environment_cache.declarations_path(cache, other_key)
let other_types = environment_cache.cached_types(cache, lib_changed)?
assert other_types_entry.exists()? and other_types_entry != types_entry and environment_cache.alias_of(other_types, "Delta") != null and environment_cache.template_of(other_types, "Beta") == null
assert environment.value_known(other, "alpha") and !environment.type_known(other, "Beta") and environment.type_known(other, "Delta")
assert entry.read_text()? == stored
dir.close()

## Cached declarations serve an index of lazily decoded templates and heal stale formats.
let warm_cache = fp"{root}/warm-cache"
let warm_entry = environment_cache.declarations_path(warm_cache, shaped_key)
assert !warm_entry.exists()?, "no declarations artifact before a warm run"
let warm_first = environment_cache.cached_declarations(warm_cache, lib_shaped)?
assert warm_entry.exists()? and warm_entry.is_file()?, "a declarations miss writes the artifact"
assert environment_cache.interface_named(warm_first, "Box") == environment_cache.template_of(shaped_files, "Box")
let warm_stored = warm_entry.read_text()?
assert warm_stored.split("\n")[0].find("\"kind\":\"types-index\"") != null and warm_stored.find("\n---\n") != null, "the declarations artifact is line-indexed with chunks after the separator"
assert environment_cache.decode_declarations(warm_stored, key_a) == null, "a chunked declarations artifact under another key is a miss"
assert environment_cache.decode_declarations(warm_stored.replace("\"kind\":\"types-index\"", with: "\"kind\":\"other\""), shaped_key) == null
if let indexed = environment_cache.decode_declarations(warm_stored, shaped_key) {
  assert environment_cache.interface_named(indexed, "Box") == environment_cache.template_of(shaped_files, "Box"), "a chunked artifact decodes the requested template only"
  assert environment_cache.alias_named(indexed, "Cond") == environment_cache.alias_of(shaped_files, "Cond")
} else {
  assert false, "the chunked declarations artifact parses its index"
}
let warm_second = environment_cache.cached_declarations(warm_cache, lib_shaped)?
assert environment_cache.interface_named(warm_second, "Box") == environment_cache.interface_named(warm_first, "Box"), "a declarations hit decodes the same templates"
assert warm_entry.read_text()? == warm_stored, "a declarations hit leaves the artifact untouched"
let _ = warm_entry.write_atomic("{\"format\":2,\"key\":\"" + shaped_key + "\",\"kind\":\"types\",\"values\":[],\"types\":[],\"declarations\":[]}")
let warm_third = environment_cache.cached_declarations(warm_cache, lib_shaped)?
assert environment_cache.interface_named(warm_third, "Box") == environment_cache.interface_named(warm_first, "Box"), "a v2 declarations artifact misses and rebuilds"

let project_dir = fs.tempdir_in(p".work/tmp")?
let project_root = project_dir.host_path()?
let lib_folder = fp"{project_root}/lib"
lib_folder.mkdir()
let _ = fp"{lib_folder}/lib.es5.d.ts".write_atomic(project_lib_text)
let project = fp"{project_root}/project"
project.mkdir()
let _ = fp"{project}/main.ts".write_atomic(project_main)
let _ = fp"{project}/ambient.d.ts".write_atomic(project_stubs)
let _ = fp"{project}/tsconfig.json".write_atomic("{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"lib\":[\"es5\"]}}\n")
let project_source = model.Source(id: model.FileId(0), name: "lib.es5.d.ts", text: project_lib_text)
let project_key = environment_cache.key([project_source])
let project_cache = fp"{project_root}/env-cache"
let project_entry = environment_cache.entry_path(project_cache, project_key)
var first_clean = false
var second_clean = false
var corrupt_healed = false
var stale_healed = false
var no_lib_code = ""
var v2_healed = false
env ({XTS_LIB_DIR: f"{lib_folder}", XTS_ENV_CACHE: f"{project_cache}"}) {
  let first_check = program.directory(project, .Check)?
  first_clean = first_check.diagnostics.is_empty() and project_entry.exists()? and project_entry.is_file()?
  let second_check = program.directory(project, .Check)?
  second_clean = second_check.diagnostics.is_empty()
  let _ = project_entry.write_atomic("garbage")
  let third_check = program.directory(project, .Check)?
  let healed_text = project_entry.read_text()?
  corrupt_healed = third_check.diagnostics.is_empty() and healed_text != "garbage" and environment_cache.decode(healed_text, project_key) != null
  let _ = project_entry.write_atomic("{\"format\":999,\"key\":\"" + project_key + "\",\"values\":[],\"types\":[]}")
  let fourth_check = program.directory(project, .Check)?
  stale_healed = fourth_check.diagnostics.is_empty() and environment_cache.decode(project_entry.read_text()?, project_key) != null
  let _ = project_entry.write_atomic("{\"format\":2,\"key\":\"" + project_key + "\",\"kind\":\"env\",\"values\":[\"Error\"],\"types\":[]}")
  let fifth_check = program.directory(project, .Check)?
  v2_healed = fifth_check.diagnostics.is_empty() and environment_cache.decode(project_entry.read_text()?, project_key) != null and project_entry.read_text()?.find(f"\"format\":{environment_cache.format_version}") != null
}
env ({XTS_LIB_DIR: "", XTS_ENV_CACHE: f"{project_cache}"}) {
  let unchecked = program.directory(project, .Check)?
  for item in unchecked.diagnostics { no_lib_code = item.code }
}
assert first_clean, "a cold check scans the lib closure and writes its artifact"
assert second_clean, "a warm check hits the artifact and reports no diagnostics"
assert corrupt_healed, "a corrupt artifact misses, rescans and is rewritten"
assert stale_healed, "a version-mismatched artifact misses, rescans and is rewritten"
assert v2_healed, "a v2 environment artifact on disk misses and is rewritten as v3"
let project_declarations = environment_cache.declarations_path(project_cache, project_key)
assert project_declarations.exists()?, "a cold check also writes the declarations artifact"
if let project_decl = environment_cache.decode_declarations(project_declarations.read_text()?, project_key) {
  assert environment_cache.value_named(project_decl, "Error") != null, "decoded project declarations carry the lib globals"
} else {
  assert false, "the project declarations artifact decodes"
}
assert no_lib_code == "unsupported", "without XTS_LIB_DIR the cached artifact supplies no lib names"
project_dir.close()


## A warmed declarations artifact makes the decoded templates authoritative for a lib-enabled project check: standard-library global members, constructors and non-member diagnostics resolve from the templates the parser would produce.
let typed_dir = fs.tempdir_in(p".work/tmp")?
let typed_root = typed_dir.host_path()?
let typed_lib = fp"{typed_root}/lib"
typed_lib.mkdir()
let _ = fp"{typed_lib}/lib.es5.d.ts".write_atomic(typed_lib_text)
let typed_project = fp"{typed_root}/project"
typed_project.mkdir()
let _ = fp"{typed_project}/ambient.d.ts".write_atomic(typed_stubs)
let _ = fp"{typed_project}/tsconfig.json".write_atomic("{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"lib\":[\"es5\"]}}\n")
let typed_warm_cache = fp"{typed_root}/warm-cache"
let typed_cold_cache = fp"{typed_root}/cold-cache"
let typed_source = model.Source(id: model.FileId(0), name: "lib.es5.d.ts", text: typed_lib_text)
let typed_key = environment_cache.key([typed_source])
let typed_expected_env = environment.scan([typed_source])
let warmed_decls = environment_cache.cached_declarations(typed_warm_cache, [typed_source])?
assert environment_cache.type_named(warmed_decls, "String") and environment_cache.value_named(warmed_decls, "JSON") != null
let typed_artifact = environment_cache.declarations_path(typed_warm_cache, typed_key)
assert typed_artifact.exists()?, "the warm cache holds the declarations artifact"
let typed_warm_text = typed_artifact.read_text()?

## Run one typed project check with XTS_LIB_DIR set and the declarations cache in the named mode: warm hit (prewarmed directory), cold miss (fresh directory) or disabled (empty XTS_ENV_CACHE so no artifact is read or written).
proc typed_diagnostics(lib_dir: Path, directory: Path, cache_dir: Path, main_text: Str, mode: Str) -> List[model.Diagnostic] {
  let _ = fp"{directory}/main.ts".write_atomic(main_text)
  var diagnostics: List[model.Diagnostic] = []
  if mode == "disabled" {
    env ({XTS_LIB_DIR: f"{lib_dir}", XTS_ENV_CACHE: ""}) {
      let result = program.directory(directory, .Check)?
      diagnostics = result.diagnostics
    }
  } else {
    env ({XTS_LIB_DIR: f"{lib_dir}", XTS_ENV_CACHE: f"{cache_dir}"}) {
      let result = program.directory(directory, .Check)?
      diagnostics = result.diagnostics
    }
  }
  diagnostics
}

pure typed_keys(items: List[model.Diagnostic]) -> List[Str] {
  [f"{item.code}@{item.span.start}:{item.message}" for item in items]
}

## Each typed program reports the same diagnostics under a warm hit, a cold miss and with the cache disabled: the artifact accelerates checking and never decides what the checker understands.
type TypedProgram = {label: Str, text: Str, expected: List[Str]}
let typed_programs = [
  TypedProgram(label: "clean", text: typed_clean, expected: []),
  TypedProgram(label: "member", text: typed_bad_member, expected: ["TS2322"]),
  TypedProgram(label: "nonmember", text: typed_bad_nonmember, expected: ["TS2339"]),
  TypedProgram(label: "push", text: typed_bad_push, expected: ["TS2345"]),
  TypedProgram(label: "json", text: typed_bad_json, expected: ["TS2345"]),
  TypedProgram(label: "error", text: typed_bad_error, expected: ["TS2322"]),
  TypedProgram(label: "promise", text: typed_bad_promise, expected: ["TS2322"]),
  TypedProgram(label: "map", text: typed_bad_map, expected: ["TS2345"]),
  TypedProgram(label: "unchecked", text: typed_unchecked, expected: ["TS2322"]),
]
var cold_artifact_matches = true
for program in typed_programs {
  let cold_entry = environment_cache.declarations_path(typed_cold_cache, typed_key)
  if cold_entry.exists() { cold_entry.remove() }
  let cold_env_entry = environment_cache.entry_path(typed_cold_cache, typed_key)
  if cold_env_entry.exists() { cold_env_entry.remove() }
  let warm = typed_keys(typed_diagnostics(typed_lib, typed_project, typed_warm_cache, program.text, "warm"))
  let cold = typed_keys(typed_diagnostics(typed_lib, typed_project, typed_cold_cache, program.text, "cold"))
  let disabled = typed_keys(typed_diagnostics(typed_lib, typed_project, typed_cold_cache, program.text, "disabled"))
  assert warm == cold and warm == disabled, f"{program.label}: warm {warm.join(" | ")} cold {cold.join(" | ")} disabled {disabled.join(" | ")}"
  assert [item.split("@")[0] for item in warm] == program.expected, f"{program.label}: {warm.join(" | ")}"
  if cold_entry.exists() {
    cold_artifact_matches = cold_artifact_matches and cold_entry.read_text()? == typed_warm_text
  } else {
    cold_artifact_matches = false
  }
  if program.label == "nonmember" {
    assert warm.len() == 1 and warm[0].ends_with(":Property 'nope' does not exist on type 'string'."), "a string non-member reports TS2339"
  }
}
assert cold_artifact_matches, "a cold miss writes the same declarations artifact a warm cache holds"
let warm_env_text = environment_cache.entry_path(typed_warm_cache, typed_key).read_text()?
let cold_env_text = environment_cache.entry_path(typed_cold_cache, typed_key).read_text()?
assert warm_env_text == cold_env_text, "warm and cold runs write identical environment artifacts"
guard let warm_env = environment_cache.decode(warm_env_text, typed_key) else { assert false, "the warm environment artifact decodes"; exit 1 }
assert (warm_env.values.keys() |> sort()) == (typed_expected_env.values.keys() |> sort()), "warm environment names equal the scan"
assert (warm_env.types.keys() |> sort()) == (typed_expected_env.types.keys() |> sort()), "warm environment types equal the scan"
assert typed_artifact.read_text()? == typed_warm_text, "warm runs leave the declarations artifact untouched"
typed_dir.close()

proc located_text(locs: List[environment_cache.Located]) -> Str {
  let items = [f"{l.file}/{l.row}/{l.offset}/{l.length}/{l.kind}" for l in locs]
  items.join(",")
}
proc indexed_text(m: Map[List[environment_cache.Located]], name: Str) -> Str {
  if let Ok(found) = m.get(name) { return located_text(found) }
  "-"
}

## The declarations index reader: rows index by kind and name in order, and malformed indexes are misses.
let index_head = "{\"format\":" + f"{environment_cache.format_version}" + ",\"key\":\"" + index_key + "\",\"kind\":\"types-index\",\"files\":[\"lib.a.d.ts\",\"lib.b.d.ts\"]}\n"
let empty_index = index_head + "---\nbody\n"
if let empty_decls = environment_cache.decode_declarations(empty_index, index_key) {
  assert empty_decls.files.len() == 2 and empty_decls.interfaces.is_empty() and empty_decls.aliases.is_empty() and empty_decls.values.is_empty(), "an empty index decodes to empty maps"
  assert empty_decls.body == index_head.byte_len() + 4 and empty_decls.raw == empty_index, "the body starts after the separator line"
} else {
  assert false, "an empty index decodes"
}
let rows_index = index_head + "t\tBox\t0\t0\t12\nt\tBox\t1\t3\t4\na\tBox\t0\t1\t1\nd\tBox\t0\t2\t2\nd\tfn\t1\t4\t6\n---\nchunk\n"
if let rows_decls = environment_cache.decode_declarations(rows_index, index_key) {
  assert indexed_text(rows_decls.interfaces, "Box") == "0/0/0/12/t,1/0/3/4/t", "duplicate names keep source order with file, offset and length"
  assert indexed_text(rows_decls.aliases, "Box") == "0/0/1/1/a", "aliases index separately"
  assert indexed_text(rows_decls.values, "Box") == "0/0/2/2/d" and indexed_text(rows_decls.values, "fn") == "1/0/4/6/d", "values index in order"
  assert rows_decls.body == rows_index.byte_len() - "chunk\n".byte_len(), "the body starts at the first chunk"
} else {
  assert false, "a five-field index decodes"
}
# parse_int's accepted forms still decode: plus sign, spaces, leading zeros and minus zero.
if let numeric_decls = environment_cache.decode_declarations(index_head + "t\tA\t+0\t 5\t007\nt\tB\t-0\t1\t2\nt\tC\t3 \t4\t5\nt\tD\t0\t0\t0\n---\n", index_key) {
  assert indexed_text(numeric_decls.interfaces, "A") == "0/0/5/7/t", "spaced and zero-padded numbers decode"
  assert indexed_text(numeric_decls.interfaces, "B") == "0/0/1/2/t" and indexed_text(numeric_decls.interfaces, "D") == "0/0/0/0/t", "minus zero and zero lengths decode"
  assert indexed_text(numeric_decls.interfaces, "C") == "3/0/4/5/t", "trailing spaces decode"
} else {
  assert false, "parse_int forms decode"
}
# A CR before the newline rides in the length field, which parse_int trims; a CRLF separator does not match "---".
if let crlf_rows = environment_cache.decode_declarations(index_head + "t\tBox\t0\t0\t12\r\n---\n", index_key) {
  assert indexed_text(crlf_rows.interfaces, "Box") == "0/0/0/12/t", "a CR before the line end is trimmed from the length"
} else {
  assert false, "CR-terminated index rows decode"
}
assert environment_cache.decode_declarations(index_head + "t\tBox\t0\t0\t12\n---\r\nbody\n", index_key) == null, "a CRLF separator is not the separator"
# Malformed lines, kinds and numbers are misses, and so is a missing or unterminated separator.
for bad in ["t\tBox\t0\t0\n", "t\tBox\t0\t0\t1\t2\n", "x\tBox\t0\t0\t1\n", "tt\tBox\t0\t0\t1\n", "T\tBox\t0\t0\t1\n", "t\tBox\t-1\t0\t1\n", "t\tBox\t0\t99999999999999999999999\t1\n", "t\tBox\t\t0\t1\n", "t\tBox\t0\t1x\t1\n", "t\tBox 0 0 1\n"] {
  assert environment_cache.decode_declarations(index_head + bad + "---\n", index_key) == null, "a malformed index row is a miss"
}
assert environment_cache.decode_declarations(index_head + "t\tBox\t0\t0\t1\n", index_key) == null, "an index without a separator is a miss"
assert environment_cache.decode_declarations(index_head + "t\tBox\t0\t0\t1\n---", index_key) == null, "a separator without a following line break is a miss"
# The whole-payload artifact (no index lines) still indexes every row through the same kind maps.
guard let whole_text = environment_cache.encode_artifact([whole_file], index_key) else { assert false, "a whole-payload declarations artifact encodes"; exit 1 }
if let whole_decls = environment_cache.decode_declarations(whole_text, index_key) {
  assert indexed_text(whole_decls.interfaces, "Box") == "0/0/0/0/t,0/1/0/0/t", "a whole-payload artifact indexes duplicate names by row"
  assert indexed_text(whole_decls.values, "fn") == "0/0/0/0/d", "a whole-payload artifact indexes values"
} else {
  assert false, "a whole-payload declarations artifact decodes"
}

print "environment cache tests passed"
