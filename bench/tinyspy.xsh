use src.core.model
use src.emit.printer
use src.parser.parser
use src.project.exports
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
  "internal.ts": printer.Output(
    code: r"""import { assert } from "./utils.js";
import { define } from "./utils.js";
import { defineValue } from "./utils.js";
import { isPromise } from "./utils.js";
import { isType } from "./utils.js";
import { S } from "./constants.js";
export let spies = new Set();
let reset = (state) => { state.called = false; state.callCount = 0; state.calls = []; state.results = []; state.resolves = []; state.next = []; };
let defineState = (spy) => { define(spy, S, { value: { reset: () => reset(spy[S]) } }); return spy[S]; };
export let getInternalState = (spy) => { return (spy[S] || defineState(spy)); };
export function createInternalSpy(cb) { assert(isType('function', cb) || isType('undefined', cb), 'cannot spy on a non-function value'); let fn = function(...args) { const state = getInternalState(fn); state.called = true; state.callCount++; state.calls.push(args); const next = state.next.shift(); if (next) { state.results.push(next); const [type, result] = next; if (type === 'ok') { return result; } throw result; } let result; let type = 'ok'; const resultIndex = state.results.length; if (state.impl) { try { if (new.target) { result = Reflect.construct(state.impl, args, new.target); } else { result = state.impl.apply(this, args); } type = 'ok'; } catch (err) { result = err; type = 'error'; state.results.push([type, err]); throw err; } } let resultTuple = [type, result]; if (isPromise(result)) { result.then((r) => (state.resolves[resultIndex] = ['ok', r]), (e) => (state.resolves[resultIndex] = ['error', e])); } state.results.push(resultTuple); return result; }; defineValue(fn, '_isMockFunction', true); defineValue(fn, 'length', cb ? cb.length : 0); defineValue(fn, 'name', cb ? cb.name || 'spy' : 'spy'); const I = getInternalState(fn); I.reset(); I.impl = cb; return fn; }
export function populateSpy(spy) { const I = getInternalState(spy); if ('returns' in spy) { return; } define(spy, 'returns', { get: () => I.results.map(([, r]) => r) }); (['called', 'callCount', 'results', 'resolves', 'calls', 'reset', 'impl']).forEach((n) => define(spy, n, { get: () => I[n], set: (v) => (I[n] = v) })); defineValue(spy, 'nextError', (error) => { I.next.push(['error', error]); return I; }); defineValue(spy, 'nextResult', (result) => { I.next.push(['ok', result]); return I; }); }""",
    mappings: "AAAA;AAAA;AAAA;AAAA;AAAA;AACA;AAOA;AAEA;AAQA;AAIA;AAkDA;AAiEA",
  ),
  "restoreAll.ts": printer.Output(
    code: "import { spies } from \"./internal.js\";\nexport function restoreAll() { for (let fn of spies) { fn.restore(); } spies.clear(); }",
    mappings: "AAAA;AAEA",
  ),
  "spy.ts": printer.Output(
    code: "import { createInternalSpy } from \"./internal.js\";\nimport { populateSpy } from \"./internal.js\";\nexport function spy(cb) { const spy = createInternalSpy(cb); populateSpy(spy); return spy; }",
    mappings: "AAAA;AAAA;AAOA",
  ),
  "spyOn.ts": printer.Output(
    code: r"""import { createInternalSpy } from "./internal.js";
import { populateSpy } from "./internal.js";
import { spies } from "./internal.js";
import { assert } from "./utils.js";
import { define } from "./utils.js";
import { defineValue } from "./utils.js";
import { isType } from "./utils.js";
import { S } from "./constants.js";
let getDescriptor = (obj, method) => Object.getOwnPropertyDescriptor(obj, method);
let prototype = (fn, val) => { if (val != null && typeof val === 'function' && val.prototype != null) { Object.setPrototypeOf(fn.prototype, val.prototype); } };
export function internalSpyOn(obj, methodName, mock) { assert(!isType('undefined', obj), 'spyOn could not find an object to spy upon'); assert(isType('object', obj) || isType('function', obj), 'cannot spyOn on a primitive value'); let [accessName, accessType] = (() => { if (!isType('object', methodName)) { return [methodName, 'value']; } if ('getter' in methodName && 'setter' in methodName) { throw new Error('cannot spy on both getter and setter'); } if ('getter' in methodName) { return [methodName.getter, 'get']; } if ('setter' in methodName) { return [methodName.setter, 'set']; } throw new Error('specify getter or setter to spy on'); })(); let objDescriptor = getDescriptor(obj, accessName); let proto = Object.getPrototypeOf(obj); let protoDescriptor = proto && getDescriptor(proto, accessName); let originalDescriptor = objDescriptor || protoDescriptor; assert(originalDescriptor || accessName in obj, `${String(accessName)} does not exist`); let ssr = false; if (accessType === 'value' && originalDescriptor && !originalDescriptor.value && originalDescriptor.get) { accessType = 'get'; ssr = true; mock = originalDescriptor.get(); } let origin; if (originalDescriptor) { origin = originalDescriptor[accessType]; } else { if (accessType !== 'value') { origin = () => obj[accessName]; } else { origin = obj[accessName]; } } let reassign = (cb) => { let { value, ...desc } = originalDescriptor || { configurable: true, writable: true }; if (accessType !== 'value') { delete desc.writable; } (desc)[accessType] = cb; define(obj, accessName, desc); }; let restore = () => originalDescriptor ? define(obj, accessName, originalDescriptor) : reassign(origin); if (!mock) { mock = origin; } let fn = createInternalSpy(mock); if (accessType === 'value') { prototype(fn, origin); } const state = fn[S]; defineValue(state, 'restore', restore); defineValue(state, 'getOriginal', () => (ssr ? origin() : origin)); defineValue(state, 'willCall', (newCb) => { state.impl = newCb; return fn; }); reassign(ssr ? () => { prototype(fn, mock); return fn; } : fn); spies.add(fn); return fn; }
export function spyOn(obj, methodName, mock) { const spy = internalSpyOn(obj, methodName, mock); populateSpy(spy); (['restore', 'getOriginal', 'willCall']).forEach((method) => { defineValue(spy, method, spy[S][method]); }); return spy; }""",
    mappings: "AAAA;AAAA;AAAA;AAQA;AAAA;AAAA;AAAA;AACA;AAcA;AAGA;AAOA;AA0IA",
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
var named: Map[model.Parsed] = {}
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
  named[source.name] = parsed
}
let project = exports.Project(named)
for file in files {
  continue unless f"{file}" in named
  let parsed = named[f"{file}"]
  let ready = time.monotonic()?
  let output = printer.emit(parsed, false, exports.proven_bindings(project, parsed))?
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
