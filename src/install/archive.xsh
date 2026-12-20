##! Install pinned local tarballs into a new node_modules directory.
## An exact local archive pin.
export type Package = {name: Str, version: Str, archive: Path, sha256: Str}

type LockPin = {name: Str, version: Str, sha256: Str}

## Outcome of validating an offline package graph.
export enum InstallStatus { Installed, Invalid, Integrity, Unsupported }

type Manifest = {name: Str, version: Str}

type Request = {name: Str, version: Str}

type Version = {major: Int, minor: Int, patch: Int}

type Interval = {lower: Version, upper: Version}

pure parse_version(text: Str) -> Version? {
  return null unless rx"^(0|[1-9][0-9]{0,8})[.](0|[1-9][0-9]{0,8})[.](0|[1-9][0-9]{0,8})$".matches(text)
  let parts = text.split(".")
  Version(major: parts[0].parse_int() ?? -1, minor: parts[1].parse_int() ?? -1, patch: parts[2].parse_int() ?? -1)
}

pure less(a: Version, b: Version) -> Bool {
  guard a.major == b.major else { return a.major < b.major }
  return a.minor < b.minor when a.minor != b.minor
  a.patch < b.patch
}

pure parse_interval(text: Str) -> Interval? {
  let caret = text.starts_with("^")
  if caret or text.starts_with("~") {
    guard let lower = parse_version(text[1..]) else { return null }
    if caret and lower.major > 0 {
      return Interval(lower:, upper: Version(major: lower.major + 1, minor: 0, patch: 0))
    }
    if caret and lower.minor == 0 {
      return Interval(lower:, upper: Version(major: 0, minor: 0, patch: lower.patch + 1))
    }
    return Interval(lower:, upper: Version(major: lower.major, minor: lower.minor + 1, patch: 0))
  }

  let parts = text.split(" ")
  return null unless parts.len() == 2
  return null unless parts[0].starts_with(">=") and parts[1].starts_with("<")
  guard let lower = parse_version(parts[0][2..]) else { return null }
  guard let upper = parse_version(parts[1][1..]) else { return null }
  return null unless less(lower, upper)
  Interval(lower:, upper:)
}

pure safe(text: Str) -> Bool {
  rx"^(@[a-zA-Z0-9][a-zA-Z0-9._-]{0,253}/)?[a-zA-Z0-9][a-zA-Z0-9._-]{0,254}$".matches(text)
}

## Verify and publish a script-free graph using full stable triples with exact, ^, ~ or >=lower <upper bounds.
export proc install(
  root: Path,
  packages: List[Package],
  name: Str,
  version: Str,
) [fs, error] -> Result[InstallStatus, Error] {
  install_graph(root, packages, name, version, false)
}

## Replay the complete JSON array of name, version and SHA-256 pins into a new node_modules directory.
export proc replay(
  root: Path,
  packages: List[Package],
  lockfile: Path,
  name: Str,
  version: Str,
) [fs, error] -> Result[InstallStatus, Error] {
  guard let decoded = json.decode(lockfile.read_text()?) else { return .Invalid }
  guard let pins = decoded.require(List[LockPin]) else { return .Invalid }
  var names: Set[Str] = set.empty()
  let locked: List[Package] = collect {
    for pin in pins {
      return .Invalid when pin.name in names
      names = names.add(pin.name)
      var selected: Package? = null
      for package in packages {
        if package.name == pin.name and package.version == pin.version {
          return .Invalid when selected != null
          selected = package
        }
      }

      guard let package = selected else { return .Invalid }
      return .Integrity when package.sha256 != pin.sha256
      yield package
    }
  }
  install_graph(root, locked, name, version, true)
}

proc install_graph(
  root: Path,
  packages: List[Package],
  name: Str,
  version: Str,
  exact: Bool,
) [fs, error] -> Result[InstallStatus, Error] {
  return .Invalid unless safe(name)
  let scratch = fs.tempdir_in(root)?
  let stage = fp"{scratch.host_path()?}/node_modules"
  stage.mkdir()
  var queue = [Request(name:, version:)]
  var installed: Map[LockPin] = {}
  var cursor = 0
  while cursor < queue.len() {
    let request = queue[cursor]
    cursor += 1
    return .Invalid unless safe(request.name)
    let exact_version = parse_version(request.version)
    let interval = parse_interval(request.version)
    return .Unsupported when exact_version == null and interval == null
    if request.name in installed {
      let previous = (installed.get(request.name)?).version
      guard let parsed = parse_version(previous) else { return .Invalid }
      if exact_version != null {
        return .Unsupported when previous != request.version
      } else if let bounds = interval {
        return .Unsupported when less(parsed, bounds.lower) or ! less(parsed, bounds.upper)
      }

      continue
    }

    var selected: Package? = null
    var selected_version: Version? = null
    var seen_versions: Set[Str] = set.empty()
    for package in packages {
      continue when package.name != request.name
      guard let candidate = parse_version(package.version) else { return .Unsupported }
      return .Invalid when package.version in seen_versions
      seen_versions = seen_versions.add(package.version)
      var matches = false
      if exact_version != null { matches = package.version == request.version }
      if let bounds = interval { matches = ! less(candidate, bounds.lower) and less(candidate, bounds.upper) }
      continue unless matches
      if let current = selected_version {
        continue when less(candidate, current)
      }

      selected = package
      selected_version = candidate
    }

    guard let package = selected else { return .Invalid }
    let data = package.archive.read_bytes()?
    return .Integrity when data.sha256().hex() != package.sha256
    let destination = fp"{stage}/{request.name}"
    archive.extract(
      data,
      destination,
      .Tar,
      strip_components: 1,
      links: .Refuse,
      max_output: 67108864,
      max_entries: 10000,
    )
    let text = fp"{destination}/package.json".read_text()?
    guard let decoded = json.decode(text) else { return .Invalid }
    guard let fields = decoded.require(Map[Any]) else { return .Invalid }
    for unsupported in [
      "scripts",
      "optionalDependencies",
      "peerDependencies",
      "bundledDependencies",
      "os",
      "cpu",
      "bin",
    ] {
      return .Unsupported when unsupported in fields
    }

    guard let manifest = decoded.require(Manifest) else { return .Invalid }
    return .Invalid when manifest.name != request.name or manifest.version != package.version
    var dependencies: Map[Str] = {}
    if "dependencies" in fields {
      let raw = fields.get("dependencies")?
      guard let parsed = raw.require(Map[Str]) else { return .Invalid }
      dependencies = parsed
    }

    for dependency in dependencies.keys() |> sort {
      queue += [Request(name: dependency, version: dependencies.get(dependency)?)]
    }

    installed[request.name] = LockPin(name: package.name, version: package.version, sha256: package.sha256)
  }

  return .Invalid when exact and installed.len() != packages.len()
  let pins = [installed.get(key)? for key in installed.keys() |> sort]
  fp"{stage}/.xts-lock.json".write(json.encode(pins)?)
  stage.rename(to: fp"{root}/node_modules", overwrite: false)
  let outcome: InstallStatus = .Installed
  outcome
}
