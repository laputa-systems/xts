use src.checker.checker
use src.checker.edits
use src.core.model
use src.parser.parser

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "main.ts", text:))
}

pure verify(text: Str, previous: edits.Snapshot, hits: Int, errors: Int) -> checker.Checked {
  let entry = parse(text)
  assert entry.diagnostics.is_empty()
  let ambient = parse("")
  let result = checker.recheck(entry, {}, ambient, previous)
  assert result.diagnostics == checker.check(entry, {}, ambient)
  assert result.diagnostics.len() == errors
  assert result.hits == hits, f"expected {hits} hits, saw {result.hits}"
  result
}

let source = p"tests/edits.ts".read_text()?
let empty = edits.Snapshot(nodes: [], labels: [], decisions: {})
let initial = verify(source, empty, hits: 0, errors: 1)
let changed = source.replace("back: A; payload: number", with: "back: A; payload: string")
let broken = verify(changed, initial.snapshot, hits: 2, errors: 4)
assert broken.snapshot.decisions.len() == 5
let shifted = verify("\n\n" + changed, broken.snapshot, hits: 5, errors: 4)
assert shifted.diagnostics[0].span.start == broken.diagnostics[0].span.start + 2
let restored = verify(source, broken.snapshot, hits: 2, errors: 1)
assert restored.snapshot == initial.snapshot
assert verify(source, initial.snapshot, hits: 5, errors: 1) == verify(source, restored.snapshot, hits: 5, errors: 1)
let detached = changed.replace("next: B", with: "next: Y")
let rerouted = verify(detached, broken.snapshot, hits: 2, errors: 1)
let dead = detached.replace("back: A; payload: string", with: "back: A; payload: boolean")
assert verify(dead, rerouted.snapshot, hits: 5, errors: 1).diagnostics.len() == 1
let narrowed = source.replace("X | string", with: "number | string")
assert verify(narrowed, initial.snapshot, hits: 4, errors: 2).diagnostics.len() == 2
let inserted = "interface Extra { next: Extra }\n" + source
let moved = verify(inserted, initial.snapshot, hits: 0, errors: 1)
assert verify(source, moved.snapshot, hits: 0, errors: 1).snapshot == initial.snapshot
let renamed = source.replace("Copy", with: "Renamed")
assert verify(renamed, initial.snapshot, hits: 4, errors: 1).snapshot.labels != initial.snapshot.labels
let invalid = source.replace("back: A", with: "back: Unknown")
let rejected = verify(invalid, initial.snapshot, hits: 0, errors: 1)
assert rejected.snapshot == empty and rejected.diagnostics[0].category == .Unsupported
print "edits passed"
