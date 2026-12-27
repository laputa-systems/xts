use src.checker.checker
use src.checker.edits
use src.checker.environment
use src.core.model
use src.parser.parser

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "main.ts", text:))
}

exit 2 unless args.len() == 3 and args[1] in ["random", "clustered"]
let rounds = args[2] as Int
exit 2 unless rounds > 0 and rounds <= 64
let text = fp"{args[0]}".read_text()?
let root = parse(text)
let ambient = parse("")
assert root.diagnostics.is_empty()
let baseline = checker.recheck(root, checker.LinkedModules(entry: {}, libraries: {}), [ambient], edits.empty_snapshot(), global_env: environment.empty())
let size = baseline.snapshot.decisions.len()
assert baseline.diagnostics.is_empty() and size in [16, 64]
var seed = 17
var hits = 0
var fresh_ns = 0
var reuse_ns = 0
var cluster = 0
for round in range(rounds) {
  seed = seed * 48271 % 2147483647
  if round % 8 == 0 { cluster = seed % size }
  let group = if args[1] == "random" { seed % size } else { (cluster + round % 8) % size }
  let from = group * 8
  let to = (group + size / 2) % size * 8
  let connected = text.replace(f"Target{from} {{ next: Target{from + 1};", with: f"Target{from} {{ next: Target{to};")
  let broken = connected.replace(f"Target{to} {{ next: Target{to + 1}; value: number", with: f"Target{to} {{ next: Target{to + 1}; value: string")
  let branch = parse(connected)
  let edit = parse(broken)
  assert branch.diagnostics.is_empty() and edit.diagnostics.is_empty()
  var prior = baseline.snapshot
  for step in range(3) {
    let entry = if step == 0 { branch } else if step == 1 { edit } else { root }
    let start = time.monotonic()?
    let fresh = checker.check(entry, checker.LinkedModules(entry: {}, libraries: {}), [ambient], global_env: environment.empty())
    let middle = time.monotonic()?
    let reused = checker.recheck(entry, checker.LinkedModules(entry: {}, libraries: {}), [ambient], prior, global_env: environment.empty())
    let end = time.monotonic()?
    fresh_ns += middle - start
    reuse_ns += end - middle
    let expected = if step == 1 { ["TS2322", "TS2322"] } else { [] }
    assert [item.code for item in fresh] == expected and reused.diagnostics == fresh
    assert reused.hits == size - (if step == 0 { 1 } else { 2 })
    hits += reused.hits
    prior = reused.snapshot
  }
  assert prior == baseline.snapshot
}
print (json.encode({pattern: args[1], assignments: size, rounds: rounds, hits: hits, fresh_ns: fresh_ns, reuse_ns: reuse_ns})?)
