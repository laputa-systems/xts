use src.checker.environment
use src.checker.environment_cache
use src.checker.environment_codec
use src.core.model
use src.project.program

const lib_text = "declare var alpha: number;\ninterface Beta {}\ntype Gamma = string;\n"
const project_lib_text = "declare var Error: any;\n"
const project_stubs = "declare module 'v' {\n  export function run(fn: () => void): void;\n}\n"
const project_main = "import { run } from 'v';\nrun(() => {\n  const e = new Error('x');\n  const m: string = e.message;\n});\n"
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
assert stale_format != encoded
assert environment_cache.decode(stale_format, key_a) == null, "a differently versioned artifact is a miss"
let wrong_key = encoded.replace(key_a, with: environment_cache.key(lib_changed))
assert wrong_key != encoded
assert environment_cache.decode(wrong_key, key_a) == null

## The declarations artifact holds the parsed interface templates and type aliases and decodes back to equal model values.
let shaped_files = environment_codec.files(lib_shaped)
assert shaped_files.len() == 1 and shaped_files[0].interfaces.keys().len() == 2 and shaped_files[0].aliases.keys().len() == 6
let shaped_key = environment_cache.key(lib_shaped)
let shaped_types = environment_cache.encode_types(shaped_files, shaped_key)?
assert !shaped_types.is_empty()
if let back = environment_cache.decode_types(shaped_types, shaped_key) {
  assert back.len() == shaped_files.len() and back[0] == shaped_files[0], "decoded declarations equal the parsed model"
  assert environment_cache.template_of(back, "Box") == environment_cache.template_of(shaped_files, "Box")
  assert environment_cache.alias_of(back, "Cond") == environment_cache.alias_of(shaped_files, "Cond")
  assert environment_cache.template_of(back, "Missing") == null and environment_cache.alias_of(back, "Missing") == null
  assert environment_cache.interfaces(back).keys().len() == 2 and environment_cache.aliases(back).keys().len() == 6
  assert environment_cache.interfaces(back).get("Window") == shaped_files[0].interfaces.get("Window")
} else {
  assert false, "a declarations artifact decodes under its own key"
}
assert environment_cache.encode_types(shaped_files, shaped_key)? == shaped_types, "identical declarations encode identically"
assert environment_cache.decode_types(shaped_types, key_a) == null, "a declarations artifact under another key is a miss"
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
assert first_types.len() == 1 and first_types[0].interfaces.keys().len() == 1 and first_types[0].aliases.keys().len() == 1
assert types_entry.exists()? and types_entry.is_file()?, "a declarations miss stores the artifact"
assert types_entry != entry
let stored_types = types_entry.read_text()?
assert environment_cache.decode_types(stored_types, key_a) != null
let second_types = environment_cache.cached_types(cache, lib_a)?
assert second_types.len() == 1 and second_types[0] == first_types[0], "a declarations hit returns the decoded model"
assert types_entry.read_text()? == stored_types, "a declarations hit leaves the artifact untouched"
let _ = types_entry.write_atomic("{\"format\":2")
let third_types = environment_cache.cached_types(cache, lib_a)?
assert third_types.len() == 1 and environment_cache.template_of(third_types, "Beta") != null, "a corrupt declarations artifact misses and parses"
let healed_types = types_entry.read_text()?
assert healed_types != "{\"format\":2" and environment_cache.decode_types(healed_types, key_a) != null, "a corrupt declarations artifact is rewritten"
let _ = types_entry.write_atomic("{\"format\":1,\"key\":\"" + key_a + "\",\"declarations\":[]}")
let fourth_types = environment_cache.cached_types(cache, lib_a)?
assert fourth_types.len() == 1 and environment_cache.template_of(fourth_types, "Beta") != null, "a v1 declarations artifact misses and parses"
let rewritten_types = types_entry.read_text()?
assert rewritten_types != "{\"format\":1,\"key\":\"" + key_a + "\",\"declarations\":[]}" and environment_cache.decode_types(rewritten_types, key_a) != null, "a v1 declarations artifact is rewritten as v2"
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
var v1_healed = false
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
  let _ = project_entry.write_atomic("{\"format\":1,\"key\":\"" + project_key + "\",\"values\":[\"Error\"],\"types\":[]}")
  let fifth_check = program.directory(project, .Check)?
  v1_healed = fifth_check.diagnostics.is_empty() and environment_cache.decode(project_entry.read_text()?, project_key) != null and project_entry.read_text()?.find("\"format\":2") != null
}
env ({XTS_LIB_DIR: "", XTS_ENV_CACHE: f"{project_cache}"}) {
  let unchecked = program.directory(project, .Check)?
  for item in unchecked.diagnostics { no_lib_code = item.code }
}
assert first_clean, "a cold check scans the lib closure and writes its artifact"
assert second_clean, "a warm check hits the artifact and reports no diagnostics"
assert corrupt_healed, "a corrupt artifact misses, rescans and is rewritten"
assert stale_healed, "a version-mismatched artifact misses, rescans and is rewritten"
assert v1_healed, "a v1 environment artifact on disk misses and is rewritten as v2"
assert !environment_cache.declarations_path(project_cache, project_key).exists()?, "project checks read only the environment artifact"
assert no_lib_code == "unsupported", "without XTS_LIB_DIR the cached artifact supplies no lib names"
project_dir.close()

print "environment cache tests passed"
