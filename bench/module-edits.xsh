use src.project.program

exit 2 unless args.len() == 3 and args[1] in ["fresh", "reuse"]
let rounds = args[2] as Int
exit 2 unless rounds > 0
let source = fp"{args[0]}".read_text()?
const library = "export function identity<T>(x: T): T { return x; }"
var files: Map[Str] = {
  "main.ts": "import { identity } from './lib';\n" + source.replace("= source0;", with: "= identity(source0);"),
  "lib.ts": library,
  "tsconfig.json": """{"compilerOptions":{"moduleResolution":"bundler","noLib":true}}""",
  "ambient.d.ts": "",
}
guard let baseline = program.recheck(files, program.empty_snapshot()) else { exit 1 }
assert baseline.diagnostics.is_empty()
var prior = baseline.snapshot
let count = prior.relations.decisions.len()
files["lib.ts"] = library.replace("identity", with: "other")
let missing = program.compile(files, .Check)
assert [d.code for d in missing.diagnostics] == ["TS2305"]
var hits = 0
for i in range(rounds) {
  let valid = i % 2 == 1
  files["lib.ts"] = if valid { library } else { library.replace("identity", with: "other") }
  let expected = if valid { baseline.diagnostics } else { missing.diagnostics }
  if args[1] == "reuse" {
    guard let update = program.recheck(files, prior) else { exit 1 }
    assert update.diagnostics == expected and update.hits == count - 1
    hits += update.hits
    prior = update.snapshot
  } else {
    assert program.compile(files, .Check).diagnostics == expected
  }
}
print f"{count} assignments, {rounds} module edits, {hits} hits"
