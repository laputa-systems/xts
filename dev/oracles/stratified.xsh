use src.project.program

use tests.diagnostic_output

let linux = args.len() == 3
guard args.len() == 2 or linux else {
  print "usage: xsh dev/oracles/stratified.xsh -- BUN TSC [TSRS]"
  exit 2
}
let bun = fp"{args[0]}"
let tsc = fp"{args[1]}"
if linux {
  exit 1 unless hash.sha256(bun)?.hex() == "69a61f4ea1121de19a14cf41256f73187038832a7064c27cbff6529ab498783f"
  exit 1 unless hash.sha256(tsc)?.hex() == "0adaee78a80a98212ef25e0d85ebcb73ab94e18384decb7a57a79608006d2502"
  exit 1 unless hash.sha256(fp"{args[2]}")?.hex() == "193db2563a610f8b475f5dd2116a00afc8b5a4ee0abd3b73bcf4f3ee53485c50"
} else {
  exit 1 unless hash.sha256(bun)?.hex() == "1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00"
  exit 1 unless hash.sha256(tsc)?.hex() == "e3da09cd5f0df936cc6d15af4ec891be4cddcfe1787d4657afd576847cf45d29"
}

pure matches(expected: Str, actual: Str, status_matches: Bool) -> Bool {
  status_matches and actual == expected
}
var passed = 0
var unsupported = 0
for name in diagnostic_output.cases {
  let root = fp"tests/oracles/{name}"
  let project = name in ["development/project", "development/project_invalid", "heldout/malformed"]
  let config = if project { fp"{root}/oracle.json" } else { fp"{root}/tsconfig.json" }
  let expected = fp"{root}/expected".read_text()?
  let microsoft = run.capture --text --timeout=10s $tsc --noEmit --pretty false --project $config
  let negative = name not in ["development/valid", "development/project"]
  let status = if negative { 2 } else { 0 }
  exit 1 unless matches(expected, microsoft.stdout, microsoft.status.exited_with(status))
  if linux {
    let tsrs = fp"{args[2]}"
    let regular = run.capture --text --timeout=10s $tsrs --noEmit --pretty false --project $config
    let fast = run.capture --text --timeout=10s $tsrs --fast --noEmit --pretty false --project $config
    let standalone = run.capture --text --timeout=10s $bun cli --project $config --plain --no-color
    exit 1 unless matches(expected, regular.stdout, regular.status.exited_with(status))
    exit 1 unless matches(expected, fast.stdout, fast.status.exited_with(status))
    exit 1 unless matches(expected, standalone.stdout, standalone.status.exited_with(if negative { 1 } else { 0 }))
  } else {
    let interim = run.capture --text --timeout=10s $bun check --no-script --project $config
    exit 1 unless matches(expected, interim.stdout, interim.status.exited_with(if negative { 1 } else { 0 }))
  }
  let checked = program.directory(root, .Check)?
  let native = run.capture --text --timeout=10s xsh src/xts.xsh -- check $root
  let codes = [item.code for item in checked.diagnostics]
  let actual = [line for line in native.stdout.split("\n") if line != ""]
  exit 1 unless native.stderr == ""
  if native.status.exited_with(2) and actual == ["unsupported"] and codes == actual and !project {
    unsupported += 1
    print f"{name}: unsupported"
  } else if (negative and native.status.exited_with(1) and actual == codes) or (!negative and native.status.ok and actual == codes) {
    let source = fp"{root}/main.ts".read_text()?
    exit 1 unless diagnostic_output.render(fp"{root}/main.ts", source, checked.diagnostics) == expected
    passed += 1
    print f"{name}: pass"
  } else {
    print f"{name}: failed"
    exit 1
  }
}
let golden = p"tests/oracles/development/invalid/expected".read_text()?
exit 1 unless matches(golden, golden, true)
exit 1 when matches(golden, "", true)
exit 1 when matches(golden, golden, false)
exit 1 when matches(golden, golden.replace("TS2322", with: "TS2307"), true)
print f"result: {passed}/{diagnostic_output.cases.len()} pass, {unsupported} unsupported, 0 failed"
exit 1 unless passed == diagnostic_output.cases.len()
