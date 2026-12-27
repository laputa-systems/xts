## Emit every TypeScript unit of a corpus case with the native frontend, one JSON row per case.
use src.checker.decorators
use src.checker.environment
use src.checker.standard
use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.exports
use src.resolve.resolver

type CorpusUnit = {name: Str, kind: Str}
type Case = {id: Str, units: List[CorpusUnit]}
type Row = {name: Str, code: Str, start: Int, output: Str?, message: Str = ""}
type Manifest = {type: Str?}
type PackageManifest = {name: Str?, version: Str?, types: Str?, typings: Str?, main: Str?, peerDependencies: Map[Str]?}

pure hex4(n: Int) -> Str {
  let digits = "0123456789abcdef"
  digits.byte_slice(n / 4096, 1) + digits.byte_slice(n / 256 % 16, 1) + digits.byte_slice(n / 16 % 16, 1) + digits.byte_slice(n % 16, 1)
}

pure decode_point(point: Int) -> Str? {
  let escaped = if point > 65535 {
    let n = point - 65536
    "\\u" + hex4(55296 + n / 1024) + "\\u" + hex4(56320 + n % 1024)
  } else {
    "\\u" + hex4(point)
  }
  guard let decoded = json.decode("\"" + escaped + "\"") else { return null }
  guard let value = decoded.require(Str) else { return null }
  value
}

pure utf16_text(bytes: Bytes, little: Bool) -> Str {
  var out = ""
  let limit = bytes.len()
  var at = 2
  while at + 1 < limit {
    let first = bytes.byte_at(at) ?? 0
    let second = bytes.byte_at(at + 1) ?? 0
    let unit = if little { first + second * 256 } else { first * 256 + second }
    at += 2
    var point = unit
    if unit >= 55296 and unit <= 56319 {
      if at + 1 < limit {
        let low_first = bytes.byte_at(at) ?? 0
        let low_second = bytes.byte_at(at + 1) ?? 0
        let low = if little { low_first + low_second * 256 } else { low_first * 256 + low_second }
        if low >= 56320 and low <= 57343 {
          point = 65536 + (unit - 55296) * 1024 + (low - 56320)
          at += 2
        } else {
          point = 65533
        }
      } else {
        point = 65533
      }
    } else if unit >= 56320 and unit <= 57343 {
      point = 65533
    }
    out += decode_point(point) ?? "\u{fffd}"
  }
  out
}

pure decode_source(bytes: Bytes) -> Str {
  if bytes.len() >= 2 {
    let first = bytes.byte_at(0) ?? -1
    let second = bytes.byte_at(1) ?? -1
    return utf16_text(bytes, true) when first == 255 and second == 254
    return utf16_text(bytes, false) when first == 254 and second == 255
  }
  bytes.decode_lossy()
}

pure parent_dir(name: Str) -> Str {
  var at = -1
  var i = name.byte_len() - 1
  while i >= 0 and at < 0 {
    if (name.byte_at(i) ?? 0) == 47 { at = i }
    i -= 1
  }
  return "" when at < 0
  name.byte_slice(0, at)
}

pure ancestors(dir: Str) -> List[Str] {
  return [""] when dir == ""
  [dir, @ancestors(parent_dir(dir))]
}

pure normalize_path(path: Str) -> Str {
  var parts = []
  for piece in path.split("/") {
    continue when piece == "" or piece == "."
    if piece == ".." {
      if !parts.is_empty() { parts = parts[..parts.len() - 1] }
    } else {
      parts += [piece]
    }
  }
  parts.join("/")
}

pure join_path(base: Str, rest: Str) -> Str {
  return normalize_path(rest) when base == ""
  normalize_path(base + "/" + rest)
}

pure file_candidates(path: Str) -> List[Str] {
  [path, path + ".ts", path + ".tsx", path + ".d.ts", path + "/index.ts", path + "/index.tsx", path + "/index.d.ts"]
}

pure pick(files: Map[model.Parsed], path: Str) -> Str {
  for candidate in file_candidates(path) {
    return candidate when candidate in files
  }
  ""
}

pure package_entry(files: Map[model.Parsed], fields: Map[PackageManifest], base: Str) -> Str {
  if let Ok(manifest) = fields.get(base + "/package.json") {
    if let types = manifest.types {
      let found = join_path(base, types) |> pick(files, _)
      return found when found != ""
    }
    if let typings = manifest.typings {
      let found = join_path(base, typings) |> pick(files, _)
      return found when found != ""
    }
    if let main = manifest.main {
      let found = join_path(base, main) |> pick(files, _)
      return found when found != ""
    }
  }
  pick(files, base + "/index")
}

pure resolve_bare(files: Map[model.Parsed], fields: Map[PackageManifest], importer: Str, specifier: Str) -> Str {
  let parts = specifier.split("/")
  let count = if parts[0].starts_with("@") and parts.len() >= 2 { 2 } else { 1 }
  let package = parts[..count].join("/")
  let rest = if count < parts.len() { parts[count..].join("/") } else { "" }
  for dir in ancestors(parent_dir(importer)) {
    let prefix = if dir == "" { "" } else { dir + "/" }
    for scope in ["", "@types/"] {
      let base = prefix + "node_modules/" + scope + package
      let found = if rest == "" { package_entry(files, fields, base) } else { pick(files, base + "/" + rest) }
      return found when found != ""
    }
  }
  ""
}

pure resolve_specifier(files: Map[model.Parsed], fields: Map[PackageManifest], importer: Str, specifier: Str) -> Str {
  return join_path(parent_dir(importer), specifier) |> pick(files, _) when specifier.starts_with("./") or specifier.starts_with("../")
  return "" when specifier.starts_with("/")
  resolve_bare(files, fields, importer, specifier)
}

pure resolve_types(files: Map[model.Parsed], fields: Map[PackageManifest], importer: Str, name: Str) -> Str {
  for dir in ancestors(parent_dir(importer)) {
    let prefix = if dir == "" { "" } else { dir + "/" }
    let found = package_entry(files, fields, prefix + "node_modules/@types/" + name)
    return found when found != ""
  }
  ""
}

pure quoted_at(text: Str, from: Int) -> Str {
  var i = from
  while i < text.byte_len() and text.byte_slice(i, 1) in [" ", "\t"] { i += 1 }
  return "" when i >= text.byte_len()
  let quote = text.byte_slice(i, 1)
  return "" unless quote == "\"" or quote == "'"
  let start = i + 1
  var j = start
  while j < text.byte_len() and text.byte_slice(j, 1) != quote { j += 1 }
  text.byte_slice(start, j - start)
}

pure reference_types(text: Str) -> List[Str] {
  var names = []
  for line in text.split("\n") {
    let trimmed = line.trim()
    if trimmed.starts_with("///") and "<reference" in trimmed {
      if let at = trimmed.find("types=") {
        let name = quoted_at(trimmed, at + 6)
        if name != "" and !(name in names) { names += [name] }
      }
    }
  }
  names
}

pure module_specifiers(file: model.Parsed) -> List[Str] {
  [stmt.specifier for stmt in file.statements if stmt.specifier != ""] + [site.specifier for site in file.import_types]
}

pure package_id(name: Str, fields: Map[PackageManifest]) -> Str {
  for dir in ancestors(parent_dir(name)) {
    let path = if dir == "" { "package.json" } else { dir + "/package.json" }
    if let Ok(manifest) = fields.get(path) {
      guard let package = manifest.name else { return "" }
      guard let version = manifest.version else { return "" }
      let offset = if dir == "" { 0 } else { dir.byte_len() + 1 }
      let sub = name.byte_slice(offset, name.byte_len() - offset)
      var peers = ""
      if let declared = manifest.peerDependencies {
        let segments = dir.split("/")
        var at = -1
        var i = 0
        while i < segments.len() {
          if segments[i] == "node_modules" { at = i }
          i += 1
        }
        if at >= 0 {
          let root = segments[..at + 1].join("/")
          for peer in declared.keys() |> sort {
            if let Ok(peer_manifest) = fields.get(root + "/" + peer + "/package.json") {
              if let peer_version = peer_manifest.version {
                peers += "+" + peer + "@" + peer_version
              }
            }
          }
        }
      }
      return f"{package}@{version}#{sub}{peers}"
    }
  }
  ""
}

pure loader_drops(units: List[CorpusUnit], parsed: Map[model.Parsed], texts: Map[Str], fields: Map[PackageManifest]) -> Map[Str] {
  var edges: Map[List[Str]] = {}
  var reached: Set[Str] = set.empty()
  for unit in units {
    continue unless unit.name in parsed
    var targets = []
    for name in reference_types(texts.get(unit.name) ?? "") {
      let found = resolve_types(parsed, fields, unit.name, name)
      if found != "" and !(found in targets) { targets += [found] }
    }
    for specifier in module_specifiers(parsed[unit.name]) {
      let found = resolve_specifier(parsed, fields, unit.name, specifier)
      if found != "" {
        reached = reached.add(found)
        if !(found in targets) { targets += [found] }
      }
    }
    edges[unit.name] = targets
  }
  var ids: Map[Str] = {}
  for unit in units {
    continue unless unit.name in parsed
    ids[unit.name] = if unit.name in reached { package_id(unit.name, fields) } else { "" }
  }
  var stack = []
  var i = units.len() - 1
  while i >= 0 {
    if units[i].name in parsed { stack += [units[i].name] }
    i -= 1
  }
  var seen: Set[Str] = set.empty()
  var claimed: Map[Str] = {}
  var dropped: Map[Str] = {}
  while !stack.is_empty() {
    let name = stack[-1]
    stack = stack[..stack.len() - 1]
    if !(name in seen) {
      seen = seen.add(name)
      let id = ids.get(name) ?? ""
      var skip = false
      if id != "" {
        if let Ok(winner) = claimed.get(id) {
          dropped[name] = winner
          skip = true
        } else {
          claimed[id] = name
        }
      }
      if !skip {
        let targets = edges.get(name) ?? []
        var j = targets.len() - 1
        while j >= 0 {
          stack += [targets[j]]
          j -= 1
        }
      }
    }
  }
  dropped
}

guard args.len() == 3 else {
  print "usage: xsh dev/corpus/candidate.xsh -- WORK FIRST COUNT"
  exit 2
}
let work = args[0]
let first = args[1] as Int
let count = args[2] as Int
let entries = fp"{work}/cases.json".read_text()?
let cases = json.decode(entries)?.require(List[Case])?
var global_env = environment.empty()
if let Ok(lib_directory) = e"XTS_LIB_DIR" {
  if lib_directory != "" {
    let options = resolver.LibraryOptions("esnext", [], false)
    if let Ok(sources) = standard.load_options(fp"{lib_directory}", options) {
      global_env = environment.scan(sources)
    } else {
      print f"cannot load standard library files from XTS_LIB_DIR: {lib_directory}"
      exit 2
    }
  }
}
for at in range(first, first + count) {
  let entry = cases[at]
  var texts: Map[Str] = {}
  let unreadable: List[Str] = collect {
    for index in range(entry.units.len()) {
      let unit = entry.units[index]
      continue when unit.kind not in ["source", "jsx", "declaration"]
      if let Ok(bytes) = fp"{work}/cases/{entry.id}/src/{unit.name}".read_bytes() {
        texts[unit.name] = decode_source(bytes)
      } else {
        yield unit.name
      }
    }
  }
  let esm_packages: List[Str] = collect {
    for unit in entry.units {
      continue unless unit.kind == "asset" and unit.name.ends_with("/package.json") and "node_modules/" in unit.name
      if let Ok(text) = fp"{work}/cases/{entry.id}/src/{unit.name}".read_text() {
        if let Ok(decoded) = json.decode(text) {
          if let Ok(manifest) = decoded.require(Manifest) {
            if let kind = manifest.type {
              if kind == "module" { yield unit.name.byte_slice(0, unit.name.byte_len() - "/package.json".byte_len()) }
            }
          }
        }
      }
    }
  }
  var manifests: Map[Str] = {}
  var fields: Map[PackageManifest] = {}
  for unit in entry.units {
    continue unless unit.kind == "asset" and unit.name.ends_with("package.json")
    if let Ok(text) = fp"{work}/cases/{entry.id}/src/{unit.name}".read_text() {
      manifests[unit.name] = text
      if let Ok(decoded) = json.decode(text) {
        if let Ok(manifest) = decoded.require(PackageManifest) {
          fields[unit.name] = manifest
        }
      }
    }
  }
  var parsed: Map[model.Parsed] = {}
  var entry_checks: Map[List[model.Diagnostic]] = {}
  for index in range(entry.units.len()) {
    let unit = entry.units[index]
    continue unless unit.name in texts
    let outcome = parser.parse_checked(model.Source(id: model.FileId(index), name: unit.name, text: texts[unit.name]), global_env:)
    parsed[unit.name] = outcome.parsed
    entry_checks[unit.name] = outcome.entry
  }
  let dropped = loader_drops(entry.units, parsed, texts, fields)
  for unit in entry.units {
    if let Ok(winner) = dropped.get(unit.name) {
      let file = parsed[unit.name]
      let outcome = parser.parse_checked(model.Source(id: file.source.id, name: unit.name, text: texts.get(winner) ?? ""), global_env:)
      parsed[unit.name] = outcome.parsed
      entry_checks[unit.name] = outcome.entry
    }
  }
  let project = exports.Project(parsed, whole: true, esm_packages:, manifests:)
  let defaults = exports.default_diagnostics(project)
  let named = exports.named_diagnostics(project)
  let typeonly = exports.type_only_diagnostics(project)
  let computed = exports.computed_property_diagnostics(project)
  let casing = exports.typings_casing_diagnostics(project)
  let importtypes = exports.import_type_diagnostics(project)
  let rows: List[Row] = collect {
    for unit in entry.units {
      if unit.name in unreadable { yield Row(name: unit.name, code: "unreadable", start: 0, output: null) }
      continue unless unit.name in parsed
      let file = parsed[unit.name]
      if unit.name in dropped and unit.kind == "declaration" {
        yield Row(name: unit.name, code: "", start: 0, output: null)
      } else if !file.diagnostics.is_empty() {
        yield Row(name: unit.name, code: file.diagnostics[0].code, start: file.diagnostics[0].span.start, output: null, message: file.diagnostics[0].message)
      } else if unit.kind == "declaration" {
        yield Row(name: unit.name, code: "", start: 0, output: null)
      } else if let Ok(output) = printer.emit(file, false, exports.proven_bindings(project, file)) {
        var code = ""
        var start = 0
        var message = ""
        if !file.checks.is_empty() {
          code = file.checks[0].code
          start = file.checks[0].span.start
          message = file.checks[0].message
        }
        for item in defaults {
          continue unless item.unit == unit.name
          if code == "" or item.start < start {
            code = item.code
            start = item.start
            message = item.message
          }
        }
        for item in named {
          continue unless item.unit == unit.name
          continue when item.code == "TS2305" and !file.checks.is_empty() and file.checks[0].code in ["TS1453", "TS1454"]
          if code == "" or item.start < start {
            code = item.code
            start = item.start
            message = item.message
          }
        }
        for item in typeonly {
          continue unless item.unit == unit.name
          if code == "" or item.start < start {
            code = item.code
            start = item.start
            message = item.message
          }
        }
        for item in computed {
          continue unless item.unit == unit.name
          if code == "" or item.start < start {
            code = item.code
            start = item.start
            message = item.message
          }
        }
        for group in [casing, importtypes] {
          for item in group {
            continue unless item.unit == unit.name
            if code == "" or item.start < start {
              code = item.code
              start = item.start
              message = item.message
            }
          }
        }
        for item in entry_checks.get(unit.name) ?? [] {
          let chosen = code.byte_len() == 6 and code.starts_with("TS1")
          if code == "" or (item.span.start < start and !chosen) {
            code = item.code
            start = item.span.start
            message = item.message
          }
        }
        for item in decorators.member_decorators(file) {
          let grammar = item.code.byte_len() == 6 and item.code.starts_with("TS1")
          let chosen = code.byte_len() == 6 and code.starts_with("TS1")
          if code == "" or item.span.start < start or (grammar and !chosen) {
            code = item.code
            start = item.span.start
            message = item.message
          }
        }
        yield Row(name: unit.name, code:, start:, output: output.code, message:)
      } else if !file.checks.is_empty() {
        yield Row(name: unit.name, code: file.checks[0].code, start: file.checks[0].span.start, output: null, message: file.checks[0].message)
      } else {
        yield Row(name: unit.name, code: "unprinted", start: 0, output: null)
      }
    }
  }
  print (json.encode({id: entry.id, units: rows})?)
}
