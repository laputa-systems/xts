##! Qualify XTS's native checker on the current Stuff Worker project against Microsoft tsc 7.1.2.
use dev.external.snapshot
use src.checker.standard
use src.core.locations
use src.core.model
use src.project.program
use src.resolve.resolver

type Expected = {path: Str, line: Int, column: Int, code: Str}
type XtsDiag = {file: Str, line: Int, column: Int, code: Str, message: Str, unsupported: Bool}
type ControlSpec = {label: Str, file: Str, find: Str, replace: Str, code: Str = "", column: Int = 0}

const usage = "usage: xsh dev/external/stuff-types.xsh -- TSC [--tamper]"
const print_ambient = "declare function print(x: number): void;\n"
const source_repository = "https://github.com/laputa-systems/stuff"
const source_revision = "806c47a641a52d3c086ab6e3023a9f4dc46ded0a"
const fixture_root = "tests/external/stuff-current/crates/stuff-worker"
const entry_control_tail = "export const stuffTypeControl: number = \"x\";\n"
const coordinator_control_tail = "export const stuffModuleControl: number = \"y\";\n"
const check_tsconfig = "{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"target\":\"es2022\",\"lib\":[\"ES2022\",\"DOM\",\"DOM.Iterable\"]}}\n"
const checked_paths = ["src/coordinator.ts", "src/gateway.ts", "src/globals.d.ts", "src/runtime-types.ts", "src/s3.ts", "src/sigv4.ts", "src/telemetry.ts", "build/wasm/stuff_worker.d.ts", "build/wasm/stuff_worker.js", "build/wasm/stuff_worker_bg.wasm.d.ts", "vendor/stats-producer/frames.d.ts", "vendor/stats-producer/frames.js", "vendor/stats-producer/index.d.ts", "vendor/stats-producer/index.js", "vendor/stats-producer/protocol.d.ts", "vendor/stats-producer/protocol.js", "vendor/stats-producer/upstream.json"]
let controls: List[ControlSpec] = [
  ControlSpec(label: "entry-control", file: "entry.ts", find: "", replace: entry_control_tail, code: "TS2322", column: 14),
  ControlSpec(label: "module-control", file: "src/coordinator.ts", find: "", replace: coordinator_control_tail, code: "TS2322", column: 14),
  ControlSpec(label: "entry-member", file: "entry.ts", find: "", replace: "export const stuffControlMember = EMPTY_OCI_SNAPSHOT.bogusMember;\n"),
  ControlSpec(label: "entry-arg", file: "entry.ts", find: "", replace: "export const stuffControlArg = sha256(42);\n"),
  ControlSpec(label: "entry-arg-local", file: "entry.ts", find: "", replace: "export const stuffControlArgLocal = utf8ByteLength(42);\n"),
  ControlSpec(label: "entry-generic", file: "entry.ts", find: "", replace: "export const stuffControlGeneric = [1, 2].map((x: string) => x.length);\n"),
  ControlSpec(label: "entry-return", file: "entry.ts", find: "  return new TextEncoder().encode(text).byteLength;", replace: "  return \"bytes\";"),
  ControlSpec(label: "entry-return-append", file: "entry.ts", find: "", replace: "export function stuffControlReturn(): number { return \"bytes\"; }\n"),
  ControlSpec(label: "entry-import", file: "entry.ts", find: "", replace: "import { missingTelemetry } from \"./src/telemetry.js\";\nexport const stuffControlImport = missingTelemetry;\n"),
]

guard args.len() == 1 or (args.len() == 2 and args[1] == "--tamper") else {
  print $usage
  exit 2
}

let tamper = args.len() == 2
let tsc = path.absolute(fp"{args[0]}")?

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

pure mutation_apply(original: Str, find: Str, replace: Str) -> Str {
  return original + replace when find == ""
  original.replace(find, with: replace)
}

pure as_main(items: List[Expected]) -> List[Expected] {
  [Expected(path: if item.path == "entry.ts" { "main.ts" } else { item.path }, line: item.line, column: item.column, code: item.code) for item in items]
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

var receipt: Map[Any] = {tool: "stuff-types", tamper: tamper, source: {repository: source_repository, revision: source_revision}}

let head_run = run.capture --text git rev-parse HEAD
let status_run = run.capture --text git status --porcelain --untracked-files=no
let dirty: List[List[Str]] = collect {
  for line in status_run.stdout.split("\n") {
    continue when line.byte_len() < 4
    let path = line.byte_slice(3, line.byte_len() - 3)
    yield [path, snapshot.file_sha(fp"{path}")]
  }
}
receipt["git"] = {head: head_run.stdout.trim(), dirty: dirty}

let fixtures = [
  snapshot.Recorded(name: "entry.ts", sha256: "45d1faf8cc39531f3de7732eb1965c09a7982c61c36d162a40c862715e5b1b0b"),
  snapshot.Recorded(name: "tsconfig.json", sha256: "b16120b0613e7ffc3278a3de532dcb2d9bb58abae151546fd0a6b0201a6f65c9"),
  snapshot.Recorded(name: "src/coordinator.ts", sha256: "42e71b11dbd0bcd7293141389f02dac2e5db065e605f3fe8324031922e2d981c"),
  snapshot.Recorded(name: "src/gateway.ts", sha256: "a5ef7c7ba2ea5f31ce678852bd0ea80a36a6d2baa6e2e423bdd757eb985411ea"),
  snapshot.Recorded(name: "src/globals.d.ts", sha256: "8301ac01215cf8bfd129aaa88b2a1c941cfdad4297e96b01b6a393b564cb4f2e"),
  snapshot.Recorded(name: "src/runtime-types.ts", sha256: "6260b19bc68c1d878e93d4be13847d564a534980df54ef4e365b35da9647cf05"),
  snapshot.Recorded(name: "src/s3.ts", sha256: "13163467dd58deaff18be1ca5ecc5508328c768325722468680a93dc434fa206"),
  snapshot.Recorded(name: "src/sigv4.ts", sha256: "a75a0d5268c540535208c160f1a43116eea3451bad941a9a45b6a6315acc173b"),
  snapshot.Recorded(name: "src/telemetry.ts", sha256: "62cc391e99da5e7cbc17f9bb49ba3dbe6aea564d8ed030a2ed774edf01101e6b"),
  snapshot.Recorded(name: "build/wasm/stuff_worker.d.ts", sha256: "7f795925dd1ade7f5a69c10bcb24f4d90ef0454bd2d58b0b726dedb7fed85ae0"),
  snapshot.Recorded(name: "build/wasm/stuff_worker.js", sha256: "ba66ac1e473d6f35288675aaac63b55751460717cc70c7599292d1ae141b1403"),
  snapshot.Recorded(name: "build/wasm/stuff_worker_bg.wasm.d.ts", sha256: "653fa74fee0c6390b174f6118a7f3239fa7551ee89dac161a3e5d31dc6da875a"),
  snapshot.Recorded(name: "vendor/stats-producer/frames.d.ts", sha256: "56ec696cae79aaf82dbf1ec93ce3ac68a0a7240591adf895aa4c51046e1b38da"),
  snapshot.Recorded(name: "vendor/stats-producer/frames.js", sha256: "04a21e3cb238644aebadc3bf5cc481dd6077bfa8dd4c4f368fbc233fdad6d076"),
  snapshot.Recorded(name: "vendor/stats-producer/index.d.ts", sha256: "114bda3a1972e646e6778004f26142b0e3fbcd9af1e733f77868c53b354292eb"),
  snapshot.Recorded(name: "vendor/stats-producer/index.js", sha256: "ec0668bc9bd88865fea0b178940bc10aeccc4aedbfca492eee4001420ed197c8"),
  snapshot.Recorded(name: "vendor/stats-producer/protocol.d.ts", sha256: "50fd40b4b834695b08ab68f0d304dcb43a3e8934af1e52df8175a5df19dfdbaf"),
  snapshot.Recorded(name: "vendor/stats-producer/protocol.js", sha256: "a7a3c2072169266d65143a32453341dac88e51775e87da86b7f5c9cf1b3b8d53"),
  snapshot.Recorded(name: "vendor/stats-producer/upstream.json", sha256: "012d7537c33f40b271ffacce1967e72041fe97353f3d7aa7e0aeb89a6a18b475"),
]
var inputs: List[List[Str]] = []
match snapshot.verify_inputs(fixture_root, fixtures) {
  Ok(checked) => { inputs = checked }
  Err(error) => {
    receipt["inputs"] = inputs
    print $error.message
    let code = finish(receipt, f"input-mismatch: {error.message}", 2)
    exit code
  }
}
receipt["inputs"] = inputs

let tsc_digest = snapshot.file_sha(tsc)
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
print f"source: {source_repository} revision {source_revision}"
print f"fixtures: {fixtures.len()} current stuff worker inputs match their recorded sha256"

let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
let pkg = fp"{root}/package"
let lib_dir = tsc.parent()
# The Worker's tsconfig selects lib ES2022, DOM and DOM.Iterable; the lib closure is that union's reference closure, not the esnext default.
let lib_sources = standard.load_options(lib_dir, resolver.LibraryOptions("ES2022", ["ES2022", "DOM", "DOM.Iterable"], false))?
guard lib_sources.len() == 59 else {
  print f"input mismatch: {lib_dir} es2022+dom lib closure has {lib_sources.len()} files, expected 59"
  workspace.close()
  let code = finish(receipt, "input-mismatch: lib closure", 2)
  exit code
}
var lib_digest_lines = ""
for name in [source.name for source in lib_sources] |> sort() {
  let path = fp"{lib_dir}/{name}"
  lib_digest_lines += f"{name}:{snapshot.file_sha(path)}\n"
}
fp"{root}/lib-closure.txt".write(lib_digest_lines)
let lib_digest = snapshot.file_sha(fp"{root}/lib-closure.txt")
receipt["lib"] = {directory: f"{lib_dir}", target: "es2022", lib: ["ES2022", "DOM", "DOM.Iterable"], files: lib_sources.len(), digest: lib_digest}
print f"libs: {lib_sources.len()} es2022,dom,dom.iterable declaration files sha256 {lib_digest}"

for file in fixtures {
  let target = fp"{pkg}/{file.name}"
  target.parent().mkdir()
  target.write(fp"{fixture_root}/{file.name}".read_bytes()?)
}
# The Worker's tsconfig include (entry.ts, src/**/*.ts, build/wasm/*.d.ts) is replaced by explicit files over the same roots, with noEmit; every other option is upstream's.
let derived_tsconfig = json.encode(
  {
    compilerOptions: {
      target: "ES2022",
      lib: ["ES2022", "DOM", "DOM.Iterable"],
      module: "ESNext",
      moduleResolution: "Bundler",
      allowImportingTsExtensions: true,
      rewriteRelativeImportExtensions: true,
      rootDir: ".",
      outDir: "build/orange/workers/default/bundle",
      sourceMap: true,
      strict: true,
      noEmitOnError: true,
      skipLibCheck: true,
      types: [],
      noEmit: true,
    },
    files: ["entry.ts", "src/globals.d.ts", "build/wasm/stuff_worker.d.ts", "build/wasm/stuff_worker_bg.wasm.d.ts"],
  },
)? + "\n"
fp"{pkg}/tsconfig.json".write(derived_tsconfig)
receipt["derived"] = {"tsconfig.json": snapshot.file_sha(fp"{pkg}/tsconfig.json")}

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

var control_want: Map[Str, List[Expected]] = {}
var entry_base = fp"{pkg}/entry.ts".read_text()?
var coordinator_base = fp"{pkg}/src/coordinator.ts".read_text()?
guard entry_base.ends_with("\n") and coordinator_base.ends_with("\n") else {
  print "input mismatch: a controlled fixture source does not end with a newline"
  workspace.close()
  let code = finish(receipt, "input-mismatch: control site", 2)
  exit code
}
for control in controls {
  let control_dir = fp"{root}/control-{control.label}"
  let control_copy = run.capture --text cp -R $pkg $control_dir
  guard control_copy.status.ok else {
    workspace.close()
    let code = finish(receipt, f"unexpected: copy of the {control.label} control project failed", 3)
    exit code
  }
  let target = fp"{control_dir}/{control.file}"
  let original = target.read_text()?
  guard control.find == "" or original.split(control.find).len() == 2 else {
    print f"input mismatch: control {control.label} text does not occur exactly once in {control.file}"
    workspace.close()
    let code = finish(receipt, f"input-mismatch: control {control.label} site", 2)
    exit code
  }
  let append_line = original.split("\n").len()
  target.write(mutation_apply(original, control.find, control.replace))
  let control_run = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $control_dir $tsc -p tsconfig.json
  let control_diags = tsc_diagnostics(control_run.stdout + "\n" + control_run.stderr)
  guard control_run.status.exited_with(2) and !control_diags.is_empty() else {
    print f"oracle mismatch: control '{control.label}' gives {control_diags.len()} diagnostics: {describe(control_diags)}"
    workspace.close()
    let code = finish(receipt, f"oracle-mismatch: control '{control.label}'", 1)
    exit code
  }
  if control.code != "" {
    var control_code = control.code
    if tamper and control.label == "entry-control" { control_code = "TS2345" }
    let expected_control = [Expected(path: control.file, line: append_line, column: control.column, code: control_code)]
    guard same_diagnostics(control_diags, expected_control) else {
      print f"oracle mismatch: control '{control.label}' gives {control_diags.len()} diagnostics: {describe(control_diags)}"
      workspace.close()
      let code = finish(receipt, f"oracle-mismatch: control '{control.label}'", 1)
      exit code
    }
  }
  control_want[control.label] = control_diags
  print f"oracle: control {control.label} {control.file}: {describe(control_diags)}"
}
let oracle_controls: List[Map[Any]] = collect {
  for control in controls {
    let want = control_want.get(control.label) ?? []
    yield {label: control.label, file: control.file, count: want.len(), diagnostics: describe(want)}
  }
}
receipt["oracle"] = {clean: 0, controls: oracle_controls}
print f"oracle: clean 0 diagnostics; {oracle_controls.len()} controls match the mutations, as Microsoft 7.1.2 reports"

# The check project: main.ts holds the entry bytes at the root (directory mode places the entry there), src/, build/wasm/ and vendor/ keep their relative paths, and the ambient *.wasm module declaration sits at the root as directory mode reads root-level declarations only. Each control mutates one real project file in the tsc scratch tree and the XTS scratch tree and requires tsc and XTS to report the same diagnostics and CLI exit.
let globals_text = fp"{pkg}/src/globals.d.ts".read_text()?
var control_results: List[Map[Any]] = []
var control_failures: List[Str] = []
var unresolved_ops = 0

env ({XTS_LIB_DIR: f"{lib_dir}"}) {
let clean_directory = fp"{root}/check-clean"
fp"{clean_directory}/src".mkdir()
fp"{clean_directory}/build/wasm".mkdir()
fp"{clean_directory}/vendor/stats-producer".mkdir()
fp"{clean_directory}/main.ts".write(entry_base)
var clean_texts: Map[Str] = {"main.ts": entry_base, "globals.d.ts": globals_text, "ambient.d.ts": print_ambient, "tsconfig.json": check_tsconfig}
for name in checked_paths {
  let source = fp"{pkg}/{name}".read_text()?
  fp"{clean_directory}/{name}".write(source)
  clean_texts[name] = source
}
fp"{clean_directory}/globals.d.ts".write(globals_text)
fp"{clean_directory}/ambient.d.ts".write(print_ambient)
fp"{clean_directory}/tsconfig.json".write(check_tsconfig)
let clean_cli = run.capture --text xsh src/xts.xsh check $clean_directory
let clean_cli_exit = if clean_cli.status.ok { 0 } else if clean_cli.status.exited_with(1) { 1 } else if clean_cli.status.exited_with(2) { 2 } else if clean_cli.status.exited_with(3) { 3 } else { -1 }
let clean_cli_codes = [code for code in clean_cli.stdout.split("\n") if code != ""]
var clean_diags: List[XtsDiag] = []
if let Ok(result) = program.directory(clean_directory, .Check) {
  unresolved_ops += result.unresolved.len()
  var names = result.sources
  if names.is_empty() { names = ["main.ts"] }
  clean_diags = render_diagnostics(result.diagnostics, clean_texts, names)
} else {
  workspace.close()
  let code = finish(receipt, "unexpected: XTS project directory failed for clean", 3)
  exit code
}
let clean_unsupported = [item for item in clean_diags if item.unsupported]
if !clean_unsupported.is_empty() {
  let first = clean_unsupported[0]
  let where = f"{first.file}:{first.line}:{first.column}"
  receipt["xts"] = {case: "clean", cli_exit: clean_cli_exit, cli_codes: clean_cli_codes, diagnostics: clean_diags.len(), first: f"{first.file}({first.line},{first.column}): error {first.code}: {first.message}"}
  print f"xts: clean: CLI exit {clean_cli_exit}, {clean_diags.len()} diagnostics; first {first.file}({first.line},{first.column}): error {first.code}: {first.message}"
  workspace.close()
  print f"blocked: XTS check unsupported at {where}"
  let code = finish(receipt, f"blocked: XTS check unsupported at {where}", 1)
  exit code
}
if !clean_diags.is_empty() {
  let first = clean_diags[0]
  let where = f"{first.file}:{first.line}:{first.column}"
  receipt["xts"] = {case: "clean", cli_exit: clean_cli_exit, cli_codes: clean_cli_codes, diagnostics: clean_diags.len(), first: f"{first.file}({first.line},{first.column}): error {first.code}: {first.message}"}
  print f"xts: clean: CLI exit {clean_cli_exit}, {clean_diags.len()} diagnostics; first {first.file}({first.line},{first.column}): error {first.code}: {first.message}"
  workspace.close()
  print f"blocked: XTS check reports {first.code} at {where} on the clean project"
  let code = finish(receipt, f"blocked: XTS check reports {first.code} at {where}", 1)
  exit code
}
let clean_cli_ok = clean_cli.status.ok and clean_cli.stdout.trim() == "" and clean_cli.stderr.trim() == ""
if clean_diags.is_empty() and clean_cli_ok {
  print f"xts: clean: 0 diagnostics match Microsoft 7.1.2; CLI exit {clean_cli_exit}"
} else {
  print f"xts mismatch: clean: CLI exit {clean_cli_exit} codes {clean_cli_codes.join(",")}"
  workspace.close()
  let code = finish(receipt, "xts-mismatch: clean", 1)
  exit code
}
for control in controls {
  let directory = fp"{root}/check-{control.label}"
  fp"{directory}/src".mkdir()
  fp"{directory}/build/wasm".mkdir()
  fp"{directory}/vendor/stats-producer".mkdir()
  var entry = entry_base
  if control.file == "entry.ts" { entry = mutation_apply(entry_base, control.find, control.replace) }
  fp"{directory}/main.ts".write(entry)
  var texts: Map[Str] = {"main.ts": entry, "globals.d.ts": globals_text, "ambient.d.ts": print_ambient, "tsconfig.json": check_tsconfig}
  for name in checked_paths {
    var source = fp"{pkg}/{name}".read_text()?
    if name == control.file { source = mutation_apply(source, control.find, control.replace) }
    fp"{directory}/{name}".write(source)
    texts[name] = source
  }
  fp"{directory}/globals.d.ts".write(globals_text)
  fp"{directory}/ambient.d.ts".write(print_ambient)
  fp"{directory}/tsconfig.json".write(check_tsconfig)
  let cli = run.capture --text xsh src/xts.xsh check $directory
  let cli_exit = if cli.status.ok { 0 } else if cli.status.exited_with(1) { 1 } else if cli.status.exited_with(2) { 2 } else if cli.status.exited_with(3) { 3 } else { -1 }
  let cli_codes = [code for code in cli.stdout.split("\n") if code != ""]
  var diags: List[XtsDiag] = []
  if let Ok(result) = program.directory(directory, .Check) {
    unresolved_ops += result.unresolved.len()
    var names = result.sources
    if names.is_empty() { names = ["main.ts"] }
    diags = render_diagnostics(result.diagnostics, texts, names)
  } else {
    workspace.close()
    let code = finish(receipt, f"unexpected: XTS project directory failed for {control.label}", 3)
    exit code
  }
  let want: List[Expected] = as_main(control_want.get(control.label) ?? [])
  let want_codes = [item.code for item in want]
  let actual = [Expected(path: item.file, line: item.line, column: item.column, code: item.code) for item in diags]
  let first_diag = if diags.is_empty() { "" } else { f"{diags[0].file}({diags[0].line},{diags[0].column}): error {diags[0].code}: {diags[0].message}" }
  receipt["xts"] = {case: control.label, cli_exit: cli_exit, cli_codes: cli_codes, diagnostics: diags.len(), first: first_diag}
  let unsupported = [item for item in diags if item.unsupported]
  if !unsupported.is_empty() {
    control_results += [{label: control.label, file: control.file, tsc: describe(want), xts: describe(actual), cli_exit: cli_exit, match: false}]
    receipt["controls"] = control_results
    let first = unsupported[0]
    let detail = f"blocked: control '{control.label}' XTS unsupported at {first.file}:{first.line}:{first.column}: {first.code}"
    print $detail
    control_failures += [detail]
    continue
  }
  let cli_ok = cli.status.exited_with(1) and cli_codes == want_codes and cli.stderr.trim() == ""
  let matched = same_diagnostics(actual, want) and cli_ok
  control_results += [{label: control.label, file: control.file, tsc: describe(want), xts: describe(actual), cli_exit: cli_exit, match: matched}]
  receipt["controls"] = control_results
  if matched {
    print f"xts: control {control.label}: {diags.len()} diagnostics match Microsoft 7.1.2; CLI exit {cli_exit}"
    continue
  }
  let detail = f"blocked: control '{control.label}' ({control.file}) expects {describe(want)}; XTS reports {describe(actual)}; CLI exit {cli_exit} codes {cli_codes.join(",")}"
  print f"xts: control {control.label}: CLI exit {cli_exit}, {diags.len()} diagnostics; first {first_diag}"
  print $detail
  control_failures += [detail]
}
}

receipt["control_count"] = controls.len()
receipt["unresolved"] = unresolved_ops
workspace.close()
if !control_failures.is_empty() {
  let code = finish(receipt, control_failures[0], 1)
  exit code
}
guard unresolved_ops == 0 else {
  print f"unresolved: XTS check recorded {unresolved_ops} unresolved operations"
  let code = finish(receipt, "unresolved: XTS check recorded unresolved operations", 1)
  exit code
}
let code = finish(receipt, "qualified", 0)
exit code
