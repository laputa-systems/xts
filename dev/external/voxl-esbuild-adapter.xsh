#!/usr/bin/env xsh
##! Accept exactly the arguments voxl's build.rs passes to esbuild and
##! produce each web entry with `xts bundle-library --iife`.

type Spec = {name: Str, path: Str}

const specs = [
  Spec(name: "client", path: "web/src/client/main.ts"),
  Spec(name: "worker", path: "web/src/worker.ts"),
  Spec(name: "audio", path: "web/src/worklets/audio.ts"),
  Spec(name: "mic", path: "web/src/worklets/mic.ts"),
]
const flags = ["--bundle", "--format=iife", "--target=es2022", "--minify", "--log-level=warning"]

guard args.len() == 10 else {
  eprint "voxl esbuild adapter: expected the exact four entries, five flags and --outdir of voxl's build.rs"
  exit 2
}
for index in range(specs.len()) {
  let expected = f"{specs[index].name}={specs[index].path}"
  guard args[index] == expected else {
    eprint f"voxl esbuild adapter: argument {index + 1} must be {expected}"
    exit 2
  }
}
for index in range(flags.len()) {
  guard args[4 + index] == flags[index] else {
    eprint f"voxl esbuild adapter: argument {5 + index} must be {flags[index]}"
    exit 2
  }
}
guard args[9].starts_with("--outdir=") and args[9].byte_len() > "--outdir=".byte_len() else {
  eprint "voxl esbuild adapter: the last argument must be --outdir=PATH"
  exit 2
}

let out_text = args[9].replace("--outdir=", with: "")
let out_dir = path.absolute(fp"{out_text}")?
let source_root = path.absolute(p"web/src")?
let xsh = env.get_or("SHADOW_XSH", "xsh")?
let xts_text = env.get_or("SHADOW_XTS_ROOT", ".")?
let xts_root = path.absolute(fp"{xts_text}")?
guard fp"{xts_root}/src/xts.xsh".exists() else {
  eprint f"voxl esbuild adapter: {xts_root}/src/xts.xsh is missing; set SHADOW_XTS_ROOT"
  exit 2
}
out_dir.mkdir()

for spec in specs {
  guard spec.path.starts_with("web/src/") else {
    eprint f"voxl esbuild adapter: unexpected entry path {spec.path}"
    exit 2
  }
  let entry = spec.path.replace("web/src/", with: "")
  let output = fp"{out_dir}/{spec.name}.js"
  let made = cd (xts_root) {
    env ({XSH_MODULE_PATH: f"{xts_root}"}) {
      run.capture --text $xsh src/xts.xsh -- bundle-library --iife $source_root $entry $output
    }?
  }?
  if !made.status.ok or !output.exists() {
    eprint f"voxl esbuild adapter: xts bundle-library failed for {spec.path}"
    print $made.stdout
    eprint $made.stderr
    exit 1
  }
}
exit 0
