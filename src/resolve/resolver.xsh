##! Bounded in-memory bundler resolution.
## Resolution outcome.
export enum ResolutionStatus { Found, Missing, Unsupported }

## Active import or require conditions, optionally including TypeScript types.
export enum ResolutionMode { Import, Require, TypesImport, TypesRequire }

const boolean_options = ["strict", "noEmit", "skipLibCheck", "declaration", "noUncheckedIndexedAccess", "noImplicitAny", "esModuleInterop", "allowSyntheticDefaultImports", "alwaysStrict", "downlevelIteration"]
const config_targets = ["es5", "es6", "es2015", "es2016", "es2017", "es2018", "es2019", "es2020", "es2021", "es2022", "es2023", "es2024", "es2025", "es2026", "esnext"]
const config_modules = ["commonjs", "es6", "es2015", "es2020", "es2022", "esnext", "node16", "nodenext", "preserve"]
const config_resolutions = ["bundler", "node", "node10", "node16", "nodenext"]

## Resolved path and ordered candidate probes.
export type Resolution = {name: Str, trace: List[Str], status: ResolutionStatus}

## A validated project configuration: whether bare specifiers resolve in bundler mode, and the explicit root files.
export type ProjectSettings = {bundler: Bool, roots: List[Str], no_implicit_any: Bool = true}

type Target = {name: Str, status: ResolutionStatus}

enum ManifestSection { None, Imports, Exports }

type Span = {start: Int, end: Int}

pure blank(count: Int) -> Str {
  var gap = ""
  for _ in range(count) { gap += " " }
  gap
}

# Comments and trailing commas become spaces, so offsets in the result are offsets in the text.
pure jsonc(text: Str) -> Str {
  var out = ""
  var i = 0
  var start = 0
  var quoted = false
  var escaped = false
  let limit = text.byte_len()
  while i < limit {
    let b = text.byte_at(i) ?? -1
    if quoted {
      if escaped { escaped = false } else if b == 92 { escaped = true } else if b == 34 { quoted = false }
      i += 1
    } else if b == 34 {
      quoted = true
      i += 1
    } else if b == 47 {
      let next = text.byte_at(i + 1) ?? -1
      if next == 47 {
        out += text.byte_slice(start, i - start)
        let from = i
        i += 2
        while i < limit and (text.byte_at(i) ?? -1) != 13 and (text.byte_at(i) ?? -1) != 10 { i += 1 }
        out += blank(i - from)
        start = i
      } else if next == 42 {
        out += text.byte_slice(start, i - start)
        let from = i
        i += 2
        while i < limit and ! ((text.byte_at(i) ?? -1) == 42 and (text.byte_at(i + 1) ?? -1) == 47) { i += 1 }

        return "" when i >= limit
        i += 2
        out += blank(i - from)
        start = i
      } else {
        i += 1
      }
    } else {
      i += 1
    }
  }

  out += text.byte_slice(start, limit - start)
  var normalized = ""
  i = 0
  start = 0
  let total = out.byte_len()
  while i < total {
    let b = out.byte_at(i) ?? -1
    if b == 34 {
      i = string_end(out, i)
    } else if b == 44 {
      let following = out.byte_at(skip_space(out, i + 1)) ?? -1
      if following == 125 or following == 93 {
        normalized += out.byte_slice(start, i - start) + " "
        i += 1
        start = i
      } else {
        i += 1
      }
    } else {
      i += 1
    }
  }

  normalized += out.byte_slice(start, total - start)
  normalized
}

pure skip_space(text: Str, start: Int) -> Int {
  var i = start
  let limit = text.byte_len()
  while i < limit {
    let b = text.byte_at(i) ?? -1
    break unless b == 32 or b == 9 or b == 13 or b == 10
    i += 1
  }
  i
}

pure string_end(text: Str, start: Int) -> Int {
  var i = start + 1
  var escaped = false
  let limit = text.byte_len()
  while i < limit {
    let b = text.byte_at(i) ?? -1
    if escaped { escaped = false } else if b == 92 { escaped = true } else if b == 34 { return i + 1 }
    i += 1
  }

  limit
}

pure value_end(text: Str, start: Int) -> Int {
  let first = text.byte_at(start) ?? -1
  return string_end(text, start) when first == 34
  let limit = text.byte_len()
  if first == 123 or first == 91 {
    var depth = 1
    var i = start + 1
    while i < limit and depth > 0 {
      let b = text.byte_at(i) ?? -1
      if b == 34 {
        i = string_end(text, i)
        continue
      }

      if b == 123 or b == 91 { depth += 1 }
      if b == 125 or b == 93 { depth -= 1 }
      i += 1
    }

    return i
  }

  var i = start
  while i < limit {
    let b = text.byte_at(i) ?? -1
    break when b == 44 or b == 125 or b == 93 or b == 32 or b == 9 or b == 13 or b == 10
    i += 1
  }
  i
}

pure field(text: Str, object: Span, key: Str) -> Span {
  return Span(start: 0, end: 0) unless (text.byte_at(object.start) ?? -1) == 123
  var i = skip_space(text, object.start + 1)
  var found = Span(start: 0, end: 0)
  while i < object.end and (text.byte_at(i) ?? -1) == 34 {
    let end = string_end(text, i)
    let raw = text.byte_slice(i, end - i)
    let colon = skip_space(text, end)
    let start = skip_space(text, colon + 1)
    let value_end_at = value_end(text, start)
    if let Ok(decoded) = json.decode(raw) {
      if let Ok(name) = decoded.require(Str) {
        if name == key {
          return Span(start: 0, end: 0) when found.end != 0
          found = Span(start:, end: value_end_at)
        }
      }
    }

    i = skip_space(text, value_end_at)
    break unless (text.byte_at(i) ?? -1) == 44
    i = skip_space(text, i + 1)
  }

  found
}

pure unique_fields(text: Str, object: Span) -> Bool {
  var seen: Set[Str] = set.empty()
  var i = skip_space(text, object.start + 1)
  while i < object.end and (text.byte_at(i) ?? -1) == 34 {
    let end = string_end(text, i)
    guard let value = json.decode(text.byte_slice(i, end - i)) else { return false }
    guard let name = value.require(Str) else { return false }
    return false when name in seen
    seen = seen.add(name)
    let start = skip_space(text, skip_space(text, end) + 1)
    i = skip_space(text, value_end(text, start))
    break unless (text.byte_at(i) ?? -1) == 44
    i = skip_space(text, i + 1)
  }

  true
}

## Validate a project configuration: moduleResolution bundler and optional noLib, target, lib, strict and noImplicitAny; null when its shape or options are unsupported.
export pure project_settings(text: Str) -> ProjectSettings? {
  let normalized = jsonc(text)
  guard let value = json.decode(normalized) else { return null }
  guard let fields = value.require(Map[Any]) else { return null }
  let root = Span(start: skip_space(normalized, 0), end: normalized.byte_len())
  return null unless unique_fields(normalized, root)
  for key in fields.keys() {
    return null unless key in ["compilerOptions", "files"]
  }
  guard let options = (fields.get("compilerOptions") ?? null).require(Map[Any]) else { return null }
  let option_span = field(normalized, root, "compilerOptions")
  return null unless unique_fields(normalized, option_span)
  for key in options.keys() {
    return null unless key in ["moduleResolution", "noLib", "target", "lib", "strict", "noImplicitAny"]
  }
  if "noLib" in options {
    guard let _ = (options.get("noLib") ?? null).require(Bool) else { return null }
  }
  if "target" in options {
    guard let _ = (options.get("target") ?? null).require(Str) else { return null }
  }
  if "lib" in options {
    guard let _ = (options.get("lib") ?? null).require(List[Str]) else { return null }
  }
  # tsc 7.1.2 enables noImplicitAny by default; strict sets it unless noImplicitAny names it directly.
  var no_implicit_any = true
  if "strict" in options {
    guard let strict_value = (options.get("strict") ?? null).require(Bool) else { return null }
    no_implicit_any = strict_value
  }
  if "noImplicitAny" in options {
    guard let implicit_value = (options.get("noImplicitAny") ?? null).require(Bool) else { return null }
    no_implicit_any = implicit_value
  }
  var bundler = false
  if "moduleResolution" in options {
    guard let resolution = (options.get("moduleResolution") ?? null).require(Str) else { return null }
    return null unless resolution == "bundler"
    bundler = true
  }
  var roots = []
  if "files" in fields {
    guard let files = (fields.get("files") ?? null).require(List[Str]) else { return null }
    return null when files.is_empty()
    roots = files
  }
  ProjectSettings(bundler:, roots:, no_implicit_any:)
}

## A configuration option TypeScript 7 has removed, with the byte range its diagnostic marks.
export type OptionDiagnostic = {code: Str, message: Str, start: Int, end: Int}

type Entry = {name: Str, key: Span, value: Span}

pure members(text: Str, object: Span) -> List[Entry] {
  var found: List[Entry] = []
  return found unless (text.byte_at(object.start) ?? -1) == 123
  var i = skip_space(text, object.start + 1)
  while i < object.end and (text.byte_at(i) ?? -1) == 34 {
    let end = string_end(text, i)
    let colon = skip_space(text, end)
    let start = skip_space(text, colon + 1)
    let value_end_at = value_end(text, start)
    if let Ok(decoded) = json.decode(text.byte_slice(i, end - i)) {
      if let Ok(name) = decoded.require(Str) { found += [Entry(name:, key: Span(start: i, end:), value: Span(start:, end: value_end_at))] }
    }

    i = skip_space(text, value_end_at)
    break unless (text.byte_at(i) ?? -1) == 44
    i = skip_space(text, i + 1)
  }

  found
}

pure removed_message(option: Str, value: Str) -> Str {
  return f"Option '{option}' has been removed. Please remove it from your configuration." when value == ""
  f"Option '{option}={value}' has been removed. Please remove it from your configuration."
}

# The value a removed setting is reported with, an empty string when the option is removed whatever its value, and null when the setting remains valid.
pure removed_setting(option: Str, value: Any) -> Str? {
  return "" when option in ["downlevelIteration", "outFile", "baseUrl"]
  if option in ["alwaysStrict", "esModuleInterop", "allowSyntheticDefaultImports"] {
    guard let flag = value.require(Bool) else { return null }
    return if flag { null } else { "false" }
  }
  guard let choice = value.require(Str) else { return null }
  let lowered = choice.lower()
  return "ES5" when option == "target" and lowered == "es5"
  return "node10" when option == "moduleResolution" and lowered in ["node", "node10"]
  null
}

# The paths entry tsc 7.1.2 suggests for a removed baseUrl: its directory below the configuration, one segment at a time. Absolute directories, parent segments, repeated or empty segments, backslashes and any other spelling are not reproduced.
pure paths_suggestion(directory: Str) -> Str? {
  var trimmed = directory
  trimmed = trimmed.byte_slice(2, trimmed.byte_len() - 2) when trimmed.starts_with("./")
  trimmed = trimmed.byte_slice(0, trimmed.byte_len() - 1) when trimmed.ends_with("/") and trimmed != "/"
  return "./*" when trimmed in ["", "."]
  return null unless rx"^[A-Za-z0-9_-]+(/[A-Za-z0-9_-]+)*$".matches(trimmed)
  f"./{trimmed}/*"
}

pure known_value(option: Str, value: Any) -> Bool {
  return value.require(Bool) is Ok(_) when option in boolean_options
  return value.require(Str) is Ok(_) when option == "outFile"
  if option == "baseUrl" {
    guard let directory = value.require(Str) else { return false }
    return paths_suggestion(directory) != null
  }
  guard let choice = value.require(Str) else { return false }
  let lowered = choice.lower()
  return lowered in config_targets when option == "target"
  return lowered in config_modules when option == "module"
  option == "moduleResolution" and lowered in config_resolutions
}

pure chosen(options: Map[Any], option: Str) -> Str {
  guard let value = (options.get(option) ?? null).require(Str) else { return "" }
  value.lower()
}

# tsc adds TS5095, TS5109 or TS5110 where a Node16 or NodeNext resolution and its module disagree. Those are not reproduced.
pure consistent(options: Map[Any]) -> Bool {
  let module = chosen(options, "module")
  let resolution = chosen(options, "moduleResolution")
  return module in ["node16", "nodenext"] when resolution in ["node16", "nodenext"]
  !(module in ["node16", "nodenext"] and resolution == "bundler")
}

## The removed options TypeScript 7.1 reports at the configuration, in source order. Null when the text is not a configuration this reads in full: an option or top-level field outside the table below, a value outside what the table lists for an option, a `baseUrl` that is not `.` or a plain relative directory, an `extends`, duplicate option names, module and resolution settings that disagree, and the removed module kinds and classic resolution, where tsc adds TS5095. The table is the boolean options strict, noEmit, skipLibCheck, declaration, noUncheckedIndexedAccess, noImplicitAny, the removed boolean options, outFile, and target, module and moduleResolution within the values tsc 7.1.2 accepts; the top-level compileOnSave, files, include and exclude. File lists are not evaluated.
export pure removed_options(text: Str) -> List[OptionDiagnostic]? {
  let normalized = jsonc(text)
  guard let value = json.decode(normalized) else { return null }
  guard let fields = value.require(Map[Any]) else { return null }
  let root = Span(start: skip_space(normalized, 0), end: normalized.byte_len())
  return null unless unique_fields(normalized, root)
  for name in fields.keys() {
    return null when name not in ["compilerOptions", "compileOnSave", "files", "include", "exclude"]
  }
  if "compileOnSave" in fields {
    return null unless (fields.get("compileOnSave") ?? null).require(Bool) is Ok(_)
  }
  for list in ["files", "include", "exclude"] {
    continue unless list in fields
    guard let names = (fields.get(list) ?? null).require(List[Str]) else { return null }
    return null when list == "files" and names.is_empty()
  }
  var found: List[OptionDiagnostic] = []
  let section = fields.get("compilerOptions") ?? null
  return found when section == null
  guard let options = section.require(Map[Any]) else { return null }
  let option_span = field(normalized, root, "compilerOptions")
  return null unless unique_fields(normalized, option_span)
  return null unless consistent(options)
  for entry in members(normalized, option_span) {
    return null unless entry.name in boolean_options or entry.name in ["outFile", "baseUrl", "target", "module", "moduleResolution"]
    let given = options.get(entry.name) ?? null
    return null unless known_value(entry.name, given)
    guard let setting = removed_setting(entry.name, given) else { continue }
    let range = if setting == "" { entry.key } else { entry.value }
    var message = removed_message(entry.name, setting)
    if entry.name == "baseUrl" {
      let directory = given.require(Str) ?? ""
      message += f"\n  Use '\"paths\": {{\"*\": [\"{paths_suggestion(directory) ?? ""}\"]}}' instead."
    }
    found += [OptionDiagnostic(code: if setting == "" { "TS5102" } else { "TS5108" }, message:, ...range)]
  }

  found
}

## The file lists a configuration spells. A list is null when the configuration omits it.
export type FileLists = {files: List[Str]?, include: List[Str]?, exclude: List[Str]?}

## The file lists of a configuration, all absent when it is not valid JSON with comments.
export pure file_lists(text: Str) -> FileLists {
  guard let value = json.decode(jsonc(text)) else { return FileLists(files: null, include: null, exclude: null) }
  guard let fields = value.require(Map[Any]) else { return FileLists(files: null, include: null, exclude: null) }
  FileLists(files: listed(fields, "files"), include: listed(fields, "include"), exclude: listed(fields, "exclude"))
}

pure listed(fields: Map[Any], key: Str) -> List[Str]? {
  guard let names = (fields.get(key) ?? null).require(List[Str]) else { return null }
  names
}

## Whether an include or exclude pattern uses only plain segments, `*` inside a segment and whole `**` segments, within the project.
export pure evaluable_pattern(pattern: Str) -> Bool {
  return false when pattern == "" or pattern.starts_with("/") or !rx"^[A-Za-z0-9_.*/-]+$".matches(pattern)
  for segment in pattern.split("/") {
    return false when segment in ["", ".", ".."] or ("**" in segment and segment != "**")
  }
  true
}

## The glob that a pattern expands to: a last segment with no wildcard and no dot names a directory and takes every file below it.
export pure expanded_pattern(pattern: Str) -> Str {
  let last = pattern.split("/")[-1]
  if "*" in last or "." in last { pattern } else { pattern + "/**/*" }
}

## Return explicit root names for a supported noLib configuration.
export pure project_roots(text: Str) -> List[Str]? {
  guard let config = project_settings(text) else { return null }
  config.roots
}

## The compiler options that choose standard library files.
export type LibraryOptions = {target: Str, lib: List[Str], no_lib: Bool}

## The library options of a configuration, null when it is not valid JSON with comments or one of these options has the wrong type. Absent options take their defaults: no target (""), an empty lib list and no_lib false. Other options and top-level fields are passed over; this reader selects libraries and does not validate a configuration.
export pure library_options(text: Str) -> LibraryOptions? {
  guard let value = json.decode(jsonc(text)) else { return null }
  guard let fields = value.require(Map[Any]) else { return null }
  var options: Map[Any] = {}
  if "compilerOptions" in fields {
    guard let declared = (fields.get("compilerOptions") ?? null).require(Map[Any]) else { return null }
    options = declared
  }
  var script_target = ""
  if "target" in options {
    guard let name = (options.get("target") ?? null).require(Str) else { return null }
    script_target = name
  }
  var lib = []
  if "lib" in options {
    guard let names = (options.get("lib") ?? null).require(List[Str]) else { return null }
    lib = names
  }
  var no_lib = false
  if "noLib" in options {
    guard let flag = (options.get("noLib") ?? null).require(Bool) else { return null }
    no_lib = flag
  }
  LibraryOptions(target: script_target, lib:, no_lib:)
}

pure target(text: Str, section: Str, key: Str, mode: ResolutionMode, skipped: Set[Str]) -> Target {
  if section == "imports" {
    return Target("", Unsupported) when key == "#" or key.starts_with("#/") or "*" in key or "%" in key or ! safe(key)
  }
  let normalized = jsonc(text)
  guard let value = json.decode(normalized) else { return Target("", Unsupported) }
  guard let fields = value.require(Map[Any]) else { return Target("", Unsupported) }
  return Target("", Missing) when section not in fields
  let root = Span(start: skip_space(normalized, 0), end: normalized.byte_len())
  let section_span = field(normalized, root, section)
  return Target("", Unsupported) when section_span.end == 0
  let section_code = normalized.byte_at(section_span.start) ?? -1
  if section == "exports" and (section_code == 34 or section_code == 91) {
    return Target("", Missing) unless key == "."
    return select_target(normalized, section_span, mode, skipped, "", false)
  }
  guard let entries = (fields.get(section) ?? null).require(Map[Any]) else { return Target("", Unsupported) }
  if section == "exports" {
    var conditions = false
    var subpaths = false
    for name in entries.keys() {
      if name.starts_with(".") { subpaths = true } else { conditions = true }
    }
    return Target("", Unsupported) when conditions and subpaths
    if conditions {
      return Target("", Missing) unless key == "."
      return select_target(normalized, section_span, mode, skipped, "", false)
    }
  }
  return pattern_target(normalized, section_span, entries, key, mode, skipped) when key not in entries
  select_target(normalized, field(normalized, section_span, key), mode, skipped, "", false)
}

pure pattern_target(text: Str, section: Span, entries: Map[Any], key: Str, mode: ResolutionMode, skipped: Set[Str]) -> Target {
  return Target("", Unsupported) unless unique_fields(text, section)
  var best = ""
  var best_prefix = 0
  var matched = ""
  for pattern in entries.keys() {
    let parts = pattern.split("*")
    continue unless parts.len() == 2 and (pattern.starts_with("./") or pattern.starts_with("#"))
    let prefix = parts[0]
    let suffix = parts[1]
    continue unless key.starts_with(prefix) and key.ends_with(suffix)
    continue when key.byte_len() < prefix.byte_len() + suffix.byte_len() + 1
    if best == "" or prefix.byte_len() > best_prefix or (prefix.byte_len() == best_prefix and pattern.byte_len() > best.byte_len()) {
      best = pattern
      best_prefix = prefix.byte_len()
      matched = key.byte_slice(prefix.byte_len(), key.byte_len() - prefix.byte_len() - suffix.byte_len())
    }
  }
  return Target("", Missing) when best == ""
  select_target(text, field(text, section, best), mode, skipped, matched, true)
}

pure select_target(normalized: Str, entry_span: Span, mode: ResolutionMode, skipped: Set[Str], matched: Str, pattern: Bool) -> Target {
  return Target("", Unsupported) when entry_span.end == 0
  let first_code = normalized.byte_at(entry_span.start) ?? -1
  if first_code == 34 {
    guard let value = json.decode(normalized.byte_slice(entry_span.start, entry_span.end - entry_span.start)) else {
      return Target("", Unsupported)
    }
    guard let raw = value.require(Str) else { return Target("", Unsupported) }
    let selected = if pattern { raw.replace("*", with: matched) } else { raw }
    return Target("", Missing) when selected in skipped
    return Target(selected, Found)
  }
  if first_code == 91 {
    var i = skip_space(normalized, entry_span.start + 1)
    return Target("", Unsupported) when (normalized.byte_at(i) ?? -1) == 93
    while i < entry_span.end and (normalized.byte_at(i) ?? -1) != 93 {
      let end = value_end(normalized, i)
      let result = select_target(normalized, Span(start: i, end:), mode, skipped, matched, pattern)
      return result unless result.status == Missing
      i = skip_space(normalized, end)
      break unless (normalized.byte_at(i) ?? -1) == 44
      i = skip_space(normalized, i + 1)
    }
    return Target("", Missing)
  }
  return Target("", Unsupported) unless first_code == 123
  return Target("", Unsupported) unless unique_fields(normalized, entry_span)
  var i = skip_space(normalized, entry_span.start + 1)
  while i < entry_span.end and (normalized.byte_at(i) ?? -1) == 34 {
    let end = string_end(normalized, i)
    let raw_key = normalized.byte_slice(i, end - i)
    let start = skip_space(normalized, skip_space(normalized, end) + 1)
    let end_value = value_end(normalized, start)
    guard let key_value = json.decode(raw_key) else { return Target("", Unsupported) }
    guard let condition = key_value.require(Str) else { return Target("", Unsupported) }
    let import_mode = mode == .Import or mode == .TypesImport
    let types_mode = mode == .TypesImport or mode == .TypesRequire
    if condition == "default" or (condition == "import" and import_mode) or (condition == "require" and ! import_mode) or (condition == "types" and types_mode) {
      let result = select_target(normalized, Span(start:, end: end_value), mode, skipped, matched, pattern)
      return result unless result.status == Missing
    }

    i = skip_space(normalized, end_value)
    break unless (normalized.byte_at(i) ?? -1) == 44
    i = skip_space(normalized, i + 1)
  }

  Target("", Missing)
}

pure safe(path: Str) -> Bool {
  return false when path == ""
  return false when "\\" in path
  for part in path.split("/") {
    return false when part == "" or part == "." or part == ".." or part == "node_modules"
  }

  true
}

type PackageRequest = {prefix: Str, key: Str}

pure package_request(specifier: Str) -> PackageRequest {
  let invalid = PackageRequest(prefix: "", key: "")
  return invalid unless safe(specifier)
  return invalid when "*" in specifier or "%" in specifier
  let parts = specifier.split("/")
  var count = 1
  if parts[0].starts_with("@") {
    return invalid when parts[0] == "@" or parts.len() < 2
    count = 2
  }
  var name = parts[0]
  if count == 2 { name += f"/{parts[1]}" }
  var key = "."
  var i = count
  while i < parts.len() {
    key += f"/{parts[i]}"
    i += 1
  }
  PackageRequest(prefix: f"node_modules/{name}/", key:)
}

pure safe_importer(importer: Str) -> Bool {
  return false when importer == "" or "\\" in importer
  let parts = importer.split("/")
  for i in range(parts.len()) {
    let part = parts[i]
    return false when part == "" or part == "." or part == ".."
    if part == "node_modules" {
      return false when i + 2 >= parts.len()
      let package = parts[i + 1]
      return false when package in ["", ".", "..", "node_modules"]
      if package.starts_with("@") {
        return false when package == "@" or i + 3 >= parts.len()
        let name = parts[i + 2]
        return false when name in ["", ".", "..", "node_modules"] or name.starts_with("@")
      }
    }
  }
  true
}

pure scope_manifests(importer: Str) -> List[Str] {
  return [] unless safe_importer(importer)
  let parts = importer.split("/")
  var depth = parts.len() - 1
  collect {
    while depth > 0 {
      yield f"{parts[0..depth].join("/")}/package.json"
      depth -= 1
    }
    yield "package.json"
  }
}

## One relative import in a project-wide resolution pass.
export type Request = {importer: Str, specifier: Str}

pure relative_specifier(specifier: Str) -> Bool {
  specifier == "." or specifier == ".." or specifier.starts_with("./") or specifier.starts_with("../")
}

pure relative_candidate(importer: Str, specifier: Str, mode: ResolutionMode) -> Str {
  return "" unless safe_importer(importer)
  return "" unless relative_specifier(specifier)
  let types = mode == .TypesImport or mode == .TypesRequire
  let parts = importer.split("/")
  var segments = []
  var i = 0
  while i + 1 < parts.len() {
    segments += [parts[i]]
    i += 1
  }

  if specifier.starts_with("./") {
    let relative = specifier[2..]
    if types and relative == "" { return if segments.is_empty() { "." } else { segments.join("/") } }
    return "" unless safe(relative)
    if types {
      let components = relative.split("/")
      let base = components[-1]
      return "" when "." in base and ! explicit_types_extension(base)
      segments += components
      return segments.join("/")
    }
    var name = relative
    if name.ends_with(".js") { name = name.byte_slice(0, name.byte_len() - 3) }
    return "" unless safe(name)
    segments += name.split("/")
    return segments.join("/") + ".ts"
  }
  return "" unless types
  var rest = specifier
  while rest == ".." or rest.starts_with("../") or rest == "." or rest.starts_with("./") {
    if rest == "." or rest.starts_with("./") {
      rest = if rest == "." { "" } else { rest[2..] }
      continue
    }
    return "" when segments.is_empty()
    segments = segments[..segments.len() - 1]
    rest = if rest == ".." { "" } else { rest[3..] }
  }
  if rest != "" {
    return "" unless safe(rest)
    segments += rest.split("/")
  }
  let joined = segments.join("/")
  let base = if joined == "" { "" } else { segments[-1] }
  return "" when joined != "" and "." in base and ! explicit_types_extension(base)
  return "." when joined == ""
  joined
}

# Written extensions a typed import resolves: JavaScript spellings map to their typing files, and explicit TypeScript spellings resolve to themselves or their declaration file.
pure explicit_types_extension(base: Str) -> Bool {
  if base.ends_with(".js") or base.ends_with(".mjs") or base.ends_with(".cjs") { return true }
  if base.ends_with(".d.ts") or base.ends_with(".d.mts") or base.ends_with(".d.cts") { return false }
  base.ends_with(".ts") or base.ends_with(".tsx") or base.ends_with(".mts") or base.ends_with(".cts")
}

enum ProbePass { Combined, Types, JavaScript }

pure target_candidates(candidate: Str, mode: ResolutionMode, pass: ProbePass) -> List[Str] {
  return [candidate] unless mode == .TypesImport or mode == .TypesRequire
  var typed = []
  var javascript = []
  var extension = ""
  if candidate.ends_with(".d.mts") {
    extension = ".d.mts"
    typed = [".d.mts"]
    javascript = [".mjs"]
  } else if candidate.ends_with(".d.cts") {
    extension = ".d.cts"
    typed = [".d.cts"]
    javascript = [".cjs"]
  } else if candidate.ends_with(".d.ts") {
    extension = ".d.ts"
    typed = [".d.ts"]
    javascript = [".js", ".jsx"]
  } else if candidate.ends_with(".mjs") {
    extension = ".mjs"
    typed = [".mts", ".d.mts"]
    javascript = [".mjs"]
  } else if candidate.ends_with(".cjs") {
    extension = ".cjs"
    typed = [".cts", ".d.cts"]
    javascript = [".cjs"]
  } else if candidate.ends_with(".js") {
    extension = ".js"
    typed = [".ts", ".tsx", ".d.ts"]
    javascript = [".js", ".jsx"]
  } else if candidate.ends_with(".ts") {
    extension = ".ts"
    typed = [".ts", ".tsx", ".d.ts"]
    javascript = [".js", ".jsx"]
  } else if candidate.ends_with(".tsx") {
    extension = ".tsx"
    typed = [".tsx", ".ts", ".d.ts"]
    javascript = [".js", ".jsx"]
  } else if candidate.ends_with(".mts") {
    extension = ".mts"
    typed = [".mts", ".d.mts"]
    javascript = [".mjs"]
  } else if candidate.ends_with(".cts") {
    extension = ".cts"
    typed = [".cts", ".d.cts"]
    javascript = [".cjs"]
  } else {
    return [] when pass == .JavaScript
    return [candidate]
  }
  let stem = candidate.byte_slice(0, candidate.byte_len() - extension.byte_len())
  let suffixes = if pass == .Types { typed } else if pass == .JavaScript { javascript } else { typed + javascript }
  collect { for suffix in suffixes { yield f"{stem}{suffix}" } }
}

pure relative_candidates(candidate: Str, mode: ResolutionMode) -> List[Str] {
  return [candidate] unless mode == .TypesImport or mode == .TypesRequire
  if candidate == "." {
    return ["index.ts", "index.tsx", "index.d.ts", "index.js", "index.jsx", "src/index.ts"]
  }
  let parts = candidate.split("/")
  let base = parts[-1]
  let explicit = "." in base
  let path = if explicit { candidate } else { f"{candidate}.js" }
  let files = target_candidates(path, mode, .Combined)
  return files when explicit
  files + target_candidates(f"{candidate}/index.js", mode, .Combined)
}

## File contents and ordered filesystem probes for a single project snapshot.
export type Snapshot = {files: Map[Str], probes: List[Str]}

## Forget exact changed paths before extending a snapshot with fresh filesystem reads.
export pure invalidate(snapshot: Snapshot, paths: List[Str]) -> Snapshot {
  var files = snapshot.files
  var invalid: Set[Str] = set.empty()
  for path in paths {
    invalid = invalid.add(path)
    files = files.remove(path)
  }
  let probes = [path for path in snapshot.probes if path not in invalid]
  Snapshot(files:, probes:)
}

## Probe each supported path at most once, including misses. Never reuse misses across snapshots.
export proc siblings(root: Path, requests: List[Request], mode: ResolutionMode = .Import) [fs, error] -> Result[Snapshot, Error] {
  extend(root, requests, Snapshot({}, []), mode:)?
}

## Extend a snapshot without re-reading previously probed paths.
export proc extend(root: Path, requests: List[Request], snapshot: Snapshot, mode: ResolutionMode = .Import) [fs, error] -> Result[Snapshot, Error] {
  var files = snapshot.files
  var seen: Set[Str] = set.empty()
  for probe in snapshot.probes { seen = seen.add(probe) }
  let rooted = fs.open_root(root)?
  defer rooted.close()
  let probes = collect {
    for request in requests {
      var candidate = relative_candidate(request.importer, request.specifier, mode)
      var section: ManifestSection = .None
      var key = ""
      var prefix = ""
      if request.specifier.starts_with("#") {
        section = .Imports
        key = request.specifier
        for scope in scope_manifests(request.importer) {
          if scope not in seen {
            seen = seen.add(scope)
            yield scope
            let relative = fp"{scope}".require(RelPath)?
            if rooted.exists(relative, follow_symlinks: false) {
              let contents = rooted.read_regular(relative, max_bytes: 16777216)?
              files[scope] = contents.data as Str
            }
          }
          if scope in files {
            candidate = scope
            prefix = scope.byte_slice(0, scope.byte_len() - 12)
            break
          }
        }
      } else if ! request.specifier.starts_with(".") {
        let package = package_request(request.specifier)
        if package.prefix != "" {
          prefix = package.prefix
          candidate = f"{prefix}package.json"
          section = .Exports
          key = package.key
        }
      }

      continue when candidate == "" or (section == .None and candidate.ends_with(".d.ts"))
      if section == .None {
        for path in relative_candidates(candidate, mode) {
          if path not in seen {
            seen = seen.add(path)
            yield path
            let relative = fp"{path}".require(RelPath)?
            if rooted.exists(relative, follow_symlinks: false) {
              let contents = rooted.read_regular(relative, max_bytes: 16777216)?
              files[path] = contents.data as Str
            }
          }
          break when path in files
        }
        continue
      }
      if candidate not in seen {
        seen = seen.add(candidate)
        yield candidate
        let relative = fp"{candidate}".require(RelPath)?
        if rooted.exists(relative, follow_symlinks: false) {
          let contents = rooted.read_regular(relative, max_bytes: 16777216)?
          files[candidate] = contents.data as Str
        }
      }

      if section != .None and candidate in files {
        let section_name = if section == .Imports { "imports" } else { "exports" }
        let typed = mode == .TypesImport or mode == .TypesRequire
        let passes: List[ProbePass] = if section == .Exports and typed { [.Types, .JavaScript] } else { [.Combined] }
        var done = false
        for pass in passes {
          var skipped: Set[Str] = set.empty()
          while ! done {
            let selected = target(files.get(candidate) ?? "", section_name, key, mode, skipped)
            break when selected.status == Missing
            if selected.status != Found or ! selected.name.starts_with("./") {
              done = true
              break
            }
            let name = selected.name[2..]
            if ! safe(name) or "%" in name or "*" in name {
              done = true
              break
            }
            for path in target_candidates(f"{prefix}{name}", mode, pass) {
              if path not in seen {
                seen = seen.add(path)
                yield path
                let relative = fp"{path}".require(RelPath)?
                if rooted.exists(relative, follow_symlinks: false) {
                  let contents = rooted.read_regular(relative, max_bytes: 16777216)?
                  files[path] = contents.data as Str
                }
              }
              if path in files {
                done = true
                break
              }
            }
            done = true unless typed
            skipped = skipped.add(selected.name)
          }
          break when done
        }
      }
    }
  }
  Snapshot(files:, probes: snapshot.probes + probes)
}

## Probe all relative imports while keeping the full file map in one call.
export pure resolve_relatives(files: Map[Str], requests: List[Request], mode: ResolutionMode = .Import) -> List[Resolution] {
  let configured = project_settings(files.get("tsconfig.json") ?? "") != null
  collect {
    for request in requests {
      let candidate = relative_candidate(request.importer, request.specifier, mode)
      if ! configured or candidate == "" {
        yield Resolution("", [], Unsupported)
      } else {
        var name = ""
        let trace = collect {
          for path in relative_candidates(candidate, mode) {
            yield path
            if path in files {
              name = path
              break
            }
          }
        }
        let status: ResolutionStatus = if name == "" { .Missing } else { .Found }
        yield Resolution(name:, trace:, status:)
      }
    }
  }
}

## Resolve the supported bundler subset; empty name indicates failure. A relative type import with no extension resolves to its directory's index.ts when no file matches, and the project root directory reads a root index.ts or the check-project module src/index.ts.
export pure resolve(files: Map[Str], importer: Str, specifier: Str, mode: ResolutionMode = .Import) -> Resolution {
  resolve_configured(project_settings(files.get("tsconfig.json") ?? ""), files, importer, specifier, mode)
}

## Resolve against a validated project configuration; a null configuration is unsupported. Same result as resolve, which reads the configuration from files.
export pure resolve_configured(settings: ProjectSettings?, files: Map[Str], importer: Str, specifier: Str, mode: ResolutionMode = .Import) -> Resolution {
  var trace = []
  guard let config = settings else {
    return Resolution(name: "", trace:, status: Unsupported)
  }
  if relative_specifier(specifier) {
    let candidate = relative_candidate(importer, specifier, mode)
    return Resolution(name: "", trace:, status: Unsupported) when candidate == ""
    for path in relative_candidates(candidate, mode) {
      trace += [path]
      return Resolution(name: path, trace:, status: Found) when path in files
    }
    return Resolution(name: "", trace:, status: Missing)
  }
  return Resolution(name: "", trace:, status: Unsupported) when ! config.bundler
  var section = "imports"
  var key = specifier
  var prefix = ""
  if ! specifier.starts_with("#") {
    let package = package_request(specifier)
    return Resolution(name: "", trace:, status: Unsupported) when package.prefix == ""
    prefix = package.prefix
    section = "exports"
    key = package.key
  }
  var manifest = f"{prefix}package.json"
  if section == "imports" {
    let scopes = scope_manifests(importer)
    return Resolution(name: "", trace:, status: Unsupported) when scopes.is_empty()
    manifest = ""
    for scope in scopes {
      trace += [scope]
      if scope in files {
        manifest = scope
        prefix = scope.byte_slice(0, scope.byte_len() - 12)
        break
      }
    }
    return Resolution(name: "", trace:, status: Missing) when manifest == ""
  } else {
    trace += [manifest]
  }
  return Resolution(name: "", trace:, status: Missing) when manifest not in files
  let typed = mode == .TypesImport or mode == .TypesRequire
  let passes: List[ProbePass] = if section == "exports" and typed { [.Types, .JavaScript] } else { [.Combined] }
  for pass in passes {
    var skipped: Set[Str] = set.empty()
    loop {
      let selected = target(files.get(manifest) ?? "", section, key, mode, skipped)
      break when selected.status == Missing
      return Resolution(name: "", trace:, status: selected.status) when selected.status != Found
      return Resolution(name: "", trace:, status: Unsupported) unless selected.name.starts_with("./")
      let relative = selected.name[2..]
      return Resolution(name: "", trace:, status: Unsupported) when ! safe(relative) or "%" in relative or "*" in relative
      for path in target_candidates(f"{prefix}{relative}", mode, pass) {
        if path not in trace { trace += [path] }
        return Resolution(name: path, trace:, status: Found) when path in files
      }
      return Resolution(name: "", trace:, status: Missing) unless typed
      skipped = skipped.add(selected.name)
    }
  }
  Resolution(name: "", trace:, status: Missing)
}
