use src.checker.standard
use src.resolve.resolver

# Target to default lib: an absent target is the default target es2026 (lib.es2026.full.d.ts), es6 and es2015 name lib.es6.d.ts, esnext its own full lib, and es5 or an unknown target lib.d.ts.
exit 1 unless standard.default_lib("es5") == "lib.d.ts"
exit 2 unless standard.default_lib("es6") == "lib.es6.d.ts"
exit 3 unless standard.default_lib("es2015") == "lib.es6.d.ts"
exit 4 unless standard.default_lib("es2016") == "lib.es2016.full.d.ts"
exit 5 unless standard.default_lib("es2022") == "lib.es2022.full.d.ts"
exit 6 unless standard.default_lib("es2026") == "lib.es2026.full.d.ts"
exit 7 unless standard.default_lib("esnext") == "lib.esnext.full.d.ts"
exit 8 unless standard.default_lib("ES2022") == "lib.es2022.full.d.ts"
exit 9 unless standard.default_lib("es7") == "lib.d.ts"
exit 10 unless standard.default_lib("es3") == "lib.d.ts"
exit 11 unless standard.default_lib("unknown") == "lib.d.ts"
exit 12 unless standard.default_lib("") == "lib.es2026.full.d.ts"
exit 13 unless standard.default_lib("ES2015") == "lib.es6.d.ts"
exit 14 unless standard.default_lib("es2025") == "lib.es2025.full.d.ts"
exit 15 unless standard.default_lib("esnext") == "lib.esnext.full.d.ts"
exit 16 unless standard.default_lib("ESNEXT") == "lib.esnext.full.d.ts"
exit 17 unless standard.default_lib("es2016") == "lib.es2016.full.d.ts"

# Lib name and lib file name resolution, case-insensitive, from tsc's LIB_MAP.
exit 20 unless standard.lib_file("es2015.promise") == "lib.es2015.promise.d.ts"
exit 21 unless standard.lib_file("lib.es2015.promise.d.ts") == "lib.es2015.promise.d.ts"
exit 22 unless standard.lib_file("ES2015.PROMISE") == "lib.es2015.promise.d.ts"
exit 23 unless standard.lib_file("LIB.ES2015.PROMISE.D.TS") == "lib.es2015.promise.d.ts"
exit 24 unless standard.lib_file("es6") == "lib.es2015.d.ts"
exit 25 unless standard.lib_file("es7") == "lib.es2016.d.ts"
exit 26 unless standard.lib_file("es2026.math") == "lib.es2026.math.d.ts"
exit 27 unless standard.lib_file("decorators") == "lib.decorators.d.ts"
exit 28 unless standard.lib_file("decorators.legacy") == "lib.decorators.legacy.d.ts"
exit 29 unless standard.lib_file("esnext.asynciterable") == "lib.es2018.asynciterable.d.ts"
exit 30 unless standard.lib_file("esnext.symbol") == "lib.es2019.symbol.d.ts"
exit 31 unless standard.lib_file("esnext.bigint") == "lib.es2020.bigint.d.ts"
exit 32 unless standard.lib_file("esnext.weakref") == "lib.es2021.weakref.d.ts"
exit 33 unless standard.lib_file("esnext.object") == "lib.es2024.object.d.ts"
exit 34 unless standard.lib_file("esnext.float16") == "lib.es2025.float16.d.ts"
exit 35 unless standard.lib_file("esnext.array") == "lib.es2026.array.d.ts"
exit 36 unless standard.lib_file("esnext.iterator") == "lib.esnext.iterator.d.ts"
exit 37 unless standard.lib_file("webworker.importscripts") == "lib.webworker.importscripts.d.ts"
exit 38 unless standard.lib_file("lib.esnext.iterator.d.ts") == "lib.esnext.iterator.d.ts"
# Unknown lib names, and lib files outside LIB_MAP, resolve to nothing.
exit 39 unless standard.lib_file("unknown") == null
exit 40 unless standard.lib_file("esnext.full") == null
exit 41 unless standard.lib_file("lib.esnext.full.d.ts") == null
exit 42 unless standard.lib_file("lib.es6.d.ts") == null
exit 43 unless standard.lib_file("lib.d.ts") == null
exit 44 unless standard.lib_file("") == null
exit 45 unless standard.lib_file(" es5 ") == null

# Reference directives: spelling, position, quotes and spacing.
exit 50 unless standard.references("/// <reference lib=\"es2015.promise\" />\nconst p = 1;") == ["es2015.promise"]
exit 51 unless standard.references("///<reference lib=\"es2015.promise\"/>") == ["es2015.promise"]
exit 52 unless standard.references("///\t<reference\tlib = \"es2015.promise\"\t/>") == ["es2015.promise"]
exit 53 unless standard.references("/// <reference lib='es2015.promise' />") == ["es2015.promise"]
exit 54 unless standard.references("/// <REFERENCE LIB=\"es2015.promise\" />") == ["es2015.promise"]
exit 55 unless standard.references("/// <reference lib=\"ES2015.PROMISE\" />") == ["ES2015.PROMISE"]
exit 56 unless standard.references("/// <reference preserve=\"true\" lib=\"es2015.promise\" path=\"x.ts\" />") == ["es2015.promise"]
exit 57 unless standard.references("/// <reference lib=\"es5\" lib=\"es6\" />") == ["es6"]
exit 58 unless standard.references("/// <reference lib=\"es5\" no-default-lib=\"false\" />") == ["es5"]
exit 59 unless standard.references("/// <reference lib=\"es5\"\nconst x = 1;") == ["es5"]
exit 60 unless standard.references("/// <reference lib=\"es5\" /> trailing text") == ["es5"]
exit 61 unless standard.references("#!/usr/bin/env node\n/// <reference lib=\"es5\" />\nconst x = 1;") == ["es5"]
exit 62 unless standard.references("\n\n// header\n/* block */\n/// <reference lib=\"es5\" />\nconst x = 1;") == ["es5"]
exit 63 unless standard.references("\u{00A0}/// <reference lib=\"es5\" />") == ["es5"]
exit 64 unless standard.references("/// <reference lib=\"unknown.lib\" />") == ["unknown.lib"]
exit 65 unless standard.references("/// <reference lib=\"\" />") == [""]
# Multiple directives keep source order and duplicates.
exit 66 unless standard.references("/// <reference lib=\"es2015.symbol\" />\n/// <reference lib=\"es2015.promise\" />\nconst x = 1;") == ["es2015.symbol", "es2015.promise"]
exit 67 unless standard.references("/// <reference lib=\"es2015.promise\" />\n/// <reference lib=\"es2015.promise\" />") == ["es2015.promise", "es2015.promise"]
# Directives that do not count: outside the leading comment region, not triple slash, not a reference, outranked or ignored.
exit 70 unless standard.references("const a = 1;\n/// <reference lib=\"es5\" />") == []
exit 71 unless standard.references("const s = \"/// <reference lib=\\\"es5\\\" />\";") == []
exit 72 unless standard.references("/* /// <reference lib=\"es5\" /> */\nconst x = 1;") == []
exit 73 unless standard.references("//// <reference lib=\"es5\" />\nconst x = 1;") == []
exit 74 unless standard.references("// <reference lib=\"es5\" />\nconst x = 1;") == []
exit 75 unless standard.references("/// <reference path=\"x.ts\" />\nconst x = 1;") == []
exit 76 unless standard.references("/// <reference types=\"node\" lib=\"es5\" />\nconst x = 1;") == []
exit 77 unless standard.references("/// <reference lib=\"es5\" no-default-lib=\"true\" />\nconst x = 1;") == []
exit 78 unless standard.references("/// <reference lib=es5 />\nconst x = 1;") == []
exit 79 unless standard.references("/// <reference library=\"es5\" />\nconst x = 1;") == []
exit 80 unless standard.references("#!/bin/sh /// <reference lib=\"es5\" />\n") == []
exit 81 unless standard.references("") == []
exit 82 unless standard.references("const x = 1;") == []
# A blank prefix, CRLF line ends, an upper-case argument name, a byte order mark and no space before the closing mark.
exit 100 unless standard.references("\n\n/// <reference lib=\"es5\" />\nconst x = 1;") == ["es5"]
exit 101 unless standard.references("/// <reference LIB=\"es5\" />") == ["es5"]
exit 102 unless standard.references("/// <reference lib=\"es5\"/>\r\n/// <reference lib=\"es6\"/>\r\nconst x = 1;") == ["es5", "es6"]
exit 103 unless standard.references("\u{FEFF}/// <reference lib=\"es5\" />") == ["es5"]
exit 104 unless standard.references("\t/// <reference lib=\"es5\" />") == ["es5"]
# U+2028 and a lone CR end a line comment like LF does.
exit 105 unless standard.references("/// <reference lib=\"es5\" />\u{2028}/// <reference lib=\"es6\" />") == ["es5", "es6"]
exit 106 unless standard.references("/// <reference lib=\"es5\" />\r/// <reference lib=\"es6\" />") == ["es5", "es6"]

# Closure over the reference edges: depth first in source order, each lib once.
const graph: Map[Str] = {
  "lib.root.d.ts": "/// <reference lib=\"es2015\" />\n/// <reference lib=\"dom\" />\n",
  "lib.es2015.d.ts": "/// <reference lib=\"es5\" />\n/// <reference lib=\"es2015.core\" />\n",
  "lib.es5.d.ts": "// base\n",
  "lib.es2015.core.d.ts": "// core\n",
  "lib.dom.d.ts": "/// <reference lib=\"es5\" />\n",
}
exit 90 unless standard.closure(graph, "lib.root.d.ts") == ["lib.root.d.ts", "lib.es2015.d.ts", "lib.es5.d.ts", "lib.es2015.core.d.ts", "lib.dom.d.ts"]
exit 91 unless standard.unresolved(graph, "lib.root.d.ts") == []
# References to one lib file are visited once, including through a cycle.
const cycle: Map[Str] = {
  "lib.root.d.ts": "/// <reference lib=\"es2015\" />\n/// <reference lib=\"es5\" />\n/// <reference lib=\"es5\" />\n",
  "lib.es2015.d.ts": "/// <reference lib=\"es5\" />\n",
  "lib.es5.d.ts": "/// <reference lib=\"es2015\" />\n",
}
exit 92 unless standard.closure(cycle, "lib.root.d.ts") == ["lib.root.d.ts", "lib.es2015.d.ts", "lib.es5.d.ts"]
exit 93 unless standard.unresolved(cycle, "lib.root.d.ts") == []
# A lib file name works as a reference, as does a lib name in another case.
const spelled: Map[Str] = {
  "lib.root.d.ts": "/// <reference lib=\"lib.es2015.d.ts\" />\n/// <reference lib=\"LIB.ES2015.CORE.D.TS\" />\n",
  "lib.es2015.d.ts": "// a\n",
  "lib.es2015.core.d.ts": "// b\n",
}
exit 94 unless standard.closure(spelled, "lib.root.d.ts") == ["lib.root.d.ts", "lib.es2015.d.ts", "lib.es2015.core.d.ts"]
# An unknown lib name and a known lib whose file is absent are skipped and reported in encounter order.
const gaps: Map[Str] = {
  "lib.root.d.ts": "/// <reference lib=\"esnext.full\" />\n/// <reference lib=\"es2015\" />\n/// <reference lib=\"esnext.full\" />\n/// <reference lib=\"bogus\" />\n",
}
exit 95 unless standard.closure(gaps, "lib.root.d.ts") == ["lib.root.d.ts"]
exit 96 unless standard.unresolved(gaps, "lib.root.d.ts") == ["esnext.full", "es2015", "esnext.full", "bogus"]
# Gaps are reported in the order the directives are read: a lib file reads all its own directives before its children are visited.
const nested: Map[Str] = {
  "lib.root.d.ts": "/// <reference lib=\"es2015\" />\n/// <reference lib=\"missing.root\" />\n",
  "lib.es2015.d.ts": "/// <reference lib=\"es2015.promis\" />\n/// <reference lib=\"es5\" />\n",
  "lib.es5.d.ts": "// base\n",
}
exit 105 unless standard.closure(nested, "lib.root.d.ts") == ["lib.root.d.ts", "lib.es2015.d.ts", "lib.es5.d.ts"]
exit 106 unless standard.unresolved(nested, "lib.root.d.ts") == ["missing.root", "es2015.promis"]
# The empty lib name is unknown, so a lib reference to it is left out.
const blank: Map[Str] = {
  "lib.root.d.ts": "/// <reference lib=\"\" />\n",
}
exit 107 unless standard.closure(blank, "lib.root.d.ts") == ["lib.root.d.ts"]
exit 108 unless standard.unresolved(blank, "lib.root.d.ts") == [""]
# A directive after code in a lib file adds no edge.
const later: Map[Str] = {
  "lib.root.d.ts": "const x = 1;\n/// <reference lib=\"es5\" />\n",
  "lib.es5.d.ts": "// base\n",
}
exit 97 unless standard.closure(later, "lib.root.d.ts") == ["lib.root.d.ts"]
# A root that is not in files expands to nothing.
exit 98 unless standard.closure(graph, "lib.absent.d.ts") == []
exit 99 unless standard.unresolved(graph, "lib.absent.d.ts") == []

# Program order: lib.d.ts and lib.es6.d.ts first, then LIB_MAP key order, then the rest. Equal ranks keep input order.
exit 110 unless standard.order(["lib.decorators.d.ts", "lib.es5.d.ts", "lib.d.ts", "lib.es6.d.ts", "lib.es2015.promise.d.ts", "other.ts"]) == ["lib.d.ts", "lib.es6.d.ts", "lib.es5.d.ts", "lib.es2015.promise.d.ts", "lib.decorators.d.ts", "other.ts"]
exit 111 unless standard.order(["lib.es6.d.ts", "lib.d.ts"]) == ["lib.es6.d.ts", "lib.d.ts"]
# LIB_MAP key order: es5, es6, es2015, es7, es2016, ..., es2026, esnext, dom, ..., decorators, decorators.legacy.
exit 112 unless standard.order(["lib.es2016.d.ts", "lib.es5.d.ts", "lib.es2015.d.ts"]) == ["lib.es5.d.ts", "lib.es2015.d.ts", "lib.es2016.d.ts"]
exit 113 unless standard.order(["lib.decorators.legacy.d.ts", "lib.decorators.d.ts", "lib.es2026.d.ts", "lib.es5.d.ts"]) == ["lib.es5.d.ts", "lib.es2026.d.ts", "lib.decorators.d.ts", "lib.decorators.legacy.d.ts"]
exit 114 unless standard.order(["lib.es2015.proxy.d.ts", "lib.es2015.promise.d.ts"]) == ["lib.es2015.promise.d.ts", "lib.es2015.proxy.d.ts"]
# Unknown names, full libs and names outside LIB_MAP rank last and keep their input order; the comparison is exact.
exit 115 unless standard.order(["other.ts", "lib.unknown.d.ts", "lib.esnext.full.d.ts", "lib.es2015.full.d.ts", "lib.es5.d.ts"]) == ["lib.es5.d.ts", "other.ts", "lib.unknown.d.ts", "lib.esnext.full.d.ts", "lib.es2015.full.d.ts"]
exit 116 unless standard.order(["lib.ES5.d.ts", "lib.es5.d.ts"]) == ["lib.es5.d.ts", "lib.ES5.d.ts"]
# Duplicates and missing inputs stay as given. A path ranks by its basename.
exit 117 unless standard.order(["lib.es5.d.ts", "lib.es5.d.ts", "other.ts", "other.ts"]) == ["lib.es5.d.ts", "lib.es5.d.ts", "other.ts", "other.ts"]
exit 118 unless standard.order([]) == [] and standard.order(["other.ts"]) == ["other.ts"]
exit 119 unless standard.order(["dir/lib.es5.d.ts", "lib.dom.d.ts"]) == ["dir/lib.es5.d.ts", "lib.dom.d.ts"]
# Order applied to a closure is tsc's --listFiles order.
exit 120 unless standard.order(standard.closure(graph, "lib.root.d.ts")) == ["lib.es5.d.ts", "lib.es2015.d.ts", "lib.dom.d.ts", "lib.es2015.core.d.ts", "lib.root.d.ts"]
# A file named like lib.es6.d.ts or lib.d.ts is a rank-0 root on its own, not through LIB_MAP.
exit 121 unless standard.order(["lib.esnext.full.d.ts", "lib.es6.d.ts", "lib.d.ts"]) == ["lib.es6.d.ts", "lib.d.ts", "lib.esnext.full.d.ts"]

# Load a lib directory: every lib.*.d.ts there, then default_lib(target)'s closure in order(closure) order.
let libs = fs.tempdir()?
libs.write(p"lib.d.ts", "/// <reference lib=\"es2015.core\" />\n/// <reference lib=\"es5\" />\n/// <reference lib=\"nope\" />\ndeclare var x: number;\n")
libs.write(p"lib.es5.d.ts", "/// <reference lib=\"es2015.core\" />\ndeclare var s: number;\n")
libs.write(p"lib.es2015.core.d.ts", "declare var c: number;\n")
libs.write(p"lib.es2015.collection.d.ts", "declare var u: number;\n")
libs.write(p"library.d.ts", "declare var not_lib: number;\n")
libs.write(p"tsc", "binary\n")
let lib_dir = libs.host_path()?
let loaded = standard.load(lib_dir, "es5")?
# The root and two libs are loaded; the unreferenced lib.es2015.collection, library.d.ts and tsc are not, and the unknown nope is ignored.
exit 122 unless loaded.len() == 3
assert [source.name for source in loaded] == ["lib.d.ts", "lib.es5.d.ts", "lib.es2015.core.d.ts"]
assert [source.id.index for source in loaded] == [0, 1, 2]
assert loaded[0].text == "/// <reference lib=\"es2015.core\" />\n/// <reference lib=\"es5\" />\n/// <reference lib=\"nope\" />\ndeclare var x: number;\n"
assert loaded[1].text == "/// <reference lib=\"es2015.core\" />\ndeclare var s: number;\n"
assert loaded[2].text == "declare var c: number;\n"
# The same closure in discovery order puts es2015.core before es5; load gives tsc's program order.
const lib_texts: Map[Str] = {
  "lib.d.ts": "/// <reference lib=\"es2015.core\" />\n/// <reference lib=\"es5\" />\n",
  "lib.es5.d.ts": "/// <reference lib=\"es2015.core\" />\n",
  "lib.es2015.core.d.ts": "",
}
assert standard.closure(lib_texts, "lib.d.ts") == ["lib.d.ts", "lib.es2015.core.d.ts", "lib.es5.d.ts"]
# A target whose default lib root the directory lacks names the root and the directory.
var root_error = ""
if let Err(problem) = standard.load(lib_dir, "") { root_error = problem.message }
exit 123 unless root_error == f"Missing default lib lib.es2026.full.d.ts in {lib_dir}"
var es6_error = ""
if let Err(problem) = standard.load(lib_dir, "es6") { es6_error = problem.message }
exit 124 unless es6_error == f"Missing default lib lib.es6.d.ts in {lib_dir}"
# A referenced lib file the directory lacks names that file.
libs.write(p"lib.es5.d.ts", "/// <reference lib=\"es2015.promise\" />\ndeclare var s: number;\n")
var file_error = ""
if let Err(problem) = standard.load(lib_dir, "es5") { file_error = problem.message }
exit 125 unless file_error == f"Missing lib file lib.es2015.promise.d.ts in {lib_dir}"
libs.close()
# An empty or absent directory has no root and fails naming it, without panicking.
let bare = fs.tempdir()?
let bare_dir = bare.host_path()?
var bare_error = ""
if let Err(problem) = standard.load(bare_dir, "es5") { bare_error = problem.message }
exit 126 unless bare_error == f"Missing default lib lib.d.ts in {bare_dir}"
var absent_error = ""
if let Err(problem) = standard.load(fp"{bare_dir}/absent", "es5") { absent_error = problem.message }
exit 127 unless absent_error == f"Missing default lib lib.d.ts in {bare_dir}/absent"
bare.close()

const selection: Map[Str] = {
  "lib.d.ts": "/// <reference lib=\"dom\" />\n/// <reference lib=\"es5\" />\n",
  "lib.es5.d.ts": "/// <reference lib=\"decorators\" />\n",
  "lib.dom.d.ts": "/// <reference lib=\"es2015\" />\n",
  "lib.es2015.d.ts": "/// <reference lib=\"es5\" />\n/// <reference lib=\"unknown.reference\" />\n",
  "lib.decorators.d.ts": "",
  "lib.es6.d.ts": "/// <reference lib=\"es2015\" />\n",
  "lib.es2015.promise.d.ts": "",
  "lib.es2026.array.d.ts": "/// <reference lib=\"es2015.promise\" />\n",
}
const gap: Map[Str] = {
  "lib.dom.d.ts": "/// <reference lib=\"missing.unknown\" />\n/// <reference lib=\"es5\" />\n",
}
const unknown_only: Map[Str] = {
  "lib.dom.d.ts": "/// <reference lib=\"bogus.nope\" />\n/// <reference lib=\"\" />\n",
}
# Library selection: noLib selects nothing; an explicit lib selects the union of its roots' reference closures; an empty lib selects the target's default lib closure. The explicit lib orders below match tsc 7.1.2 --lib es5,dom and --lib dom,es5, which rank-sort explicit roots rather than keeping input order, and --lib es2015.promise adds no default lib.
pure configured(target: Str, lib: List[Str], no_lib = false) -> resolver.LibraryOptions {
  resolver.LibraryOptions(target:, lib:, no_lib:)
}

pure chosen(files: Map[Str], config: resolver.LibraryOptions) -> List[Str] {
  match standard.select(files, config) {
    Ok(names) => names
    Err(reason) => [f"error: {reason}"]
  }
}

pure rejected(files: Map[Str], config: resolver.LibraryOptions) -> Str {
  match standard.select(files, config) {
    Ok(names) => f"selected {names.len()}"
    Err(reason) => reason
  }
}

# The default lib root for es5 expands through dom, es2015, es5 and decorators; the unknown reference is ignored and order() ranks es5 before es2015 before dom.
exit 128 unless chosen(selection, configured("es5", [])) == ["lib.d.ts", "lib.es5.d.ts", "lib.es2015.d.ts", "lib.dom.d.ts", "lib.decorators.d.ts"]
# The es2015 target root lib.es6.d.ts ranks first, then the closure by rank.
exit 129 unless chosen(selection, configured("es2015", [])) == ["lib.es6.d.ts", "lib.es5.d.ts", "lib.es2015.d.ts", "lib.decorators.d.ts"]
# Multiple explicit libs select the union of their closures, deduplicated and rank-sorted.
exit 130 unless chosen(selection, configured("es5", ["es5", "dom"])) == ["lib.es5.d.ts", "lib.es2015.d.ts", "lib.dom.d.ts", "lib.decorators.d.ts"]
exit 131 unless chosen(selection, configured("es5", ["dom", "es5"])) == chosen(selection, configured("es5", ["es5", "dom"]))
# An explicit lib does not add the default lib: only that lib's closure is selected.
exit 132 unless chosen(selection, configured("es5", ["es2015.promise"])) == ["lib.es2015.promise.d.ts"]
exit 133 unless chosen(selection, configured("es5", ["es5", "es2015.promise"])) == ["lib.es5.d.ts", "lib.es2015.promise.d.ts", "lib.decorators.d.ts"]
# An explicit root's closure expands its references, then order() moves the lower-ranked referenced lib before the root.
exit 134 unless chosen(selection, configured("es5", ["esnext.array"])) == ["lib.es2015.promise.d.ts", "lib.es2026.array.d.ts"]
# Explicit names are case-insensitive and accept a full lib file name.
exit 135 unless chosen(selection, configured("es5", ["ES2015.Promise"])) == ["lib.es2015.promise.d.ts"]
exit 136 unless chosen(selection, configured("es5", ["LIB.ES2015.PROMISE.D.TS"])) == ["lib.es2015.promise.d.ts"]
exit 144 unless chosen(selection, configured("es5", ["es5", "es5"])) == ["lib.es5.d.ts", "lib.decorators.d.ts"]
# noLib selects nothing, with an explicit lib or the default lib.
exit 137 unless chosen(selection, configured("es5", ["es5"], true)) == []
exit 138 unless chosen(selection, configured("", [], true)) == []
# An unknown explicit lib name is rejected lowercased; a missing root or referenced known lib names the file.
exit 139 unless rejected(selection, configured("es5", ["es5", "ES2015.Bogus"])) == "Unknown lib name es2015.bogus"
exit 140 unless rejected(selection, configured("es5", ["esnext.iterator"])) == "Missing lib file lib.esnext.iterator.d.ts"
exit 141 unless rejected(selection, configured("", [])) == "Missing default lib lib.es2026.full.d.ts"
exit 142 unless rejected(gap, configured("es5", ["dom"])) == "Missing lib file lib.es5.d.ts"
# A reference lib_file does not know is ignored, not an error.
exit 143 unless chosen(unknown_only, configured("es5", ["dom"])) == ["lib.dom.d.ts"]
# Each root is expanded once: a later explicit lib whose file is missing fails naming that root after earlier roots validate.
exit 158 unless rejected(selection, configured("es5", ["esnext.array", "esnext.iterator"])) == "Missing lib file lib.esnext.iterator.d.ts"

# Select from a lib directory under .work/tmp: lib*.d.ts files whose basename starts with lib., with ids in selection order.
p".work/tmp".mkdir()
let option_dir = fs.tempdir_in(p".work/tmp")?
option_dir.write(p"lib.d.ts", "/// <reference lib=\"dom\" />\n/// <reference lib=\"es5\" />\n")
option_dir.write(p"lib.es5.d.ts", "/// <reference lib=\"decorators\" />\n")
option_dir.write(p"lib.dom.d.ts", "/// <reference lib=\"es2015\" />\n")
option_dir.write(p"lib.es2015.d.ts", "/// <reference lib=\"es5\" />\n/// <reference lib=\"nope\" />\n")
option_dir.write(p"lib.decorators.d.ts", "declare var d: number;\n")
option_dir.write(p"lib.es6.d.ts", "/// <reference lib=\"es2015\" />\n")
option_dir.write(p"lib.es2015.promise.d.ts", "declare var p: number;\n")
option_dir.write(p"library.d.ts", "declare var not_lib: number;\n")
option_dir.write(p"tsc", "binary\n")
let option_path = option_dir.host_path()?
let default_selection = standard.load_options(option_path, configured("es5", []))?
exit 145 unless [source.name for source in default_selection] == ["lib.d.ts", "lib.es5.d.ts", "lib.es2015.d.ts", "lib.dom.d.ts", "lib.decorators.d.ts"]
exit 146 unless [source.id.index for source in default_selection] == [0, 1, 2, 3, 4]
assert default_selection[0].text == "/// <reference lib=\"dom\" />\n/// <reference lib=\"es5\" />\n"
assert default_selection[4].text == "declare var d: number;\n"
let explicit_selection = standard.load_options(option_path, configured("es5", ["es5", "dom"]))?
exit 147 unless [source.name for source in explicit_selection] == ["lib.es5.d.ts", "lib.es2015.d.ts", "lib.dom.d.ts", "lib.decorators.d.ts"]
exit 148 unless [source.id.index for source in explicit_selection] == [0, 1, 2, 3]
assert explicit_selection[0].text == "/// <reference lib=\"decorators\" />\n"
assert explicit_selection[3].text == "declare var d: number;\n"
let reversed_selection = standard.load_options(option_path, configured("es5", ["dom", "es5"]))?
exit 149 unless [source.name for source in reversed_selection] == [source.name for source in explicit_selection]
let promise_selection = standard.load_options(option_path, configured("es5", ["es5", "es2015.promise"]))?
exit 150 unless [source.name for source in promise_selection] == ["lib.es5.d.ts", "lib.es2015.promise.d.ts", "lib.decorators.d.ts"]
exit 151 unless [source.id.index for source in promise_selection] == [0, 1, 2]
let es6_selection = standard.load_options(option_path, configured("es2015", []))?
exit 152 unless [source.name for source in es6_selection] == ["lib.es6.d.ts", "lib.es5.d.ts", "lib.es2015.d.ts", "lib.decorators.d.ts"]
let no_lib_selection = standard.load_options(option_path, configured("es5", ["es5"], true))?
exit 153 unless no_lib_selection == []
var options_unknown = ""
if let Err(problem) = standard.load_options(option_path, configured("es5", ["ES2015.Bogus"])) { options_unknown = problem.message }
exit 154 unless options_unknown == f"Unknown lib name es2015.bogus in {option_path}"
var options_missing = ""
if let Err(problem) = standard.load_options(option_path, configured("es5", ["esnext.iterator"])) { options_missing = problem.message }
exit 155 unless options_missing == f"Missing lib file lib.esnext.iterator.d.ts in {option_path}"
var options_root = ""
if let Err(problem) = standard.load_options(option_path, configured("", [])) { options_root = problem.message }
exit 156 unless options_root == f"Missing default lib lib.es2026.full.d.ts in {option_path}"
option_dir.write(p"lib.es2015.promise.d.ts", "/// <reference lib=\"es2015.collection\" />\n")
var options_reference = ""
if let Err(problem) = standard.load_options(option_path, configured("es5", ["es5", "es2015.promise"])) { options_reference = problem.message }
exit 157 unless options_reference == f"Missing lib file lib.es2015.collection.d.ts in {option_path}"
option_dir.close()

print "standard library tests passed"
