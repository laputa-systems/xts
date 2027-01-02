##! Build the reproducible XTS release archive, identity and checksums.
##!
##! usage: xsh dev/release.xsh -- TAG OUT

const USAGE = "usage: xsh dev/release.xsh -- TAG OUT"

type Pin = {url: Str, size: Int, sha256: Str}
type Tools = {revision: Str, targets: Map[Pin], xsht: Map[Pin], buildlib: Pin}

if args in [["-h"], ["--help"]] {
  print $USAGE
  exit 0
}
guard args.len() == 2 else {
  eprint $USAGE
  exit 2
}
let tag = args[0]
guard rx"^release-[0-9a-f]{40}$".matches(tag) else {
  eprint f"{USAGE}: TAG must be release-<40 lowercase hex digits>"
  exit 2
}
let status = run.capture --text git status --porcelain
guard status.status.ok else {
  eprint "dev/release.xsh: git status failed"
  exit 1
}
guard status.stdout == "" else {
  eprint "dev/release.xsh: working tree is dirty; commit before releasing"
  exit 1
}
let revision = (run.text git rev-parse HEAD).trim()
guard tag == f"release-{revision}" else {
  eprint f"dev/release.xsh: tag {tag} does not match HEAD revision {revision}"
  exit 1
}

let tools = toml.read(p"tools.toml")?.require(Tools)?
guard rx"^[0-9a-f]{40}$".matches(tools.revision) else {
  eprint "dev/release.xsh: tools.toml revision is not a 40-character hex revision"
  exit 1
}
let names = tools.targets.keys() |> sort
guard names.len() == 3 and names == (tools.xsht.keys() |> sort) else {
  eprint "dev/release.xsh: tools.toml must pin xsh and xsht for three matching targets"
  exit 1
}
for name in names {
  let xsh = tools.targets.get(name)?
  let xsht = tools.xsht.get(name)?
  guard rx"^[0-9a-f]{64}$".matches(xsh.sha256) and xsh.size > 0 else {
    eprint f"dev/release.xsh: invalid xsh pin for {name}"
    exit 1
  }
  guard rx"^[0-9a-f]{64}$".matches(xsht.sha256) and xsht.size > 0 else {
    eprint f"dev/release.xsh: invalid xsht pin for {name}"
    exit 1
  }
}

let exe = applet.current_exe()?
let probed = run.capture --text $exe src/xts.xsh -- --version
guard probed.status.ok else {
  eprint f"dev/release.xsh: xts --version failed: {probed.stderr.trim()}"
  exit 1
}
let version = probed.stdout.trim()
guard version.starts_with("xts ") and version.ends_with(f" (xsh {tools.revision})") else {
  eprint f"dev/release.xsh: xts --version printed {version}, not xsh {tools.revision}"
  exit 1
}

var identity = f"{version}\ntag {tag}\nrevision {revision}\nxsh {tools.revision}\n"
for name in names {
  let xsh = tools.targets.get(name)?
  let xsht = tools.xsht.get(name)?
  identity += f"xsh {name} {xsh.size} {xsh.sha256}\n"
  identity += f"xsht {name} {xsht.size} {xsht.sha256}\n"
}

let out = fp"{args[1]}"
out.mkdir()
p".work/tmp".mkdir()
let staging = fs.tempdir_in(p".work/tmp")?
let root = staging.host_path()?
let source = path.absolute(p"src")?
fp"{root}/src".mkdir()
for entry in fs.walk(source, gitignore: false, hidden: true)? {
  let relative = entry.path.relative_to(source)
  let target = fp"{root}/src/{relative}"
  if entry.kind == "dir" {
    target.mkdir()
  } else {
    entry.path.copy(to: target)
  }
}
fp"{root}/dev".mkdir()
for name in ["LICENSE", "LICENSING.md", "README.md", "tools.toml", "xts"] {
  fp"{name}".copy(to: fp"{root}/{name}")
}
p"dev/acquire".copy(to: fp"{root}/dev/acquire")
fp"{root}/RELEASE".write(identity)
const entries = [p"src", p"dev/acquire", p"tools.toml", p"xts", p"RELEASE", p"LICENSE", p"LICENSING.md", p"README.md"]
let archive_path = fp"{out}/xts-release-{revision}.tar.gz"
archive.create(archive_path, root, entries, .Tar)
staging.close()
let digest = hash.sha256(archive_path)?.hex()
fp"{out}/SHA256SUMS".write(f"{digest}  xts-release-{revision}.tar.gz\n")
fp"{out}/RELEASE".write(identity)
print f"tag {tag}"
print f"revision {revision}"
print f"archive {archive_path}"
print f"sha256 {digest}"
