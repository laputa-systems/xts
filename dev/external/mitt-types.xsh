##! Qualify XTS's native checker on mitt's type-level tests against Microsoft tsc 7.1.2.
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

const usage = "usage: xsh dev/external/mitt-types.xsh -- TSC [--tamper]"
const markers = "// @ts-expect-error"
const unused_before = "emitter.on('foo', barHandler);"
const unused_after = "emitter.on('foo', fooHandler);"
const marker_before = "\t// @ts-expect-error\n\temitter.on('foo', barHandler);"
const marker_after = "\t//\n\temitter.on('foo', barHandler);"
const print_ambient = "declare function print(x: number): void;\n"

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

pure as_main(items: List[Expected]) -> List[Expected] {
  [Expected(path: if item.path == "test/test-types-compilation.ts" { "main.ts" } else { item.path }, line: item.line, column: item.column, code: item.code) for item in items]
}

pure render_diagnostics(diagnostics: List[model.Diagnostic], main_text: Str, src_text: Str) -> List[XtsDiag] {
  collect {
    for item in diagnostics {
      let file = if item.file.index == 0 { "main.ts" } else if item.file.index == 1 { "src/index.ts" } else { f"file{item.file.index}.ts" }
      let text = if item.file.index == 0 { main_text } else { src_text }
      let at = locations.locate(text, item.span) ?? locations.origin
      yield XtsDiag(file:, line: at.line + 1, column: at.column + 1, code: item.code, message: item.message.replace("\n", with: " "), unsupported: item.category == .Unsupported)
    }
  }
}

var receipt: Map[Any] = {tool: "mitt-types", tamper: tamper}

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
  Recorded(name: "src/index.ts", sha256: "1536a2dd71d64785d811076beee6d970583ca555dd34ce839face641a200054b"),
  Recorded(name: "test/test-types-compilation.ts", sha256: "ea625d6ba9a8bd1b44ab24715bd84745db2a38efec69d3441c1774bd89c67bc8"),
  Recorded(name: "package.json", sha256: "99966ad2891dfe56614f039f5d03ada4bda6dba810952272ae57359abb527b91"),
  Recorded(name: "tsconfig.json", sha256: "2569f69082a5b5e094466fdb4b5db9c8294b00e9c6d659b8a5571c77c695c9ec"),
  Recorded(name: "LICENSE", sha256: "1cab22f196264195a4caec8ca5630170fdde76ee8f43346e47021d087332d3b0"),
]
var inputs: List[List[Str]] = []
for file in fixtures {
  let path = f"tests/external/mitt/{file.name}"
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
print f"fixtures: {fixtures.len()} mitt 3.0.1 inputs match their recorded sha256"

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
fp"{pkg}/src".mkdir()
fp"{pkg}/test".mkdir()
for file in fixtures {
  fp"{pkg}/{file.name}".write(fp"tests/external/mitt/{file.name}".read_bytes()?)
}

let decl = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $pkg $tsc src/index.ts --ignoreConfig --declaration --emitDeclarationOnly --strict --skipLibCheck --esModuleInterop --moduleResolution bundler --module esnext --target es2015 --outDir .
guard decl.status.ok and decl.stdout.trim() == "" and decl.stderr.trim() == "" else {
  print "oracle mismatch: Microsoft tsc declaration emit of src/index.ts failed"
  print $decl.stdout
  print $decl.stderr
  workspace.close()
  let code = finish(receipt, "oracle-mismatch: declaration emit", 1)
  exit code
}
let index_digest = file_sha(fp"{pkg}/index.d.ts")
guard index_digest == "b55d63cfd2ba5cc013980284fe155690573fe48511bf33ea07acd71280736478" else {
  print f"oracle mismatch: derived index.d.ts has sha256 {index_digest}, expected b55d63cfd2ba5cc013980284fe155690573fe48511bf33ea07acd71280736478"
  workspace.close()
  let code = finish(receipt, "oracle-mismatch: derived index.d.ts", 1)
  exit code
}

let derived_tsconfig = json.encode(
  {
    compilerOptions: {
      target: "es2015",
      module: "esnext",
      moduleResolution: "bundler",
      strict: true,
      skipLibCheck: true,
      esModuleInterop: true,
      types: [],
      noEmit: true,
    },
    files: ["src/index.ts", "test/test-types-compilation.ts"],
  },
)? + "\n"
fp"{pkg}/tsconfig.json".write(derived_tsconfig)
receipt["derived"] = {"index.d.ts": index_digest, "tsconfig.json": file_sha(fp"{pkg}/tsconfig.json")}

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

let test_text = fp"{pkg}/test/test-types-compilation.ts".read_text()?
guard test_text.split(markers).len() == 11 else {
  print "input mismatch: test/test-types-compilation.ts does not hold 10 @ts-expect-error markers"
  workspace.close()
  let code = finish(receipt, "input-mismatch: marker count", 2)
  exit code
}
let blanked_text = test_text.replace(markers, with: "//")
guard test_text.split(unused_before).len() == 2 else {
  print "input mismatch: line 27 call not found exactly once"
  workspace.close()
  let code = finish(receipt, "input-mismatch: unused-marker control site", 2)
  exit code
}
let unused_text = test_text.replace(unused_before, with: unused_after)
guard test_text.split(marker_before).len() == 2 else {
  print "input mismatch: first marker and line 27 call not found exactly once"
  workspace.close()
  let code = finish(receipt, "input-mismatch: single-marker control site", 2)
  exit code
}
let single_text = test_text.replace(marker_before, with: marker_after)

let blanked_dir = fp"{root}/blanked"
let blanked_copy = run.capture --text cp -R $pkg $blanked_dir
guard blanked_copy.status.ok else {
  workspace.close()
  let code = finish(receipt, "unexpected: copy of the blanked project failed", 3)
  exit code
}
fp"{blanked_dir}/test/test-types-compilation.ts".write(blanked_text)
let blanked_run = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $blanked_dir $tsc -p tsconfig.json
let blanked_diags = tsc_diagnostics(blanked_run.stdout + "\n" + blanked_run.stderr)
let first_code = if tamper { "TS2345" } else { "TS2769" }
let blanked_expected = [
  Expected(path: "test/test-types-compilation.ts", line: 27, column: 20, code: first_code),
  Expected(path: "test/test-types-compilation.ts", line: 32, column: 20, code: "TS2769"),
  Expected(path: "test/test-types-compilation.ts", line: 38, column: 13, code: "TS2769"),
  Expected(path: "test/test-types-compilation.ts", line: 46, column: 21, code: "TS2769"),
  Expected(path: "test/test-types-compilation.ts", line: 51, column: 21, code: "TS2769"),
  Expected(path: "test/test-types-compilation.ts", line: 57, column: 14, code: "TS2769"),
  Expected(path: "test/test-types-compilation.ts", line: 65, column: 28, code: "TS2345"),
  Expected(path: "test/test-types-compilation.ts", line: 69, column: 15, code: "TS2345"),
  Expected(path: "test/test-types-compilation.ts", line: 71, column: 22, code: "TS2345"),
  Expected(path: "test/test-types-compilation.ts", line: 77, column: 22, code: "TS2345"),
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
fp"{unused_dir}/test/test-types-compilation.ts".write(unused_text)
let unused_run = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $unused_dir $tsc -p tsconfig.json
let unused_diags = tsc_diagnostics(unused_run.stdout + "\n" + unused_run.stderr)
let unused_expected = [Expected(path: "test/test-types-compilation.ts", line: 26, column: 2, code: "TS2578")]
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
fp"{single_dir}/test/test-types-compilation.ts".write(single_text)
let single_run = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $single_dir $tsc -p tsconfig.json
let single_diags = tsc_diagnostics(single_run.stdout + "\n" + single_run.stderr)
let single_expected = [Expected(path: "test/test-types-compilation.ts", line: 27, column: 20, code: "TS2769")]
guard single_run.status.exited_with(2) and same_diagnostics(single_diags, single_expected) else {
  print f"oracle mismatch: single-marker control gives {single_diags.len()} diagnostics: {describe(single_diags)}"
  workspace.close()
  let code = finish(receipt, "oracle-mismatch: single-marker control", 1)
  exit code
}

let ts2769 = count_code(blanked_diags, "TS2769")
let ts2345 = count_code(blanked_diags, "TS2345")
receipt["oracle"] = {
  clean: 0,
  blanked: blanked_diags.len(),
  ts2769: ts2769,
  ts2345: ts2345,
  unused_marker: unused_diags.len(),
  single_marker: single_diags.len(),
}
print f"oracle: clean 0 diagnostics; blanked {blanked_diags.len()} diagnostics (TS2769 x{ts2769}, TS2345 x{ts2345}); unused-marker TS2578 at 26:2; single-marker-removed TS2769 at 27:20, as Microsoft 7.1.2 reports"

let source_text = fp"{pkg}/src/index.ts".read_text()?
let check_tsconfig = json.encode({compilerOptions: {moduleResolution: "bundler", target: "esnext"}})? + "\n"
var cases: List[CaseSpec] = [
  CaseSpec(label: "clean", text: test_text, expected: []),
  CaseSpec(label: "blanked", text: blanked_text, expected: as_main(blanked_diags)),
  CaseSpec(label: "unused-marker", text: unused_text, expected: as_main(unused_diags)),
  CaseSpec(label: "single-marker-removed", text: single_text, expected: as_main(single_diags)),
]

var unresolved_ops = 0
env ({XTS_LIB_DIR: f"{lib_dir}", XTS_ENV_CACHE: env_cache}) {
for spec in cases {
  let directory = fp"{root}/check-{spec.label}"
  fp"{directory}/src".mkdir()
  fp"{directory}/main.ts".write(spec.text)
  fp"{directory}/src/index.ts".write(source_text)
  fp"{directory}/tsconfig.json".write(check_tsconfig)
  fp"{directory}/ambient.d.ts".write(print_ambient)
  let cli = run.capture --text xsh src/xts.xsh check $directory
  let cli_exit = if cli.status.ok { 0 } else if cli.status.exited_with(1) { 1 } else if cli.status.exited_with(2) { 2 } else if cli.status.exited_with(3) { 3 } else { -1 }
  let cli_codes = [code for code in cli.stdout.split("\n") if code != ""]
  var diags: List[XtsDiag] = []
  if let Ok(result) = program.directory(directory, .Check) {
    unresolved_ops += result.unresolved.len()
    diags = render_diagnostics(result.diagnostics, spec.text, source_text)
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
  guard same_diagnostics(actual, spec.expected) and cli_ok else {
    print f"xts mismatch: {spec.label}: {diags.len()} diagnostics: {describe(actual)}; CLI exit {cli_exit} codes {cli_codes.join(",")}"
    print f"xts mismatch: {spec.label}: expected {describe(spec.expected)}"
    workspace.close()
    let code = finish(receipt, f"xts-mismatch: {spec.label}", 1)
    exit code
  }
  print f"xts: {spec.label}: {diags.len()} diagnostics match Microsoft 7.1.2; CLI exit {cli_exit}"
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
