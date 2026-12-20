guard args.len() == 2 else {
  print "usage: xsh dev/oracles/relations.xsh -- BUN TSC"
  exit 2
}
let bun = fp"{args[0]}"
let tsc = fp"{args[1]}"
exit 1 unless hash.sha256(bun)?.hex() == "1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00"
exit 1 unless hash.sha256(tsc)?.hex() == "e3da09cd5f0df936cc6d15af4ec891be4cddcfe1787d4657afd576847cf45d29"
let expected = p"tests/oracles/relations.expected".read_text()?
let microsoft = run.capture --text --timeout=10s $tsc --noEmit --pretty false --project tests/oracles/tsconfig.json
let interim = run.capture --text --timeout=10s $bun check --no-script --project tests/oracles/tsconfig.json
pure matches(golden: Str, output: Str, status_matches: Bool) -> Bool {
  status_matches and output == golden
}
exit 1 unless matches(expected, microsoft.stdout, microsoft.status.exited_with(2))
exit 1 unless matches(expected, interim.stdout, interim.status.exited_with(1))
exit 1 when matches(expected, "", true)
exit 1 when matches(expected, expected, false)
exit 1 when matches(expected, expected.replace("(7,7)", with: "(7,8)"), true)
exit 1 when matches(expected, expected.replace("TS2322", with: "TS2307"), true)
exit 1 when matches(expected, expected.replace("Type 'Wrong'", with: "Type 'Right'"), true)
let reordered = expected.replace("(8,7)", with: "(swap)").replace("(9,7)", with: "(8,7)").replace("(swap)", with: "(9,7)")
exit 1 when matches(expected, reordered, true)
print "Microsoft 7.1.2 and interim Bun 1.5.0: five ordered diagnostic outputs match; broken controls rejected"
