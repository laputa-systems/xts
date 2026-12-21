use src.core.model
use src.parser.parser
use src.scanner.scanner

enum Phase { Scan, Parse }
enum Layout { Split, Combined }

exit 2 unless args.len() == 3
let phases: Map[Phase] = {scan: Scan, parse: Parse}
let layouts: Map[Layout] = {split: Split, combined: Combined}
guard let phase = phases.get(args[0]) else { exit 2 }
guard let layout = layouts.get(args[1]) else { exit 2 }
let input = fp"{args[2]}".read_text()?
let lines = input.lines()
exit 2 unless ! lines.is_empty() and lines.join("\n") + "\n" == input
var files = [input]
if layout == .Split { files = [line + "\n" for line in lines] }
var bytes = 0
var count = 0
for i in range(files.len()) {
  let source = model.Source(id: model.FileId(i), name: f"{i}.ts", text: files[i])
  bytes += source.text.byte_len()
  if phase == .Scan {
    var token = scanner.first(source)
    while token.kind != .End {
      exit 1 unless token.end > token.start
      count += 1
      token = scanner.scan(token)
    }
    exit 1 unless token.end == source.text.byte_len() and token.diagnostics == []
  } else {
    let parsed = parser.parse(source)
    exit 1 unless parsed.diagnostics == []
    for stmt in parsed.statements {
      exit 1 unless stmt.kind is .Import(_) and stmt.name != "" and stmt.specifier != ""
      count += 1
    }
  }
}
var expected = lines.len()
if phase == .Scan { expected *= 7 }
exit 1 unless count == expected and bytes == input.byte_len()
print f"{args[0]} {files.len()} files {bytes} bytes {count} items"
