use dev.differential.generator

## The held-out differential generator is deterministic per seed and covers its templates.
let first = generator.generate(7, 30)
let second = generator.generate(7, 30)
assert first == second
assert first.len() == 30
let other = generator.generate(8, 30)
assert first != other
assert other.len() == 30

var ids: Set[Str] = set.empty()
var files: Set[Str] = set.empty()
var templates: Set[Str] = set.empty()
for record in first {
  assert record.id.starts_with("c") and record.id.byte_len() == 5
  assert !(record.id in ids) and !(record.file in files)
  ids = ids.add(record.id)
  files = files.add(record.file)
  templates = templates.add(record.template)
  assert ! record.code.is_empty()
  let jsx = record.template == "jsx"
  assert record.file == record.id + (if jsx { ".tsx" } else { ".ts" })
  assert record.kind == (if jsx { "jsx" } else { "source" })
}
assert templates.len() >= 8

## Mutations are drawn from the documented names, and both plain and mutated cases appear.
const mutation_names = ["delete", "duplicate", "replace", "operator", "swap", "newline", "comment", "truncate", "none"]
var mutated = 0
var plain = 0
for record in generator.generate(11, 90) {
  if record.mutations.is_empty() {
    plain += 1
  } else {
    mutated += 1
  }
  assert record.mutations.len() <= 2
  for name in record.mutations {
    assert name in mutation_names
  }
}
assert mutated > 0 and plain > 0

## Case count edges hold: one case, zero cases, and a stable first id.
let single = generator.generate(3, 1)
assert single.len() == 1 and single[0].id == "c0001"
assert generator.generate(3, 0).is_empty()
let wide = generator.generate(3, 40)
assert wide.len() == 40 and wide[-1].id == "c0040"
