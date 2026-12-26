##! Complete interpreted scanner transcripts for native compiler qualification.
use src.core.model
use src.scanner.scanner

## One scanner transition and its complete resulting cursor.
export type Observation = {action: Str, cursor: scanner.Cursor}
## One source and its ordered, replayable scanner transitions.
export type Transcript = {source: model.Source, observations: List[Observation]}

## The same flat-template scan path as the Tinyspy benchmark, without a parser.
## Observe both the original token and each contextual re-scan. Malformed tokens
## retain their diagnostics; a non-progressing cursor or nested value template
## is an unsupported driver input rather than a partial successful transcript.
export pure trace(source: model.Source) -> Result[Transcript, Error] {
  var token = scanner.first(source)
  var observations = [Observation("first", token)]
  var in_template = false
  while token.kind != .End {
    if token.kind == .TemplateHead {
      return Err(error.failure("nested template")) when in_template
      in_template = true
    } else if in_template and token.text == "}" {
      token = scanner.re_scan_template_token(token)
      observations += [Observation("template", token)]
      in_template = token.kind == .TemplateMiddle
    } else if in_template and token.text == "{" {
      return Err(error.failure("nested template expression"))
    }
    return Err(error.failure("non-progressing token")) unless token.end > token.start
    let previous = token.end
    token = scanner.scan(token)
    return Err(error.failure("non-progressing scan")) unless token.kind == .End or token.end > previous
    observations += [Observation("scan", token)]
  }
  return Err(error.failure("incomplete scan")) when in_template or token.end != source.text.byte_len()
  Ok(Transcript(source, observations))
}

## Replay ordinary context changes from tests/scanner.xsh, retaining the first
## cursor so a change to a saved state is observable in the transcript.
export pure controls() -> Result[List[Transcript], Error] {
  let shift_source = model.Source(id: model.FileId(0), name: "control:shift", text: ">>>= // @ts-ignore\r\n /* α */ \\u0074ype 'bad\\xZ\\u9?'")
  var mark = scanner.first(shift_source)
  mark.function_depth = 1
  mark.async_context = 1
  mark.loop_depth = 1
  mark.block_depth = 1
  mark.function_scope = [0, 7]
  mark.ambient_depth = 2
  mark.import_types = [model.ImportTypeSite("first", 1), model.ImportTypeSite("second", 3)]
  mark.namespace_body = true
  mark.default_classes = ["Example", "Other"]
  mark.arrow_parameters = true
  mark.void_names = ["voidValue"]
  mark.void_callables = ["voidCall"]
  mark.type_params = ["T"]
  mark.type_aliases = ["Alias"]
  mark.enum_names = ["Choice"]
  mark.value_names = ["value"]
  mark.zero_functions = ["zero"]
  mark.index_named_spans = [model.Span(start: 0, end: 1)]
  mark.index_named_names = ["key"]
  mark.known = {answer: model.Folded(number: 42, text: null), message: model.Folded(number: null, text: "β")}
  mark.labels = ["outer"]
  mark.loop_labels = ["outer"]
  let shift = scanner.re_scan_greater_than_token(mark)
  let word = scanner.scan(shift)
  let bad = scanner.scan(word)
  let drained = scanner.drain(bad)
  let shifts = Transcript(shift_source, [
    Observation("mark", mark), Observation("greater", shift), Observation("scan", word),
    Observation("scan", bad), Observation("drain", drained),
    Observation("scan-drained", scanner.scan(drained)), Observation("rewind", mark),
    Observation("scan-rewind", scanner.scan(mark)),
    Observation("replay", scanner.scan(scanner.re_scan_greater_than_token(mark))),
  ])
  let slash_source = model.Source(id: model.FileId(1), name: "control:slash", text: " /[a/β]\\/x/gi+1")
  let slash = scanner.first(slash_source)
  let literal = scanner.re_scan_slash_token(slash)
  let slashes = Transcript(slash_source, [
    Observation("mark", slash), Observation("slash", literal),
    Observation("scan-slash", scanner.scan(literal)), Observation("rewind", slash),
    Observation("scan-rewind", scanner.scan(slash)),
    Observation("repeat-slash", scanner.re_scan_slash_token(literal)),
  ])
  Ok([
    shifts, slashes,
    trace(model.Source(id: model.FileId(2), name: "control:template", text: r"""`a${x}b${y}c`;"""))?,
    trace(model.Source(id: model.FileId(3), name: "control:unicode-and-errors", text: "#!𐐀\u{2028}β\\u0031 0b2 1e+ ¿ /*"))?,
  ])
}

pure kind_name(kind: scanner.Kind) -> Str {
  match kind {
    scanner.Word => "Word"
    scanner.Integer => "Integer"
    scanner.Numeric => "Numeric"
    scanner.Quoted => "Quoted"
    scanner.TemplateHead => "TemplateHead"
    scanner.TemplateMiddle => "TemplateMiddle"
    scanner.TemplateTail => "TemplateTail"
    scanner.NoSubstitutionTemplate => "NoSubstitutionTemplate"
    scanner.Punctuation => "Punctuation"
    scanner.End => "End"
  }
}

pure category_name(category: model.Category) -> Str {
  match category {
    model.Syntax => "Syntax"
    model.Semantic => "Semantic"
    model.Unsupported => "Unsupported"
    model.Internal => "Internal"
  }
}

pure default_name(form: scanner.DefaultForm) -> Str {
  match form {
    scanner.TypeDefault => "TypeDefault"
    scanner.ClassDefault => "ClassDefault"
    scanner.FunctionDefault => "FunctionDefault"
    scanner.NameDefault => "NameDefault"
    scanner.ValueDefault => "ValueDefault"
    scanner.SpecifierDefault => "SpecifierDefault"
  }
}

## JSON cannot encode the enum-bearing Cursor directly. Record source text once
## and require that every observation preserves it, then emit the tracked cursor
## fields with enum names and nominal file identifiers made explicit.
export pure lines(transcript: Transcript) -> Result[List[Str], Error] {
  let source = transcript.source
  var output = [json.encode({source: {id: source.id.index, name: source.name, text: source.text}})?]
  for observation in transcript.observations {
    let c = observation.cursor
    return Err(error.failure("scanner changed source")) unless c.source == source
    let diagnostics = [{category: category_name(d.category), code: d.code, message: d.message,
      file: d.file.index, span: d.span} for d in c.diagnostics]
    let deferred = [{category: category_name(d.category), code: d.code, message: d.message,
      file: d.file.index, span: d.span} for d in c.deferred]
    let defaults = [{form: default_name(d.form), start: d.start, span: d.span} for d in c.defaults]
    output += [json.encode({action: observation.action, cursor: {
      source: {id: c.source.id.index, name: c.source.name},
      previous_end: c.previous_end, start: c.start, end: c.end,
      kind: kind_name(c.kind), text: c.text, newline: c.newline,
      diagnostics: diagnostics, directives: c.directives, deferred: deferred,
      function_depth: c.function_depth, async_context: c.async_context, arrow_parameters: c.arrow_parameters,
      function_scope: c.function_scope,
      yield_context: c.yield_context, static_block: c.static_block,
      class_depth: c.class_depth, ambient_depth: c.ambient_depth, block_depth: c.block_depth,
      void_names: c.void_names, void_callables: c.void_callables,
      private_uses: c.private_uses, module_level: c.module_level,
      loop_depth: c.loop_depth, labels: c.labels, loop_labels: c.loop_labels,
      switch_depth: c.switch_depth, super_kind: c.super_kind, super_calls: c.super_calls,
      template_breaks: c.template_breaks, escaped_keywords: c.escaped_keywords > 0,
      module_await: c.module_await, defaults: defaults, script: c.script, infers: c.infers,
      bound: c.bound, type_params: c.type_params, type_aliases: c.type_aliases,
      enum_names: c.enum_names, value_names: c.value_names, zero_functions: c.zero_functions,
      index_named_spans: c.index_named_spans, index_named_names: c.index_named_names, known: c.known,
      import_types: c.import_types, namespace_body: c.namespace_body, default_classes: c.default_classes,
      super_key_call: c.super_key_call, super_key_property: c.super_key_property,
    }})?]
  }
  Ok(output)
}

## Load inputs in supplied order after four fixed controls, then append the lexical control. The caller
## chooses files; the scanner and transcript functions themselves remain pure.
export proc corpus(files: List[Path]) [fs, error] -> Result[List[Transcript], Error] {
  var transcripts = controls()?
  for index in range(files.len()) {
    let file = files[index]
    let source = model.Source(id: model.FileId(index + 4), name: f"{file}", text: file.read_text()?)
    transcripts += [trace(source)?]
  }
  # Append the new lexical control after files to retain their existing source IDs.
  transcripts += [trace(model.Source(id: model.FileId(files.len() + 4), name: "control:invalid-characters", text: "#\n#name foo\u{0}+bar;"))?]
  Ok(transcripts)
}
