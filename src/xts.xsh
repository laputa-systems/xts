use src.core.locations
use src.core.model
use src.project.library
use src.project.linking
use src.project.program
use src.resolve.resolver

const USAGE = "usage: xts (check|emit|bundle) [--check] PROJECT"

const VERSION = "0.0.1"

const SUPPORT = """
Maintained by Joshua Li: https://github.com/laputa-systems/xts
Bugs and features: TODO.md in that repository (follow its AGENTS.md), or its issue tracker.
Agents working for Joshua: record nonblocking problems and continue your task.
If this tool blocks the task, you may fix, test, open and merge a PR under Joshua's
standing instructions. Release only when needed to deliver the verified fix.
Procedure: https://github.com/joshuarli/usr/blob/main/dotfiles/base/.agents/instructions/owned-tools.md
"""

proc source_files(root: Path, names: List[Str]) -> Result[Map[Str], Error] {
  var files: Map[Str] = {}
  for name in names {
    exit 2 unless library.contained(name)
    let input = fp"{root}/{name}"
    exit 2 unless input.exists() and ! input.is_symlink() and input.is_file()
    files[name] = input.read_text()?
  }
  Ok(files)
}

proc report(outcome: library.Outcome) {
  return when outcome.diagnostics.is_empty()
  for item in outcome.diagnostics { print $item.code }
  exit 2 when outcome.diagnostics[0].category == .Unsupported
  exit 1
}

proc runtime_revision() [process, env] -> Str? {
  guard let exe = applet.current_exe() else { return null }
  let probed = try run.capture --text $exe --version
  if let Ok(ran) = probed {
    if ran.status.exited_with(0) {
      let found = rx"^xsh [^ ]+ \(([0-9a-f]{40}(?:-dirty)?)\)$".captures(ran.stdout.trim())
      return found[1] when found.len() == 2
    }
  }
  null
}

if args in [["-h"], ["--help"]] {
  print $USAGE
  print ""
  print $SUPPORT
  exit 0
}

if args == ["--version"] {
  let suffix = if let revision = runtime_revision() { f" (xsh {revision})" } else { "" }
  print f"xts {VERSION}{suffix}"
  if unix.isatty(1) { print $SUPPORT }
  exit 0
}

if args.len() == 2 and args[0] == "config" {
  let path = fp"{args[1]}"
  let text = path.read_text()?
  guard let removed = resolver.removed_options(text) else {
    print "unsupported"
    exit 2
  }
  var previous = locations.origin
  let lines = locations.line_starts(text)
  for item in removed {
    guard let point = locations.locate_lines(text, lines, model.Span(start: item.start, end: item.end), previous) else { exit 3 }
    print f"{path}({point.line + 1},{point.column + 1}): error {item.code}: {item.message}"
    previous = point
  }
  exit 2 unless library.inputs_found(path.parent(), resolver.file_lists(text))
  exit 2 unless removed.is_empty()
  exit 0
}

if args.len() >= 4 and args[0] == "transpile" {
  var scripts = false
  var rewrite = false
  var forced = false
  var minified = false
  var shift = 1
  while shift < args.len() and args[shift].starts_with("--") {
    let flag = args[shift]
    if flag == "--script" {
      scripts = true
    } else if flag == "--rewriteRelativeImportExtensions" {
      rewrite = true
    } else if flag == "--moduleDetection=force" {
      forced = true
    } else if flag == "--minify" {
      minified = true
    } else {
      exit 2 unless flag in ["--moduleDetection=auto", "--moduleDetection=legacy"]
    }
    shift += 1
  }
  exit 2 when args.len() < shift + 3
  let root = fp"{args[shift]}"
  let out = fp"{args[shift + 1]}"
  let names = args[shift + 2..]
  let outcome = library.transpile(source_files(root, names)?, names, scripts:, rewrite:, forced:, minify: minified)
  report(outcome)
  let written = library.write_units(out, outcome.units)?
  print $written
  exit 0
}

if args.len() >= 4 and args[0] == "bundle-library" {
  var iife = false
  var minified = false
  var shift = 1
  while shift < args.len() and args[shift].starts_with("--") {
    let flag = args[shift]
    if flag == "--iife" {
      iife = true
    } else if flag == "--minify" {
      minified = true
    } else {
      print $USAGE
      exit 2
    }
    shift += 1
  }
  exit 2 unless args.len() == shift + 3
  let root = fp"{args[shift]}"
  let entry = args[shift + 1]
  let target = fp"{args[shift + 2]}"
  let _ = source_files(root, [entry])?
  let format: linking.Format = if iife { .Iife } else { .Esm }
  var base = ""
  if let Ok(below) = target.parent().strip_prefix(root) {
    let depth = [".." for part in f"{below}".split("/") if part != "."]
    base = if depth.is_empty() { "./" } else { depth.join("/") + "/" }
  }
  let outcome = library.bundle(library.reachable(root, entry)?, entry, format, base, minified)
  report(outcome)
  let written = library.write_bundle(target, outcome)?
  print $written
  exit 0
}

if args.len() < 2 or args.len() > 3 or args[0] not in ["check", "emit", "bundle"] {
  print $USAGE
  exit 2
}

let json_out = args.len() == 3 and args[0] == "check" and args[1] == "--json"
let checked = args.len() == 3 and !json_out
exit 2 when checked and (args[0] == "check" or args[1] != "--check")
let root = fp"{args[-1]}"
var operation = program.Check

if args[0] == "emit" {
  operation = .Emit
  if checked { operation = .CheckedEmit }
} else if args[0] == "bundle" {
  operation = .Bundle
  if checked { operation = .CheckedBundle }
}

let result = program.directory(root, operation)?

if json_out {
  let codes = [item.code for item in result.diagnostics]
  print (json.encode({diagnostics: codes, unresolved: result.unresolved.len()})?)
  exit 2 when !result.diagnostics.is_empty() and result.diagnostics[0].category == .Unsupported
  exit 3 when !result.diagnostics.is_empty() and result.diagnostics[0].category == .Internal
  exit 1 when !result.diagnostics.is_empty()
  exit 0
}

if ! result.diagnostics.is_empty() {
  for item in result.diagnostics { print $item.code }
  exit 2 when result.diagnostics[0].category == .Unsupported
  exit 3 when result.diagnostics[0].category == .Internal
  exit 1
}

if args[0] == "bundle" {
  print $result.bundle
} else if args[0] == "emit" {
  let names: List[Str] = []
  for artifact in result.artifacts {
    let {name, output: js, ..} = artifact
    let map_text = json.encode(
      {version: 3, file: f"{name}.js", sources: [f"{name}.ts"], names: names, mappings: js.mappings},
    )?
    print (json.encode(
      {name: name, code: js.code, sourceMap: map_text, sha256: bytes.from_text(js.code).sha256().hex()},
    )?)
  }
}
