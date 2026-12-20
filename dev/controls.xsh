const expected = "1000 1000 1000 1500 2000 1000 1000 500 702835180"

pure accepted(origin: Str, actual: Str) -> Bool {
  origin == "native" and actual.trim() == expected
}

let result = run.text xsh bench/kernel.xsh -- 1000
exit 1 unless accepted("native", result)
exit 1 when accepted("delegated", result) or accepted("native", "0") or accepted("native", result + "1")
let rejected = run.capture --text xsh bench/kernel.xsh -- 0
exit 1 unless rejected.status.exited_with(2)
