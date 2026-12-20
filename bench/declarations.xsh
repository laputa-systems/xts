use src.core.model
use src.parser.parser

exit 2 when args.is_empty()
var parsed = 0
var unsupported = 0
var failures = 0
for i in range(args.len()) {
  let name = args[i]
  exit 2 unless name.ends_with(".d.ts")
  let text = fp"{name}".read_text()?
  let file = parser.parse(model.Source(id: model.FileId(i), name:, text:))
  if file.diagnostics.is_empty() {
    parsed += 1
    print f"parsed {name} {file.statements.len()}"
  } else {
    exit 1 unless file.statements.is_empty()
    let first = file.diagnostics[0]
    if first.category == .Unsupported { unsupported += 1 } else { failures += 1 }
    print f"{first.code} {name} {first.span.start}"
  }
}
print f"{args.len()} files, {parsed} parsed, {unsupported} unsupported, {failures} diagnostic failures"
exit 1 when failures != 0
