##! Compare XTS source maps against Microsoft tsc 7.1.2 `--noCheck --sourceMap` for the same inputs.

type MapFile = {version: Int, file: Str, sources: List[Str], names: List[Str], mappings: Str}
type Segment = {at: Int, source: Int, line: Int, column: Int}
type ParsedMap = {lines: List[List[Segment]], problems: List[Str]}
type Positions = {positions: Map[Bool], lines: Map[Bool]}

const usage = "usage: xsh dev/external/sourcemap.xsh -- TSC"
const source_revision = "806c47a641a52d3c086ab6e3023a9f4dc46ded0a"
const worker_files = ["entry.ts", "src/coordinator.ts", "src/gateway.ts", "src/runtime-types.ts", "src/s3.ts", "src/sigv4.ts", "src/telemetry.ts"]
const catalog_files = [
  "entry.ts",
  "search.ts",
  "top-k.ts",
  "minisearch/index.ts",
  "minisearch/MiniSearch.ts",
  "minisearch/SearchableMap/SearchableMap.ts",
  "minisearch/SearchableMap/TreeIterator.ts",
  "minisearch/SearchableMap/fuzzySearch.ts",
  "minisearch/SearchableMap/types.ts",
]
const iife_files = ["a.ts", "b.ts", "index.ts"]
const tinyspy_files = ["src/constants.ts", "src/index.ts", "src/internal.ts", "src/restoreAll.ts", "src/spy.ts", "src/spyOn.ts", "src/utils.ts"]
const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

pure decode(segment: Str) -> List[Int]? {
  var value = 0
  var factor = 1
  var i = 0
  let values = collect {
    while i < segment.byte_len() {
      let byte = segment.byte_at(i) ?? -1
      i += 1
      var digit = 0
      while digit < 64 and alphabet.byte_at(digit) != byte { digit += 1 }
      return null when digit == 64
      value += digit % 32 * factor
      if digit < 32 {
        var signed = value / 2
        if value % 2 == 1 { signed = 0 - signed }
        yield signed
        value = 0
        factor = 1
      } else {
        factor *= 32
      }
    }
  }
  return null when factor != 1
  values
}

pure parse_mappings(text: Str) -> ParsedMap {
  var lines: List[List[Segment]] = []
  var problems = []
  var source = 0
  var line = 0
  var column = 0
  var generated = 0
  for raw in text.split(";") {
    var at = 0
    var segments: List[Segment] = []
    for piece in raw.split(",") {
      continue when piece == ""
      guard let fields = decode(piece) else {
        problems += [f"generated line {generated} has a malformed VLQ segment"]
        continue
      }
      if fields.len() != 4 {
        problems += [f"generated line {generated} segment has {fields.len()} fields"]
        continue
      }
      at += fields[0]
      source += fields[1]
      line += fields[2]
      column += fields[3]
      segments += [Segment(at:, source:, line:, column:)]
    }
    lines += [segments]
    generated += 1
  }
  ParsedMap(lines:, problems:)
}

pure parse_source_map(text: Str) -> Result[MapFile, Str] {
  let keys = json.declared_keys(text) ?? []
  return Err(f"keys {keys.join(",")} differ from version,file,sources,names,mappings") unless keys == ["version", "file", "sources", "names", "mappings"]
  guard let decoded = json.decode(text) else { return Err("map is not a JSON document") }
  guard let map = decoded.require(MapFile) else { return Err("map is not a version-3 record") }
  return Err(f"version is {map.version}, not 3") unless map.version == 3
  return Err("names is not empty") unless map.names.is_empty()
  Ok(map)
}

pure trailer(file: Str) -> Str {
  "//# sourceMappingURL=" + file + ".map"
}

pure emitted_lines(text: Str) -> List[Str] {
  let lines = text.split("\n")
  return lines[0..lines.len() - 1] when !lines.is_empty() and lines[-1].starts_with("//# sourceMappingURL=")
  lines
}

proc source_line_counts(sources: List[Str], root: Path) [fs, error] -> List[Int] {
  collect {
    for name in sources {
      let text = fp"{root}/{name}".read_text()?
      yield text.split("\n").len()
    }
  }
}

pure parse_positions(map: MapFile) -> Positions {
  let parsed = parse_mappings(map.mappings)
  var positions: Map[Bool] = {}
  var lines: Map[Bool] = {}
  for segments in parsed.lines {
    for segment in segments {
      positions[f"{segment.line}:{segment.column}"] = true
      lines[f"{segment.line}"] = true
    }
  }
  Positions(positions:, lines:)
}

pure segment_problems(file: Str, line_text: Str, segment: Segment, source_count: Int, counts: List[Int], tsc: Positions) -> List[Str] {
  return [f"{file}: source index {segment.source} is outside {source_count}"] when segment.source < 0 or segment.source >= source_count
  let count = counts[segment.source]
  return [f"{file}: source position {segment.line}:{segment.column} leaves the source"] when segment.line < 0 or segment.line >= count or segment.column < 0
  return [] when f"{segment.line}:{segment.column}" in tsc.positions
  # tsc emits a type-only module's synthetic export {} unmapped; XTS maps it to the end of the file.
  return [] when line_text == "export {};" and segment.line == count - 1
  let continuation = segment.column == 0 and f"{segment.line}" not in tsc.lines and segment.line > 0 and f"{segment.line - 1}" in tsc.lines
  return [] when continuation
  [f"{file}: generated line maps to source {segment.line}:{segment.column}, which tsc does not map"]
}

pure check_text(file: Str, code: Str, map_text: Str, expected_file: Str, expected_sources: List[Str], counts: List[Int], tsc: List[Positions]) -> List[Str] {
  let last = code.split("\n")[-1]
  var found: List[Str] = if last == trailer(file) { [] } else { [f"{file}: misses the trailer {trailer(file)}"] }
  match parse_source_map(map_text) {
    Err(message) => { return [@found, f"{file}: {message}"] }
    Ok(map) => {
      found += [f"{file}: file is {map.file}, expected {expected_file}"] unless map.file == expected_file
      found += [f"{file}: sources are {map.sources.join(",")}, expected {expected_sources.join(",")}"] unless map.sources == expected_sources
      let parsed = parse_mappings(map.mappings)
      found += parsed.problems
      let code_lines = emitted_lines(code)
      found += [f"{file}: {code_lines.len()} generated lines but {parsed.lines.len()} mapping lines"] unless code_lines.len() == parsed.lines.len()
      for index in range(parsed.lines.len()) {
        let segments = parsed.lines[index]
        continue when segments.is_empty()
        if segments.len() != 1 or segments[0].at != 0 {
          found += [f"{file}: generated line {index} has more than one segment or a nonzero column"]
          continue
        }
        let segment = segments[0]
        let tables = if segment.source >= 0 and segment.source < tsc.len() { tsc[segment.source] } else { Positions(positions: {}, lines: {}) }
        found += segment_problems(file, code_lines[index], segment, expected_sources.len(), counts, tables)
      }
    }
  }
  found
}

pure relative_to_map(directory: Path, target: Path) -> Str {
  let from_parts = [part for part in f"{directory}".split("/") if part != ""]
  let to_parts = [part for part in f"{target}".split("/") if part != ""]
  var common = 0
  while common < from_parts.len() and common < to_parts.len() and from_parts[common] == to_parts[common] { common += 1 }
  let up = [".." for _ in range(from_parts.len() - common)]
  (up + to_parts[common..]).join("/")
}

pure directory_of(file: Str) -> Str {
  let parts = file.split("/")
  return "" when parts.len() <= 1
  parts[..parts.len() - 1].join("/")
}

proc map_of(directory: Path, relative: Str) [fs, error] -> Result[MapFile, Error] {
  guard let text = fp"{directory}/{relative}.map".read_text() else { fail f"{directory}/{relative}.map is missing" }
  guard let map = json.decode(text)?.require(MapFile) else { fail f"{directory}/{relative}.map is not a readable map" }
  Ok(map)
}

proc tsc_maps(tsc: Path, source_root: Path, files: List[Str], out: Path, flags: List[Str]) [fs, process, error, env] {
  let captured = cd (source_root) {
    run.capture --text --timeout=120s $tsc --noCheck --ignoreConfig --sourceMap --target esnext --module esnext --moduleResolution bundler --rootDir . @flags --outDir $out @files
  }?
  if !captured.status.ok {
    print "tsc --noCheck --sourceMap failed"
    print $captured.stdout
    print $captured.stderr
    fail "tsc emit failed"
  }
  Ok()
}

proc print_receipt(tsc_path: Str, digest: Str, unit_files: Int, bundle_lines: Int, controls: Int) {
  let receipt = {tool: "sourcemap", tsc: tsc_path, tsc_sha256: digest, unit_files, bundle_lines, controls}
  print f"receipt: {json.encode(receipt)?}"
}

guard args.len() == 1 else {
  print $usage
  exit 2
}
let tsc = path.absolute(fp"{args[0]}")?
let tsc_digest = hash.sha256(tsc)?.hex()
guard tsc_digest in [
  "e3da09cd5f0df936cc6d15af4ec891be4cddcfe1787d4657afd576847cf45d29",
  "0adaee78a80a98212ef25e0d85ebcb73ab94e18384decb7a57a79608006d2502",
] else {
  print f"unexpected Microsoft compiler digest for {args[0]}"
  exit 1
}
let version_run = run.capture --text $tsc --version
let version = version_run.stdout.trim()
guard version_run.status.ok and "7.1.2" in version else {
  print f"unexpected Microsoft compiler version: {version}"
  exit 1
}
print f"tsc: {args[0]} {version} sha256 {tsc_digest}"

let workspace = fs.tempdir_in(p".work/tmp")?
let root = workspace.host_path()?
var problems: List[Str] = []

let tinyspy_root = fp"{root}/tinyspy"
let tinyspy_out = fp"{root}/tinyspy-out"
let tinyspy_tsc = fp"{root}/tinyspy-tsc"
let _ = fs.copy_tree(source: p"tests/external/tinyspy", dest: tinyspy_root, parents: true, overwrite: true)?
let transpiled = run.capture --text --timeout=120s xsh src/xts.xsh -- transpile $tinyspy_root $tinyspy_out @tinyspy_files
guard transpiled.status.ok else {
  print "xts transpile failed on Tinyspy"
  print $transpiled.stdout
  print $transpiled.stderr
  exit 1
}
let _ = tsc_maps(tsc, tinyspy_root, tinyspy_files, tinyspy_tsc, [])?
let tinyspy_positions = [parse_positions(map_of(tinyspy_tsc, source.replace(".ts", with: ".js"))?) for source in tinyspy_files]
for index in range(tinyspy_files.len()) {
  let source = tinyspy_files[index]
  let positions = tinyspy_positions[index]
  let out = fp"{tinyspy_out}/src"
  let file = source.split("/")[-1].replace(".ts", with: ".js")
  let counts = source_line_counts([source], tinyspy_root)?
  problems += check_text(
    file,
    fp"{out}/{file}".read_text() ?? "",
    fp"{out}/{file}.map".read_text() ?? "",
    file,
    [relative_to_map(out, fp"{tinyspy_root}/{source}")],
    counts,
    [positions],
  )
}
print f"unit maps: {tinyspy_files.len()} Tinyspy files checked against tsc"

let worker_root = fp"{root}/worker"
let worker_out = fp"{root}/worker-out"
let worker_tsc = fp"{root}/worker-tsc"
let _ = fs.copy_tree(source: p"tests/external/stuff-current/crates/stuff-worker", dest: worker_root, parents: true, overwrite: true)?
let worker_emitted = run.capture --text --timeout=120s xsh src/xts.xsh -- transpile --rewriteRelativeImportExtensions $worker_root $worker_out @worker_files
guard worker_emitted.status.ok else {
  print "xts transpile failed on the Stuff Worker snapshot"
  print $worker_emitted.stdout
  print $worker_emitted.stderr
  exit 1
}
let _ = tsc_maps(tsc, worker_root, worker_files, worker_tsc, ["--allowImportingTsExtensions", "--rewriteRelativeImportExtensions"])?
for source in worker_files {
  let js = source.replace(".ts", with: ".js")
  let map = map_of(worker_tsc, js)?
  let positions = parse_positions(map)
  let dir = directory_of(source)
  let out = if dir == "" { worker_out } else { fp"{worker_out}/{dir}" }
  let file = source.split("/")[-1].replace(".ts", with: ".js")
  let counts = source_line_counts([source], worker_root)?
  problems += check_text(
    file,
    fp"{worker_out}/{js}".read_text() ?? "",
    fp"{worker_out}/{js}.map".read_text() ?? "",
    file,
    [relative_to_map(out, fp"{worker_root}/{source}")],
    counts,
    [positions],
  )
}
print f"unit maps: {worker_files.len()} Stuff Worker files (revision {source_revision}) checked against tsc"

let catalog_root = fp"{root}/catalog"
let catalog_out = fp"{root}/catalog-out"
let catalog_tsc = fp"{root}/catalog-tsc"
let _ = fs.copy_tree(source: p"tests/external/stuff-current/crates/stuff-catalog/web", dest: catalog_root, parents: true, overwrite: true)?
let catalog_emitted = run.capture --text --timeout=120s xsh src/xts.xsh -- transpile --rewriteRelativeImportExtensions $catalog_root $catalog_out @catalog_files
guard catalog_emitted.status.ok else {
  print "xts transpile failed on the Stuff catalog snapshot"
  print $catalog_emitted.stdout
  print $catalog_emitted.stderr
  exit 1
}
let _ = tsc_maps(tsc, catalog_root, catalog_files, catalog_tsc, ["--allowImportingTsExtensions", "--rewriteRelativeImportExtensions"])?
for source in catalog_files {
  let js = source.replace(".ts", with: ".js")
  let map = map_of(catalog_tsc, js)?
  let positions = parse_positions(map)
  let dir = directory_of(source)
  let out = if dir == "" { catalog_out } else { fp"{catalog_out}/{dir}" }
  let file = source.split("/")[-1].replace(".ts", with: ".js")
  let counts = source_line_counts([source], catalog_root)?
  problems += check_text(
    file,
    fp"{catalog_out}/{js}".read_text() ?? "",
    fp"{catalog_out}/{js}.map".read_text() ?? "",
    file,
    [relative_to_map(out, fp"{catalog_root}/{source}")],
    counts,
    [positions],
  )
}
print f"unit maps: {catalog_files.len()} Stuff catalog files (revision {source_revision}) checked against tsc"

## A linked ESM bundle maps each module's statements to that module's tsc positions, and generated export lines stay unmapped.
let bundle_dir = fp"{root}/tinyspy-bundle"
let bundle_out = fp"{bundle_dir}/tinyspy.mjs"
let bundled = run.capture --text --timeout=120s xsh src/xts.xsh -- bundle-library $tinyspy_root src/index.ts $bundle_out
guard bundled.status.ok and bundle_out.exists() else {
  print "xts bundle-library failed on Tinyspy"
  print $bundled.stdout
  print $bundled.stderr
  exit 1
}
let bundle_map_text = fp"{bundle_out}.map".read_text()?
let bundle_map = map_of(bundle_dir, "tinyspy.mjs")?
let bundle_parsed = parse_mappings(bundle_map.mappings)
let mapped_bundle_lines = [segments for segments in bundle_parsed.lines if !segments.is_empty()].len()
problems += ["tinyspy.mjs: the bundle map maps no line"] when mapped_bundle_lines == 0
let tinyspy_keys = [f"{path.absolute(fp"{tinyspy_root}/{source}")?}" for source in tinyspy_files]
let tinyspy_abs = {[tinyspy_keys[index]]: tinyspy_positions[index] for index in range(tinyspy_files.len())}
var bundle_sources: List[Str] = []
var bundle_positions: List[Positions] = []
var bundle_counts: List[Int] = []
var seen_sources: Set[Str] = set.empty()
for name in bundle_map.sources {
  let absolute = path.absolute(fp"{bundle_dir}/{name}")?
  let key = f"{absolute}"
  if let Ok(found) = tinyspy_abs.get(key) {
    bundle_positions += [found]
    bundle_counts += [absolute.read_text()?.split("\n").len()]
    seen_sources = seen_sources.add(key)
  } else {
    problems += [f"tinyspy.mjs: source {name} does not resolve to a project source"]
    bundle_positions += [Positions(positions: {}, lines: {})]
    bundle_counts += [0]
  }
  bundle_sources += [name]
}
let reached = [index for index in range(tinyspy_files.len()) if tinyspy_keys[index] in seen_sources]
problems += [f"tinyspy.mjs: bundle map omits {tinyspy_files.len() - reached.len()} project sources"] unless reached.len() == tinyspy_files.len()
problems += check_text(
  "tinyspy.mjs",
  bundle_out.read_text()?,
  bundle_map_text,
  "tinyspy.mjs",
  bundle_sources,
  bundle_counts,
  bundle_positions,
)
let bundle_expected = bundle_sources
print f"linked ESM map: {mapped_bundle_lines} of {bundle_parsed.lines.len()} generated lines mapped over {bundle_expected.len()} sources"

## An iife bundle wraps module statements in an arrow function; the wrapper lines stay unmapped and every statement maps to its tsc position.
let iife_source = fp"{root}/iife/src"
iife_source.mkdir()
fp"{iife_source}/index.ts".write("import { a } from './a';\nimport { b } from './b';\nconsole.log(a + b);\n")
fp"{iife_source}/a.ts".write("const h = 1;\nexport const a = h;\n")
fp"{iife_source}/b.ts".write("const h = 2;\nexport const b = h;\n")
let iife_dir = fp"{root}/iife"
let iife_out = fp"{iife_dir}/out.js"
let iife_tsc = fp"{root}/iife-tsc"
let iife_emitted = run.capture --text --timeout=120s xsh src/xts.xsh -- bundle-library --iife $iife_source index.ts $iife_out
guard iife_emitted.status.ok else {
  print "xts bundle-library --iife failed on the wrapped fixture"
  print $iife_emitted.stdout
  print $iife_emitted.stderr
  exit 1
}
let _ = tsc_maps(tsc, iife_source, iife_files, iife_tsc, [])?
var iife_abs: Map[Positions] = {}
for name in iife_files {
  let absolute = path.absolute(fp"{iife_source}/{name}")?
  iife_abs[f"{absolute}"] = parse_positions(map_of(iife_tsc, name.replace(".ts", with: ".js"))?)
}
let iife_text = iife_out.read_text()?
let iife_map_text = fp"{iife_out}.map".read_text()?
let iife_map = map_of(iife_dir, "out.js")?
let iife_parsed = parse_mappings(iife_map.mappings)
var iife_sources: List[Str] = []
var iife_positions: List[Positions] = []
var iife_counts: List[Int] = []
for name in iife_map.sources {
  let absolute = path.absolute(fp"{iife_dir}/{name}")?
  let key = f"{absolute}"
  iife_sources += [name]
  if let Ok(found) = iife_abs.get(key) {
    iife_positions += [found]
    iife_counts += [absolute.read_text()?.split("\n").len()]
  } else {
    problems += [f"out.js: source {name} does not resolve to a fixture source"]
    iife_positions += [Positions(positions: {}, lines: {})]
    iife_counts += [0]
  }
}
problems += [f"out.js: bundle map has {iife_sources.len()} sources, expected {iife_files.len()}"] unless iife_sources.len() == iife_files.len()
problems += check_text("out.js", iife_text, iife_map_text, "out.js", iife_sources, iife_counts, iife_positions)
let iife_mapped = [segments for segments in iife_parsed.lines if !segments.is_empty()].len()
let iife_code = emitted_lines(iife_text)
problems += ["out.js: the iife wrapper lines are mapped"] unless iife_code[0] == "(() => {" and iife_code[1].starts_with("const h = 1;") and iife_code[-1] == "})();" and iife_parsed.lines[0].is_empty() and iife_parsed.lines[-1].is_empty()
print f"iife map: {iife_mapped} of {iife_parsed.lines.len()} generated lines mapped, wrapper lines unmapped"

## Controls: a missing trailer, a wrong version, an extra key, a malformed segment and a segment off the source are each rejected.
let sample_map = iife_map_text
let sample_sources = iife_sources
let sample_positions = iife_positions
let controls = [
  ["trailer", iife_text.replace(trailer("out.js"), with: "//# sourceMappingURL=absent.map"), sample_map],
  ["version", iife_text, sample_map.replace("\"version\":3", with: "\"version\":2")],
  ["keys", iife_text, sample_map.replace("\"names\":[]", with: "\"names\":[],\"sourcesContent\":[]")],
  ["vlq", iife_text, sample_map.replace("\"mappings\":\"", with: "\"mappings\":\"!")],
  ["source", iife_text, sample_map.replace("\"mappings\":\"", with: "\"mappings\":\"AAoG;")],
]
for item in controls {
  let found = check_text("out.js", item[1], item[2], "out.js", sample_sources, iife_counts, sample_positions)
  guard !found.is_empty() else {
    print f"control: the {item[0]} corruption was accepted as a valid map"
    exit 1
  }
}
print f"controls: {controls.len()} corrupted maps rejected"

guard problems.is_empty() else {
  print "source map mismatch:"
  for item in problems { print $item }
  exit 1
}
print "verdict: qualified"
print_receipt(args[0], tsc_digest, tinyspy_files.len() + worker_files.len() + catalog_files.len(), bundle_parsed.lines.len(), controls.len())
workspace.close()
