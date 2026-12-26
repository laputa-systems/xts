let result = run.capture --text xsh tests/smoke.xsh -- fixture
let golden = p"tests/smoke.json".read_text()?
exit 1 unless result.status.ok and result.stdout.trim() == golden.trim()
let rejected = run.capture --text xsh tests/smoke.xsh -- other
exit 1 unless rejected.status.exited_with(2) and rejected.stdout.trim() == "unsupported"

for option in ["-h", "--help"] {
  let help = run.capture --text xsh src/xts.xsh -- $option
  exit 1 unless help.status.ok and help.stderr == "" and help.stdout.starts_with("usage: xts ")
  exit 1 unless "\nMaintained by Joshua Li: https://github.com/laputa-systems/xts\n" in help.stdout
  exit 1 unless help.stdout.ends_with("/dotfiles/base/.agents/instructions/owned-tools.md\n")
}
let misused = run.capture --text xsh src/xts.xsh -- check
exit 1 unless misused.status.exited_with(2) and "Maintained by" not in misused.stdout
