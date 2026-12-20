use src.project.program
use tests.diagnostic_output

exit 2 unless args.len() == 1
let root = fp"{args[0]}"
let checked = program.directory(root, .Check)?
let path = fp"{root}/main.ts"
if ! checked.diagnostics.is_empty() {
  let output = diagnostic_output.render(path, path.read_text()?, checked.diagnostics)
  exit 2 when output == "invalid diagnostic"
  print (output.trim_end())
  exit 1
}
