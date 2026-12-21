use src.core.model
use src.parser.parser

const source = p"tests/external/mitt/src/index.ts"
const license = p"tests/external/mitt/LICENSE"

guard args.len() <= 1 else {
  print "usage: xsh dev/external/mitt.xsh [-- TSC]"
  exit 2
}
exit 1 unless hash.sha256(source)?.hex() == "1536a2dd71d64785d811076beee6d970583ca555dd34ce839face641a200054b"
exit 1 unless hash.sha256(license)?.hex() == "1cab22f196264195a4caec8ca5630170fdde76ee8f43346e47021d087332d3b0"
let files = p"tests/external/mitt/src".glob("**/*.ts")?
exit 1 unless files == [source]
let text = source.read_text()?
let parsed = parser.parse(model.Source(id: model.FileId(0), name: f"{source}", text:))
let row = json.encode({file: f"{source}", sha256: hash.sha256(source)?.hex(), statements: parsed.statements.len(), diagnostics: [{code: d.code, message: d.message, start: d.span.start, end: d.span.end} for d in parsed.diagnostics]})?
print $row
for item in parsed.diagnostics {
  exit 1 unless item.category == .Unsupported and item.code == "unsupported"
}
exit 1 unless f"{row}\n" == p"dev/external/mitt.baseline.jsonl".read_text()?
if args.is_empty() {
  print "Microsoft check skipped"
} else {
  let tsc = fp"{args[0]}"
  exit 1 unless hash.sha256(tsc)?.hex() in ["e3da09cd5f0df936cc6d15af4ec891be4cddcfe1787d4657afd576847cf45d29", "0adaee78a80a98212ef25e0d85ebcb73ab94e18384decb7a57a79608006d2502"]
  let result = run.capture --text --timeout=10s $tsc --project dev/external/mitt.tsconfig.json --noEmit --pretty false
  exit 1 unless result.status.ok and result.stdout == "" and result.stderr == ""
  print "Microsoft 7.1.2 checked mitt with no diagnostics"
}
print "XTS syntax probe only; no native semantic or runtime parity claim"
