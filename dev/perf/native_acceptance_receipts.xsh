##! Runless native-kit receipt contracts, independently testable without acquisition or execution.

## An independently pinned kit identity.
export type Identity = {runtime_revision: Str, target: Str, profile: Str, toolchain_envelope: Str, translator_sha256: Str}
## Caller-supplied qualification plan. No implicit tool or archive discovery.
export type Plan = {
  expected: Identity, manifest_sha256: Str, archive_sha256: Str, pin_file: Str, pin_sha256: Str,
  archive_cache: Str, installed_cache: Str, offline: Bool,
  buildlib_checkout: Str, buildlib_revision: Str, xsh_checkout: Str, xts_revision: Str,
}
## One member of the proof-bearing native package: its name, size, SHA-256 and file mode.
export type Member = {name: Str, size: Int, sha256: Str, mode: Int}
## Exact builder receipt; the required proof member is part of package identity.
export type Build = {
  route: Str, runtime_revision: Str, target: Str, profile: Str, manifest_sha256: Str,
  toolchain_envelope: Str, translator_sha256: Str, rustc_units: Int, output: Str,
  program_sha256: Str, output_sha256: Str, package_format: Str, package_members: List[Member],
}
## One prepared-image verification phase: how many times it ran and its total time in nanoseconds.
export type Phase = {count: Int, ns: Int}
## The prepared-image phase receipts an installed native binary reports: decode, structure, proof and full verification.
export type Phases = {decode: Phase, structure: Phase, proof: Phase, full: Phase}
const DISPATCH = "xsh-native-dispatch\t"
const BUILD_RECEIPT = "native-kit-receipt\t"
## The target this verification envelope qualifies on: x86_64 Linux musl.
export const TARGET = "x86_64-unknown-linux-musl"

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

## Existing plans select the historical digest-only receipt. A new pinned
## plan must explicitly request output-size-v1; the builder cannot select it.
export pure build_receipt_contract(plan: Any) -> Result[Str, Error] {
  let fields = plan.require(Map[Any])?
  if "build_receipt_contract" not in fields { return "legacy-v1" }
  let contract = fields.get("build_receipt_contract")?.require(Str)?
  guard contract in ["legacy-v1", "output-size-v1"] else { fail "unknown native build receipt contract" }
  contract
}

pure build_row(text: Str) -> Result[Any, Error] {
  let rows = [line for line in text.split("\n") if line.starts_with(BUILD_RECEIPT)]
  guard rows.len() == 1 else { fail "missing or duplicate native kit build receipt" }
  json.decode(rows[0].byte_slice(BUILD_RECEIPT.byte_len()))
}

## Validate an actual builder receipt, including the independent pin and complete required package members.
export pure check_build(text: Str, plan: Plan, entry_sha: Str, output: Str, binary_sha: Str) -> Result[Build, Error] {
  let row = build_row(text)?.require(Build)?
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

## Validate the contract selected independently by the revision-bound plan.
## Legacy observations must not be represented as size-qualified evidence.
export pure check_build_contract(text: Str, plan: Plan, entry_sha: Str, output: Str, binary_sha: Str,
  contract: Str, observed_size: Int?) -> Result[Build, Error] {
  guard contract in ["legacy-v1", "output-size-v1"] else { fail "unknown native build receipt contract" }
  let row = check_build(text, plan, entry_sha, output, binary_sha)?
  if contract == "legacy-v1" {
    guard observed_size == null else { fail "legacy native build cannot qualify output size" }
  } else {
    guard let size = observed_size else { fail "missing independent native output size" }
    let reported = json.get(build_row(text)?, ["output_size"])?.require(Int)?
    guard size > 0 and reported == size else { fail "native output size differs from independent observation" }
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
