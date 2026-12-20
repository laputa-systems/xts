guard args.len() == 2 else {
  print "usage: xsh dev/oracles/stratified.xsh -- BUN TSC"
  exit 2
}
let bun = fp"{args[0]}"
let tsc = fp"{args[1]}"
exit 1 unless hash.sha256(bun)?.hex() == "1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00"
exit 1 unless hash.sha256(tsc)?.hex() == "e3da09cd5f0df936cc6d15af4ec891be4cddcfe1787d4657afd576847cf45d29"
pure matches(expected: Str, actual: Str, status_matches: Bool) -> Bool {
  status_matches and actual == expected
}
let cases = ["development/valid", "development/invalid", "heldout/cycle", "heldout/union", "development/project", "development/project_invalid", "heldout/malformed"]
var passed = 0
var unsupported = 0
var failed = 0
for name in cases {
  let root = fp"tests/oracles/{name}"
  let project = name in ["development/project", "development/project_invalid", "heldout/malformed"]
  let config = if project { fp"{root}/oracle.json" } else { fp"{root}/tsconfig.json" }
  let expected = fp"{root}/expected".read_text()?
  let microsoft = run.capture --text --timeout=10s $tsc --noEmit --pretty false --project $config
  let interim = run.capture --text --timeout=10s $bun check --no-script --project $config
  let negative = name not in ["development/valid", "development/project"]
  exit 1 unless matches(expected, microsoft.stdout, true) and matches(expected, interim.stdout, true)
  if negative {
    exit 1 unless microsoft.status.exited_with(2) and interim.status.exited_with(1)
  } else {
    exit 1 unless microsoft.status.ok and interim.status.ok
  }
  let native = run.capture --text --timeout=10s xsh src/xts.xsh -- check $root
  var codes = ["TS2322" for line in expected.split("\n") if "error TS2322:" in line]
  if name == "heldout/malformed" { codes = ["TS1005"] }
  let actual = [line for line in native.stdout.split("\n") if line != ""]
  exit 1 unless native.stderr == ""
  if native.status.exited_with(2) and actual == ["unsupported"] and !project {
    unsupported += 1
    print f"{name}: unsupported"
  } else if (negative and native.status.exited_with(1) and actual == codes) or (!negative and native.status.ok and actual == codes) {
    passed += 1
    print f"{name}: pass (diagnostic codes only)"
  } else {
    failed += 1
    exit 1 unless name == "heldout/malformed" and native.status.exited_with(1) and actual == ["TS1109"]
    print f"{name}: failed (expected TS1005, got TS1109)"
  }
}
let golden = p"tests/oracles/development/invalid/expected".read_text()?
exit 1 unless matches(golden, golden, true)
exit 1 when matches(golden, "", true)
exit 1 when matches(golden, golden, false)
exit 1 when matches(golden, golden.replace("TS2322", with: "TS2307"), true)
print f"code-only result: {passed}/7 pass, {unsupported} unsupported, {failed} failed"
