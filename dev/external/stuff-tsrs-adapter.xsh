#!/usr/bin/env xsh
##! Stand in for tsrs when stuff's failover tests build their bundle. With
##! SHADOW_STUFF_TOOL=incumbent it runs the original tsrs; with xts it emits
##! the same file layout with `xts transpile --rewriteRelativeImportExtensions`.

const failover_flags = [
  "--fast",
  "--ignoreConfig",
  "--target",
  "es2022",
  "--module",
  "esnext",
  "--moduleResolution",
  "bundler",
  "--allowImportingTsExtensions",
  "--rewriteRelativeImportExtensions",
  "--skipLibCheck",
  "--lib",
  "ES2022,DOM,DOM.Iterable",
]
const worker_files = [
  "entry.ts",
  "src/coordinator.ts",
  "src/failover-worker.ts",
  "src/failover.ts",
  "src/gateway.ts",
  "src/runtime-types.ts",
  "src/s3.ts",
  "src/sigv4.ts",
  "src/telemetry.ts",
]

let tool = env.get_or("SHADOW_STUFF_TOOL", "xts")?
if tool == "incumbent" {
  let tsrs = e"SHADOW_TSRS"?
  let out = run.capture --text fp"{tsrs}" @args
  if out.stdout != "" {
    print $out.stdout
  }
  if out.stderr != "" {
    eprint $out.stderr
  }
  if out.status.ok {
    exit 0
  }
  let code = out.status.shell_code()?
  exit code
}
guard tool == "xts" else {
  eprint f"stuff tsrs adapter: unknown SHADOW_STUFF_TOOL {tool}"
  exit 2
}

guard args.len() == failover_flags.len() + 3 else {
  eprint "stuff tsrs adapter: expected the failover build flags, --outDir DIR and cloudflare.ts"
  exit 2
}
for index in range(failover_flags.len()) {
  guard args[index] == failover_flags[index] else {
    eprint f"stuff tsrs adapter: argument {index + 1} must be {failover_flags[index]}"
    exit 2
  }
}
guard args[failover_flags.len()] == "--outDir" and args[failover_flags.len() + 2] == "cloudflare.ts" else {
  eprint "stuff tsrs adapter: expected --outDir DIR cloudflare.ts"
  exit 2
}

let out_text = args[failover_flags.len() + 1]
let out_dir = path.absolute(fp"{out_text}")?
if !out_dir.exists() {
  out_dir.mkdir()
}
let source_dir = fs.cwd()?
let xsh = env.get_or("SHADOW_XSH", "xsh")?
let xts_text = env.get_or("SHADOW_XTS_ROOT", ".")?
let xts_root = path.absolute(fp"{xts_text}")?
guard fp"{xts_root}/src/xts.xsh".exists() else {
  eprint f"stuff tsrs adapter: {xts_root}/src/xts.xsh is missing; set SHADOW_XTS_ROOT"
  exit 2
}
let files = ["cloudflare.ts", @worker_files]
let made = cd (xts_root) {
  env ({XSH_MODULE_PATH: f"{xts_root}"}) {
    run.capture --text $xsh src/xts.xsh -- transpile --rewriteRelativeImportExtensions $source_dir $out_dir @files
  }?
}?
if !made.status.ok {
  eprint "stuff tsrs adapter: xts transpile failed"
  print $made.stdout
  eprint $made.stderr
  let code = made.status.shell_code()?
  exit code
}
exit 0
