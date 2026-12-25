use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.program

pure parse(text: Str) -> model.Parsed {
  parser.parse(model.Source(id: model.FileId(0), name: "scripts.ts", text:))
}

pure emitted(text: Str) -> Str {
  let result = printer.emit(parse(text), false)
  if let Ok(output) = result { output.code } else { "emit error" }
}

## A file with no import or export is a script. tsc emits it with a "use strict"; prologue, because strict mode implies alwaysStrict, unless the first statement is already a "use strict" directive in either quote style after decoding escapes. A later directive, another directive first, a directive after a statement and a script with nothing to run all get the prologue, a shebang line stays first, and a module is left as written.
type Printed = {source: Str, code: Str}
for row in [
  Printed(source: "x = 1;", code: "\"use strict\";\nx = 1;"),
  Printed(source: "const a = 1, b = 2;", code: "\"use strict\";\nconst a = 1, b = 2;"),
  Printed(source: "function f() {}", code: "\"use strict\";\nfunction f() { }"),
  Printed(source: "\"use strict\";\nx = 1;", code: "\"use strict\";\nx = 1;"),
  Printed(source: "'use strict';\nx = 1;", code: "'use strict';\nx = 1;"),
  Printed(source: "\"foo\";\nx = 1;", code: "\"use strict\";\n\"foo\";\nx = 1;"),
  Printed(source: "\"foo\";\n\"use strict\";\nx = 1;", code: "\"use strict\";\n\"foo\";\n\"use strict\";\nx = 1;"),
  Printed(source: "x = 1;\n\"use strict\";", code: "\"use strict\";\nx = 1;\n\"use strict\";"),
  Printed(source: "#!/usr/bin/env node\nx = 1;", code: "#!/usr/bin/env node\n\"use strict\";\nx = 1;"),
  Printed(source: "#!/usr/bin/env node\n\"use strict\";\nx = 1;", code: "#!/usr/bin/env node\n\"use strict\";\nx = 1;"),
  Printed(source: "", code: "\"use strict\";"),
  Printed(source: "interface I { a: number }", code: "\"use strict\";"),
  Printed(source: "declare const o: any;\no.f();", code: "\"use strict\";\no.f();"),
  Printed(source: "type T = number;\nx = 1;", code: "\"use strict\";\nx = 1;"),
  Printed(source: "export {};\nx = 1;", code: "x = 1;\nexport {};"),
  Printed(source: "\"use strict\";\nexport const a = 1;", code: "\"use strict\";\nexport const a = 1;"),
  Printed(source: "\"foo\";\nexport const a = 1;", code: "\"foo\";\nexport const a = 1;"),
  Printed(source: "import \"x\";\nx = 1;", code: "import \"x\";\nx = 1;"),
  Printed(source: "const s = \"😀😀😀\";", code: "\"use strict\";\nconst s = \"😀😀😀\";"),
  Printed(source: "const s = \"😀\";\nx = 1;", code: "\"use strict\";\nconst s = \"😀\";\nx = 1;"),
  Printed(source: "x = 1;\ny = 2;", code: "\"use strict\";\nx = 1;\ny = 2;"),
  Printed(source: "let r = 1;", code: "\"use strict\";\nlet r = 1;"),
  Printed(source: "\"\\u0075se strict\";\nx = 1;", code: "\"\\u0075se strict\";\nx = 1;"),
  Printed(source: "\"use\\x20strict\";\nx = 1;", code: "\"use\\x20strict\";\nx = 1;"),
  Printed(source: "\"\\uffff_\";", code: "\"use strict\";\n\"\\uffff_\";"),
] {
  assert parse(row.source).diagnostics.is_empty(), row.source
  assert emitted(row.source) == row.code, row.source
}

## A prologue and a shebang line each add one generated line mapped to the start of the file.
assert printer.emit(parse("x = 1;"), false)?.mappings == "AAAA;AAAA"
assert printer.emit(parse("#!/usr/bin/env node\nx = 1;"), false)?.mappings == "AAAA;AAAA;AACA"
assert printer.emit(parse("'use strict';\nx = 1;"), false)?.mappings == "AAAA;AACA"

## A script that mentions await is not emitted: top-level await outside a module is TS1375.
for source in ["await g();", "for await (const x of y) {}", "const await_free = 1;\nawait g();"] {
  assert emitted(source) == "emit error", source
}
assert emitted("export {};\nawait g();") != "emit error"

## A declaration file is not given a prologue, and a linked module never is.
let declarations = parser.parse(model.Source(id: model.FileId(0), name: "scripts.d.ts", text: "declare const x: number;"))
let declared_code = printer.emit(declarations, false)?.code
assert !declared_code.starts_with("\"use strict\"")
assert printer.emit(parse("x = 1;"), true) is Err(.Unsupported)

print "script tests passed"
