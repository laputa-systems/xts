use src.core.model
use src.parser.parser

guard args.len() <= 1 else {
  print "usage: xsh dev/external/tinyspy.xsh [-- TSC]"
  exit 2
}

let files = p"tests/external/tinyspy/src".glob("**/*.ts")?
var report = ""
var unsupported = 0
for file in files {
  let text = file.read_text()?
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: f"{file}", text:))
  let row = json.encode({file: f"{file}", sha256: hash.sha256(file)?.hex(), statements: parsed.statements.len(), diagnostics: [{code: d.code, message: d.message, start: d.span.start, end: d.span.end} for d in parsed.diagnostics]})?
  print $row
  report += f"{row}\n"
  if !parsed.diagnostics.is_empty() {
    unsupported += 1
    for item in parsed.diagnostics {
      exit 1 unless item.category == .Unsupported and item.code == "unsupported"
    }
  }
}
print f"XTS parsed {files.len() - unsupported}/{files.len()} files, unsupported {unsupported}"
guard report == p"tests/external/baseline.jsonl".read_text()? else {
  print "Source inventory or parser results differ from tests/external/baseline.jsonl"
  exit 1
}

if args.is_empty() {
  print "Microsoft check skipped"
} else {
  let tsc = fp"{args[0]}"
  guard hash.sha256(tsc)?.hex() in [
    "e3da09cd5f0df936cc6d15af4ec891be4cddcfe1787d4657afd576847cf45d29",
    "0adaee78a80a98212ef25e0d85ebcb73ab94e18384decb7a57a79608006d2502",
  ] else {
    print f"Unexpected Microsoft compiler digest for {tsc}"
    exit 1
  }
  let result = run.capture --text --timeout=10s $tsc --project tests/external --noEmit --pretty false
  guard result.status.ok and result.stdout == "" and result.stderr == "" else {
    print f"Microsoft check failed for {tsc}"
    print $result.stdout
    print $result.stderr
    exit 1
  }
  print "Microsoft checked the project with no diagnostics"
}
