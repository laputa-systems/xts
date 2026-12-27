use src.checker.checker
use src.checker.edits
use src.checker.environment
use src.core.model
use src.parser.parser
use src.project.program

const named = "interface Box { x: number } declare const source: Box; const copy: Box = source;"
const literal_alias = "type M = 'foo' | 'bar'; const m: M = 'foo';"

const generic = "interface Pair<X> { prior: Pair<X>; first: X; last: X } declare const p: Pair<string>; const q: Pair<number> = p;"
const interleaved = "declare const a: A; interface A { x: number } const b: B = a; interface B { x: number } const c: number = a.x;"

const shared_cycle = """
interface A { next: A; value: number }
interface B { next: C; value: string }
interface C { next: B; value: number }
declare const a: A;
const b: B = a;
const c: C = a;
"""

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "main.ts", text:))
}

pure verify(text: Str, previous: edits.Snapshot, hits: Int, errors: Int) -> checker.Checked {
  let entry = parse(text)
  assert entry.diagnostics.is_empty()
  let ambient = parse("")
  let libraries = checker.LinkedModules(entry: {}, libraries: {})
  let result = checker.recheck(entry, libraries, [ambient], previous, global_env: environment.empty())
  assert result.diagnostics == checker.check(entry, libraries, [ambient], global_env: environment.empty())
  assert result.diagnostics.len() == errors
  assert result.hits == hits, f"expected {hits} hits, saw {result.hits}"
  result
}

let source = p"tests/edits.ts".read_text()?
let empty = edits.empty_snapshot()
let presence = verify("interface A { key?: undefined } interface B { key: undefined } declare const a: A; const b: B = a;", empty, hits: 0, errors: 1)
assert presence.diagnostics[0].message == "Type 'A' is not assignable to type 'B'.\n  Property 'key' is optional in type 'A' but required in type 'B'."
let nullable = verify("declare const x: null | undefined | number | string; const a: number = x;", empty, hits: 0, errors: 1)
assert nullable.diagnostics[0].message == "Type 'string | number | null | undefined' is not assignable to type 'number'.\n  Type 'undefined' is not assignable to type 'number'."
let cycle_errors = verify(shared_cycle, empty, hits: 0, errors: 2)
assert cycle_errors.diagnostics[0].message == "Type 'A' is not assignable to type 'B'.\n  Types of property 'value' are incompatible.\n    Type 'number' is not assignable to type 'string'."
assert cycle_errors.diagnostics[1].message == "Type 'A' is not assignable to type 'C'.\n  The types of 'next.value' are incompatible between these types.\n    Type 'number' is not assignable to type 'string'."
assert verify(shared_cycle, cycle_errors.snapshot, hits: 2, errors: 2).diagnostics == cycle_errors.diagnostics
assert verify(shared_cycle.replace("value: string", with: "value: number"), cycle_errors.snapshot, hits: 0, errors: 0).diagnostics.is_empty()
let ordered = verify(interleaved, empty, hits: 0, errors: 0)
let updated = verify(interleaved.replace("B { x: number", with: "B { x: string"), ordered.snapshot, hits: 1, errors: 1)
assert updated.diagnostics[0].code == "TS2322"
assert verify(interleaved, updated.snapshot, hits: 1, errors: 0).snapshot == ordered.snapshot
let original_box = verify(named, empty, hits: 0, errors: 0)
let absent = named.replace("= source;", with: "= { /* vacant */ };")
let vacant = verify(absent, original_box.snapshot, hits: 0, errors: 1)
assert vacant.diagnostics[0].code == "TS2741"
assert verify(absent, vacant.snapshot, hits: 1, errors: 1).diagnostics == vacant.diagnostics
assert verify(named, vacant.snapshot, hits: 0, errors: 0).snapshot == original_box.snapshot
let mismatch = verify(generic, empty, hits: 0, errors: 1)
assert mismatch.diagnostics[0].message == "Type 'Pair<string>' is not assignable to type 'Pair<number>'.\n  Type 'string' is not assignable to type 'number'."
let flat = generic.replace("prior: Pair<X>; ", with: "")
let changed_shape = verify(flat, mismatch.snapshot, hits: 0, errors: 1)
assert verify(flat, changed_shape.snapshot, hits: 1, errors: 1).diagnostics == changed_shape.diagnostics
assert verify(flat.replace("Pair<number>", with: "Pair<string>"), changed_shape.snapshot, hits: 0, errors: 0).diagnostics.is_empty()
let initial = verify(source, empty, hits: 0, errors: 1)
let changed = source.replace("back: A; payload: number", with: "back: A; payload: string")
let broken = verify(changed, initial.snapshot, hits: 2, errors: 4)
assert broken.snapshot.decisions.len() == 5
let shifted = verify("\n\n" + changed, broken.snapshot, hits: 5, errors: 4)
assert shifted.diagnostics[0].span.start == broken.diagnostics[0].span.start + 2
let restored = verify(source, broken.snapshot, hits: 2, errors: 1)
assert restored.snapshot == initial.snapshot
assert verify(source, initial.snapshot, hits: 5, errors: 1) == verify(source, restored.snapshot, hits: 5, errors: 1)
let extended = source + "\ninterface Link { next: C }"
let extra = verify(extended, initial.snapshot, hits: 4, errors: 1)
let rewired = extended.replace("next: B", with: "next: Link")
let connected = verify(rewired, extra.snapshot, hits: 2, errors: 1)
let severed = rewired.replace("Link { next: C", with: "Link { next: Independent")
let disconnected = verify(severed, connected.snapshot, hits: 2, errors: 4)
assert verify(rewired, disconnected.snapshot, hits: 2, errors: 1).snapshot == connected.snapshot
let isolated = extended.replace("Link { next: C", with: "Link { next: Independent")
assert verify(isolated, extra.snapshot, hits: 5, errors: 1).diagnostics == initial.diagnostics
let literal_ok = verify(literal_alias, empty, hits: 0, errors: 0)
let literal_bad = verify(literal_alias.replace("m: M = 'foo'", with: "m: M = 'baz'"), literal_ok.snapshot, hits: 0, errors: 1)
assert literal_bad.diagnostics[0].code == "TS2322"
assert literal_bad.diagnostics[0].message == "Type '\"baz\"' is not assignable to type 'M'."
assert verify(literal_alias, literal_bad.snapshot, hits: 0, errors: 0).diagnostics.is_empty()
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
guard let renamed_arena = verify(renamed, initial.snapshot, hits: 4, errors: 1).snapshot.arena else { exit 1 }
guard let original_arena = initial.snapshot.arena else { exit 1 }
assert renamed_arena.labels != original_arena.labels
guard let members = edits.changed_interfaces(parse(changed), original_arena) else { exit 1 }
assert members.len() == 1 and members[0].name == "C"
assert edits.changed_interfaces(parse(renamed), original_arena) == null
assert edits.changed_interfaces(parse(narrowed), original_arena) == null
let longer = changed.replace("payload: string", with: "payload: boolean")
let double = longer.replace("back: X; payload: number", with: "back: X; payload: boolean")
guard let pair = edits.changed_interfaces(parse(double), original_arena) else { exit 1 }
assert [stmt.name for stmt in pair] == ["C", "Z"]
let both_changed = verify(double, initial.snapshot, hits: 2, errors: 1)
assert verify(source, both_changed.snapshot, hits: 2, errors: 1).snapshot == initial.snapshot
let new_argument = source.replace("forward: X = a", with: "forward: X = stable")
assert edits.changed_interfaces(parse(new_argument), original_arena) == []
let rebound_call = verify(new_argument, initial.snapshot, hits: 4, errors: 2)
assert rebound_call.diagnostics[0].code == "TS2322"
let changed_type = source.replace("declare const a: A", with: "declare const a: Independent")
assert edits.changed_interfaces(parse(changed_type), original_arena) == null
assert verify(changed_type, initial.snapshot, hits: 3, errors: 3).diagnostics[0].code == "TS2322"
let invalid = source.replace("back: A", with: "back: Unknown")
let rejected = verify(invalid, initial.snapshot, hits: 0, errors: 1)
assert rejected.snapshot == empty and rejected.diagnostics[0].category == .Unsupported
pure compare(files: Map[Str], prior: program.Snapshot, hits: Int, codes: List[Str]) -> program.Snapshot {
  let fresh = program.compile(files, .Check)
  assert [d.code for d in fresh.diagnostics] == codes
  match program.recheck(files, prior) {
    Err(failure) => {
      assert failure == fresh and hits == -1
      prior
    }
    Ok(update) => {
      assert update.diagnostics == fresh.diagnostics and update.hits == hits
      update.snapshot
    }
  }
}

var project = {
  name: fp"tests/multiple/{name}".read_text()?
  for name in ["main.ts", "left.ts", "right.ts", "ambient.d.ts", "tsconfig.json"]
}
let blank = program.empty_snapshot()
var failing = project
failing["main.ts"] = project.get("main.ts")?.replace("Target<number>", with: "Target<string>")
let negative = compare(failing, blank, 0, ["TS2322", "TS2322"])
failing["ambient.d.ts"] = "declare function print(x: string): void;"
failing["right.ts"] = "export function other<T>(x: T): T { return x; }"
let both = compare(failing, negative, 1, ["TS2305", "TS2322", "TS2345"])
assert both.relations.arena == negative.relations.arena
failing["right.ts"] = project.get("right.ts")?
let rebound = compare(failing, both, 1, ["TS2322", "TS2322", "TS2345"])
failing["ambient.d.ts"] = project.get("ambient.d.ts")?
assert compare(failing, rebound, 2, ["TS2322", "TS2322"]) == negative
assert compare(project, negative, 0, []).relations.arena != negative.relations.arena
let original = compare(project, blank, 0, [])
assert original.sources.len() == 4
assert compare(project, original, 2, []) == original
var modified = project
modified["right.ts"] = "export function other<T>(x: T): T { return x; }"
let missing = compare(modified, original, 1, ["TS2305"])
assert compare(project, missing, 1, []) == original
modified["right.ts"] = "export function"
assert compare(modified, original, -1, ["TS1003"]) == original
modified["right.ts"] = "export const identity = 1;"
assert compare(modified, original, -1, ["unsupported"]) == original
modified = project
modified["ambient.d.ts"] = "declare function print(x: string): void;"
let changed_ambient = compare(modified, original, 2, ["TS2345"])
assert compare(project, changed_ambient, 2, []) == original
modified = project
modified["main.ts"] = project.get("main.ts")?.replace("./right.js", with: "pkg")
assert compare(modified, original, -1, ["TS2307"]) == original
modified["node_modules/pkg/package.json"] = """{"exports":"./one.ts"}"""
modified["node_modules/pkg/one.ts"] = project.get("right.ts")?
modified["node_modules/pkg/two.ts"] = "export function other<T>(x: T): T { return x; }"
let first_path = compare(modified, original, 2, [])
modified["node_modules/pkg/package.json"] = """{"exports":"./two.ts"}"""
let second_path = compare(modified, first_path, 1, ["TS2305"])
assert first_path.sources[2].source.name == "node_modules/pkg/one.ts"
assert second_path.sources[2].source.name == "node_modules/pkg/two.ts"
assert compare(project, original, 2, []) == original
print "edits passed"
