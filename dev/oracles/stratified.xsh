use src.project.program

use tests.diagnostic_output

let suite = if args.len() >= 3 and args[-1] in ["--holdout2", "--holdout3", "--oracle4", "--diagmore", "--projectsuite", "--unicode"] { args[-1] } else { "" }
let inputs = if suite != "" { args[0..args.len() - 1] } else { args }
let linux = inputs.len() == 3
guard inputs.len() == 2 or linux else {
  print "usage: xsh dev/oracles/stratified.xsh -- BUN TSC [TSRS] [--holdout2|--holdout3|--oracle4|--diagmore|--projectsuite|--unicode]"
  exit 2
}
let bun = fp"{inputs[0]}"
let tsc = fp"{inputs[1]}"
if linux {
  exit 1 unless hash.sha256(bun)?.hex() == "69a61f4ea1121de19a14cf41256f73187038832a7064c27cbff6529ab498783f"
  exit 1 unless hash.sha256(tsc)?.hex() == "0adaee78a80a98212ef25e0d85ebcb73ab94e18384decb7a57a79608006d2502"
  exit 1 unless hash.sha256(fp"{inputs[2]}")?.hex() == "193db2563a610f8b475f5dd2116a00afc8b5a4ee0abd3b73bcf4f3ee53485c50"
} else {
  exit 1 unless hash.sha256(bun)?.hex() == "1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00"
  exit 1 unless hash.sha256(tsc)?.hex() == "e3da09cd5f0df936cc6d15af4ec891be4cddcfe1787d4657afd576847cf45d29"
}

pure matches(expected: Str, actual: Str, status_matches: Bool) -> Bool {
  status_matches and actual == expected
}
enum Outcome { Pass, Failed, Unsupported, Timeout, Blocked }

pure bun_summary(text: Str, status: Int) -> Bool {
  if status == 0 { return rx"^✓ No type errors in [0-9]+ files \[[0-9.]+ms\]\n$".matches(text) }
  rx"^(note: Stopped before type checking [0-9]+ files\. Fix the errors above to see the rest\.\n)?Found [0-9]+ errors? in [0-9]+ files?, checked [0-9]+ files \[[0-9.]+ms\]\n$".matches(text)
}

proc compare(argv: NonEmpty[Str], expected: Str, status: Int, summary = false) -> Outcome {
  let result = try run.capture --text --timeout=10s @argv
  match result {
    Err(ProcessError.Timeout {..}) => .Timeout
    Err(_) => .Blocked
    Ok(output) => {
      let clean = if summary { bun_summary(output.stderr, status) } else { output.stderr == "" }
      if clean and matches(expected, output.stdout, output.status.exited_with(status)) {
        return .Pass
      }
      .Failed
    }
  }
}

proc verify(name: Str, tools: List[Str]) -> Result[Outcome] {
  let root = fp"tests/oracles/{name}"
  let project = name.starts_with("imports/") or name in ["development/project", "development/project_invalid", "heldout/malformed"]
  let config = if project { f"{root}/oracle.json" } else { f"{root}/tsconfig.json" }
  let expected = fp"{root}/expected".read_text()?
  let negative = name not in ["development/valid", "development/project", "holdout2/valid_shape", "holdout2/module_valid", "holdout3/optional_valid", "imports/alias_valid", "unicode/valid"]
  let status = if negative { 2 } else { 0 }
  let bun_status = if negative { 1 } else { 0 }
  let flags = ["--noEmit", "--pretty", "false", "--project", config]
  let microsoft = compare([tools[1], @flags], expected, status)
  if microsoft != Pass { print f"{name} Microsoft"; return microsoft }
  if tools.len() == 3 {
    let regular = compare([tools[2], @flags], expected, status)
    if regular != Pass { print f"{name} tsrs"; return regular }
    let fast = compare([tools[2], "--fast", @flags], expected, status)
    if fast != Pass { print f"{name} tsrs fast"; return fast }
    let standalone = compare([tools[0], "cli", "--project", config, "--plain", "--no-color"], expected, bun_status, summary: true)
    if standalone != Pass { print f"{name} Bun standalone"; return standalone }
  } else {
    let interim = compare([tools[0], "check", "--no-script", "--project", config], expected, bun_status, summary: true)
    if interim != Pass { print f"{name} interim Bun"; return interim }
  }
  let checked = program.directory(root, .Check)?
  let codes = [item.code for item in checked.diagnostics]
  let unsupported = codes == ["unsupported"]
  let cli_status = if unsupported { 2 } else { bun_status }
  let stdout = if codes.is_empty() { "" } else { codes.join("\n") + "\n" }
  let cli = compare(["xsh", "src/xts.xsh", "--", "check", f"{root}"], stdout, cli_status)
  if cli != Pass { print f"{name} XTS CLI"; return cli }
  return .Unsupported when unsupported
  if name.starts_with("unicode/") and name != "unicode/valid" {
    let span = if name == "unicode/astral" { [30, 36] } else if name == "unicode/combining" { [32, 38] } else if name == "unicode/nonlatin" { [34, 45] } else { [6, 10] }
    return .Failed when checked.diagnostics.len() != 1
    let actual = checked.diagnostics[0].span
    return .Failed when [actual.start, actual.end] != span
  }
  let rendered = diagnostic_output.render_project(root, checked.diagnostics)?
  if rendered == expected { Pass } else { Failed }
}

var passed = 0
var unsupported = 0
var failed = 0
var timed_out = 0
var blocked = 0
let cases = if suite == "--holdout2" {
  ["holdout2/valid_shape", "holdout2/structural", "holdout2/declaration", "holdout2/module_valid", "holdout2/module_missing"]
} else if suite == "--holdout3" {
  ["holdout3/optional_valid", "holdout3/optional_required", "holdout3/generic_call", "holdout3/import_alias", "holdout3/nested_order"]
} else if suite == "--oracle4" {
  ["oracle4/optional_mismatch", "oracle4/weak_type", "oracle4/nested_read", "oracle4/optional_read", "oracle4/nested_missing", "oracle4/union_property"]
} else if suite == "--diagmore" {
  ["diagmore/sibling_cycle", "diagmore/union_width", "diagmore/assignment_order", "diagmore/generic_chain", "diagmore/mutual_cycle"]
} else if suite == "--projectsuite" {
  ["projectsuite/duplicate_const", "projectsuite/local_collision", "projectsuite/same_import", "projectsuite/cross_import", "projectsuite/type_collision"]
} else if suite == "--unicode" {
  ["unicode/astral", "unicode/combining", "unicode/nonlatin", "unicode/identifier_error", "unicode/valid"]
} else { diagnostic_output.cases }
for name in cases {
  let outcome = verify(name, inputs) ?? Blocked
  match outcome {
    Pass => { passed += 1; print f"{name}: pass" }
    Unsupported => { unsupported += 1; print f"{name}: unsupported" }
    Timeout => { timed_out += 1; print f"{name}: timeout" }
    Blocked => { blocked += 1; print f"{name}: blocked" }
    Failed => { failed += 1; print f"{name}: failed" }
  }
}
exit 1 when bun_summary("unexpected\n✓ No type errors in 2 files [1.00ms]\n", 0)
exit 1 when bun_summary("✓ No type errors in 2 files [1.00ms]\n", 1)
let golden = p"tests/oracles/development/invalid/expected".read_text()?
exit 1 unless matches(golden, golden, true)
exit 1 when matches(golden, "", true)
exit 1 when matches(golden, golden, false)
exit 1 when matches(golden, golden.replace("TS2322", with: "TS2307"), true)
print f"result: {passed}/{cases.len()} pass, {unsupported} unsupported, {failed} failed, {timed_out} timed out, {blocked} blocked"
exit 1 unless passed == cases.len()
