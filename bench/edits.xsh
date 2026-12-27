use src.checker.checker
use src.checker.edits
use src.checker.environment
use src.core.model
use src.parser.parser

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "main.ts", text:))
}

exit 2 unless args.len() == 3 and args[1] in ["fresh", "reuse"]
let rounds = args[2] as Int
exit 2 unless rounds > 0
let source = fp"{args[0]}".read_text()?
let original = parse(source)
let changed = parse(source.replace("Target7 { next: Target0; value: number", with: "Target7 { next: Target0; value: string"))
let ambient = parse("")
assert original.diagnostics.is_empty() and changed.diagnostics.is_empty()
let empty = edits.empty_snapshot()
let baseline = checker.recheck(original, checker.LinkedModules(entry: {}, libraries: {}), [ambient], empty, global_env: environment.empty())
let expected = checker.check(changed, checker.LinkedModules(entry: {}, libraries: {}), [ambient], global_env: environment.empty())
assert baseline.diagnostics.is_empty() and expected.len() == 1 and expected[0].code == "TS2322"
let count = baseline.snapshot.decisions.len()
assert count > 0
var snapshot = baseline.snapshot
var hits = 0
for i in range(rounds) {
  let entry = if i % 2 == 0 { changed } else { original }
  let want = if i % 2 == 0 { expected } else { baseline.diagnostics }
  if args[1] == "reuse" {
    let result = checker.recheck(entry, checker.LinkedModules(entry: {}, libraries: {}), [ambient], snapshot, global_env: environment.empty())
    assert result.diagnostics == want and result.hits == count - 1
    hits += result.hits
    snapshot = result.snapshot
  } else {
    assert checker.check(entry, checker.LinkedModules(entry: {}, libraries: {}), [ambient], global_env: environment.empty()) == want
  }
}
print f"{count} assignments, {rounds} edits, {hits} hits"
