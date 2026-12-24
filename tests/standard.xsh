use src.checker.standard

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

print "standard library tests passed"
