##! Explicit, opt-in consumer of the canonical native-kit path for the existing emit-project row.
##! The Buildlib installer and XSH builder remain the only acquisition/build implementations.

## An independently pinned kit identity.
export type Identity = {runtime_revision: Str, target: Str, profile: Str, toolchain_envelope: Str, translator_sha256: Str}
## Caller-supplied qualification plan. No implicit tool or archive discovery.
export type Plan = {
  expected: Identity, manifest_sha256: Str, archive_sha256: Str, pin_file: Str, pin_sha256: Str,
  archive_cache: Str, installed_cache: Str, offline: Bool,
  buildlib_checkout: Str, buildlib_revision: Str, xsh_checkout: Str, xts_revision: Str,
}
type Install = {path: Str, identity: Identity, archive_sha256: Str, manifest_sha256: Str, acquisition: Str, installation: Str}
type Member = {name: Str, size: Int, sha256: Str, mode: Int}
## Exact builder receipt; the required proof member is part of package identity.
export type Build = {
  route: Str, runtime_revision: Str, target: Str, profile: Str, manifest_sha256: Str,
  toolchain_envelope: Str, translator_sha256: Str, rustc_units: Int, output: Str,
  program_sha256: Str, output_sha256: Str, package_format: Str, package_members: List[Member],
}
type Phase = {count: Int, ns: Int}
type Phases = {decode: Phase, structure: Phase, proof: Phase, full: Phase}
type Prepared = {phases: Phases}
## Plain process capture, only diagnostics strip the test-only dispatch receipt.
export type Captured = {status: Int, stdout: Bytes, stderr: Bytes, wall_ns: Int, cpu_ns: Int, max_rss_bytes: Int}
## Positive observed dispatch and exact proof phases on one installed binary.
export type Diagnostic = {mode: Str, dispatch: List[Str], phases: Phases}
## Acquisition, build, and execution are measured separately, never a synthetic speedup.
export type Evidence = {
  identity: Identity, buildlib_revision: Str, xts_revision: Str, archive_sha256: Str, manifest_sha256: Str,
  acquisition: Str, installation: Str, acquire_install_wall_ns: Int, acquire_install_cpu_ns: Int,
  cold_build_wall_ns: Int, cold_build_cpu_ns: Int, unchanged_rebuild_wall_ns: Int, unchanged_rebuild_cpu_ns: Int,
  cold_run_wall_ns: Int, cold_run_cpu_ns: Int, unchanged_run_wall_ns: Int, unchanged_run_cpu_ns: Int,
  artifact_sha256: Str, program_sha256: Str, package_members: List[Member], diagnostics: List[Diagnostic],
}
## Observed direct native runs, with separate qualification evidence.
export type Qualified = {runs: List[Captured], evidence: Evidence}

const DISPATCH = "xsh-native-dispatch\t"
const BUILD_RECEIPT = "native-kit-receipt\t"
const TARGET = "x86_64-unknown-linux-musl"

# A tiny adapter generated into owned scratch: this avoids an unresolved static
# import in ordinary XTS CI before the new Buildlib module is distributed.
# The verified installer itself owns all extraction and cache operations.
const installer = """
use native_kit
use native_kit_install
type Request = {expected: native_kit.Identity, pin_file: Str, archive_cache: Str, installed_cache: Str, offline: Bool}
let req = json.read(fp"{args[0]}")?.require(Request)?
let pin = json.read(fp"{req.pin_file}")?.require(native_kit.Pin)?
let installed = native_kit_install.acquire_installed(pin, req.expected, fp"{req.archive_cache}", fp"{req.installed_cache}", req.offline)?
print (json.encode({path: installed.path.display(), identity: installed.identity, archive_sha256: installed.archive_sha256,
  manifest_sha256: installed.manifest_sha256, acquisition: installed.acquisition, installation: installed.installation})?)
"""


pure digest(value: Str) -> Bool { rx"^[0-9a-f]{64}$".matches(value) }
pure revision(value: Str) -> Bool { rx"^[0-9a-f]{40}$".matches(value) }
pure absolute(value: Str) -> Bool { value.starts_with("/") and !(".." in value.split("/")) }

## Reject incomplete/foreign plan before any installer or program invocation.
export pure check_plan(plan: Plan) -> Result[Unit, Error] {
  let id = plan.expected
  guard id.target == TARGET and id.profile == "verification" and revision(id.runtime_revision)
    and revision(plan.buildlib_revision) and revision(plan.xts_revision)
    and digest(id.toolchain_envelope) and digest(id.translator_sha256)
    and digest(plan.manifest_sha256) and digest(plan.archive_sha256) and digest(plan.pin_sha256) else {
    fail "incomplete or foreign native kit plan"
  }
  for item in [plan.pin_file, plan.archive_cache, plan.installed_cache, plan.buildlib_checkout, plan.xsh_checkout] {
    guard absolute(item) else { fail "native kit plan requires absolute paths" }
  }
  ()
}

## Validate an actual builder receipt, including the independent pin and complete required package members.
export pure check_build(text: Str, plan: Plan, entry_sha: Str, output: Str, binary_sha: Str) -> Result[Build, Error] {
  let rows = [line for line in text.split("\n") if line.starts_with(BUILD_RECEIPT)]
  guard rows.len() == 1 else { fail "missing or duplicate native kit build receipt" }
  let row = json.decode(rows[0].byte_slice(BUILD_RECEIPT.byte_len()))?.require(Build)?
  let id = plan.expected
  guard row.route == "prebuilt-kit" and row.runtime_revision == id.runtime_revision
    and row.target == id.target and row.profile == id.profile and row.toolchain_envelope == id.toolchain_envelope
    and row.translator_sha256 == id.translator_sha256 and row.manifest_sha256 == plan.manifest_sha256
    and row.rustc_units == 1 and row.program_sha256 == entry_sha and row.output == output
    and row.output_sha256 == binary_sha and row.package_format == "embedded-proof" else {
    fail "native build receipt does not match the requested proof-bearing kit and output"
  }
  var names = []
  for item in row.package_members {
    guard item.name not in names and item.size > 0 and digest(item.sha256) and item.mode in [0o644, 0o755] else {
      fail "invalid or duplicate native package member"
    }
    names += [item.name]
  }
  for name in ["compiled.rs", "sources", "image", "proof"] {
    guard name in names else { fail "incomplete proof-bearing native package" }
  }
  row
}

## Parsed dispatch and stderr without diagnostic lines.
export type Dispatch = {stderr: Bytes, dispatch: List[Str]}
## Validate complete dispatch rows; strip only the documented test-only lines and retain the rest byte-for-byte.
export pure split_dispatch(stderr: Bytes, src: Str) -> Result[Dispatch, Error] {
  let lines = stderr.utf8()?.split("\n")
  var dispatch = []
  var kept = []
  for line in lines {
    if line.starts_with(DISPATCH) {
      let fields = line.split("\t")
      guard fields.len() == 3 and (fields[1].parse_int() ?? -1) >= 0 and !fields[2].is_empty() else { fail "malformed native dispatch" }
      dispatch += [fields[2]]
    } else {
      kept += [line]
    }
  }
  guard dispatch |> any { .starts_with(src + "/") and ".xsh." in . } else {
    fail "no positive named native dispatch from the XTS source tree"
  }
  {stderr: bytes.from_text(kept.join("\n")), dispatch: dispatch}
}

## Require the actual mode-specific prepared-image phase receipts.
export pure check_phases(mode: Str, phases: Phases) -> Result[Unit, Error] {
  guard phases.decode.count > 0 and phases.structure.count > 0 else { fail "missing decoding/structural verification receipt" }
  for phase in [phases.decode, phases.structure, phases.proof, phases.full] {
    guard phase.count >= 0 and phase.ns >= 0 else { fail "invalid prepared-image counters" }
  }
  guard (mode == "trusted" and phases.proof.count > 0 and phases.full.count == 0)
    or (mode == "full" and phases.full.count > 0 and phases.proof.count == 0)
    or (mode == "oracle" and phases.proof.count > 0 and phases.full.count > 0) else {
    fail "wrong embedded proof verification route"
  }
  ()
}

proc launch(argv: List[Str], environment: List[Str], cwd: Path, timeout: Duration) -> Result[Captured, Error] {
  let command = (environment + argv).require(NonEmpty[Str])?
  let started = time.monotonic()?
  let capture = cd (cwd) { run.capture --bytes --timeout=timeout @command }
  let elapsed = time.monotonic()? - started
  let usage = capture.status.usage()?
  Captured(status: capture.status.exit_code() ?? -1, stdout: capture.stdout, stderr: capture.stderr,
    wall_ns: elapsed, cpu_ns: usage.user_ns + usage.system_ns, max_rss_bytes: usage.max_rss_bytes)
}

proc exact_checkout(root: Path, expected: Str, environment: List[Str]) {
  guard root.resolve()? == root and fs.stat(root, follow_symlinks: false)?.kind == "dir" else { fail "noncanonical checkout" }
  let head = launch(["git", "rev-parse", "HEAD"], environment, root, 30s)?
  let status = launch(["git", "status", "--porcelain", "--untracked-files=all"], environment, root, 30s)?
  guard head.status == 0 and head.stdout.utf8()?.trim() == expected and head.stderr.is_empty()
    and status.status == 0 and status.stdout.is_empty() and status.stderr.is_empty() else {
    fail "native consumer requires the exact clean checkout"
  }
}


proc equivalent(expected: Captured, actual: Captured, stderr: Bytes) {
  guard actual.status == 0 and actual.status == expected.status and actual.stdout == expected.stdout and stderr == expected.stderr else {
    fail "installed native execution differs from the independent interpreter"
  }
}

## Execute the canonical installer and builder, then the existing emit-project arguments.
## Positive dispatch/phase controls precede plain timing; there is no fallback.
export proc qualify(plan_path: Path, xts_root: Path, bootstrap: Path, count: Int, warmup: Int) -> Result[Qualified, Error] {
  let plan_file = plan_path.resolve()?
  let plan_digest = hash.sha256(plan_file)?.hex()
  let plan = json.read(plan_file)?.require(Plan)?
  check_plan(plan)
  let host = system.uname()?
  guard host.sysname == "Linux" and host.machine == "x86_64" and count > 0 and warmup >= 0 else { fail "unsupported native acceptance host or rounds" }
  let env_path = env.get_or("PATH", "")?
  guard !env_path.is_empty() else { fail "native kit requires its provisioned toolchain PATH" }
  let env0 = ["/usr/bin/env", "-i", f"PATH={env_path}", "LC_ALL=C", "XSH_PREPARED_CACHE=off"]
  let xsh_root = fp"{plan.xsh_checkout}"
  let buildlib = fp"{plan.buildlib_checkout}"
  exact_checkout(xts_root, plan.xts_revision, env0)
  exact_checkout(xsh_root, plan.expected.runtime_revision, env0)
  exact_checkout(buildlib, plan.buildlib_revision, env0)
  guard hash.sha256(fp"{plan.pin_file}")?.hex() == plan.pin_sha256 else { fail "native kit pin file digest mismatch" }
  let temporary = fs.tempdir()?
  defer { temporary.close() }
  let work = temporary.host_path()?
  let bridge = work / "install.xsh"
  bridge.write(installer)
  let install_env = [@env0, f"XSH_MODULE_PATH={buildlib}/src/buildlib/xsh", f"TMPDIR={work}"]
  let installed = launch([bootstrap.display(), bridge.display(), "--", plan_file.display()], install_env, xts_root, 900s)?
  guard installed.status == 0 and installed.stderr.is_empty() else { fail "canonical native kit installer failed" }
  let receipt = json.decode(installed.stdout as Str)?.require(Install)?
  guard receipt.identity == plan.expected and receipt.archive_sha256 == plan.archive_sha256 and receipt.manifest_sha256 == plan.manifest_sha256
    and receipt.acquisition in ["hit", "ensure"] and receipt.installation in ["hit", "publish"] else { fail "installer receipt identity mismatch" }
  let kit = fp"{receipt.path}"
  let cache = fp"{plan.installed_cache}".resolve()?
  guard kit == cache / plan.archive_sha256 and kit.resolve()? == kit else { fail "installed kit cache identity mismatch" }
  let interpreter = kit / "bin/xsh"
  let entry = xts_root / "src/xts.xsh"
  let source = hash.sha256(entry)?.hex()
  let output = work / "xts-native"
  let build_env = [@env0, f"XSH_MODULE_PATH={xts_root}", f"TMPDIR={work}"]
  let id = plan.expected
  let builder = [interpreter.display(), f"{xsh_root}/dev/main.xsh", "--", "native", "--target", TARGET, entry.display(),
    "--out", output.display(), "--kit-dir", kit.display(), "--kit-manifest", plan.manifest_sha256,
    "--kit-envelope", id.toolchain_envelope, "--kit-revision", id.runtime_revision, "--kit-translator", id.translator_sha256]
  let first = launch(builder, build_env, xsh_root, 900s)?
  guard first.status == 0 and output.resolve()? == output and output.executable() and fs.stat(output, follow_symlinks: false)?.kind == "file" else { fail "canonical native kit build failed" }
  let binary = hash.sha256(output)?.hex()
  let first_receipt = check_build(first.stdout as Str, plan, source, output.display(), binary)?
  let run_env = [@env0, f"XSH_MODULE_PATH={xts_root}", f"TMPDIR={work}"]
  let argv = ["emit", "tests/project"]
  let ordinary = launch([interpreter.display(), entry.display(), "--", @argv], run_env, xts_root, 180s)?
  guard ordinary.status == 0 else { fail "independent interpreter failed" }
  let direct = [output.display(), @argv]
  let cold_run = launch(direct, run_env, xts_root, 180s)?
  equivalent(ordinary, cold_run, cold_run.stderr)
  let rebuilt = launch(builder, build_env, xsh_root, 900s)?
  guard rebuilt.status == 0 and output.resolve()? == output and output.executable() and hash.sha256(output)?.hex() == binary else { fail "unchanged rebuild failed or changed executable" }
  let rebuilt_receipt = check_build(rebuilt.stdout as Str, plan, source, output.display(), binary)?
  guard rebuilt_receipt.package_members == first_receipt.package_members else { fail "unchanged rebuild changed package" }
  let unchanged_run = launch(direct, run_env, xts_root, 180s)?
  equivalent(ordinary, unchanged_run, unchanged_run.stderr)
  let diagnostics: List[Diagnostic] = collect {
    for mode in ["trusted", "full", "oracle"] {
      let prepared = fp"{work}/{mode}.json"
      let diagnostic_env = [@run_env, "XSH_NATIVE_TEST_DISPATCH=1", f"XSH_PREPARED_CACHE_RECEIPT={prepared}",
        if mode == "full" { "XSH_PREPARED_CACHE_VERIFY=full" } else { "XSH_PREPARED_CACHE_VERIFY=" },
        if mode == "oracle" { "XSH_PREPARED_CACHE_ORACLE=1" } else { "XSH_PREPARED_CACHE_ORACLE=" }]
      let observed = launch(direct, diagnostic_env, xts_root, 180s)?
      let split = split_dispatch(observed.stderr, f"{xts_root}/src")?
      equivalent(ordinary, observed, split.stderr)
      let phase = json.read(prepared)?.require(Prepared)?.phases
      check_phases(mode, phase)
      yield Diagnostic(mode, split.dispatch, phase)
    }
  }
  for _ in range(warmup) {
    let measured = launch(direct, run_env, xts_root, 180s)?
    equivalent(ordinary, measured, measured.stderr)
  }
  let runs: List[Captured] = collect {
    for _ in range(count) {
      let measured = launch(direct, run_env, xts_root, 180s)?
      equivalent(ordinary, measured, measured.stderr)
      yield measured
    }
  }
  guard hash.sha256(output)?.hex() == binary and hash.sha256(entry)?.hex() == source
    and hash.sha256(plan_file)?.hex() == plan_digest and hash.sha256(fp"{plan.pin_file}")?.hex() == plan.pin_sha256 else { fail "qualification inputs changed" }
  exact_checkout(xts_root, plan.xts_revision, env0)
  exact_checkout(xsh_root, id.runtime_revision, env0)
  exact_checkout(buildlib, plan.buildlib_revision, env0)
  Qualified(runs, Evidence(identity: id, buildlib_revision: plan.buildlib_revision,
    xts_revision: plan.xts_revision, archive_sha256: receipt.archive_sha256, manifest_sha256: receipt.manifest_sha256,
    acquisition: receipt.acquisition, installation: receipt.installation, acquire_install_wall_ns: installed.wall_ns,
    acquire_install_cpu_ns: installed.cpu_ns, cold_build_wall_ns: first.wall_ns, cold_build_cpu_ns: first.cpu_ns,
    unchanged_rebuild_wall_ns: rebuilt.wall_ns, unchanged_rebuild_cpu_ns: rebuilt.cpu_ns,
    cold_run_wall_ns: cold_run.wall_ns, cold_run_cpu_ns: cold_run.cpu_ns, unchanged_run_wall_ns: unchanged_run.wall_ns,
    unchanged_run_cpu_ns: unchanged_run.cpu_ns, artifact_sha256: binary, program_sha256: source,
    package_members: first_receipt.package_members, diagnostics:))
}
