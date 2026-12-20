pure present(files: Map[Str], key: Str) -> Bool {
  key in files
}

exit 2 unless args.len() == 2 and args[0] in ["1000", "10000"] and args[1] in ["local", "call"]
let size = args[0] as Int
var files = {[f"m{i}.ts"]: "test" for i in range(size)}

for i in range(size) {
  let key = f"m{i}.ts"
  if args[1] == "local" {
    exit 1 unless key in files
  } else {
    exit 1 unless present(files, key)
  }
}
