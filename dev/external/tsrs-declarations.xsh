use src.core.model
use src.parser.parser

const inventory = p"dev/external/tsrs-declarations.tsv"

guard args.len() == 1 else {
  print "usage: xsh dev/external/tsrs-declarations.xsh -- TSRS_SRC"
  exit 2
}
exit 1 unless hash.sha256(inventory)?.hex() == "e37f310c0b6d823fa574fe8a9d4056de2dca72d60f0c4f1e6b84053086bd97c5"
let rows = inventory.read_text()?.trim().split("\n")
exit 1 unless rows.len() == 69
var names: Set[Str] = set.empty()
var accepted = 0
var unsupported = 0
var failures = 0
for i in range(rows.len()) {
  let fields = rows[i].split("\t")
  exit 1 unless fields.len() == 2
  let name = fields[0]
  exit 1 unless name.starts_with("testdata/") and name.ends_with(".d.ts") and name not in names
  names = names.add(name)
  let path = fp"{args[0]}/{name}"
  exit 1 unless hash.sha256(path)?.hex() == fields[1]
  let text = path.read_text()?
  let parsed = parser.parse(model.Source(id: model.FileId(i), name:, text:))
  if parsed.diagnostics.is_empty() {
    let trailing = parser.parse(model.Source(id: model.FileId(i), name:, text: text + "\n@"))
    if trailing.diagnostics.is_empty() or !trailing.statements.is_empty() {
      print f"partial parse control failed: {name}"
      exit 1
    }
    accepted += 1
    print f"accepted {name}"
  } else {
    exit 1 unless parsed.statements.is_empty()
    let first = parsed.diagnostics[0]
    if first.category == .Unsupported { unsupported += 1 } else { failures += 1 }
    print f"{first.code} {name} {first.span.start}"
  }
}
print f"syntax only: {accepted}/69 accepted, {unsupported} unsupported, {failures} diagnostic failures; no semantic or oracle correctness claim"
exit 1 when failures != 0
