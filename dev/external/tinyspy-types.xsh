##! Qualify XTS's native checker on Tinyspy's type-level tests against Microsoft tsc 7.1.2.
use src.checker.environment_cache
use src.checker.standard
use src.core.locations
use src.core.model
use src.project.program
use src.resolve.resolver

type Recorded = {name: Str, sha256: Str}
type Expected = {path: Str, line: Int, column: Int, code: Str}
type XtsDiag = {file: Str, line: Int, column: Int, code: Str, message: Str, unsupported: Bool}
type CaseSpec = {label: Str, text: Str, expected: List[Expected]}

const usage = "usage: xsh dev/external/tinyspy-types.xsh -- TSC [--tamper]"
const expect_marker = "// @ts-expect-error"
const ignore_marker = "// @ts-ignore"
const first_marker_before = "  // @ts-expect-error is not public\n  expect(spy()._isMockFunction).toBe(true)\n"
const first_marker_after = "  // is not public\n  expect(spy()._isMockFunction).toBe(true)\n"
const unused_before = "  // @ts-expect-error is not public\n  expect(spy()._isMockFunction).toBe(true)\n"
const unused_after = "  // @ts-expect-error is not public\n  expect(spy().called).toBe(true)\n"
const print_ambient = "declare function print(x: number): void;\n"
const stubs_text = """declare module 'vitest' {
  export const test: {
    (name: string, fn: () => void | Promise<void>): void
    todo(name: string, fn: () => void | Promise<void>): void
  }
  export function describe(name: string, fn: () => void): void
  export const expect: {
    (actual: unknown): any
    fail(message: string): never
  }
}
declare module 'happy-dom' {
  export class Window {
    document: any
  }
}
"""

const source_names = ["src/constants.ts", "src/index.ts", "src/internal.ts", "src/restoreAll.ts", "src/spy.ts", "src/spyOn.ts", "src/utils.ts"]
const strict_codes = ["TS7009", "TS2683", "TS2532", "TS2322", "TS18046"]
const checked_files = [
  "stubs.d.ts",
  "src/constants.ts",
  "src/index.ts",
  "src/internal.ts",
  "src/restoreAll.ts",
  "src/spy.ts",
  "src/spyOn.ts",
  "src/utils.ts",
  "test/class.test.ts",
  "test/index.test.ts",
  "test/mod/mod.test.ts",
  "test/mod/mod.ts",
  "test/mod/other.ts",
]
guard args.len() == 1 or (args.len() == 2 and args[1] == "--tamper") else {
  print $usage
  exit 2
}

let tamper = args.len() == 2
let tsc = fp"{args[0]}"

proc file_sha(path: Path) -> Str {
  if let Ok(digest) = hash.sha256(path) { return digest.hex() }
  "missing"
}

proc finish(receipt: Map[Any], verdict: Str, code: Int) [error, process] -> Int {
  var filled = receipt
  filled["verdict"] = verdict
  print f"verdict: {verdict}"
  print f"receipt: {json.encode(filled)?}"
  code
}

pure tsc_diagnostics(text: Str) -> List[Expected] {
  collect {
    for line in text.split("\n") {
      let groups = rx"^(.+)\(([0-9]+),([0-9]+)\): error (TS[0-9]+): ".captures(line)
      continue when groups.len() < 5
      yield Expected(path: groups[1], line: groups[2].parse_int() ?? 0, column: groups[3].parse_int() ?? 0, code: groups[4])
    }
  }
}

pure same_diagnostics(actual: List[Expected], expected: List[Expected]) -> Bool {
  return false when actual.len() != expected.len()
  var i = 0
  while i < expected.len() {
    let got = actual[i]
    let want = expected[i]
    return false when got.path != want.path or got.line != want.line or got.column != want.column or got.code != want.code
    i += 1
  }
  true
}

pure describe(items: List[Expected]) -> Str {
  [f"{item.path}({item.line},{item.column}) {item.code}" for item in items].join("; ")
}

pure count_code(items: List[Expected], code: Str) -> Int {
  [item for item in items if item.code == code].len()
}

pure count_except(items: List[Expected], codes: List[Str]) -> Int {
  [item for item in items if item.code not in codes].len()
}

pure as_main(items: List[Expected]) -> List[Expected] {
  [Expected(path: if item.path == "test/index.test.ts" { "main.ts" } else { item.path }, line: item.line, column: item.column, code: item.code) for item in items]
}

pure render_diagnostics(diagnostics: List[model.Diagnostic], texts: Map[Str], names: List[Str]) -> List[XtsDiag] {
  collect {
    for item in diagnostics {
      let file = if item.file.index < names.len() { names[item.file.index] } else { f"file{item.file.index}.ts" }
      var text = ""
      if let Ok(found) = texts.get(file) { text = found }
      let at = locations.locate(text, item.span) ?? locations.origin
      yield XtsDiag(file:, line: at.line + 1, column: at.column + 1, code: item.code, message: item.message.replace("\n", with: " "), unsupported: item.category == .Unsupported)
    }
  }
}

var receipt: Map[Any] = {tool: "tinyspy-types", tamper: tamper}

let head_run = run.capture --text git rev-parse HEAD
let status_run = run.capture --text git status --porcelain --untracked-files=no
let dirty: List[List[Str]] = collect {
  for line in status_run.stdout.split("\n") {
    continue when line.byte_len() < 4
    let path = line.byte_slice(3, line.byte_len() - 3)
    yield [path, file_sha(fp"{path}")]
  }
}
receipt["git"] = {head: head_run.stdout.trim(), dirty: dirty}

let fixtures = [
  Recorded(name: "LICENCE", sha256: "cebc084d54e6dd99e53292ddb4bc1cdb63d9bfcd9ce438fe3aa6eb106d79e2ea"),
  Recorded(name: "AUTHORS", sha256: "c8f7169899a446b3038c3281a526766908aa7d50e349fafdd7cb17e370a96298"),
  Recorded(name: "package.json", sha256: "9fa9a3605ed7249e986da3f23bad832a629928bad719cf2146ea8c8ab9ca5180"),
  Recorded(name: "tsconfig.json", sha256: "089106f8dc386c11bce1d87cae9cfcd850818348368e3f05b48408fb22960bd4"),
  Recorded(name: "src/constants.ts", sha256: "d24320e4ac82f34c133112e31da7545a87e0d87d6a60feb33dd7702bdc8464d6"),
  Recorded(name: "src/index.ts", sha256: "e9d763bea244d0470195fe0990fdd3a4af92906c5dd0123794affb6c77e8004c"),
  Recorded(name: "src/internal.ts", sha256: "c92dfcd694609392be820b0a0ad065bcf51c60450adc02434551ce690085801e"),
  Recorded(name: "src/restoreAll.ts", sha256: "66545000ae7907657f282e75c00e9bc197189c138a91ed97a9fbd1a6a8f72715"),
  Recorded(name: "src/spy.ts", sha256: "5270ba24c1ed7426743d6e309926c26014cf73e30bf2b954b4b62be77dae9eb7"),
  Recorded(name: "src/spyOn.ts", sha256: "69854800be0de8d4c3049ba473644414f430b85bf3c0f238aaa792827bb42e9f"),
  Recorded(name: "src/utils.ts", sha256: "5bb79ea92c648ff8800257368a0ad51028517c5123635412acd119159e4b07f9"),
  Recorded(name: "test/class.test.ts", sha256: "ff7e7805022121199681f8d7f46e6554049dcc67bbabe96ccd3d7df093a38a83"),
  Recorded(name: "test/index.test.ts", sha256: "1f9fdce31e9a412eccf0f1989f63286b168222528446c1615805416e4820fb04"),
  Recorded(name: "test/mod/mod.test.ts", sha256: "bfddec59ac5db50114fe1746b89ca780d7c1d6b6bb8ab3b76cb7244caf977b63"),
  Recorded(name: "test/mod/mod.ts", sha256: "602616bf02947af886edff48a8c48b52b7fb032f57d20dd10664a30bdb71c6bd"),
  Recorded(name: "test/mod/other.ts", sha256: "35e5d06256c317eb11c86f52d8b97812910e579b0bbf95988201d7a17f176345"),
]
var inputs: List[List[Str]] = []
for file in fixtures {
  let path = f"tests/external/tinyspy/{file.name}"
  let digest = file_sha(fp"{path}")
  guard digest == file.sha256 else {
    receipt["inputs"] = inputs
    print f"input mismatch: {path} has sha256 {digest}, recorded {file.sha256}"
    let code = finish(receipt, f"input-mismatch: {path}", 2)
    exit code
  }
  inputs += [[path, digest]]
}
receipt["inputs"] = inputs

let tsc_digest = file_sha(tsc)
guard tsc_digest in [
  "e3da09cd5f0df936cc6d15af4ec891be4cddcfe1787d4657afd576847cf45d29",
  "0adaee78a80a98212ef25e0d85ebcb73ab94e18384decb7a57a79608006d2502",
] else {
  print f"input mismatch: {args[0]} has unexpected sha256 {tsc_digest}"
  let code = finish(receipt, "input-mismatch: tsc digest", 2)
  exit code
}
let version_run = run.capture --text $tsc --version
let version = version_run.stdout.trim()
guard version_run.status.ok and "7.1.2" in version else {
  print f"input mismatch: {args[0]} --version printed {version}"
  let code = finish(receipt, "input-mismatch: tsc version", 2)
  exit code
}
receipt["tsc"] = {path: args[0], version: version, sha256: tsc_digest}
print f"tsc: {args[0]} {version} sha256 {tsc_digest}"
print f"fixtures: {fixtures.len()} tinyspy 3.0.2 inputs match their recorded sha256"

let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
let pkg = fp"{root}/package"
let lib_dir = tsc.parent()
let lib_sources = standard.load_options(lib_dir, resolver.LibraryOptions("esnext", [], false))?
guard lib_sources.len() == 100 else {
  print f"input mismatch: {lib_dir} esnext lib closure has {lib_sources.len()} files, expected 100"
  workspace.close()
  let code = finish(receipt, "input-mismatch: lib closure", 2)
  exit code
}
var lib_digest_lines = ""
for name in [source.name for source in lib_sources] |> sort() {
  let path = fp"{lib_dir}/{name}"
  lib_digest_lines += f"{name}:{file_sha(path)}\n"
}
fp"{root}/lib-closure.txt".write(lib_digest_lines)
let lib_digest = file_sha(fp"{root}/lib-closure.txt")
receipt["lib"] = {directory: f"{lib_dir}", target: "esnext", files: lib_sources.len(), digest: lib_digest}
print f"libs: {lib_sources.len()} esnext declaration files sha256 {lib_digest}"
var env_cache = ".work/tmp/envcache"
if let Ok(found) = e"XTS_ENV_CACHE" {
  if found != "" { env_cache = found }
}
let env_cache_key = environment_cache.key(lib_sources)
let env_cache_path = environment_cache.entry_path(fp"{env_cache}", env_cache_key)
let env_cache_warm = env_cache_path.exists()? and env_cache_path.is_file()?
let env_cache_state = if env_cache_warm { "hit" } else { "miss" }
receipt["env_cache"] = {directory: env_cache, key: env_cache_key, path: f"{env_cache_path}", warm: env_cache_warm}
print f"env cache: {env_cache} key {env_cache_key} {env_cache_state}"
pkg.mkdir()
for file in fixtures {
  let target = fp"{pkg}/{file.name}"
  target.parent().mkdir()
  target.write(fp"tests/external/tinyspy/{file.name}".read_bytes()?)
}
fp"{pkg}/stubs.d.ts".write(stubs_text)
# The pristine fixture leaves 23 diagnostics under the upstream README's strict + noUncheckedIndexedAccess options (TS7009 x5, TS2683 x9, TS2532 x7, TS2322 x1, TS18046 x1); this probe anchors that fact.
let strict_tsconfig = json.encode(
  {
    compilerOptions: {
      target: "esnext",
      module: "esnext",
      moduleResolution: "bundler",
      strict: true,
      skipLibCheck: true,
      esModuleInterop: true,
      noUncheckedIndexedAccess: true,
      noEmit: true,
      types: [],
    },
    files: checked_files,
  },
)? + "\n"
fp"{pkg}/strict.tsconfig.json".write(strict_tsconfig)
let derived_tsconfig = json.encode(
  {
    compilerOptions: {
      target: "esnext",
      module: "esnext",
      moduleResolution: "bundler",
      strict: true,
      noImplicitAny: false,
      noImplicitThis: false,
      useUnknownInCatchVariables: false,
      noUncheckedIndexedAccess: false,
      skipLibCheck: true,
      esModuleInterop: true,
      noEmit: true,
      types: [],
    },
    files: checked_files,
  },
)? + "\n"
fp"{pkg}/tsconfig.json".write(derived_tsconfig)
receipt["derived"] = {"tsconfig.json": file_sha(fp"{pkg}/tsconfig.json"), "stubs.d.ts": file_sha(fp"{pkg}/stubs.d.ts"), "strict.tsconfig.json": file_sha(fp"{pkg}/strict.tsconfig.json")}

let strict_run = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $pkg $tsc -p strict.tsconfig.json
let strict_diags = tsc_diagnostics(strict_run.stdout + "\n" + strict_run.stderr)
let strict_counts = [count_code(strict_diags, code) for code in strict_codes]
let strict_ok = strict_run.status.exited_with(2) and strict_diags.len() == 23 and strict_counts == [5, 9, 7, 1, 1] and count_except(strict_diags, strict_codes) == 0
guard strict_ok else {
  print f"oracle mismatch: strict probe gives {strict_diags.len()} diagnostics: {describe(strict_diags)}"
  workspace.close()
  let code = finish(receipt, "oracle-mismatch: strict probe", 1)
  exit code
}

let clean_run = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $pkg $tsc -p tsconfig.json
let clean_output = (clean_run.stdout + clean_run.stderr).trim()
guard clean_run.status.ok and clean_output == "" else {
  print "oracle mismatch: Microsoft tsc does not report the clean project as clean"
  print $clean_run.stdout
  print $clean_run.stderr
  workspace.close()
  let code = finish(receipt, "oracle-mismatch: clean project", 1)
  exit code
}

let test_text = fp"{pkg}/test/index.test.ts".read_text()?
guard test_text.split(expect_marker).len() == 4 else {
  print "input mismatch: test/index.test.ts does not hold 3 @ts-expect-error markers"
  workspace.close()
  let code = finish(receipt, "input-mismatch: marker count", 2)
  exit code
}
guard test_text.split(ignore_marker).len() == 6 else {
  print "input mismatch: test/index.test.ts does not hold 5 @ts-ignore directives"
  workspace.close()
  let code = finish(receipt, "input-mismatch: ignore count", 2)
  exit code
}
guard test_text.split(unused_before).len() == 2 else {
  print "input mismatch: first @ts-expect-error block not found exactly once"
  workspace.close()
  let code = finish(receipt, "input-mismatch: unused-marker control site", 2)
  exit code
}
let blanked_text = test_text.replace(expect_marker, with: "//")
let unused_text = test_text.replace(unused_before, with: unused_after)
let single_text = test_text.replace(first_marker_before, with: first_marker_after)
let ignores_text = test_text.replace(ignore_marker, with: "//")

let blanked_dir = fp"{root}/blanked"
let blanked_copy = run.capture --text cp -R $pkg $blanked_dir
guard blanked_copy.status.ok else {
  workspace.close()
  let code = finish(receipt, "unexpected: copy of the blanked project failed", 3)
  exit code
}
fp"{blanked_dir}/test/index.test.ts".write(blanked_text)
let blanked_run = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $blanked_dir $tsc -p tsconfig.json
let blanked_diags = tsc_diagnostics(blanked_run.stdout + "\n" + blanked_run.stderr)
let first_code = if tamper { "TS2345" } else { "TS2339" }
let blanked_expected = [
  Expected(path: "test/index.test.ts", line: 14, column: 16, code: first_code),
  Expected(path: "test/index.test.ts", line: 20, column: 22, code: "TS2339"),
  Expected(path: "test/index.test.ts", line: 22, column: 13, code: "TS2339"),
]
guard blanked_run.status.exited_with(2) and same_diagnostics(blanked_diags, blanked_expected) else {
  print f"oracle mismatch: blanked markers give {blanked_diags.len()} diagnostics: {describe(blanked_diags)}"
  workspace.close()
  let code = finish(receipt, "oracle-mismatch: blanked markers", 1)
  exit code
}

let unused_dir = fp"{root}/unused"
let unused_copy = run.capture --text cp -R $pkg $unused_dir
guard unused_copy.status.ok else {
  workspace.close()
  let code = finish(receipt, "unexpected: copy of the unused-marker project failed", 3)
  exit code
}
fp"{unused_dir}/test/index.test.ts".write(unused_text)
let unused_run = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $unused_dir $tsc -p tsconfig.json
let unused_diags = tsc_diagnostics(unused_run.stdout + "\n" + unused_run.stderr)
let unused_expected = [Expected(path: "test/index.test.ts", line: 13, column: 3, code: "TS2578")]
guard unused_run.status.exited_with(2) and same_diagnostics(unused_diags, unused_expected) else {
  print f"oracle mismatch: unused-marker control gives {unused_diags.len()} diagnostics: {describe(unused_diags)}"
  workspace.close()
  let code = finish(receipt, "oracle-mismatch: unused-marker control", 1)
  exit code
}

let single_dir = fp"{root}/single"
let single_copy = run.capture --text cp -R $pkg $single_dir
guard single_copy.status.ok else {
  workspace.close()
  let code = finish(receipt, "unexpected: copy of the single-marker project failed", 3)
  exit code
}
fp"{single_dir}/test/index.test.ts".write(single_text)
let single_run = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $single_dir $tsc -p tsconfig.json
let single_diags = tsc_diagnostics(single_run.stdout + "\n" + single_run.stderr)
let single_expected = [Expected(path: "test/index.test.ts", line: 14, column: 16, code: "TS2339")]
guard single_run.status.exited_with(2) and same_diagnostics(single_diags, single_expected) else {
  print f"oracle mismatch: single-marker control gives {single_diags.len()} diagnostics: {describe(single_diags)}"
  workspace.close()
  let code = finish(receipt, "oracle-mismatch: single-marker control", 1)
  exit code
}

let ignores_dir = fp"{root}/ignores"
let ignores_copy = run.capture --text cp -R $pkg $ignores_dir
guard ignores_copy.status.ok else {
  workspace.close()
  let code = finish(receipt, "unexpected: copy of the ignores-removed project failed", 3)
  exit code
}
fp"{ignores_dir}/test/index.test.ts".write(ignores_text)
let ignores_run = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $ignores_dir $tsc -p tsconfig.json
let ignores_diags = tsc_diagnostics(ignores_run.stdout + "\n" + ignores_run.stderr)
let ignores_expected = [
  Expected(path: "test/index.test.ts", line: 317, column: 9, code: "TS2345"),
  Expected(path: "test/index.test.ts", line: 322, column: 5, code: "TS2554"),
  Expected(path: "test/index.test.ts", line: 327, column: 5, code: "TS2554"),
  Expected(path: "test/index.test.ts", line: 332, column: 15, code: "TS2769"),
]
guard ignores_run.status.exited_with(2) and same_diagnostics(ignores_diags, ignores_expected) else {
  print f"oracle mismatch: ignores-removed control gives {ignores_diags.len()} diagnostics: {describe(ignores_diags)}"
  workspace.close()
  let code = finish(receipt, "oracle-mismatch: ignores-removed control", 1)
  exit code
}

let ts2339 = count_code(blanked_diags, "TS2339")
receipt["oracle"] = {
  clean: 0,
  blanked: blanked_diags.len(),
  ts2339: ts2339,
  unused_marker: unused_diags.len(),
  single_marker: single_diags.len(),
  ignores_removed: ignores_diags.len(),
  strict: strict_diags.len(),
  strict_ts7009: strict_counts[0],
  strict_ts2683: strict_counts[1],
  strict_ts2532: strict_counts[2],
  strict_ts2322: strict_counts[3],
  strict_ts18046: strict_counts[4],
}
print f"oracle: clean 0 diagnostics; blanked {blanked_diags.len()} diagnostics (TS2339 x{ts2339}); unused-marker TS2578 at 13:3; single-marker-removed TS2339 at 14:16; ignores-removed {ignores_diags.len()} diagnostics (TS2345, TS2554 x2, TS2769); strict probe {strict_diags.len()} diagnostics, as Microsoft 7.1.2 reports"

# Matches the derived oracle project, which disables noImplicitAny: the upstream test file has implicit-this and new-on-function patterns that tsc strict flags but XTS does not model.
let check_tsconfig = json.encode({compilerOptions: {moduleResolution: "bundler", target: "esnext", noImplicitAny: false}})? + "\n"
var cases: List[CaseSpec] = [
  CaseSpec(label: "clean", text: test_text, expected: []),
  CaseSpec(label: "blanked", text: blanked_text, expected: as_main(blanked_diags)),
  CaseSpec(label: "unused-marker", text: unused_text, expected: as_main(unused_diags)),
  CaseSpec(label: "single-marker-removed", text: single_text, expected: as_main(single_diags)),
  CaseSpec(label: "ignores-removed", text: ignores_text, expected: as_main(ignores_diags)),
]

var unresolved_ops = 0
env ({XTS_LIB_DIR: f"{lib_dir}", XTS_ENV_CACHE: env_cache}) {
for spec in cases {
  let directory = fp"{root}/check-{spec.label}"
  fp"{directory}/src".mkdir()
  fp"{directory}/main.ts".write(spec.text)
  var texts: Map[Str] = {"main.ts": spec.text}
  for name in source_names {
    let source = fp"{pkg}/{name}".read_text()?
    fp"{directory}/{name}".write(source)
    texts[name] = source
  }
  fp"{directory}/tsconfig.json".write(check_tsconfig)
  fp"{directory}/ambient.d.ts".write(print_ambient)
  fp"{directory}/stubs.d.ts".write(stubs_text)
  let cli = run.capture --text xsh src/xts.xsh check $directory
  let cli_exit = if cli.status.ok { 0 } else if cli.status.exited_with(1) { 1 } else if cli.status.exited_with(2) { 2 } else if cli.status.exited_with(3) { 3 } else { -1 }
  let cli_codes = [code for code in cli.stdout.split("\n") if code != ""]
  var diags: List[XtsDiag] = []
  if let Ok(result) = program.directory(directory, .Check) {
    unresolved_ops += result.unresolved.len()
    var names = result.sources
    if names.is_empty() { names = ["main.ts", "src/index.ts"] }
    diags = render_diagnostics(result.diagnostics, texts, names)
  } else {
    workspace.close()
    let code = finish(receipt, f"unexpected: XTS project directory failed for {spec.label}", 3)
    exit code
  }
  let unsupported = [item for item in diags if item.unsupported]
  if !unsupported.is_empty() {
    let first = unsupported[0]
    let where = f"{first.file}:{first.line}:{first.column}"
    receipt["xts"] = {
      case: spec.label,
      cli_exit: cli_exit,
      cli_codes: cli_codes,
      diagnostics: diags.len(),
      first: f"{first.file}({first.line},{first.column}): error {first.code}: {first.message}",
    }
    print f"xts: {spec.label}: CLI exit {cli_exit}, {diags.len()} diagnostics; first {first.file}({first.line},{first.column}): error {first.code}: {first.message}"
    workspace.close()
    print f"blocked: XTS check unsupported at {where}"
    let code = finish(receipt, f"blocked: XTS check unsupported at {where}", 1)
    exit code
  }
  let actual = [Expected(path: item.file, line: item.line, column: item.column, code: item.code) for item in diags]
  let want_codes = [item.code for item in spec.expected]
  let cli_ok = if spec.expected.is_empty() {
    cli.status.ok and cli.stdout.trim() == "" and cli.stderr.trim() == ""
  } else {
    cli.status.exited_with(1) and cli_codes == want_codes and cli.stderr.trim() == ""
  }
  receipt["xts"] = {
    case: spec.label,
    cli_exit: cli_exit,
    cli_codes: cli_codes,
    diagnostics: diags.len(),
    first: if diags.is_empty() { "" } else { f"{diags[0].file}({diags[0].line},{diags[0].column}): error {diags[0].code}: {diags[0].message}" },
  }
  if same_diagnostics(actual, spec.expected) and cli_ok {
    print f"xts: {spec.label}: {diags.len()} diagnostics match Microsoft 7.1.2; CLI exit {cli_exit}"
    continue
  }
  if spec.expected.is_empty() and !diags.is_empty() {
    let first = diags[0]
    let where = f"{first.file}:{first.line}:{first.column}"
    print f"xts: {spec.label}: CLI exit {cli_exit}, {diags.len()} diagnostics; first {first.file}({first.line},{first.column}): error {first.code}: {first.message}"
    workspace.close()
    print f"blocked: XTS check reports {first.code} at {where} on the clean project (tsc resolves vitest and happy-dom through ambient module stubs in the derived project; XTS check resolves no package specifier here)"
    let code = finish(receipt, f"blocked: XTS check reports {first.code} at {where}", 1)
    exit code
  }
  print f"xts mismatch: {spec.label}: {diags.len()} diagnostics: {describe(actual)}; CLI exit {cli_exit} codes {cli_codes.join(",")}"
  print f"xts mismatch: {spec.label}: expected {describe(spec.expected)}"
  workspace.close()
  let code = finish(receipt, f"xts-mismatch: {spec.label}", 1)
  exit code
}

}

receipt["unresolved"] = unresolved_ops
workspace.close()
guard unresolved_ops == 0 else {
  print f"unresolved: XTS check recorded {unresolved_ops} unresolved operations"
  let code = finish(receipt, "unresolved: XTS check recorded unresolved operations", 1)
  exit code
}
let code = finish(receipt, "qualified", 0)
exit code
