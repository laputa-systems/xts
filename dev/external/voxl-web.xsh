type Entry = {name: Str, path: Str, events: Int}
type Control = {entry: Str, from: Str, to: Str}

const entries = [
  Entry(name: "client", path: "client/main.ts", events: 1000),
  Entry(name: "worker", path: "worker.ts", events: 1000),
  Entry(name: "audio", path: "worklets/audio.ts", events: 50),
  Entry(name: "mic", path: "worklets/mic.ts", events: 30),
]
const controls = [
  Control(entry: "client", from: "function el(id)", to: "function el2(id)"),
  Control(entry: "client", from: "new Worker('worker.js'", to: "new Worker('worker.jsx'"),
  Control(entry: "worker", from: "self.addEventListener('message'", to: "self.addEventListener('messagx'"),
  Control(entry: "audio", from: "registerProcessor('pcm-player'", to: "registerProcessor('pcm-playex'"),
  Control(entry: "mic", from: "[this.buf.buffer]", to: "[]"),
]

guard args.len() == 3 else {
  print "usage: xsh dev/external/voxl-web.xsh -- BUN NODE VOXL"
  exit 2
}
let bun = fp"{args[0]}"
let node = fp"{args[1]}"
let voxl = fp"{args[2]}"
let source = fp"{voxl}/web/src"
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
  let xts_trace = run.capture --text --timeout=60s $node dev/external/voxl-web/trace.mjs $ours
  let bun_trace = run.capture --text --timeout=60s $node dev/external/voxl-web/trace.mjs $theirs
  guard xts_trace.status.ok and xts_trace.stdout == bun_trace.stdout and "\nload returned undefined\n" in xts_trace.stdout else {
    print f"{entry.path}: the XTS bundle and the Bun bundle do not leave the same trace of calls and effects"
    print $xts_trace.stderr
    workspace.close()
    exit 1
  }
  let counted = rx"\nevents ([0-9]+)\n".captures(xts_trace.stdout)
  guard counted.len() == 2 and (counted[1].parse_int() ?? 0) >= entry.events else {
    print f"{entry.path}: the trace is shorter than {entry.events} events"
    workspace.close()
    exit 1
  }
  print f"{entry.path}: the XTS iife bundle and the Bun iife bundle leave the same trace"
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
  let before = run.capture --text --timeout=60s $node dev/external/voxl-web/trace.mjs $target
  let after = run.capture --text --timeout=60s $node dev/external/voxl-web/trace.mjs $mutated
  guard before.stdout != after.stdout else {
    print f"negative control: replacing {control.from} in the {control.entry} bundle left its trace unchanged"
    workspace.close()
    exit 1
  }
}
print "controls: five corrupted bundles each change the trace"
workspace.close()
