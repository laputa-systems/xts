type Entry = {name: Str, path: Str, events: Int, awaits: Bool}
type Control = {entry: Str, from: Str, to: Str}
type Pair = {name: Str, left: Str, right: Str}

const esbuild_version = "0.21.5"

const entries = [
  Entry(name: "client", path: "client/main.ts", events: 1000, awaits: true),
  Entry(name: "worker", path: "worker.ts", events: 1000, awaits: false),
  Entry(name: "audio", path: "worklets/audio.ts", events: 50, awaits: false),
  Entry(name: "mic", path: "worklets/mic.ts", events: 30, awaits: false),
]
const controls = [
  Control(entry: "client", from: "function el(id)", to: "function el2(id)"),
  Control(entry: "client", from: "new Worker('worker.js'", to: "new Worker('worker.jsx'"),
  Control(entry: "worker", from: "self.addEventListener('message'", to: "self.addEventListener('messagx'"),
  Control(entry: "audio", from: "registerProcessor('pcm-player'", to: "registerProcessor('pcm-playex'"),
  Control(entry: "mic", from: "[this.buf.buffer]", to: "[]"),
]
const pairs = [
  Pair(name: "sloppy and strict assignment to an undeclared name", left: "(() => {\nundeclared = 1;\n})();", right: "(() => {\n\"use strict\";\nundeclared = 1;\n})();"),
  Pair(name: "top-level this and undefined", left: "(() => {\nconsole.log(typeof this);\n})();", right: "(() => {\nconsole.log(typeof undefined);\n})();"),
  Pair(name: "two calls in either order", left: "(() => {\nconsole.log('a');\nconsole.log('b');\n})();", right: "(() => {\nconsole.log('b');\nconsole.log('a');\n})();"),
  Pair(name: "a name declared and a name left undeclared", left: "(() => {\nconst helper = 1;\nconsole.log(helper);\n})();", right: "(() => {\nconsole.log(helper);\n})();"),
  Pair(name: "code after an await and code that is never awaited", left: "(() => {\nconst run = async () => { await fetch('/x'); console.log('after'); };\nrun();\n})();", right: "(() => {\nconst run = async () => { await fetch('/x'); };\nrun();\n})();"),
]

guard args.len() == 3 or args.len() == 4 else {
  print "usage: xsh dev/external/voxl-web.xsh -- BUN NODE VOXL [ESBUILD]"
  exit 2
}
let bun = fp"{args[0]}"
let node = fp"{args[1]}"
let voxl = fp"{args[2]}"
let source = fp"{voxl}/web/src"
var compare_esbuild = false
if args.len() == 4 {
  let version = run.capture --text --timeout=30s fp"{args[3]}" --version
  if version.status.ok and version.stdout.trim() == esbuild_version {
    compare_esbuild = true
  } else {
    print f"skipped: the esbuild comparison needs esbuild {esbuild_version} (voxl's build.rs pins none), got {version.stdout.trim()}"
  }
} else {
  print f"skipped: the esbuild comparison needs an ESBUILD argument of version {esbuild_version}"
}
guard hash.sha256(bun)?.hex() in [
  "1a41a4c12c8d5ea97ae760da50fdd914a8c912214ac12581026530f75f3a3a00",
  "f3566d9efae4ec00f41bf7d827fb062b160d25ae25200d47ecd5ec0beaabb916",
] else {
  print "unexpected Bun digest"
  exit 1
}
guard fp"{source}/client/main.ts".exists() else {
  print "VOXL is not a voxl checkout: web/src/client/main.ts is missing"
  exit 2
}

let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
fp"{root}/xts".mkdir()
fp"{root}/bun".mkdir()
for entry in entries {
  let ours = fp"{root}/xts/{entry.name}.js"
  let theirs = fp"{root}/bun/{entry.name}.js"
  let made = run.capture --text xsh src/xts.xsh -- bundle-library --iife $source $entry.path $ours
  guard made.status.ok and ours.exists() else {
    print f"{entry.path}: bundle-library --iife does not link the entry"
    print $made.stdout
    workspace.close()
    exit 1
  }
  let built = run.capture --text --timeout=60s $bun build fp"{source}/{entry.path}" --format=iife --target=browser --outfile=$theirs
  guard built.status.ok and theirs.exists() else {
    print f"{entry.path}: bun build --format=iife failed"
    print $built.stderr
    workspace.close()
    exit 1
  }
  let xts_trace = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $ours
  let bun_trace = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $theirs
  guard xts_trace.status.ok and xts_trace.stdout == bun_trace.stdout and "\nload returned undefined\n" in xts_trace.stdout else {
    print f"{entry.path}: the XTS bundle and the Bun bundle do not leave the same trace of calls and effects"
    print $xts_trace.stderr
    workspace.close()
    exit 1
  }
  guard "ReferenceError" not in xts_trace.stdout and "implicit-global" not in xts_trace.stdout and "rejected" not in xts_trace.stdout else {
    print f"{entry.path}: the trace holds a ReferenceError, a leaked global or an unhandled rejection"
    workspace.close()
    exit 1
  }
  let counted = rx"\nevents ([0-9]+)\n".captures(xts_trace.stdout)
  guard counted.len() == 2 and (counted[1].parse_int() ?? 0) >= entry.events else {
    print f"{entry.path}: the trace is shorter than {entry.events} events"
    workspace.close()
    exit 1
  }
  if entry.awaits {
    let undrained = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $ours nodrain
    let shorter = rx"\nevents ([0-9]+)\n".captures(undrained.stdout)
    guard shorter.len() == 2 and (shorter[1].parse_int() ?? 0) < (counted[1].parse_int() ?? 0) else {
      print f"{entry.path}: draining microtasks and timers adds no events to the trace"
      workspace.close()
      exit 1
    }
  }
  print f"{entry.path}: the XTS iife bundle and the Bun iife bundle leave the same trace"
  let small = fp"{root}/xts-min/{entry.name}.js"
  fp"{root}/xts-min".mkdir()
  let compact = run.capture --text xsh src/xts.xsh -- bundle-library --iife --minify $source $entry.path $small
  guard compact.status.ok and small.exists() else {
    print f"{entry.path}: bundle-library --iife --minify does not link the entry"
    print $compact.stdout
    workspace.close()
    exit 1
  }
  let small_trace = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $small
  guard small_trace.status.ok and small_trace.stdout == xts_trace.stdout else {
    print f"{entry.path}: the minified XTS iife bundle and the Bun iife bundle do not leave the same trace"
    print $small_trace.stderr
    workspace.close()
    exit 1
  }
  print f"{entry.path}: the minified XTS iife bundle and the Bun iife bundle leave the same trace"
  print f"{entry.path}: bytes unminified {fs.stat(ours)?.size} minified {fs.stat(small)?.size} bun {fs.stat(theirs)?.size}"
  if compare_esbuild {
    let shipped = fp"{root}/esbuild"
    let minified = run.capture --text --timeout=60s fp"{args[3]}" f"{entry.name}={source}/{entry.path}" --bundle --format=iife --target=es2022 --minify --log-level=warning --outdir=$shipped
    let shipped_trace = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs fp"{shipped}/{entry.name}.js"
    guard minified.status.ok and shipped_trace.status.ok and shipped_trace.stdout == xts_trace.stdout else {
      print f"{entry.path}: the XTS iife bundle and the minified esbuild bundle of voxl's build.rs do not leave the same trace"
      print $minified.stderr
      workspace.close()
      exit 1
    }
    print f"{entry.path}: the XTS iife bundle and the minified esbuild bundle of voxl's build.rs leave the same trace"
  }
}

for control in controls {
  let target = fp"{root}/xts/{control.entry}.js"
  let intact = target.read_text()?
  let corrupted = intact.replace(control.from, with: control.to)
  guard corrupted != intact else {
    print f"negative control: the {control.entry} bundle does not contain {control.from}"
    workspace.close()
    exit 1
  }
  let mutated = fp"{root}/mutated.js"
  mutated.write(corrupted)
  let before = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $target
  let after = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $mutated
  guard before.status.ok and after.status.ok else {
    print f"negative control: the trace harness failed on the {control.entry} bundle with {control.from} replaced: {before.stderr}{after.stderr}"
    workspace.close()
    exit 1
  }
  guard before.stdout != after.stdout else {
    print f"negative control: replacing {control.from} in the {control.entry} bundle left its trace unchanged"
    workspace.close()
    exit 1
  }
}
print f"controls: {controls.len()} corrupted bundles each change the trace"

const minified_controls = [
  Control(entry: "client", from: "function el(", to: "function el2("),
  Control(entry: "client", from: "new Worker('worker.js'", to: "new Worker('worker.jsx'"),
  Control(entry: "worker", from: "self.addEventListener('message'", to: "self.addEventListener('messagx'"),
  Control(entry: "audio", from: "registerProcessor('pcm-player'", to: "registerProcessor('pcm-playex'"),
  Control(entry: "mic", from: "[this.buf.buffer]", to: "[]"),
]

for control in minified_controls {
  let target = fp"{root}/xts-min/{control.entry}.js"
  let intact = target.read_text()?
  let corrupted = intact.replace(control.from, with: control.to)
  guard corrupted != intact else {
    print f"negative control (minified): the {control.entry} bundle does not contain {control.from}"
    workspace.close()
    exit 1
  }
  let mutated = fp"{root}/mutated-min.js"
  mutated.write(corrupted)
  let before = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $target
  let after = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $mutated
  guard before.status.ok and after.status.ok else {
    print f"negative control (minified): the trace harness failed on the {control.entry} bundle with {control.from} replaced: {before.stderr}{after.stderr}"
    workspace.close()
    exit 1
  }
  guard before.stdout != after.stdout else {
    print f"negative control (minified): replacing {control.from} in the {control.entry} bundle left its trace unchanged"
    workspace.close()
    exit 1
  }
}
print f"controls: {minified_controls.len()} corrupted minified bundles each change the trace"

for pair in pairs {
  let left = fp"{root}/left.js"
  let right = fp"{root}/right.js"
  left.write(pair.left)
  right.write(pair.right)
  let first = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $left
  let second = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $right
  guard first.stdout != second.stdout else {
    print f"semantic control: the trace does not tell apart {pair.name}"
    workspace.close()
    exit 1
  }
}
print f"controls: the trace tells apart {pairs.len()} pairs of programs that differ in meaning and not in the calls they name"

fp"{root}/order/src".mkdir()
workspace.write(p"order/src/a.ts", "console.log('a');\nexport {};\n")
workspace.write(p"order/src/b.ts", "console.log('b');\nexport {};\n")
workspace.write(p"order/src/ab.ts", "import './a';\nimport './b';\nexport {};\n")
workspace.write(p"order/src/ba.ts", "import './b';\nimport './a';\nexport {};\n")
let in_order = fp"{root}/order/ab.js"
let swapped = fp"{root}/order/ba.js"
let first_bundle = run.capture --text xsh src/xts.xsh -- bundle-library --iife fp"{root}/order/src" ab.ts $in_order
let second_bundle = run.capture --text xsh src/xts.xsh -- bundle-library --iife fp"{root}/order/src" ba.ts $swapped
guard first_bundle.status.ok and second_bundle.status.ok else {
  print "order control: the two-module projects do not link"
  workspace.close()
  exit 1
}
let in_trace = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $in_order
let swapped_trace = run.capture --text --timeout=120s $node dev/external/voxl-web/trace.mjs $swapped
guard in_trace.stdout != swapped_trace.stdout and "call console.log \"a\"\nget console.log\ncall console.log \"b\"" in in_trace.stdout and "call console.log \"b\"\nget console.log\ncall console.log \"a\"" in swapped_trace.stdout else {
  print "order control: swapping two imports does not swap the calls in the linked bundle's trace"
  workspace.close()
  exit 1
}
print "controls: swapping two imports swaps the calls of the linked bundle"
workspace.close()
