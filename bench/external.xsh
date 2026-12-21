use src.core.model
use src.emit.printer
use src.parser.parser
use src.scanner.scanner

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

exit 2 when args.is_empty()
let rows = collect {
  for i in range(args.len()) {
  let file = fp"{args[i]}"
  let text = file.read_text()?
  let source = model.Source(id: model.FileId(i), name: f"{file}", text:)
  let start = time.monotonic()?
  let tokens = token_count(source)
  let scanned = time.monotonic()?
  let parsed = parser.parse(source)
  let finished = time.monotonic()?
  var emitted_bytes = 0
  var emit_ns = 0
  if parsed.diagnostics.is_empty() {
    if let Ok(output) = printer.emit(parsed, false) { emitted_bytes = output.code.byte_len() }
    emit_ns = time.monotonic()? - finished
  }
  yield {file: source.name, bytes: text.byte_len(), tokens: tokens, statements: parsed.statements.len(), diagnostics: parsed.diagnostics.len(), scan_ns: scanned - start, parse_ns: finished - scanned, emit_ns: emit_ns, emitted_bytes: emitted_bytes}
  }
}
print (json.encode(rows)?)
