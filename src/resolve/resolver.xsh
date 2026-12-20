##! Bounded in-memory bundler resolution.
## Resolution outcome.
export enum ResolutionStatus { Found, Missing, Unsupported }

## Resolved path and ordered candidate probes.
export type Resolution = {name: Str, trace: List[Str], status: ResolutionStatus}

type Config = {compilerOptions: Options}

type Options = {moduleResolution: Str, noLib: Bool}

type Target = {name: Str, status: ResolutionStatus}

pure config_ok(text: Str) -> Bool {
  guard let value = json.decode(text) else { return false }
  guard let config = value.require(Config) else { return false }
  guard let fields = value.require(Map[Any]) else { return false }
  guard let options = (fields.get("compilerOptions") ?? null).require(Map[Any]) else { return false }
  fields.len() == 1 and options.len() == 2 and config.compilerOptions.moduleResolution == "bundler" and config.compilerOptions.noLib
}

pure target(text: Str, section: Str, key: Str) -> Target {
  guard let value = json.decode(text) else { return Target("", Unsupported) }
  guard let fields = value.require(Map[Any]) else { return Target("", Unsupported) }
  return Target("", Missing) when section not in fields
  guard let entries = (fields.get(section) ?? null).require(Map[Any]) else { return Target("", Unsupported) }
  return Target("", Missing) when key not in entries
  let entry = entries.get(key) ?? null
  if let Ok(s) = entry.require(Str) { return Target(s, Found) }
  guard let conditions = entry.require(Map[Str]) else { return Target("", Unsupported) }
  return Target("", Unsupported) when conditions.len() != 1
  let selected = conditions.get("import") ?? conditions.get("default") ?? ""
  return Target("", Unsupported) when selected == ""
  Target(selected, Found)
}

pure safe(path: Str) -> Bool {
  return false when path == ""
  for part in path.split("/") {
    return false when part == "" or part == "." or part == ".." or part == "node_modules"
  }

  true
}

## Resolve the supported bundler subset; empty name indicates failure.
export pure resolve(files: Map[Str], importer: Str, specifier: Str) -> Resolution {
  var trace = []
  if ! config_ok(files.get("tsconfig.json") ?? "") { return Resolution(name: "", trace:, status: Unsupported) }
  var candidate = ""
  if specifier.starts_with("./") {
    let parts = importer.split("/")
    var prefix = ""
    var i = 0
    while i + 1 < parts.len() {
      prefix += f"{parts[i]}/"
      i += 1
    }

    let relative = specifier[2..]
    return Resolution(name: "", trace:, status: Unsupported) unless safe(relative)
    candidate = f"{prefix}{relative}.ts"
  } else if specifier.starts_with("#") {
    let manifest = "package.json"
    trace += [manifest]
    return Resolution(name: "", trace:, status: Missing) when manifest not in files
    let selected_target = target(files.get(manifest) ?? "", "imports", specifier)
    if selected_target.status != Found { return Resolution(name: "", trace:, status: selected_target.status) }
    let selected = selected_target.name
    if ! selected.starts_with("./") { return Resolution(name: "", trace:, status: Unsupported) }
    let relative = selected[2..]
    return Resolution(name: "", trace:, status: Unsupported) unless safe(relative)
    candidate = relative
  } else {
    if ! safe(specifier) or "/" in specifier { return Resolution(name: "", trace:, status: Unsupported) }
    let prefix = f"node_modules/{specifier}/"
    let manifest = f"{prefix}package.json"
    trace += [manifest]
    return Resolution(name: "", trace:, status: Missing) when manifest not in files
    let selected_target = target(files.get(manifest) ?? "", "exports", ".")
    if selected_target.status != Found { return Resolution(name: "", trace:, status: selected_target.status) }
    let selected = selected_target.name
    if ! selected.starts_with("./") { return Resolution(name: "", trace:, status: Unsupported) }
    let relative = selected[2..]
    return Resolution(name: "", trace:, status: Unsupported) unless safe(relative)
    candidate = f"{prefix}{relative}"
  }

  trace += [candidate]
  return Resolution(name: candidate, trace:, status: Found) when candidate in files
  Resolution(name: "", trace:, status: Missing)
}
