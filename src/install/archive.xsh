##! Install and update pinned local tarballs offline.
## An exact local archive pin.
export type Package = {name: Str, version: Str, archive: Path, sha256: Str}

type LockPin = {name: Str, version: Str, sha256: Str}

## Outcome of validating an offline package graph.
export enum InstallStatus { Installed, Invalid, Integrity, Unsupported }

type Manifest = {name: Str, version: Str}

type Request = {name: Str, version: Str}

type Version = {major: Int, minor: Int, patch: Int}

type Interval = {lower: Version, upper: Version?}

pure components(text: Str) -> List[Int]? {
  let parts = text.split(".")
  return null when text == "" or parts.len() > 3
  var wildcard = false
  let numbers = collect {
    for part in parts {
      if part in ["*", "x", "X"] {
        wildcard = true
        continue
      }
      return null when wildcard or !rx"^(0|[1-9][0-9]{0,8})$".matches(part)
      guard let number = part.parse_int() else { return null }
      yield number
    }
  }
  numbers
}

pure parse_version(text: Str) -> Version? {
  guard let parts = components(text) else { return null }
  return null unless parts.len() == 3
  Version(major: parts[0], minor: parts[1], patch: parts[2])
}

pure less(a: Version, b: Version) -> Bool {
  guard a.major == b.major else { return a.major < b.major }
  return a.minor < b.minor when a.minor != b.minor
  a.patch < b.patch
}

pure accepts(alternatives: List[Interval], version: Version) -> Bool {
  for bounds in alternatives {
    continue when less(version, bounds.lower)
    if let upper = bounds.upper {
      continue unless less(version, upper)
    }
    return true
  }
  false
}

enum Expansion { Plain, Caret, Tilde }

pure expand(text: Str, mode: Expansion = .Plain) -> Interval? {
  guard let parts = components(text) else { return null }
  let padded = [@parts, 0, 0, 0]
  let lower = Version(major: padded[0], minor: padded[1], patch: padded[2])
  return Interval(lower:, upper: null) when parts.is_empty()
  if parts.len() == 1 or (mode == .Caret and lower.major > 0) {
    return Interval(lower:, upper: Version(major: lower.major + 1, minor: 0, patch: 0))
  }
  if parts.len() == 2 or mode == .Tilde or (mode == .Caret and lower.minor > 0) {
    return Interval(lower:, upper: Version(major: lower.major, minor: lower.minor + 1, patch: 0))
  }
  Interval(lower:, upper: Version(major: lower.major, minor: lower.minor, patch: lower.patch + 1))
}

pure parse_interval(text: Str) -> Interval? {
  return null when text == ""
  return expand(text[1..], mode: .Caret) when text.starts_with("^")
  return expand(text[1..], mode: .Tilde) when text.starts_with("~")
  return expand(text[1..]) when text.starts_with("=")
  let parts = text.split(" ")
  var lower = Version(major: 0, minor: 0, patch: 0)
  var upper: Version? = null
  if parts.len() == 3 and parts[1] == "-" {
    guard let start = expand(parts[0]) else { return null }
    guard let end = expand(parts[2]) else { return null }
    lower = start.lower
    upper = end.upper
  } else {
    return null when parts.len() > 2
    if parts.len() == 2 and (!parts[0].starts_with(">") or !parts[1].starts_with("<")) { return null }
    for part in parts {
      if part.starts_with(">=") or part.starts_with("<=") {
        guard let bound = expand(part[2..]) else { return null }
        if part.starts_with(">") { lower = bound.lower } else { upper = bound.upper }
      } else if part.starts_with(">") or part.starts_with("<") {
        guard let bound = expand(part[1..]) else { return null }
        guard let next = bound.upper else { return null }
        if part.starts_with(">") { lower = next } else { upper = bound.lower }
      } else {
        return expand(part)
      }
    }
  }
  return null when upper != null and !less(lower, upper)
  Interval(lower:, upper:)
}

pure safe(text: Str) -> Bool {
  rx"^(@[a-zA-Z0-9][a-zA-Z0-9._-]{0,253}/)?[a-zA-Z0-9][a-zA-Z0-9._-]{0,254}$".matches(text)
}

## Verify a script-free graph with stable triples, partial or trailing x-ranges,
## caret, tilde, hyphen ranges and single or paired lower/upper comparators.
## Every alternative separated by || must be nonempty and supported.
export proc install(
  root: Path,
  packages: List[Package],
  name: Str,
  version: Str,
) [fs, error] -> Result[InstallStatus, Error] {
  install_graph(root, packages, name, version, false)
}

proc matches_tree(current: Path, expected: Path) -> Result[Bool, Error] {
  let entry = fs.stat(current, follow_symlinks: false)?
  let source = fs.stat(expected, follow_symlinks: false)?
  return false when entry.kind != source.kind or entry.mode != source.mode
  return false when entry.uid != source.uid or entry.gid != source.gid
  if expected.is_file() {
    return false when entry.nlink != 1 or entry.size != source.size
    return hash.sha256(current)? == hash.sha256(expected)?
  }
  return false unless expected.is_dir()
  let names = [child.name for child in fs.children(current, ordered: true)?]
  let wanted = [child.name for child in fs.children(expected, ordered: true)?]
  return false when names != wanted
  for name in wanted {
    return false unless matches_tree(fp"{current}/{name}", fp"{expected}/{name}")
  }
  true
}

## Replace an unmodified XTS tree in a trusted project with cooperating writers.
## A frozen lockfile selects the entire target graph, including transitive pins.
## Missing or incompatible pins fail without falling back to range selection.
## Both old and new archives are required. Retry after interruption on either side
## of the kernel exchange. Unsupported filesystems fail without a rename fallback.
export proc update(
  root: Path,
  packages: List[Package],
  name: Str,
  version: Str,
  frozen_lockfile: Path? = null,
) [fs, error] -> Result[InstallStatus, Error] {
  return .Invalid unless root.is_dir()
  let current = fp"{root}/node_modules"
  let lockfile = fp"{current}/.xts-lock.json"
  return .Invalid unless current.is_dir()
  return .Invalid unless lockfile.exists(follow_symlinks: false) and lockfile.is_file()
  let previous = fs.tempdir_in(root)?
  let restored = replay_graph(previous.host_path()?, packages, lockfile, name, null)?
  return restored unless restored == .Installed
  let next = fs.tempdir_in(root)?
  let result = if frozen_lockfile != null {
    return .Invalid unless frozen_lockfile.is_file()
    replay(next.host_path()?, packages, frozen_lockfile, name, version)?
  } else {
    install(next.host_path()?, packages, name, version)?
  }
  return result unless result == .Installed
  let staged = fp"{next.host_path()?}/node_modules"
  let _lock = fs.lock(root, nonblocking: true)?
  return .Integrity unless matches_tree(current, fp"{previous.host_path()?}/node_modules")
  if fp"{staged}/.xts-lock.json".read_bytes()? != lockfile.read_bytes()? {
    fs.rename_exchange(staged, current)
  }
  result
}

## Replay the complete JSON array of name, version and SHA-256 pins into a new node_modules directory.
export proc replay(
  root: Path,
  packages: List[Package],
  lockfile: Path,
  name: Str,
  version: Str,
) [fs, error] -> Result[InstallStatus, Error] {
  replay_graph(root, packages, lockfile, name, version)
}

proc replay_graph(
  root: Path,
  packages: List[Package],
  lockfile: Path,
  name: Str,
  version: Str?,
) -> Result[InstallStatus, Error] {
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
  for package in locked {
    if package.name == name {
      return install_graph(root, locked, name, version ?? package.version, true)
    }
  }
  .Invalid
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
    let alternatives = collect {
      for branch in request.version.split("||") {
        guard let interval = parse_interval(branch.trim()) else { return .Unsupported }
        yield interval
      }
    }
    if request.name in installed {
      let previous = (installed.get(request.name)?).version
      guard let parsed = parse_version(previous) else { return .Invalid }
      return .Unsupported unless accepts(alternatives, parsed)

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
      continue unless accepts(alternatives, candidate)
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
