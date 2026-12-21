use src.core.locations
use src.core.model
use src.resolve.resolver

type Row = {text: Str, expected: Str}

# TypeScript 7.1.2 adds TS5095, reports an unknown option or reads another file, or accepts options this table does not list.
const unreproduced = [
  "{\"compilerOptions\":{\"module\":\"AMD\",\"alwaysStrict\":false,\"esModuleInterop\":false,\"allowSyntheticDefaultImports\":false,\"moduleResolution\":\"classic\"}}",
  "{\"compilerOptions\":{\"module\":\"System\"}}",
  "{\"compilerOptions\":{\"module\":\"umd\",\"target\":\"es2020\",\"outFile\":\"\",\"alwaysStrict\":true,\"esModuleInterop\":true,\"moduleResolution\":\"node10\"}}",
  "{\n\t\"compilerOptions\": {\n\t\t\"ModuleResolution\": \"NODE10\",\n\t\t\"TARGET\": \"ES5\"\n\t}\n}",
  "{\"compilerOptions\":{\"target\":\"es5\",\"target\":\"es2020\"}}",
  "{\"compilerOptions\":",
  "{\"compilerOptions\":{\"baseUrl\":\"..\"},\"files\":[\"a.ts\"]}",
  "{\"compilerOptions\":{\"baseUrl\":\"../x\"},\"files\":[\"a.ts\"]}",
  "{\"compilerOptions\":{\"baseUrl\":\"/abs\"},\"files\":[\"a.ts\"]}",
  "{\"compilerOptions\":{\"baseUrl\":\"./a/../b\"},\"files\":[\"a.ts\"]}",
  "{\"compilerOptions\":{\"baseUrl\":\".//\"},\"files\":[\"a.ts\"]}",
  "{\"compilerOptions\":{\"baseUrl\":\"src\\\\x\"},\"files\":[\"a.ts\"]}",
  "{\"compilerOptions\":{\"baseUrl\":\"~/x\"},\"files\":[\"a.ts\"]}",
  "{\"compilerOptions\":{\"baseUrl\":\".\",\"paths\":{\"@/*\":[\"./src/*\"]}},\"files\":[\"a.ts\"]}",
  "{\"compilerOptions\":{\"baseUrl\":\"./src\",\"paths\":{\"@/*\":[\"./src/*\"]}},\"files\":[\"a.ts\"]}",
  "{\"compilerOptions\":{\"baseUrl\":\".\",\"paths\":{}},\"files\":[\"a.ts\"]}",
  "{\"compilerOptions\":{\"baseUrl\":1},\"files\":[\"a.ts\"]}",
  "{\"extends\":\"./base.json\",\"files\":[\"a.ts\"]}",
  "{\"compilerOptions\":{\"lib\":[\"es2020\"]},\"files\":[\"a.ts\"]}",
  "{\"compilerOptions\":{\"types\":[]},\"files\":[\"a.ts\"]}",
  "{\"references\":[],\"files\":[\"a.ts\"]}",
  "{\"files\":[\"a.ts\"],\"bogus\":1}",
  "{\"compilerOptions\":{\"strict\":1}}",
  "{\"compilerOptions\":[]}",
  "{\"compilerOptions\":{\"module\":\"node18\"}}",
  "{\"compilerOptions\":{\"outFile\":false}}",
]

const unreproduced_text = ["TS5095", "TS5109", "TS5110", "TS6046", "TS5024", "TS5023", "TS5025", "TS5069", "TS18002", "TS5083", "TS6053", "=AMD", "=Classic"]

pure render(text: Str) -> Str? {
  guard let removed = resolver.removed_options(text) else { return null }
  var rendered = ""
  var previous = locations.origin
  for item in removed {
    guard let point = locations.locate(text, model.Span(start: item.start, end: item.end), previous) else { return null }
    rendered += f"tsconfig.json({point.line + 1},{point.column + 1}): error {item.code}: {item.message}\n"
    previous = point
  }
  rendered
}

# Each expected text is Microsoft 7.1.2's output for the same tsconfig.json.
let rows = [
  Row(text: "{\n  // c\n  \"compilerOptions\": {\n    \"moduleResolution\": \"Node\", /* x */\n    \"target\": \"es5\",\n    \"outFile\": \"a.js\",\n    \"downlevelIteration\": false,\n  },\n}\n", expected: "tsconfig.json(4,25): error TS5108: Option 'moduleResolution=node10' has been removed. Please remove it from your configuration.\ntsconfig.json(5,15): error TS5108: Option 'target=ES5' has been removed. Please remove it from your configuration.\ntsconfig.json(6,5): error TS5102: Option 'outFile' has been removed. Please remove it from your configuration.\ntsconfig.json(7,5): error TS5102: Option 'downlevelIteration' has been removed. Please remove it from your configuration.\n"),
  Row(text: "{\"compilerOptions\":{\"strict\":true,\"moduleResolution\":\"bundler\",\"target\":\"esnext\",\"module\":\"esnext\"}}", expected: ""),
  Row(text: "{\"compilerOptions\":{\"moduleResolution\":\"node\",\"module\":\"esnext\"}}", expected: "tsconfig.json(1,40): error TS5108: Option 'moduleResolution=node10' has been removed. Please remove it from your configuration.\n"),
  Row(text: "{\"compilerOptions\":{\"module\":\"commonjs\",\"target\":\"es5\",\"esModuleInterop\":false}}", expected: "tsconfig.json(1,50): error TS5108: Option 'target=ES5' has been removed. Please remove it from your configuration.\ntsconfig.json(1,74): error TS5108: Option 'esModuleInterop=false' has been removed. Please remove it from your configuration.\n"),
  Row(text: "{\r\n  /* é */ \"compilerOptions\": {\r\n    \"target\": \"ES5\", // ünï\r\n    \"outFile\": \"x.js\"\r\n  }\r\n}\r\n", expected: "tsconfig.json(3,15): error TS5108: Option 'target=ES5' has been removed. Please remove it from your configuration.\ntsconfig.json(4,5): error TS5102: Option 'outFile' has been removed. Please remove it from your configuration.\n"),
  Row(text: "{\"compilerOptions\":{\"strict\":true,\"moduleResolution\":\"Node10\",\"module\":\"preserve\",\"esModuleInterop\":true,\"allowSyntheticDefaultImports\":true}}", expected: "tsconfig.json(1,54): error TS5108: Option 'moduleResolution=node10' has been removed. Please remove it from your configuration.\n"),
  Row(text: "{\"compilerOptions\":{\"alwaysStrict\":false,\"module\":\"es2022\",\"moduleResolution\":\"node\"},\"files\":[\"a.ts\"]}", expected: "tsconfig.json(1,36): error TS5108: Option 'alwaysStrict=false' has been removed. Please remove it from your configuration.\ntsconfig.json(1,79): error TS5108: Option 'moduleResolution=node10' has been removed. Please remove it from your configuration.\n"),
  Row(text: "{\"compilerOptions\":{\"module\":\"nodenext\",\"moduleResolution\":\"node\"}}", expected: "tsconfig.json(1,60): error TS5108: Option 'moduleResolution=node10' has been removed. Please remove it from your configuration.\n"),
  Row(text: "{\"compilerOptions\":{\"baseUrl\":\".\"},\"files\":[\"a.ts\"]}", expected: "tsconfig.json(1,21): error TS5102: Option 'baseUrl' has been removed. Please remove it from your configuration.\n  Use '\"paths\": {\"*\": [\"./*\"]}' instead.\n"),
  Row(text: "{\"compilerOptions\":{\"baseUrl\":\"./\"},\"files\":[\"a.ts\"]}", expected: "tsconfig.json(1,21): error TS5102: Option 'baseUrl' has been removed. Please remove it from your configuration.\n  Use '\"paths\": {\"*\": [\"./*\"]}' instead.\n"),
  Row(text: "{\"compilerOptions\":{\"baseUrl\":\"./src\"},\"files\":[\"a.ts\"]}", expected: "tsconfig.json(1,21): error TS5102: Option 'baseUrl' has been removed. Please remove it from your configuration.\n  Use '\"paths\": {\"*\": [\"./src/*\"]}' instead.\n"),
  Row(text: "{\"compilerOptions\":{\"baseUrl\":\"src\"},\"files\":[\"a.ts\"]}", expected: "tsconfig.json(1,21): error TS5102: Option 'baseUrl' has been removed. Please remove it from your configuration.\n  Use '\"paths\": {\"*\": [\"./src/*\"]}' instead.\n"),
  Row(text: "{\"compilerOptions\":{\"baseUrl\":\"src/\"},\"files\":[\"a.ts\"]}", expected: "tsconfig.json(1,21): error TS5102: Option 'baseUrl' has been removed. Please remove it from your configuration.\n  Use '\"paths\": {\"*\": [\"./src/*\"]}' instead.\n"),
  Row(text: "{\"compilerOptions\":{\"baseUrl\":\"./src/\"},\"files\":[\"a.ts\"]}", expected: "tsconfig.json(1,21): error TS5102: Option 'baseUrl' has been removed. Please remove it from your configuration.\n  Use '\"paths\": {\"*\": [\"./src/*\"]}' instead.\n"),
  Row(text: "{\"compilerOptions\":{\"baseUrl\":\"\"},\"files\":[\"a.ts\"]}", expected: "tsconfig.json(1,21): error TS5102: Option 'baseUrl' has been removed. Please remove it from your configuration.\n  Use '\"paths\": {\"*\": [\"./*\"]}' instead.\n"),
  Row(text: "{\"compilerOptions\":{\"baseUrl\":\"a/b\"},\"files\":[\"a.ts\"]}", expected: "tsconfig.json(1,21): error TS5102: Option 'baseUrl' has been removed. Please remove it from your configuration.\n  Use '\"paths\": {\"*\": [\"./a/b/*\"]}' instead.\n"),
  Row(text: "{\"compilerOptions\":{\"baseUrl\":\".\"},\"files\":[\"a.ts\"]}", expected: "tsconfig.json(1,21): error TS5102: Option 'baseUrl' has been removed. Please remove it from your configuration.\n  Use '\"paths\": {\"*\": [\"./*\"]}' instead.\n"),
  Row(text: "{\"compilerOptions\":{\"baseUrl\":\".\",\"moduleResolution\":\"node\",\"target\":\"es5\"},\"files\":[\"a.ts\"]}", expected: "tsconfig.json(1,21): error TS5102: Option 'baseUrl' has been removed. Please remove it from your configuration.\n  Use '\"paths\": {\"*\": [\"./*\"]}' instead.\ntsconfig.json(1,54): error TS5108: Option 'moduleResolution=node10' has been removed. Please remove it from your configuration.\ntsconfig.json(1,70): error TS5108: Option 'target=ES5' has been removed. Please remove it from your configuration.\n"),
  Row(text: "{\"compilerOptions\":{\"moduleResolution\":\"node\",\"baseUrl\":\".\",\"outFile\":\"a.js\"},\"files\":[\"a.ts\"]}", expected: "tsconfig.json(1,40): error TS5108: Option 'moduleResolution=node10' has been removed. Please remove it from your configuration.\ntsconfig.json(1,47): error TS5102: Option 'baseUrl' has been removed. Please remove it from your configuration.\n  Use '\"paths\": {\"*\": [\"./*\"]}' instead.\ntsconfig.json(1,61): error TS5102: Option 'outFile' has been removed. Please remove it from your configuration.\n"),
]
for row in rows {
  assert render(row.text) == row.expected
}


for text in unreproduced {
  assert render(text) == null
}

# Each row is a tsconfig.json and Microsoft 7.1.2's output for it. A row with a diagnostic other than TS5102 or TS5108, or one the matrix leaves unreproduced, reads as null.
pure reproduced(expected: Str) -> Bool {
  for marker in unreproduced_text {
    return false when marker in expected
  }
  true
}

var matrix = 0
for line in fp"tests/config-matrix.tsv".lines()? {
  continue when line == ""
  let cells = line.split("\t")
  let expected = cells[1].replace("\\n", with: "\n")
  if reproduced(expected) {
    assert render(cells[0]) == expected
  } else {
    assert render(cells[0]) == null
  }
  matrix += 1
}

assert matrix > 800

# An absent compilerOptions section reports nothing.
assert render("{}") == ""
print "config diagnostics pass"
