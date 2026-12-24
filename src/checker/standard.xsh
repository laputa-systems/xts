##! Select standard library files and expand a lib's reference closure.

# Provenance: these rules are ports of tsrs (Apache-2.0, pinned at commit
# 6afe14935b68a2d61e71cbeb7307605a4590d003); the XSH below is original.
#   crates/tsrs_tsoptions/src/enummaps.rs: LIB_MAP, get_lib_file_name,
#     TARGET_TO_LIB_MAP and get_default_lib_file_name.
#   crates/tsrs_core/src/tspath/path.rs: to_file_name_lower_case.
#   crates/tsrs_scanner/src/scanner.rs: iterate_comment_ranges and
#     get_leading_comment_ranges, the leading comment region.
#   crates/tsrs_parser/src/parser_3.rs: get_comment_pragmas, extract_pragmas
#     and process_pragmas_into_fields, the /// <reference lib="..." /> rule.
#   crates/tsrs_compiler/src/filesparser.rs and fileloader.rs: lib reference
#     directives become subtasks and the file walk visits them depth first.

# tsc's LIB_MAP: a lib name to the file that defines it. es6 and es7 are
# aliases, and the esnext.* fallbacks name an earlier release's file.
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

## The default lib file tsc picks for a script target, as get_default_lib_file_name does. es6 and es2015 name lib.es6.d.ts (deliberately not lib.es2015.full.d.ts), esnext names lib.esnext.full.d.ts, and es5 or any other string names lib.d.ts: tsc rejects a target outside its option map and falls back to the default target, whose lib is lib.d.ts, so validating the target name is the caller's job. The comparison ignores case, as tsc's target option does.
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

# Whether a line terminator starts at pos: CR, LF, U+2028 or U+2029.
pure line_break(text: Str, pos: Int) -> Bool {
  let first = byte(text, pos)
  return true when first == 10 or first == 13
  first == 226 and byte(text, pos + 1) == 128 and (byte(text, pos + 2) == 168 or byte(text, pos + 2) == 169)
}

# The byte length of the rune at pos for a rune that is not a line terminator.
pure rune_length(text: Str, pos: Int) -> Int {
  let first = byte(text, pos)
  return 1 when first < 128
  return 2 when first < 224
  return 3 when first < 240
  4
}

# The comments that reach from position 0 through whitespace alone: the leading comment region iterate_comment_ranges scans from 0, which skips a shebang and then whitespace and comments and stops at the first other byte.
pure leading_comments(text: Str) -> List[Str] {
  var pos = 0
  if byte(text, 0) == 35 and byte(text, 1) == 33 {
    pos = 2
    while pos < text.byte_len() and !line_break(text, pos) { pos += rune_length(text, pos) }
  }
  let comments = collect {
    while pos < text.byte_len() {
      let first = byte(text, pos)
      if first == 13 {
        pos += 1
        if byte(text, pos) == 10 { pos += 1 }
      } else if first == 10 {
        pos += 1
      } else if white_length(text, pos) > 0 {
        pos += white_length(text, pos)
      } else if first == 47 and byte(text, pos + 1) == 47 {
        let start = pos
        pos += 2
        while pos < text.byte_len() and !line_break(text, pos) { pos += rune_length(text, pos) }
        yield text.byte_slice(start, pos - start)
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

# End of the spaces and tabs skip_blanks passes.
pure blanks(text: Str, pos: Int) -> Int {
  var at = pos
  while byte(text, at) == 32 or byte(text, at) == 9 { at += 1 }
  at
}

# Whether a byte can be part of a pragma name: ASCII letters and the hyphen.
pure name_byte(value: Int) -> Bool {
  return true when (value >= 65 and value <= 90) or (value >= 97 and value <= 122) or value == 45
  false
}

# The lowercased name of the ASCII letters and hyphens extract_name reads from pos, or "" when none start there.
pure name_at(text: Str, pos: Int) -> Str {
  var at = pos
  while name_byte(byte(text, at)) { at += 1 }
  text.byte_slice(pos, at - pos).lower()
}

# The value inside the quoted string starting at pos, as extract_quoted_string reads it, or null when no quote or closing quote is there.
pure quoted(text: Str, pos: Int) -> Str? {
  let quote = byte(text, pos)
  return null unless quote == 34 or quote == 39
  let mark = if quote == 34 { "\"" } else { "'" }
  let close = text.find(mark, pos + 1) ?? -1
  return null when close < 0
  text.byte_slice(pos + 1, close - pos - 1)
}

# The lib argument of the reference directive this leading comment carries, as extract_pragmas and process_pragmas_into_fields decide it, or null when the comment is not a lib reference directive. Only a single-line comment counts: a multi-line comment carries no reference pragma. A directive is a triple-slash comment whose tag after optional spaces is <reference, case-insensitive, whose arguments are name = "value" pairs of ASCII letters and hyphens, with spaces and tabs allowed around the punctuation and the closing /> optional. A later argument of the same name wins. no-default-lib="true" makes the directive ignored, a types argument outranks lib, and lib outranks path.
pure lib_reference(comment: Str) -> Str? {
  return null unless byte(comment, 0) == 47 and byte(comment, 1) == 47
  var pos = 2
  let triple = byte(comment, pos) == 47
  if triple { pos += 1 }
  pos = blanks(comment, pos)
  return null unless triple and byte(comment, pos) == 60
  return null unless name_at(comment, pos + 1) == "reference"
  pos += 10
  var args: Map[Str] = {}
  while pos <= comment.byte_len() {
    pos = blanks(comment, pos)
    break when byte(comment, pos) == 47 and byte(comment, pos + 1) == 62
    let name = name_at(comment, pos)
    break when name == ""
    pos = blanks(comment, pos + name.byte_len())
    break when byte(comment, pos) != 61
    pos = blanks(comment, pos + 1)
    let value = quoted(comment, pos)
    break when value == null
    args[name] = value
    pos += value.byte_len() + 2
  }
  return null when (args.get("no-default-lib") ?? "") == "true"
  return null when "types" in args
  return args["lib"] when "lib" in args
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

# The depth-first walk of filesparser: visit a lib file, then its reference directives in source order, each before its next sibling. A lib file is visited once, so a cycle stops at the second sight of a file.
pure expand(files: Map[Str], root: Str) -> Closure {
  var order = []
  var missing = []
  var seen: Set[Str] = set.empty()
  var pending = []
  if root in files { pending += [root] }
  while !pending.is_empty() {
    let name = pending[0]
    pending = pending[1..pending.len()]
    if name not in seen {
      seen = seen.add(name)
      order += [name]
      var children = []
      for reference in references(files.get(name) ?? "") {
        let target = lib_file(reference)
        if target == null or target not in files {
          missing += [reference]
          continue
        }
        children += [target]
      }
      pending = children + pending
    }
  }
  Closure(files: order, unresolved: missing)
}

## The ordered, duplicate-free lib file names that root and its reference directives reach: the root, then each referenced lib and its own references before the next reference, as tsc's file loader visits lib subtasks. A reference whose name lib_file does not know, or whose lib file is not in files, is left out; unresolved names those. A root missing from files gives an empty list.
export pure closure(files: Map[Str], root: Str) -> List[Str] {
  expand(files, root).files
}

## The lib names closure leaves out, as written in the directive: each one naming a lib tsc does not know, or a lib file not in files, in the order the directives are read during the walk, once per directive.
export pure unresolved(files: Map[Str], root: Str) -> List[Str] {
  expand(files, root).unresolved
}
