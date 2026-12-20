let result = run.capture --text xsh tests/smoke.xsh -- fixture
let golden = Path("tests/smoke.json").read_text()?
exit 1 unless result.status.ok and result.stdout.trim() == golden.trim()
let rejected = run.capture --text xsh tests/smoke.xsh -- other
exit 1 unless rejected.status.exited_with(2) and rejected.stdout.trim() == "unsupported"
