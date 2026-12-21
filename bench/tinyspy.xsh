use src.core.model
use src.emit.printer
use src.parser.parser
use src.scanner.scanner

const expected_tokens: Map[Int] = {
  "constants.ts": 10, "index.ts": 35, "internal.ts": 1190, "restoreAll.ts": 32,
  "spy.ts": 132, "spyOn.ts": 1120, "utils.ts": 199,
}
const expected: Map[printer.Output] = {
  "constants.ts": printer.Output(code: "export const S = Symbol.for('tinyspy:spy');", mappings: "AAAA"),
  "index.ts": printer.Output(
    code: "export * from \"./spy.js\";\nexport * from \"./spyOn.js\";\nexport * from \"./restoreAll.js\";\nexport { createInternalSpy } from \"./internal.js\";\nexport { spies } from \"./internal.js\";\nexport { getInternalState } from \"./internal.js\";",
    mappings: "AAAA;AACA;AACA;AACA;AAAA;AAAA",
  ),
  "restoreAll.ts": printer.Output(
    code: "import { spies } from \"./internal.js\";\nexport function restoreAll() { for (let fn of spies) { fn.restore(); } spies.clear(); }",
    mappings: "AAAA;AAEA",
  ),
  "spy.ts": printer.Output(
    code: "import { createInternalSpy } from \"./internal.js\";\nimport { populateSpy } from \"./internal.js\";\nexport function spy(cb) { const spy = createInternalSpy(cb); populateSpy(spy); return spy; }",
    mappings: "AAAA;AAAA;AAOA",
  ),
  "utils.ts": printer.Output(
    code: """export function assert(condition, message) { if (!condition) { throw new Error(message); } }
export function isType(type, value) { return typeof value === type; }
export function isPromise(value) { return value instanceof Promise; }
export function define(obj, key, descriptor) { Object.defineProperty(obj, key, descriptor); }
export function defineValue(obj, key, value) { Object.defineProperty(obj, key, { value }); }""",
    mappings: "AAAA;AAUA;AAIA;AAIA;AAQA",
  ),
}

pure token_count(source: model.Source) -> Int {
  var token = scanner.first(source)
  var count = 0
  var in_template = false
  while token.kind != .End {
    if token.kind == .TemplateHead {
      return -1 when in_template
      in_template = true
    } else if in_template and token.text == "}" {
      token = scanner.re_scan_template_token(token)
      in_template = token.kind == .TemplateMiddle
    } else if in_template and token.text == "{" {
      return -1
    }
    return -1 unless token.end > token.start and token.diagnostics.is_empty()
    count += 1
    token = scanner.scan(token)
  }
  return -1 when in_template or !token.diagnostics.is_empty() or token.end != source.text.byte_len()
  count
}

exit 2 unless args.is_empty()
let files = p"tests/external/tinyspy/src".glob("**/*.ts")?
let baseline = p"tests/external/baseline.jsonl".read_lines()?
exit 1 unless files.len() == 7 and baseline.len() == files.len()
var scan_ns = 0
var parse_ns = 0
var emit_ns = 0
var tokens = 0
var statements = 0
var accepted = 0
var input_bytes = 0
var accepted_bytes = 0
var output_bytes = 0
var mapping_bytes = 0
for i in range(files.len()) {
  let file = files[i]
  let text = file.read_text()?
  let source = model.Source(id: model.FileId(i), name: f"{file}", text:)
  input_bytes += text.byte_len()
  let start = time.monotonic()?
  let count = token_count(source)
  let scanned = time.monotonic()?
  let parsed = parser.parse(source)
  let finished = time.monotonic()?
  scan_ns += scanned - start
  parse_ns += finished - scanned
  guard count == expected_tokens.get(file.name())? else {
    print f"{file} unexpected token count {count}"
    exit 1
  }
  tokens += count
  let row = json.encode({file: source.name, sha256: bytes.from_text(text).sha256().hex(), statements: parsed.statements.len(), diagnostics: [{code: d.code, message: d.message, start: d.span.start, end: d.span.end} for d in parsed.diagnostics]})?
  guard row == baseline[i] else { print f"{file} parser baseline mismatch"; exit 1 }
  if !parsed.diagnostics.is_empty() {
    exit 1 unless parsed.diagnostics[0].category == .Unsupported and parsed.statements.is_empty()
    continue
  }
  accepted += 1
  accepted_bytes += text.byte_len()
  statements += parsed.statements.len()
  let ready = time.monotonic()?
  let output = printer.emit(parsed, false)?
  emit_ns += time.monotonic()? - ready
  guard output == expected.get(file.name())? else {
    print f"{file} emitted code or source map changed"
    exit 1
  }
  output_bytes += output.code.byte_len()
  mapping_bytes += output.mappings.byte_len()
}
exit 1 unless accepted == expected.len()
print (json.encode({
  scan: {accepted: files.len(), unsupported: 0, input_bytes: input_bytes, tokens: tokens, elapsed_ns: scan_ns},
  parse_including_scan: {files: files.len(), accepted: accepted, unsupported: files.len() - accepted, statements: statements, accepted_bytes: accepted_bytes, elapsed_ns: parse_ns},
  emit: {accepted: accepted, skipped_unparsed: files.len() - accepted, input_bytes: accepted_bytes, output_bytes: output_bytes, mapping_bytes: mapping_bytes, elapsed_ns: emit_ns},
})?)
