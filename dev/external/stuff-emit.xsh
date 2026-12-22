type Build = {name: Str, flags: List[Str], files: List[Str]}

const worker_files = ["entry.ts", "src/coordinator.ts", "src/failover-worker.ts", "src/failover.ts", "src/gateway.ts", "src/runtime-types.ts", "src/s3.ts", "src/sigv4.ts", "src/telemetry.ts"]
const failover_flags = ["--fast", "--ignoreConfig", "--target", "es2022", "--module", "esnext", "--moduleResolution", "bundler", "--allowImportingTsExtensions", "--rewriteRelativeImportExtensions", "--skipLibCheck", "--lib", "ES2022,DOM,DOM.Iterable"]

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
let builds = [
  Build(name: "the registry Worker (tsrs -p tsconfig.json --fast)", flags: ["-p", "tsconfig.json", "--fast"], files: worker_files),
  Build(name: "the failover Worker (pnpm run build:failover)", flags: [@failover_flags, "cloudflare.ts"], files: ["cloudflare.ts", @worker_files]),
]

let all_files = ["cloudflare.ts", @worker_files]
let emitted = run.capture --text xsh src/xts.xsh -- transpile --rewriteRelativeImportExtensions $worker fp"{root}/xts" @all_files
guard emitted.status.ok else {
  print "xts transpile does not emit the Worker sources"
  print $emitted.stdout
  workspace.close()
  exit 1
}

var built = 0
for build in builds {
  let out = fp"{root}/{built}"
  let flags = build.flags
  let made = run.capture --text --timeout=120s sh -c "cd \"$1\" && shift && exec \"$@\"" sh $worker $tsrs @flags --outDir $out
  guard made.status.ok else {
    print f"tsrs does not build {build.name}"
    print $made.stdout
    workspace.close()
    exit 1
  }
  for name in build.files {
    let js = name.replace(".ts", with: ".js")
    let same = run.capture --text --timeout=60s $node dev/external/tokens.mjs $deps fp"{root}/xts/{js}" fp"{out}/{js}"
    guard same.status.ok else {
      print f"{build.name}: {js} differs in its tokens from tsrs's emit: {same.stdout}"
      workspace.close()
      exit 1
    }
  }
  print f"{build.name}: {build.files.len()} files emit the tokens of tsrs's output, with .ts specifiers written as .js"
  built += 1
}

let target = fp"{root}/0/src/failover-worker.js"
let original = fp"{root}/xts/src/failover-worker.js".read_text()?
let drifted = fp"{root}/drifted.js"
drifted.write(original.replace("const REPLICA_MISS_RETRY_AFTER_SECONDS = 5", with: "const REPLICA_MISS_RETRY_AFTER_SECONDS = 6"))
let corrupted = run.capture --text --timeout=60s $node dev/external/tokens.mjs $deps $drifted $target
guard "const REPLICA_MISS_RETRY_AFTER_SECONDS = 5" in original and !corrupted.status.ok and corrupted.stdout.starts_with("differ at token") else {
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
fp"{root}/plain".mkdir()
let plain = run.capture --text xsh src/xts.xsh -- transpile $worker fp"{root}/plain" @all_files
guard plain.status.ok else {
  print "xts transpile without the option does not emit the Worker sources"
  print $plain.stdout
  workspace.close()
  exit 1
}
let unrewritten = run.capture --text --timeout=60s $node dev/external/tokens.mjs $deps fp"{root}/plain/src/failover-worker.js" $target
guard unrewritten.stdout.starts_with("differ at token") and "../entry.ts" in unrewritten.stdout else {
  print "option control: without rewriteRelativeImportExtensions the .ts specifiers are not kept"
  print $unrewritten.stdout
  workspace.close()
  exit 1
}
print "controls: a changed constant differs, a change of layout and comments alone does not, and without the option the .ts specifiers are kept"
workspace.close()
