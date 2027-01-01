##! Explicit, opt-in consumer of the canonical native-kit path for the admitted emit rows.
##! The Buildlib installer and XSH builder remain the only acquisition/build implementations.

use dev.perf.native_acceptance_receipts as receipts

type Install = {path: Str, identity: receipts.Identity, archive_sha256: Str, manifest_sha256: Str, acquisition: Str, installation: Str}
type Prepared = {phases: receipts.Phases}
type ObservedBinary = {sha256: Str, size: Int?}
## Plain process capture, only diagnostics strip the test-only dispatch receipt.
export type Captured = {status: Int, stdout: Bytes, stderr: Bytes, wall_ns: Int, cpu_ns: Int, max_rss_bytes: Int}
## Positive observed dispatch and exact proof phases on one installed binary.
export type Diagnostic = {mode: Str, dispatch: List[Str], phases: receipts.Phases}
## One produced output file: its name relative to the row's artifact root, SHA-256 and size.
export type ArtifactDigest = {name: Str, sha256: Str, bytes: Int}
## Acquisition, build, and execution are measured separately, never a synthetic speedup.
export type Evidence = {
  identity: receipts.Identity, buildlib_revision: Str, xts_revision: Str, archive_sha256: Str, manifest_sha256: Str,
  acquisition: Str, installation: Str, acquire_install_wall_ns: Int, acquire_install_cpu_ns: Int,
  cold_build_wall_ns: Int, cold_build_cpu_ns: Int, unchanged_rebuild_wall_ns: Int, unchanged_rebuild_cpu_ns: Int,
  cold_run_wall_ns: Int, cold_run_cpu_ns: Int, unchanged_run_wall_ns: Int, unchanged_run_cpu_ns: Int,
  artifact_sha256: Str, program_sha256: Str, package_members: List[receipts.Member], diagnostics: List[Diagnostic],
  build_receipt_contract: Str, artifact_size: Int?,
}
## Observed direct native runs, with separate qualification evidence.
export type Qualified = {runs: List[Captured], artifacts: List[ArtifactDigest], evidence: Evidence}

# Preserve the historical hash-only path. On a new explicitly selected
# receipt contract, bracket the same hash with stable regular-file metadata.
# This is an observation in owned scratch, not a retained immutable handle.
proc observe_binary(output: Path, contract: Str) -> Result[ObservedBinary, Error] {
  if contract == "legacy-v1" { return ObservedBinary(sha256: hash.sha256(output)?.hex(), size: null) }
  guard contract == "output-size-v1" else { fail "unknown native build receipt contract" }
  let before = fs.stat(output, follow_symlinks: false)?
  guard before.kind == "file" and before.size > 0 and output.resolve()? == output and output.executable() else {
    fail "native artifact is not a canonical nonempty regular executable"
  }
  let sha256 = hash.sha256(output)?.hex()
  let after = fs.stat(output, follow_symlinks: false)?
  guard after.kind == "file" and before.dev == after.dev and before.ino == after.ino and before.mode == after.mode
    and before.size == after.size and before.mtime_ns == after.mtime_ns and before.ctime_ns == after.ctime_ns else {
    fail "native artifact changed during identity observation"
  }
  ObservedBinary(sha256:, size: before.size)
}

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


proc list_artifacts(root: Path) -> Result[List[ArtifactDigest], Error] {
  let files = root.glob("**/*")?
  Ok(collect {
    for file in files {
      if file.is_file() ?? false {
        let data = file.read_bytes()?
        let rel = file.strip_prefix(root)?
        yield ArtifactDigest(name: f"{rel}", sha256: data.sha256().hex(), bytes: data.len())
      }
    }
  })
}

proc reset_artifacts(art: Path) {
  art.remove()
  art.mkdir()
}

proc same_artifacts(expected: List[ArtifactDigest], art: Path) {
  guard list_artifacts(art)? == expected else { fail "installed native execution artifacts differ from the independent interpreter" }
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

# Run one executable over the row's argument list (one or more steps), accumulating output and time.
proc run_steps(exe: List[Str], argvs: List[List[Str]], environment: List[Str], cwd: Path, timeout: Duration) -> Result[Captured, Error] {
  var status = 0
  var stdout: Bytes = bytes.from_text("")
  var stderr: Bytes = bytes.from_text("")
  var wall = 0
  var cpu = 0
  var rss = 0
  for step in argvs {
    let one = launch([@exe, @step], environment, cwd, timeout)?
    if status == 0 and one.status != 0 { status = one.status }
    stdout = bytes.concat([stdout, one.stdout])
    stderr = bytes.concat([stderr, one.stderr])
    wall += one.wall_ns
    cpu += one.cpu_ns
    if one.max_rss_bytes > rss { rss = one.max_rss_bytes }
  }
  Ok(Captured(status:, stdout:, stderr:, wall_ns: wall, cpu_ns: cpu, max_rss_bytes: rss))
}

pure add_phases(left: receipts.Phases, right: receipts.Phases) -> receipts.Phases {
  receipts.Phases(
    decode: receipts.Phase(count: left.decode.count + right.decode.count, ns: left.decode.ns + right.decode.ns),
    structure: receipts.Phase(count: left.structure.count + right.structure.count, ns: left.structure.ns + right.structure.ns),
    proof: receipts.Phase(count: left.proof.count + right.proof.count, ns: left.proof.ns + right.proof.ns),
    full: receipts.Phase(count: left.full.count + right.full.count, ns: left.full.ns + right.full.ns))
}

## Execute the canonical installer and builder, then run the row's steps (`argvs`, each a list of arguments after `--`).
## Positive dispatch/phase controls precede plain timing; there is no fallback.
export proc qualify(plan_path: Path, xts_root: Path, bootstrap: Path, count: Int, warmup: Int, argvs: List[List[Str]], artifact_root: Str) -> Result[Qualified, Error] {
  guard !argvs.is_empty() else { fail "native acceptance requires the row steps" }
  for step in argvs {
    guard !step.is_empty() and (step |> all . != "") else { fail "native acceptance requires non-empty row arguments" }
  }
  let has_artifacts = artifact_root != ""
  guard !has_artifacts or (!artifact_root.starts_with("/") and !(".." in artifact_root.split("/"))) else { fail "artifact root must be relative and inside the checkout" }
  let art = xts_root / (if has_artifacts { artifact_root } else { "." })
  let plan_file = plan_path.resolve()?
  let plan_digest = hash.sha256(plan_file)?.hex()
  let raw_plan = json.read(plan_file)?
  let plan = raw_plan.require(receipts.Plan)?
  receipts.check_plan(plan)
  let contract = receipts.build_receipt_contract(raw_plan)?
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
  let builder = [interpreter.display(), f"{xsh_root}/dev/main.xsh", "--", "native", "--target", receipts.TARGET, entry.display(),
    "--out", output.display(), "--kit-dir", kit.display(), "--kit-manifest", plan.manifest_sha256,
    "--kit-envelope", id.toolchain_envelope, "--kit-revision", id.runtime_revision, "--kit-translator", id.translator_sha256]
  let first = launch(builder, build_env, xsh_root, 900s)?
  guard first.status == 0 and output.resolve()? == output and output.executable() and fs.stat(output, follow_symlinks: false)?.kind == "file" else { fail "canonical native kit build failed" }
  let binary_observation = observe_binary(output, contract)?
  let binary = binary_observation.sha256
  let first_receipt = receipts.check_build_contract(first.stdout as Str, plan, source, output.display(), binary, contract, binary_observation.size)?
  let run_env = [@env0, f"XSH_MODULE_PATH={xts_root}", f"TMPDIR={work}"]
  if has_artifacts { reset_artifacts(art) }
  let ordinary = run_steps([interpreter.display(), entry.display(), "--"], argvs, run_env, xts_root, 180s)?
  guard ordinary.status == 0 else { fail "independent interpreter failed" }
  let artifacts: List[ArtifactDigest] = if has_artifacts { list_artifacts(art)? } else { [] }
  let direct = [output.display()]
  if has_artifacts { reset_artifacts(art) }
  let cold_run = run_steps(direct, argvs, run_env, xts_root, 180s)?
  equivalent(ordinary, cold_run, cold_run.stderr)
  if has_artifacts { same_artifacts(artifacts, art) }
  let rebuilt = launch(builder, build_env, xsh_root, 900s)?
  guard rebuilt.status == 0 and output.resolve()? == output and output.executable() else { fail "unchanged rebuild failed or changed executable" }
  let rebuilt_observed = observe_binary(output, contract)?
  guard rebuilt_observed == binary_observation else { fail "unchanged rebuild failed or changed executable" }
  let rebuilt_receipt = receipts.check_build_contract(rebuilt.stdout as Str, plan, source, output.display(), rebuilt_observed.sha256, contract, rebuilt_observed.size)?
  guard rebuilt_receipt.package_members == first_receipt.package_members else { fail "unchanged rebuild changed package" }
  if has_artifacts { reset_artifacts(art) }
  let unchanged_run = run_steps(direct, argvs, run_env, xts_root, 180s)?
  equivalent(ordinary, unchanged_run, unchanged_run.stderr)
  if has_artifacts { same_artifacts(artifacts, art) }
  let diagnostics: List[Diagnostic] = collect {
    for mode in ["trusted", "full", "oracle"] {
      if has_artifacts { reset_artifacts(art) }
      var status = 0
      var stdout: Bytes = bytes.from_text("")
      var kept = bytes.from_text("")
      var dispatch = []
      var phases: receipts.Phases = {decode: {count: 0, ns: 0}, structure: {count: 0, ns: 0}, proof: {count: 0, ns: 0}, full: {count: 0, ns: 0}}
      for index in range(argvs.len()) {
        let prepared = if argvs.len() == 1 { fp"{work}/{mode}.json" } else { fp"{work}/{mode}-{index}.json" }
        let diagnostic_env = [@run_env, "XSH_NATIVE_TEST_DISPATCH=1", f"XSH_PREPARED_CACHE_RECEIPT={prepared}",
          if mode == "full" { "XSH_PREPARED_CACHE_VERIFY=full" } else { "XSH_PREPARED_CACHE_VERIFY=" },
          if mode == "oracle" { "XSH_PREPARED_CACHE_ORACLE=1" } else { "XSH_PREPARED_CACHE_ORACLE=" }]
        let observed = launch([output.display(), @argvs[index]], diagnostic_env, xts_root, 180s)?
        let split = receipts.split_dispatch(observed.stderr, f"{xts_root}/src")?
        if status == 0 and observed.status != 0 { status = observed.status }
        stdout = bytes.concat([stdout, observed.stdout])
        kept = bytes.concat([kept, split.stderr])
        dispatch += split.dispatch
        let phase = json.read(prepared)?.require(Prepared)?.phases
        receipts.check_phases(mode, phase)
        phases = add_phases(phases, phase)
      }
      equivalent(ordinary, Captured(status:, stdout:, stderr: kept, wall_ns: 0, cpu_ns: 0, max_rss_bytes: 0), kept)
      if has_artifacts { same_artifacts(artifacts, art) }
      yield Diagnostic(mode, dispatch, phases)
    }
  }
  for _ in range(warmup) {
    if has_artifacts { reset_artifacts(art) }
    let measured = run_steps(direct, argvs, run_env, xts_root, 180s)?
    equivalent(ordinary, measured, measured.stderr)
    if has_artifacts { same_artifacts(artifacts, art) }
  }
  let runs: List[Captured] = collect {
    for _ in range(count) {
      if has_artifacts { reset_artifacts(art) }
      let measured = run_steps(direct, argvs, run_env, xts_root, 180s)?
      equivalent(ordinary, measured, measured.stderr)
      if has_artifacts { same_artifacts(artifacts, art) }
      yield measured
    }
  }
  guard observe_binary(output, contract)? == binary_observation and hash.sha256(entry)?.hex() == source
    and hash.sha256(plan_file)?.hex() == plan_digest and hash.sha256(fp"{plan.pin_file}")?.hex() == plan.pin_sha256 else { fail "qualification inputs changed" }
  exact_checkout(xts_root, plan.xts_revision, env0)
  exact_checkout(xsh_root, id.runtime_revision, env0)
  exact_checkout(buildlib, plan.buildlib_revision, env0)
  Qualified(runs:, artifacts:, evidence: Evidence(identity: id, buildlib_revision: plan.buildlib_revision,
    xts_revision: plan.xts_revision, archive_sha256: receipt.archive_sha256, manifest_sha256: receipt.manifest_sha256,
    acquisition: receipt.acquisition, installation: receipt.installation, acquire_install_wall_ns: installed.wall_ns,
    acquire_install_cpu_ns: installed.cpu_ns, cold_build_wall_ns: first.wall_ns, cold_build_cpu_ns: first.cpu_ns,
    unchanged_rebuild_wall_ns: rebuilt.wall_ns, unchanged_rebuild_cpu_ns: rebuilt.cpu_ns,
    cold_run_wall_ns: cold_run.wall_ns, cold_run_cpu_ns: cold_run.cpu_ns, unchanged_run_wall_ns: unchanged_run.wall_ns,
    unchanged_run_cpu_ns: unchanged_run.cpu_ns, artifact_sha256: binary, program_sha256: source,
    package_members: first_receipt.package_members, diagnostics:, build_receipt_contract: contract, artifact_size: binary_observation.size))
}
