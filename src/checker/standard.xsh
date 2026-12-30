##! Select standard library files and expand a lib's reference closure.
use src.core.model
use src.resolve.resolver

# Provenance: these rules are ports of tsrs (Apache-2.0, pinned at commit
# 6afe14935b68a2d61e71cbeb7307605a4590d003); the XSH below is original.
#   crates/tsrs_tsoptions/src/enummaps.rs: LIB_MAP, LIBS, get_lib_file_name,
#     TARGET_TO_LIB_MAP and get_default_lib_file_name.
#   crates/tsrs_core/src/tspath/path.rs: to_file_name_lower_case.
#   crates/tsrs_scanner/src/scanner.rs: iterate_comment_ranges and
#     get_leading_comment_ranges, the leading comment region.
#   crates/tsrs_parser/src/parser_3.rs: get_comment_pragmas, extract_pragmas
#     and process_pragmas_into_fields, the /// <reference lib="..." /> rule.
#   crates/tsrs_compiler/src/filesparser.rs and fileloader.rs: lib reference
#     directives become subtasks, the file walk visits them depth first, and
#     sort_libs and get_default_lib_file_priority rank the lib files.
#   crates/tsrs_core/src/compileroptions.rs: get_emit_script_target and
#     LATEST_STANDARD (ES2026), the default target when none is set.

# tsc's LIB_MAP: a lib name to the file that defines it. es6 and es7 are
# aliases, and the esnext.* fallbacks name an earlier release's file.
## The selection cache record format version: bump when the record or its key text changes.
export const select_cache_format = 1

const lib_map: Map[Str] = {
  es5: "lib.es5.d.ts",
  es6: "lib.es2015.d.ts",
  es2015: "lib.es2015.d.ts",
  es7: "lib.es2016.d.ts",
  es2016: "lib.es2016.d.ts",
  es2017: "lib.es2017.d.ts",
  es2018: "lib.es2018.d.ts",
  es2019: "lib.es2019.d.ts",
  es2020: "lib.es2020.d.ts",
  es2021: "lib.es2021.d.ts",
  es2022: "lib.es2022.d.ts",
  es2023: "lib.es2023.d.ts",
  es2024: "lib.es2024.d.ts",
  es2025: "lib.es2025.d.ts",
  es2026: "lib.es2026.d.ts",
  esnext: "lib.esnext.d.ts",
  dom: "lib.dom.d.ts",
  "dom.iterable": "lib.dom.iterable.d.ts",
  "dom.asynciterable": "lib.dom.asynciterable.d.ts",
  webworker: "lib.webworker.d.ts",
  "webworker.importscripts": "lib.webworker.importscripts.d.ts",
  "webworker.iterable": "lib.webworker.iterable.d.ts",
  "webworker.asynciterable": "lib.webworker.asynciterable.d.ts",
  scripthost: "lib.scripthost.d.ts",
  "es2015.core": "lib.es2015.core.d.ts",
  "es2015.collection": "lib.es2015.collection.d.ts",
  "es2015.generator": "lib.es2015.generator.d.ts",
  "es2015.iterable": "lib.es2015.iterable.d.ts",
  "es2015.promise": "lib.es2015.promise.d.ts",
  "es2015.proxy": "lib.es2015.proxy.d.ts",
  "es2015.reflect": "lib.es2015.reflect.d.ts",
  "es2015.symbol": "lib.es2015.symbol.d.ts",
  "es2015.symbol.wellknown": "lib.es2015.symbol.wellknown.d.ts",
  "es2016.array.include": "lib.es2016.array.include.d.ts",
  "es2016.intl": "lib.es2016.intl.d.ts",
  "es2017.arraybuffer": "lib.es2017.arraybuffer.d.ts",
  "es2017.date": "lib.es2017.date.d.ts",
  "es2017.object": "lib.es2017.object.d.ts",
  "es2017.sharedmemory": "lib.es2017.sharedmemory.d.ts",
  "es2017.string": "lib.es2017.string.d.ts",
  "es2017.intl": "lib.es2017.intl.d.ts",
  "es2017.typedarrays": "lib.es2017.typedarrays.d.ts",
  "es2018.asyncgenerator": "lib.es2018.asyncgenerator.d.ts",
  "es2018.asynciterable": "lib.es2018.asynciterable.d.ts",
  "es2018.intl": "lib.es2018.intl.d.ts",
  "es2018.promise": "lib.es2018.promise.d.ts",
  "es2018.regexp": "lib.es2018.regexp.d.ts",
  "es2019.array": "lib.es2019.array.d.ts",
  "es2019.object": "lib.es2019.object.d.ts",
  "es2019.string": "lib.es2019.string.d.ts",
  "es2019.symbol": "lib.es2019.symbol.d.ts",
  "es2019.intl": "lib.es2019.intl.d.ts",
  "es2020.bigint": "lib.es2020.bigint.d.ts",
  "es2020.date": "lib.es2020.date.d.ts",
  "es2020.promise": "lib.es2020.promise.d.ts",
  "es2020.sharedmemory": "lib.es2020.sharedmemory.d.ts",
  "es2020.string": "lib.es2020.string.d.ts",
  "es2020.symbol.wellknown": "lib.es2020.symbol.wellknown.d.ts",
  "es2020.intl": "lib.es2020.intl.d.ts",
  "es2020.number": "lib.es2020.number.d.ts",
  "es2021.promise": "lib.es2021.promise.d.ts",
  "es2021.string": "lib.es2021.string.d.ts",
  "es2021.weakref": "lib.es2021.weakref.d.ts",
  "es2021.intl": "lib.es2021.intl.d.ts",
  "es2022.array": "lib.es2022.array.d.ts",
  "es2022.error": "lib.es2022.error.d.ts",
  "es2022.intl": "lib.es2022.intl.d.ts",
  "es2022.object": "lib.es2022.object.d.ts",
  "es2022.string": "lib.es2022.string.d.ts",
  "es2022.regexp": "lib.es2022.regexp.d.ts",
  "es2023.array": "lib.es2023.array.d.ts",
  "es2023.collection": "lib.es2023.collection.d.ts",
  "es2023.intl": "lib.es2023.intl.d.ts",
  "es2024.arraybuffer": "lib.es2024.arraybuffer.d.ts",
  "es2024.collection": "lib.es2024.collection.d.ts",
  "es2024.object": "lib.es2024.object.d.ts",
  "es2024.promise": "lib.es2024.promise.d.ts",
  "es2024.regexp": "lib.es2024.regexp.d.ts",
  "es2024.sharedmemory": "lib.es2024.sharedmemory.d.ts",
  "es2024.string": "lib.es2024.string.d.ts",
  "es2025.collection": "lib.es2025.collection.d.ts",
  "es2025.float16": "lib.es2025.float16.d.ts",
  "es2025.intl": "lib.es2025.intl.d.ts",
  "es2025.iterator": "lib.es2025.iterator.d.ts",
  "es2025.promise": "lib.es2025.promise.d.ts",
  "es2025.regexp": "lib.es2025.regexp.d.ts",
  "es2026.array": "lib.es2026.array.d.ts",
  "es2026.collection": "lib.es2026.collection.d.ts",
  "es2026.error": "lib.es2026.error.d.ts",
  "es2026.iterator": "lib.es2026.iterator.d.ts",
  "es2026.json": "lib.es2026.json.d.ts",
  "es2026.math": "lib.es2026.math.d.ts",
  "es2026.typedarrays": "lib.es2026.typedarrays.d.ts",
  "esnext.asynciterable": "lib.es2018.asynciterable.d.ts",
  "esnext.symbol": "lib.es2019.symbol.d.ts",
  "esnext.bigint": "lib.es2020.bigint.d.ts",
  "esnext.weakref": "lib.es2021.weakref.d.ts",
  "esnext.object": "lib.es2024.object.d.ts",
  "esnext.regexp": "lib.es2024.regexp.d.ts",
  "esnext.string": "lib.es2024.string.d.ts",
  "esnext.float16": "lib.es2025.float16.d.ts",
  "esnext.array": "lib.es2026.array.d.ts",
  "esnext.collection": "lib.es2026.collection.d.ts",
  "esnext.error": "lib.es2026.error.d.ts",
  "esnext.typedarrays": "lib.es2026.typedarrays.d.ts",
  "esnext.iterator": "lib.esnext.iterator.d.ts",
  "esnext.promise": "lib.esnext.promise.d.ts",
  "esnext.date": "lib.esnext.date.d.ts",
  "esnext.decorators": "lib.esnext.decorators.d.ts",
  "esnext.disposable": "lib.esnext.disposable.d.ts",
  "esnext.intl": "lib.esnext.intl.d.ts",
  "esnext.modulesource": "lib.esnext.modulesource.d.ts",
  "esnext.sharedmemory": "lib.esnext.sharedmemory.d.ts",
  "esnext.temporal": "lib.esnext.temporal.d.ts",
  decorators: "lib.decorators.d.ts",
  "decorators.legacy": "lib.decorators.legacy.d.ts",
}

# LIB_MAP's keys in donor source order: LIBS is LIB_MAP.keys() as the donor
# builds it. XSH Map.keys() is sorted, so the rank order must be spelled out.
const lib_order = [
  "es5", "es6", "es2015", "es7", "es2016", "es2017",
  "es2018", "es2019", "es2020", "es2021", "es2022", "es2023",
  "es2024", "es2025", "es2026", "esnext", "dom", "dom.iterable",
  "dom.asynciterable", "webworker", "webworker.importscripts", "webworker.iterable", "webworker.asynciterable", "scripthost",
  "es2015.core", "es2015.collection", "es2015.generator", "es2015.iterable", "es2015.promise", "es2015.proxy",
  "es2015.reflect", "es2015.symbol", "es2015.symbol.wellknown", "es2016.array.include", "es2016.intl", "es2017.arraybuffer",
  "es2017.date", "es2017.object", "es2017.sharedmemory", "es2017.string", "es2017.intl", "es2017.typedarrays",
  "es2018.asyncgenerator", "es2018.asynciterable", "es2018.intl", "es2018.promise", "es2018.regexp", "es2019.array",
  "es2019.object", "es2019.string", "es2019.symbol", "es2019.intl", "es2020.bigint", "es2020.date",
  "es2020.promise", "es2020.sharedmemory", "es2020.string", "es2020.symbol.wellknown", "es2020.intl", "es2020.number",
  "es2021.promise", "es2021.string", "es2021.weakref", "es2021.intl", "es2022.array", "es2022.error",
  "es2022.intl", "es2022.object", "es2022.string", "es2022.regexp", "es2023.array", "es2023.collection",
  "es2023.intl", "es2024.arraybuffer", "es2024.collection", "es2024.object", "es2024.promise", "es2024.regexp",
  "es2024.sharedmemory", "es2024.string", "es2025.collection", "es2025.float16", "es2025.intl", "es2025.iterator",
  "es2025.promise", "es2025.regexp", "es2026.array", "es2026.collection", "es2026.error", "es2026.iterator",
  "es2026.json", "es2026.math", "es2026.typedarrays", "esnext.asynciterable", "esnext.symbol", "esnext.bigint",
  "esnext.weakref", "esnext.object", "esnext.regexp", "esnext.string", "esnext.float16", "esnext.array",
  "esnext.collection", "esnext.error", "esnext.typedarrays", "esnext.iterator", "esnext.promise", "esnext.date",
  "esnext.decorators", "esnext.disposable", "esnext.intl", "esnext.modulesource", "esnext.sharedmemory", "esnext.temporal",
  "decorators", "decorators.legacy",
]

## The default lib file tsc picks for a script target, as get_default_lib_file_name does. An absent target ("") is the default target ES2026, which get_emit_script_target gives a target-less configuration, so it names lib.es2026.full.d.ts as es2026 itself does. es6 and es2015 name lib.es6.d.ts (deliberately not lib.es2015.full.d.ts) and esnext names lib.esnext.full.d.ts. es5 and any other string name lib.d.ts, the donor's fallback arm for the targets below its table: tsc rejects an unknown target name when it reads the options, so validating the target is the caller's job. The comparison ignores case, as tsc's target option does.
export pure default_lib(target: Str) -> Str {
  let name = target.lower()
  return "lib.esnext.full.d.ts" when name == "esnext"
  return "lib.es2026.full.d.ts" when name == "es2026"
  return "lib.es2025.full.d.ts" when name == "es2025"
  return "lib.es2024.full.d.ts" when name == "es2024"
  return "lib.es2023.full.d.ts" when name == "es2023"
  return "lib.es2022.full.d.ts" when name == "es2022"
  return "lib.es2021.full.d.ts" when name == "es2021"
  return "lib.es2020.full.d.ts" when name == "es2020"
  return "lib.es2019.full.d.ts" when name == "es2019"
  return "lib.es2018.full.d.ts" when name == "es2018"
  return "lib.es2017.full.d.ts" when name == "es2017"
  return "lib.es2016.full.d.ts" when name == "es2016"
  return "lib.es6.d.ts" when name == "es6" or name == "es2015"
  return "lib.es2026.full.d.ts" when name == ""
  "lib.d.ts"
}

## The lib file name for a lib name (es2015.promise) or a lib file name (lib.es2015.promise.d.ts), as get_lib_file_name does: null when tsc does not know the name. Both sides are compared lowercased, so es2015.promise, ES2015.PROMISE and LIB.ES2015.PROMISE.D.TS resolve. A lib file tsc ships but does not list in LIB_MAP is not a lib name here: lib.esnext.full.d.ts, lib.es6.d.ts and lib.d.ts all give null, as they do in tsc.
export pure lib_file(name: Str) -> Str? {
  let lowered = name.lower()
  for candidate in lib_map.values() {
    return lowered when candidate == lowered
  }
  return lib_map[lowered] when lowered in lib_map
  null
}

# Byte at index, or -1 past the end.
pure byte(text: Str, index: Int) -> Int {
  return -1 when index < 0 or index >= text.byte_len()
  text.byte_at(index) ?? -1
}

# The byte length of the whitespace rune at pos that iterate_comment_ranges skips inside the leading comment region, or 0 when no such rune starts there: the ASCII blanks and line breaks the match arm lists, and every non-ASCII member of is_white_space_like.
pure white_length(text: Str, pos: Int) -> Int {
  let first = byte(text, pos)
  return 1 when first == 9 or first == 11 or first == 12 or first == 32
  return 2 when first == 194 and byte(text, pos + 1) == 133
  return 2 when first == 194 and byte(text, pos + 1) == 160
  return 3 when first == 225 and byte(text, pos + 1) == 154 and byte(text, pos + 2) == 128
  return 3 when first == 226 and byte(text, pos + 1) == 128 and byte(text, pos + 2) >= 128 and byte(text, pos + 2) <= 139
  return 3 when first == 226 and byte(text, pos + 1) == 128 and (byte(text, pos + 2) == 168 or byte(text, pos + 2) == 169)
  return 3 when first == 226 and byte(text, pos + 1) == 128 and byte(text, pos + 2) == 175
  return 3 when first == 226 and byte(text, pos + 1) == 129 and byte(text, pos + 2) == 159
  return 3 when first == 227 and byte(text, pos + 1) == 128 and byte(text, pos + 2) == 128
  return 3 when first == 239 and byte(text, pos + 1) == 187 and byte(text, pos + 2) == 191
  0
}

# The line that starts at start: its text and the byte offset of the line terminator (CR, LF, U+2028 or U+2029) that ends it, or of the text end when none starts there. The line text stops before the terminator.
type LineText = {end: Int, text: Str}

pure line_text(text: Str, start: Int) -> LineText {
  let length = text.byte_len()
  let stop = text.find("\n", start) ?? length
  var end = stop
  var line = text.byte_slice(start, stop - start)
  if start < stop {
    if let at = line.find("\r") { if start + at < end { end = start + at } }
    if let at = line.find("\u{2028}") { if start + at < end { end = start + at } }
    if let at = line.find("\u{2029}") { if start + at < end { end = start + at } }
    if end != stop { line = text.byte_slice(start, end - start) }
  }
  LineText(end:, text: line)
}

# The comments that reach from position 0 through whitespace alone: the leading comment region iterate_comment_ranges scans from 0, which skips a shebang and then whitespace and comments and stops at the first other byte.
pure leading_comments(text: Str) -> List[Str] {
  var pos = 0
  if byte(text, 0) == 35 and byte(text, 1) == 33 {
    pos = line_text(text, 2).end
  }
  let length = text.byte_len()
  let comments = collect {
    while pos < length {
      let first = byte(text, pos)
      if first == 13 {
        pos += 1
        if byte(text, pos) == 10 { pos += 1 }
      } else if first == 10 {
        pos += 1
      } else if white_length(text, pos) > 0 {
        pos += white_length(text, pos)
      } else if first == 47 and byte(text, pos + 1) == 47 {
        let line = line_text(text, pos)
        pos = line.end
        yield line.text
      } else if first == 47 and byte(text, pos + 1) == 42 {
        let start = pos
        let close = text.find("*/", pos + 2) ?? -1
        pos = text.byte_len() when close < 0
        pos = close + 2 when close >= 0
        yield text.byte_slice(start, pos - start)
      } else {
        break
      }
    }
  }
  comments
}

# Whether a byte can be part of a pragma name: ASCII letters and the hyphen.
pure name_byte(value: Int) -> Bool {
  return true when (value >= 65 and value <= 90) or (value >= 97 and value <= 122) or value == 45
  false
}

# Whether the ASCII letters and hyphens in [start, end) spell word, compared case-insensitively.
pure word_is(text: Str, start: Int, end: Int, word: Str) -> Bool {
  return false unless end - start == word.byte_len()
  var at = start
  while at < end {
    let got = text.byte_at(at) ?? -1
    let want = word.byte_at(at - start) ?? -1
    return false unless got == want or got == want - 32
    at += 1
  }
  true
}

# The lib argument of the reference directive this leading comment carries, as extract_pragmas and process_pragmas_into_fields decide it, or null when the comment is not a lib reference directive. Only a single-line comment counts: a multi-line comment carries no reference pragma. A directive is a triple-slash comment whose tag after optional spaces is <reference, case-insensitive, whose arguments are name = "value" pairs of ASCII letters and hyphens, with spaces and tabs allowed around the punctuation and the closing /> optional. A later argument of the same name wins. no-default-lib="true" makes the directive ignored, a types argument outranks lib, and lib outranks path.
pure lib_reference(comment: Str) -> Str? {
  let length = comment.byte_len()
  return null unless (comment.byte_at(0) ?? -1) == 47 and (comment.byte_at(1) ?? -1) == 47
  var pos = 2
  let triple = (comment.byte_at(pos) ?? -1) == 47
  if triple { pos += 1 }
  var at = comment.byte_at(pos) ?? -1
  while at == 32 or at == 9 {
    pos += 1
    at = comment.byte_at(pos) ?? -1
  }
  return null unless triple and at == 60
  pos += 1
  at = comment.byte_at(pos) ?? -1
  let tag_start = pos
  while name_byte(at) {
    pos += 1
    at = comment.byte_at(pos) ?? -1
  }
  return null unless word_is(comment, tag_start, pos, "reference")
  var has_lib = false
  var lib = ""
  var has_types = false
  var no_default_lib = ""
  while pos <= length {
    while at == 32 or at == 9 {
      pos += 1
      at = comment.byte_at(pos) ?? -1
    }
    break when at == 47 and (comment.byte_at(pos + 1) ?? -1) == 62
    let name_start = pos
    while name_byte(at) {
      pos += 1
      at = comment.byte_at(pos) ?? -1
    }
    break when pos == name_start
    let name_end = pos
    while at == 32 or at == 9 {
      pos += 1
      at = comment.byte_at(pos) ?? -1
    }
    break when at != 61
    pos += 1
    at = comment.byte_at(pos) ?? -1
    while at == 32 or at == 9 {
      pos += 1
      at = comment.byte_at(pos) ?? -1
    }
    break when at != 34 and at != 39
    let mark = if at == 34 { "\"" } else { "'" }
    let close = comment.find(mark, pos + 1) ?? -1
    break when close < 0
    let value_start = pos + 1
    pos = close + 1
    at = comment.byte_at(pos) ?? -1
    if word_is(comment, name_start, name_end, "lib") {
      has_lib = true
      lib = comment.byte_slice(value_start, close - value_start)
    } else if word_is(comment, name_start, name_end, "no-default-lib") {
      no_default_lib = comment.byte_slice(value_start, close - value_start)
    } else if word_is(comment, name_start, name_end, "types") {
      has_types = true
    }
  }
  return null when no_default_lib == "true"
  return null when has_types
  return lib when has_lib
  null
}

## The lib names in the /// <reference lib="..." /> directives that count in text, in source order. Only directives in the leading comment region count, the run of comments and whitespace from the start of the text before any code; the tag, argument names and closing mark follow tsc's loose pragma reader, and a directive's lib argument is returned as written, unknown to LIB_MAP or not. Resolving a name to a lib file is lib_file's job.
export pure references(text: Str) -> List[Str] {
  let names = collect {
    for comment in leading_comments(text) {
      let lib = lib_reference(comment)
      yield lib when lib != null
    }
  }
  names
}

## A lib root's reference closure, and the directives the walk could not follow.
export type Closure = {files: List[Str], unresolved: List[Str]}

# The depth-first walk of filesparser over each lib file's reference lib names: visit a lib file, then its reference directives in source order, each before its next sibling. A lib file is visited once, so a cycle stops at the second sight of it. A directive naming a lib tsc does not know, or a lib file not in directives, is recorded as unresolved.
pure expand_directives(directives: Map[List[Str]], root: Str) -> Closure {
  var discovered = []
  var missing = []
  var seen: Set[Str] = set.empty()
  var pending = []
  if root in directives { pending += [root] }
  while !pending.is_empty() {
    let name = pending[0]
    pending = pending[1..pending.len()]
    if name not in seen {
      seen = seen.add(name)
      discovered += [name]
      var children = []
      for reference in directives.get(name) ?? [] {
        let target = lib_file(reference)
        if target == null or target not in directives {
          missing += [reference]
          continue
        }
        children += [target]
      }
      pending = children + pending
    }
  }
  Closure(files: discovered, unresolved: missing)
}

# The reference lib names each lib file's leading comments carry, keyed by lib file name.
pure references_by_file(files: Map[Str]) -> Map[List[Str]] {
  {name: references(files.get(name) ?? "") for name in files.keys()}
}

# The depth-first walk over lib file texts: a file's directive names are the lib references its leading comments carry.
pure expand(files: Map[Str], root: Str) -> Closure {
  expand_directives(references_by_file(files), root)
}

## The ordered, duplicate-free lib file names that root and its reference directives reach: the root, then each referenced lib and its own references before the next reference, as tsc's file loader visits lib subtasks. A reference whose name lib_file does not know, or whose lib file is not in files, is left out; unresolved names those. A root missing from files gives an empty list.
export pure closure(files: Map[Str], root: Str) -> List[Str] {
  expand(files, root).files
}

## The lib names closure leaves out, as written in the directive: each one naming a lib tsc does not know, or a lib file not in files, in the order the directives are read during the walk, once per directive.
export pure unresolved(files: Map[Str], root: Str) -> List[Str] {
  expand(files, root).unresolved
}

# The rank get_default_lib_file_priority gives a file name: 0 for lib.d.ts and lib.es6.d.ts; else one more than the position in LIB_MAP's key order of the basename with its lib. prefix and .d.ts suffix removed; else len(LIBS) + 2. The donor reads the basename of a path inside the default library directory and gives every other path this last rank too, which is the rule for a bare file name here.
pure lib_rank(file: Str) -> Int {
  let leaf = file.split("/")[-1]
  return 0 when leaf == "lib.d.ts" or leaf == "lib.es6.d.ts"
  var name = leaf
  if name.starts_with("lib.") { name = name.byte_slice(4, name.byte_len() - 4) }
  if name.ends_with(".d.ts") { name = name.byte_slice(0, name.byte_len() - 5) }
  var position = 0
  for known in lib_order {
    return position + 1 when known == name
    position += 1
  }
  lib_order.len() + 2
}

## The lib file names in tsc's program order, as sort_libs orders them: lib.d.ts and lib.es6.d.ts first, then the files named by a lib name in LIB_MAP's key order, then every other name. Files of equal rank keep the order they arrive in, so discovery order settles ties, and a name that is not a lib file ranks with the others. Comparison is exact, as it is of the basename in tsc.
export pure order(files: List[Str]) -> List[Str] {
  var sorted = []
  var ranks = []
  for file in files {
    let rank = lib_rank(file)
    var at = sorted.len()
    while at > 0 and ranks[at - 1] > rank { at -= 1 }
    sorted = [@sorted[..at], file, @sorted[at..]]
    ranks = [@ranks[..at], rank, @ranks[at..]]
  }
  sorted
}

## The lib file names a configuration's library options select, as tsc's file loader picks them. no_lib selects nothing. An explicit lib selects the union of each named lib's reference closure; an unknown name is an error naming it lowercased, as tsc reports it. An empty lib selects the default lib for the target. A selected root or a referenced lib file that files does not hold is an error naming the file; a reference lib_file does not know is ignored. The selected files are deduplicated and returned in tsc's program order, order().
export pure select(files: Map[Str], options: resolver.LibraryOptions) -> Result[List[Str], Str] {
  return Ok([]) when options.no_lib
  select_directives(references_by_file(files), options)
}

## The lib file names options select from each lib file's reference lib names, as select does from the lib files' texts.
export pure select_directives(directives: Map[List[Str]], options: resolver.LibraryOptions) -> Result[List[Str], Str] {
  return Ok([]) when options.no_lib
  let from_default = options.lib.is_empty()
  let roots = collect {
    yield default_lib(options.target) when from_default
    for entry in options.lib {
      guard let file = lib_file(entry) else { return Err(f"Unknown lib name {entry.lower()}") }
      yield file
    }
  }
  let closures = [expand_directives(directives, root) for root in roots]
  for index in range(roots.len()) {
    if let problem = check_root(directives, roots[index], from_default, closures[index]) { return Err(problem) }
  }
  var seen: Set[Str] = set.empty()
  let found = collect {
    for expanded in closures {
      for name in expanded.files {
        continue when name in seen
        seen = seen.add(name)
        yield name
      }
    }
  }
  Ok(order(found))
}

# Why a root or its closure cannot be selected from files, or null when it can: a root files does not hold, named as a missing default lib when it was the target's default, or a referenced lib file that lib_file knows but files does not hold. A reference lib_file does not know is ignored. The closure is the one expand() already computed for the root.
pure check_root(directives: Map[List[Str]], root: Str, from_default: Bool, expanded: Closure) -> Str? {
  return f"Missing default lib {root}" when root not in directives and from_default
  return f"Missing lib file {root}" when root not in directives
  for reference in expanded.unresolved {
    if let file = lib_file(reference) {
      return f"Missing lib file {file}"
    }
  }
  null
}

## Read a lib directory into sources: every lib file (lib.d.ts and lib.*.d.ts) there, then the lib files the options select in order(select) order, each source named by its lib file name and given the next file slot. A missing default lib, missing selected lib file or unknown explicit lib name is an Error naming it and the directory; a reference lib_file does not know is ignored.
export proc load_options(directory: Path, options: resolver.LibraryOptions) [fs, error] -> Result[List[model.Source], Error] {
  var files: Map[Str] = {}
  for item in directory.glob("lib*.d.ts")? {
    let path = f"{item}"
    let name = path.split("/")[-1]
    continue unless name.starts_with("lib.")
    files[name] = item.read_text()?
  }
  let selected = select(files, options) ?? { |reason| return Err(error.failure(f"{reason} in {directory}")) }
  var sources: List[model.Source] = []
  for name in selected {
    sources += [model.Source(id: model.FileId(index: sources.len()), name:, text: files.get(name) ?? "")]
  }
  Ok(sources)
}

## Read a lib directory into sources: every lib file (lib.d.ts and lib.*.d.ts) there, then the default_lib root for target and its closure in order(closure) order, each source named by its lib file name and given the next file slot. A missing root or a referenced lib file the directory does not hold is an Error naming it; a reference lib_file does not know is ignored.
export proc load(directory: Path, target: Str) [fs, error] -> Result[List[model.Source], Error] {
  load_options(directory, resolver.LibraryOptions(target:, lib: [], no_lib: false))
}

# The library options as a selection cache compares them, JSON encoded so target, lib list and flag cannot read alike for different settings.
type SelectOptionsKey = {target: Str, lib: List[Str], no_lib: Bool}

## The canonical text of library options for a selection cache record: the target, the lib list as given and the no_lib flag.
export pure select_options_key(options: resolver.LibraryOptions) -> Str {
  json.encode(SelectOptionsKey(options.target, options.lib, options.no_lib)) ?? ""
}

## One lib file of a selection cache record: its name, size and modification time in nanoseconds, and the SHA-256 of its text when the selection reads it.
export type SelectFile = {name: Str, size: Int, mtime_ns: Int, sha256: Str = ""}

## A cached lib directory selection: the key it was written under, the canonical options and resolved directory it was made for, every lib file the directory listed with its size and modification time, each file's reference lib names, and the selected lib file names in select order.
export type SelectCache = {format: Int, key: Str, options: Str, directory: Str, files: List[SelectFile], directives: Map[List[Str]], selected: List[Str]}

## The cache key of a lib selection under a canonical options text and resolved directory: the hash of the format version and both, naming the sibling file stdlib-select-<key>.json beside the environment artifacts.
export pure select_cache_key(options: Str, directory: Str) -> Str {
  bytes.from_text(f"xts-stdlib-select-v{select_cache_format}\n{options}\n{directory}").sha256().hex()
}

## The selection cache file for a key under the cache directory.
export pure select_cache_path(cache_directory: Path, key: Str) -> Path {
  fp"{cache_directory}/stdlib-select-{key}.json"
}

## The cache record text for a selection.
export pure encode_select_cache(record: SelectCache) -> Str? {
  json.encode(record) ?? null
}

## The cache record a text carries, or null when it is not a selection cache record of this format.
export pure decode_select_cache(text: Str) -> SelectCache? {
  guard let value = json.decode(text) else { return null }
  guard let record = value.require(SelectCache) else { return null }
  return null unless record.format == select_cache_format
  record
}

# A lib file the directory lists, with the path that reads it and the size and modification time fs.stat reported.
type ListedLib = {name: Str, path: Path, size: Int, mtime_ns: Int}

# The lib files load_options reads: every lib.d.ts and lib.*.d.ts under directory, ordered by name.
proc list_lib_files(directory: Path) -> Result[List[ListedLib], Error] {
  let listed = collect {
    for item in directory.glob("lib*.d.ts")? {
      let name = f"{item}".split("/")[-1]
      continue unless name.starts_with("lib.")
      let info = fs.stat(item)?
      yield ListedLib(name:, path: item, size: info.size, mtime_ns: info.mtime_ns)
    }
  }
  Ok(listed |> sort-by .name)
}

# Whether a cache record lists exactly these files with their sizes and modification times.
pure same_listing(files: List[SelectFile], listed: List[ListedLib]) -> Bool {
  return false unless files.len() == listed.len()
  for index in range(listed.len()) {
    let file = files[index]
    let item = listed[index]
    return false unless file.name == item.name and file.size == item.size and file.mtime_ns == item.mtime_ns
  }
  true
}

# The sources a cache record selects when every selected file reads and its text still has the recorded SHA-256: null on a read failure, an unlisted selected file or a digest mismatch.
proc cached_selected_sources(listed: List[ListedLib], record: SelectCache) -> List[model.Source]? {
  let paths = {item.name: item.path for item in listed}
  let digests = {file.name: file.sha256 for file in record.files}
  var sources: List[model.Source] = []
  for name in record.selected {
    let path = paths.get(name) ?? { |_| return null }
    guard let text = path.read_text() else { return null }
    let digest = digests.get(name) ?? ""
    return null when digest == "" or bytes.from_text(text).sha256().hex() != digest
    sources += [model.Source(id: model.FileId(index: sources.len()), name:, text:)]
  }
  sources
}

# The record for the listed files and a selection: selected files carry the SHA-256 of the text read for them, unselected files an empty digest.
pure selection_record(key: Str, options: Str, directory: Str, listed: List[ListedLib], directives: Map[List[Str]], selected: List[Str], digests: Map[Str]) -> SelectCache {
  let files = [SelectFile(name: item.name, size: item.size, mtime_ns: item.mtime_ns, sha256: digests.get(item.name) ?? "") for item in listed]
  SelectCache(format: select_cache_format, key:, options:, directory:, files:, directives:, selected:)
}

# The text of a cache file that is a regular file rather than a symbolic link, or null when it is absent, unreadable or cannot be examined.
proc cache_text(file: Path) -> Str? {
  return null unless file.exists() ?? false
  return null when file.is_symlink() ?? true
  return null unless file.is_file() ?? false
  file.read_text() ?? null
}

## The lib sources library options select from a lib directory, reusing the selection cache file under cache_directory when its key, listing and selected text digests all match, and rewriting it from the directory otherwise. The sibling file sits beside the environment artifacts and holds the selected names, the reference lib names of every lib file and the SHA-256 of each selected file's text; the environment artifact stays the semantic authority. Any cache problem — missing, corrupt, stale, unreadable or unwritable — leaves the selection to the same read and select path as load_options: a cache never fails a check.
export proc load_selected(directory: Path, options: resolver.LibraryOptions, cache_directory: Path) [fs, error] -> Result[List[model.Source], Error] {
  let listed = list_lib_files(directory)?
  let options_text = select_options_key(options)
  let directory_text = f"{directory.resolve() ?? directory}"
  let key = select_cache_key(options_text, directory_text)
  let file = select_cache_path(cache_directory, key)
  var cached: SelectCache? = null
  if let text = cache_text(file) {
    if let record = decode_select_cache(text) {
      if record.key == key and record.options == options_text and record.directory == directory_text and same_listing(record.files, listed) {
        cached = record
      }
    }
  }
  if let record = cached {
    if let sources = cached_selected_sources(listed, record) { return Ok(sources) }
  }
  recompute_selected(directory, options, file, key, options_text, directory_text, listed, cached)
}

# The selection read from the directory: every listed file's directives come from the cached record when its size and modification time match, else from its text; selected files' texts are read and hashed, and the cache record rewritten.
proc recompute_selected(directory: Path, options: resolver.LibraryOptions, file: Path, key: Str, options_text: Str, directory_text: Str, listed: List[ListedLib], cached: SelectCache?) -> Result[List[model.Source], Error] {
  var directives: Map[List[Str]] = {}
  var texts: Map[Str] = {}
  for item in listed {
    var reused = false
    if let record = cached {
      for old in record.files {
        if old.name == item.name and old.size == item.size and old.mtime_ns == item.mtime_ns {
          if let Ok(refs) = record.directives.get(item.name) {
            directives[item.name] = refs
            reused = true
          }
          break
        }
      }
    }
    continue when reused
    let text = item.path.read_text()?
    texts[item.name] = text
    directives[item.name] = references(text)
  }
  let selected = select_directives(directives, options) ?? { |reason| return Err(error.failure(f"{reason} in {directory}")) }
  let paths = {item.name: item.path for item in listed}
  var digests: Map[Str] = {}
  var sources: List[model.Source] = []
  for name in selected {
    var text = texts.get(name) ?? ""
    if name not in texts {
      let path = paths.get(name) ?? { |_| return Err(error.failure(f"Missing lib file {name} in {directory}")) }
      text = path.read_text()?
    }
    digests[name] = bytes.from_text(text).sha256().hex()
    sources += [model.Source(id: model.FileId(index: sources.len()), name:, text:)]
  }
  let record = selection_record(key, options_text, directory_text, listed, directives, selected, digests)
  if let encoded = encode_select_cache(record) {
    let _ = file.parent().mkdir()
    let _ = file.write_atomic(encoded)
  }
  Ok(sources)
}
