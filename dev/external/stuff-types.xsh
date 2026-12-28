##! Qualify XTS's native checker on the Stuff 3.0.2 Worker project against Microsoft tsc 7.1.2.
use src.checker.standard
use src.core.locations
use src.core.model
use src.project.program
use src.resolve.resolver

type Recorded = {name: Str, sha256: Str}
type Expected = {path: Str, line: Int, column: Int, code: Str}
type XtsDiag = {file: Str, line: Int, column: Int, code: Str, message: Str, unsupported: Bool}
type CaseSpec = {label: Str, entry: Str, coordinator: Str, expected: List[Expected]}

const usage = "usage: xsh dev/external/stuff-types.xsh -- TSC [--tamper]"
const print_ambient = "declare function print(x: number): void;\n"
const source_repository = "https://github.com/laputa-systems/stuff"
const source_revision = "43c9b4a25fcca0cb055d3e087ea59b0b1b2a8278"
const entry_control_tail = "export const stuffTypeControl: number = \"x\";\n"
const coordinator_control_tail = "export const stuffModuleControl: number = \"y\";\n"
const check_tsconfig = "{\"compilerOptions\":{\"moduleResolution\":\"bundler\",\"target\":\"es2022\",\"lib\":[\"ES2022\",\"DOM\",\"DOM.Iterable\"]}}\n"
const checked_paths = ["src/coordinator.ts", "src/gateway.ts", "src/globals.d.ts", "src/runtime-types.ts", "src/s3.ts", "src/sigv4.ts", "src/telemetry.ts", "build/wasm/stuff_worker.d.ts", "build/wasm/stuff_worker.js", "build/wasm/stuff_worker_bg.wasm.d.ts", "vendor/stats-producer/frames.d.ts", "vendor/stats-producer/frames.js", "vendor/stats-producer/index.d.ts", "vendor/stats-producer/index.js", "vendor/stats-producer/protocol.d.ts", "vendor/stats-producer/protocol.js", "vendor/stats-producer/upstream.json"]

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
    yield [path, file_sha(fp"{path}")]
  }
}
receipt["git"] = {head: head_run.stdout.trim(), dirty: dirty}

let fixtures = [
  Recorded(name: "entry.ts", sha256: "a78fb337ec8c74ffe6eb69622a743e8343cf1bfcc15292272cc99a6f83b851cf"),
  Recorded(name: "tsconfig.json", sha256: "b16120b0613e7ffc3278a3de532dcb2d9bb58abae151546fd0a6b0201a6f65c9"),
  Recorded(name: "src/coordinator.ts", sha256: "42e71b11dbd0bcd7293141389f02dac2e5db065e605f3fe8324031922e2d981c"),
  Recorded(name: "src/gateway.ts", sha256: "a5fa1df60a0e922dff71c3eae4f0e72fb1d59eb7263ca8eb9a89b61b4dbf7e62"),
  Recorded(name: "src/globals.d.ts", sha256: "8301ac01215cf8bfd129aaa88b2a1c941cfdad4297e96b01b6a393b564cb4f2e"),
  Recorded(name: "src/runtime-types.ts", sha256: "6260b19bc68c1d878e93d4be13847d564a534980df54ef4e365b35da9647cf05"),
  Recorded(name: "src/s3.ts", sha256: "13163467dd58deaff18be1ca5ecc5508328c768325722468680a93dc434fa206"),
  Recorded(name: "src/sigv4.ts", sha256: "a75a0d5268c540535208c160f1a43116eea3451bad941a9a45b6a6315acc173b"),
  Recorded(name: "src/telemetry.ts", sha256: "62cc391e99da5e7cbc17f9bb49ba3dbe6aea564d8ed030a2ed774edf01101e6b"),
  Recorded(name: "build/wasm/stuff_worker.d.ts", sha256: "7f795925dd1ade7f5a69c10bcb24f4d90ef0454bd2d58b0b726dedb7fed85ae0"),
  Recorded(name: "build/wasm/stuff_worker.js", sha256: "9fd9c45a33bde63731cc6637fb596127074a895ea53a34d8a64ad38fec260865"),
  Recorded(name: "build/wasm/stuff_worker_bg.wasm.d.ts", sha256: "653fa74fee0c6390b174f6118a7f3239fa7551ee89dac161a3e5d31dc6da875a"),
  Recorded(name: "vendor/stats-producer/frames.d.ts", sha256: "56ec696cae79aaf82dbf1ec93ce3ac68a0a7240591adf895aa4c51046e1b38da"),
  Recorded(name: "vendor/stats-producer/frames.js", sha256: "04a21e3cb238644aebadc3bf5cc481dd6077bfa8dd4c4f368fbc233fdad6d076"),
  Recorded(name: "vendor/stats-producer/index.d.ts", sha256: "114bda3a1972e646e6778004f26142b0e3fbcd9af1e733f77868c53b354292eb"),
  Recorded(name: "vendor/stats-producer/index.js", sha256: "ec0668bc9bd88865fea0b178940bc10aeccc4aedbfca492eee4001420ed197c8"),
  Recorded(name: "vendor/stats-producer/protocol.d.ts", sha256: "50fd40b4b834695b08ab68f0d304dcb43a3e8934af1e52df8175a5df19dfdbaf"),
  Recorded(name: "vendor/stats-producer/protocol.js", sha256: "a7a3c2072169266d65143a32453341dac88e51775e87da86b7f5c9cf1b3b8d53"),
  Recorded(name: "vendor/stats-producer/upstream.json", sha256: "012d7537c33f40b271ffacce1967e72041fe97353f3d7aa7e0aeb89a6a18b475"),
]
var inputs: List[List[Str]] = []
for file in fixtures {
  let path = f"tests/external/stuff/{file.name}"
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
print f"source: {source_repository} revision {source_revision}"
print f"fixtures: {fixtures.len()} stuff 3.0.2 worker inputs match their recorded sha256"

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
  lib_digest_lines += f"{name}:{file_sha(path)}\n"
}
fp"{root}/lib-closure.txt".write(lib_digest_lines)
let lib_digest = file_sha(fp"{root}/lib-closure.txt")
receipt["lib"] = {directory: f"{lib_dir}", target: "es2022", lib: ["ES2022", "DOM", "DOM.Iterable"], files: lib_sources.len(), digest: lib_digest}
print f"libs: {lib_sources.len()} es2022,dom,dom.iterable declaration files sha256 {lib_digest}"

for file in fixtures {
  let target = fp"{pkg}/{file.name}"
  target.parent().mkdir()
  target.write(fp"tests/external/stuff/{file.name}".read_bytes()?)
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
receipt["derived"] = {"tsconfig.json": file_sha(fp"{pkg}/tsconfig.json")}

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

let entry_text = fp"{pkg}/entry.ts".read_text()?
let coordinator_text = fp"{pkg}/src/coordinator.ts".read_text()?
guard entry_text.ends_with("\n") and coordinator_text.ends_with("\n") else {
  print "input mismatch: a controlled fixture source does not end with a newline"
  workspace.close()
  let code = finish(receipt, "input-mismatch: control site", 2)
  exit code
}
let entry_control_text = entry_text + entry_control_tail
let coordinator_control_text = coordinator_text + coordinator_control_tail
let entry_control_lines = entry_text.split("\n").len() - 1
let coordinator_control_lines = coordinator_text.split("\n").len() - 1

let entry_dir = fp"{root}/entry-control"
let entry_copy = run.capture --text cp -R $pkg $entry_dir
guard entry_copy.status.ok else {
  workspace.close()
  let code = finish(receipt, "unexpected: copy of the entry-control project failed", 3)
  exit code
}
fp"{entry_dir}/entry.ts".write(entry_control_text)
let entry_run = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $entry_dir $tsc -p tsconfig.json
let entry_diags = tsc_diagnostics(entry_run.stdout + "\n" + entry_run.stderr)
let control_code = if tamper { "TS2345" } else { "TS2322" }
let entry_expected = [Expected(path: "entry.ts", line: entry_control_lines + 1, column: 14, code: control_code)]
guard entry_run.status.exited_with(2) and same_diagnostics(entry_diags, entry_expected) else {
  print f"oracle mismatch: entry-control gives {entry_diags.len()} diagnostics: {describe(entry_diags)}"
  workspace.close()
  let code = finish(receipt, "oracle-mismatch: entry control", 1)
  exit code
}

let module_dir = fp"{root}/module-control"
let module_copy = run.capture --text cp -R $pkg $module_dir
guard module_copy.status.ok else {
  workspace.close()
  let code = finish(receipt, "unexpected: copy of the module-control project failed", 3)
  exit code
}
fp"{module_dir}/src/coordinator.ts".write(coordinator_control_text)
let module_run = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $module_dir $tsc -p tsconfig.json
let module_diags = tsc_diagnostics(module_run.stdout + "\n" + module_run.stderr)
let module_expected = [Expected(path: "src/coordinator.ts", line: coordinator_control_lines + 1, column: 14, code: "TS2322")]
guard module_run.status.exited_with(2) and same_diagnostics(module_diags, module_expected) else {
  print f"oracle mismatch: module-control gives {module_diags.len()} diagnostics: {describe(module_diags)}"
  workspace.close()
  let code = finish(receipt, "oracle-mismatch: module control", 1)
  exit code
}

receipt["oracle"] = {clean: 0, entry_control: entry_diags.len(), module_control: module_diags.len()}
print f"oracle: clean 0 diagnostics; entry-control {entry_diags.len()} diagnostics ({control_code} at {entry_control_lines + 1}:14); module-control {module_diags.len()} diagnostics (TS2322 at {coordinator_control_lines + 1}:14), as Microsoft 7.1.2 reports"

# The check project: main.ts holds the entry bytes at the root (directory mode places the entry there), src/, build/wasm/ and vendor/ keep their relative paths, and the ambient *.wasm module declaration sits at the root as directory mode reads root-level declarations only.
let globals_text = fp"{pkg}/src/globals.d.ts".read_text()?
var cases: List[CaseSpec] = [
  CaseSpec(label: "clean", entry: entry_text, coordinator: coordinator_text, expected: []),
  CaseSpec(label: "entry-control", entry: entry_control_text, coordinator: coordinator_text, expected: as_main(entry_diags)),
  CaseSpec(label: "module-control", entry: entry_text, coordinator: coordinator_control_text, expected: as_main(module_diags)),
]

var unresolved_ops = 0
env ({XTS_LIB_DIR: f"{lib_dir}"}) {
for spec in cases {
  let directory = fp"{root}/check-{spec.label}"
  fp"{directory}/src".mkdir()
  fp"{directory}/build/wasm".mkdir()
  fp"{directory}/vendor/stats-producer".mkdir()
  fp"{directory}/main.ts".write(spec.entry)
  var texts: Map[Str] = {"main.ts": spec.entry, "globals.d.ts": globals_text, "ambient.d.ts": print_ambient, "tsconfig.json": check_tsconfig}
  for name in checked_paths {
    let source = fp"{pkg}/{name}".read_text()?
    let text = if name == "src/coordinator.ts" { spec.coordinator } else { source }
    fp"{directory}/{name}".write(text)
    texts[name] = text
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
    print f"blocked: XTS check reports {first.code} at {where} on the clean project"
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
