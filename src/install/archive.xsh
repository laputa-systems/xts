##! Install pinned local tarballs into a new node_modules directory.
## An exact local archive pin.
export type Package = {name: Str, version: Str, archive: Path, sha256: Str}
## Outcome of validating an offline package graph.
export enum InstallStatus { Installed, Invalid, Integrity, Unsupported }

type Manifest = {name: Str, version: Str}
type Request = {name: Str, version: Str}

pure safe(text: Str) -> Bool {
  rx"^[a-zA-Z0-9][a-zA-Z0-9._-]*$".matches(text) and text != "." and text != ".."
}

## Verify, extract and publish an exact script-free package graph.
export proc install(root: Path, packages: List[Package], name: Str, version: Str) [fs, error] -> Result[InstallStatus, Error] {
  return .Invalid unless safe(name) and safe(version)
  let scratch = fs.tempdir_in(root)?
  let stage = fp"{scratch.host_path()?}/node_modules"
  stage.mkdir()
  var queue = [Request(name:, version:)]
  var installed: Map[Str] = {}
  var cursor = 0
  while cursor < queue.len() {
    let request = queue[cursor]
    cursor += 1
    return .Invalid unless safe(request.name) and safe(request.version)
    if request.name in installed {
      return .Unsupported when installed.get(request.name)? != request.version
      continue
    }
    var selected: Package? = null
    for package in packages {
      if package.name == request.name and package.version == request.version {
        return .Invalid when selected != null
        selected = package
      }
    }
    guard let package = selected else { return .Invalid }
    let data = package.archive.read_bytes()?
    return .Integrity when data.sha256().hex() != package.sha256
    let destination = fp"{stage}/{request.name}"
    archive.extract(data, destination, .Tar, strip_components: 1, links: .Refuse, max_output: 67108864, max_entries: 10000)
    let text = fp"{destination}/package.json".read_text()?
    guard let decoded = json.decode(text) else { return .Invalid }
    guard let fields = decoded.require(Map[Any]) else { return .Invalid }
    for unsupported in ["scripts", "optionalDependencies", "peerDependencies", "bundledDependencies", "os", "cpu", "bin"] {
      return .Unsupported when unsupported in fields
    }
    guard let manifest = decoded.require(Manifest) else { return .Invalid }
    return .Invalid when manifest.name != request.name or manifest.version != request.version
    var dependencies: Map[Str] = {}
    if "dependencies" in fields {
      let raw = fields.get("dependencies")?
      guard let parsed = raw.require(Map[Str]) else { return .Invalid }
      dependencies = parsed
    }
    for dependency in dependencies.keys() |> sort {
      queue += [Request(name: dependency, version: dependencies.get(dependency)?)]
    }
    installed[request.name] = request.version
  }
  stage.rename(to: fp"{root}/node_modules", overwrite: false)
  let outcome: InstallStatus = .Installed
  outcome
}
