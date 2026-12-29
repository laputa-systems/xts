##! Qualify XTS's native checker on the Voxl web TypeScript projects against Microsoft tsc 7.1.2.
use src.checker.standard
use src.core.locations
use src.core.model
use src.project.program
use src.resolve.resolver

type Recorded = {name: Str, sha256: Str}
type Expected = {path: Str, line: Int, column: Int, code: Str}
type XtsDiag = {file: Str, line: Int, column: Int, code: Str, message: Str, unsupported: Bool}
type ProjectSpec = {label: Str, config: Str, entry: Str, lib: List[Str], root_decl: Str, root_decl_source: Str, imports: List[Str]}
type ControlSpec = {label: Str, project: Int, file: Str, find: Str, replace: Str, code: Str = "", column: Int = 0}

const usage = "usage: xsh dev/external/voxl-types.xsh -- TSC [--tamper]"
const source_repository = "https://github.com/laputa-systems/voxl"
const source_revision = "11102c1988737199b3320958dabb30046d66a815"
const control_tail = "export const voxlTypeControl: number = \"x\";\n"
let projects: List[ProjectSpec] = [
  ProjectSpec(label: "page", config: "tsconfig.json", entry: "src/client/main.ts", lib: ["ES2022", "DOM", "DOM.Iterable"], root_decl: "dom-extra.d.ts", root_decl_source: "src/types/dom-extra.d.ts", imports: []),
  ProjectSpec(label: "worker", config: "tsconfig.worker.json", entry: "src/worker.ts", lib: ["ES2022", "WebWorker"], root_decl: "", root_decl_source: "", imports: []),
  ProjectSpec(label: "worklet", config: "tsconfig.worklet.json", entry: "src/worklets/audio.ts", lib: ["ES2022", "WebWorker"], root_decl: "worklet.d.ts", root_decl_source: "src/types/worklet.d.ts", imports: ["./src/worklets/mic"]),
]
let controls: List[ControlSpec] = [
  ControlSpec(label: "page-assign", project: 0, file: "src/client/app.ts", find: "", replace: control_tail, code: "TS2322", column: 14),
  ControlSpec(label: "page-member", project: 0, file: "src/client/app.ts", find: "", replace: "export function voxlPageMember(app: App): boolean { return app.bogusMember; }\n"),
  ControlSpec(label: "page-arg", project: 0, file: "src/protocol.ts", find: "", replace: "export const voxlPageArg = cmd.resize(\"wide\", 2);\n"),
  ControlSpec(label: "page-generic", project: 0, file: "src/client/app.ts", find: "", replace: "export const voxlPageGeneric = el<number>(\"screen\");\n"),
  ControlSpec(label: "page-return", project: 0, file: "src/protocol.ts", find: "", replace: "export function voxlPageReturn(): number { return \"wide\"; }\n"),
  ControlSpec(label: "page-import", project: 0, file: "src/client/zoom.ts", find: "import type { App } from './app';", replace: "import type { App, MissingExport } from './app';\nexport type VoxlPageImport = MissingExport;"),
  ControlSpec(label: "worker-assign", project: 1, file: "src/worker.ts", find: "", replace: control_tail, code: "TS2322", column: 14),
  ControlSpec(label: "worker-member", project: 1, file: "src/worker.ts", find: "", replace: "export function voxlWorkerMember(ws: WebSocket): boolean { return ws.bogusMember; }\n"),
  ControlSpec(label: "worker-arg", project: 1, file: "src/worker.ts", find: "", replace: "export function voxlWorkerArg(): void { cmd.ack(\"zero\"); }\n"),
  ControlSpec(label: "worker-generic", project: 1, file: "src/worker.ts", find: "", replace: "export const voxlWorkerGeneric = new Uint8Array<number>(8);\n"),
  ControlSpec(label: "worker-return", project: 1, file: "src/worker.ts", find: "", replace: "export function voxlWorkerReturn(): string { return 1; }\n"),
  ControlSpec(label: "worker-import", project: 1, file: "src/worker.ts", find: "import { Bin, cmd, parseVideoHeader, VIDEO_HEADER_BYTES } from './protocol';", replace: "import { Bin, cmd, parseVideoHeader, VIDEO_HEADER_BYTES, MissingExport } from './protocol';\nexport type VoxlWorkerImport = MissingExport;"),
  ControlSpec(label: "worklet-assign", project: 2, file: "src/worklets/audio.ts", find: "", replace: control_tail, code: "TS2322", column: 14),
  ControlSpec(label: "worklet-member", project: 2, file: "src/worklets/audio.ts", find: "", replace: "export function voxlWorkletMember(pcm: PcmChunk): boolean { return pcm.bogusMember; }\n"),
  ControlSpec(label: "worklet-arg", project: 2, file: "src/worklets/audio.ts", find: "", replace: "export function voxlWorkletArg(): void { registerProcessor(42, PcmPlayer); }\n"),
  ControlSpec(label: "worklet-generic", project: 2, file: "src/worklets/audio.ts", find: "", replace: "export const voxlWorkletGeneric = new Uint8Array<number>(8);\n"),
  ControlSpec(label: "worklet-return", project: 2, file: "src/worklets/audio.ts", find: "", replace: "export function voxlWorkletReturn(): number { return \"pcm\"; }\n"),
  ControlSpec(label: "worklet-import", project: 2, file: "src/worklets/audio.ts", find: "import type { PcmChunk } from '../protocol';", replace: "import type { PcmChunk, MissingExport } from '../protocol';\nexport type VoxlWorkletImport = MissingExport;"),
]
let fixtures = [
  Recorded(name: "src/client/app.ts", sha256: "a9141e0a5fbdd9d637f216c6b6f2e2f69af27ff5907f04a1c33fa92638d5c2f9"),
  Recorded(name: "src/client/audio.ts", sha256: "e5b3ec09a59840c012c85c019820137e710023f263ce20a7cac1c5ec38ac24c8"),
  Recorded(name: "src/client/clipboard.ts", sha256: "e1a8f68b8eb7f138a080ea8987eb1d006cfc213f1338134f3b4bdf6f13f51a9d"),
  Recorded(name: "src/client/cursor.ts", sha256: "a306fd350f6d97748dd831dbf7542207bf3b5590cf55de68509d55614117b0a2"),
  Recorded(name: "src/client/files.ts", sha256: "1b22d99701a302f8db18385a07d5749aab70bb805b106b6ce136504da6806252"),
  Recorded(name: "src/client/keyboard.ts", sha256: "40f7cbd401bc46db31c0d77fd167f58482c4b9c9001a50fd7bd8b3c79dec82f0"),
  Recorded(name: "src/client/main.ts", sha256: "8a4705e79d382193503c9fec8f990703951e56e90106fb3ac02eab86a447b643"),
  Recorded(name: "src/client/mic.ts", sha256: "4eb55c53f73173df49b0a0c353464c3ad8936a1285c6a9c697cf8f6803c21948"),
  Recorded(name: "src/client/pointer.ts", sha256: "e3690e32d04c1ee7ede63fe93fc6583f8a1f0249b7f4188dfe9ccc136a66d1ad"),
  Recorded(name: "src/client/resize.ts", sha256: "9bc9dc3136aafe4a11996e7f0c937a77831d429208ebfce4aacea3dc60e9bc46"),
  Recorded(name: "src/client/toolbar.ts", sha256: "a9ddf654a85e857acb57f6f86ec210fcb38d1c4bfb1baaa879fff31caa3016e2"),
  Recorded(name: "src/client/touch.ts", sha256: "1a9d48275ee9c3d246daced7f10e8398d6be95465ccb8d769496f4e569ccba67"),
  Recorded(name: "src/client/video.ts", sha256: "86f3900a0350e3fdc8f42b9f3208e41740f4832e09acc91ee95fd515ec7493e3"),
  Recorded(name: "src/client/zoom.ts", sha256: "ae6882f99818e4eac830f359f5b60a528f44574cf7c4f010d3635bb562d73c1f"),
  Recorded(name: "src/protocol.ts", sha256: "291945e7e83e4c7f9045a067c602534910c4f616003aef07c48606c55d6357cc"),
  Recorded(name: "src/types/dom-extra.d.ts", sha256: "b2bb07a088caa9436324583c3a8cbe50c43780f1aa6c5155cd606044d6a7495e"),
  Recorded(name: "src/types/worklet.d.ts", sha256: "f8fe70318b92e4aa3563631cfc87b03330e68cb6f814ad6b09a48260f98f5d32"),
  Recorded(name: "src/worker.ts", sha256: "9ffaf9f0f22b406eb5c155987f115cf666354a1ac15a2b088c0ceebf4e48d69c"),
  Recorded(name: "src/worklets/audio.ts", sha256: "ea6e1762ccad10370f35acf6713f1bb71441dc08378efb5c26db914aed6a9413"),
  Recorded(name: "src/worklets/mic.ts", sha256: "39132f04aeb5726825f8b723043b457cdfe3bee15d95bbad2d03052c37409341"),
  Recorded(name: "tsconfig.json", sha256: "0885fd8516ebe5744e74d3e480a04f0b6f80f6ffcd0d064a6b05e086cb02dadb"),
  Recorded(name: "tsconfig.base.json", sha256: "7650b8a2ed0a2efba726148cae33ce02f2a8c6f6444e222f5300762e9d66d605"),
  Recorded(name: "tsconfig.worker.json", sha256: "ea19e24e3f7ab535d39f42e922e81681832946f95495a20defc682b202c0a5cf"),
  Recorded(name: "tsconfig.worklet.json", sha256: "d407b6484b564e44a87a1829407e22e5b22ef7e2e880fc7ce4577645371f4793"),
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

pure mutation_apply(original: Str, find: Str, replace: Str) -> Str {
  return original + replace when find == ""
  original.replace(find, with: replace)
}

# A relative module specifier written in the entry at `entry`, normalized against the project root.
pure rooted_specifier(entry: Str, specifier: Str) -> Str {
  var parts: List[Str] = []
  let segments = entry.split("/")
  for i in range(segments.len() - 1) { parts += [segments[i]] }
  for segment in specifier.split("/") {
    continue when segment == "." or segment == ""
    if segment == ".." {
      if !parts.is_empty() { parts = parts[..parts.len() - 1] }
      continue
    }
    parts += [segment]
  }
  "./" + parts.join("/")
}

# The relocated root main.ts text for a real entry module: the entry's own source with its relative import specifiers rewritten to the project root, so every line keeps its original number and every column before the specifier.
pure relocated_entry(text: Str, entry: Str) -> Str {
  var out = ""
  var rest = text
  while true {
    var hit_at = -1
    var quote = "'"
    var start = 0
    for needle in ["from '", "from \"", "import '", "import \""] {
      let at = rest.find(needle) ?? -1
      continue when at < 0
      if hit_at < 0 or at < hit_at {
        hit_at = at
        quote = needle.byte_slice(needle.byte_len() - 1, 1)
        start = at + needle.byte_len()
      }
    }
    break when hit_at < 0
    if rest.byte_slice(start, 1) != "." {
      out += rest.byte_slice(0, start)
      rest = rest.byte_slice(start, rest.byte_len() - start)
      continue
    }
    let close = rest.find(quote, start + 1) ?? -1
    break when close <= start
    let specifier = rest.byte_slice(start, close - start)
    out += rest.byte_slice(0, start) + rooted_specifier(entry, specifier)
    rest = rest.byte_slice(close, rest.byte_len() - close)
  }
  out + rest
}

# The root main.ts text for a check project: the entry (after any control mutation) relocated to the root plus the extra modules the project's tsconfig includes outside the entry's own import graph.
pure entry_main(text: Str, spec: ProjectSpec) -> Str {
  var main_text = relocated_entry(text, spec.entry)
  for path in spec.imports { main_text += "import {} from \"" + path + "\";\n" }
  main_text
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

var receipt: Map[Any] = {tool: "voxl-types", tamper: tamper}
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

var voxl = fp""
if let Ok(found) = e"VOXL_DIR" {
  voxl = fp"{found}"
} else {
  let common_run = run.capture --text git rev-parse --path-format=absolute --git-common-dir
  guard common_run.status.ok and common_run.stdout.trim() != "" else {
    print "input mismatch: cannot locate the repository root to find ../voxl"
    let code = finish(receipt, "input-mismatch: repository root", 2)
    exit code
  }
  voxl = fp"{fp"{common_run.stdout.trim()}".parent().parent()}/voxl"
}
guard fp"{voxl}/web/src/protocol.ts".exists() else {
  print f"input mismatch: {voxl} is not a voxl checkout with web/src"
  let code = finish(receipt, "input-mismatch: voxl checkout", 2)
  exit code
}
let revision_run = run.capture --text git -C $voxl rev-parse HEAD
var revision = ""
if revision_run.status.ok { revision = revision_run.stdout.trim() }
let source_info: Map[Any] = {repository: source_repository, path: f"{voxl}", pinned_revision: source_revision, revision: revision, matches_pinned: revision == source_revision}
receipt["source"] = source_info
print f"source: {source_repository} revision {revision} (pinned {source_revision}) path {voxl}"

var inputs: List[List[Str]] = []
for file in fixtures {
  let path = fp"{voxl}/web/{file.name}"
  let digest = file_sha(path)
  guard digest == file.sha256 else {
    receipt["inputs"] = inputs
    print f"input mismatch: {path} has sha256 {digest}, recorded {file.sha256}"
    let code = finish(receipt, f"input-mismatch: web/{file.name}", 2)
    exit code
  }
  inputs += [[f"web/{file.name}", digest]]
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
print f"fixtures: {fixtures.len()} voxl web inputs match their recorded sha256"

let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
let web = fp"{root}/web"
let lib_dir = tsc.parent()
# The page selects lib ES2022, DOM and DOM.Iterable; the worker and worklet select ES2022 and WebWorker. Both closures are loaded from the lib directory beside TSC.
var lib_sets: List[Map[Any]] = []
var lib_notes: List[Str] = []
for lib in [["ES2022", "DOM", "DOM.Iterable"], ["ES2022", "WebWorker"]] {
  guard let lib_sources = standard.load_options(lib_dir, resolver.LibraryOptions("ES2022", lib, false)) else {
    print f"input mismatch: {lib_dir} cannot load lib {lib.join(",")}"
    workspace.close()
    let code = finish(receipt, "input-mismatch: lib closure", 2)
    exit code
  }
  let tag = if "DOM" in lib { "dom" } else { "webworker" }
  var lib_digest_lines = ""
  for name in [source.name for source in lib_sources] |> sort() {
    lib_digest_lines += f"{name}:{file_sha(fp"{lib_dir}/{name}")}\n"
  }
  fp"{root}/lib-{tag}.txt".write(lib_digest_lines)
  let digest = file_sha(fp"{root}/lib-{tag}.txt")
  lib_sets += [{lib: lib, files: lib_sources.len(), digest: digest}]
  lib_notes += [f"{tag} {lib_sources.len()} files sha256 {digest}"]
}
receipt["lib"] = {directory: f"{lib_dir}", sets: lib_sets}
let lib_line = lib_notes.join("; ")
print f"libs: {lib_line}"

for file in fixtures {
  let target = fp"{web}/{file.name}"
  target.parent().mkdir()
  target.write(fp"{voxl}/web/{file.name}".read_bytes()?)
}

var oracle: Map[Any] = {}
var clean_oracle: Map[Any] = {}
var control_want: Map[Str, List[Expected]] = {}
for spec in projects {
  let clean_run = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $web $tsc -p $spec.config
  let clean_output = (clean_run.stdout + clean_run.stderr).trim()
  guard clean_run.status.ok and clean_output == "" else {
    print f"oracle mismatch: Microsoft tsc does not report the {spec.label} project as clean"
    print $clean_run.stdout
    print $clean_run.stderr
    workspace.close()
    let code = finish(receipt, f"oracle-mismatch: clean {spec.label}", 1)
    exit code
  }
  clean_oracle[spec.label] = 0
}
for control in controls {
  let spec = projects[control.project]
  let control_dir = fp"{root}/control-{control.label}"
  let control_copy = run.capture --text cp -R $web $control_dir
  guard control_copy.status.ok else {
    workspace.close()
    let code = finish(receipt, f"unexpected: copy of the {control.label} control project failed", 3)
    exit code
  }
  let source_path = fp"{control_dir}/{control.file}"
  let original = source_path.read_text()?
  guard control.find == "" or original.split(control.find).len() == 2 else {
    print f"input mismatch: control {control.label} text does not occur exactly once in {control.file}"
    workspace.close()
    let code = finish(receipt, f"input-mismatch: control {control.label} site", 2)
    exit code
  }
  let append_line = original.split("\n").len()
  source_path.write(mutation_apply(original, control.find, control.replace))
  let control_run = run.capture --text sh -c "cd \"$1\" && shift && exec \"$@\"" sh $control_dir $tsc -p $spec.config
  let control_diags = tsc_diagnostics(control_run.stdout + "\n" + control_run.stderr)
  guard control_run.status.exited_with(2) and !control_diags.is_empty() else {
    print f"oracle mismatch: control '{control.label}' gives {control_diags.len()} diagnostics: {describe(control_diags)}"
    workspace.close()
    let code = finish(receipt, f"oracle-mismatch: control '{control.label}'", 1)
    exit code
  }
  if control.code != "" {
    let control_code = if tamper { "TS2345" } else { control.code }
    let expected_control = [Expected(path: control.file, line: append_line, column: control.column, code: control_code)]
    guard same_diagnostics(control_diags, expected_control) else {
      print f"oracle mismatch: control '{control.label}' gives {control_diags.len()} diagnostics: {describe(control_diags)}"
      workspace.close()
      let code = finish(receipt, f"oracle-mismatch: control '{control.label}'", 1)
      exit code
    }
  }
  control_want[control.label] = control_diags
  print f"oracle: control {control.label} ({spec.label}) {control.file}: {describe(control_diags)}"
}
let oracle_controls: List[Map[Any]] = collect {
  for control in controls {
    let want = control_want.get(control.label) ?? []
    yield {label: control.label, project: projects[control.project].label, file: control.file, count: want.len(), diagnostics: describe(want)}
  }
}
oracle["clean"] = clean_oracle
oracle["controls"] = oracle_controls
receipt["oracle"] = oracle
print f"oracle: clean 0 diagnostics in {projects.len()} projects; {oracle_controls.len()} controls match the mutations, as Microsoft 7.1.2 reports"

# The XTS check project for each project is a copy of the web tree with a root main.ts importing the project's entry modules, root copies of the project's ambient declaration files, and a check tsconfig listing main.ts and those declaration roots. Each control mutates one real project file in the tsc scratch tree and the XTS scratch tree and requires tsc and XTS to report the same diagnostics and CLI exit.
var derived: Map[Any] = {}
var xts_log: List[Map[Any]] = []
var control_results: List[Map[Any]] = []
var control_failures: List[Str] = []
var blockers: List[Str] = []
var unresolved_ops = 0
env ({XTS_LIB_DIR: f"{lib_dir}"}) {
for spec in projects {
  let label = f"{spec.label} clean"
  let directory = fp"{root}/check-{spec.label}-clean"
  let copied = run.capture --text cp -R $web $directory
  guard copied.status.ok else {
    workspace.close()
    let code = finish(receipt, f"unexpected: copy of the {label} check project failed", 3)
    exit code
  }
  fp"{directory}/main.ts".write(entry_main(fp"{directory}/{spec.entry}".read_text()?, spec))
  var roots = ["main.ts"]
  if spec.root_decl != "" {
    fp"{directory}/{spec.root_decl}".write(fp"{web}/{spec.root_decl_source}".read_bytes()?)
    roots += [spec.root_decl]
  }
  let derived_tsconfig = json.encode({compilerOptions: {moduleResolution: "bundler", target: "es2022", lib: spec.lib}, files: roots})? + "\n"
  fp"{directory}/tsconfig.json".write(derived_tsconfig)
  derived[f"check-{spec.label}-clean"] = {tsconfig: file_sha(fp"{directory}/tsconfig.json"), main: file_sha(fp"{directory}/main.ts")}
  receipt["derived"] = derived
  let cli = run.capture --text xsh src/xts.xsh check $directory
  let cli_exit = if cli.status.ok { 0 } else if cli.status.exited_with(1) { 1 } else if cli.status.exited_with(2) { 2 } else if cli.status.exited_with(3) { 3 } else { -1 }
  let cli_codes = [code for code in cli.stdout.split("\n") if code != ""]
  var diags: List[XtsDiag] = []
  if let Ok(result) = program.directory(directory, .Check) {
    unresolved_ops += result.unresolved.len()
    let names = result.sources
    var texts: Map[Str] = {}
    for name in names {
      if let Ok(text) = fp"{directory}/{name}".read_text() { texts[name] = text }
    }
    diags = render_diagnostics(result.diagnostics, texts, names)
  } else {
    workspace.close()
    let code = finish(receipt, f"unexpected: XTS project directory failed for {label}", 3)
    exit code
  }
  let unsupported = [item for item in diags if item.unsupported]
  xts_log += [{
    case: label,
    cli_exit: cli_exit,
    cli_codes: cli_codes,
    diagnostics: diags.len(),
    first: if diags.is_empty() { "" } else { f"{diags[0].file}({diags[0].line},{diags[0].column}): error {diags[0].code}: {diags[0].message}" },
  }]
  receipt["xts"] = xts_log
  if !unsupported.is_empty() {
    let first = unsupported[0]
    let where = f"{first.file}:{first.line}:{first.column}"
    print f"xts: {label}: CLI exit {cli_exit}, {diags.len()} diagnostics; first {first.file}({first.line},{first.column}): error {first.code}: {first.message}"
    blockers += [where]
    continue
  }
  let cli_ok = cli.status.ok and cli.stdout.trim() == "" and cli.stderr.trim() == ""
  if diags.is_empty() and cli_ok {
    print f"xts: {label}: 0 diagnostics match Microsoft 7.1.2; CLI exit {cli_exit}"
    continue
  }
  if !diags.is_empty() {
    let first = diags[0]
    let where = f"{first.file}:{first.line}:{first.column}"
    print f"xts: {label}: CLI exit {cli_exit}, {diags.len()} diagnostics; first {first.file}({first.line},{first.column}): error {first.code}: {first.message}"
    workspace.close()
    print f"blocked: XTS check reports {first.code} at {where} on the clean project"
    let code = finish(receipt, f"blocked: XTS check reports {first.code} at {where}", 1)
    exit code
  }
  print f"xts mismatch: {label}: CLI exit {cli_exit} codes {cli_codes.join(",")}"
  workspace.close()
  let code = finish(receipt, f"xts-mismatch: {label}", 1)
  exit code
}
for control in controls {
  let spec = projects[control.project]
  let directory = fp"{root}/check-{control.label}"
  let copied = run.capture --text cp -R $web $directory
  guard copied.status.ok else {
    workspace.close()
    let code = finish(receipt, f"unexpected: copy of the {control.label} check project failed", 3)
    exit code
  }
  var roots = ["main.ts"]
  if spec.root_decl != "" {
    fp"{directory}/{spec.root_decl}".write(fp"{web}/{spec.root_decl_source}".read_bytes()?)
    roots += [spec.root_decl]
  }
  let derived_tsconfig = json.encode({compilerOptions: {moduleResolution: "bundler", target: "es2022", lib: spec.lib}, files: roots})? + "\n"
  fp"{directory}/tsconfig.json".write(derived_tsconfig)
  let target = fp"{directory}/{control.file}"
  let original = target.read_text()?
  guard control.find == "" or original.split(control.find).len() == 2 else {
    workspace.close()
    let code = finish(receipt, f"input-mismatch: control {control.label} site", 2)
    exit code
  }
  target.write(mutation_apply(original, control.find, control.replace))
  fp"{directory}/main.ts".write(entry_main(fp"{directory}/{spec.entry}".read_text()?, spec))
  let cli = run.capture --text xsh src/xts.xsh check $directory
  let cli_exit = if cli.status.ok { 0 } else if cli.status.exited_with(1) { 1 } else if cli.status.exited_with(2) { 2 } else if cli.status.exited_with(3) { 3 } else { -1 }
  let cli_codes = [code for code in cli.stdout.split("\n") if code != ""]
  var diags: List[XtsDiag] = []
  if let Ok(result) = program.directory(directory, .Check) {
    unresolved_ops += result.unresolved.len()
    let names = result.sources
    var texts: Map[Str] = {}
    for name in names {
      if let Ok(text) = fp"{directory}/{name}".read_text() { texts[name] = text }
    }
    diags = render_diagnostics(result.diagnostics, texts, names)
  } else {
    workspace.close()
    let code = finish(receipt, f"unexpected: XTS project directory failed for {control.label}", 3)
    exit code
  }
  let want_raw: List[Expected] = control_want.get(control.label) ?? []
  # The root main.ts copy carries the entry's lines, so diagnostics tsc reports on the entry file map to main.ts positions.
  let want = if control.file == spec.entry {
    [Expected(path: "main.ts", line: item.line, column: item.column, code: item.code) for item in want_raw]
  } else { want_raw }
  let want_codes = [item.code for item in want_raw]
  let actual = [Expected(path: item.file, line: item.line, column: item.column, code: item.code) for item in diags]
  let first_diag = if diags.is_empty() { "" } else { f"{diags[0].file}({diags[0].line},{diags[0].column}): error {diags[0].code}: {diags[0].message}" }
  let unsupported = [item for item in diags if item.unsupported]
  xts_log += [{case: f"control {control.label}", cli_exit: cli_exit, cli_codes: cli_codes, diagnostics: diags.len(), first: first_diag}]
  receipt["xts"] = xts_log
  if !unsupported.is_empty() {
    control_results += [{label: control.label, project: spec.label, file: control.file, tsc: describe(want_raw), xts: describe(actual), cli_exit: cli_exit, match: false}]
    receipt["controls"] = control_results
    let first = unsupported[0]
    let detail = f"blocked: control '{control.label}' XTS unsupported at {first.file}:{first.line}:{first.column}: {first.code}"
    print $detail
    control_failures += [detail]
    continue
  }
  let cli_ok = cli.status.exited_with(1) and cli_codes == want_codes and cli.stderr.trim() == ""
  let matched = same_diagnostics(actual, want) and cli_ok
  control_results += [{label: control.label, project: spec.label, file: control.file, tsc: describe(want_raw), xts: describe(actual), cli_exit: cli_exit, match: matched}]
  receipt["controls"] = control_results
  if matched {
    print f"xts: control {control.label}: {diags.len()} diagnostics match Microsoft 7.1.2; CLI exit {cli_exit}"
    continue
  }
  let detail = f"blocked: control '{control.label}' ({control.file}) expects {describe(want_raw)}; XTS reports {describe(actual)}; CLI exit {cli_exit} codes {cli_codes.join(",")}"
  print f"xts: control {control.label}: CLI exit {cli_exit}, {diags.len()} diagnostics; first {first_diag}"
  print $detail
  control_failures += [detail]
}
}
receipt["derived"] = derived
receipt["unresolved"] = unresolved_ops
receipt["control_count"] = controls.len()
workspace.close()
if !control_failures.is_empty() {
  let code = finish(receipt, control_failures[0], 1)
  exit code
}
if !blockers.is_empty() {
  print f"blocked: XTS check unsupported at {blockers[0]}"
  let code = finish(receipt, f"blocked: XTS check unsupported at {blockers[0]}", 1)
  exit code
}
guard unresolved_ops == 0 else {
  print f"unresolved: XTS check recorded {unresolved_ops} unresolved operations"
  let code = finish(receipt, "unresolved: XTS check recorded unresolved operations", 1)
  exit code
}
let code = finish(receipt, "qualified", 0)
exit code
