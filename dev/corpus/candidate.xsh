## Emit every TypeScript unit of a corpus case with the native frontend, one JSON row per case.
use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.exports

type CorpusUnit = {name: Str, kind: Str}
type Case = {id: Str, units: List[CorpusUnit]}
type Row = {name: Str, code: Str, start: Int, output: Str?, message: Str = ""}
type Manifest = {type: Str?}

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

guard args.len() == 3 else {
  print "usage: xsh dev/corpus/candidate.xsh -- WORK FIRST COUNT"
  exit 2
}
let work = args[0]
let first = args[1] as Int
let count = args[2] as Int
let entries = fp"{work}/cases.json".read_text()?
let cases = json.decode(entries)?.require(List[Case])?
for at in range(first, first + count) {
  let entry = cases[at]
  var parsed: Map[model.Parsed] = {}
  let unreadable: List[Str] = collect {
    for index in range(entry.units.len()) {
      let unit = entry.units[index]
      continue when unit.kind not in ["source", "jsx", "declaration"]
      if let Ok(bytes) = fp"{work}/cases/{entry.id}/src/{unit.name}".read_bytes() {
        let text = decode_source(bytes)
        parsed[unit.name] = parser.parse(model.Source(id: model.FileId(index), name: unit.name, text:), checking: true)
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
  for unit in entry.units {
    continue unless unit.kind == "asset" and unit.name.ends_with("package.json")
    if let Ok(text) = fp"{work}/cases/{entry.id}/src/{unit.name}".read_text() {
      manifests[unit.name] = text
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
      if !file.diagnostics.is_empty() {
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
