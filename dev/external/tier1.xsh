use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.exports

guard args.len() >= 1 else {
  print "usage: xsh dev/external/tier1.xsh REPOSITORY..."
  exit 2
}

var failed = 0
for repository in args {
  let listing = run.capture --text --timeout=60s fd --type file --extension ts --exclude node_modules --exclude target --exclude dist --exclude "*.d.ts" --no-ignore-vcs --base-directory $repository
  guard listing.status.ok else {
    print $listing.stderr
    exit 2
  }
  var named: Map[model.Parsed] = {}
  var index = 0
  for name in listing.stdout.lines() {
    let text = fp"{repository}/{name}".read_text()?
    named[name] = parser.parse(model.Source(id: model.FileId(index:), name:, text:))
    index += 1
  }
  let project = exports.Project(named)
  var emitted = 0
  for name in named.keys() {
    let parsed = named[name]
    if !parsed.diagnostics.is_empty() {
      failed += 1
      print f"{repository}/{name}: parse {parsed.diagnostics[0].code} {parsed.diagnostics[0].message}"
    } else if printer.emit(parsed, false, exports.proven_bindings(project, parsed)) is Ok(_) {
      emitted += 1
    } else {
      failed += 1
      print f"{repository}/{name}: emit unsupported"
    }
  }
  print f"{repository}: {emitted} of {named.len()} files emit as one project"
}
exit 1 when failed > 0
