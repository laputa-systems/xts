const worker_files = ["entry.ts", "src/coordinator.ts", "src/gateway.ts", "src/runtime-types.ts", "src/s3.ts", "src/sigv4.ts", "src/telemetry.ts"]

guard args.len() == 3 else {
  print "usage: xsh dev/external/stuff-emit.xsh -- NODE STUFF DEPS"
  exit 2
}
let node = fp"{args[0]}"
let worker = fp"{args[1]}/crates/stuff-worker"
let deps = fp"{args[2]}"
let tsrs = fp"{worker}/node_modules/.bin/tsrs"
guard fp"{worker}/entry.ts".exists() and tsrs.exists() else {
  print "STUFF is not a stuff checkout with crates/stuff-worker installed"
  exit 2
}
guard fp"{deps}/node_modules/acorn/dist/acorn.mjs".exists() else {
  print "DEPS has no node_modules/acorn: use the Tinyspy dependencies"
  exit 2
}

let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
let emitted = run.capture --text xsh src/xts.xsh -- transpile --rewriteRelativeImportExtensions $worker fp"{root}/xts" @worker_files
guard emitted.status.ok else {
  print "xts transpile does not emit the Worker sources"
  print $emitted.stdout
  workspace.close()
  exit 1
}

let out = fp"{root}/tsrs"
let made = run.capture --text --timeout=120s sh -c "cd \"$1\" && shift && exec \"$@\"" sh $worker $tsrs -p tsconfig.json --fast --outDir $out
guard made.status.ok else {
  print "tsrs does not build the registry Worker"
  print $made.stdout
  workspace.close()
  exit 1
}
for name in worker_files {
  let js = name.replace(".ts", with: ".js")
  let same = run.capture --text --timeout=60s $node dev/external/tokens.mjs $deps fp"{root}/xts/{js}" fp"{out}/{js}"
  guard same.status.ok else {
    print f"the registry Worker: {js} differs in its tokens from tsrs's emit: {same.stdout}"
    workspace.close()
    exit 1
  }
}
print f"the registry Worker: {worker_files.len()} files emit the tokens of tsrs -p tsconfig.json --fast"

let target = fp"{out}/src/coordinator.js"
let original = fp"{root}/xts/src/coordinator.js".read_text()?
let drifted = fp"{root}/drifted.js"
drifted.write(original.replace("row.pending = 0", with: "row.pending = 1"))
let corrupted = run.capture --text --timeout=60s $node dev/external/tokens.mjs $deps $drifted $target
guard "row.pending = 0" in original and !corrupted.status.ok and corrupted.stdout.starts_with("differ at token") else {
  print "negative control: a changed constant leaves the token comparison equal"
  workspace.close()
  exit 1
}
let respaced = fp"{root}/respaced.js"
respaced.write("/* layout */\n" + original.replace(";", with: ";\n\n  // line\n"))
let layout = run.capture --text --timeout=60s $node dev/external/tokens.mjs $deps $respaced $target
guard layout.status.ok and layout.stdout.starts_with("equal") else {
  print "semantic control: a change of layout and comments alone changes the token comparison"
  print $layout.stdout
  workspace.close()
  exit 1
}
print "controls: a changed constant differs and a change of layout and comments alone does not"
workspace.close()
