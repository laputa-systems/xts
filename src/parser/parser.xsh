##! Parse the supported identity program subset.
use src.checker.entry
use src.checker.environment
use src.checker.suggest
use src.core.constants
use src.core.model
use src.parser.regexp
use src.scanner.scanner

const reserved_words = [
    "break",
    "case",
    "catch",
    "class",
    "const",
    "continue",
    "debugger",
    "default",
    "delete",
    "do",
    "else",
    "export",
    "extends",
    "false",
    "finally",
    "for",
    "function",
    "if",
    "import",
    "in",
    "instanceof",
    "new",
    "null",
    "return",
    "super",
    "switch",
    "this",
    "throw",
    "true",
    "try",
    "typeof",
    "var",
    "void",
    "while",
    "with",
    "enum",
]

const unary_precedence = 12
const decorator_precedence = 101

const operator_leads = ["+", "-", "*", "/", "%", "<", ">", "&", "|", "^", "=", "!", "~", "?", "+=", "-="]

const chain_none = 0

const chain_open = 1

const chain_asserted = 2

const await_none = 0

const in_script = "script:"

const in_module = "module:"

const await_body = 1

const await_parameters = 2

const await_module = 3

const super_outside = 0

const await_static = 4

const await_script = 5

const yield_none = 0

const yield_body = 1

const yield_parameters = 2

const super_base_member = 1

const super_base_constructor = 2

const super_derived_member = 3

const super_derived_constructor = 4

const super_object_member = 5

const super_null_constructor = 7

const type_arguments_none = 0

const type_arguments_found = 1

const type_arguments_unknown = 2

const statement_words = ["return", "if", "else", "for", "while", "do", "switch", "case", "default", "break", "continue", "throw", "try", "catch", "finally", "function", "class", "export", "yield", "await", "delete", "var", "let", "const", "with", "debugger", "in", "instanceof", "as", "satisfies"]

const type_prefix_words = ["keyof", "typeof", "readonly", "unique", "infer", "new", "abstract", "asserts", "is"]

# The byte after a word token when trivia can follow: space, tab, newline, comment, `=` or non-ASCII.
const trivia_bytes = [9, 10, 11, 12, 13, 32, 47, 61]
# The same with `:` instead of `=`, for the `:` that can follow a word as a label.
const colon_bytes = [9, 10, 11, 12, 13, 32, 47, 58]
# The three word tokens that are literals.
const literal_words = ["true", "false", "null"]
const strict_reserved = ["implements", "interface", "let", "package", "private", "protected", "public", "static", "yield"]
const object_modifiers = ["public", "private", "protected", "static", "readonly", "abstract", "declare", "override", "accessor", "export"]
const property_modifiers = ["public", "private", "protected", "override", "readonly"]

const type_modifiers = ["public", "private", "protected", "static", "readonly", "abstract", "async", "declare", "override", "accessor", "in", "out", "export", "default", "const"]

const misplaced_modifiers = ["public", "private", "protected", "static", "abstract", "async", "declare", "override"]

const stray_modifiers = ["const", "export", "in", "out"]

const member_modifiers = [@stray_modifiers, "public", "private", "protected", "readonly", "static", "override", "declare", "abstract", "accessor", "async", "get", "set"]

const predefined_types = ["any", "unknown", "never", "void", "null", "undefined", "number", "string", "boolean", "symbol", "bigint", "object"]

const decorator_primitive_types = ["number", "string", "boolean", "symbol", "bigint", "void", "null", "undefined", "never"]

const valid_index_names = ["string", "number", "symbol"]

const invalid_index_names = ["boolean", "any", "unknown", "object", "bigint", "null", "undefined", "void", "never"]

const satisfies_primitive_types = ["number", "string", "boolean", "bigint", "symbol", "null", "undefined", "void", "never", "object"]

const well_known_symbols = [
  "asyncDispose", "asyncIterator", "dispose", "hasInstance", "isConcatSpreadable", "iterator",
  "match", "matchAll", "metadata", "replace", "search", "species", "split", "toPrimitive", "toStringTag", "unscopables",
]

const expression_continuations = [";", "}", ")", "]", ",", "=", "(", "[", ".", "?.", "+", "-", "*", "/", "%", "**", "<", ">", "<=", ">=", "<<", ">>", ">>>", "==", "===", "!=", "!==", "&", "|", "^", "&&", "||", "??", "?", ":", "=>", "!", "~", "+=", "-=", "*=", "/=", "%=", "**=", "<<=", ">>=", ">>>=", "&=", "|=", "^=", "&&=", "||=", "??="]

const parameter_keywords = ["break", "case", "catch", "class", "continue", "debugger", "delete", "do", "else", "extends", "finally", "for", "function", "if", "instanceof", "return", "super", "switch", "throw", "try", "var", "enum", "with", "while"]

const import_reserved_words = ["break", "case", "catch", "const", "continue", "debugger", "default", "do", "else", "export", "extends", "finally", "for", "if", "import", "in", "instanceof", "return", "switch", "throw", "try", "var", "while", "with", "enum"]
const statement_modifiers = ["accessor", "public", "private", "protected", "static", "readonly"]

const statement_modifier_words = ["accessor", "abstract", "async", "declare", "override", "private", "protected", "public", "readonly", "static"]

const declaration_starters = ["var", "let", "const", "function", "class", "enum", "using", "await", "interface", "type", "defer", "source", "module", "namespace", "abstract", "accessor", "async", "declare", "private", "protected", "public", "readonly", "static", "global", "import", "export"]
const namespace_export_tolerated = ["export", "public", "private", "protected", "static", "readonly", "accessor", "declare", "abstract", "async", "using", "await", "const", "let", "var", "function", "class", "enum", "interface", "type", "namespace", "module", "import", "global"]
const class_member_keywords = ["break", "case", "catch", "class", "const", "continue", "debugger", "default", "delete", "do", "else", "enum", "export", "extends", "false", "finally", "for", "function", "if", "import", "in", "instanceof", "new", "null", "return", "super", "switch", "this", "throw", "true", "try", "typeof", "var", "void", "while", "with", "implements", "interface", "let", "package", "private", "protected", "public", "static", "yield", "abstract", "accessor", "as", "asserts", "assert", "any", "async", "await", "boolean", "constructor", "declare", "infer", "intrinsic", "is", "keyof", "module", "namespace", "never", "out", "readonly", "require", "number", "object", "satisfies", "string", "symbol", "type", "undefined", "unique", "unknown", "using", "from", "global", "bigint", "override", "of", "defer", "source"]
const modifier_kind_words = ["abstract", "accessor", "async", "const", "declare", "default", "export", "in", "out", "override", "private", "protected", "public", "readonly", "static"]
const class_member_modifier_words = ["public", "private", "protected", "readonly", "override", "static", "accessor"]

pure identifier(name: Str) -> Bool {
  name not in reserved_words
}

pure reject(state: scanner.Cursor, syntax: Bool) -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  var s = state
  var category = model.Unsupported
  var code = "unsupported"
  var message = "Unsupported syntax"
  if syntax {
    category = .Syntax
    code = "TS1005"
    message = "')' expected."
  }

  s.diagnostics += [
    model.Diagnostic(
      category:,
      code:,
      message:,
      file: s.source.id,
      span: model.Span(start: s.start, end: s.end),
    ),
  ]
  s
}

pure escaped_keyword(state: scanner.Cursor) -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  var s = state
  s.diagnostics += [
    model.Diagnostic(
      category: .Syntax,
      code: "TS1260",
      message: "Keywords cannot contain escape characters.",
      file: s.source.id,
      span: model.Span(start: s.start, end: s.end),
    ),
  ]
  s
}

pure expect(state: scanner.Cursor, expected: Str) -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  return reject(state, false) when state.text != expected
  return scanner.scan(state) when state.end - state.start == expected.byte_len()
  return reject(state, false) unless state.kind == .Word
  scanner.scan(escaped_keyword(state))
}

pure expect_token(state: scanner.Cursor, expected: Str) -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  return fail_token(state, "TS1005", f"'{expected}' expected.") when state.text != expected
  scanner.scan(state)
}

pure expect_syntax(state: scanner.Cursor, expected: Str, message = "") -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  return fail_token(state, "TS1005", if message == "" { f"'{expected}' expected." } else { message }) when state.text != expected
  expect(state, expected)
}

pure top_level_await(state: scanner.Cursor) -> Int {
  if state.context.script { await_script } else { await_module }
}

pure reserved_expression_start(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word and state.text in reserved_words
  if state.text in ["class", "delete", "false", "function", "in", "instanceof", "new", "null", "super", "this", "true", "typeof", "void"] { return true }
  state.text == "import" and scanner.scan(state).text in ["(", ".", "<"]
}

pure arrow_statement_word(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word
  if state.text in ["var", "enum", "if", "do", "while", "for", "continue", "break", "return", "with", "switch", "throw", "try", "debugger", "catch", "finally", "const"] { return true }
  return false if reserved_expression_start(state)
  if state.text == "export" {
    let next = scanner.scan(state)
    return true when next.text in ["{", "*", "=", "default", "as", "@", "var", "let", "const", "function", "class", "enum"]
    return true when next.text == "type" and (scanner.scan(next).text in ["{", "*"] or (scanner.scan(next).kind == .Word and !scanner.scan(next).newline))
    return declaration_ahead(next)
  }
  if state.text == "import" {
    let next = scanner.scan(state)
    return next.kind in [scanner.Word, scanner.Quoted] or next.text in ["*", "{"]
  }
  false
}

pure reserved_use(state: scanner.Cursor, token: scanner.Cursor) -> scanner.Cursor {
  return state when token.context.ambient_depth > 0
  let text = token.text
  if text in strict_reserved {
    return postpone(state, token.start, token.end, "TS1213", f"Identifier expected. '{text}' is a reserved word in strict mode. Class definitions are automatically in strict mode.") when token.context.class_depth > 0
    let used = postpone(state, token.start, token.end, in_script + "TS1212", f"Identifier expected. '{text}' is a reserved word in strict mode.")
    return postpone(used, token.start, token.end, in_module + "TS1214", f"Identifier expected. '{text}' is a reserved word in strict mode. Modules are automatically in strict mode.")
  }
  return state unless text == "await"
  return postpone(state, token.start, token.end, "TS1359", "Identifier expected. 'await' is a reserved word that cannot be used here.") when token.context.async_context in [await_body, await_parameters, await_static]
  return postpone(state, token.start, token.end, in_module + "TS1262", "Identifier expected. 'await' is a reserved word at the top-level of a module.") when token.context.async_context == await_module
  state
}

pure name_token(state: scanner.Cursor) -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  return reject(state, false) when state.kind != .Word or ! identifier(state.text)
  reserved_use(scanner.scan(state), state)
}

pure string_export_name(state: scanner.Cursor) -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  if state.kind == .Quoted {
    return reject(state, false) when "\\" in state.text or state.text.byte_slice(1, state.text.byte_len() - 2) == "default"
    return scanner.scan(state)
  }
  return fail_token(state, "TS1003", "Identifier expected.") when state.kind != .Word
  scanner.scan(state)
}

pure module_export_name(state: scanner.Cursor) -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  return reject(state, false) when state.kind != .Word
  scanner.scan(state)
}

pure written_word(state: scanner.Cursor) -> Str {
  return state.source.text.byte_slice(state.start, state.end - state.start) when state.kind == .Word and state.end - state.start != state.text.byte_len()
  state.text
}

type Reference = {cursor: scanner.Cursor, ref: model.TypeRef}

pure reference(state: scanner.Cursor) -> Reference {
  var s = name_token(state)
  if state.context.record_sites and s.text != "." and state.kind == .Word and state.diagnostics.is_empty() and state.text != "" and state.text not in reserved_words and state.text not in predefined_types and state.text.byte_len() == state.end - state.start {
    s.context.type_refs = s.context.type_refs.push(model.TypeRefSite(span: model.Span(start: state.start, end: state.end), name: state.text, param: state.text in state.context.active_type_params))
  }
  var argument = ""
  if s.text == "<" {
    s = expect(s, "<")
    argument = s.text
    s = expect(name_token(s), ">")
  }

  Reference(cursor: s, ref: model.TypeRef(name: state.text, argument:))
}

type Annotation = {cursor: scanner.Cursor, targets: List[model.TypeRef]}

pure annotation_literal(literal: model.LiteralType) -> Str {
  if let .StringLiteral(raw) = literal { return raw }
  if let .NumberLiteral(text) = literal { return text }
  if let .BooleanLiteral(flag) = literal { return if flag { "true" } else { "false" } }
  "null"
}

pure annotation_list(state: scanner.Cursor) -> Annotation {
  var s = state
  let targets = collect {
    while s.diagnostics.is_empty() {
      if s.text == "null" {
        yield model.TypeRef(name: "null", argument: "")
        s = expect(s, "null")
      } else {
        let literal = literal_type(s)
        if literal != null {
          yield model.TypeRef(name: annotation_literal(literal), argument: "")
          s = scanner.scan(s)
        } else {
          let target = reference(s)
          yield target.ref
          s = target.cursor
        }
      }
      break when s.text != "|"
      s = expect(s, "|")
    }
  }
  Annotation(cursor: s, targets:)
}

type ParsedInterface = {cursor: scanner.Cursor, kind: model.Kind}

pure source_interface(state: scanner.Cursor, exported: Bool, name: Str, annotation: Str) -> ParsedInterface {
  var s = expect(state, "{")
  if annotation == "" and (s.text == "(" or s.text == "<" or s.text == "new") {
    return ambient_interface(state, exported)
  }
  var named = []
  let properties = collect {
    while s.diagnostics.is_empty() and s.text != "}" {
      let field = s.text
      if annotation == "" and field in named { s = reject(s, false); break }
      named += [field]
      s = module_export_name(s)
      return ambient_interface(state, exported) when annotation == "" and s.text == "?"
      let target = reference(expect(s, ":"))
      return ambient_interface(state, exported) when annotation == "" and target.cursor.text in ["|", "&"]
      yield model.Property(field, target.ref)
      s = target.cursor
      if s.text in [";", ","] and s.diagnostics.is_empty() {
        s = scanner.scan(s)
      } else if s.text != "}" and ! s.newline {
        s = reject(s, false)
      }
    }
  }
  if annotation == "" {
    if properties.is_empty() { s = reject(s, false) }
    return ParsedInterface(s, .Interface(model.Shape(properties, exported)))
  }
  if ! supported_generic(properties, name, annotation) { s = reject(s, false) }
  ParsedInterface(s, .Generic(model.Shape(properties, exported)))
}

pure literal_type(s: scanner.Cursor) -> model.LiteralType? {
  return null unless s.diagnostics.is_empty()
  return .StringLiteral(s.text) when s.kind == .Quoted
  return .NumberLiteral(s.text) when s.kind == .Integer and ! rx"^0[0-9]".matches(s.text)
  if s.kind == .Word and s.text.byte_len() == s.end - s.start {
    return .BooleanLiteral(s.text == "true") when s.text in ["true", "false"]
    return .NullLiteral when s.text == "null"
  }
  null
}

pure simple_reference(target: model.SignatureType) -> model.TypeRef? {
  if let .NamedType(path, arguments) = target {
    return null unless path.len() == 1 and identifier(path[0])
    return model.TypeRef(name: path[0], argument: "") when arguments.is_empty()
    return null unless arguments.len() == 1
    if let .NamedType(nested, parameters) = arguments[0] {
      return null unless nested.len() == 1 and parameters.is_empty() and identifier(nested[0])
      return model.TypeRef(name: path[0], argument: nested[0])
    }
  }
  null
}

pure ambient_binding(binding: model.VariableKind, exported: Bool, target: model.SignatureType) -> model.Kind {
  var alternatives = [target]
  if let .UnionType(types) = target { alternatives = types }
  let targets = collect {
    for alternative in alternatives {
      if alternative == .LiteralTypeNode(.NullLiteral) {
        yield model.TypeRef(name: "null", argument: "")
        continue
      }
      guard let ref = simple_reference(alternative) else { return .AmbientTyped(binding, exported, target) }
      yield ref
    }
  }
  (.Ambient(model.Variable(binding:, exported:, targets:)))
}

pure ambient_interface(state: scanner.Cursor, exported: Bool) -> ParsedInterface {
  var s = state
  let bases = collect {
    if s.text == "extends" {
      s = expect(s, "extends")
      while s.diagnostics.is_empty() {
        let parent = reference(s)
        yield parent.ref
        s = parent.cursor
        break when s.text != ","
        let comma = s
        s = expect(s, ",")
        if s.text == "{" { s = fail_token(comma, "TS1009", "Trailing comma not allowed."); break }
      }
    }
  }
  let body = object_members(s, 0, literal: false)
  s = body.cursor
  let elements = body.elements
  if bases.is_empty() {
    if let shape = required_shape(elements, exported) {
      return ParsedInterface(s, .Interface(shape))
    }
  }
  ParsedInterface(s, .AmbientInterface(model.InterfaceDeclaration(exported:, bases:, members: elements)))
}

type ObjectMembers = {cursor: scanner.Cursor, elements: List[model.InterfaceMember]}

type ParsedMembers = {cursor: scanner.Cursor, members: List[model.InterfaceMember], named: model.Span? = null}

type LooseSignature = {cursor: scanner.Cursor, signature: model.Signature, implicit: Bool}

type MemberName = {cursor: scanner.Cursor, name: Str, path: List[Str] = []}

pure exact_word(s: scanner.Cursor) -> Bool {
  s.kind == .Word and s.end - s.start == s.text.byte_len()
}

pure property_name_start(s: scanner.Cursor) -> Bool {
  s.kind == .Word or s.kind == .Quoted or s.kind == .Integer or s.kind == .Numeric
}

pure modifier_ahead(s: scanner.Cursor) -> Bool {
  return false unless exact_word(s) and s.text in type_modifiers and s.diagnostics.is_empty()
  let next = scanner.scan(s)
  return false when next.newline
  next.text in ["[", "{", "*"] or ellipsis_ahead(next) or property_name_start(next)
}

pure accessor_ahead(s: scanner.Cursor) -> Bool {
  return false unless exact_word(s) and s.text in ["get", "set"] and s.diagnostics.is_empty()
  let next = scanner.scan(s)
  next.text in ["[", "{", "*"] or ellipsis_ahead(next) or property_name_start(next)
}

pure object_modifier_ahead(s: scanner.Cursor) -> Bool {
  return false unless exact_word(s) and s.text in object_modifiers and s.diagnostics.is_empty()
  let next = scanner.scan(s)
  (s.text == "static" or !next.newline) and (next.text in ["[", "*"] or property_name_start(next))
}

pure object_accessor_ahead(s: scanner.Cursor) -> Bool {
  return false unless exact_word(s) and s.text in ["get", "set"] and s.diagnostics.is_empty()
  let next = scanner.scan(s)
  next.text in ["[", "#"] or property_name_start(next)
}

pure accessor_grammar(state: scanner.Cursor, name: scanner.Cursor, first: scanner.Cursor, function: model.FunctionValue, getter: Bool) -> scanner.Cursor {
  return postpone(state, name.start, name.end, "TS1094", "An accessor cannot have type parameters.") unless function.type_parameters.is_empty()
  let parameters = function.parameters
  let receiver = !parameters.is_empty() and parameters[0].kind == .ThisParameter
  let counted = if receiver { parameters.len() - 1 } else { parameters.len() }
  if getter {
    return postpone(state, name.start, name.end, "TS1054", "A 'get' accessor cannot have parameters.") when counted != 0
  } else if counted != 1 and !(receiver and counted == 0) {
    return postpone(state, name.start, name.end, "TS1049", "A 'set' accessor must have exactly one parameter.")
  }
  return postpone(state, first.start, first.end, "TS2784", "'get' and 'set' accessors cannot declare 'this' parameters.") when receiver
  return state when getter
  return postpone(state, name.start, name.end, "TS1095", "A 'set' accessor cannot have a return type annotation.") when function.result != null
  let value = parameters[0]
  return postpone(state, first.start, first.start + 3, "TS1053", "A 'set' accessor cannot have rest parameter.") when value.kind == .RestParameter
  if value.kind == .OptionalParameter {
    let mark = scanner.scan(first)
    return if mark.text == "?" { postpone(state, mark.start, mark.end, "TS1051", "A 'set' accessor cannot have an optional parameter.") } else { unsupported_construct(first, "optional setter pattern") }
  }
  return postpone(state, name.start, name.end, "TS1052", "A 'set' accessor parameter cannot have an initializer.") when value.fallback != null
  state
}

type IndexParameter = {
  cursor: scanner.Cursor,
  name: Str,
  name_start: Int,
  name_end: Int,
  rest: model.Span? = null,
  modifier: Bool = false,
  question: model.Span? = null,
  initializer: Bool = false,
  type: model.SignatureType? = null,
}

pure index_parameter(state: scanner.Cursor, depth: Int) -> IndexParameter {
  var t = state
  var modified = false
  while t.kind == .Word and t.text in ["public", "private", "protected"] and t.diagnostics.is_empty() {
    modified = true
    t = scanner.scan(t)
  }
  var rest: model.Span? = null
  if ellipsis_ahead(t) {
    rest = model.Span(start: t.start, end: t.start + 3)
    t = ellipsis(t)
  }
  let site = t
  var name = ""
  if t.kind == .Word and t.diagnostics.is_empty() {
    name = t.text
    t = name_token(t)
    t = strict_parameter(t, name, site.start, site.end)
  }
  var question: model.Span? = null
  if t.text == "?" and t.diagnostics.is_empty() {
    question = model.Span(start: t.start, end: t.end)
    t = scanner.scan(t)
  }
  var target: model.SignatureType? = null
  if t.text == ":" and t.diagnostics.is_empty() {
    let parsed = signature_type(expect(t, ":"), depth + 1)
    t = parsed.cursor
    target = parsed.target
  }
  var initialized = false
  if t.text == "=" and t.diagnostics.is_empty() {
    initialized = true
    t = expression(expect(t, "="), depth: depth + 1).cursor
  }
  IndexParameter(cursor: t, name:, name_start: site.start, name_end: site.end, rest:, modifier: modified, question:, initializer: initialized, type: target)
}

pure index_signature(state: scanner.Cursor, fixed: Bool, depth: Int) -> ParsedMembers {
  let opening = state
  var t = expect(state, "[")
  var count = 0
  var first: IndexParameter? = null
  var trailing: model.Span? = null
  if t.text != "]" and t.diagnostics.is_empty() {
    let item = index_parameter(t, depth + 1)
    first = item
    count = 1
    t = item.cursor
    while t.text == "," and t.diagnostics.is_empty() {
      let comma = t
      t = scanner.scan(t)
      if t.text == "]" {
        trailing = model.Span(start: comma.start, end: comma.end)
        break
      }
      let next = index_parameter(t, depth + 1)
      count += 1
      t = next.cursor
    }
  }
  t = expect_token(t, "]")
  var problem = false
  var key_name = ""
  var key_start = opening.start
  var key_end = opening.end
  var key_target: model.SignatureType = .NamedType(["any"], [])
  var typed_key = false
  if let param = first {
    key_name = param.name
    key_start = param.name_start
    key_end = param.name_end
    if let target = param.type {
      key_target = target
      typed_key = true
    }
    if count > 1 {
      problem = true
      t = postpone(t, param.name_start, param.name_end, "TS1096", "An index signature must have exactly one parameter.")
    } else {
      if let comma = trailing {
        problem = true
        t = postpone(t, comma.start, comma.end, "TS1025", "An index signature cannot have a trailing comma.")
      } else if let rest = param.rest {
        problem = true
        t = postpone(t, rest.start, rest.end, "TS1017", "An index signature cannot have a rest parameter.")
      } else if param.modifier {
        problem = true
        t = postpone(t, param.name_start, param.name_end, "TS1018", "An index signature parameter cannot have an accessibility modifier.")
      } else if let mark = param.question {
        problem = true
        t = postpone(t, mark.start, mark.end, "TS1019", "An index signature parameter cannot have a question mark.")
      } else if param.initializer {
        problem = true
        t = postpone(t, param.name_start, param.name_end, "TS1020", "An index signature parameter cannot have an initializer.")
      } else if !typed_key {
        problem = true
        t = postpone(t, param.name_start, param.name_end, "TS1022", "An index signature parameter must have a type annotation.")
      }
    }
  } else {
    problem = true
    t = postpone(t, opening.start, opening.end, "TS1096", "An index signature must have exactly one parameter.")
  }
  var key_error = ""
  if typed_key and !problem and t.diagnostics.is_empty() {
    key_error = index_key_error(key_target, t)
    if key_error == "TS1268" {
      let candidate = named_key_parts(key_target)
      if candidate != "" and candidate not in invalid_index_names and candidate not in t.context.type_params and candidate not in t.context.enum_names {
        t.context.index_named_spans += [model.Span(start: key_start, end: key_end)]
        t.context.index_named_names += [candidate]
      }
    }
  }
  if t.text != ":" and t.diagnostics.is_empty() {
    if !problem {
      if key_error == "" {
        t = postpone(t, opening.start, t.previous_end, "TS7062", "Index signature, which lacks return-type annotation, implicitly has an 'any' return type.")
      } else {
        t = postpone_key(t, key_error, key_start, key_end)
      }
    }
    let members: List[model.InterfaceMember] = if problem { [] } else { [.TypedIndex(key_name, key_target, .NamedType(["any"], []))] }
    return ParsedMembers(t, members)
  }
  t = expect(t, ":")
  if key_error != "" {
    t = postpone_key(t, key_error, key_start, key_end)
  }
  let value = signature_type(t, depth + 1)
  var member: model.InterfaceMember = .TypedIndex(key_name, key_target, value.target)
  if let key_ref = simple_reference(key_target) {
    if let targets = index_targets(value.target) {
      member = .IndexMember(model.IndexSignature(name: key_name, key: key_ref, targets:))
    }
  }
  if fixed { member = .ReadonlyMember(member) }
  let members: List[model.InterfaceMember] = if problem { [] } else { [member] }
  ParsedMembers(value.cursor, members)
}


pure first_parameter(opening: scanner.Cursor) -> scanner.Cursor {
  var s = opening
  while s.text != "(" and s.kind != .End { s = scanner.scan(s) }
  scanner.scan(s)
}

pure index_ahead(state: scanner.Cursor) -> Bool {
  var s = scanner.scan(state)
  return true when s.text == "]" or ellipsis_ahead(s)
  if s.kind == .Word and s.text in type_modifiers {
    s = scanner.scan(s)
    return true when s.kind == .Word and identifier(s.text)
  } else if s.kind != .Word or ! identifier(s.text) {
    return false
  } else {
    s = scanner.scan(s)
  }
  return true when s.text in [":", ","]
  return false unless s.text == "?"
  s = scanner.scan(s)
  s.text in [":", ",", "]"]
}

pure member_name(state: scanner.Cursor) -> MemberName {
  let s = state
  return MemberName(s, "") unless s.diagnostics.is_empty()
  return MemberName(scanner.scan(s), s.text) when exact_word(s)
  if s.kind == .Quoted and s.end - s.start >= 2 {
    guard let decoded = constants.decoded_string(s.text) else { return MemberName(reject(s, false), "") }
    return MemberName(scanner.scan(s), decoded)
  }
  if s.kind in [scanner.Integer, scanner.Numeric] {
    if s.kind == .Numeric and s.text.ends_with("n") { return MemberName(scanner.scan(s), s.text) }
    let text = if rx"^[0-9]+\.[0-9]*0*$".matches(s.text) { rx"\.?0*$".replace(s.text, with: "") } else { s.text }
    return MemberName(scanner.scan(s), text) when exact_number(text)
  }
  MemberName(reject(s, false), "")
}

pure member_key(state: scanner.Cursor, type_literal = false, depth = 0) -> MemberName {
  return member_name(state) unless state.text == "[" and state.kind == .Punctuation
  let opening = state
  var s = expect(state, "[")
  let quoted = member_name(s)
  if s.kind != .Word and s.diagnostics.is_empty() and quoted.cursor.text == "]" and quoted.cursor.diagnostics.is_empty() { return MemberName(expect(quoted.cursor, "]"), quoted.name) }
  if s.kind == .Word and s.diagnostics.is_empty() {
    let path = collect {
      yield s.text
      s = name_token(s)
      while s.diagnostics.is_empty() and s.text == "." {
        s = expect(s, ".")
        yield s.text
        s = name_token(s)
      }
    }
    if s.diagnostics.is_empty() and s.text == "]" { return MemberName(expect(s, "]"), "", path) }
  }
  let parsed = expression(scanner.scan(opening), depth:)
  let ending = expect_token(parsed.cursor, "]")
  return MemberName(ending, "", []) unless ending.diagnostics.is_empty()
  if computed_key_literal(parsed.value) or computed_key_entity(parsed.value) or mapped_type_property(parsed.value) { return MemberName(ending, "", []) }
  let code = if type_literal { "TS1170" } else { "TS1169" }
  let message = if type_literal { "A computed property name in a type literal must refer to an expression whose type is a literal type or a 'unique symbol' type." } else { "A computed property name in an interface must refer to an expression whose type is a literal type or a 'unique symbol' type." }
  MemberName(postpone(ending, opening.start, opening.end, code, message), "", [])
}

pure loose_signature(state: scanner.Cursor, depth: Int, colon_on_arrow = false) -> LooseSignature {
  let generic = parse_type_parameters(state, depth:)
  let inputs = parameter_list(generic.cursor, depth, loose: true)
  var s = inputs.cursor
  var result: model.SignatureType = .NamedType(["any"], [])
  var implicit = true
  if s.text == ":" {
    let at = expect(s, ":")
    let output = return_type(at, depth)
    result = output.target
    s = check_predicate(output.cursor, result, [parameter.name for parameter in inputs.parameters], at)
    implicit = false
  } else if colon_on_arrow and s.diagnostics.is_empty() and s.text == "=" and spelled(s, "=>") {
    s = fail_token(s, "TS1005", "':' expected.")
  }
  LooseSignature(cursor: pop_type_params(s, generic), signature: model.Signature(exported: false, type_parameters: generic.parameters, parameters: inputs.parameters, result:), implicit:)
}

pure index_targets(target: model.SignatureType) -> List[model.TypeRef]? {
  var alternatives = [target]
  if let .UnionType(types) = target { alternatives = types }
  let refs = collect {
    for alternative in alternatives {
      if alternative == .LiteralTypeNode(.NullLiteral) {
        yield model.TypeRef(name: "null", argument: "")
        continue
      }
      guard let ref = simple_reference(alternative) else { return null }
      yield ref
    }
  }
  refs
}

pure union_key_error(types: List[model.SignatureType], state: scanner.Cursor) -> Str {
  let plain = collect {
    for alternative in types {
      if let .NamedType(path, arguments) = alternative {
        yield path[0] when arguments.is_empty() and path.len() == 1
      }
    }
  }
  let has_string = "string" in plain
  let has_number = "number" in plain
  var failure = ""
  for alternative in types {
    let found = match alternative {
      model.LiteralTypeNode(.StringLiteral(_)) => if has_string { "" } else { "TS1337" }
      model.LiteralTypeNode(.NumberLiteral(_)) => if has_number { "" } else { "TS1337" }
      else => index_key_error(alternative, state)
    }
    return "TS1337" when found == "TS1337"
    if found != "" { failure = found }
  }
  failure
}

pure named_key_parts(key: model.SignatureType) -> Str {
  if let .NamedType(path, arguments) = key {
    return path[0] when path.len() == 1 and arguments.is_empty()
  }
  ""
}

pure named_key_error(path: List[Str], arguments: List[model.SignatureType], state: scanner.Cursor) -> Str {
  return "" unless path.len() == 1 and arguments.is_empty()
  let name = path[0]
  return "" when name in valid_index_names
  return "TS1268" when name in invalid_index_names
  return "TS1337" when name in state.context.type_params or name in state.context.enum_names
  return "" when name in state.context.type_aliases
  "TS1268"
}

pure index_key_error(key: model.SignatureType, state: scanner.Cursor) -> Str {
  match key {
    model.NamedType(path, arguments) => named_key_error(path, arguments, state)
    model.LiteralTypeNode(.StringLiteral(_)) => "TS1337"
    model.LiteralTypeNode(.NumberLiteral(_)) => "TS1337"
    model.LiteralTypeNode(_) => "TS1268"
    model.ParenthesizedType(inner) => index_key_error(inner, state)
    model.ArrayType(_) => "TS1268"
    model.TupleType(_) => "TS1268"
    model.ReadonlyType(_) => "TS1268"
    model.FunctionType(_, _, _) => "TS1268"
    model.ConstructorType(_, _, _, _) => "TS1268"
    model.ObjectType(_) => "TS1268"
    model.UnionType(types) => union_key_error(types, state)
    model.ThisType => "TS1337"
    else => ""
  }
}

pure postpone_key(state: scanner.Cursor, error: Str, start: Int, end: Int) -> scanner.Cursor {
  return postpone(state, start, end, "TS1337", "An index signature parameter type cannot be a literal type or generic type. Consider using a mapped object type instead.") when error == "TS1337"
  postpone(state, start, end, "TS1268", "An index signature parameter type must be 'string', 'number', 'symbol', or a template literal type.")
}

pure type_member_start(state: scanner.Cursor) -> Bool {
  var s = state
  return true when s.text in ["(", "<", "get", "set"]
  var named = false
  while s.kind == .Word and s.text in type_modifiers and s.diagnostics.is_empty() {
    named = true
    s = scanner.scan(s)
  }
  return true when s.text == "["
  if property_name_start(s) {
    named = true
    s = scanner.scan(s)
  }
  return false unless named
  s.text in ["(", "<", "?", ":", ",", ";", "}"] or s.kind == .End or s.newline
}

pure type_member(state: scanner.Cursor, depth: Int, type_literal = false) -> ParsedMembers {
  var s = state
  if s.text == "#" { s = scanner.scan(postpone(s, s.start, s.end, "TS18016", "Private identifiers are not allowed outside class bodies.")) }
  if ! type_member_start(s) { return ParsedMembers(fail_token(s, "TS1131", "Property or signature expected."), []) }
  if s.text in ["(", "<"] {
    let call = loose_signature(s, depth + 1, colon_on_arrow: true)
    let ended = if call.implicit { postpone(call.cursor, s.start, call.cursor.previous_end, "TS7020", "Call signature, which lacks return-type annotation, implicitly has an 'any' return type.") } else { call.cursor }
    return ParsedMembers(ended, [.CallSignature(call.signature)])
  }
  if s.text == "new" and scanner.scan(s).text in ["(", "<"] {
    let construct = loose_signature(expect(s, "new"), depth + 1, colon_on_arrow: true)
    let ended = if construct.implicit { postpone(construct.cursor, s.start, construct.cursor.previous_end, "TS7013", "Construct signature, which lacks return-type annotation, implicitly has an 'any' return type.") } else { construct.cursor }
    return ParsedMembers(ended, [.ConstructSignature(construct.signature)])
  }
  var readonly_at = -1
  var readonly_end = -1
  var after = s
  while modifier_ahead(after) { after = scanner.scan(after) }
  let indexed = after.text == "[" and index_ahead(after)
  while modifier_ahead(s) {
    if s.text in misplaced_modifiers or s.text == "accessor" {
      s = postpone(s, s.start, s.end, if indexed { "TS1071" } else { "TS1070" }, f"'{s.text}' modifier cannot appear on {if indexed { "an index signature" } else { "a type member" }}.")
    } else if s.text == "readonly" and readonly_at < 0 {
      readonly_at = s.start
      readonly_end = s.end
    } else if s.text == "readonly" {
      s = postpone(s, s.start, s.end, "TS1030", "'readonly' modifier already seen.")
    } else {
      s = reject(s, false)
      break
    }
    s = scanner.scan(s)
  }
  return ParsedMembers(s, []) unless s.diagnostics.is_empty()
  if accessor_ahead(s) {
    let getter = s.text == "get"
    let site = scanner.scan(s)
    let named = member_key(site, type_literal, depth)
    let signature = loose_signature(named.cursor, depth + 1)
    var t = signature.cursor
    let value = signature.signature
    let spelling = s.source.text.byte_slice(site.start, named.cursor.previous_end - site.start)
    if readonly_at >= 0 or !value.type_parameters.is_empty() or (if getter { !value.parameters.is_empty() } else { value.parameters.len() != 1 or value.parameters[0].kind != .RequiredParameter }) { t = reject(t, false) }
    if !getter and !signature.implicit { t = postpone(t, site.start, named.cursor.previous_end, "TS1095", "A 'set' accessor cannot have a return type annotation.") }
    if t.text == "{" {
      let body = function_block(t, depth + 1)
      t = expect(postpone(body.cursor, t.start, t.end, "TS1183", "An implementation cannot be declared in ambient contexts."), "}")
    } else if signature.implicit and getter {
      t = postpone(t, site.start, named.cursor.previous_end, "TS7033", f"Property '{spelling}' implicitly has type 'any', because its get accessor lacks a return type annotation.")
    }
    return ParsedMembers(t, [if named.path.is_empty() { .Accessor(named.name, getter, value) } else { .ComputedMethod(named.path, false, value) }], named: model.Span(start: site.start, end: named.cursor.previous_end))
  }
  return index_signature(s, readonly_at >= 0, depth) when s.text == "[" and index_ahead(s)
  var path = []
  var name = ""
  let name_start = s.start
  var name_end = s.end
  let key = member_key(s, type_literal, depth)
  path = key.path
  name = key.name
  s = key.cursor
  name_end = s.previous_end
  return ParsedMembers(s, []) unless s.diagnostics.is_empty()
  let spelling = s.source.text.byte_slice(name_start, name_end - name_start)
  var optional = false
  if s.text == "?" {
    optional = true
    s = expect(s, "?")
  }
  var member: model.InterfaceMember = .CallSignature(model.Signature(exported: false, type_parameters: [], parameters: [], result: .NamedType(["any"], [])))
  if s.text in ["(", "<"] {
    let method = loose_signature(s, depth + 1, colon_on_arrow: true)
    s = method.cursor
    if method.implicit { s = postpone(s, name_start, name_end, "TS7010", f"'{spelling}', which lacks return-type annotation, implicitly has an 'any' return type.") }
    if ! path.is_empty() {
      member = .ComputedMethod(path, optional, method.signature)
    } else if optional {
      member = .OptionalMethod(name, method.signature)
    } else {
      member = .MethodSignature(name, method.signature)
    }
    if readonly_at >= 0 {
      s = postpone(s, readonly_at, readonly_end, "TS1024", "'readonly' modifier can only appear on a property declaration or index signature.")
    }
  } else {
    var target: model.SignatureType = .NamedType(["any"], [])
    if s.text == ":" {
      let mark = s.deferred.len()
      s = expect(s, ":")
      let after_literal = scanner.scan(s)
      let simple_literal = if (after_literal.text in [";", ",", "}"] or after_literal.newline or after_literal.kind == .End) and (s.kind == .Quoted or s.kind == .Integer or (s.kind == .Word and s.text in literal_words)) { literal_type(s) } else { null }
      if let literal = simple_literal {
        if path.is_empty() and s.diagnostics.is_empty() {
          member = .LiteralProperty(name, optional, literal)
          s = scanner.scan(s)
        } else {
          target = .LiteralTypeNode(literal)
          s = scanner.scan(s)
        }
      } else {
        let parsed = signature_type(s, depth + 1)
        target = parsed.target
        s = parsed.cursor
        if bare_unique(target) and s.deferred.len() == mark + 1 and s.diagnostics.is_empty() {
          s.deferred = s.deferred[0..mark]
          if readonly_at < 0 and path.is_empty() {
            s = postpone(s, name_start, name_end, "TS1330", "A property of an interface or type literal whose type is a 'unique symbol' type must be 'readonly'.")
          }
        }
      }
    } else {
      s = postpone(s, name_start, name_end, "TS7008", f"Member '{spelling}' implicitly has an 'any' type.")
    }
    if ! path.is_empty() {
      member = .ComputedProperty(path, optional, target)
    } else if member is .LiteralProperty(_, _, _) {
      member = member
    } else if let ref = simple_reference(target) {
      let property = model.Property(name, ref)
      member = if optional { .OptionalProperty(property) } else { .RequiredProperty(property) }
    } else {
      member = .TypedProperty(name, optional, target)
    }
  }
  if readonly_at >= 0 { member = .ReadonlyMember(member) }
  ParsedMembers(s, [member], named: model.Span(start: name_start, end: name_end))
}

type MemberClass = {name: Str, kind: Int}

pure member_class(member: model.InterfaceMember) -> MemberClass? {
  match member {
    model.RequiredProperty(property) => MemberClass(property.name, 1)
    model.OptionalProperty(property) => MemberClass(property.name, 1)
    model.TypedProperty(name, _, _) => MemberClass(name, 1)
    model.LiteralProperty(name, _, _) => MemberClass(name, 1)
    model.MethodSignature(name, _) => MemberClass(name, 2)
    model.OptionalMethod(name, _) => MemberClass(name, 2)
    model.Accessor(name, getter, _) => MemberClass(name, if getter { 3 } else { 4 })
    model.ReadonlyMember(inner) => member_class(inner)
    else => null
  }
}

pure index_key_name(member: model.InterfaceMember) -> Str {
  match member {
    model.IndexMember(signature) => signature.key.name
    model.TypedIndex(_, key, _) => if let .NamedType(path, arguments) = key { if path.len() == 1 and arguments.is_empty() { path[0] } else { "" } } else { "" }
    model.ReadonlyMember(inner) => index_key_name(inner)
    else => ""
  }
}

pure duplicate_members(state: scanner.Cursor, elements: List[model.InterfaceMember], spans: List[model.Span]) -> scanner.Cursor {
  var s = state
  var kinds: Map[List[Int]] = {}
  var first: Map[model.Span] = {}
  var keys: Map[model.Span] = {}
  for index in range(elements.len()) {
    let element = elements[index]
    let span = spans[index]
    let key = index_key_name(element)
    if key != "" {
      if key in keys and key != "never" { s = postpone(s, keys[key].start, keys[key].end, "TS2374", f"Duplicate index signature for type '{key}'.") }
      if key not in keys { keys[key] = span }
    }
    guard let pair = member_class(element) else { continue }
    let prior = kinds.get(pair.name) ?? []
    let conflict = match pair.kind {
      1 => !prior.is_empty()
      2 => ![kind for kind in prior if kind != 2].is_empty()
      3 => ![kind for kind in prior if kind != 4].is_empty()
      else => ![kind for kind in prior if kind != 3].is_empty()
    }
    if conflict { s = postpone(s, first[pair.name].start, first[pair.name].end, "TS2300", f"Duplicate identifier '{pair.name}'.") }
    if prior.is_empty() { first[pair.name] = span }
    kinds[pair.name] = [@prior, pair.kind]
  }
  s
}

pure object_members(state: scanner.Cursor, depth: Int, literal = true) -> ObjectMembers {
  var s = expect_token(state, "{")
  var spans: List[model.Span] = []
  var first_member = -1
  var mapped_reported = false
  var elements: List[model.InterfaceMember] = []
    while s.diagnostics.is_empty() and s.text != "}" {
      if s.kind == .End { s = fail_token(s, "TS1005", "'}' expected."); break }
      let start = s.start
      if first_member < 0 { first_member = start }
      if !mapped_reported and s.text == "[" and mapped_member(s) {
        s = postpone(s, first_member, first_member + 1, "TS7061", "A mapped type may not declare properties or methods.")
        mapped_reported = true
      }
      let parsed = type_member(s, depth, literal)
      s = parsed.cursor
      for member in parsed.members {
        spans += [parsed.named ?? model.Span(start:, end: s.previous_end)]
        elements += [member]
      }
      if s.text == "=" and !spelled(s, "=>") and s.diagnostics.is_empty() {
        let initial = scanner.scan(s)
        let value = expression(initial, depth: depth + 1).cursor
        s = if literal { postpone(value, initial.start, value.previous_end, "TS1247", "A type literal property cannot have an initializer.") } else { postpone(value, initial.start, value.previous_end, "TS1246", "An interface property cannot have an initializer.") }
      }
      if s.text in [";", ","] and s.diagnostics.is_empty() {
        s = scanner.scan(s)
      } else if s.text != "}" and ! s.newline {
        s = fail_token(s, "TS1005", if s.kind == .End { "'}' expected." } else { "';' expected." })
      }
    }
    if s.kind == .End { s = fail_token(s, "TS1005", "'}' expected.") }
  ObjectMembers(duplicate_members(s, elements, spans), elements)
}

type ParsedType = {cursor: scanner.Cursor, target: model.SignatureType}

type TypeArgumentList = {cursor: scanner.Cursor, arguments: List[model.SignatureType]}

pure template_type(state: scanner.Cursor, depth: Int) -> ParsedType {
  var s = state
  var head = model.TemplateText(raw: "", cooked: "")
  var target: model.SignatureType? = null
  let spans = collect {
    while s.diagnostics.is_empty() {
      let cooked = scanner.cook_template(s, tagged: false)
      let text = cooked.value
      if text == null {
        s.diagnostics += cooked.diagnostics
        if s.diagnostics.is_empty() { s = reject(s, false) }
        break
      }
      let literal = model.TemplateText(raw: s.text, cooked: text)
      if target == null { head = literal } else { yield model.TemplateSpan(target, literal) }
      if s.kind in [scanner.TemplateTail, scanner.NoSubstitutionTemplate] {
        s = scanner.scan(s)
        break
      }
      let part = signature_type(scanner.scan(s), depth + 1)
      s = part.cursor
      break unless s.diagnostics.is_empty()
      if s.text != "}" { s = reject(s, false); break }
      target = part.target
      s = scanner.re_scan_template_token(s)
    }
  }
  ParsedType(s, .TemplateType(head, spans))
}

pure ellipsis(state: scanner.Cursor) -> scanner.Cursor {
  let end = expect(expect(expect(state, "."), "."), ".")
  return reject(end, false) unless end.previous_end == state.start + 3
  end
}

pure tuple_type(state: scanner.Cursor, depth: Int) -> ParsedType {
  var s = expect(state, "[")
  var optional_seen = false
  var rest_seen = false
  let elements = collect {
    while s.diagnostics.is_empty() and s.text != "]" and s.kind != .End {
      let start = s.start
      if s.text != "," and !type_start(s, depth + 1) { s = fail_token(s, "TS1110", "Type expected."); break }
      var marker = model.FixedElement
      if s.text == "." {
        marker = .RestElement
        s = ellipsis(s)
      }
      var label = null
      if s.kind == .Word {
        let after = scanner.scan(s)
        let optional = after.text == "?" and scanner.scan(after).text == ":"
        if optional or after.text == ":" {
          label = s.text
          s = after
          if optional {
            if marker == .RestElement { s = postpone(s, start, s.end, "TS5085", "A tuple member cannot be both optional and rest.") } else { marker = .OptionalElement }
            s = expect(s, "?")
          }
          s = expect(s, ":")
        }
      }
      if label != null and s.text == "." {
        s = ellipsis(s)
        marker = .RestElement
      }
      let part_start = s.start
      let part = signature_type(s, depth + 1, optional_tail: true)
      s = part.cursor
      if s.text == "?" and label == null and marker == .FixedElement {
        if !type_start(scanner.scan(s), depth + 1) {
          marker = .OptionalElement
          s = expect(s, "?")
        }
      } else if s.text == "?" and marker == .RestElement and label == null {
        let mark = s
        s = expect(s, "?")
        s = postpone(s, part_start, mark.end, "TS17019", f"'?' at the end of a type is not valid TypeScript syntax. Did you mean to write 'any'?")
      } else if s.text == "?" and label != null {
        let mark = s
        s = expect(s, "?")
        s = if marker == .FixedElement { postpone(s, part_start, mark.end, "TS5086", "A labeled tuple element is declared as optional with a question mark after the name and before the colon, rather than after the type.") } else { s }
      }
      let listed = marker == .RestElement and part.target is .ArrayType(_)
      if marker == .FixedElement and optional_seen {
        s = postpone(s, start, s.previous_end, "TS1257", "A required element cannot follow an optional element.")
      } else if listed and rest_seen {
        s = postpone(s, start, s.previous_end, "TS1265", "A rest element cannot follow another rest element.")
      } else if marker == .OptionalElement and rest_seen {
        s = postpone(s, start, s.previous_end, "TS1266", "An optional element cannot follow a rest element.")
      }
      if marker == .OptionalElement { optional_seen = true }
      if listed { rest_seen = true }
      yield model.TupleElement(label:, marker:, target: part.target)
      if s.text == "," {
        s = expect(s, ",")
        continue
      }
      if s.diagnostics.is_empty() and s.kind != .End and s.text != "]" { s = fail_token(s, "TS1005", "',' expected.") }
      break
    }
  }
  if s.diagnostics.is_empty() and s.kind == .End { s = fail_token(s, "TS1005", "']' expected.") }
  ParsedType(expect_token(s, "]"), .TupleType(elements))
}

pure type_arguments_list(state: scanner.Cursor, depth: Int) -> TypeArgumentList {
  var s = expect(state, "<")
  if s.text == ">" { s = postpone(s, state.start, s.end, "TS1099", "Type argument list cannot be empty.") }
  let arguments = collect {
    while s.diagnostics.is_empty() and s.text != ">" {
      if s.text != "," and !type_start(s, depth + 1) { s = fail_token(s, "TS1005", "'>' expected."); break }
      let nested = signature_type(s, depth + 1)
      yield nested.target
      s = nested.cursor
      break when s.text != ","
      let comma = s
      s = expect(s, ",")
      if s.text == ">" { s = postpone(s, comma.start, comma.end, "TS1009", "Trailing comma not allowed.") }
    }
  }
  TypeArgumentList(expect_token(s, ">"), arguments)
}

pure type_query(state: scanner.Cursor, depth: Int) -> ParsedType {
  return ParsedType(reject(state, false), .ObjectType([])) when state.text == "#"
  if state.kind != .Word { return ParsedType(fail_token(state, "TS1003", "Identifier expected."), .ObjectType([])) }
  var path = [state.text]
  var s = scanner.scan(state)
  while s.text == "." and s.diagnostics.is_empty() {
    s = expect(s, ".")
    let private = s.text == "#" and s.kind == .Punctuation
    if private and s.context.class_depth == 0 { return ParsedType(fail_token(s, "TS18016", "Private identifiers are not allowed outside class bodies."), .ObjectType([])) }
    if private { s = expect(s, "#") }
    if s.newline and s.kind == .Word {
      let following = scanner.scan(s)
      if following.kind == .Word and !following.newline {
        return ParsedType(fail_span(s, s.previous_end, s.previous_end, "TS1003", "Identifier expected."), .TypeQuery(path, []))
      }
    }
    if s.kind != .Word { return ParsedType(fail_token(s, "TS1003", "Identifier expected."), .ObjectType([])) }
    path += [if private { "#" + s.text } else { s.text }]
    s = scanner.scan(s)
  }
  if s.text == "<" and !s.newline {
    let list = type_arguments_list(s, depth)
    return ParsedType(list.cursor, .TypeQuery(path, list.arguments))
  }
  ParsedType(s, .TypeQuery(path, []))
}

pure unique_symbol(state: scanner.Cursor) -> ParsedType {
  let operand = scanner.scan(state)
  if operand.kind == .Word and operand.text == "symbol" and scanner.scan(operand).text != "[" {
    let s = scanner.scan(operand)
    return ParsedType(postpone(s, state.start, s.previous_end, "TS1335", "'unique symbol' types are not allowed here."), .UniqueSymbol)
  }
  if operand.kind == .End or operand.text in [";", ")", ",", "}", "]", "=", ">", "|", "&", "?", ":"] {
    return ParsedType(fail_token(operand, "TS1110", "Type expected."), .UniqueSymbol)
  }
  let following = signature_type(operand, 1)
  ParsedType(postpone(following.cursor, operand.start, operand.end, "TS1005", "'symbol' expected."), following.target)
}

pure bare_unique(target: model.SignatureType) -> Bool {
  target == .UniqueSymbol or target == .ParenthesizedType(.UniqueSymbol)
}

pure unique_binding(state: scanner.Cursor, mark: Int, target: model.SignatureType, binding: model.VariableKind, start: Int, end: Int) -> scanner.Cursor {
  return state unless bare_unique(target) and state.deferred.len() == mark + 1 and state.diagnostics.is_empty()
  var s = state
  s.deferred = s.deferred[0..mark]
  return s when binding == .Const
  postpone(s, start, end, "TS1332", "A variable whose type is a 'unique symbol' type must be 'const'.")
}

type QuotedAttribute = {text: Str, start: Int, end: Int}

pure attribute_space_byte(byte: Int) -> Bool {
  byte == 32 or (byte >= 9 and byte <= 13)
}

pure attribute_skip_space(text: Str, at: Int, limit: Int) -> Int {
  var i = at
  while i < limit and attribute_space_byte(text.byte_at(i) ?? -1) { i += 1 }
  i
}

pure attribute_quoted(text: Str, at: Int, limit: Int) -> QuotedAttribute? {
  let quote = text.byte_at(at) ?? -1
  return null unless quote == 34 or quote == 39
  var i = at + 1
  while i < limit {
    let b = text.byte_at(i) ?? -1
    if b == 92 and i + 1 < limit {
      i += 2
      continue
    }
    if b == quote {
      let raw = text.byte_slice(at, i + 1 - at)
      return QuotedAttribute(text: raw.byte_slice(1, raw.byte_len() - 2), start: at, end: i + 1)
    }
    i += 1
  }
  null
}

pure attribute_skip_value(text: Str, at: Int, limit: Int) -> Int {
  var i = at
  var depth = 0
  while i < limit {
    let b = text.byte_at(i) ?? -1
    if b == 34 or b == 39 {
      if let quoted = attribute_quoted(text, i, limit) {
        i = quoted.end
        continue
      }
      break
    }
    if b == 96 {
      var j = i + 1
      while j < limit and (text.byte_at(j) ?? -1) != 96 {
        if (text.byte_at(j) ?? -1) == 92 { j += 2 } else { j += 1 }
      }
      i = j + 1
      continue
    }
    if b == 40 or b == 91 or b == 123 {
      depth += 1
      i += 1
      continue
    }
    if b == 41 or b == 93 or b == 125 {
      break when depth == 0
      depth -= 1
      i += 1
      continue
    }
    break when depth == 0 and b == 44
    i += 1
  }
  i
}

pure import_type_resolution_mode(text: Str, start: Int, end: Int) -> QuotedAttribute? {
  var i = start
  while i < end {
    i = attribute_skip_space(text, i, end)
    break when i >= end
    var key = ""
    var key_end = i
    let b = text.byte_at(i) ?? -1
    if b == 34 or b == 39 {
      if let quoted = attribute_quoted(text, i, end) {
        key = quoted.text
        key_end = quoted.end
      } else {
        break
      }
    } else {
      var j = i
      while j < end {
        let c = text.byte_at(j) ?? -1
        if (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c in [95, 36, 45] {
          j += 1
          continue
        }
        break
      }
      break when j == i
      key = text.byte_slice(i, j - i)
      key_end = j
    }
    var after = attribute_skip_space(text, key_end, end)
    break when after >= end or (text.byte_at(after) ?? -1) != 58
    after = attribute_skip_space(text, after + 1, end)
    return attribute_quoted(text, after, end) when key == "resolution-mode"
    let skipped = attribute_skip_value(text, after, end)
    break when skipped <= after
    i = skipped
    if i < end and (text.byte_at(i) ?? -1) == 44 { i += 1 }
  }
  null
}

pure imported_type(state: scanner.Cursor, depth: Int, query = false) -> ParsedType {
  let spec = expect_syntax(expect(state, "import"), "(")
  if spec.kind != .Quoted and spec.diagnostics.is_empty() {
    let argument = signature_type(spec, depth + 1)
    var tail = expect_token(argument.cursor, ")")
    tail = postpone(tail, spec.start, spec.end, "TS1141", "String literal expected.")
    let path = collect {
      while tail.text == "." and tail.diagnostics.is_empty() {
        tail = expect(tail, ".")
        if tail.kind != .Word { tail = reject(tail, false) }
        yield tail.text
        tail = scanner.scan(tail)
      }
    }
    let arguments = collect {
      if tail.text == "<" and !tail.newline {
        tail = expect(tail, "<")
        while tail.diagnostics.is_empty() {
          let nested = signature_type(tail, depth + 1)
          yield nested.target
          tail = nested.cursor
          break unless tail.text == ","
          tail = expect(tail, ",")
        }
        tail = expect(tail, ">")
      }
    }
    return ParsedType(tail, .ImportedType(spec.text, path, arguments))
  }
  return ParsedType(reject(spec, false), .ObjectType([])) when spec.kind != .Quoted or !spec.diagnostics.is_empty()
  var s = scanner.scan(spec)
  if s.text == "," {
    s = expect_token(expect(s, ","), "{")
    if s.text == "assert" {
      s = fail_token(s, "TS2880", "Import assertions have been replaced by import attributes. Use 'with' instead of 'assert'.")
    } else if s.text != "with" {
      s = fail_token(s, "TS1005", "'with' expected.")
    }
    s = expect_token(expect(s, "with"), ":")
    if s.text != "{" { s = reject(s, false) }
    let attributes_open = s
    let first_attribute = scanner.scan(attributes_open)
    if first_attribute.diagnostics.is_empty() and first_attribute.kind not in [scanner.Word, scanner.Quoted] and first_attribute.text != "}" {
      return ParsedType(fail_token(first_attribute, "TS1478", "Identifier or string literal expected."), .ObjectType([]))
    }
    s = expression(s, depth: depth + 1).cursor
    if s.diagnostics.is_empty() {
      if let found = import_type_resolution_mode(s.source.text, attributes_open.start + 1, s.previous_end - 1) {
        if found.text != "import" and found.text != "require" {
          s = postpone(s, found.start, found.end, "TS1453", "`resolution-mode` should be either `require` or `import`.")
        }
      }
    }
    if s.text == "," { s = expect(s, ",") }
    s = expect_token(s, "}")
    if s.text == "," { s = expect(s, ",") }
  }
  s = expect_token(s, ")")
  let path = collect {
    while s.text == "." and s.diagnostics.is_empty() {
      s = expect(s, ".")
      if s.kind != .Word { s = reject(s, false) }
      yield s.text
      s = scanner.scan(s)
    }
  }
  let arguments = collect {
    if s.text == "<" and !s.newline {
      s = expect(s, "<")
      while s.diagnostics.is_empty() {
        let nested = signature_type(s, depth + 1)
        yield nested.target
        s = nested.cursor
        break when s.text != ","
        s = expect(s, ",")
      }
      s = expect(s, ">")
    }
  }
  if !query and path.is_empty() and s.diagnostics.is_empty() {
    s.context.import_types += [model.ImportTypeSite(specifier: spec.text.byte_slice(1, spec.text.byte_len() - 2), start: state.start)]
  }
  ParsedType(s, .ImportedType(spec.text, path, arguments))
}

pure mapped_member(state: scanner.Cursor) -> Bool {
  return false unless state.text == "[" and state.kind == .Punctuation
  let name = scanner.scan(state)
  name.kind == .Word and scanner.scan(name).text == "in"
}

pure mapping_ahead(first: scanner.Cursor) -> Bool {
  let signed = first.text in ["+", "-"] and first.kind == .Punctuation
  let marker = if signed { scanner.scan(first) } else { first }
  let bracket = if marker.text == "readonly" { scanner.scan(marker) } else { marker }
  bracket.text == "[" and scanner.scan(bracket).kind == .Word and scanner.scan(scanner.scan(bracket)).text == "in"
}

pure mapped_type(state: scanner.Cursor, depth: Int) -> ParsedType {
  var s = expect(state, "{")
  var readonly = ""
  if s.text in ["+", "-"] {
    readonly = s.text
    s = scanner.scan(s)
  }
  if s.text == "readonly" {
    readonly += "readonly"
    s = scanner.scan(s)
  }
  var binding = expect(s, "[")
  if identifier(binding.text) and binding.text not in binding.context.declared_types { binding.context.declared_types[binding.text] = true }
  let keys = signature_type(expect(name_token(binding), "in"), depth + 1)
  s = keys.cursor
  var rename: model.SignatureType? = null
  if s.text == "as" {
    let renamed = signature_type(expect(s, "as"), depth + 1)
    rename = renamed.target
    s = renamed.cursor
  }
  s = expect_token(s, "]")
  var optional = ""
  if s.text in ["+", "-"] {
    optional = s.text
    s = scanner.scan(s)
    if s.text != "?" { s = fail_token(s, "TS1005", "'?' expected.") }
  }
  if s.text == "?" {
    optional += "?"
    s = expect(s, "?")
  }
  var target: model.SignatureType? = null
  if s.text == ":" {
    let value = signature_type(expect(s, ":"), depth + 1)
    target = value.target
    s = value.cursor
  }
  if s.text == ";" { s = expect(s, ";") } else if s.text != "}" and !s.newline { s = fail_token(s, "TS1005", "';' expected.") }
  if s.text != "}" {
    s = postpone(s, s.start, s.end, "TS7061", "A mapped type may not declare properties or methods.")
    while s.diagnostics.is_empty() and s.text != "}" {
      let parsed = type_member(s, depth, true)
      s = parsed.cursor
      if s.text in [";", ","] and s.diagnostics.is_empty() { s = scanner.scan(s) } else if s.text != "}" and !s.newline { s = fail_token(s, "TS1005", "';' expected.") }
    }
  }
  s = if s.text == "}" { expect(s, "}") } else { reject(s, false) }
  if target == null { s = postpone(s, state.start, s.previous_end, "TS7039", "Mapped object type implicitly has an 'any' template type.") }
  ParsedType(s, .MappedType(model.Mapping(name: binding.text, keys: keys.target, target:, rename:, readonly:, optional:)))
}

pure primary_type(state: scanner.Cursor, depth: Int, conditional = true, dotted = true, head_site = true) -> ParsedType {
  return tuple_type(state, depth) when state.text == "["
  if state.text == "(" {
    let nested = signature_type(expect(state, "("), depth + 1)
    return ParsedType(expect_token(nested.cursor, ")"), .ParenthesizedType(nested.target))
  }
  return template_type(state, depth) when state.kind in [scanner.TemplateHead, scanner.NoSubstitutionTemplate]
  if state.kind == .Quoted or state.kind == .Integer or (state.kind == .Word and state.text in literal_words) {
    let literal = literal_type(state)
    return ParsedType(scanner.scan(state), .LiteralTypeNode(literal)) when literal != null
  }
  if state.diagnostics.is_empty() and state.kind == .Word and state.text in ["true", "false", "null"] and !exact_word(state) {
    let bare: model.LiteralType = if state.text == "null" { .NullLiteral } else { .BooleanLiteral(state.text == "true") }
    return ParsedType(scanner.scan(escaped_keyword(state)), .LiteralTypeNode(bare))
  }
  return ParsedType(scanner.scan(state), .LiteralTypeNode(.NumberLiteral(state.text))) when state.kind == .Numeric and state.diagnostics.is_empty()
  if state.text == "-" and state.kind == .Punctuation {
    let digits = scanner.scan(state)
    return ParsedType(reject(digits, false), .ObjectType([])) unless digits.kind in [scanner.Integer, scanner.Numeric] and digits.diagnostics.is_empty()
    return ParsedType(scanner.scan(digits), .LiteralTypeNode(.NumberLiteral("-" + digits.text)))
  }
  return imported_type(state, depth) when state.kind == .Word and state.text == "import"
  if state.text == "{" {
    let first = expect(state, "{")
    return mapped_type(state, depth) when mapping_ahead(first)
    let shape = object_members(state, depth)
    return ParsedType(expect(shape.cursor, "}"), .ObjectType(shape.elements))
  }
  if state.text == "infer" and scanner.scan(state).text != "." {
    let parameter = expect(state, "infer")
    var scoped = parameter
    if identifier(parameter.text) and parameter.text not in parameter.context.declared_types { scoped.context.declared_types[parameter.text] = true }
    let valid_name = parameter.kind == .Word and identifier(parameter.text)
    var named = if valid_name { name_token(scoped) } else if parameter.kind == .Word and parameter.text in reserved_words {
      fail_token(parameter, "TS1359", f"Identifier expected. '{parameter.text}' is a reserved word that cannot be used here.")
    } else {
      fail_token(parameter, "TS1003", "Identifier expected.")
    }
    if !state.context.infers { named = postpone(named, state.start, named.previous_end, "TS1338", "'infer' declarations are only permitted in the 'extends' clause of a conditional type.") }
    if named.text == "extends" and !named.newline {
      let bound = signature_type(expect(named, "extends"), depth + 1, conditional: false)
      if conditional and bound.cursor.text == "?" {
        let yes = signature_type(expect(bound.cursor, "?"), depth + 1)
        let no = signature_type(expect_token(yes.cursor, ":"), depth + 1)
        var cursor = no.cursor
        cursor.context.infers = state.context.infers
        return ParsedType(cursor, .ConditionalType(.InferType(parameter.text, null), bound.target, yes.target, no.target))
      }
      return ParsedType(bound.cursor, .InferType(parameter.text, bound.target))
    }
    return ParsedType(named, .InferType(parameter.text, null))
  }
  if state.text == "typeof" {
    let operand = expect(state, "typeof")
    return type_query(operand, depth) unless operand.text == "import"
    let parsed = imported_type(operand, depth, query: true)
    if let .ImportedType(module, path, arguments) = parsed.target { return ParsedType(parsed.cursor, .TypeOfImport(module, path, arguments)) }
    return parsed
  }
  return unique_symbol(state) when state.kind == .Word and state.text == "unique" and state.diagnostics.is_empty() and scanner.scan(state).text != "."
  if state.kind == .End or (state.kind == .Punctuation and state.text in [")", "]", "}", ";", ",", "=", ">", ":"] and state.diagnostics.is_empty()) {
    return ParsedType(fail_token(state, "TS1110", "Type expected."), .ObjectType([]))
  }
  if state.text == "void" { return ParsedType(expect(state, "void"), .NamedType(["void"], [])) }
  if state.text == "asserts" and scanner.scan(state).kind == .Word and !scanner.scan(state).newline and scanner.scan(state).text not in ["extends", "is"] {
    let asserted = return_type(state, depth + 1)
    return ParsedType(postpone(asserted.cursor, state.start, asserted.cursor.previous_end, "TS1228", "A type predicate is only allowed in return type position for functions and methods."), asserted.target)
  }
  if state.kind == .Punctuation and state.text in ["?", "!"] {
    let inner = operator_type(scanner.scan(state), depth + 1)
    return ParsedType(postpone(inner.cursor, state.start, inner.cursor.previous_end, "TS17020", f"'{state.text}' at the start of a type is not valid TypeScript syntax."), inner.target)
  }
  if state.kind == .Punctuation and state.text == "*" {
    return ParsedType(postpone(scanner.scan(state), state.start, state.end, "TS8020", "JSDoc types can only be used inside documentation comments."), .ObjectType([]))
  }
  if state.text == "this" {
    let after = expect(state, "this")
    return ParsedType(after, .ThisType) when after.text != "is" or after.newline
    let narrowed = signature_type(expect(after, "is"), depth + 1)
    let cursor = postpone(narrowed.cursor, state.start, state.start, "TS1228", "A type predicate is only allowed in return type position for functions and methods.")
    return ParsedType(cursor, .TypePredicate("this", narrowed.target))
  }
  if state.diagnostics.is_empty() and state.kind == .Word and state.text in predefined_types and !exact_word(state) {
    return ParsedType(scanner.scan(escaped_keyword(state)), .NamedType([state.text], []))
  }
  var type_site: model.TypeRefSite? = null
  if state.context.record_sites and head_site and state.kind == .Word and state.diagnostics.is_empty() and state.text != "" and state.text not in predefined_types and state.text.byte_len() == state.end - state.start {
    type_site = model.TypeRefSite(span: model.Span(start: state.start, end: state.end), name: state.text, param: state.text in state.context.active_type_params)
  }
  var path = [state.text]
  var s = if state.text == "await" { module_export_name(state) } else if state.kind == .Word and state.text in reserved_words { scanner.scan(state) } else { name_token(state) }
  while s.text == "." and s.diagnostics.is_empty() and !ellipsis_ahead(s) {
    let dot = s
    s = expect(s, ".")
    if dotted and s.text == "<" and !s.newline {
      s = postpone(s, dot.start, dot.end, "TS8020", "JSDoc types can only be used inside documentation comments.")
      break
    }
    if s.kind == .Punctuation and s.text == "#" and scanner.scan(s).kind == .Word {
      s = scanner.scan(scanner.scan(s))
      s = fail_span(s, s.previous_end, s.previous_end, "TS1003", "Identifier expected.")
      break
    }
    if s.newline and s.kind == .Word {
      let following = scanner.scan(s)
      if following.kind == .Word and !following.newline {
        s = fail_span(s, s.previous_end, s.previous_end, "TS1003", "Identifier expected.")
        break
      }
    }
    if s.kind != .Word { s = fail_token(s, "TS1003", "Identifier expected.") }
    path += [s.text]
    s = module_export_name(s)
  }
  let writes_arguments = s.text == "<" and !s.newline and !(path.len() == 1 and path[0] in predefined_types)
  let arguments = collect {
    if writes_arguments {
      let open = s
      s = expect(s, "<")
      if s.text == ">" { s = postpone(s, open.start, s.end, "TS1099", "Type argument list cannot be empty.") }
      while s.diagnostics.is_empty() and s.text != ">" and s.kind != .End {
        if s.text != "," and !type_start(s, depth + 1) { s = fail_token(s, "TS1005", "'>' expected."); break }
        let nested = signature_type(s, depth + 1)
        yield nested.target
        s = nested.cursor
        break when s.text != ","
        let comma = s
        s = expect(s, ",")
        if s.text == ">" { s = fail_token(comma, "TS1009", "Trailing comma not allowed.") }
      }
      if s.diagnostics.is_empty() and s.kind == .End { s = fail_token(s, "TS1005", "'>' expected.") }
      s = expect_token(s, ">")
    }
  }
  if let site = type_site {
    if path.len() == 1 {
      let counted = if writes_arguments { arguments.len() } else { -1 }
      s.context.type_refs = s.context.type_refs.push(model.TypeRefSite(span: site.span, name: site.name, param: site.param, argument_count: counted))
    }
  }
  ParsedType(s, .NamedType(path, arguments))
}

pure type_start(state: scanner.Cursor, depth = 0) -> Bool {
  if state.kind == .Word {
    return state.text in ["new", "typeof", "void", "null", "true", "false", "this", "function", "import"] or state.text not in reserved_words
  }
  if state.kind in [scanner.Quoted, scanner.Integer, scanner.Numeric, scanner.TemplateHead, scanner.NoSubstitutionTemplate] { return true }
  return true when state.text in ["{", "[", "<", "|", "&", "*", "?", "!", "."]
  if state.text == "-" {
    let after = scanner.scan(state)
    return after.kind in [scanner.Integer, scanner.Numeric]
  }
  return false unless state.text == "(" and depth < 8
  let after = scanner.scan(state)
  after.text == ")" or after.kind == .Word or after.text in ["{", "[", "#", "@", "."] or type_start(after, depth + 1)
}

pure operator_type(state: scanner.Cursor, depth: Int, conditional = true, dotted = true, optional_tail = false) -> ParsedType {
  if depth >= 48 or ! state.diagnostics.is_empty() {
    return ParsedType(reject(state, false), .ObjectType([]))
  }
  if state.text in ["keyof", "readonly"] and scanner.scan(state).text != "." {
    let operand = operator_type(expect(state, state.text), depth + 1, conditional:, dotted:)
    if state.text == "readonly" {
      let listed = operand.target is .ArrayType(_) or operand.target is .TupleType(_)
      return ParsedType(if listed { operand.cursor } else { postpone(operand.cursor, state.start, operand.cursor.previous_end, "TS1354", "'readonly' type modifier is only permitted on array and tuple literal types.") }, .ReadonlyType(operand.target))
    }
    return ParsedType(operand.cursor, .KeyOf(operand.target))
  }
  var parsed = primary_type(state, depth, conditional:, dotted:)
  var level = depth
  while parsed.cursor.kind == .Punctuation and !parsed.cursor.newline and parsed.cursor.diagnostics.is_empty() and parsed.cursor.text in ["?", "!"] {
    let postfix = parsed.cursor
    let after = scanner.scan(postfix)
    break when postfix.text == "?" and (optional_tail or type_start(after, depth + 1))
    parsed = ParsedType(postpone(after, state.start, postfix.end, "TS17019", f"'{postfix.text}' at the end of a type is not valid TypeScript syntax."), parsed.target)
  }
  while parsed.cursor.text == "[" and ! parsed.cursor.newline and parsed.cursor.diagnostics.is_empty() {
    level += 1
    return ParsedType(reject(parsed.cursor, false), parsed.target) when level >= 48
    let inside = expect(parsed.cursor, "[")
    if inside.text == "]" {
      parsed = ParsedType(expect(inside, "]"), .ArrayType(parsed.target))
    } else {
      if inside.kind == .Punctuation and inside.text == "#" { return ParsedType(fail_token(inside, "TS1005", "']' expected."), parsed.target) }
      if !type_start(inside) { return ParsedType(fail_token(inside, "TS1005", "']' expected."), parsed.target) }
      let index = signature_type(inside, level)
      var closing = index.cursor
      if index.target is .KeyOf(_) and parsed.target is .ObjectType(_) and closing.diagnostics.is_empty() {
        closing.context.indexed_type_sites += [model.IndexedTypeSite(span: model.Span(start: inside.start, end: inside.end), object: parsed.target, index: index.target)]
      }
      parsed = ParsedType(expect_token(closing, "]"), .IndexedAccess(parsed.target, index.target))
    }
  }
  parsed
}

pure union_or_intersection(state: scanner.Cursor, depth: Int, intersection = false, conditional = true, dotted = true, first_checked = false, optional_tail = false) -> ParsedType {
  let operator = if intersection { "&" } else { "|" }
  let leading = state.text == operator
  var s = if leading { expect(state, operator) } else { state }
  var checked = first_checked and !leading
  var types: List[model.SignatureType] = []
  while s.diagnostics.is_empty() {
    let part = if !checked and depth < 48 and function_type_ahead(s) {
      let parsed = function_or_constructor_type(s, depth)
      let construct = parsed.target is .ConstructorType(_, _, _, _)
      let code = if construct { if intersection { "TS1388" } else { "TS1386" } } else { if intersection { "TS1387" } else { "TS1385" } }
      let message = if construct { if intersection { "Constructor type notation must be parenthesized when used in an intersection type." } else { "Constructor type notation must be parenthesized when used in a union type." } } else { if intersection { "Function type notation must be parenthesized when used in an intersection type." } else { "Function type notation must be parenthesized when used in a union type." } }
      ParsedType(postpone(parsed.cursor, s.previous_end, parsed.cursor.previous_end, code, message), parsed.target)
    } else if intersection {
      operator_type(s, depth, conditional:, dotted:, optional_tail:)
    } else {
      union_or_intersection(s, depth, intersection: true, conditional:, dotted:, first_checked: true, optional_tail:)
    }
    checked = false
    s = part.cursor
    types += [part.target]
    break when s.text != operator
    # Leave && and || to the expression enclosing an assertion.
    break when s.source.text.byte_at(s.end) == operator.byte_at(0)
    s = expect(s, operator)
  }
  return ParsedType(s, types[0]) when ! leading and types.len() == 1
  return ParsedType(s, .IntersectionType(types)) when intersection
  ParsedType(s, .UnionType(types))
}

pure never_numeric(value: model.ValueExpression) -> Bool {
  if let .ParenthesizedValue(inner) = value { return never_numeric(inner) }
  return true when value is .RegularExpression(_)
  if let .Scalar(literal) = value { return !(literal is .NumberLiteral(_) or literal == .NullLiteral) }
  value is .ObjectLiteral(_, _) or value is .ArrayLiteral(_, _) or value is .FunctionExpression(_) or value is .ClassExpression(_, _) or value is .TemplateValue(_, _)
}

pure ambient_source(name: Str) -> Bool { name.ends_with(".d.ts") }

pure pattern_end(state: scanner.Cursor) -> scanner.Cursor {
  var open = 0
  var s = state
  while s.kind != .End and s.diagnostics.is_empty() {
    if s.kind == .Punctuation and s.text in ["{", "["] { open += 1 }
    if s.kind == .Punctuation and s.text in ["}", "]"] { open -= 1 }
    s = scanner.scan(s)
    break when open == 0
  }
  s
}

pure starts_function_type(state: scanner.Cursor) -> Bool {
  return true when state.text == "<"
  var next = scanner.scan(state)
  while property_modifier_ahead(next) or misplaced_parameter_modifier(next) or stray_parameter_modifier_ahead(next) or this_modifier_ahead(next) { next = scanner.scan(next) }
  return true when next.text in [")", "."]
  let bound = next.text in ["{", "["] and next.kind == .Punctuation
  return false unless next.kind == .Word or bound
  let after = if bound { pattern_end(next) } else { scanner.scan(next) }
  return true when after.text in [":", "?", ",", "="]
  after.text == ")" and scanner.scan(after).text == "=" and scanner.scan(scanner.scan(after)).text == ">"
}

pure function_type_ahead(state: scanner.Cursor) -> Bool {
  return true when state.text == "new"
  return true when state.text == "abstract" and scanner.scan(state).text == "new"
  state.kind == .Punctuation and state.text in ["(", "<"] and starts_function_type(state)
}

pure function_or_constructor_type(state: scanner.Cursor, depth: Int) -> ParsedType {
  let abstract = state.text == "abstract"
  let construct = abstract or state.text == "new"
  let start = if abstract { scanner.scan(scanner.scan(state)) } else if construct { expect(state, "new") } else { state }
  let generic = parse_type_parameters(start, depth: depth + 1)
  let inputs = parameter_list(generic.cursor, depth + 1, loose: true)
  let arrow = expect_syntax(inputs.cursor, "=", message: "'=>' expected.")
  if arrow.start != arrow.previous_end {
    return ParsedType(reject(arrow, false), .ObjectType([]))
  }
  let entry = expect(arrow, ">")
  var output = return_type(entry, depth + 1)
  output.cursor = check_predicate(output.cursor, output.target, [parameter.name for parameter in inputs.parameters], entry)
  if construct and (output.target is .TypePredicate(_, _) or output.target is .Assertion(_, _)) {
    output.cursor = postpone(output.cursor, entry.start, output.cursor.previous_end, "TS1228", "A type predicate is only allowed in return type position for functions and methods.")
  }
  let popped = pop_type_params(output.cursor, generic)
  if construct {
    return ParsedType(popped, .ConstructorType(generic.parameters, inputs.parameters, output.target, abstract))
  }
  ParsedType(popped, .FunctionType(generic.parameters, inputs.parameters, output.target))
}

pure signature_type(state: scanner.Cursor, depth: Int, conditional = true, dotted = true, optional_tail = false) -> ParsedType {
  let leads_function = function_type_ahead(state)
  if leads_function and state.diagnostics.is_empty() and depth < 48 {
    return function_or_constructor_type(state, depth)
  }
  let check = union_or_intersection(state, depth, conditional:, dotted:, first_checked: !leads_function or depth >= 48, optional_tail:)
  var s = check.cursor
  return check when !conditional or s.text != "extends" or s.newline or ! s.diagnostics.is_empty()
  var checks: List[model.SignatureType] = []
  var bounds: List[model.SignatureType] = []
  var yeses: List[model.SignatureType] = []
  var first = check.target
  var tail: model.SignatureType = .NamedType([], [])
  while true {
    var clause = expect(s, "extends")
    clause.context.infers = true
    var bound = signature_type(clause, depth + 1, conditional: false)
    bound.cursor.context.infers = state.context.infers
    let yes = signature_type(expect_token(bound.cursor, "?"), depth + 1)
    checks += [first]
    bounds += [bound.target]
    yeses += [yes.target]
    s = expect_token(yes.cursor, ":")
    if function_type_ahead(s) and s.diagnostics.is_empty() and depth + 1 < 48 {
      let functions = function_or_constructor_type(s, depth + 1)
      tail = functions.target
      s = functions.cursor
      break
    }
    let next = union_or_intersection(s, depth + 1, conditional: true, dotted: true, optional_tail:)
    s = next.cursor
    if !s.diagnostics.is_empty() or s.text != "extends" or s.newline {
      tail = next.target
      break
    }
    first = next.target
  }
  var result = tail
  var index = checks.len() - 1
  while index >= 0 {
    result = .ConditionalType(checks[index], bounds[index], yeses[index], result)
    index -= 1
  }
  ParsedType(s, result)
}

type TypeParameters = {cursor: scanner.Cursor, parameters: List[model.TypeParameter], trailing: Bool = false, added: List[Str] = []}

pure pop_type_params(state: scanner.Cursor, header: TypeParameters) -> scanner.Cursor {
  return state when header.added.is_empty()
  var s = state
  s.context.active_type_params = [name for name in s.context.active_type_params if name not in header.added]
  s
}

pure parse_type_parameters(state: scanner.Cursor, depth = 0, variance = false, constant = true, declaration = false) -> TypeParameters {
  var s = state
  var declared = []
  var defaulted = false
  var trailing = false
  var added = []
  var type_parameters: List[model.TypeParameter] = []
    if s.text == "<" {
      let opening = s
      s = expect(s, "<")
      if s.text == ">" and !declaration { s = postpone(s, opening.start, s.end, "TS1098", "Type parameter list cannot be empty.") }
      while s.diagnostics.is_empty() and s.text != ">" {
        break when s.text in ["extends", "(", "{"]
        if s.kind == .Word and s.text in reserved_words and s.text not in ["const", "in"] { s = fail_token(s, "TS1139", "Type parameter declaration expected."); break }
        var modifiers = []
        while s.kind == .Word and s.text in type_modifiers and scanner.scan(s).kind == .Word and ! scanner.scan(s).newline and s.diagnostics.is_empty() {
          if s.text in ["in", "out", "const"] {
            if s.text in ["in", "out"] and s.text in modifiers { s = postpone(s, s.start, s.end, "TS1030", f"'{s.text}' modifier already seen.") }
            if s.text != "const" and !variance { s = postpone(s, s.start, s.end, "TS1274", f"'{s.text}' modifier can only appear on a type parameter of a class, interface or type alias.") }
            if s.text == "const" and !constant { s = postpone(s, s.start, s.end, "TS1277", "'const' modifier can only appear on a type parameter of a function, method or class.") }
            if s.text == "in" and "out" in modifiers { s = postpone(s, s.start, s.end, "TS1029", "'in' modifier must precede 'out' modifier.") }
          } else {
            s = postpone(s, s.start, s.end, "TS1273", f"'{s.text}' modifier cannot appear on a type parameter")
          }
          modifiers += [s.text]
          s = scanner.scan(s)
        }
        if s.kind != .Word and s.kind != .End { s = fail_token(s, "TS1139", "Type parameter declaration expected."); break }
        let site = s
        let name = s.text
        s = type_name(s, "TS2368", "Type parameter")
        # A type parameter is in scope in its own and later siblings' constraints and defaults.
        if name != "" and name not in s.context.active_type_params {
          s.context.active_type_params += [name]
          added += [name]
        }
        var constraint: model.SignatureType? = null
        if s.text == "extends" {
          let keyword = expect(s, "extends")
          s = keyword
          if s.text == "await" and (s.context.async_context not in [await_none, await_script] or !s.context.script) {
            var lead = keyword
            if lead.context.async_context in [await_none, await_script] { lead.context.async_context = await_module }
            let parsed = expression(lead, minimum: unary_precedence, depth: depth + 1)
            s = parsed.cursor
            s.context.async_context = keyword.context.async_context
          } else {
            let bound = signature_type(keyword, depth)
            constraint = bound.target
            s = bound.cursor
          }
        }
        var fallback: model.SignatureType? = null
        if initializer_equals(s) {
          let initial = signature_type(expect(s, "="), depth)
          fallback = initial.target
          s = initial.cursor
        }
        if name in declared { s = postpone(s, site.start, site.end, "TS2300", f"Duplicate identifier '{name}'.") }
        if fallback == null and defaulted { s = postpone(s, site.start, s.previous_end, "TS2706", "Required type parameters may not follow optional type parameters.") }
        if fallback != null { defaulted = true }
        declared += [name]
        type_parameters += [model.TypeParameter(name:, constraint:, fallback:, modifiers:)]
        break when s.text in ["extends", "implements", "(", "{", ">"] or s.kind == .End
        if s.text != "," { s = fail_token(s, "TS1005", "',' expected."); break }
        s = expect(s, ",")
        if s.text == ">" { trailing = true }
        break when s.text == ">"
      }
      s = if s.text in ["extends", "implements", "(", "{"] { expect_syntax(s, ">") } else { expect(s, ">") }
    }
  for parameter in type_parameters {
    if parameter.name != "" and parameter.name not in s.context.type_params { s.context.type_params += [parameter.name] }
  }
  TypeParameters(s, type_parameters, trailing:, added:)
}

type ClassBody = {cursor: scanner.Cursor, base: model.TypeRef?, members: List[model.ClassMember]}

pure class_body(state: scanner.Cursor) -> ClassBody {
  var s = state
  var base: model.TypeRef? = null
  if s.text == "extends" {
    let parent = reference(expect(s, "extends"))
    base = parent.ref
    s = parent.cursor
  }
  s = expect(s, "{")
  let elements = collect {
    while s.diagnostics.is_empty() and s.text != "}" {
      let private = s.text == "private"
      if private {
        s = expect(s, "private")
        if s.newline { s = reject(s, false) }
      }
      let static = s.text == "static"
      if static { s = expect(s, "static") }
      if s.text == "constructor" { s = reject(s, false) }
      let name = s.text
      s = name_token(s)
      if s.text == "(" or s.text == "<" {
        let method = function_signature(s, false)
        yield model.ClassMember(name:, private:, static:, kind: .Method(method.signature))
        s = method.cursor
      } else {
        var target: model.SignatureType? = null
        if s.text == ":" {
          let parsed = signature_type(expect(s, ":"), 0)
          target = parsed.target
          s = parsed.cursor
        }
        yield model.ClassMember(name:, private:, static:, kind: .Field(target))
      }
      if s.text == ";" {
        s = expect(s, ";")
      } else if s.text != "}" and ! s.newline {
        s = reject(s, false)
      }
    }
  }
  ClassBody(cursor: s, base:, members: elements)
}

type ParsedSignature = {cursor: scanner.Cursor, signature: model.Signature}

type ParameterList = {cursor: scanner.Cursor, parameters: List[model.Parameter]}

pure initializer_equals(state: scanner.Cursor) -> Bool {
  state.text == "=" and operator_text(state) == "="
}

pure parameter_list(state: scanner.Cursor, depth: Int, loose = false) -> ParameterList {
  var s = expect_token(state, "(")
  var first = true
  var optional = false
  var this_span: model.Span? = null
  var parameters_seen = 0
  var parameters: List[model.Parameter] = []
    while s.diagnostics.is_empty() and s.text != ")" {
      if s.kind != .Word and s.text not in [".", "{", "["] { s = fail_token(s, "TS1138", "Parameter declaration expected."); break }
      let {start, previous_end: lead, ..} = s
      let property = property_modifier_ahead(s)
      let property_mark = s.deferred.len()
      if property { s = property_modifier_sequence(s, true) }
      var modified = false
      while s.diagnostics.is_empty() {
        if this_modifier_ahead(s) {
          modified = true
          s = scanner.scan(s)
        } else if misplaced_parameter_modifier(s) {
          s = scanner.scan(postpone(s, s.start, s.end, "TS1090", f"'{s.text}' modifier cannot appear on a parameter."))
        } else if stray_parameter_modifier_ahead(s) {
          let problem = parameter_modifier_problem(s.text)
          s = scanner.scan(postpone(s, s.start, s.end, problem.code, problem.message))
        } else { break }
      }
      var kind = model.RequiredParameter
      if s.text == "." {
        kind = .RestParameter
        s = ellipsis(s)
      }
      if s.text == "this" and kind == .RequiredParameter and (property or modified) {
        s = fail_span(s, lead, s.previous_end, "TS1433", "Neither decorators nor modifiers may be applied to 'this' parameters.")
      }
      var name = s.text
      let {start: name_start, end: name_end, ..} = s
      let pattern = loose and s.kind == .Punctuation
      if pattern {
        s = binding_pattern(s, depth + 1).cursor
        name = s.source.text.byte_slice(name_start, s.previous_end - name_start)
      } else if name == "this" and kind == .RequiredParameter {
        kind = .ThisParameter
        if s.diagnostics.is_empty() {
          if optional { s = postpone(s, s.start, s.end, "TS1016", "A required parameter cannot follow an optional parameter.") }
          if let earlier = this_span {
            s = postpone(s, earlier.start, earlier.end, "TS2300", "Duplicate identifier 'this'.")
            s = postpone(s, s.start, s.end, "TS2300", "Duplicate identifier 'this'.")
          } else {
            this_span = model.Span(start: s.start, end: s.end)
          }
          if !first { s = postpone(s, s.start, s.end, "TS2680", "A 'this' parameter must be the first parameter.") }
        }
        s = expect(s, "this")
      } else if s.kind == .Word and s.text in reserved_words and s.text not in ["this"] {
        s = if kind == .RequiredParameter and s.text in parameter_keywords { fail_token(s, "TS1390", f"'{s.text}' is not allowed as a parameter name.") } else { fail_token(s, "TS1359", f"Identifier expected. '{s.text}' is a reserved word that cannot be used here.") }
      } else {
        s = name_token(s)
      }
      if property and s.diagnostics.is_empty() { s = postpone_at(s, property_mark, start, name_end, "TS2369", "A parameter property is only allowed in a constructor implementation.") }
      if !pattern and kind != .ThisParameter { s = strict_parameter(s, name, name_start, name_end) }
      if s.text == "?" and kind == .RequiredParameter {
        kind = .OptionalParameter
        s = expect(s, "?")
      } else if s.text == "?" and kind == .RestParameter {
        s = expect(postpone(s, s.start, s.end, "TS1047", "A rest parameter cannot be optional."), "?")
      }
      if kind == .OptionalParameter {
        optional = true
      } else if optional and kind == .RequiredParameter {
        s = postpone(s, name_start, name_end, "TS1016", "A required parameter cannot follow an optional parameter.")
      }
      let position = parameters_seen
      parameters_seen += 1
      if loose and s.text != ":" and kind == .ThisParameter {
        parameters += [model.Parameter(name, kind, .NamedType(["any"], []))]
      } else if loose and s.text != ":" and kind == .RestParameter {
        s = postpone(s, name_start - 3, name_end, "TS7019", f"Rest parameter '{name}' implicitly has an 'any[]' type.")
        parameters += [model.Parameter(name, kind, .NamedType(["any"], []))]
      } else if loose and s.text != ":" and !initializer_equals(s) and name in predefined_types {
        s = postpone(s, name_start, name_end, "TS7051", f"Parameter has a name but no type. Did you mean 'arg{position}: {name}'?")
        parameters += [model.Parameter(name, kind, .NamedType(["any"], []))]
      } else if loose and initializer_equals(s) {
        parameters += [model.Parameter(name, kind, .NamedType(["any"], []))]
      } else if loose and s.text != ":" {
        s = postpone(s, name_start, name_end, "TS7006", f"Parameter '{name}' implicitly has an 'any' type.")
        parameters += [model.Parameter(name, kind, .NamedType(["any"], []))]
      } else {
        let input = signature_type(expect(s, ":"), depth)
        parameters += [model.Parameter(name, kind, input.target)]
        s = input.cursor
      }
      if initializer_equals(s) {
        guard loose else { s = reject(s, false); break }
        s = expression(expect(s, "="), depth: depth + 1).cursor
        s = postpone(s, name_start, s.previous_end, "TS2371", "A parameter initializer is only allowed in a function or constructor implementation.")
      }
      if s.text not in [",", ")"] { s = fail_token(s, "TS1005", "',' expected."); break }
      break when s.text != ","
      first = false
      let comma = s
      s = expect(s, ",")
      if kind == .RestParameter { s = rest_position(s, comma, name_start - 3) }
    }
  ParameterList(expect_token(s, ")"), parameters)
}

pure function_signature(state: scanner.Cursor, exported: Bool, depth = 0) -> ParsedSignature {
  let generic = parse_type_parameters(state, depth:)
  let inputs = parameter_list(generic.cursor, depth)
  let at = expect(inputs.cursor, ":")
  let output = return_type(at, depth)
  let cursor = pop_type_params(check_predicate(output.cursor, output.target, [parameter.name for parameter in inputs.parameters], at), generic)
  ParsedSignature(cursor:, signature: model.Signature(exported:, type_parameters: generic.parameters, parameters: inputs.parameters, result: output.target))
}

pure required_shape(elements: model.TypeMembers, exported: Bool) -> model.Shape? {
  return null when elements.is_empty()
  let properties = collect {
    for element in elements {
      if let .RequiredProperty(property) = element { yield property }
    }
  }
  return null unless properties.len() == elements.len()
  model.Shape(properties, exported)
}

pure supported_generic(properties: List[model.Property], name: Str, annotation: Str) -> Bool {
  let parameter = model.TypeRef(name: annotation, argument: "")
  let recursive = model.TypeRef(name:, argument: annotation)
  var names = []
  var uses_parameter = false
  for member in properties {
    return false when member.name in names or member.target not in [parameter, recursive]
    if member.target == parameter { uses_parameter = true }
    names += [member.name]
  }
  uses_parameter
}

pure generic_interface(state: scanner.Cursor, exported: Bool, variance: model.Variance, name: Str, annotation: Str) -> ParsedInterface {
  var s = state
  var base: model.TypeRef? = null
  if s.text == "extends" {
    let parent = reference(expect(s, "extends"))
    base = parent.ref
    s = parent.cursor
  }
  let body = object_members(s, 0, literal: false)
  if base == null and variance == .Unspecified {
    if let shape = required_shape(body.elements, exported) {
      if supported_generic(shape.properties, name, annotation) {
        return ParsedInterface(body.cursor, .Generic(shape))
      }
    }
  }
  ParsedInterface(body.cursor, .GenericInterface(model.GenericDeclaration(exported:, variance:, base:, properties: body.elements)))
}

pure heritage_object(state: scanner.Cursor) -> Bool {
  let inside = scanner.scan(state)
  state.text == "{" and (inside.text != "}" or scanner.scan(inside).text in [",", "{", "extends", "implements"])
}

pure interface_template(header: TypeParameters, exported: Bool) -> ParsedInterface {
  var s = header.cursor
  if s.text == "extends" and scanner.scan(s).text == "{" and !heritage_object(scanner.scan(s)) {
    s = expect(s, "extends")
    s = postpone(s, s.previous_end, s.previous_end, "TS1097", "'extends' list cannot be empty.")
  }
  let bases = collect {
    if s.text == "extends" {
      s = expect(s, "extends")
      while s.diagnostics.is_empty() {
        let site = s
        let parent = if s.kind == .Word and identifier(s.text) { primary_type(s, 0, dotted: false) } else { ParsedType(s, .ObjectType([])) }
        if parent.target is .NamedType(_, _) and parent.cursor.text not in ["(", "?", "[", "!"] {
          s = parent.cursor
          yield parent.target
        } else {
          let value = expression(site, minimum: 100, depth: 1)
          s = value.cursor
          if s.text == "<" { s = erase_type_arguments(s, 0) }
          s = postpone(s, site.start, s.previous_end, "TS2499", "An interface can only extend an identifier/qualified-name with optional type arguments.")
        }
        break unless s.text == ","
        let comma = s
        s = expect(s, ",")
        if s.text == "{" { s = fail_token(comma, "TS1009", "Trailing comma not allowed."); break }
      }
    }
  }
  while s.text == "extends" and s.diagnostics.is_empty() {
    s = expect(postpone(s, s.start, s.end, "TS1172", "'extends' clause already seen."), "extends")
    while s.diagnostics.is_empty() {
      s = signature_type(s, 0, conditional: false).cursor
      break when s.text != ","
      s = expect(s, ",")
    }
  }
  if s.text == "implements" {
    s = postpone(s, s.start, s.end, "TS1176", "Interface declaration cannot have 'implements' clause.")
    s = expect(s, "implements")
    while s.diagnostics.is_empty() {
      s = signature_type(s, 0, conditional: false).cursor
      break when s.text != ","
      s = expect(s, ",")
    }
  }
  let body = object_members(s, 0, literal: false)
  s = body.cursor
  ParsedInterface(s, .TemplateInterface(model.InterfaceTemplate(exported:, parameters: header.parameters, bases:, members: body.elements)))
}

pure with_fallback(narrow: ParsedInterface, header: TypeParameters, exported: Bool) -> ParsedInterface {
  return narrow when narrow.cursor.diagnostics.is_empty()
  interface_template(header, exported)
}

type Specifier = {name: Str, original: Str, kind: model.Kind, named: model.Span? = null, at: Int = 0, member: model.Span? = null}

pure import_phase(state: scanner.Cursor) -> Bool {
  return false unless state.text in ["source", "defer"]
  let next = scanner.scan(state)
  if next.text == "from" { scanner.scan(next).kind != .Quoted } else { next.text not in [",", "="] }
}

pure import_type_modifier(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word and state.text == "type"
  let next = scanner.scan(state)
  let following = scanner.scan(next)
  let modifier = next.text != "from" or (next.kind == .Word and following.text in ["from", "="])
  let produces = next.kind == .Word or next.text in ["*", "{"]
  modifier and produces
}

pure type_modifier(state: scanner.Cursor) -> Bool {
  return false unless state.text == "type"
  let next = scanner.scan(state)
  return next.kind == .Quoted when next.kind != .Word
  return true unless next.text == "as"
  let alias = scanner.scan(next)
  return true when alias.text in [",", "}"]
  alias.text == "as" and scanner.scan(alias).kind in [scanner.Word, scanner.Quoted]
}

pure setter_operation(state: scanner.Cursor) -> model.AssignmentOperator? {
  return null unless state.kind == .Word and state.diagnostics.is_empty()
  let operator = scanner.scan(state).text
  return .Assign when operator == "="
  return .AddAssign when operator == "+="
  return .SubtractAssign when operator == "-="
  null
}

pure decimal(s: scanner.Cursor) -> Int? {
  return null unless s.kind == .Integer and s.diagnostics.is_empty()
  guard let number = s.text.parse_int() else { return null }
  return null when s.text != f"{number}"
  number
}

type NamespaceBlock = {cursor: scanner.Cursor, body: List[model.Statement]}

pure namespace_block(state: scanner.Cursor) -> NamespaceBlock {
  var s = expect(state, "{")
  let body = collect {
    while s.diagnostics.is_empty() and s.text != "}" {
      let start = s.start
      let exported = s.text == "export"
      if exported { s = expect(s, "export") }
      let keyword = s.text
      if keyword not in ["interface", "const"] {
        s = reject(s, false)
        break
      }
      s = expect(s, keyword)
      let name = s.text
      s = name_token(s)
      let kind: model.Kind = if keyword == "interface" {
        let parsed = ambient_interface(s, exported)
        s = expect(parsed.cursor, "}")
        parsed.kind
      } else {
        let annotation = annotation_list(expect(s, ":"))
        s = annotation.cursor
        if s.text == ";" {
          s = expect(s, ";")
        } else if ! s.newline and s.text != "}" {
          s = reject(s, false)
        }
        .Ambient(model.Variable(binding: .Const, exported:, targets: annotation.targets))
      }
      let span = model.Span(start:, end: s.previous_end)
      yield model.Statement(kind:, span:, name:, annotation: "", value: "", specifier: "")
    }
  }
  NamespaceBlock(s, body)
}

pure is_import_alias(state: scanner.Cursor) -> Bool {
  let alias = scanner.scan(state)
  alias.kind == .Word and scanner.scan(alias).text == "="
}

type Body = {cursor: scanner.Cursor, statements: List[model.BodyStatement]}

pure procedure_body(state: scanner.Cursor, depth: Int) -> Body {
  return Body(reject(state, false), []) when depth >= 48
  var s = state
  var statements: List[model.BodyStatement] = []
  while s.text != "}" and s.diagnostics.is_empty() {
    if s.text == "for" {
      s = expect(expect(s, "for"), "(")
      var binding = model.Let
      if s.text == "const" { binding = .Const }
      if s.text == "var" { binding = .Var }
      if s.text not in ["let", "const", "var"] { s = reject(s, false); break }
      s = expect(s, s.text)
      let name = s.text
      if name in ["arguments", "eval"] { s = reject(s, false); break }
      s = expect(name_token(s), "of")
      let iterable = s.text
      s = expect(expect(name_token(s), ")"), "{")
      let body = procedure_body(s, depth + 1)
      s = expect(body.cursor, "}")
      statements += [.ForOf(model.Iteration(binding:, name:, iterable:), body.statements)]
    } else {
      let receiver = s.text
      s = expect(name_token(s), ".")
      let method = s.text
      if s.kind != .Word or s.end - s.start != method.byte_len() { s = reject(s, false); break }
      s = expect(expect(scanner.scan(s), "("), ")")
      if s.text == ";" or (!s.newline and s.text != "}") { s = expect(s, ";") }
      statements += [.MethodCall(receiver, method)]
    }
  }
  Body(s, statements)
}

type ParsedFunction = {cursor: scanner.Cursor, body: model.FunctionBody}

pure function_body(state: scanner.Cursor, signature: model.Signature) -> ParsedFunction {
  var s = state
  var locals = []
  for parameter in signature.parameters {
    continue when parameter.kind == .ThisParameter
    if parameter.name in ["eval", "arguments"] or parameter.name in locals { s = reject(s, false) }
    locals += [parameter.name]
  }
  var actions: List[model.FunctionAction] = []
    while s.diagnostics.is_empty() and s.text != "return" {
      if s.text == "{" { s = reject(s, false); break }
      var binding = null
      if s.text == "const" {
        s = expect(s, "const")
        binding = s.text
        if s.text in ["eval", "arguments"] or s.text in locals { s = reject(s, false) }
        locals += [s.text]
        s = expect(name_token(s), "=")
      }
      let call = expression(s)
      s = call.cursor
      if !(call.value is .Apply(_, _)) { s = reject(s, false); break }
      if s.text == ";" or !s.newline { s = expect(s, ";") }
      actions += [model.FunctionAction(binding:, call: call.value)]
    }
  s = expect(s, "return")
  if s.newline { s = reject(s, false) }
  let returned = s.text
  s = name_token(s)
  var assertion: model.SignatureType? = null
  if s.text == "as" and ! s.newline {
    let cast = signature_type(expect(s, "as"), 0)
    assertion = cast.target
    s = cast.cursor
  }
  if s.text == ";" { s = expect(s, ";") }
  ParsedFunction(cursor: s, body: model.FunctionBody(actions:, returned:, assertion:))
}

type ParsedArrow = {cursor: scanner.Cursor, declaration: model.ArrowDeclaration}

pure arrow_initializer(state: scanner.Cursor, exported: Bool, target: model.SignatureType?) -> ParsedArrow {
  let {context: {scopes: outer_scopes, function_scope: outer_function_scope, ..}, ..} = state
  let opening = expect(state, "(")
  let scope_chain = [@outer_scopes, opening.context.next_scope]
  var s = {...opening, context: {...opening.context, scopes: scope_chain, next_scope: opening.context.next_scope + 1, function_scope: scope_chain}}
  var names = []
  var parameters: List[model.ArrowParameter] = []
    while s.diagnostics.is_empty() and s.text != ")" {
      let name = s.text
      if name in ["eval", "arguments"] or name in names { s = reject(s, false); break }
      names += [name]
      s = note_binding(name_token(s), name)
      var annotation: model.SignatureType? = null
      if s.text == ":" {
        let input = signature_type(expect(s, ":"), 0)
        annotation = input.target
        s = input.cursor
        s = note_parameter_name(s, name, input.target)
      }
      parameters += [model.ArrowParameter(name, annotation)]
      break when s.text != ","
      s = expect(s, ",")
    }
  s = expect(s, ")")
  var result: model.SignatureType? = null
  if s.text == ":" {
    let at = expect(s, ":")
    let output = return_type(at)
    result = output.target
    s = check_predicate(output.cursor, result, names, at)
  }
  if s.newline { s = reject(s, false) }
  s = expect(s, "=")
  if s.start != s.previous_end { s = reject(s, false) }
  s = expect(s, ">")
  var body = model.ArrowBlock(model.inline([]))
  if s.text == "{" {
    let block = function_block(s, 0)
    body = .ArrowBlock(suite(block))
    s = expect(block.cursor, "}")
  } else {
    let concise = expression(s)
    body = .Concise(concise.value)
    s = concise.cursor
  }
  s.context.scopes = outer_scopes
  s.context.function_scope = outer_function_scope
  ParsedArrow(cursor: s, declaration: model.ArrowDeclaration(exported:, target:, parameters:, result:, body:))
}

pure return_type(state: scanner.Cursor, depth = 0) -> ParsedType {
  let assertion = state.text == "asserts"
  let parameter = if assertion { expect(state, "asserts") } else { state }
  return signature_type(state, depth) when assertion and parameter.newline
  if parameter.kind == .Word and (identifier(parameter.text) or parameter.text == "this") {
    let next = if parameter.text == "this" { scanner.scan(parameter) } else { name_token(parameter) }
    if next.text == "is" and !next.newline {
      let target = signature_type(expect(next, "is"), depth)
      if assertion { return ParsedType(target.cursor, .Assertion(parameter.text, target.target)) }
      return ParsedType(target.cursor, .TypePredicate(parameter.text, target.target))
    }
    return ParsedType(next, .Assertion(parameter.text, null)) when assertion
  }
  signature_type(state, depth)
}

pure spelled(s: scanner.Cursor, text: Str) -> Bool {
  return false unless s.diagnostics.is_empty() and s.start + text.byte_len() <= s.source.text.byte_len()
  s.source.text.byte_slice(s.start, text.byte_len()) == text
}

pure trivia_follows(s: scanner.Cursor) -> Bool {
  let next = s.source.text.byte_at(s.end) ?? -1
  next in trivia_bytes or next >= 128
}

pure skip(state: scanner.Cursor, count: Int) -> scanner.Cursor {
  var s = state
  for _ in range(count) { s = scanner.scan(s) }
  s
}

pure postpone_at(state: scanner.Cursor, index: Int, start: Int, end: Int, code: Str, message: Str) -> scanner.Cursor {
  var s = state
  let item = model.Diagnostic(category: .Semantic, code:, message:, file: s.source.id, span: model.Span(start:, end:))
  s.deferred = s.deferred[0..index] + [item] + s.deferred[index..s.deferred.len()]
  s
}

pure redeclaration_at(state: scanner.Cursor, span: model.Span, name: Str) -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  var s = state
  s.diagnostics += [
    model.Diagnostic(
      category: .Unsupported,
      code: "unsupported",
      message: f"Unsupported syntax: redeclaration of '{name}'",
      file: s.source.id,
      span:,
    ),
  ]
  s
}

pure fail_token(state: scanner.Cursor, code: Str, message: Str, category = model.Syntax) -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  var s = state
  let at = if s.kind == .End and code not in ["TS1005", "TS1472"] { s.previous_end } else { s.start }
  s.diagnostics += [
    model.Diagnostic(
      category:,
      code:,
      message:,
      file: s.source.id,
      span: model.Span(start: at, end: if s.kind == .End { at } else { s.end }),
    ),
  ]
  s
}

pure prepend_span(state: scanner.Cursor, start: Int, end: Int, code: Str, message: Str) -> scanner.Cursor {
  var s = state
  s.diagnostics = [model.Diagnostic(category: .Syntax, code:, message:, file: s.source.id, span: model.Span(start:, end:))] + s.diagnostics
  s
}

pure leading_number_error(statement: scanner.Cursor, token: scanner.Cursor) -> scanner.Cursor {
  var s = token
  let bigint = s.text.ends_with("n")
  guard bigint and !s.diagnostics.is_empty() and s.diagnostics[0].span.start > statement.start else {
    return fail_span(token, statement.start, statement.end, "TS1434", "Unexpected keyword or identifier.")
  }
  let diag = model.Diagnostic(category: .Syntax, code: "TS1434", message: "Unexpected keyword or identifier.", file: s.source.id, span: model.Span(start: statement.start, end: statement.end))
  s.diagnostics = [diag] + s.diagnostics
  s
}

pure fail_span(state: scanner.Cursor, start: Int, end: Int, code: Str, message: Str) -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  var s = state
  s.diagnostics += [model.Diagnostic(category: .Syntax, code:, message:, file: s.source.id, span: model.Span(start:, end:))]
  s
}

pure unsupported_span(state: scanner.Cursor, start: Int, end: Int, construct: Str) -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  var s = state
  s.diagnostics += [
    model.Diagnostic(category: .Unsupported, code: "unsupported", message: f"Unsupported syntax: {construct}", file: s.source.id, span: model.Span(start:, end:)),
  ]
  s
}

pure postpone(state: scanner.Cursor, start: Int, end: Int, code: Str, message: Str) -> scanner.Cursor {
  var s = state
  s.deferred += [model.Diagnostic(category: .Semantic, code:, message:, file: s.source.id, span: model.Span(start:, end:))]
  s
}

pure strict_name(token: scanner.Cursor) -> model.Diagnostic? {
  return null unless token.text in ["eval", "arguments"]
  let enclosed = token.context.class_depth > 0
  model.Diagnostic(
    category: .Semantic,
    code: if enclosed { "TS1210" } else { "TS1215" },
    message: if enclosed { f"Code contained in a class is evaluated in JavaScript's strict mode which does not allow this use of '{token.text}'. For more information, see https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Strict_mode." } else { f"Invalid use of '{token.text}'. Modules are automatically in strict mode." },
    file: token.source.id,
    span: model.Span(start: token.start, end: token.end),
  )
}

pure written_name(state: scanner.Cursor, value: model.ValueExpression, start: Int) -> scanner.Cursor {
  let name = reference_name(value)
  return state unless value == .ReadName(name)
  var token = state
  token.text = name
  token.start = start
  token.end = start + name.byte_len()
  guard let problem = strict_name(token) else { return state }
  var s = state
  s.deferred += [problem]
  s
}

pure bind_name(state: scanner.Cursor, token: scanner.Cursor) -> scanner.Cursor {
  var s = state
  if !s.context.bound.is_empty() { s.context.bound += [token.text] }
  guard let problem = strict_name(token) else { return s }
  s.deferred += [problem]
  s
}

pure strict_parameter(state: scanner.Cursor, name: Str, start: Int, end: Int) -> scanner.Cursor {
  return state when state.context.ambient_depth > 0 or name not in ["eval", "arguments"]
  var token = state
  token.text = name
  token.start = start
  token.end = end
  guard let problem = strict_name(token) else { return state }
  var s = state
  s.deferred += [problem]
  s
}

pure unsupported_construct(state: scanner.Cursor, construct: Str) -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  var s = state
  s.diagnostics += [
    model.Diagnostic(
      category: .Unsupported,
      code: "unsupported",
      message: f"Unsupported syntax: {construct}",
      file: s.source.id,
      span: model.Span(start: s.start, end: s.end),
    ),
  ]
  s
}

type ParsedPattern = {cursor: scanner.Cursor, pattern: model.Pattern}

pure rest_comma(comma: scanner.Cursor, target_start: Int) -> scanner.Cursor {
  let next = scanner.scan(comma)
  if next.text in ["]", "}"] {
    return postpone(comma, comma.start, comma.end, "TS1013", "A rest parameter or binding pattern may not have a trailing comma.")
  }
  postpone(comma, target_start, comma.previous_end, "TS2462", "A rest element must be last in a destructuring pattern.")
}

pure binding_name(state: scanner.Cursor) -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  return fail_token(state, "TS1359", f"Identifier expected. '{state.text}' is a reserved word that cannot be used here.") when state.kind == .Word and state.text in reserved_words and state.text not in ["this", "in", "return"]
  return fail_token(state, "TS1003", "Identifier expected.") when state.kind != .Word
  bind_name(name_token(state), state)
}

pure binding_pattern(state: scanner.Cursor, depth: Int) -> ParsedPattern {
  let empty = model.NamePattern("")
  return ParsedPattern(reject(state, false), empty) when depth >= 48 or !state.diagnostics.is_empty()
  var s = state
  if state.text == "{" {
    s = expect(s, "{")
    var properties: List[model.PatternProperty] = []
      while s.diagnostics.is_empty() and s.kind != .End and s.text != "}" {
        if s.text == "." and !ellipsis_ahead(s) {
          s = fail_token(s, "TS1180", "Property destructuring pattern expected.")
          break
        }
        if s.kind != .Word and s.text != "[" and s.text != "#" and s.text != "." and s.kind not in [scanner.Quoted, scanner.Integer, scanner.Numeric] {
          s = fail_token(s, "TS1180", "Property destructuring pattern expected.")
          break
        }
        if s.text == "." {
          s = ellipsis(s)
          let {start: target_start, text: property, ..} = s
          let rest_written = written_word(s)
          var target: model.Pattern = .NamePattern(rest_written)
          var rest_name = ""
          var rest_key_written = ""
          let reserved_rest = s.kind == .Word and s.text in reserved_words
          if reserved_rest and scanner.scan(s).text != ":" {
            s = fail_token(scanner.scan(s), "TS1005", "':' expected.")
            break
          }
          s = if reserved_rest { scanner.scan(s) } else { binding_name(s) }
          if s.text == ":" {
            s = expect(s, ":")
            rest_name = property
            rest_key_written = rest_written
            let bound = s
            target = .NamePattern(written_word(bound))
            s = if bound.kind == .Word and bound.text in reserved_words { reject(bound, false) } else { binding_name(bound) }
            s = postpone(s, bound.start, bound.end, "TS2566", "A rest element cannot have a property name.")
          }
          var fallback: model.ValueExpression? = null
          if initializer_equals(s) {
            let eq = s
            let initial = expression(scanner.scan(eq), depth: depth + 1)
            fallback = initial.value
            s = postpone(initial.cursor, eq.start, eq.end, "TS1186", "A rest element cannot have an initializer.")
          }
          properties += [model.PatternProperty(key: rest_name, target:, fallback:, rest: true, written: rest_key_written)]
          if s.text == "," {
            s = expect(rest_comma(s, target_start), ",")
            continue
          }
          break
        }
        var key = s.text
        let key_token = s
        var property_span: model.Span? = model.Span(start: key_token.start, end: key_token.end)
        var computed: model.ValueExpression? = null
        var written_key = ""
        if key == "[" {
          property_span = null
          let inner = sequence(expect(s, "["), depth + 1)
          s = inner.cursor
          if inner.value is .Sequence(_, _) { s = unsupported_span(s, key_token.start, s.end, "comma expression in a destructuring key") }
          s = expect_token(s, "]")
          computed = inner.value
          key = ""
        } else if s.text == "#" and s.kind == .Punctuation {
          let hash = s
          let named = private_name(s)
          if !named.diagnostics.is_empty() { s = reject(hash, false); break }
          key = "#" + named.text
          written_key = private_written(named)
          s = scanner.scan(named)
          if s.text != ":" {
            s = fail_token(s, "TS1005", "':' expected.")
            properties += [model.PatternProperty(key:, target: .NamePattern(""), fallback: null, computed: null, renamed: false)]
            break
          }
          s = postpone(s, hash.start, named.end, "TS18064", "Private identifiers cannot be used in destructuring patterns.")
        } else if s.kind in [scanner.Quoted, scanner.Integer, scanner.Numeric] {
          s = scanner.scan(s)
          if s.text != ":" { s = fail_token(s, "TS1005", "':' expected.") }
        } else {
          if key_token.end - key_token.start != key_token.text.byte_len() { written_key = written_word(key_token) }
          s = module_export_name(s)
        }
        if computed != null and s.text != ":" { s = fail_token(s, "TS1005", "':' expected.") }
        var target = model.NamePattern(key)
        let renamed = s.text == ":"
        if renamed {
          let nested = binding_pattern(expect(s, ":"), depth + 1)
          target = nested.pattern
          s = nested.cursor
        } else if ! identifier(key) {
          s = fail_token(s, "TS1005", "':' expected.")
        } else {
          s = bind_name(reserved_use(s, key_token), key_token)
        }
        var fallback: model.ValueExpression? = null
        if initializer_equals(s) {
          let initial = expression(expect(s, "="), depth: depth + 1)
          fallback = initial.value
          s = initial.cursor
        }
        properties += [model.PatternProperty(key:, target:, fallback:, computed:, renamed:, written: written_key, span: property_span)]
        if s.kind != .End and s.text not in [",", "}"] { s = fail_token(s, "TS1005", "',' expected.") }
        break when s.text != ","
        s = expect(s, ",")
      }
    if s.diagnostics.is_empty() and s.text != "}" {
      s = if s.kind == .End { fail_token(s, "TS1005", "'}' expected.") } else { fail_token(s, "TS1005", "',' expected.") }
    }
    return ParsedPattern(expect(s, "}"), .ObjectPattern(properties, trailing_comma(s)))
  }
  if state.text == "[" {
    s.context.array_pattern_starts += [state.start]
    s = expect(s, "[")
    let elements = collect {
      while s.diagnostics.is_empty() and s.kind != .End and s.text != "]" {
        if s.text == "," {
          yield model.PatternElement(target: null, fallback: null)
          s = expect(s, ",")
          continue
        }
        if s.text == "." {
          let target_start = ellipsis(s).start
          let nested = binding_pattern(ellipsis(s), depth + 1)
          var fallback: model.ValueExpression? = null
          s = nested.cursor
          if initializer_equals(s) {
            let eq = s
            let initial = expression(scanner.scan(eq), depth: depth + 1)
            fallback = initial.value
            s = postpone(initial.cursor, eq.start, eq.end, "TS1186", "A rest element cannot have an initializer.")
          }
          yield model.PatternElement(target: nested.pattern, fallback:, rest: true)
          if s.text == "," {
            s = expect(rest_comma(s, target_start), ",")
            continue
          }
          break
        }
        if (s.kind != .Word and s.text not in ["[", "{"]) or (s.kind == .Word and s.text in reserved_words) { s = fail_token(s, "TS1181", "Array element destructuring pattern expected."); break }
        let nested = binding_pattern(s, depth + 1)
        s = nested.cursor
        var fallback: model.ValueExpression? = null
        if initializer_equals(s) {
          let initial = expression(expect(s, "="), depth: depth + 1)
          fallback = initial.value
          s = initial.cursor
        }
        yield model.PatternElement(target: nested.pattern, fallback:)
        if s.kind != .End and s.text not in [",", "]"] { s = fail_token(s, "TS1005", "',' expected.") }
        break when s.text != ","
        s = expect(s, ",")
      }
    }
    if s.diagnostics.is_empty() and s.text != "]" {
      s = if s.kind == .End { fail_token(s, "TS1005", "']' expected.") } else { fail_token(s, "TS1005", "',' expected.") }
    }
    return ParsedPattern(expect(s, "]"), .ArrayPattern(elements, trailing_comma(s)))
  }
  ParsedPattern(binding_name(state), .NamePattern(written_word(state)))
}

type ParameterProperty = {name: Str, span: model.Span}

type BindingParameters = {cursor: scanner.Cursor, parameters: List[model.ParameterBinding], properties: List[ParameterProperty], starts: List[Int]}

pure property_modifier_ahead(s: scanner.Cursor) -> Bool {
  return false unless s.kind == .Word and s.text in property_modifiers
  let after = scanner.scan(s)
  return false when after.newline
  after.kind == .Word or after.text in ["{", "["] or ellipsis_ahead(after)
}

pure misplaced_parameter_modifier(s: scanner.Cursor) -> Bool {
  return false unless s.kind == .Word and s.text in ["static", "export", "declare"]
  let after = scanner.scan(s)
  if s.text == "export" {
    return false when after.text in ["{", "*", "as"]
    return after.kind in [scanner.Word, scanner.Quoted, scanner.Integer, scanner.Numeric] or after.text in ["[", "@"] or ellipsis_ahead(after)
  }
  return false when s.text == "declare" and after.newline
  after.kind == .Word or after.text in ["{", "[", "."]
}

type ModifierProblem = {code: Str, message: Str}

pure parameter_modifier_problem(word: Str) -> ModifierProblem {
  if word == "accessor" { return ModifierProblem(code: "TS1275", message: "'accessor' modifier can only appear on a property declaration.") }
  if word == "abstract" { return ModifierProblem(code: "TS1242", message: "'abstract' modifier can only appear on a class, method, or property declaration.") }
  ModifierProblem(code: "TS1274", message: f"'{word}' modifier can only appear on a type parameter of a class, interface or type alias.")
}

pure stray_parameter_modifier_ahead(s: scanner.Cursor) -> Bool {
  return false unless s.kind == .Word and s.text in ["accessor", "abstract", "in", "out"]
  let after = scanner.scan(s)
  return false when after.newline
  after.kind in [scanner.Word, scanner.Quoted, scanner.Integer, scanner.Numeric] or after.text in ["{", "[", "*", "#"] or ellipsis_ahead(after)
}

pure this_modifier_word(text: Str) -> Bool {
  text in property_modifiers or text in ["static", "export", "declare", "async", "abstract", "accessor"]
}

pure this_modifier_ahead(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word and this_modifier_word(state.text) and state.diagnostics.is_empty()
  var after = scanner.scan(state)
  while after.kind == .Word and !after.newline and this_modifier_word(after.text) { after = scanner.scan(after) }
  after.kind == .Word and !after.newline and after.text == "this"
}

pure property_modifier_sequence(state: scanner.Cursor, based: Bool) -> scanner.Cursor {
  var s = state
  var seen = []
  while property_modifier_ahead(s) and s.diagnostics.is_empty() {
    let word = s.text
    let access = word in ["public", "private", "protected"]
    var blocker = ""
    for earlier in seen {
      if blocker == "" and ((access and earlier in ["override", "readonly"]) or (word == "override" and earlier == "readonly")) { blocker = earlier }
    }
    let earlier_access = [earlier for earlier in seen if earlier in ["public", "private", "protected"]]
    if access and !earlier_access.is_empty() {
      s = postpone(s, s.start, s.end, "TS1028", "Accessibility modifier already seen.")
    } else if word in seen {
      s = postpone(s, s.start, s.end, "TS1030", f"'{word}' modifier already seen.")
    } else if blocker != "" {
      s = postpone(s, s.start, s.end, "TS1029", f"'{word}' modifier must precede '{blocker}' modifier.")
    }
    if word == "override" and !based { s = reject(s, false) }
    seen += [word]
    s = scanner.scan(s)
  }
  s
}

pure rest_position(state: scanner.Cursor, comma: scanner.Cursor, start: Int) -> scanner.Cursor {
  if state.text == ")" { postpone(state, comma.start, comma.end, "TS1013", "A rest parameter or binding pattern may not have a trailing comma.") } else { postpone(state, start, start + 3, "TS1014", "A rest parameter must be last in a parameter list.") }
}

pure binding_parameters(state: scanner.Cursor, depth: Int, arrow = false, constructing = false, based = false, implicit_any = false) -> BindingParameters {
  var properties = []
  var starts = []
  var s = expect_token(state, "(")
  var first = true
  var optional = false
  var this_span: model.Span? = null
  var modifier_led = false
  var parameters: List[model.ParameterBinding] = []
    while s.diagnostics.is_empty() and s.text != ")" {
      let {start, previous_end: lead, ..} = s
      var spread_at = -1
      var kind = model.RequiredParameter
      var decorators: List[model.ValueExpression] = []
      if s.text == "@" {
        if arrow { s = reject(s, false); break }
        let decorated = decorator_list(s, depth + 1)
        decorators = decorated.decorators
        s = postpone(decorated.cursor, s.start, decorated.cursor.previous_end, "TS1206", "Decorators are not valid here.")
      }
      var property = false
      var modified = false
      let property_mark = s.deferred.len()
      while s.diagnostics.is_empty() {
        if property_modifier_ahead(s) {
          property = true
          s = property_modifier_sequence(s, based or !constructing)
        } else if this_modifier_ahead(s) {
          modified = true
          s = scanner.scan(s)
        } else if misplaced_parameter_modifier(s) {
          s = scanner.scan(postpone(s, s.start, s.end, "TS1090", f"'{s.text}' modifier cannot appear on a parameter."))
        } else if stray_parameter_modifier_ahead(s) {
          let problem = parameter_modifier_problem(s.text)
          s = scanner.scan(postpone(s, s.start, s.end, problem.code, problem.message))
        } else { break }
      }
      if property and arrow and s.text in ["{", "["] { s = reject(s, false) }
      if s.text == "." {
        kind = .RestParameter
        spread_at = s.start
        s = ellipsis(s)
      }
      if s.text == "this" and kind == .RequiredParameter and (!decorators.is_empty() or property or modified) {
        s = fail_span(s, lead, s.previous_end, "TS1433", "Neither decorators nor modifiers may be applied to 'this' parameters.")
      }
      var target = model.NamePattern("this")
      let name_start = s.start
      let parameter_mark = s.context.array_pattern_starts.len()
      if s.text == "this" and kind == .RequiredParameter {
        kind = .ThisParameter
        if s.diagnostics.is_empty() {
          if optional { s = postpone(s, s.start, s.end, "TS1016", "A required parameter cannot follow an optional parameter.") }
          if let earlier = this_span {
            s = postpone(s, earlier.start, earlier.end, "TS2300", "Duplicate identifier 'this'.")
            s = postpone(s, s.start, s.end, "TS2300", "Duplicate identifier 'this'.")
          } else {
            this_span = model.Span(start: s.start, end: s.end)
          }
          if !first { s = postpone(s, s.start, s.end, "TS2680", "A 'this' parameter must be the first parameter.") }
          if arrow { s = postpone(s, s.start, s.end, "TS2730", "An arrow function cannot have a 'this' parameter.") }
        }
        s = expect(s, "this")
      } else {
        modifier_led = kind != .RestParameter and s.kind == .Word and s.text in misplaced_modifiers
        if s.kind == .Punctuation and s.text in [",", ":", ";", "=", "}", "("] and (!arrow or s.text in [",", ":", "=", "("]) {
          s = if kind == .RestParameter { fail_token(s, "TS1003", "Identifier expected.") } else { fail_token(s, "TS1138", "Parameter declaration expected.") }
        } else if !modifier_led and s.kind == .Word and s.text in reserved_words and s.text not in ["this"] {
          if arrow {
            s = reject(s, false)
          } else {
            target = .NamePattern(s.text)
            s = if kind == .RequiredParameter and s.text in parameter_keywords { fail_token(s, "TS1390", f"'{s.text}' is not allowed as a parameter name.") } else { fail_token(s, "TS1359", f"Identifier expected. '{s.text}' is a reserved word that cannot be used here.") }
          }
        } else if s.kind == .Punctuation and s.text == "#" and scanner.scan(s).kind == .Word {
          s = if arrow { reject(s, false) } else { fail_token(s, "TS18009", "Private identifiers cannot be used as parameters.") }
        } else {
          let bound = binding_pattern(s, depth)
          target = bound.pattern
          s = bound.cursor
        }
      }
      let name_end = s.previous_end
      if kind != .ThisParameter { for bound_name in model.pattern_names(target) { s = note_binding(s, bound_name) } }
      if property {
        if !constructing {
          s = postpone_at(s, property_mark, start, name_end, "TS2369", "A parameter property is only allowed in a constructor implementation.")
        } else if kind == .RestParameter {
          s = postpone_at(s, property_mark, start, name_end, "TS1317", "A parameter property cannot be declared using a rest parameter.")
          if let .NamePattern(name) = target { properties += [ParameterProperty(name:, span: model.Span(start:, end: name_end))] }
        } else if let .NamePattern(name) = target {
          properties += [ParameterProperty(name:, span: model.Span(start:, end: name_end))]
          if kind == .ThisParameter { s = reject(s, false) }
        } else {
          s = postpone_at(s, property_mark, start, name_end, "TS1187", "A parameter property may not be declared using a binding pattern.")
        }
      }
      if s.text == "?" and kind in [model.RequiredParameter, model.RestParameter] {
        if kind == .RestParameter { s = postpone(s, s.start, s.end, "TS1047", "A rest parameter cannot be optional.") } else { kind = .OptionalParameter }
        s = expect(s, "?")
      }
      var annotation: model.SignatureType? = null
      if s.text == ":" {
        let input = signature_type(expect(s, ":"), depth)
        annotation = input.target
        s = input.cursor
        if let .NamePattern(bound_name) = target { s = note_parameter_name(s, model.plain_name(bound_name), input.target) } else { s = note_pattern_typed_names(s, target, input.target) }
        if s.context.record_sites and target is .ArrayPattern(_, _) {
          let nested = s.context.array_pattern_starts[parameter_mark..s.context.array_pattern_starts.len()]
          if !nested.is_empty() {
            s.context.iterable_sites += [model.IterableSite(pattern: target, starts: nested, annotation: input.target, initializer: null, scopes: s.context.scopes)]
          }
        }
      }
      var fallback: model.ValueExpression? = null
      if initializer_equals(s) and kind != .ThisParameter {
        if kind == .RestParameter { s = postpone(s, name_start, name_end, "TS1048", "A rest parameter cannot have an initializer.") }
        if kind == .OptionalParameter { s = postpone(s, name_start, name_end, "TS1015", "Parameter cannot have question mark and initializer.") }
        let initial = expression(expect(s, "="), depth: depth + 1)
        fallback = initial.value
        s = initial.cursor
      }
      if implicit_any and s.context.record_sites and annotation == null and fallback == null and kind != .ThisParameter {
        if let .NamePattern(bound_name) = target {
          s.context.implicit_any_sites = s.context.implicit_any_sites.push(
            model.ImplicitAnySite(span: model.Span(start: name_start, end: name_end), name: model.plain_name(bound_name), kind: "parameter"),
          )
        }
      }
      if kind == .OptionalParameter {
        optional = true
      } else if optional and kind == .RequiredParameter and fallback == null {
        s = postpone(s, name_start, name_end, "TS1016", "A required parameter cannot follow an optional parameter.")
      }
      starts += [start]
      parameters += [model.ParameterBinding(target:, kind:, annotation:, fallback:, decorators:)]
      if s.text != "," {
        break when s.text == ")"
        s = fail_token(s, "TS1005", "',' expected.")
        break
      }
      first = false
      let comma = s
      s = expect(s, ",")
      if kind == .RestParameter { s = rest_position(s, comma, spread_at) }
    }
  var close = if s.text == ")" or (s.kind == .Word and modifier_led) { expect(s, ")") } else { expect_token(s, ")") }
  BindingParameters(cursor: close, parameters:, properties:, starts:)
}

type ParsedFunctionValue = {cursor: scanner.Cursor, value: model.FunctionValue, bodiless: Bool, body_start: Int, calls_super: Bool, properties: List[Str]}

type ParsedArrowBody = {cursor: scanner.Cursor, body: model.ArrowBody}

pure arrow_body(state: scanner.Cursor, depth: Int, annotated = true) -> ParsedArrowBody {
  var s = state
  if s.text != "=" or !spelled(s, "=>") { return ParsedArrowBody(fail_token(s, "TS1005", "'=>' expected."), .Concise(.ReadName(""))) }
  let {start: arrow_start, newline: arrow_newline, ..} = s
  s = expect(s, "=")
  if s.start != s.previous_end { s = reject(s, false) }
  s = expect(s, ">")
  if arrow_newline and s.diagnostics.is_empty() { s = postpone(s, arrow_start, s.previous_end, "TS1200", "Line terminator not permitted before arrow.") }
  if arrow_statement_word(s) {
    return ParsedArrowBody(fail_token(s, "TS1005", "'{' expected."), .Concise(.ReadName("")))
  }
  if s.text == "{" {
    var inside = s
    let clears_context = s.context.module_level or s.context.static_block
    if clears_context {
      inside.context.module_level = false
      inside.context.static_block = false
    }
    let block = function_block(inside, depth + 1)
    var after = expect(block.cursor, "}")
    if clears_context {
      after.context.module_level = s.context.module_level
      after.context.static_block = s.context.static_block
    }
    return ParsedArrowBody(after, .ArrowBlock(suite(block)))
  }
  let concise = expression(s, depth: depth + 1, annotated:)
  ParsedArrowBody(concise.cursor, .Concise(concise.value))
}

type ParsedParameterArrow = {cursor: scanner.Cursor, value: model.FunctionValue}

pure parameter_arrow(state: scanner.Cursor, depth: Int, asynchronous: Bool, annotated = true) -> ParsedParameterArrow {
  let parameter = model.ParameterBinding(target: .NamePattern(written_word(state)), kind: .RequiredParameter, annotation: null, fallback: null)
  let arrow_scopes = state.context.scopes
  let base = if state.kind == .Word and state.text in reserved_words { reject(state, false) } else { binding_name(state) }
  let chain = [@arrow_scopes, base.context.next_scope]
  let super_inside = if state.context.super_kind in [super_derived_constructor, super_null_constructor] {
    super_derived_member
  } else if state.context.super_kind == super_base_constructor {
    super_base_member
  } else {
    state.context.super_kind
  }
  let entry = {...base,
    context: {...base.context,
      scopes: chain, next_scope: base.context.next_scope + 1,
      bindings: if state.text == "" { base.context.bindings } else { base.context.bindings + [scanner.ScopedBinding(state.text, chain)] },
      function_scope: chain,
      async_context: if asynchronous { await_body } else { await_none },
      yield_context: yield_none,
      super_key_call: false,
      super_key_property: state.context.super_key_property,
      super_kind: super_inside,
    },
  }
  let arrow = arrow_body(entry, depth, annotated:)
  var s = {...arrow.cursor,
    context: {...arrow.cursor.context,
      scopes: arrow_scopes, function_scope: state.context.function_scope,
      async_context: state.context.async_context, yield_context: state.context.yield_context,
      super_key_call: state.context.super_key_call, super_key_property: state.context.super_key_property,
    },
  }
  let value = model.FunctionValue(form: .ArrowForm, asynchronous:, name: "", type_parameters: [], parameters: [parameter], result: null, body: arrow.body, bare_parameter: !asynchronous)
  ParsedParameterArrow(cursor: s, value:)
}

pure predicate_start(token: scanner.Cursor) -> Int {
  if token.text == "asserts" { scanner.scan(token).start } else { token.start }
}

pure check_predicate(state: scanner.Cursor, result: model.SignatureType?, bound: List[Str], at: scanner.Cursor) -> scanner.Cursor {
  guard let target = result else { return state }
  var name = ""
  if let .TypePredicate(own, _) = target { name = own } else if let .Assertion(own, _) = target { name = own } else { return state }
  return state when name == "" or name == "this" or name in bound
  let position = predicate_start(at)
  postpone(state, position, position, "TS1225", f"Cannot find parameter '{name}'.")
}

pure use_strict_prologue(statements: List[model.FunctionStatement]) -> Bool {
  for statement in statements {
    if let .Evaluate(value) = statement {
      if let .Scalar(.StringLiteral(raw)) = value {
        return true when raw == "\"use strict\"" or raw == "'use strict'"
        continue
      }
    }
    return false
  }
  false
}

pure non_simple_parameter(parameter: model.ParameterBinding) -> Bool {
  return true when parameter.fallback != null or parameter.kind == .RestParameter
  !(parameter.target is .NamePattern(_))
}

pure type_node_path(target: model.SignatureType) -> Str {
  if let .ParenthesizedType(inner) = target { return type_node_path(inner) }
  if let .NamedType(path, _) = target { return path.join(".") }
  ""
}

pure any_aliases(statements: List[model.Statement]) -> List[Str] {
  var heads: Map[Str] = {}
  for stmt in statements {
    if let .TypeAlias(declaration) = stmt.kind {
      let head = type_node_path(declaration.target)
      if stmt.name != "" and head != "" { heads[stmt.name] = head }
    }
  }
  return [] when heads.is_empty()
  collect {
    for name in heads.keys() {
      var current = name
      var steps = 0
      while steps < 8 {
        let head = heads[current]
        if head == "any" or head == "unknown" { yield name; break }
        break when head == "" or head == current or head not in heads
        current = head
        steps += 1
      }
    }
  }
}

pure annotation_alias(text: Str, start: Int, end: Int, aliases: List[Str]) -> Bool {
  var at = start
  while at < end and ((text.byte_at(at) ?? -1) == 32 or (text.byte_at(at) ?? -1) == 9) { at += 1 }
  let begin = at
  while at < end {
    let b = text.byte_at(at) ?? -1
    if (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or (b >= 48 and b <= 57) or b == 95 or b == 36 { at += 1; continue }
    break
  }
  let name = text.byte_slice(begin, at - begin)
  name in aliases
}

pure promise_aliases(statements: List[model.Statement]) -> List[Str] {
  var heads: Map[Str] = {}
  for stmt in statements {
    if let .TypeAlias(declaration) = stmt.kind {
      let head = type_node_path(declaration.target)
      if stmt.name != "" and head != "" { heads[stmt.name] = head }
    }
  }
  return [] when heads.is_empty()
  collect {
    for name in heads.keys() {
      var current = name
      var steps = 0
      while steps < 8 {
        let head = heads[current]
        if head == "Promise" or head == "globalThis.Promise" { yield name; break }
        break when head == "" or head == current or head not in heads
        current = head
        steps += 1
      }
    }
  }
}

pure alias_head_is_promise(text: Str, start: Int, aliases: List[Str]) -> Bool {
  var i = start
  while i < text.byte_len() {
    let b = text.byte_at(i) ?? -1
    if b == 32 or b == 9 or b == 10 or b == 13 or b == 40 { i += 1; continue }
    break
  }
  let first = i
  while i < text.byte_len() {
    let b = text.byte_at(i) ?? -1
    if (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or (b >= 48 and b <= 57) or b in [36, 95] or b == 46 {
      i += 1
      continue
    }
    break
  }
  text.byte_slice(first, i - first) in aliases
}

pure promise_type(target: model.SignatureType) -> Bool {
  if let .ParenthesizedType(inner) = target { return promise_type(inner) }
  if let .NamedType(path, _) = target { return path == ["Promise"] or path == ["globalThis", "Promise"] }
  false
}

pure throws_first(statements: List[model.FunctionStatement]) -> Bool {
  for statement in statements { return true when statement is .ThrowValue(_) }
  false
}

pure throwing_body(body: model.ArrowBody) -> Bool {
  if let .ArrowBlock(contents) = body { return throws_first(contents.statements) }
  false
}

pure function_value(state: scanner.Cursor, form: model.FunctionForm, name: Str, depth: Int, super_kind = super_outside, bodiless = false, asynchronous = false, generator = false, annotated = true) -> ParsedFunctionValue {
  let constructing = super_kind in [super_base_constructor, super_derived_constructor, super_null_constructor]
  var head = state
  if constructing and state.text == "<" { head = postpone(state, scanner.scan(state).start, scanner.scan(state).end, "TS1092", "Type parameters cannot appear on a constructor declaration.") }
  let generic = parse_type_parameters(head, depth: depth + 1)
  let outer_scopes = state.context.scopes
  let outer_arrow_parameters = generic.cursor.context.arrow_parameters
  let next_scopes = [@outer_scopes, generic.cursor.context.next_scope]
  let depth_inside = if form in [model.ExpressionForm, model.DeclarationForm] { generic.cursor.context.function_depth + 1 } else if form == .MethodForm { if constructing { 1 } else { 0 } } else { generic.cursor.context.function_depth }
  let super_inside = if form != .ArrowForm {
    super_kind
  } else if state.context.super_kind in [super_derived_constructor, super_null_constructor] {
    super_derived_member
  } else if state.context.super_kind == super_base_constructor {
    super_base_member
  } else {
    generic.cursor.context.super_kind
  }
  let entry = {...generic.cursor,
    context: {...generic.cursor.context,
      scopes: next_scopes, next_scope: generic.cursor.context.next_scope + 1, function_scope: next_scopes,
      function_depth: depth_inside, async_context: if asynchronous { await_parameters } else { await_none },
      arrow_parameters: form == .ArrowForm, yield_context: if generator { yield_parameters } else { yield_none },
      module_level: false, static_block: false, loop_depth: 0, labels: [], loop_labels: [], switch_depth: 0,
      narrowed: if form != .ArrowForm { [] } else { generic.cursor.context.narrowed },
      super_kind: super_inside, super_calls: if form != .ArrowForm { 0 } else { generic.cursor.context.super_calls },
      super_key_call: false, super_key_property: form == .ArrowForm and state.context.super_key_property,
      return_annotation: null, return_generator: generator,
    },
  }
  let inputs = binding_parameters(entry, depth + 1, arrow: form == .ArrowForm, constructing:, based: super_kind == super_derived_constructor, implicit_any: form == .MethodForm and super_kind != super_object_member)
  var s = inputs.cursor
  let body_async = if asynchronous { await_body } else { await_none }
  let body_yield = if generator { yield_body } else { yield_none }
  if s.context.arrow_parameters != outer_arrow_parameters or s.context.async_context != body_async or s.context.yield_context != body_yield {
    s.context.arrow_parameters = outer_arrow_parameters
    s.context.async_context = body_async
    s.context.yield_context = body_yield
  }
  var result: model.SignatureType? = null
  var annotation_at: scanner.Cursor? = null
  var annotation_end = 0
  var annotation_start = 0
  if s.text == ":" {
    var annotation = expect(s, ":")
    if constructing { annotation = postpone(annotation, annotation.start, annotation.end, "TS1093", "Type annotation cannot appear on a constructor declaration.") }
    annotation_at = annotation
    annotation_start = annotation.start
    let parsed = return_type(annotation)
    result = parsed.target
    annotation_end = parsed.cursor.previous_end
    s = parsed.cursor
  }
  if let at = annotation_at {
    var getter_predicate = false
    if let target = result {
      if form == .GetterForm and (target is .TypePredicate(_, _) or target is .Assertion(_, _)) { getter_predicate = true }
    }
    if getter_predicate {
      s = postpone(s, at.start, at.start, "TS1228", "A type predicate is only allowed in return type position for functions and methods.")
    } else {
      let bound = collect { for parameter in inputs.parameters { yield @model.pattern_names(parameter.target) } }
      s = check_predicate(s, result, bound, at)
    }
    if let target = result {
      if asynchronous and !generator and !promise_type(target) {
        s = postpone(s, at.start, annotation_end, "TS1064", "The return type of an async function or method must be the global Promise<T> type. Did you mean to write 'Promise<T>'?")
      }
    }
  }
  s.context.return_annotation = result
  s.context.return_generator = generator
  var body = model.ArrowBlock(model.inline([]))
  var absent = false
  let {start: body_start, ..} = s
  s.context.return_owner = body_start
  if form == .ArrowForm {
    let arrow = arrow_body(s, depth, annotated:)
    body = arrow.body
    s = arrow.cursor
  } else if bodiless and s.text != "{" {
    absent = true
    for property in inputs.properties { s = postpone(s, property.span.start, property.span.end, "TS2369", "A parameter property is only allowed in a constructor implementation.") }
  } else {
    let opened = if s.text == "{" or !s.diagnostics.is_empty() { s } else if form == .ExpressionForm { fail_token(s, "TS1005", "'{' expected.") } else { fail_token(s, "TS1144", "'{' or ';' expected.") }
    let block = function_block(opened, depth + 1)
    body = .ArrowBlock(suite(block))
    s = expect(block.cursor, "}")
  }
  if let .ArrowBlock(contents) = body {
    if use_strict_prologue(contents.statements) {
      for index in range(inputs.starts.len()) {
        if index < inputs.parameters.len() and non_simple_parameter(inputs.parameters[index]) {
          s = postpone(s, inputs.starts[index], inputs.starts[index], "TS1346", "This parameter is not allowed with 'use strict' directive.")
        }
      }
    }
  }
  let calls = s.context.super_calls > 0
  if s.context.record_sites and !generator and !absent and annotation_at != null {
    if let target = result {
      if let .ArrowBlock(contents) = body {
        if !throws_first(contents.statements) { s.context.function_sites = s.context.function_sites.push(model.FunctionSite(span: model.Span(start: annotation_start, end: annotation_end), body_start:, result: target)) }
      }
    }
  }
  let restored = {...s,
    context: {...s.context,
      function_depth: state.context.function_depth, async_context: state.context.async_context, yield_context: state.context.yield_context,
      module_level: state.context.module_level, static_block: state.context.static_block, loop_depth: state.context.loop_depth,
      labels: state.context.labels, loop_labels: state.context.loop_labels, switch_depth: state.context.switch_depth,
      super_kind: state.context.super_kind, super_key_call: state.context.super_key_call, super_key_property: state.context.super_key_property,
      super_calls: if form != .ArrowForm { state.context.super_calls } else { s.context.super_calls },
      scopes: outer_scopes, function_scope: state.context.function_scope, narrowed: state.context.narrowed,
      return_annotation: state.context.return_annotation, return_generator: state.context.return_generator, return_owner: state.context.return_owner,
      active_type_params: state.context.active_type_params,
    },
  }
  ParsedFunctionValue(cursor: restored, value: model.FunctionValue(form:, asynchronous:, name:, type_parameters: generic.parameters, parameters: inputs.parameters, result:, body:, generator:), bodiless: absent, body_start:, calls_super: calls, properties: [property.name for property in inputs.properties])
}

pure parameter_start(s: scanner.Cursor) -> Bool {
  return s.text in [")", ".", "{", "["] unless s.kind == .Word
  # The bytes of ) , : = ? and of a second word, which a modifier leaves.
  let next = scanner.next_byte(s)
  return s.text in ["public", "private", "protected", "readonly", "override"] when next in [91, 123]
  next in [41, 44, 58, 61, 63, 36, 92, 95] or (next >= 65 and next <= 90) or (next >= 97 and next <= 122) or next >= 128
}

pure arrow_follows(state: scanner.Cursor, annotated: Bool, generic = false) -> Bool {
  var s = scanner.scan(state)
  return false unless parameter_start(s)
  let first_param = s
  let after_first = scanner.scan(first_param)
  if !generic and first_param.kind == .Word and first_param.text in modifier_kind_words and first_param.text != "async" and after_first.kind == .Word and identifier(after_first.text) and after_first.text != "as" {
    return true
  }
  let typed_first = !generic and (first_param.kind == .Word and (identifier(first_param.text) or first_param.text == "this")) and (after_first.text == ":" or (after_first.text == "?" and scanner.scan(after_first).text in [":", ",", "=", ")"]))
  if !generic and first_param.kind == .Word and (identifier(first_param.text) or first_param.text == "this") {
    let modifier_first = first_param.text in ["abstract", "accessor", "const", "declare", "default", "export", "in", "out", "override", "private", "protected", "public", "readonly", "static"]
    let listed = after_first.text in [",", ")"] or initializer_equals(after_first) or (modifier_first and after_first.kind == .Word and identifier(after_first.text) and after_first.text != "as")
    let queried = after_first.text == "?" and scanner.scan(after_first).text in [":", ",", "=", ")"]
    return false unless listed or queried or after_first.text == ":"
  }
  return true when typed_first
  var nesting = 1
  var angle = 0
  var at_start = false
  while nesting > 0 and s.kind != .End and s.diagnostics.is_empty() {
    return false when s.kind in [scanner.TemplateHead, scanner.TemplateMiddle, scanner.TemplateTail]
    if nesting == 1 and angle == 0 {
      return false when at_start and s.text == "("
      if s.text == "<" { angle += 1 }
      if s.text == "=" and spelled(s, "=>") {
        at_start = false
        s = scanner.scan(scanner.scan(s))
        continue
      }
    } else if angle > 0 and s.text == ">" {
      angle -= 1
    }
    if s.text in ["(", "[", "{"] {
      nesting += 1
    } else if s.text in [")", "]", "}"] {
      nesting -= 1
    }
    at_start = nesting == 1 and angle == 0 and s.text == ","
    s = scanner.scan(s)
  }
  return false unless nesting == 0 and s.diagnostics.is_empty()
  return true when s.text == "=" and spelled(s, "=>")
  if s.text == ":" and annotated {
    let result = return_type(expect(s, ":"))
    return true when typed_first
    return result.cursor.diagnostics.is_empty() and ((result.cursor.text == "=" and spelled(result.cursor, "=>")) or result.cursor.text == "{")
  }
  typed_first or s.text == "{"
}

type ParsedValue = {cursor: scanner.Cursor, value: model.ValueExpression}

pure break_starts(token: scanner.Cursor) -> List[Int] {
  let text = token.text
  var offset = 0
  collect {
    while offset < text.byte_len() {
      let byte = text.byte_at(offset) ?? -1
      if byte == 10 or (byte == 13 and text.byte_at(offset + 1) != 10) {
        yield token.start + offset + 1
      } else if byte == 226 and text.byte_at(offset + 1) == 128 and (text.byte_at(offset + 2) ?? -1) in [168, 169] {
        yield token.start + offset + 3
        offset += 2
      }
      offset += 1
    }
  }
}

type ParsedTemplate = {cursor: scanner.Cursor, head: model.TemplateText, spans: List[model.TemplateValueSpan]}

pure template_value(state: scanner.Cursor, depth: Int, tagged = false) -> ParsedTemplate {
  var s = state
  var head = model.TemplateText(raw: "", cooked: "")
  var pending: model.ValueExpression? = null
  let spans = collect {
    while s.diagnostics.is_empty() {
      let cooked = scanner.cook_template(s, tagged:)
      let text = if tagged { cooked.value ?? "" } else { cooked.value }
      if text == null {
        s.diagnostics += cooked.diagnostics
        if s.diagnostics.is_empty() { s = reject(s, false) }
        break
      }
      let literal = model.TemplateText(raw: s.text, cooked: text)
      if pending == null { head = literal } else { yield model.TemplateValueSpan(value: pending, literal:) }
      s.context.template_breaks += break_starts(s)
      if s.kind in [scanner.TemplateTail, scanner.NoSubstitutionTemplate] {
        s = scanner.scan(s)
        break
      }
      let part = expression(scanner.scan(s), depth: depth + 1)
      s = part.cursor
      break unless s.diagnostics.is_empty()
      if s.text != "}" { s = if s.kind == .End { fail_token(s, "TS1005", "'}' expected.") } else { reject(s, false) }; break }
      pending = part.value
      s = scanner.re_scan_template_token(s)
    }
  }
  ParsedTemplate(cursor: s, head:, spans:)
}

pure precedence(operator: model.BinaryOperator) -> Int {
  match operator {
    model.LogicalOr => 1
    model.NullishCoalescing => 1
    model.LogicalAnd => 2
    model.BitwiseOr => 3
    model.BitwiseXor => 4
    model.BitwiseAnd => 5
    model.StrictEqual => 6
    model.NotEqual => 6
    model.StrictNotEqual => 6
    model.LooseEqual => 6
    model.Less => 7
    model.Greater => 7
    model.LessEqual => 7
    model.GreaterEqual => 7
    model.InstanceOf => 7
    model.InOperator => 7
    model.ShiftLeft => 8
    model.ShiftRight => 8
    model.UnsignedShiftRight => 8
    model.Add => 9
    model.Subtract => 9
    model.Multiply => 10
    model.Divide => 10
    model.Remainder => 10
    model.Exponent => 11
  }
}

pure unwrapped(text: Str, first: Int, last: Int) -> model.Span {
  var start = first
  var end = last
  while (text.byte_at(start) ?? -1) == 40 and (text.byte_at(end - 1) ?? -1) == 41 and end - start > 2 {
    start += 1
    end -= 1
    while (text.byte_at(start) ?? -1) in [9, 10, 13, 32] and start < end { start += 1 }
    while (text.byte_at(end - 1) ?? -1) in [9, 10, 13, 32] and end > start { end -= 1 }
  }
  model.Span(start:, end:)
}

pure property_reference(value: model.ValueExpression) -> Bool {
  if let .ParenthesizedValue(inner) = value { return property_reference(inner) }
  value is .PropertyAccess(_, _) or value is .Indexed(_, _) or value is .OptionalAccess(_, _) or value is .OptionalIndex(_, _)
}

pure optional_chain(value: model.ValueExpression) -> Bool {
  return true when value is .OptionalAccess(_, _) or value is .OptionalIndex(_, _) or value is .OptionalCall(_, _)
  if let .PropertyAccess(inner, _) = value { return optional_chain(inner) }
  if let .Indexed(inner, _) = value { return optional_chain(inner) }
  if let .Apply(inner, _) = value { return optional_chain(inner) }
  if let .NonNull(inner) = value { return optional_chain(inner) }
  false
}

pure optional_reference(value: model.ValueExpression) -> Bool {
  return true when value is .OptionalAccess(_, _) or value is .OptionalIndex(_, _)
  if let .ParenthesizedValue(inner) = value { return optional_reference(inner) }
  if let .AsExpression(inner, _) = value { return optional_reference(inner) }
  if let .NonNull(inner) = value { return optional_reference(inner) }
  if let .PropertyAccess(inner, _) = value { return optional_chain(inner) }
  if let .Indexed(inner, _) = value { return optional_chain(inner) }
  false
}

pure operand_reference(value: model.ValueExpression) -> Bool {
  if let .ReadName(name) = value { return model.plain_name(name) != "this" }
  if let .AsExpression(inner, _) = value { return operand_reference(inner) }
  if let .ParenthesizedValue(inner) = value { return operand_reference(inner) }
  if let .NonNull(inner) = value { return operand_reference(inner) }
  value is .PropertyAccess(_, _) or value is .Indexed(_, _)
}

pure private_name(state: scanner.Cursor) -> scanner.Cursor {
  var name = scanner.scan(state)
  return reject(state, false) when name.kind != .Word or name.start != state.end
  name
}

pure private_written(name: scanner.Cursor) -> Str {
  "#" + written_word(name)
}

pure private_use(name: scanner.Cursor) -> scanner.Cursor {
  return name unless name.diagnostics.is_empty()
  var s = scanner.scan(name)
  return s when s.context.class_depth == 0
  s.context.private_uses += [scanner.PrivateUse(name: "#" + name.text, written: private_written(name), span: model.Span(start: name.start - 1, end: name.end))]
  s
}

pure deletes_private(value: model.ValueExpression) -> Bool {
  if let .PropertyAccess(_, member) = value { return member.starts_with("#") }
  if let .ParenthesizedValue(inner) = value { return deletes_private(inner) }
  if let .AsExpression(inner, _) = value { return deletes_private(inner) }
  if let .NonNull(inner) = value { return deletes_private(inner) }
  false
}

pure abstract_class_follows(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word and state.text == "abstract"
  let after = scanner.scan(state)
  after.text == "class" and after.kind == .Word and !after.newline
}

pure abstract_statement_error(state: scanner.Cursor) -> Bool {
  let after = scanner.scan(state)
  return false when after.newline or after.kind == .End
  return false when after.text in expression_continuations
  return false when after.kind in [scanner.TemplateHead, scanner.NoSubstitutionTemplate]
  return false when after.kind == .Word and after.text in ["class", "function", "var", "let", "const", "interface", "type", "namespace", "module", "enum", "export", "abstract", "async", "import", "declare", "using", "await", "yield", "instanceof", "in", "as", "satisfies"]
  true
}

pure abstract_declare_class_follows(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word and state.text == "abstract"
  let next = scanner.scan(state)
  return false when next.newline or next.text != "declare"
  let after = scanner.scan(next)
  after.kind == .Word and after.text == "class" and !after.newline
}

pure reference_name(value: model.ValueExpression) -> Str {
  if let .ReadName(name) = value { return model.plain_name(name) }
  if let .AsExpression(inner, _) = value { return reference_name(inner) }
  if let .ParenthesizedValue(inner) = value { return reference_name(inner) }
  if let .NonNull(inner) = value { return reference_name(inner) }
  ""
}

pure operator_text(s: scanner.Cursor) -> Str {
  return "" unless s.kind == .Punctuation and s.diagnostics.is_empty() and s.text in operator_leads
  let source = s.source.text
  let second = source.byte_at(s.end) ?? -1
  let third = source.byte_at(s.end + 1) ?? -1
  match s.text {
    "+=" => "+="
    "-=" => "-="
    "+" => if second == 43 { "++" } else { "+" }
    "-" => if second == 45 { "--" } else { "-" }
    "*" => if second == 42 { if third == 61 { "**=" } else { "**" } } else if second == 61 { "*=" } else { "*" }
    "/" => if second == 61 { "/=" } else { "/" }
    "%" => if second == 61 { "%=" } else { "%" }
    "<" => if second == 60 { if third == 61 { "<<=" } else { "<<" } } else if second == 61 { "<=" } else { "<" }
    ">" => shift_right_text(source, s.end, second, third)
    "&" => if second == 38 { if third == 61 { "&&=" } else { "&&" } } else if second == 61 { "&=" } else { "&" }
    "|" => if second == 124 { if third == 61 { "||=" } else { "||" } } else if second == 61 { "|=" } else { "|" }
    "^" => if second == 61 { "^=" } else { "^" }
    "=" => if second == 61 { if third == 61 { "===" } else { "==" } } else if second == 62 { "=>" } else { "=" }
    "!" => if second == 61 { if third == 61 { "!==" } else { "!=" } } else { "!" }
    "~" => "~"
    "?" => if second == 63 { if third == 61 { "??=" } else { "??" } } else if second == 46 { "?." } else { "?" }
    else => ""
  }
}

pure shift_right_text(source: Str, end: Int, second: Int, third: Int) -> Str {
  return ">=" when second == 61
  return ">" unless second == 62
  return ">>=" when third == 61
  return ">>" unless third == 62
  if (source.byte_at(end + 2) ?? -1) == 61 { ">>>=" } else { ">>>" }
}

pure consume_operator(s: scanner.Cursor, text: Str) -> scanner.Cursor {
  return scanner.scan(s) when text in ["+=", "-="]
  skip(s, text.byte_len())
}

pure binary_operator(s: scanner.Cursor, text: Str) -> model.BinaryOperator? {
  if s.kind == .Word {
    return .InstanceOf when s.text == "instanceof"
    return .InOperator when s.text == "in"
    return null
  }
  match text {
    "||" => .LogicalOr
    "&&" => .LogicalAnd
    "??" => .NullishCoalescing
    "|" => .BitwiseOr
    "^" => .BitwiseXor
    "&" => .BitwiseAnd
    "===" => .StrictEqual
    "!==" => .StrictNotEqual
    "==" => .LooseEqual
    "!=" => .NotEqual
    "<" => .Less
    ">" => .Greater
    "<=" => .LessEqual
    ">=" => .GreaterEqual
    "<<" => .ShiftLeft
    ">>" => .ShiftRight
    ">>>" => .UnsignedShiftRight
    "+" => .Add
    "-" => .Subtract
    "*" => .Multiply
    "/" => .Divide
    "%" => .Remainder
    "**" => .Exponent
    else => null
  }
}

pure assignment_operator(text: Str) -> model.AssignmentOperator? {
  match text {
    "=" => .Assign
    "+=" => .AddAssign
    "-=" => .SubtractAssign
    "*=" => .MultiplyAssign
    "/=" => .DivideAssign
    "%=" => .RemainderAssign
    "**=" => .ExponentAssign
    "<<=" => .ShiftLeftAssign
    ">>=" => .ShiftRightAssign
    ">>>=" => .UnsignedShiftRightAssign
    "&=" => .BitwiseAndAssign
    "|=" => .BitwiseOrAssign
    "^=" => .BitwiseXorAssign
    "&&=" => .LogicalAndAssign
    "||=" => .LogicalOrAssign
    "??=" => .NullishAssign
    else => null
  }
}

pure unary_value(value: model.ValueExpression) -> Bool {
  value is .Negate(_) or value is .TypeOfValue(_) or value is .DeleteValue(_) or value is .Unary(_, _) or value is .AwaitValue(_)
}

pure same_line_literal(state: scanner.Cursor) -> Bool {
  let after = scanner.peek(state)
  !after.newline and after.kind in [scanner.Word, scanner.Quoted, scanner.Integer, scanner.Numeric]
}

pure await_follows(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word and state.text == "await"
  return true when state.context.async_context not in [await_none, await_script]
  same_line_literal(state)
}

pure variable_declaration_kind(kind: model.Kind) -> Bool {
  kind is .Constant(_) or kind is .ExportLet(_) or kind is .ArrowLet(_) or kind is .ExportConstruction(_, _) or kind is .ExportMemberCall(_, _) or kind is .ExportString(_) or kind is .ExportInteger(_)
}

pure yield_follows(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word and state.text == "yield"
  return true when state.context.yield_context != yield_none
  let after = scanner.peek(state)
  !after.newline and after.kind in [scanner.Word, scanner.Quoted, scanner.Integer, scanner.Numeric, scanner.TemplateHead, scanner.NoSubstitutionTemplate]
}

pure async_method_follows(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word and state.text == "async"
  let after = scanner.peek(state)
  !after.newline and (after.kind in [scanner.Word, scanner.Quoted, scanner.Integer, scanner.Numeric] or after.text in ["*", "["])
}

pure exact_number(text: Str) -> Bool {
  return false unless rx"^(0|[1-9][0-9]*)(\.[0-9]*[1-9])?$".matches(text)
  return false when text.starts_with("0.000000")
  let digits = text.replace(".", with: "")
  let significant = if digits.starts_with("0") and digits != "0" { rx"^0+".replace(digits, with: "") } else { digits }
  significant.byte_len() <= 15
}

type ObjectKeyName = {name: Str, opaque: Bool}

pure numeric_key(token: scanner.Cursor) -> ObjectKeyName {
  let text = if rx"^[0-9]+\.[0-9]*0*$".matches(token.text) { rx"\.?0*$".replace(token.text, with: "") } else { token.text }
  return ObjectKeyName("=" + text, false) when exact_number(text)
  let folded = constants.fold(.Scalar(.NumberLiteral(token.text)), {})
  if let number = folded.number { return ObjectKeyName(f"={number}", false) }
  if let number_value = folded.float { return ObjectKeyName("=" + constants.number_text(number_value), false) }
  if folded.beyond and token.text.byte_len() > 2 and token.text.lower().byte_slice(0, 2) in ["0x", "0o", "0b"] { return ObjectKeyName("=" + token.text, false) }
  ObjectKeyName("", true)
}

pure text_key(token: scanner.Cursor) -> ObjectKeyName {
  guard let text = constants.decoded_string(token.text) else { return ObjectKeyName("", true) }
  ObjectKeyName("=" + text, false)
}

pure object_key_name(token: scanner.Cursor, computed: Bool) -> ObjectKeyName {
  var key = token
  var sign = ""
  if computed {
    key = scanner.scan(token)
    if key.text in ["-", "+"] {
      sign = key.text
      key = scanner.scan(key)
    }
    return ObjectKeyName("", false) unless scanner.scan(key).text == "]" and key.kind in [scanner.Quoted, scanner.Integer, scanner.Numeric, scanner.NoSubstitutionTemplate]
  }
  if key.kind in [scanner.Integer, scanner.Numeric] {
    let number = numeric_key(key)
    return if sign == "-" and !number.opaque { ObjectKeyName("=-" + number.name.byte_slice(1, number.name.byte_len() - 1), false) } else { number }
  }
  return ObjectKeyName("", false) when sign != ""
  if key.kind == .Word { ObjectKeyName("=" + key.text, false) } else { text_key(key) }
}

pure folded_key(folded: model.Folded) -> Str {
  if let number = folded.number { return f"={number}" }
  if let text = folded.text { return "=" + text }
  ""
}

pure number_folded(raw: Str) -> model.Folded {
  let text = if rx"^[0-9]+\.[0-9]*0*$".matches(raw) { rx"\.?0*$".replace(raw, with: "") } else { raw }
  guard let number = text.parse_int() else { return constants.unfolded }
  constants.whole(number)
}

## Fold an expression to the constant value tsc gives a const binding or computed key, or unfolded when it is not one.
export pure literal_folded(expr: model.ValueExpression, known: Map[model.Folded]) -> model.Folded {
  if let .Scalar(.NumberLiteral(raw)) = expr { return number_folded(raw) }
  if let .Scalar(.StringLiteral(raw)) = expr { return constants.fold(.Scalar(.StringLiteral(raw)), {}) }
  if let .ParenthesizedValue(inner) = expr { return literal_folded(inner, known) }
  if let .TemplateValue(_, spans) = expr { return if spans.is_empty() { constants.fold(expr, {}) } else { constants.unfolded } }
  if let .Unary(operator, inner) = expr {
    let folded = literal_folded(inner, known)
    guard let number = folded.number else { return constants.unfolded }
    return constants.whole(number) when operator == .Plus
    return constants.whole(-number) when operator == .Minus
    return constants.unfolded
  }
  if let .ReadName(name) = expr { return known.get(model.plain_name(name)) ?? constants.unfolded }
  let path = constants.dotted(expr)
  return known[path] when path != "" and path in known
  constants.unfolded
}

pure computed_key_name(expr: model.ValueExpression, known: Map[model.Folded]) -> ObjectKeyName {
  let folded = folded_key(literal_folded(expr, known))
  return ObjectKeyName(folded, false) when folded != ""
  let path = constants.dotted(expr)
  return ObjectKeyName("@" + path, false) when path.starts_with("Symbol.") and path.byte_slice(7, path.byte_len() - 7) in well_known_symbols
  ObjectKeyName("", false)
}

type KnownValue = {name: Str, value: model.Folded}

pure folded_constant(statement: model.Statement, known: Map[model.Folded]) -> List[KnownValue] {
  return [] when statement.name == ""
  if let .Constant(call) = statement.kind {
    return [] when statement.annotation != "" or !call.targets.is_empty()
    if call.argument == .NumericArgument {
      guard let number = statement.value.parse_int() else { return [] }
      return [KnownValue(statement.name, constants.whole(number))]
    }
    if call.argument == .QuotedArgument {
      let folded = constants.fold(.Scalar(.StringLiteral(statement.value)), {})
      return [KnownValue(statement.name, folded)] when constants.valued(folded)
      return []
    }
    if let .Access(_, _) = call.argument {
      let folded = known.get(statement.value) ?? constants.unfolded
      return [KnownValue(statement.name, folded)] when constants.valued(folded)
    }
    return []
  }
  if let .ExportInteger(_) = statement.kind {
    return [] when statement.annotation != ""
    guard let number = statement.value.parse_int() else { return [] }
    return [KnownValue(statement.name, constants.whole(number))]
  }
  if let .ExportString(_) = statement.kind {
    return [] when statement.annotation != ""
    let folded = constants.fold(.Scalar(.StringLiteral(statement.value)), {})
    return [KnownValue(statement.name, folded)] when constants.valued(folded)
    return []
  }
  if let .ModuleStatement(_, inner) = statement.kind {
    if let .Declaration(.Const, declarators) = inner {
      return collect {
        for declarator in declarators {
          continue unless declarator.annotation == null
          if let .NamePattern(raw_name) = declarator.target {
            let name = model.plain_name(raw_name)
            if let initializer = declarator.initializer {
              let folded = literal_folded(initializer, known)
              yield KnownValue(name, folded) when constants.valued(folded)
            }
          }
        }
      }
    }
    if let .EnumDeclaration(name, members, _) = inner {
      return collect {
        for member in members {
          yield KnownValue(f"{name}.{member.key}", member.value) when constants.valued(member.value)
        }
      }
    }
  }
  []
}

pure remember_values(state: scanner.Cursor, statement: model.Statement) -> scanner.Cursor {
  var s = state
  let kind = statement.kind
  let bound = kind is .Constant(_) or kind is .ExportInteger(_) or kind is .ExportString(_) or kind is .ExportLet(_) or kind is .ArrowLet(_) or kind is .ExportConstruction(_, _) or kind is .ExportMemberCall(_, _)
  if bound and statement.name != "" and statement.name not in s.context.value_names { s.context.value_names += [statement.name] }
  let updates = folded_constant(statement, s.context.known)
  return s when updates.is_empty()
  # The map is persistent: assigning the entries shares the untouched structure, while rebuilding the
  # comprehension copies every entry on each statement (quadratic over a run of folded constants).
  var merged = s.context.known
  for item in updates { merged[item.name] = item.value }
  s.context.known = merged
  s
}

type KeyUse = {kind: Str, start: Int, end: Int}

pure repeated_key(state: scanner.Cursor, earlier: KeyUse, kind: Str, key: scanner.Cursor) -> scanner.Cursor {
  let accessors = earlier.kind in ["get", "set", "accessor"] and kind in ["get", "set"]
  return state when accessors and earlier.kind != kind and earlier.kind != "accessor"
  let method = earlier.kind == "method" or kind == "method"
  var s = state
  if method or accessors { s = postpone(s, earlier.start, earlier.end, "TS2300", f"Duplicate identifier '{key.text}'.") }
  return postpone(s, key.start, key.end, "TS1118", "An object literal cannot have multiple get/set accessors with the same name.") when accessors
  return postpone(s, key.start, key.end, "TS2300", f"Duplicate identifier '{key.text}'.") when earlier.kind == kind and method
  return postpone(s, key.start, key.end, "TS1117", "An object literal cannot have multiple properties with the same name.") when earlier.kind == kind
  postpone(s, key.start, key.end, "TS1119", "An object literal cannot have property and accessor with the same name.")
}

pure async_function_follows(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word and state.text == "async"
  let after = scanner.peek(state)
  after.text == "function" and !after.newline
}

pure arrow_parameters_after_angle(state: scanner.Cursor) -> Bool {
  var t = state
  while t.kind != .End and t.text not in [">", ";", "{", "}", "("] { t = scanner.scan(t) }
  return false unless t.text == ">"
  t = scanner.scan(t)
  return false unless t.text == "("
  var depth = 0
  while t.kind != .End {
    if t.text == "(" { depth += 1 } else if t.text == ")" { depth -= 1 }
    t = scanner.scan(t)
    break when depth == 0
  }
  return false unless depth == 0 and t.text == "=" and operator_text(t) == "=>"
  true
}

pure generic_arrow_follows(state: scanner.Cursor, annotated: Bool) -> Bool {
  return false unless state.text == "<"
  let first = scanner.scan(state)
  return false unless first.kind == .Word and (identifier(first.text) or first.text == "const")
  let generic = parse_type_parameters(state)
  return false unless generic.cursor.diagnostics.is_empty() and generic.cursor.text == "(" and arrow_follows(generic.cursor, annotated, generic: true)
  return true unless state.source.name.ends_with(".tsx")
  generic.parameters.len() != 1 or generic.trailing or [parameter for parameter in generic.parameters if parameter.constraint != null or parameter.fallback != null] != []
}

pure async_arrow_follows(state: scanner.Cursor, annotated: Bool) -> Bool {
  return false unless state.kind == .Word and state.text == "async"
  let after = scanner.scan(state)
  return false when after.newline
  return arrow_follows(after, annotated) when after.text == "("
  return generic_arrow_follows(after, annotated) when after.text == "<"
  after.kind == .Word and identifier(after.text) and trivia_follows(after) and spelled(scanner.scan(after), "=>")
}

pure assertion_core(value: model.ValueExpression) -> model.ValueExpression {
  if let .AsExpression(inner, _) = value { return assertion_core(inner) }
  value
}

pure unary_spelling(value: model.ValueExpression) -> Str {
  return "!" when value is .Negate(_)
  return "typeof" when value is .TypeOfValue(_)
  return "delete" when value is .DeleteValue(_)
  return "await" when value is .AwaitValue(_)
  if let .Unary(operator, _) = value {
    return match operator {
      model.Plus => "+"
      model.Minus => "-"
      model.BitwiseNot => "~"
      model.VoidOperator => "void"
    }
  }
  ""
}

type TypeArguments = {cursor: scanner.Cursor, status: Int, open: Int, close: Int, arguments: List[model.CallTypeArgument] = []}

pure expression_start(next: scanner.Cursor) -> Bool {
  return false when next.kind == .End
  return next.text not in ["else", "case", "default", "catch", "finally", "extends", "implements"] when next.kind == .Word
  next.kind in [scanner.Quoted, scanner.Integer, scanner.Numeric, scanner.TemplateHead, scanner.NoSubstitutionTemplate] or next.text in ["(", "[", "{", "+", "-", "!", "~", "<", "/", "#"]
}

pure follows_type_arguments(next: scanner.Cursor) -> Bool {
  let operator = if next.text in operator_leads { operator_text(next) } else { "" }
  return true when next.text == "(" or next.kind in [scanner.TemplateHead, scanner.NoSubstitutionTemplate]
  return false when operator in ["<", "+", "-"] or next.text.starts_with(">")
  return true when next.newline
  return true when next.kind == .Word and next.text in ["in", "instanceof", "as", "satisfies"]
  return true when binary_operator(next, operator) != null
  !expression_start(next)
}

pure type_arguments_extent(state: scanner.Cursor) -> Bool {
  var s = scanner.scan(state)
  var angle = 0
  var depth = 0
  var extends_seen = false
  var atom = false
  var this_atom = false
  var levels = []
  var previous = ""
  for _ in range(4000) {
    return false when s.kind == .End
    let base = depth == 0 and levels.is_empty()
    let was_this = this_atom
    this_atom = false
    if s.kind in [scanner.TemplateHead, scanner.NoSubstitutionTemplate] {
      return false when base and atom
      if s.kind == .TemplateHead {
        levels += [depth]
      } else if base {
        atom = true
      }
    } else if s.text == "}" and !levels.is_empty() and depth == levels[-1] {
      s = scanner.re_scan_template_token(s)
      if s.kind == .TemplateTail {
        levels = levels[0..levels.len() - 1]
        atom = depth == 0 and levels.is_empty()
      }
    } else if s.text in ["(", "[", "{"] {
      return false when base and atom and s.text != "[" and !(previous == "import" and s.text == "(")
      depth += 1
    } else if s.text in [")", "]", "}"] {
      depth -= 1
      return false when depth < 0
      atom = true when depth == 0 and levels.is_empty()
    } else if base {
      let operator = if s.text in operator_leads { operator_text(s) } else { "" }
      let following = s.source.text.byte_at(s.end) ?? -1
      if s.kind == .Word {
        return false when s.text in statement_words
        if s.text == "extends" {
          extends_seen = true
          atom = false
        } else if s.text in type_prefix_words {
          atom = false
        } else {
          return false when atom
          atom = true
          this_atom = s.text == "this" and previous != "typeof"
        }
      } else if s.kind in [scanner.Quoted, scanner.Integer, scanner.Numeric] {
        return false when atom
        atom = true
      } else if s.text == "<" {
        return false when operator != "<" or angle >= 8
        angle += 1
        atom = false
      } else if s.text == ">" {
        if angle == 0 {
          return false when following in [61, 62]
          return follows_type_arguments(scanner.scan(s))
        }
        angle -= 1
        atom = true
      } else if s.text == "=" {
        return false when operator != "=>" and angle == 0
        if operator == "=>" { s = scanner.scan(s) }
        atom = false
      } else if s.text == "," {
        atom = false
      } else if s.text in ["|", "&"] {
        return false when operator.byte_len() > 1
        atom = false
      } else if s.text == "." {
        return false when !atom or was_this
        atom = false
      } else if s.text == "?" {
        return false when operator.byte_len() > 1
        atom = false
      } else if s.text == ":" {
        return false when !extends_seen or operator.byte_len() > 1
        atom = false
      } else if s.text == "-" {
        return false when atom or operator != "-"
      } else if s.text == "!" {
        return false when operator != "!"
      } else {
        return false
      }
    }
    previous = s.text
    s = scanner.scan(s)
  }
  true
}

type LooseTypeArguments = {cursor: scanner.Cursor, ok: Bool}

pure loose_type_arguments(state: scanner.Cursor, depth: Int) -> LooseTypeArguments {
  var single = state
  single.end = state.start + 1
  single.text = "<"
  var s = scanner.scan(single)
  return LooseTypeArguments(cursor: scanner.scan(s), ok: true) when s.text == ">"
  var more = true
  while s.diagnostics.is_empty() and more {
    let argument = signature_type(s, depth + 1)
    s = argument.cursor
    more = s.text == ","
    if more { s = expect(s, ",") }
  }
  if s.diagnostics.is_empty() {
    let close = s
    s = expect(s, ">")
    if s.diagnostics.is_empty() and (close.text != ">" or operator_text(close) != ">") { s = reject(close, false) }
  }
  LooseTypeArguments(cursor: s, ok: s.diagnostics.is_empty())
}

pure type_arguments_expression(state: scanner.Cursor, depth: Int) -> TypeArguments {
  return TypeArguments(cursor: state, status: type_arguments_none, open: state.start, close: state.end) unless type_arguments_extent(state)
  var s = expect(state, "<")
  var empty = false
  var trailing = -1
  var collected: List[model.CallTypeArgument] = []
  if s.text == ">" {
    empty = true
  } else {
    collected = collect {
      while s.diagnostics.is_empty() {
        let start = s.start
        let argument = signature_type(s, depth + 1)
        yield model.CallTypeArgument(argument.target, model.Span(start:, end: argument.cursor.previous_end))
        s = argument.cursor
        break when s.text != ","
        let comma = s
        s = expect(s, ",")
        if s.text == ">" {
          trailing = comma.start
          break
        }
      }
    }
  }
  let close = s
  s = expect(s, ">")
  if s.diagnostics.is_empty() and close.text == ">" and operator_text(close) == ">" and follows_type_arguments(s) {
    if empty { s = postpone(s, state.start, close.end, "TS1099", "Type argument list cannot be empty.") }
    if trailing >= 0 { s = fail_span(s, trailing, trailing + 1, "TS1009", "Trailing comma not allowed.") }
    return TypeArguments(cursor: s, status: type_arguments_found, open: state.start, close: close.end, arguments: collected)
  }
  return TypeArguments(cursor: s, status: type_arguments_unknown, open: state.start, close: close.end) when !s.diagnostics.is_empty()
  TypeArguments(cursor: unsupported_construct(state, "type arguments in an expression"), status: type_arguments_unknown, open: state.start, close: close.end)
}

type Arguments = {cursor: scanner.Cursor, items: List[model.ValueExpression], spreads: List[Int] = [], spans: List[model.Span] = []}

pure ellipsis_ahead(state: scanner.Cursor) -> Bool {
  state.text == "." and (state.source.text.byte_at(state.start + 1) ?? -1) == 46 and (state.source.text.byte_at(state.start + 2) ?? -1) == 46
}

pure spread_operand(state: scanner.Cursor, depth: Int, code: Str, message: Str) -> ParsedValue {
  guard ellipsis_ahead(state) else { return ParsedValue(fail_token(state, code, message), .ReadName("")) }
  var dots = state
  dots.end = state.start + 3
  let after = scanner.scan(dots)
  if after.kind == .End or after.text in [")", "]", "}", ",", ";"] {
    return ParsedValue(fail_token(after, "TS1109", "Expression expected."), .ReadName(""))
  }
  let operand = expression(after, depth: depth + 1)
  ParsedValue(operand.cursor, .SpreadValue(operand.value))
}

pure trailing_comma(state: scanner.Cursor) -> Bool {
  (state.source.text.byte_at(state.previous_end - 1) ?? -1) == 44
}

pure list_end(state: scanner.Cursor, closer: Str, after_spread: Bool) -> scanner.Cursor {
  if closer != "}" and !after_spread and state.diagnostics.is_empty() and state.text != closer and state.kind != .End and !(closer == ")" and state.text == ";") {
    return fail_token(state, "TS1005", "',' expected.")
  }
  return expect_token(state, closer) when closer != "}" and !after_spread
  if closer == "}" and !after_spread and state.diagnostics.is_empty() and state.text != closer and state.text != "#" {
    return fail_token(state, "TS1005", if state.kind == .End { "'}' expected." } else { "',' expected." })
  }
  return expect(state, closer) unless after_spread and state.diagnostics.is_empty() and state.text != closer
  return fail_token(state, "TS1005", f"'{closer}' expected.") when state.kind == .End
  return reject(state, false) when state.text == "satisfies"
  if state.kind in [scanner.Word, scanner.Quoted, scanner.Integer, scanner.Numeric] or state.text in [":", ".", ")", "]", "}"] {
    return fail_token(state, "TS1005", "',' expected.")
  }
  reject(state, false)
}

pure compound_assignment(state: scanner.Cursor) -> Bool {
  return false unless state.text in operator_leads
  operator_text(state) in ["+=", "-=", "*=", "**=", "%=", "<<=", "&=", "|=", "^=", "&&=", "||=", "??="]
}

pure argument_list(state: scanner.Cursor, depth: Int) -> Arguments {
  var s = expect(state, "(")
  var spread_last = false
  var spreads = []
  var items: List[model.ValueExpression] = []
  var spans: List[model.Span] = []
  while s.text != ")" and s.diagnostics.is_empty() {
      break when s.kind == .End
      if s.text == "," {
        s = fail_token(s, "TS1135", "Argument expression expected.")
        break
      }
      if s.text == "}" {
        s = fail_token(s, "TS1135", "Argument expression expected.")
        break
      }
      if s.text == ";" {
        s = fail_token(s, "TS1005", "')' expected.")
        break
      }
      if s.kind == .Word and s.text in reserved_words and !reserved_expression_start(s) {
        s = fail_token(s, "TS1135", "Argument expression expected.")
        break
      }
      if s.text in ["=", "?", ":", "]"] or (s.kind == .Punctuation and compound_assignment(s)) {
        s = fail_token(s, "TS1135", "Argument expression expected.")
        break
      }
      spread_last = s.text == "."
      if spread_last { spreads += [s.start] }
      let argument_start = s.start
      let argument = if spread_last { spread_operand(s, depth, "TS1135", "Argument expression expected.") } else { expression(s, depth:) }
      items += [argument.value]
      spans += [model.Span(start: argument_start, end: argument.cursor.previous_end)]
      s = argument.cursor
      break when s.text != ","
      s = expect(s, ",")
    }
  Arguments(cursor: list_end(s, ")", spread_last), items:, spreads:, spans:)
}

pure for_head_paren(state: scanner.Cursor) -> Bool {
  let text = state.source.text
  var at = state.start - 2
  while at >= 0 and (text.byte_at(at) ?? -1) in [32, 9] { at -= 1 }
  at >= 2 and text.byte_slice(at - 2, 3) == "for"
}

pure marker_line_start(text: Str, pos: Int) -> Bool {
  return true when pos == 0
  let before = text.byte_at(pos - 1) ?? -1
  return true when before in [10, 13]
  (before == 168 or before == 169) and (text.byte_at(pos - 2) ?? -1) == 128 and (text.byte_at(pos - 3) ?? -1) == 226
}

pure conflict_marker_byte(text: Str, pos: Int) -> Int {
  return -1 when pos + 7 >= text.byte_len()
  let ch = text.byte_at(pos) ?? -1
  return -1 unless ch in [60, 61, 62, 124]
  for step in range(7) {
    return -1 unless (text.byte_at(pos + step) ?? -1) == ch
  }
  return -1 unless ch == 61 or (text.byte_at(pos + 7) ?? -1) == 32
  return -1 unless marker_line_start(text, pos)
  ch
}

pure merge_marker(state: scanner.Cursor) -> Bool {
  state.kind == .Punctuation and conflict_marker_byte(state.source.text, state.start) >= 0
}

pure skip_merge_marker(state: scanner.Cursor) -> scanner.Cursor {
  let text = state.source.text
  let ch = text.byte_at(state.start) ?? -1
  var at = state.start
  if ch == 60 or ch == 62 {
    while at < text.byte_len() and (text.byte_at(at) ?? -1) not in [10, 13] { at += 1 }
  } else {
    while at < text.byte_len() {
      let current = text.byte_at(at) ?? -1
      break when (current == 61 or current == 62) and current != ch and conflict_marker_byte(text, at) >= 0
      at += 1
    }
  }
  scanner.scan(jsx_at(state, at))
}

pure missing_expression(state: scanner.Cursor) -> Bool {
  let text = state.source.text
  return true when state.kind == .End
  let before = if state.start > 0 { text.byte_at(state.start - 1) ?? -1 } else { -1 }
  match state.text {
    ")" => !(before == 40 and scanner.scan(state).text in ["{", ":"] and !for_head_paren(state))
    "=" => operator_text(state) != "=>"
    "," => true
    "}" => true
    ">" => before != 61
    "|" => true
    "<" => operator_text(state) in ["<=", "<<", "<<="]
    else => state.kind == .Punctuation
  }
}

type JsxIdent = {start: Int, end: Int, text: Str, escaped: Bool = false}

type JsxName = {start: Int, cursor: scanner.Cursor, at: Int, name: Str, namespaced: Bool, ok: Bool}

type JsxContainer = {cursor: scanner.Cursor, expression: model.ValueExpression?, at: Int, ok: Bool}

type JsxNode = {cursor: scanner.Cursor, value: model.ValueExpression?, after: Int, ok: Bool, eof: Bool = false, parent_closed: Bool = false}

type JsxOpening = {cursor: scanner.Cursor, name: Str, attributes: List[model.JsxAttribute], after: Int, self_closing: Bool, ok: Bool, start: Int = 0, name_start: Int = 0, sites: List[model.JsxAttributeSite] = []}

type JsxValue = {cursor: scanner.Cursor, value: model.JsxAttributeValue?, at: Int, ok: Bool, abandoned: Bool = false}

type JsxChildren = {cursor: scanner.Cursor, children: List[model.JsxChild], after: Int, ok: Bool, eof: Bool = false, parent_closed: Bool = false}

pure jsx_at(state: scanner.Cursor, at: Int) -> scanner.Cursor {
  var s = state
  s.previous_end = at
  s.start = at
  s.end = at
  s.kind = .End
  s.text = ""
  s.newline = false
  s
}

pure jsx_refuse(state: scanner.Cursor, at: Int) -> scanner.Cursor {
  var s = state
  if s.diagnostics.is_empty() {
    s.diagnostics = [model.Diagnostic(
      category: .Unsupported,
      code: "unsupported",
      message: "Unsupported syntax",
      file: state.source.id,
      span: model.Span(start: at, end: at + 1),
    )]
  }
  s.start = at
  s.end = at + 1
  s.kind = .Punctuation
  s.text = "<"
  s
}

pure jsx_add(state: scanner.Cursor, start: Int, end: Int, code: Str, message: Str) -> scanner.Cursor {
  var s = state
  for item in s.diagnostics {
    return s when item.span.start == start
  }
  let stop = if end > start { end } else { start + 1 }
  let item = model.Diagnostic(category: .Syntax, code:, message:, file: s.source.id, span: model.Span(start:, end: stop))
  var at = 0
  while at < s.diagnostics.len() and s.diagnostics[at].span.start <= start { at += 1 }
  s.diagnostics = [@s.diagnostics[0..at], item, @s.diagnostics[at..s.diagnostics.len()]]
  s
}

pure jsx_new_unsupported(before: List[model.Diagnostic], after: List[model.Diagnostic]) -> Bool {
  for item in after {
    if item.category == .Unsupported {
      var found = false
      for old in before {
        if old.category == .Unsupported and old.code == item.code and old.span.start == item.span.start { found = true }
      }
      return true unless found
    }
  }
  false
}

pure jsx_failure(cursor: scanner.Cursor, at: Int) -> scanner.Cursor {
  return cursor unless cursor.diagnostics.is_empty()
  jsx_refuse(cursor, at)
}

pure conflict_marker_at(text: Str, pos: Int) -> Bool {
  return false when (text.byte_at(pos) ?? -1) != 60
  conflict_marker_byte(text, pos) == 60
}

pure jsx_space_byte(byte: Int) -> Bool {
  byte == 32 or (byte >= 9 and byte <= 13)
}

pure jsx_skip_space(text: Str, from: Int) -> Int {
  var at = from
  while at < text.byte_len() and jsx_space_byte(text.byte_at(at) ?? -1) { at += 1 }
  at
}

pure jsx_unicode_escape_end(text: Str, at: Int) -> Int {
  return -1 unless (text.byte_at(at) ?? -1) == 92 and (text.byte_at(at + 1) ?? -1) == 117
  let limit = text.byte_len()
  if (text.byte_at(at + 2) ?? -1) == 123 {
    var cursor = at + 3
    while cursor < limit and (text.byte_at(cursor) ?? -1) != 125 { cursor += 1 }
    return if cursor < limit and cursor > at + 3 { cursor + 1 } else { -1 }
  }
  for step in range(4) {
    let byte = text.byte_at(at + 2 + step) ?? -1
    let digit = (byte >= 48 and byte <= 57) or (byte >= 65 and byte <= 70) or (byte >= 97 and byte <= 102)
    return -1 unless digit
  }
  at + 6
}

pure jsx_ident_at(text: Str, token: scanner.Cursor) -> JsxIdent? {
  return null unless token.kind == .Word
  let slice = text.byte_slice(token.start, token.end - token.start)
  var escaped = slice != token.text
  var end = token.end
  while end < text.byte_len() {
    let c = scanner.scalar(text, end)
    if c == "\\" {
      let after = jsx_unicode_escape_end(text, end)
      break when after < 0
      escaped = true
      end = after
      continue
    }
    if c == "-" or scanner.identifier_part(c, false) { end += c.byte_len(); continue }
    break
  }
  JsxIdent(start: token.start, end:, text: text.byte_slice(token.start, end - token.start), escaped:)
}

pure jsx_name_at(state: scanner.Cursor, from: Int, member: Bool) -> JsxName {
  let text = state.source.text
  let token = scanner.scan(jsx_at(state, from))
  if token.diagnostics.len() > state.diagnostics.len() {
    return JsxName(start: token.start, cursor: jsx_refuse(state, from), at: from, name: "", namespaced: false, ok: false)
  }
  guard let first = jsx_ident_at(text, token) else {
    if token.kind == .Punctuation and token.text == "<" {
      let stop = if (text.byte_at(token.end) ?? -1) == 47 { token.end + 1 } else { token.end }
      return JsxName(start: token.start, cursor: jsx_add(state, token.start, stop, "TS1003", "Identifier expected."), at: token.start, name: "", namespaced: false, ok: true)
    }
    if token.kind == .Punctuation and token.text in ["#", "}", ">"] {
      return JsxName(start: token.start, cursor: jsx_add(state, token.start, token.end, "TS1003", "Identifier expected."), at: from, name: "", namespaced: false, ok: false)
    }
    if token.kind in [scanner.Integer, scanner.Numeric] {
      return JsxName(start: token.start, cursor: jsx_add(state, token.start, token.end, "TS1003", "Identifier expected."), at: from, name: "", namespaced: false, ok: true)
    }
    return JsxName(start: token.start, cursor: jsx_add(state, token.start, token.end, "TS1003", "Identifier expected."), at: token.start, name: "", namespaced: false, ok: true)
  }
  if first.escaped {
    return JsxName(start: token.start, cursor: jsx_add(state, first.start, first.end, "TS17021", "Unicode escape sequence cannot appear here."), at: from, name: "", namespaced: false, ok: false)
  }
  let colon = scanner.scan(jsx_at(token, first.end))
  let colon_failed = colon.diagnostics.len() > token.diagnostics.len()
  if !colon_failed and colon.kind == .Punctuation and colon.text == ":" {
    let second_token = scanner.scan(jsx_at(colon, colon.end))
    if second_token.diagnostics.len() > colon.diagnostics.len() {
      return JsxName(start: token.start, cursor: jsx_refuse(state, from), at: from, name: "", namespaced: true, ok: false)
    }
    guard let second = jsx_ident_at(text, second_token) else {
      guard second_token.kind == .End else {
        return JsxName(start: token.start, cursor: jsx_add(state, second_token.start, second_token.end, "TS1003", "Identifier expected."), at: from, name: "", namespaced: true, ok: false)
      }
      return JsxName(start: token.start, cursor: jsx_refuse(state, from), at: from, name: "", namespaced: true, ok: false)
    }
    if second.escaped {
      return JsxName(start: token.start, cursor: jsx_add(state, second.start, second.end, "TS17021", "Unicode escape sequence cannot appear here."), at: from, name: "", namespaced: true, ok: false)
    }
    return JsxName(start: token.start, cursor: second_token, at: second.end, name: first.text + ":" + second.text, namespaced: true, ok: true)
  }
  var cursor = token
  var at = first.end
  var name = first.text
  if member {
    while true {
      let dot = scanner.scan(jsx_at(cursor, at))
      break unless dot.diagnostics.len() == cursor.diagnostics.len() and dot.kind == .Punctuation and dot.text == "."
      break when ellipsis_ahead(dot)
      let part_token = scanner.scan(jsx_at(dot, dot.end))
      if part_token.diagnostics.len() > dot.diagnostics.len() {
        return JsxName(start: token.start, cursor: jsx_refuse(state, from), at: from, name: "", namespaced: false, ok: false)
      }
      guard let part = jsx_ident_at(text, part_token) else {
        if part_token.kind == .Punctuation and part_token.text == "#" {
          let private = scanner.scan(jsx_at(part_token, part_token.end))
          if private.diagnostics.len() == part_token.diagnostics.len() and private.kind == .Word and private.start == part_token.end {
            return JsxName(start: token.start, cursor: jsx_add(state, private.end, private.end, "TS1003", "Identifier expected."), at: from, name: "", namespaced: false, ok: false)
          }
        }
        if part_token.kind == .Punctuation {
          return JsxName(start: token.start, cursor: jsx_add(state, part_token.start, part_token.end, "TS1003", "Identifier expected."), at: from, name: "", namespaced: false, ok: false)
        }
        return JsxName(start: token.start, cursor: jsx_refuse(state, from), at: from, name: "", namespaced: false, ok: false)
      }
      if part.escaped {
        return JsxName(start: token.start, cursor: jsx_add(state, part.start, part.end, "TS17021", "Unicode escape sequence cannot appear here."), at: from, name: "", namespaced: false, ok: false)
      }
      cursor = part_token
      name += "." + part.text
      at = part.end
    }
  }
  JsxName(start: token.start, cursor:, at:, name:, namespaced: false, ok: true)
}

pure jsx_stripped(state: scanner.Cursor) -> scanner.Cursor {
  var s = state
  s.diagnostics = []
  s
}

pure jsx_reattach(state: scanner.Cursor, carried: List[model.Diagnostic]) -> scanner.Cursor {
  return state when carried.is_empty()
  var s = state
  var left = 0
  var right = 0
  let previous = s.diagnostics
  s.diagnostics = collect {
    while left < carried.len() or right < previous.len() {
      if right >= previous.len() or (left < carried.len() and carried[left].span.start <= previous[right].span.start) {
        yield carried[left]
        left += 1
      } else {
        yield previous[right]
        right += 1
      }
    }
  }
  s
}

pure jsx_has_error_at(state: scanner.Cursor, pos: Int) -> Bool {
  for item in state.diagnostics {
    return true when item.span.start == pos
  }
  false
}

pure jsx_container(state: scanner.Cursor, from: Int, depth: Int, need_expression: Bool) -> JsxContainer {
  let open = scanner.scan(jsx_at(state, from))
  if open.diagnostics.len() > state.diagnostics.len() or open.kind != .Punctuation or open.text != "{" {
    return JsxContainer(cursor: jsx_refuse(state, from), expression: null, at: from, ok: false)
  }
  let first = scanner.scan(jsx_at(open, open.end))
  if first.diagnostics.len() > open.diagnostics.len() {
    return JsxContainer(cursor: jsx_refuse(state, from), expression: null, at: from, ok: false)
  }
  if first.kind == .Punctuation and first.text == "}" {
    return JsxContainer(cursor: first, expression: null, at: first.end, ok: true)
  }
  if !need_expression and ellipsis_ahead(first) {
    let spread = spread_operand(first, depth + 1, "TS1109", "Expression expected.")
    if !spread.cursor.diagnostics.is_empty() or spread.cursor.kind != .Punctuation or spread.cursor.text != "}" {
      return JsxContainer(cursor: jsx_refuse(state, from), expression: null, at: from, ok: false)
    }
    return JsxContainer(cursor: spread.cursor, expression: spread.value, at: spread.cursor.end, ok: true)
  }
  let carried = first.diagnostics
  let parsed = sequence(jsx_stripped(first), depth + 1)
  var s = jsx_reattach(parsed.cursor, carried)
  if jsx_new_unsupported(carried, parsed.cursor.diagnostics) {
    return JsxContainer(cursor: s, expression: null, at: from, ok: false)
  }
  if s.kind == .Punctuation and s.text == "}" {
    return JsxContainer(cursor: s, expression: parsed.value, at: s.end, ok: true)
  }
  # A failed expression container that stopped at a tag opener cannot continue the attribute list.
  if !s.diagnostics.is_empty() and s.kind == .Punctuation and s.text == "<" {
    return JsxContainer(cursor: s, expression: null, at: from, ok: false)
  }
  s = jsx_add(s, s.start, s.end, "TS1005", "'}' expected.")
  JsxContainer(cursor: s, expression: parsed.value, at: s.start, ok: true)
}

pure jsx_attribute_value(state: scanner.Cursor, from: Int, depth: Int) -> JsxValue {
  let text = state.source.text
  let at = jsx_skip_space(text, from)
  if at >= text.byte_len() {
    return JsxValue(cursor: jsx_refuse(state, from), value: null, at: from, ok: false)
  }
  let b = text.byte_at(at) ?? -1
  if b == 39 or b == 34 {
    var end = at + 1
    while end < text.byte_len() and (text.byte_at(end) ?? -1) != b { end += 1 }
    if end >= text.byte_len() {
      return JsxValue(cursor: jsx_add(state, text.byte_len(), text.byte_len(), "TS1002", "Unterminated string literal."), value: null, at: from, ok: false)
    }
    end += 1
    return JsxValue(cursor: state, value: .JsxString(text.byte_slice(at, end - at)), at: end, ok: true)
  }
  if b == 123 {
    let container = jsx_container(state, at, depth + 1, true)
    if !container.ok {
      return JsxValue(cursor: jsx_failure(container.cursor, from), value: null, at: from, ok: false)
    }
    return JsxValue(cursor: container.cursor, value: .JsxAttributeExpression(container.expression), at: container.at, ok: true)
  }
  if b == 60 {
    let node = jsx_node(state, at, depth + 1)
    if !node.ok {
      return JsxValue(cursor: jsx_failure(node.cursor, from), value: null, at: from, ok: false)
    }
    if let parsed = node.value {
      return JsxValue(cursor: node.cursor, value: .JsxAttributeElement(parsed), at: node.after, ok: true)
    }
    return JsxValue(cursor: jsx_refuse(state, from), value: null, at: from, ok: false)
  }
  if b == 125 {
    let marked = jsx_add(state, at, at + 1, "TS1145", "'{' or JSX element expected.")
    let abandon = state.context.brace_lists > 0
    return JsxValue(cursor: marked, value: null, at: if abandon { at } else { at + 1 }, ok: true, abandoned: abandon)
  }
  JsxValue(cursor: jsx_add(state, at, at + 1, "TS1145", "'{' or JSX element expected."), value: null, at: from, ok: false)
}

pure jsx_opening(state: scanner.Cursor, at: Int, depth: Int) -> JsxOpening {
  let open = scanner.scan(jsx_at(state, at))
  if open.diagnostics.len() > state.diagnostics.len() or open.kind != .Punctuation or open.text != "<" {
    return JsxOpening(cursor: jsx_refuse(state, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
  }
  let after_open = scanner.scan(jsx_at(open, open.end))
  if after_open.diagnostics.len() > open.diagnostics.len() {
    return JsxOpening(cursor: jsx_refuse(state, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
  }
  if after_open.kind == .Punctuation and after_open.text == ">" {
    return JsxOpening(cursor: after_open, name: "", attributes: [], after: after_open.end, self_closing: false, ok: true, start: at, name_start: at)
  }
  let named = jsx_name_at(state, at + 1, true)
  if !named.ok {
    return JsxOpening(cursor: jsx_failure(named.cursor, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
  }
  if named.name == "" {
    return JsxOpening(cursor: named.cursor, name: "", attributes: [], after: named.at, self_closing: true, ok: true, start: at, name_start: named.start)
  }
  var cursor = named.cursor
  var pos = named.at
  let next = scanner.scan(jsx_at(cursor, pos))
  if next.diagnostics.len() > cursor.diagnostics.len() {
    if next.kind != .Word and next.kind != .End and next.kind != .Punctuation {
      return JsxOpening(cursor: jsx_add(next, next.start, next.end, "TS1003", "Identifier expected."), name: "", attributes: [], after: at, self_closing: false, ok: false)
    }
    return JsxOpening(cursor: jsx_refuse(cursor, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
  }
  if next.kind == .Punctuation and next.text == "<" and (state.source.text.byte_at(next.end) ?? -1) != 47 {
    let args = type_arguments_list(next, depth)
    if args.cursor.diagnostics.len() > next.diagnostics.len() {
      return JsxOpening(cursor: jsx_refuse(cursor, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
    }
    cursor = args.cursor
    pos = args.cursor.previous_end
  }
  var attributes: List[model.JsxAttribute] = []
  var sites: List[model.JsxAttributeSite] = []
  var seen_names = []
  var duplicate_reported = false
  var self_closing = false
  var after = at
  while true {
    let token = scanner.scan(jsx_at(cursor, pos))
    if token.diagnostics.len() > cursor.diagnostics.len() {
      if token.kind != .Word and token.kind != .End and token.kind != .Punctuation {
        return JsxOpening(cursor: jsx_add(token, token.start, token.end, "TS1003", "Identifier expected."), name: "", attributes: [], after: at, self_closing: false, ok: false)
      }
      return JsxOpening(cursor: jsx_refuse(cursor, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
    }
    if token.kind == .Punctuation and token.text == ">" {
      cursor = token
      after = token.end
      break
    }
    if token.kind == .Punctuation and token.text == "/" {
      let gt = scanner.scan(jsx_at(token, token.end))
      if gt.diagnostics.len() > token.diagnostics.len() {
        return JsxOpening(cursor: jsx_refuse(cursor, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
      }
      if gt.kind != .Punctuation or gt.text != ">" {
        return JsxOpening(cursor: jsx_add(cursor, gt.start, gt.end, "TS1005", "'>' expected."), name: named.name, attributes:, sites:, after: gt.start, self_closing: true, ok: true, start: at, name_start: named.start)
      }
      cursor = gt
      after = gt.end
      self_closing = true
      break
    }
    if token.kind == .Punctuation and token.text == "{" {
      let dots = scanner.scan(jsx_at(token, token.end))
      if dots.diagnostics.len() > token.diagnostics.len() {
        return JsxOpening(cursor: jsx_refuse(cursor, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
      }
      if !ellipsis_ahead(dots) {
        let marked = jsx_add(cursor, dots.start, dots.end, "TS1005", "'...' expected.")
        let carried = marked.diagnostics
        let parsed = sequence(jsx_stripped(dots), depth + 1)
        let resumed = jsx_reattach(parsed.cursor, carried)
        if jsx_new_unsupported(carried, parsed.cursor.diagnostics) {
          return JsxOpening(cursor: jsx_refuse(resumed, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
        }
        if !parsed.cursor.diagnostics.is_empty() {
          return JsxOpening(cursor: resumed, name: "", attributes: [], after: at, self_closing: false, ok: false)
        }
        if resumed.kind == .Punctuation and resumed.text == "}" {
          attributes += [.JsxSpread(parsed.value)]
          sites += [model.JsxAttributeSite(spread: true, name: "", name_span: model.Span(start: token.start, end: resumed.end), kind: "spread", text: "", expression: parsed.value)]
          cursor = resumed
          pos = resumed.end
          continue
        }
        let missing = jsx_add(resumed, resumed.start, resumed.end, "TS1005", "'}' expected.")
        cursor = missing
        pos = resumed.start
        continue
      }
      let carried = dots.diagnostics
      let spread = spread_operand(jsx_stripped(dots), depth, "TS1109", "Expression expected.")
      let spread_cursor = jsx_reattach(spread.cursor, carried)
      if jsx_new_unsupported(carried, spread.cursor.diagnostics) {
        return JsxOpening(cursor: jsx_refuse(spread_cursor, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
      }
      if !spread.cursor.diagnostics.is_empty() {
        return JsxOpening(cursor: spread_cursor, name: "", attributes: [], after: at, self_closing: false, ok: false)
      }
      if spread.cursor.kind != .Punctuation or spread.cursor.text != "}" {
        return JsxOpening(cursor: jsx_refuse(spread_cursor, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
      }
      if let .SpreadValue(inner) = spread.value {
        attributes += [.JsxSpread(inner)]
        sites += [model.JsxAttributeSite(spread: true, name: "", name_span: model.Span(start: token.start, end: spread.cursor.end), kind: "spread", text: "", expression: inner)]
        cursor = spread_cursor
        pos = spread.cursor.end
        continue
      }
      return JsxOpening(cursor: jsx_refuse(spread_cursor, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
    }
    if token.kind == .Punctuation and token.text == "<" {
      let slash = (token.source.text.byte_at(token.start + 1) ?? -1) == 47 and (token.source.text.byte_at(token.start + 2) ?? -1) != 42
      if slash {
        let marked = jsx_add(cursor, token.start, token.start + 2, "TS1003", "Identifier expected.")
        if cursor.context.jsx_children > 0 {
          return JsxOpening(cursor: marked, name: named.name, attributes:, sites:, after: token.start, self_closing: true, ok: true, start: at, name_start: named.start)
        }
        cursor = marked
        pos = token.start + 2
        continue
      }
      # tsc reports TS1003 for a tag opener in attribute position and ends the attribute list there without consuming it.
      let marked = jsx_add(cursor, token.start, token.end, "TS1003", "Identifier expected.")
      return JsxOpening(cursor: marked, name: named.name, attributes:, sites:, after: token.start, self_closing: true, ok: true, start: at, name_start: named.start)
    }
    if token.kind != .Word and jsx_has_error_at(cursor, token.start) {
      return JsxOpening(cursor:, name: named.name, attributes:, after: token.start, self_closing: true, ok: true, start: at, name_start: named.start)
    }
    if token.kind != .Word {
      if token.diagnostics.len() == cursor.diagnostics.len() and token.kind != .End {
        let marked = jsx_add(cursor, token.start, token.end, "TS1003", "Identifier expected.")
        if cursor.context.jsx_children > 0 {
          return JsxOpening(cursor: marked, name: named.name, attributes:, sites:, after: token.start, self_closing: true, ok: true, start: at, name_start: named.start)
        }
        return JsxOpening(cursor: marked, name: "", attributes: [], after: at, self_closing: false, ok: false)
      }
      return JsxOpening(cursor: jsx_refuse(cursor, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
    }
    let attribute = jsx_name_at(token, token.start, false)
    if !attribute.ok {
      return JsxOpening(cursor: jsx_refuse(cursor, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
    }
    let equal = scanner.scan(jsx_at(attribute.cursor, attribute.at))
    if equal.diagnostics.len() > attribute.cursor.diagnostics.len() {
      return JsxOpening(cursor: jsx_refuse(cursor, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
    }
    if equal.kind == .Punctuation and equal.text == "=" and (equal.source.text.byte_at(equal.end) ?? -1) not in [61, 62] {
      let value = jsx_attribute_value(equal, equal.end, depth)
      if !value.ok {
        let fresh = value.cursor.diagnostics.len() == equal.diagnostics.len() + 1 and value.cursor.diagnostics[equal.diagnostics.len()].code == "TS1145"
        if fresh {
          # tsc reports TS1145 and leaves the offending token in place: the attribute list reads it as the next attribute or stops at `/` or `>`.
          cursor = value.cursor
          pos = value.cursor.diagnostics[equal.diagnostics.len()].span.start
          continue
        }
        return JsxOpening(cursor: jsx_failure(value.cursor, at), name: "", attributes: [], after: at, self_closing: false, ok: false)
      }
      if value.abandoned {
        let finish = scanner.scan(jsx_at(value.cursor, value.at))
        return JsxOpening(cursor: finish, name: named.name, attributes:, sites:, after: value.at, self_closing: true, ok: true, start: at, name_start: named.start)
      }
      var after_value = value.cursor
      if !duplicate_reported and attribute.name in seen_names {
        after_value = postpone(after_value, attribute.start, attribute.at, "TS17001", "JSX elements cannot have multiple attributes with the same name.")
        duplicate_reported = true
      }
      if attribute.name not in seen_names { seen_names += [attribute.name] }
      attributes += [.JsxNamed(attribute.name, value.value)]
      var attribute_kind = "unknown"
      var attribute_text = ""
      var attribute_expression: model.ValueExpression? = null
      if let given = value.value {
        if let .JsxString(raw) = given {
          attribute_kind = "string"
          attribute_text = raw
        } else if let .JsxAttributeExpression(inner) = given {
          attribute_kind = "expression"
          attribute_expression = inner
        } else if let .JsxAttributeElement(inner) = given {
          attribute_kind = "element"
          attribute_expression = inner
        }
      }
      sites += [model.JsxAttributeSite(spread: false, name: attribute.name, name_span: model.Span(start: attribute.start, end: attribute.start + attribute.name.byte_len()), kind: attribute_kind, text: attribute_text, expression: attribute_expression)]
      cursor = after_value
      pos = value.at
      continue
    }
    var after_attribute = attribute.cursor
    if !duplicate_reported and attribute.name in seen_names {
      after_attribute = postpone(after_attribute, attribute.start, attribute.at, "TS17001", "JSX elements cannot have multiple attributes with the same name.")
      duplicate_reported = true
    }
    if attribute.name not in seen_names { seen_names += [attribute.name] }
    attributes += [.JsxNamed(attribute.name, null)]
    sites += [model.JsxAttributeSite(spread: false, name: attribute.name, name_span: model.Span(start: attribute.start, end: attribute.start + attribute.name.byte_len()), kind: "none", text: "", expression: null)]
    cursor = after_attribute
    pos = attribute.at
  }
  JsxOpening(cursor:, name: named.name, attributes:, sites:, after:, self_closing:, ok: true, start: at, name_start: named.start)
}

pure jsx_name_end(text: Str, pos: Int) -> Int {
  var i = pos
  while i < text.byte_len() {
    let c = text.byte_at(i) ?? -1
    if c == 36 or c == 45 or c == 95 or (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c >= 128 { i += 1; continue }
    break
  }
  i
}

# Whether the opening tag whose name ends at `from` closes with `/>`: the scan ends at the first `>` outside quoted strings, or at the end of a line whose braces never balance.
pure jsx_tag_self_closing(text: Str, from: Int) -> Bool {
  var i = from
  var last = -1
  var braces = 0
  while i < text.byte_len() {
    let c = text.byte_at(i) ?? -1
    if c == 34 or c == 39 {
      i += 1
      while i < text.byte_len() {
        let q = text.byte_at(i) ?? -1
        if q == 92 { i += 2; continue }
        i += 1
        break when q == c
      }
      last = c
      continue
    }
    if c == 123 { braces += 1; i += 1; last = c; continue }
    if c == 125 { if braces > 0 { braces -= 1 }; i += 1; last = c; continue }
    return false when c == 10 and braces > 0
    return last == 47 when c == 62
    if c != 32 and c != 9 and c != 10 and c != 13 { last = c }
    i += 1
  }
  false
}

# Whether this element's children text closes it: from the children start to the end of the source, the first closing tag of the element's tag at depth zero pairs with it; same-tag openings before it (self-closing tags excepted) are nested elements that claim the closing tags that follow.
pure jsx_closing_ahead(text: Str, from: Int, tag: Str) -> Bool {
  var depth = 0
  let end = text.byte_len()
  var i = from
  while i < end {
    guard (text.byte_at(i) ?? -1) == 60 else { i += 1; continue }
    let next = text.byte_at(i + 1) ?? -1
    if next == 47 {
      var j = i + 2
      while j < end and jsx_space_byte(text.byte_at(j) ?? -1) { j += 1 }
      if tag == "" {
        if (text.byte_at(j) ?? -1) == 62 {
          return true when depth == 0
          depth -= 1
          i = j + 1
          continue
        }
        i += 1
        continue
      }
      let stop = jsx_name_end(text, j)
      if stop == j {
        i += 1
        continue
      }
      if text.byte_slice(j, stop - j) == tag {
        return true when depth == 0
        depth -= 1
        i = stop
        continue
      }
      i = stop
      continue
    }
    if tag == "" {
      if next == 62 {
        depth += 1
        i += 2
        continue
      }
      i += 1
      continue
    }
    if next == 36 or next == 45 or next == 95 or (next >= 48 and next <= 57) or (next >= 65 and next <= 90) or (next >= 97 and next <= 122) or next >= 128 {
      let stop = jsx_name_end(text, i + 1)
      if text.byte_slice(i + 1, stop - i - 1) == tag {
        if !jsx_tag_self_closing(text, stop) { depth += 1 }
        i = stop
        continue
      }
      i = stop
      continue
    }
    i += 1
  }
  false
}

pure jsx_unclosed_tag(cursor: scanner.Cursor, text: Str, from: Int, fragment: Bool, tag: Str, start: Int, name_start: Int) -> scanner.Cursor {
  return cursor when jsx_closing_ahead(text, from, if fragment { "" } else { tag })
  if fragment {
    return jsx_add(cursor, start, start + 1, "TS17014", "JSX fragment has no corresponding closing tag.")
  }
  jsx_add(cursor, name_start, name_start + 1, "TS17008", f"JSX element '{tag}' has no corresponding closing tag.")
}

pure jsx_children(state: scanner.Cursor, from: Int, depth: Int, tag: Str, fragment: Bool, start: Int, name_start: Int, parent: Str) -> JsxChildren {
  var entered = state
  entered.context.brace_lists += 1
  entered.context.jsx_children += 1
  var result = jsx_children_inner(entered, from, depth, tag, fragment, start, name_start, parent)
  result.cursor.context.brace_lists = state.context.brace_lists
  result.cursor.context.jsx_children = state.context.jsx_children
  result
}

pure jsx_children_inner(state: scanner.Cursor, from: Int, depth: Int, tag: Str, fragment: Bool, start: Int, name_start: Int, parent: Str) -> JsxChildren {
  let text = state.source.text
  var cursor = state
  var pos = from
  var boundary = from
  var children: List[model.JsxChild] = []
  while true {
    if pos >= text.byte_len() {
      if fragment {
        let added = jsx_add(cursor, start, start + 1, "TS17014", "JSX fragment has no corresponding closing tag.")
        return JsxChildren(cursor: added, children: [], after: from, ok: false, eof: true)
      }
      let added = jsx_add(cursor, name_start, name_start + 1, "TS17008", f"JSX element '{tag}' has no corresponding closing tag.")
      return JsxChildren(cursor: added, children: [], after: from, ok: false, eof: true)
    }
    let b = text.byte_at(pos) ?? -1
    if b == 60 {
      if (text.byte_at(pos + 1) ?? -1) == 47 {
        if fragment {
          let close = scanner.scan(jsx_at(cursor, pos + 2))
          if close.diagnostics.len() > cursor.diagnostics.len() {
            return JsxChildren(cursor: close, children: [], after: from, ok: false)
          }
          if close.kind != .Punctuation or close.text != ">" {
            let added = jsx_add(close, close.start, close.end, "TS17015", "Expected corresponding closing tag for JSX fragment.")
            return JsxChildren(cursor: added, children: [], after: from, ok: false)
          }
          return JsxChildren(cursor: close, children:, after: close.end, ok: true)
        }
        let closing = jsx_name_at(cursor, pos + 2, true)
        if !closing.ok {
          return JsxChildren(cursor: jsx_failure(closing.cursor, from), children: [], after: from, ok: false)
        }
        let gt = scanner.scan(jsx_at(closing.cursor, closing.at))
        if gt.diagnostics.len() > closing.cursor.diagnostics.len() {
          return JsxChildren(cursor: gt, children: [], after: from, ok: false)
        }
        if gt.kind != .Punctuation or gt.text != ">" {
          var marked = jsx_add(gt, gt.start, gt.end, "TS1005", "'>' expected.")
          if closing.name != tag and !(parent != "" and closing.name == parent) {
            marked = jsx_add(marked, pos + 2, pos + 3, "TS17002", f"Expected corresponding JSX closing tag for '{tag}'.")
          }
          return JsxChildren(cursor: marked, children: [], after: gt.start, ok: false)
        }
        if closing.name == tag {
          return JsxChildren(cursor: gt, children:, after: gt.end, ok: true)
        }
        if parent != "" and closing.name == parent {
          let added = jsx_add(gt, name_start, name_start + 1, "TS17008", f"JSX element '{tag}' has no corresponding closing tag.")
          return JsxChildren(cursor: added, children:, after: gt.end, ok: true, parent_closed: true)
        }
        let added = jsx_add(gt, pos + 2, pos + 3, "TS17002", f"Expected corresponding JSX closing tag for '{tag}'.")
        return JsxChildren(cursor: added, children:, after: gt.end, ok: true)
      }
      let child = jsx_node(cursor, pos, depth + 1, parent: tag)
      if !child.ok {
        if child.eof {
          if fragment {
            let added = jsx_add(child.cursor, start, start + 1, "TS17014", "JSX fragment has no corresponding closing tag.")
            return JsxChildren(cursor: added, children: [], after: from, ok: false, eof: true)
          }
          let added = jsx_add(child.cursor, name_start, name_start + 1, "TS17008", f"JSX element '{tag}' has no corresponding closing tag.")
          return JsxChildren(cursor: added, children: [], after: from, ok: false, eof: true)
        }
        let marked = jsx_unclosed_tag(child.cursor, text, from, fragment, tag, start, name_start)
        return JsxChildren(cursor: jsx_failure(marked, from), children: [], after: from, ok: false)
      }
      guard let parsed = child.value else {
        return JsxChildren(cursor: jsx_refuse(cursor, from), children: [], after: from, ok: false)
      }
      children += [.JsxChildElement(parsed)]
      cursor = child.cursor
      pos = child.after
      boundary = child.after
      if child.parent_closed { return JsxChildren(cursor:, children:, after: child.after, ok: true) }
      continue
    }
    if b == 123 {
      let container = jsx_container(cursor, pos, depth + 1, false)
      if !container.ok {
        let marked = jsx_unclosed_tag(container.cursor, text, from, fragment, tag, start, name_start)
        return JsxChildren(cursor: jsx_failure(marked, from), children: [], after: from, ok: false)
      }
      children += [.JsxChildExpression(container.expression)]
      cursor = container.cursor
      pos = container.at
      boundary = container.at
      continue
    }
    var end = pos
    var scanned = cursor
    while end < text.byte_len() {
      let c = text.byte_at(end) ?? -1
      break when c == 123
      if c == 60 {
        if conflict_marker_at(text, end) {
          var added = jsx_add(scanned, end, end + 7, "TS1185", "Merge conflict marker encountered.")
          added = jsx_add(added, boundary, boundary, "TS1005", "'</' expected.")
          return JsxChildren(cursor: added, children: [], after: from, ok: false)
        }
        break
      }
      if c == 62 {
        scanned = jsx_add(scanned, end, end + 1, "TS1382", "Unexpected token. Did you mean `{'>'}` or `&gt;`?")
      } else if c == 125 {
        scanned = jsx_add(scanned, end, end + 1, "TS1381", "Unexpected token. Did you mean `{'}'}` or `&rbrace;`?")
      }
      end += 1
    }
    if end == pos {
      return JsxChildren(cursor: jsx_refuse(scanned, from), children: [], after: from, ok: false)
    }
    children += [.JsxText(text.byte_slice(pos, end - pos))]
    cursor = scanned
    pos = end
  }
}

pure jsx_record_site(state: scanner.Cursor, cursor: scanner.Cursor, opening: JsxOpening, children: Int) -> scanner.Cursor {
  return cursor when !cursor.context.record_sites or !opening.ok or opening.name == ""
  let first = opening.name.byte_at(0) ?? 0
  let dotted = "." in opening.name
  let namespaced = ":" in opening.name
  let capitalized = first >= 65 and first <= 90
  let intrinsic = !dotted and (namespaced or !capitalized)
  var s = cursor
  s.context.jsx_sites = s.context.jsx_sites.push(model.JsxElementSite(
    open: opening.start, name_start: opening.name_start, name_end: opening.name_start + opening.name.byte_len(),
    name: opening.name, intrinsic:, attributes: opening.sites, children:, scopes: state.context.scopes,
  ))
  s
}

pure jsx_node(state: scanner.Cursor, at: Int, depth: Int, parent = "") -> JsxNode {
  if depth >= 48 {
    return JsxNode(cursor: jsx_refuse(state, at), value: null, after: at, ok: false)
  }
  let opening = jsx_opening(state, at, depth)
  if !opening.ok {
    return JsxNode(cursor: jsx_failure(opening.cursor, at), value: null, after: at, ok: false)
  }
  var cursor = opening.cursor
  if state.context.record_sites and opening.name != "" {
    var component = ""
    if "." in opening.name {
      component = opening.name.split(".")[0]
    } else if !(":" in opening.name) {
      let first = opening.name.byte_at(0) ?? -1
      if first >= 65 and first <= 90 { component = opening.name }
    }
    if component != "" and component != "this" {
      cursor.context.value_refs = cursor.context.value_refs.push(model.ValueRefSite(
        span: model.Span(start: opening.name_start, end: opening.name_start + component.byte_len()), name: component,
        scopes: state.context.scopes, nested: current_function_scope(state).len() > 1, param: component in state.context.active_type_params,
      ))
    }
  }
  if opening.self_closing {
    let recorded = jsx_record_site(state, cursor, opening, 0)
    return JsxNode(cursor: recorded, value: .JsxSelfClosing(opening.name, opening.attributes), after: opening.after, ok: true)
  }
  let fragment = opening.name == ""
  let children = jsx_children(cursor, opening.after, depth, opening.name, fragment, opening.start, opening.name_start, parent)
  if !children.ok {
    return JsxNode(cursor: children.cursor, value: null, after: at, ok: false, eof: children.eof)
  }
  var value: model.ValueExpression = .JsxFragment(children.children)
  if !fragment { value = .JsxElement(opening.name, opening.attributes, children.children) }
  let recorded = jsx_record_site(state, children.cursor, opening, children.children.len())
  JsxNode(cursor: recorded, value:, after: children.after, ok: true, parent_closed: children.parent_closed)
}

pure void_annotation(target: model.SignatureType?) -> Bool {
  guard let written = target else { return false }
  if let .NamedType(path, _) = written { return path == ["void"] }
  if let .ParenthesizedType(inner) = written { return void_annotation(inner) }
  false
}

pure note_void_name(state: scanner.Cursor, name: Str) -> scanner.Cursor {
  return state when name == "" or name in state.context.void_names
  var s = state
  s.context.void_names += [name]
  s
}

pure note_void_callable(state: scanner.Cursor, name: Str) -> scanner.Cursor {
  return state when name == "" or name in state.context.void_callables
  var s = state
  s.context.void_callables += [name]
  s
}

pure value_void_callable(value: model.ValueExpression) -> Bool {
  if let .ParenthesizedValue(inner) = value { return value_void_callable(inner) }
  if let .FunctionExpression(f) = value { return void_annotation(f.result) }
  false
}

pure empty_body(body: model.ArrowBody) -> Bool {
  if let .ArrowBlock(contents) = body { return contents.statements.is_empty() }
  false
}

pure void_callable_type(target: model.SignatureType?) -> Bool {
  guard let written = target else { return false }
  if let .FunctionType(_, _, result) = written { return void_annotation(result) }
  if let .ParenthesizedType(inner) = written { return void_callable_type(inner) }
  false
}

pure truthy_void(value: model.ValueExpression, state: scanner.Cursor) -> Bool {
  if let .ParenthesizedValue(inner) = value { return truthy_void(inner, state) }
  if let .ReadName(name) = value { return model.plain_name(name) in state.context.void_names }
  if let .Apply(callee, _) = value {
    if let .ReadName(name) = callee { return model.plain_name(name) == "super" or model.plain_name(name) in state.context.void_callables }
    let path = constants.dotted(callee)
    return true when path != "" and path in state.context.void_callables
  }
  false
}

pure yielded_thenable(value: model.ValueExpression) -> Bool {
  if let .ObjectLiteral(elements, _) = value {
    for element in elements {
      let written = element.name
      var named = written == "then" or written == "\"then\"" or written == "'then'"
      if let computed = element.computed {
        if let .Scalar(.StringLiteral(text)) = computed { named = text == "then" or text == "\"then\"" or text == "'then'" }
      }
      continue unless named
      guard let initializer = element.initializer else { continue }
      if let .FunctionExpression(function) = initializer {
        return true when function.form in [model.MethodForm, model.ExpressionForm, model.ArrowForm]
      }
    }
  }
  false
}

pure returned_value(function: model.FunctionValue) -> model.ValueExpression? {
  var found: model.ValueExpression? = null
  if let .ArrowBlock(block) = function.body {
    for stmt in block.statements {
      if let .ReturnValue(value) = stmt { found = value }
    }
  } else if let .Concise(value) = function.body { found = value }
  guard let initial = found else { return null }
  var value = initial
  while true {
    if let .ParenthesizedValue(inner) = value { value = inner; continue }
    break
  }
  value
}

pure next_returns_thenable(function: model.FunctionValue) -> Bool {
  guard let returned = returned_value(function) else { return false }
  if let .ObjectLiteral(elements, _) = returned {
    for element in elements {
      var named = element.name == "next" or element.name == "\"next\"" or element.name == "'next'"
      if let computed = element.computed {
        if let .Scalar(.StringLiteral(text)) = computed { named = text == "next" or text == "\"next\"" or text == "'next'" }
      }
      continue unless named
      guard let initializer = element.initializer else { continue }
      if let .FunctionExpression(method) = initializer {
        if let value = returned_value(method) { return yielded_thenable(value) }
      }
    }
  }
  false
}

pure thenable_async_iterable(value: model.ValueExpression) -> Bool {
  if let .ObjectLiteral(elements, _) = value {
    for element in elements {
      guard let computed = element.computed else { continue }
      guard let initializer = element.initializer else { continue }
      var symbol = false
      if let .PropertyAccess(receiver, member) = computed {
        symbol = receiver == .ReadName("Symbol") and model.plain_name(member) == "asyncIterator"
      }
      continue unless symbol
      if let .FunctionExpression(method) = initializer { return next_returns_thenable(method) }
    }
  }
  false
}

type BoundKinds = {name: Str, kinds: List[Str], scopes: List[Int]}

pure primitive_kind(target: model.SignatureType) -> Str {
  if let .NamedType(path, arguments) = target {
    return path[0] when path.len() == 1 and arguments.is_empty() and path[0] in ["string", "number", "boolean"]
  }
  ""
}

pure property_type(target: model.SignatureType, key: Str) -> model.SignatureType? {
  if let .ObjectType(members) = target {
    for member in members {
      if let .TypedProperty(name, _, value) = member { return value when name == key }
      if let .RequiredProperty(property) = member {
        if property.name == key and property.target.argument == "" { return .NamedType([property.target.name], []) }
      }
    }
  }
  null
}

pure destructured_kinds(types: List[model.SignatureType], key: Str) -> List[Str]? {
  var kinds = []
  for member in types {
    guard let found = property_type(member, key) else { return null }
    let kind = primitive_kind(found)
    return null when kind == ""
    if kind not in kinds { kinds += [kind] }
  }
  kinds
}

pure destructured_objects(types: List[model.SignatureType], key: Str) -> List[model.SignatureType]? {
  var ok = true
  let found: List[model.SignatureType] = collect {
    for member in types {
      guard let value = property_type(member, key) else { ok = false; break }
      if value is .ObjectType(_) { yield value } else { ok = false; break }
    }
  }
  return null unless ok
  found
}

pure destructured_bindings(pattern: model.Pattern, types: List[model.SignatureType], depth: Int, scopes: List[Int]) -> List[BoundKinds] {
  var result: List[BoundKinds] = []
  return result when depth > 4
  if let .ObjectPattern(properties, _) = pattern {
    for property in properties {
      continue when property.rest or property.computed != null
      if let .NamePattern(name) = property.target {
        if let kinds = destructured_kinds(types, property.key) { result += [BoundKinds(model.plain_name(name), kinds:, scopes:)] }
      } else if let .ObjectPattern(inner, _) = property.target {
        if let nested = destructured_objects(types, property.key) {
          for bound in destructured_bindings(.ObjectPattern(inner, false), nested, depth + 1, scopes) { result += [bound] }
        }
      }
    }
  }
  result
}

pure type_alias_target(statements: List[model.Statement], name: Str) -> model.SignatureType? {
  for stmt in statements {
    if let .TypeAlias(alias) = stmt.kind {
      return alias.target when stmt.name == name and alias.type_parameters.is_empty()
    }
  }
  null
}

pure join_kinds(kinds: List[Str]) -> Str {
  var out = ""
  for kind in kinds { out = if out == "" { kind } else { out + " | " + kind } }
  out
}

pure resolve_satisfies_bindings(state: scanner.Cursor, statements: List[model.Statement]) -> scanner.Cursor {
  return state when state.context.satisfies_sites.is_empty()
  let bindings: List[BoundKinds] = collect {
    for site in state.context.destructured_sites {
      var best = -1
      var target: model.SignatureType? = null
      for entry in state.context.typed_names {
        continue when entry.name != site.source
        continue unless chain_visible(entry.scopes, site.scopes)
        if entry.scopes.len() >= best { best = entry.scopes.len(); target = entry.target }
      }
      guard let annotated = target else { continue }
      var path = []
      var arguments = []
      if let .NamedType(found_path, found_arguments) = annotated { path = found_path; arguments = found_arguments }
      continue unless path.len() == 1 and arguments.is_empty()
      guard let alias = type_alias_target(statements, path[0]) else { continue }
      var types: List[model.SignatureType] = []
      if let .UnionType(members) = alias { types = members }
      if !types.is_empty() {
        for bound in destructured_bindings(site.pattern, types, 0, site.scopes) { yield bound }
      }
    }
  }
  return state when bindings.is_empty()
  var s = state
  for site in s.context.satisfies_sites {
    var word = ""
    if let .NamedType(path, arguments) = site.target {
      if path.len() == 1 and arguments.is_empty() and path[0] in ["string", "number", "boolean"] { word = path[0] }
    }
    continue when word == ""
    var best = -1
    var kinds = []
    for binding in bindings {
      continue when binding.name != site.name
      continue unless chain_visible(binding.scopes, site.scopes)
      if binding.scopes.len() >= best { best = binding.scopes.len(); kinds = binding.kinds }
    }
    continue when kinds.is_empty()
    var shadowed = false
    for binding in s.context.bindings {
      continue when binding.name != site.name
      continue unless chain_visible(binding.scopes, site.scopes)
      if binding.scopes.len() > best { best = binding.scopes.len(); shadowed = true }
    }
    continue when shadowed
    var bad = false
    for kind in kinds { if kind != word { bad = true } }
    if bad { s = postpone(s, site.span.start, site.span.end, "TS1360", f"Type '{join_kinds(kinds)}' does not satisfy the expected type '{word}'.") }
  }
  s
}

pure yield_star_thenable_names(statements: List[model.Statement]) -> List[Str] {
  collect {
    for stmt in statements {
      if let .ModuleStatement(_, .Declaration(_, declarators)) = stmt.kind {
        for declarator in declarators {
          if let .NamePattern(name) = declarator.target {
            if let initializer = declarator.initializer {
              yield model.plain_name(name) when thenable_async_iterable(initializer)
            }
          }
        }
      }
    }
  }
}

pure resolve_yield_star_thenables(state: scanner.Cursor, statements: List[model.Statement]) -> scanner.Cursor {
  return state when state.context.yield_star_sites.is_empty()
  let thenable_names = yield_star_thenable_names(statements)
  return state when thenable_names.is_empty()
  var s = state
  for site in s.context.yield_star_sites {
    var best = -1
    var hit = false
    for name in thenable_names {
      if name == site.name { best = 1; hit = true }
    }
    for binding in s.context.bindings {
      continue when binding.name != site.name
      continue unless chain_visible(binding.scopes, site.scopes)
      if binding.scopes.len() > best { best = binding.scopes.len(); hit = false }
    }
    if hit { s = postpone(s, site.span.start, site.span.end, "TS1320", "Type of 'await' operand must either be a valid promise or must not contain a callable 'then' member.") }
  }
  s
}

pure const_assertion_entity(value: model.ValueExpression, parens: Bool) -> List[Str]? {
  if let .ParenthesizedValue(inner) = value {
    return const_assertion_entity(inner, parens) when parens
    return null
  }
  if let .ReadName(name) = value { return [model.plain_name(name)] }
  if let .PropertyAccess(inner, member) = value {
    guard let base = const_assertion_entity(inner, false) else { return null }
    return [@base, model.plain_name(member)]
  }
  if let .OptionalAccess(inner, member) = value {
    guard let base = const_assertion_entity(inner, false) else { return null }
    return [@base, model.plain_name(member)]
  }
  null
}

pure entity_const_assertion(value: model.ValueExpression, state: scanner.Cursor) -> Str {
  var receiver = value
  if let .PropertyAccess(inner, _) = value { receiver = inner } else if let .OptionalAccess(inner, _) = value { receiver = inner } else if let .Indexed(inner, _) = value { receiver = inner } else { return "TS1355" }
  guard let path = const_assertion_entity(receiver, true) else { return "TS1355" }
  let full = path.join(".")
  let last = path[-1]
  return "" when full in state.context.enum_names or last in state.context.enum_names
  return "TS1355" when path[0] in state.context.value_names
  ""
}

pure satisfies_literal_kind(value: model.ValueExpression) -> Str {
  var inner = value
  while true {
    if let .ParenthesizedValue(wrapped) = inner { inner = wrapped; continue }
    break
  }
  if let .Unary(operator, operand) = inner {
    if operator == .Plus or operator == .Minus {
      if let .Scalar(.NumberLiteral(raw)) = operand {
        return if raw.lower().ends_with("n") { "bigint" } else { "number" }
      }
    }
    return ""
  }
  if let .Scalar(literal) = inner {
    if let .NumberLiteral(raw) = literal { return if raw.lower().ends_with("n") { "bigint" } else { "number" } }
    return "string" when literal is .StringLiteral(_)
    return "boolean" when literal is .BooleanLiteral(_)
    return "null" when literal == .NullLiteral
  }
  if let .TemplateValue(_, spans) = inner { return "string" when spans.is_empty() }
  ""
}

pure satisfies_annotation_fit(target: model.SignatureType, kind: Str) -> Bool {
  if let .ParenthesizedType(inner) = target { return satisfies_annotation_fit(inner, kind) }
  if let .NamedType(path, arguments) = target {
    if path.len() == 1 and arguments.is_empty() {
      let word = path[0]
      return true when word == "any" or word == "unknown"
      return true when word == kind
      return false when word in satisfies_primitive_types
    }
    return true
  }
  if target is .FunctionType(_, _, _) or target is .ConstructorType(_, _, _, _) or target is .ArrayType(_) or target is .TupleType(_) { return false }
  if let .LiteralTypeNode(literal) = target {
    if let .NumberLiteral(raw) = literal { return (if raw.lower().ends_with("n") { "bigint" } else { "number" }) == kind }
    return kind == "string" when literal is .StringLiteral(_)
    return kind == "boolean" when literal is .BooleanLiteral(_)
    return kind == "null" when literal == .NullLiteral
    return true
  }
  true
}

pure const_assertion_error(value: model.ValueExpression, state: scanner.Cursor) -> Str {
  if let .ParenthesizedValue(inner) = value { return const_assertion_error(inner, state) }
  if let .Scalar(.StringLiteral(_)) = value { return "" }
  if let .Scalar(.NumberLiteral(_)) = value { return "" }
  if let .Scalar(.BooleanLiteral(_)) = value { return "" }
  if let .TemplateValue(_, _) = value { return "" }
  if let .ArrayLiteral(_, _) = value { return "" }
  if let .ObjectLiteral(_, _) = value { return "" }
  if let .Unary(operator, inner) = value {
    if let .Scalar(.NumberLiteral(raw)) = inner {
      let bigint = raw.lower().ends_with("n")
      return "" when operator == .Plus and !bigint
      return "" when operator == .Minus
    }
    return "TS1355"
  }
  if value is .PropertyAccess(_, _) or value is .OptionalAccess(_, _) or value is .Indexed(_, _) {
    return entity_const_assertion(value, state)
  }
  "TS1355"
}

pure awaited_identifier(value: model.ValueExpression) -> Str {
  if let .ReadName(name) = value { return model.plain_name(name) }
  if let .ParenthesizedValue(inner) = value { return awaited_identifier(inner) }
  ""
}

pure push_scope(state: scanner.Cursor) -> scanner.Cursor {
  var s = state
  s.context.scopes = [@s.context.scopes, s.context.next_scope]
  s.context.next_scope += 1
  s
}

pure chain_visible(declared: List[Int], site: List[Int]) -> Bool {
  return false when declared.len() > site.len()
  for index in range(declared.len()) { return false when declared[index] != site[index] }
  true
}

pure note_binding(state: scanner.Cursor, name: Str) -> scanner.Cursor {
  return state when name == ""
  var s = state
  s.context.bindings += [scanner.ScopedBinding(name:, scopes: s.context.scopes)]
  s
}

pure current_function_scope(state: scanner.Cursor) -> List[Int] {
  return [0] when state.context.function_scope.is_empty()
  state.context.function_scope
}

pure note_var_binding(state: scanner.Cursor, name: Str) -> scanner.Cursor {
  return state when name == ""
  var s = state
  s.context.bindings += [scanner.ScopedBinding(name:, scopes: current_function_scope(s))]
  s
}

pure note_immutable(state: scanner.Cursor, name: Str, kind: Str, scopes: List[Int], annotation: model.SignatureType? = null, initializer: model.ValueExpression? = null) -> scanner.Cursor {
  return state when name == "" or !state.context.record_sites
  var s = state
  s.context.immutable_decls = s.context.immutable_decls.push(model.ImmutableDeclaration(name:, kind:, scopes:, annotation:, initializer:))
  s
}

pure note_declared_site(state: scanner.Cursor, name: Str, span: model.Span, kind: Str, scopes: List[Int]) -> scanner.Cursor {
  return state when name == "" or !state.context.record_sites
  var s = state
  s.context.value_decls = s.context.value_decls.push(model.ValueDeclSite(span:, name:, scopes:, kind:))
  s
}

pure note_type_decl(state: scanner.Cursor, name: Str, span: model.Span, kind: Str) -> scanner.Cursor {
  return state when name == "" or !state.context.record_sites
  var s = state
  s.context.type_decls = s.context.type_decls.push(model.TypeDeclSite(span:, name:, kind:, scopes: s.context.scopes))
  s
}

pure numeric_annotation(text: Str) -> Bool {
  return false when text == ""
  var index = 0
  if (text.byte_at(0) ?? -1) == 45 { index = 1 }
  return false when index >= text.byte_len()
  var digits = 0
  while index < text.byte_len() {
    let byte = text.byte_at(index) ?? -1
    if byte >= 48 and byte <= 57 { digits += 1 } else { return false }
    index += 1
  }
  digits > 0
}

pure reference_annotation(name: Str) -> model.SignatureType {
  return .NamedType([name], []) when name in ["number", "string", "boolean", "any", "unknown", "void", "never", "null", "undefined", "object", "symbol", "bigint"]
  return .LiteralTypeNode(.BooleanLiteral(true)) when name == "true"
  return .LiteralTypeNode(.BooleanLiteral(false)) when name == "false"
  return .LiteralTypeNode(.StringLiteral(name)) when name.starts_with("\"") or name.starts_with("'")
  return .LiteralTypeNode(.NumberLiteral(name)) when numeric_annotation(name)
  (.NamedType([name], []))
}

pure narrow_annotation(targets: List[model.TypeRef]) -> model.SignatureType? {
  return null when targets.is_empty()
  for ref in targets { return null when ref.argument != "" }
  let parts = collect { for ref in targets { yield reference_annotation(ref.name) } }
  return parts[0] when parts.len() == 1
  (.UnionType(parts))
}

pure array_element_type(target: model.SignatureType) -> model.SignatureType? {
  if let .ReadonlyType(inner) = target { return array_element_type(inner) }
  if let .ArrayType(item) = target { return item }
  if let .NamedType(path, args) = target {
    if path.len() == 1 and args.len() == 1 and (path[0] == "Array" or path[0] == "ReadonlyArray") { return args[0] }
  }
  null
}

pure tuple_elements_of(target: model.SignatureType) -> List[model.TupleElement]? {
  if let .ReadonlyType(inner) = target { return tuple_elements_of(inner) }
  if let .TupleType(elements) = target { return elements }
  null
}

pure typed_member_type(members: model.TypeMembers, name: Str) -> model.SignatureType? {
  for member in members {
    if let .TypedProperty(field, _, target) = member { return target when field == name }
    if let .RequiredProperty(property) = member {
      return type_ref_signature(property.target) when property.name == name
    }
    if let .OptionalProperty(property) = member {
      if property.name == name { return .UnionType([type_ref_signature(property.target), .NamedType(["undefined"], [])]) }
    }
  }
  null
}

# The bound names a destructuring pattern introduces, each with the type its annotation gives the
# element or property it reads: array patterns take the element type (or the tuple position type),
# rest elements take the array type (or the remaining tuple), and object patterns take the member
# type of an object annotation.
pure pattern_bound_types(pattern: model.Pattern, target: model.SignatureType, scopes: List[Int], out: List[scanner.TypedName], depth: Int) -> List[scanner.TypedName] {
  return out when depth > 8
  if let .ParenthesizedType(inner) = target { return pattern_bound_types(pattern, inner, scopes, out, depth + 1) }
  if let .NamePattern(name) = pattern {
    let name = model.plain_name(name)
    return out when name == "" or name == "this"
    return [@out, scanner.TypedName(name:, target:, scopes:)]
  }
  if let .ArrayPattern(elements, _) = pattern {
    var current = out
    let item_type = array_element_type(target)
    let items = tuple_elements_of(target)
    for index in range(elements.len()) {
      let element = elements[index]
      guard let sub = element.target else { continue }
      if element.rest {
        if let item = item_type { current = pattern_bound_types(sub, .ArrayType(item), scopes, current, depth + 1); continue }
        if let tuple = items {
          if index < tuple.len() { current = pattern_bound_types(sub, .TupleType(tuple[index..tuple.len()]), scopes, current, depth + 1) }
        }
        continue
      }
      if let item = item_type { current = pattern_bound_types(sub, item, scopes, current, depth + 1); continue }
      if let tuple = items {
        if index < tuple.len() { current = pattern_bound_types(sub, tuple[index].target, scopes, current, depth + 1) }
      }
    }
    return current
  }
  if let .ObjectPattern(properties, _) = pattern {
    var current = out
    if let .ObjectType(members) = target {
      for property in properties {
        continue when property.rest or property.computed != null
        var key = property.key
        if key.starts_with("\"") or key.starts_with("'") {
          if key.byte_len() >= 2 { key = key.byte_slice(1, key.byte_len() - 2) }
        }
        if let found = typed_member_type(members, key) { current = pattern_bound_types(property.target, found, scopes, current, depth + 1) }
      }
    }
    return current
  }
  out
}

pure note_pattern_typed_names(state: scanner.Cursor, pattern: model.Pattern, target: model.SignatureType) -> scanner.Cursor {
  let scopes = state.context.scopes
  let found = pattern_bound_types(pattern, target, scopes, [], 0)
  return state when found.is_empty()
  var s = state
  for entry in found { s.context.typed_names += [entry] }
  s
}

pure literal_scalar_type(value: model.ValueExpression) -> model.SignatureType? {
  if let .ParenthesizedValue(inner) = value { return literal_scalar_type(inner) }
  if let .Scalar(literal) = value {
    return .NamedType(["string"], []) when literal is .StringLiteral(_)
    return .NamedType(["number"], []) when literal is .NumberLiteral(_)
    return .NamedType(["boolean"], []) when literal is .BooleanLiteral(_)
  }
  if let .Negate(inner) = value {
    if let .Scalar(literal) = inner { return .NamedType(["number"], []) when literal is .NumberLiteral(_) }
  }
  null
}

# The object type a plain object literal spells: named properties whose initializers are scalar literals or nested plain object literals.
pure literal_object_shape(value: model.ValueExpression) -> model.SignatureType? {
  if let .ParenthesizedValue(inner) = value { return literal_object_shape(inner) }
  guard value is .ObjectLiteral(_, _) else { return null }
  let elements = if let .ObjectLiteral(found, _) = value { found } else { [] }
  let members: List[model.InterfaceMember] = collect {
    for element in elements {
      continue when element.computed != null
      let name = element.name
      return null when name == "" or name.starts_with("\"") or name.starts_with("'")
      guard let initializer = element.initializer else { return null }
      if let scalar = literal_scalar_type(initializer) { yield .TypedProperty(name, false, scalar); continue }
      guard let nested = literal_object_shape(initializer) else { return null }
      yield .TypedProperty(name, false, nested)
    }
  }
  let shape: model.SignatureType = .ObjectType(members)
  shape
}

pure record_literal_pattern(state: scanner.Cursor, pattern: model.Pattern, annotation: model.SignatureType?, initializer: model.ValueExpression?) -> scanner.Cursor {
  return state when !state.context.record_sites or annotation != null
  return state when pattern is .NamePattern(_)
  guard let given = initializer else { return state }
  guard let shape = literal_object_shape(given) else { return state }
  var s = state
  s.context.literal_patterns += [model.LiteralPatternSite(pattern:, shape:)]
  s
}

pure record_for_each_literal_pattern(state: scanner.Cursor, target: model.ForEachTarget, source: model.ValueExpression) -> scanner.Cursor {
  return state when !state.context.record_sites
  if let .Declared(_, declarators) = target {
    if declarators.len() == 1 {
      let declarator = declarators[0]
      if declarator.annotation == null and !(declarator.target is .NamePattern(_)) {
        if let .ArrayLiteral(elements, _) = source {
          if !elements.is_empty() {
            if let shape = literal_object_shape(elements[0]) {
              var same = true
              for element in elements { if literal_object_shape(element) != shape { same = false } }
              if same {
                var s = state
                s.context.literal_patterns += [model.LiteralPatternSite(pattern: declarator.target, shape:)]
                return s
              }
            }
          }
        }
      }
    }
  }
  state
}

pure note_member_access(state: scanner.Cursor, from_super: Bool, member: Str, span: model.Span) -> scanner.Cursor {
  return state when !state.context.record_sites or state.context.class_owner < 0 or member == ""
  let kind = state.context.super_kind
  let in_class = kind in [super_base_member, super_derived_member, super_base_constructor, super_derived_constructor, super_null_constructor]
  return state unless in_class
  var s = state
  s.context.member_accesses = s.context.member_accesses.push(model.MemberAccessSite(span:, owner: s.context.class_owner, static: s.context.member_static, from_super:, member:))
  s
}

pure note_assign(state: scanner.Cursor, name: Str, span: model.Span) -> scanner.Cursor {
  return state when name == "" or !state.context.record_sites
  var s = state
  s.context.assign_sites = s.context.assign_sites.push(model.AssignSite(span:, name:, scopes: s.context.scopes, nested: current_function_scope(s).len() > 1))
  s
}

pure note_var_typed_name(state: scanner.Cursor, name: Str, target: model.SignatureType) -> scanner.Cursor {
  return state when name == "" or name == "this"
  var s = state
  s.context.typed_names += [scanner.TypedName(name:, target:, scopes: current_function_scope(s))]
  if target is .FunctionType(_, _, _) or target is .ConstructorType(_, _, _, _) {
    s.context.callables += [scanner.ScopedBinding(name:, scopes: current_function_scope(s))]
  }
  s
}

pure note_typed_name(state: scanner.Cursor, name: Str, target: model.SignatureType) -> scanner.Cursor {
  return state when name == "" or name == "this"
  var s = state
  s.context.typed_names += [scanner.TypedName(name:, target:, scopes: s.context.scopes)]
  if target is .FunctionType(_, _, _) or target is .ConstructorType(_, _, _, _) {
    s.context.callables += [scanner.ScopedBinding(name:, scopes: s.context.scopes)]
  }
  s
}

pure note_parameter_name(state: scanner.Cursor, name: Str, target: model.SignatureType) -> scanner.Cursor {
  return state when name == "" or name == "this"
  var s = state
  s.context.typed_names += [scanner.TypedName(name:, target:, scopes: s.context.scopes)]
  if target is .FunctionType(_, _, _) or target is .ConstructorType(_, _, _, _) {
    s.context.callables += [scanner.ScopedBinding(name:, scopes: s.context.scopes)]
  }
  s
}

pure type_ref_signature(ref: model.TypeRef) -> model.SignatureType {
  var target: model.SignatureType = .NamedType([ref.name], [])
  if ref.argument != "" { target = .NamedType([ref.name], [.NamedType([ref.argument], [])]) }
  target
}

pure note_typed_refs(state: scanner.Cursor, name: Str, targets: List[model.TypeRef]) -> scanner.Cursor {
  return state when name == "" or targets.is_empty()
  let members: List[model.SignatureType] = [type_ref_signature(ref) for ref in targets]
  let target: model.SignatureType = if members.len() == 1 { members[0] } else { .UnionType(members) }
  note_typed_name(state, name, target)
}

pure unescaped_line_break(text: Str) -> Bool {
  var i = 0
  while i < text.byte_len() {
    let b = text.byte_at(i) ?? -1
    return true when b == 10 or b == 13
    i += 1
    if b == 92 and i < text.byte_len() {
      let next = text.byte_at(i) ?? -1
      i += 1
      if next == 13 and i < text.byte_len() and (text.byte_at(i) ?? -1) == 10 { i += 1 }
    }
  }
  false
}

pure update_operand_rejected(state: scanner.Cursor) -> Bool {
  return false unless state.diagnostics.is_empty()
  return false unless state.kind == .Word or state.kind == .Punctuation
  if state.kind == .Punctuation { return state.text in ["+", "-", "!", "~"] and operator_text(state) in ["++", "--", "!", "~", "+", "-"] }
  return true when state.text in ["delete", "typeof", "void"]
  return true when state.text == "await" and state.context.async_context not in [await_none, await_script]
  state.text == "yield" and state.context.yield_context != yield_none
}

pure await_arrow_recovery(state: scanner.Cursor) -> Bool {
  return false when state.diagnostics.is_empty()
  let first = state.diagnostics[0]
  if first.category != .Unsupported or first.span.start + 1 >= state.source.text.byte_len() { return false }
  state.source.text.byte_at(first.span.start) == 61 and state.source.text.byte_at(first.span.start + 1) == 62
}

pure await_arrow_error(state: scanner.Cursor) -> scanner.Cursor {
  return state when state.diagnostics.is_empty()
  let first = state.diagnostics[0]
  var s = state
  s.diagnostics = [model.Diagnostic(category: .Syntax, code: "TS1109", message: "Expression expected.", file: first.file, span: first.span)] + state.diagnostics[1..]
  s
}

pure expression(state: scanner.Cursor, minimum = 0, depth = 0, annotated = true, callee = false, expected = false) -> ParsedValue {
  return ParsedValue(reject(state, false), .ReadName(state.text)) when depth >= 48 or !state.diagnostics.is_empty()
  var s = state
  var value = model.ReadName(written_word(s))
  var arrow_done = false
  var updated = false
  if s.text == "typeof" or (s.text == "!" and operator_text(s) == "!") {
    let bang = s
    let written = scanner.scan(bang)
    let operand = expression(written, minimum: unary_precedence, depth: depth + 1)
    value = if bang.text == "!" { .Negate(operand.value) } else { .TypeOfValue(operand.value) }
    s = operand.cursor
    if bang.text == "!" and truthy_void(operand.value, s) {
      s = postpone(s, written.start, operand.cursor.previous_end, "TS1345", "An expression of type 'void' cannot be tested for truthiness.")
    }
  } else if s.kind == .Word and s.text == "await" and await_follows(s) {
    let keyword = s
    let after = scanner.scan(s)
    if after.kind == .End or after.text in [")", "]", "}", ",", ";", ":"] {
      s = fail_token(after, "TS1109", "Expression expected.")
    } else {
      let mark = s.deferred.len()
      let operand = expression(expect(s, "await"), minimum: unary_precedence, depth: depth + 1)
      value = .AwaitValue(operand.value)
      s = operand.cursor
      s.context.module_await = true when keyword.context.async_context in [await_module, await_script]
      let awaited_name = awaited_identifier(operand.value)
      if awaited_name != "" and s.diagnostics.is_empty() { s.context.await_names += [scanner.AwaitTarget(span: model.Span(start: keyword.start, end: keyword.end), name: awaited_name, scopes: s.context.scopes, narrowed: awaited_name in s.context.narrowed)] }
      if keyword.context.async_context == await_static {
        s = postpone_at(s, mark, keyword.start, keyword.end, "TS18037", "'await' expression cannot be used inside a class static block.")
      } else if keyword.context.async_context == await_none {
        s = postpone_at(s, mark, keyword.start, keyword.end, "TS1308", "'await' expressions are only allowed within async functions and at the top levels of modules.")
      } else if keyword.context.async_context == await_parameters {
        s = postpone_at(s, mark, keyword.start, keyword.end, "TS2524", "'await' expressions cannot be used in a parameter initializer.")
      } else if keyword.context.async_context == await_script {
        s = postpone_at(s, mark, keyword.start, keyword.end, "TS1375", "'await' expressions are only allowed at the top level of a file when that file is a module, but this file has no imports or exports. Consider adding an empty 'export {}' to make this file a module.")
      }
    }
  } else if (s.text == "+" and spelled(s, "++")) or (s.text == "-" and spelled(s, "--")) {
    let operator = if s.text == "+" { model.Increment } else { model.Decrement }
    let after = skip(s, 2)
    if update_operand_rejected(after) { return ParsedValue(fail_token(after, "TS1109", "Expression expected."), .ReadName(after.text)) }
    let operand = expression(after, minimum: unary_precedence, depth: depth + 1)
    value = .PrefixUpdate(operator, operand.value)
    s = written_name(operand.cursor, operand.value, after.start)
    if let .ReadName(name) = operand.value { s = note_assign(s, model.plain_name(name), model.Span(start: after.start, end: after.end)) }
    if operand.value is .Update(_, _) {
      var postfix = s
      postfix.start = s.previous_end - 2
      postfix.end = s.previous_end
      s = fail_span(postfix, postfix.start, postfix.end, "TS1005", "';' expected.")
    } else if optional_reference(operand.value) {
      s = postpone(s, after.start, s.previous_end, "TS2777", "The operand of an increment or decrement operator may not be an optional property access.")
    } else if never_numeric(operand.value) {
      s = postpone(s, after.start, s.previous_end, "TS2356", "An arithmetic operand must be of type 'any', 'number', 'bigint' or an enum type.")
    } else if !operand_reference(operand.value) {
      s = postpone(s, after.start, s.previous_end, "TS2357", "The operand of an increment or decrement operator must be a variable or a property access.")
    }
  } else if s.text == "+" or s.text == "-" or s.text == "~" or (s.text == "void" and s.kind == .Word) {
    let operator = match s.text {
      "+" => model.Plus
      "-" => model.Minus
      "~" => model.BitwiseNot
      else => model.VoidOperator
    }
    let operand = expression(expect(s, s.text), minimum: unary_precedence, depth: depth + 1)
    value = .Unary(operator, operand.value)
    s = operand.cursor
  } else if s.text == "delete" {
    let after = expect(s, "delete")
    let operand = expression(after, minimum: unary_precedence, depth: depth + 1)
    value = .DeleteValue(operand.value)
    let target = expect(s, "delete")
    s = operand.cursor
    if s.context.record_sites and s.diagnostics.is_empty() {
      let span = model.Span(start: after.start, end: operand.cursor.previous_end)
      if let .PropertyAccess(base, name) = operand.value {
        s.context.delete_sites = s.context.delete_sites.push(model.DeleteSite(span:, base:, property: name, scopes: s.context.scopes))
      } else if let .Indexed(base, key) = operand.value {
        if let .Scalar(.StringLiteral(raw)) = key {
          s.context.delete_sites = s.context.delete_sites.push(model.DeleteSite(span:, base:, property: constants.decoded_string(raw) ?? raw, scopes: s.context.scopes))
        }
      }
    }
    if deletes_private(operand.value) {
      s = postpone(s, target.start, s.previous_end, "TS18011", "The operand of a 'delete' operator cannot be a private identifier.")
    } else if operand.value is .ReadName(_) {
      s = postpone(s, target.start, s.previous_end, "TS1102", "'delete' cannot be called on an identifier in strict mode.")
    } else if !property_reference(operand.value) {
      let inner = unwrapped(s.source.text, target.start, s.previous_end)
      s = postpone(s, inner.start, inner.end, "TS2703", "The operand of a 'delete' operator must be a property reference.")
    }
  } else if s.text == "new" and scanner.scan(s).text == "." {
    let meta = s.start
    s = expect(expect(s, "new"), ".")
    if s.context.function_depth > 0 and s.kind == .Word and s.text != "target" {
      let property = s
      s = scanner.scan(s)
      s = postpone(s, property.start, property.end, "TS17012", f"'{property.text}' is not a valid meta-property for keyword 'new'. Did you mean 'target'?")
      value = .InvalidNewMeta(property.text)
    } else {
      s = expect(s, "target")
      value = .NewTarget
      if s.context.function_depth == 0 {
        s = postpone(s, meta, s.previous_end, "TS17013", "Meta-property 'new.target' is only allowed in the body of a function declaration, function expression, or constructor.")
      }
    }
  } else if s.text == "new" {
    s = expect(s, "new")
    if s.kind == .Word and s.text == "import" { s = fail_token(s, "TS1109", "Expression expected.") }
    if s.text in ["+", "-", "~", "!", "typeof", "void", "delete", "++", "--"] or (s.text == "<" and operator_text(s).starts_with("<")) { s = fail_token(s, "TS1109", "Expression expected.") }
    if s.text in ["await", "yield"] { s = reject(s, false) }
    let head = s
    let target = expression(s, minimum: unary_precedence, depth: depth + 1, callee: true)
    let target_end = target.cursor.previous_end
    s = target.cursor
    var construct_type_arguments: List[model.CallTypeArgument] = []
    if s.text == "<" and operator_text(s) == "<" {
      let attempt = type_arguments_expression(s, depth + 1)
      if attempt.status != type_arguments_none { s = attempt.cursor }
      if attempt.status == type_arguments_found {
        construct_type_arguments = attempt.arguments
        if s.text == "." and !ellipsis_ahead(s) {
          s = postpone(s, attempt.open, attempt.close, "TS1477", "An instantiation expression cannot be followed by a property access.")
        }
      }
    }
    if s.text == "?" and operator_text(s) == "?." { s = fail_span(s, s.start, s.start + 2, "TS1209", f"Invalid optional chain from new expression. Did you mean to call '{s.source.text.byte_slice(head.start, target_end - head.start)}()'?") }
    var items: List[model.ValueExpression]? = null
    if s.text == "(" {
      let open = s.start
      let inputs = argument_list(s, depth + 1)
      items = inputs.items
      s = inputs.cursor
      let site = model.CallSite(start: open, end: s.previous_end, arguments: inputs.spans, type_arguments: construct_type_arguments)
      if s.context.function_depth == 0 { s.context.calls += [site] } else { s.context.body_calls += [site] }
      if s.context.record_sites and s.context.module_checks and s.diagnostics.is_empty() and inputs.cursor.diagnostics.is_empty() {
        s.context.call_checks += [model.CallCheckSite(callee: target.value, argument_spans: inputs.spans, arguments: inputs.items, type_arguments: construct_type_arguments, scopes: s.context.scopes, construct: true)]
      }
    }
    value = .Construct(target.value, items)
  } else if s.kind in [scanner.TemplateHead, scanner.NoSubstitutionTemplate] {
    let template = template_value(s, depth)
    value = .TemplateValue(template.head, template.spans)
    s = template.cursor
  } else if s.text == "{" {
    s = expect(s, "{")
    let {newline: multiline, context: {brace_lists: outer_braces, ..}, ..} = s
    s.context.brace_lists += 1
    var spread_last = false
    var used_keys: Map[KeyUse] = {}
    var opaque_key = false
    var elements: List[model.ObjectElement] = []
      while s.diagnostics.is_empty() and s.text != "}" {
        if s.text == "," {
          s = fail_token(s, "TS1136", "Property assignment expected.")
          break
        }
        spread_last = s.text == "."
        if spread_last {
          let spread = spread_operand(s, depth, "TS1003", "Identifier expected.")
          elements += [model.ObjectElement(name: "", initializer: spread.value)]
          s = spread.cursor
          break when s.text != ","
          s = expect(s, ",")
          continue
        }
        while object_modifier_ahead(s) {
          let modifier = s
          s = postpone(expect(s, s.text), modifier.start, modifier.end, "TS1042", f"'{modifier.text}' modifier cannot be used here.")
        }
        let asynchronous = async_method_follows(s)
        let async_token = s
        if asynchronous { s = expect(s, "async") }
        while asynchronous and object_modifier_ahead(s) {
          let modifier = s
          s = postpone(expect(s, s.text), modifier.start, modifier.end, "TS1029", f"'{modifier.text}' modifier must precede 'async' modifier.")
        }
        var accessor_form = model.MethodForm
        if object_accessor_ahead(s) {
          if asynchronous { s = postpone(s, async_token.start, async_token.end, "TS1042", "'async' modifier cannot be used here.") }
          accessor_form = if s.text == "get" { .GetterForm } else { .SetterForm }
          s = expect(s, s.text)
        }
        let accessing = accessor_form != .MethodForm
        let generator = s.text == "*" and !accessing
        if generator { s = expect(s, "*") }
        let key_token = s
        var key = s.text
        var computed: model.ValueExpression? = null
        var literal = false
        var written_key = ""
        var private_key = false
        if key == "[" {
          let {context: {super_key_call: outer_call_key, super_key_property: outer_property_key, ..}, ..} = s
          var opening = expect(s, "[")
          opening.context.super_key_call = true
          opening.context.super_key_property = true
          let inner = sequence(opening, depth + 1)
          if inner.value is .Sequence(_, _) {
            let first = scanner.scan(key_token)
            s = postpone(inner.cursor, first.start, first.end, "TS1171", "A comma expression is not allowed in a computed property name.")
          } else {
            s = inner.cursor
          }
          s.context.super_key_call = outer_call_key
          s.context.super_key_property = outer_property_key
          s = expect_token(s, "]")
          computed = inner.value
          key = ""
        } else if s.text == "#" {
          let hash = s
          let named = private_name(s)
          if !named.diagnostics.is_empty() { s = reject(hash, false); break }
          private_key = true
          key = "#" + named.text
          written_key = private_written(named)
          s = scanner.scan(named)
          s = postpone(s, hash.start, named.end, "TS18016", "Private identifiers are not allowed outside class bodies.")
        } else if s.kind in [scanner.Quoted, scanner.Integer, scanner.Numeric] {
          literal = true
          s = scanner.scan(s)
        } else if s.kind == .Word {
          if s.end - s.start != s.text.byte_len() { written_key = s.source.text.byte_slice(s.start, s.end - s.start) }
          s = scanner.scan(s)
          if s.text not in [":", "(", "<", "?", "!"] { s = if identifier(key_token.text) { reserved_use(s, key_token) } else { fail_token(s, "TS1005", "':' expected.") } }
        } else {
          s = if generator { fail_token(s, "TS1003", "Identifier expected.") } else { fail_token(s, "TS1136", "Property assignment expected.") }
        }
        break unless s.diagnostics.is_empty()
        let known = if private_key { ObjectKeyName("=" + key, false) } else { object_key_name(key_token, computed != null) }
        if known.opaque {
          if opaque_key or !used_keys.is_empty() { s = reject(s, false); break }
          opaque_key = true
        } else if opaque_key and known.name != "" {
          s = reject(s, false)
          break
        }
        if s.text == "?" {
          s = postpone(s, s.start, s.end, "TS1162", "An object member cannot be declared optional.")
          s = scanner.scan(s)
          if s.text not in [":", "(", "<", ",", "}"] { s = reject(s, false); break }
        }
        if s.text == "!" and s.source.text.byte_at(s.end) != 61 {
          s = postpone(s, s.start, s.end, "TS1255", "A definite assignment assertion '!' is not permitted in this context.")
          s = scanner.scan(s)
          if s.text not in [":", "(", "<", ",", "}"] { s = reject(s, false); break }
        }
        if generator and s.text not in ["(", "<"] { s = fail_token(s, "TS1005", "'(' expected."); break }
        if asynchronous and s.text not in ["(", "<"] {
          s = postpone(s, async_token.start, async_token.end, "TS1042", "'async' modifier cannot be used here.")
        }
        if accessing {
          guard s.text in ["(", "<"] else { s = reject(s, false); break }
          let kind = if accessor_form == .GetterForm { "get" } else { "set" }
          if known.name in used_keys {
            let earlier = used_keys[known.name]
            s = repeated_key(s, earlier, kind, key_token)
            if earlier.kind != kind and earlier.kind in ["get", "set"] { used_keys[known.name] = KeyUse("accessor", start: earlier.start, end: earlier.end) }
          } else if known.name != "" {
            used_keys[known.name] = KeyUse(kind, start: key_token.start, end: key_token.end)
          }
          let opening = s
          let accessor = function_value(s, .MethodForm, key, depth + 1, super_kind: super_object_member, bodiless: true)
          let shaped = accessor.value
          s = accessor.cursor
          s = if accessor.bodiless { postpone(s, s.previous_end - 1, s.previous_end, "TS1005", "'{' expected.") } else { accessor_grammar(s, key_token, first_parameter(opening), shaped, accessor_form == .GetterForm) }
          if s.context.record_sites and accessor_form == .GetterForm and !accessor.bodiless and !throwing_body(shaped.body) {
            s.context.accessor_sites += [model.AccessorSite(span: model.Span(start: key_token.start, end: key_token.end), body_start: accessor.body_start)]
          }
          elements += [model.ObjectElement(name: key, initializer: .FunctionExpression(model.FunctionValue(form: accessor_form, asynchronous: false, name: shaped.name, type_parameters: shaped.type_parameters, parameters: shaped.parameters, result: shaped.result, body: shaped.body)), computed:, at: key_token.start, written: written_key)]
        } else if s.text in ["(", "<"] {
          if known.name in used_keys {
            let earlier = used_keys[known.name]
            s = repeated_key(s, earlier, "method", key_token)
          } else if known.name != "" {
            used_keys[known.name] = KeyUse("method", start: key_token.start, end: key_token.end)
          }
          let method = function_value(s, .MethodForm, key, depth + 1, super_kind: super_object_member, bodiless: true, asynchronous:, generator:)
          s = method.cursor
          if method.bodiless {
            if s.diagnostics.is_empty() and s.text == ";" {
              s = postpone(s, s.start, s.end, "TS1005", "'{' expected.")
              s = scanner.scan(s)
              if s.text == "," { s = expect(s, ",") }
              continue
            }
            if s.text == "," {
              let empty = model.FunctionValue(form: .MethodForm, asynchronous:, name: key, type_parameters: method.value.type_parameters, parameters: method.value.parameters, result: method.value.result, body: .ArrowBlock(model.inline([])), generator:)
              s = postpone(s, s.start, s.end, "TS1005", "'{' expected.")
              elements += [model.ObjectElement(name: key, initializer: .FunctionExpression(empty), computed:, at: key_token.start, written: written_key)]
              s = expect(s, ",")
              continue
            }
            s = postpone(s, s.previous_end - 1, s.previous_end, "TS1005", "'{' expected.")
            break
          }
          elements += [model.ObjectElement(name: key, initializer: .FunctionExpression(method.value), computed:, at: key_token.start, written: written_key)]
        } else if s.text == ":" {
          var property_key = known
          if computed != null and property_key.name == "" and s.context.function_depth == 0 and s.context.block_depth == 0 and s.context.class_depth == 0 {
            property_key = computed_key_name(computed, s.context.known)
          }
          if property_key.name != "" and opaque_key {
            s = reject(s, false)
            break
          }
          if property_key.name in used_keys {
            let earlier = used_keys[property_key.name]
            s = repeated_key(s, earlier, "property", key_token)
          } else if property_key.name != "" {
            used_keys[property_key.name] = KeyUse("property", start: key_token.start, end: key_token.end)
          }
          if literal and key_token.kind != .Quoted and key_token.text.ends_with("n") {
            s = postpone(s, key_token.start, key_token.end, "TS1539", "A 'bigint' literal cannot be used as a property name.")
          }
          s = expect(s, ":")
          let nested = expression(s, depth: depth + 1)
          elements += [model.ObjectElement(name: key, initializer: nested.value, computed:, written: written_key)]
          s = nested.cursor
        } else {
          if literal or computed != null or private_key {
            s = fail_token(s, "TS1005", "':' expected.")
            break
          }
          if known.name in used_keys {
            let earlier = used_keys[known.name]
            s = repeated_key(s, earlier, "property", key_token)
          } else {
            used_keys[known.name] = KeyUse("property", start: key_token.start, end: key_token.end)
          }
          var fallback: model.ValueExpression? = null
          if s.text == "=" and operator_text(s) == "=" {
            s = postpone(s, s.start, s.end, "TS1312", "Did you mean to use a ':'? An '=' can only follow a property name when the containing object literal is part of a destructuring pattern.")
            let initial = expression(expect(s, "="), depth: depth + 1)
            fallback = initial.value
            s = initial.cursor
          }
          if s.context.record_sites and key != "" and identifier(key) {
            s.context.value_refs = s.context.value_refs.push(
              model.ValueRefSite(
                span: model.Span(start: key_token.start, end: key_token.end), name: key, scopes: s.context.scopes,
                nested: current_function_scope(s).len() > 1, shorthand: true,
              ),
            )
          }
          elements += [model.ObjectElement(name: key, initializer: null, fallback:, written: written_key)]
        }
        break when s.text != ","
        s = expect(s, ",")
      }
    s.context.brace_lists = outer_braces
    value = .ObjectLiteral(elements, model.Layout(multiline:, trailing: trailing_comma(s)))
    s = list_end(s, "}", spread_last)
  } else if s.text == "[" {
    s = expect(s, "[")
    let multiline = s.newline
    var spread_last = false
    let items = collect {
      while s.diagnostics.is_empty() and s.text != "]" {
        if s.text == "," {
          yield model.Omitted
          s = expect(s, ",")
          continue
        }
        spread_last = s.text == "."
        if s.text == ")" or s.text == "}" {
          s = fail_token(s, "TS1137", "Expression or comma expected.")
          break
        }
        if s.text in ["=", ";", "?", ":"] or (s.kind == .Punctuation and compound_assignment(s)) {
          s = fail_token(s, "TS1137", "Expression or comma expected.")
          break
        }
        if s.kind == .Word and s.text in reserved_words and !reserved_expression_start(s) {
          s = fail_token(s, "TS1137", "Expression or comma expected.")
          break
        }
        let item = if spread_last { spread_operand(s, depth, "TS1109", "Expression expected.") } else { expression(s, depth: depth + 1) }
        yield item.value
        s = item.cursor
        break when s.text != ","
        s = expect(s, ",")
      }
    }
    value = .ArrayLiteral(items, model.Layout(multiline:, trailing: trailing_comma(s)))
    s = list_end(s, "]", spread_last)
  } else if s.text == "@" or (s.kind == .Word and s.text == "class") {
    let decorated = decorator_list(s, depth + 1)
    s = decorated.cursor
    if s.text != "class" {
      s = fail_span(s, s.previous_end, s.end, "TS1109", "Expression expected.")
    } else {
      let expressed = class_declaration(s, s.start, false, true, depth + 1)
      value = .ClassExpression(expressed.name, model.ClassImplementation(exported: false, default_export: false, type_parameters: expressed.declaration.type_parameters, base: expressed.declaration.base, elements: expressed.declaration.elements, decorators: decorated.decorators, heritage: expressed.declaration.heritage))
      s = expect(note_class_decorators(expressed.cursor, decorated, expressed.name, expressed.declaration.elements), "}")
    }
  } else if s.text == "function" or (s.text == "async" and async_function_follows(s)) {
    let asynchronous = s.text == "async"
    if asynchronous { s = expect(s, "async") }
    s = expect(s, "function")
    var name = ""
    let generator = s.text == "*"
    if generator { s = expect(s, "*") }
    if s.text != "(" and s.text != "<" {
      name = s.text
      let outer = s.context.async_context
      if asynchronous { s.context.async_context = await_body }
      s = if s.kind == .Word and s.text in reserved_words { reject(s, false) } else { binding_name(s) }
      s.context.async_context = outer
    }
    if !state.context.bound.is_empty() { s.context.bound = state.context.bound }
    let function = function_value(s, .ExpressionForm, name, depth + 1, asynchronous:, generator:)
    value = .FunctionExpression(function.value)
    s = function.cursor
  } else if minimum == 0 and !annotated and ((s.text == "(" and arrow_follows(s, true) and !arrow_follows(s, annotated)) or (generic_arrow_follows(s, true) and !generic_arrow_follows(s, annotated))) {
    let guess = function_value(s, .ArrowForm, "", depth + 1, annotated: false)
    if guess.cursor.diagnostics.is_empty() and guess.cursor.text == ":" {
      value = .FunctionExpression(guess.value)
      s = guess.cursor
      arrow_done = true
    } else if s.text == "(" {
      let nested = sequence(expect(s, "("), depth + 1)
      value = .ParenthesizedValue(nested.value)
      let close = nested.cursor
      s = expect_syntax(close, ")")
    } else {
      s = reject(s, false)
    }
  } else if minimum == 0 and s.kind == .Word and s.text == "async" and async_arrow_follows(s, annotated) {
    s = expect(s, "async")
    if s.text in ["(", "<"] {
      let opening = s
      let recover = s.text == "(" and s.context.declaration_initializer and s.context.async_context in [await_none, await_script]
      let arrow = function_value(s, .ArrowForm, "", depth + 1, asynchronous: true, annotated:)
      if recover and await_arrow_recovery(arrow.cursor) {
        value = .ReadName("async")
        s = opening
      } else {
        value = .FunctionExpression(arrow.value)
        s = arrow.cursor
        if await_arrow_recovery(arrow.cursor) { s = await_arrow_error(s) }
        arrow_done = true
      }
    } else {
      let single = parameter_arrow(s, depth, true, annotated)
      value = .FunctionExpression(single.value)
      s = single.cursor
      arrow_done = true
    }
  } else if minimum == 0 and ((s.text == "(" and arrow_follows(s, annotated)) or (s.text == "<" and generic_arrow_follows(s, annotated))) {
    let arrow = function_value(s, .ArrowForm, "", depth + 1, annotated:)
    value = .FunctionExpression(arrow.value)
    s = arrow.cursor
    arrow_done = true
  } else if s.kind == .Word and minimum == 0 and ((s.source.text.byte_at(s.end) ?? -1) in trivia_bytes or (s.source.text.byte_at(s.end) ?? -1) >= 128) and (s.text != "yield" or !yield_follows(s)) and identifier(s.text) and spelled(scanner.scan(s), "=>") {
    let single = parameter_arrow(s, depth, false, annotated)
    value = .FunctionExpression(single.value)
    s = single.cursor
    arrow_done = true
  } else if minimum == 0 and s.text == "yield" and yield_follows(s) {
    let keyword = if exact_word(s) { s } else { escaped_keyword(s) }
    let after = scanner.scan(keyword)
    s = after
    if !after.newline and after.text == "*" {
      let handed = expect(after, "*")
      let operand = expression(handed, depth: depth + 1)
      value = .YieldValue(operand.value, true)
      s = operand.cursor
      if after.context.async_context == await_body and after.context.yield_context == yield_body {
        if let .ReadName(raw_name) = operand.value {
          let name = model.plain_name(raw_name)
          if s.diagnostics.is_empty() { s.context.yield_star_sites += [scanner.YieldStarSite(span: model.Span(start: handed.start, end: handed.end), name:, scopes: s.context.scopes)] }
        }
      }
    } else if !after.newline and expression_start(after) {
      let operand = expression(after, depth: depth + 1)
      value = .YieldValue(operand.value, false)
      s = operand.cursor
      if after.context.async_context == await_body and after.context.yield_context == yield_body and yielded_thenable(operand.value) {
        s = postpone(s, after.start, operand.cursor.previous_end, "TS1321", "Type of 'yield' operand in an async generator must either be a valid promise or must not contain a callable 'then' member.")
      }
    } else {
      value = .YieldValue(null, false)
      if keyword.context.record_sites {
        s.context.return_sites = s.context.return_sites.push(model.ReturnSite(span: model.Span(start: keyword.start, end: keyword.end), owner: keyword.context.return_owner, annotation: keyword.context.return_annotation, generator: keyword.context.return_generator, kind: "yield"))
      }
    }
    if keyword.context.yield_context == yield_none { s = postpone(s, keyword.start, keyword.end, "TS1163", "A 'yield' expression is only allowed in a generator body.") }
    if keyword.context.yield_context == yield_parameters { s = postpone(s, keyword.start, s.previous_end, "TS2523", "'yield' expressions cannot be used in a parameter initializer.") }
    arrow_done = true
  } else if s.text == "#" {
    let name = private_name(s)
    value = .PrivateName(private_written(name))
    let outside = name.context.class_depth == 0 and name.diagnostics.is_empty() and scanner.scan(name).text == "in"
    s = if outside { scanner.scan(postpone(name, name.start - 1, name.end, "TS18016", "Private identifiers are not allowed outside class bodies.")) } else { private_use(name) }
    if s.text != "in" or !exact_word(s) or minimum >= precedence(.InOperator) {
      if name.context.class_depth > 0 and name.diagnostics.is_empty() and s.diagnostics.is_empty() {
        s = postpone(s, name.start - 1, name.end, "TS1451", "Private identifiers are only allowed in class bodies and may only be used as part of a class member declaration, property access, or on the left-hand-side of an 'in' expression")
      } else if !name.diagnostics.is_empty() or !s.diagnostics.is_empty() or outside {
        s = reject(s, false)
      }
    }
  } else if s.text == "import" and s.kind == .Word {
    let keyword = s
    let after = scanner.scan(s)
    if after.text == "." {
      s = expect(after, ".")
      if s.text in ["source", "defer"] and s.kind == .Word {
        let phase = s.text
        s = scanner.scan(s)
        if s.text == "(" {
          let called = import_call(s, phase, depth, callee, keyword)
          value = called.value
          s = called.cursor
        } else {
          s = postpone(s, s.start, s.end, "TS1005", "'(' expected.")
          value = .ReadName("import." + phase)
        }
      } else if s.text == "meta" and s.kind == .Word {
        s = scanner.scan(s)
        value = .ImportMeta
      } else if s.kind == .Word {
        let property = s
        s = scanner.scan(s)
        let name_text = property.text
        if s.text == "(" {
          s = postpone(s, property.start, property.end, "TS18061", f"'{name_text}' is not a valid meta-property for keyword 'import'. Did you mean 'meta', 'defer', or 'source'?")
        } else {
          s = postpone(s, property.start, property.end, "TS17012", f"'{name_text}' is not a valid meta-property for keyword 'import'. Did you mean 'meta'?")
        }
        value = .InvalidImportMeta(name_text)
      } else {
        s = reject(s, false)
        value = .ImportMeta
      }
    } else if after.text == "(" {
      let called = import_call(after, "", depth, callee, keyword)
      value = called.value
      s = called.cursor
    } else if after.text == "<" and !callee {
      let closed = import_type_arguments(after, depth)
      s = closed
      if s.diagnostics.is_empty() and s.text == "(" {
        let called = import_call(s, "", depth, callee, keyword)
        value = called.value
        s = called.cursor
      } else {
        value = .ReadName("import")
      }
      s = postpone(s, keyword.start, keyword.end, "TS1326", "This use of 'import' is invalid. 'import' calls can be written, but they must have parentheses and cannot have type arguments.")
    } else {
      s = fail_token(keyword, "TS1109", "Expression expected.")
    }
  } else if s.text == "<" and operator_text(s) == "<" and !callee {
    if minimum == decorator_precedence and !s.source.name.ends_with(".tsx") {
      s = fail_span(s, s.start, s.end, "TS1109", "Expression expected.")
      value = .ReadName("")
    } else if s.source.name.ends_with(".tsx") {
      let following = scanner.scan(s)
      let jsx_follower = following.kind == .Word or (following.kind == .Punctuation and following.text in [">", "#"])
      if following.diagnostics.is_empty() and following.kind == .Punctuation and following.text in [".", "/", ":"] {
        s = fail_span(s, s.start, s.end, "TS1109", "Expression expected.")
      } else if minimum != unary_precedence and following.diagnostics.is_empty() and !jsx_follower {
        s = fail_span(s, s.start, s.end, "TS1109", "Expression expected.")
      } else {
        let node = jsx_node(s, s.start, depth + 1)
        if node.ok {
          if let parsed = node.value {
            value = parsed
            s = scanner.scan(jsx_at(node.cursor, node.after))
            if s.kind == .Punctuation and s.text == "<" and (s.source.text.byte_at(s.end) ?? -1) != 47 {
              s = jsx_add(s, state.start, state.start + 1, "TS2657", "JSX expressions must have one parent element.")
            }
          } else {
            s = reject(state, false)
          }
        } else {
          s = if !node.cursor.diagnostics.is_empty() { node.cursor } else { reject(state, false) }
        }
      }
    } else {
      let opening = expect(s, "<")
      var target: model.SignatureType = .NamedType(["const"], [])
      let modifier = opening.text == "const"
      if modifier {
        s = expect(opening, "const")
      } else {
        let assertion = signature_type(opening, depth + 1)
        target = assertion.target
        s = if assertion.cursor.diagnostics.is_empty() or opening.text == ">" { assertion.cursor } else { reject(opening, false) }
      }
      let close = if arrow_parameters_after_angle(s) { expect(s, ">") } else { expect_syntax(s, ">") }
      if close.diagnostics.is_empty() {
        let operand = expression(close, minimum: unary_precedence, depth: depth + 1)
        value = .AsExpression(operand.value, target)
        s = operand.cursor
        if s.text == "*" and operator_text(s) == "**" {
          s = fail_span(s, state.start, s.previous_end, "TS17007", "A type assertion expression is not allowed in the left-hand side of an exponentiation expression. Consider enclosing the expression in parentheses.")
        }
      } else {
        s = close
      }
    }
  } else if s.text == "super" {
    let after = scanner.scan(s)
    var type_arguments: TypeArguments? = null
    if after.text == "<" and operator_text(after) == "<" {
      let attempt = type_arguments_expression(after, depth + 1)
      if attempt.status == type_arguments_found { type_arguments = attempt }
    }
    if let arguments = type_arguments {
      if arguments.cursor.kind in [scanner.TemplateHead, scanner.NoSubstitutionTemplate] {
        s = fail_token(arguments.cursor, "TS1034", "'super' must be followed by an argument list or member access.")
      } else {
        s = fail_span(arguments.cursor, arguments.open, arguments.close, "TS2754", "'super' may not use type arguments.")
        if arguments.cursor.text == "(" and s.context.super_kind == super_derived_constructor { s.context.super_calls += 1 }
      }
    } else if after.text not in ["(", ".", "["] {
      s = fail_token(after, "TS1034", "'super' must be followed by an argument list or member access.")
    } else {
      let called = after.text == "("
      let constructor = s.context.super_kind in [super_base_constructor, super_derived_constructor, super_null_constructor]
      let legal = constructor or (!called and s.context.super_kind in [super_base_member, super_derived_member, super_object_member])
      if !legal {
        let in_key = if called { s.context.super_key_call } else { s.context.super_key_property }
        if in_key {
          s = postpone(s, s.start, s.end, "TS2466", "'super' cannot be referenced in a computed property name.")
        } else if called {
          s = postpone(s, s.start, s.end, "TS2337", "Super calls are not permitted outside constructors or in nested functions inside constructors.")
        } else {
          s = postpone(s, s.start, s.end, "TS2660", "'super' can only be referenced in members of derived classes or object literal expressions.")
        }
      } else if s.context.super_kind == super_base_member or s.context.super_kind == super_base_constructor {
        s = postpone(s, s.start, s.end, "TS2335", "'super' can only be referenced in a derived class.")
      } else if called and s.context.super_kind == super_null_constructor {
        s = postpone(s, s.start, s.end, "TS17005", "A constructor cannot contain a 'super' call when its class extends 'null'.")
      }
      if called and s.context.super_kind == super_derived_constructor { s.context.super_calls += 1 }
      s = expect(s, "super")
    }
  } else if s.text == "this" {
    if s.context.super_kind == super_derived_constructor and s.context.super_calls == 0 {
      s = postpone(s, s.start, s.end, "TS17009", "'super' must be called before accessing 'this' in the constructor of a derived class.")
    }
    s = expect(s, "this")
  } else if s.text == "(" {
    let nested = sequence(expect(s, "("), depth + 1)
    value = .ParenthesizedValue(nested.value)
    let close = nested.cursor
    s = expect_syntax(close, ")")
  } else if s.diagnostics.is_empty() and s.kind == .Word and s.text in ["true", "false", "null"] and !exact_word(s) {
    value = .Scalar(if s.text == "null" { .NullLiteral } else { .BooleanLiteral(s.text == "true") })
    s = scanner.scan(escaped_keyword(s))
  } else if s.diagnostics.is_empty() and (s.kind == .Quoted or (s.kind == .Integer and ! rx"^0[0-9]".matches(s.text)) or (s.kind == .Word and exact_word(s) and s.text in literal_words)) {
    if let literal = literal_type(s) {
      if unescaped_line_break(s.text) { s = reject(s, false) }
      value = .Scalar(literal)
      s = scanner.scan(s)
    }
  } else if s.diagnostics.is_empty() and s.kind == .Numeric {
    value = .Scalar(.NumberLiteral(s.text))
    s = scanner.scan(s)
  } else if s.diagnostics.is_empty() and s.text == "/" {
    let literal = scanner.re_scan_slash_token(s)
    if s.source.name.ends_with(".tsx") and !literal.diagnostics.is_empty() {
      s = reject(s, false)
    } else {
      s = literal
      if literal.diagnostics.is_empty() {
        value = .RegularExpression(literal.text)
        let verdict = regexp.validate(literal.source.text, literal.start, literal.end)
        if verdict.unknown {
          s = unsupported_construct(literal, "regular expression literal")
        } else if let problem = verdict.problem {
          s = postpone(literal, problem.start, problem.start + problem.length, problem.code, problem.message)
        }
        s = scanner.scan(s)
      }
    }
  } else {
    if s.text == "." or (s.kind == .Word and s.text in reserved_words) { s = fail_token(s, "TS1109", "Expression expected.") }
    if s.text == "=" and minimum == unary_precedence and !s.context.arrow_parameters and s.context.async_context in [await_body, await_parameters] and s.source.text.byte_at(s.end) == 62 {
      s = fail_token(s, "TS1109", "Expression expected.")
    } else if s.kind == .Punctuation and s.text in ["<", "=", ">", "|"] and merge_marker(s) {
      let marker = s
      let following = skip_merge_marker(marker)
      if following.kind == .End and (minimum > 0 or expected) {
        var stopped = s
        stopped.diagnostics += [
          model.Diagnostic(category: .Syntax, code: "TS1109", message: "Expression expected.", file: s.source.id, span: model.Span(start: s.previous_end, end: s.previous_end)),
          model.Diagnostic(category: .Syntax, code: "TS1185", message: "Merge conflict marker encountered.", file: s.source.id, span: model.Span(start: s.start, end: s.start + 7)),
        ]
        s = stopped
      } else if following.kind != .End and expression_start(following) {
        let held = postpone(marker, marker.start, marker.end, "TS1185", "Merge conflict marker encountered.")
        let marked = expression(following, minimum: unary_precedence, depth: depth + 1)
        value = marked.value
        var joined = marked.cursor
        let keep = marker.deferred.len()
        joined.deferred = [@held.deferred[0..keep + 1], @joined.deferred[keep..joined.deferred.len()]]
        s = joined
      } else {
        s = skip_merge_marker(fail_span(s, s.start, s.start + 7, "TS1185", "Merge conflict marker encountered."))
      }
    } else if s.text == "yield" and s.context.yield_context != yield_none and minimum > 0 {
      s = fail_token(s, "TS1109", "Expression expected.")
    } else if (s.kind == .Punctuation or s.kind == .End) and missing_expression(s) {
      s = fail_token(s, "TS1109", "Expression expected.")
    } else if s.source.name.ends_with(".tsx") and s.text == "<" and operator_text(s).starts_with("<") {
      s = fail_token(s, "TS1109", "Expression expected.")
    } else {
      if s.context.record_sites and s.kind == .Word and identifier(s.text) and s.diagnostics.is_empty() {
        s.context.value_refs = s.context.value_refs.push(model.ValueRefSite(span: model.Span(start: s.start, end: s.end), name: s.text, scopes: s.context.scopes, nested: current_function_scope(s).len() > 1, param: s.text in s.context.active_type_params))
      }
      s = name_token(s)
    }
  }
  var level = depth
  var ceiling = unary_precedence
  var unary_end = -1
  var chain = chain_none
  while s.diagnostics.is_empty() and !arrow_done {
    if s.text in ["as", "satisfies"] and s.kind == .Word and !s.newline {
      # tsrs parse_binary_expression_rest gives as the same precedence as instanceof.
      break when minimum >= precedence(.InstanceOf)
      if let .Binary(_, inner, _) = value { ceiling = precedence(inner) }
      if unary_value(value) and unary_end < 0 { unary_end = s.previous_end }
      level += 1
      let keyword_at = s.start
      let satisfies = s.text == "satisfies"
      var satisfies_name = ""
      if satisfies { if let .ReadName(given) = value { satisfies_name = model.plain_name(given) } }
      let keyword = expect(s, s.text)
      if keyword.text == "const" and s.text == "as" {
        let verdict = const_assertion_error(value, s)
        let operand_end = s.previous_end
        value = .AsExpression(value, .NamedType(["const"], []))
        s = expect(keyword, "const")
        if verdict == "TS1355" {
          s = postpone(s, state.start, operand_end, "TS1355", "A 'const' assertion can only be applied to references to enum members, or string, number, boolean, array, or object literals.")
        }
        chain = chain_none
        continue
      }
      let assertion = signature_type(keyword, level)
      let literal_kind = if satisfies { satisfies_literal_kind(value) } else { "" }
      value = .AsExpression(value, assertion.target)
      s = assertion.cursor
      if satisfies and s.diagnostics.is_empty() and literal_kind != "" {
        if let .TypeQuery(path, arguments) = assertion.target {
          if path.len() == 1 and arguments.is_empty() {
            s.context.typeof_satisfies += [scanner.TypeofSatisfies(span: model.Span(start: keyword_at, end: keyword_at + 9), name: path[0], kind: literal_kind, scopes: s.context.scopes)]
          }
        } else if !satisfies_annotation_fit(assertion.target, literal_kind) {
          s = postpone(s, keyword_at, keyword_at + 9, "TS1360", f"Type '{literal_kind}' does not satisfy the expected type.")
        }
      }
      if satisfies_name != "" and s.diagnostics.is_empty() {
        s.context.satisfies_sites += [scanner.SatisfiesSite(span: model.Span(start: keyword_at, end: keyword_at + 9), name: satisfies_name, target: assertion.target, scopes: s.context.scopes)]
      }
      chain = chain_none
      continue
    }
    var text = if s.text in operator_leads { operator_text(s) } else { "" }
    if text == "?." and (s.source.text.byte_at(s.end + 1) ?? -1) in [48, 49, 50, 51, 52, 53, 54, 55, 56, 57] { text = "?" }
    if minimum == 0 and text != "" {
      if let operator = assignment_operator(text) {
        if value is .ArrayLiteral(_, _) or value is .ObjectLiteral(_, _) {
          s = if operator == .Assign { assignment_pattern(s, state.start, value) } else { postpone(s, state.start, s.previous_end, "TS2364", "The left-hand side of an assignment expression must be a variable or a property access.") }
          break unless s.diagnostics.is_empty()
        } else if optional_reference(value) {
          s = postpone(s, state.start, s.previous_end, "TS2779", "The left-hand side of an assignment expression may not be an optional property access.")
        } else if let .ReadName(name) = value {
          s = written_name(s, value, state.start)
          s = note_assign(s, model.plain_name(name), model.Span(start: state.start, end: state.end))
        } else if value is .Update(_, _) or value is .AwaitValue(_) {
          s = fail_token(s, "TS1005", "';' expected.")
          break
        } else if value is .AsExpression(_, _) or value is .Binary(_, _, _) or value is .Unary(_, _) or value is .PrefixUpdate(_, _) or value is .DeleteValue(_) or value is .Negate(_) or value is .TypeOfValue(_) or value is .AwaitValue(_) {
          s = fail_token(s, "TS1005", "';' expected.")
          break
        } else if value is .Ternary(_, _, _) or value is .YieldValue(_, _) or reference_name(value) in ["eval", "arguments"] {
          s = reject(s, false)
          break
        } else if !operand_reference(value) {
          s = postpone(s, state.start, s.previous_end, "TS2364", "The left-hand side of an assignment expression must be a variable or a property access.")
        }
        let right = expression(consume_operator(s, text), depth: level + 1, expected: true)
        value = .Assignment(value, operator, right.value)
        s = right.cursor
        break
      }
      if text == "?" {
        if truthy_void(value, s) {
          s = postpone(s, state.start, s.previous_end, "TS1345", "An expression of type 'void' cannot be tested for truthiness.")
        }
        let consequent = expression(scanner.scan(s), depth: level + 1, annotated: false)
        let alternate = expression(expect_syntax(consequent.cursor, ":"), depth: level + 1, annotated:)
        value = .Ternary(value, consequent.value, alternate.value)
        s = alternate.cursor
        break
      }
    }
    if text == "?." and !callee {
      if level >= 48 { s = reject(s, false); break }
      level += 1
      s = skip(s, 2)
      if s.text == "(" {
        let inputs = argument_list(s, level)
        value = .OptionalCall(value, inputs.items)
        s = inputs.cursor
      } else if s.text == "[" {
        let open = s.start
        s = expect(s, "[")
        if s.text == "]" { s = fail_token(s, "TS1011", "An element access expression should take an argument."); break }
        let index_first = s.start
        let receiver = value
        let index = expression(s, depth: level)
        value = .OptionalIndex(value, index.value)
        s = expect_token(index.cursor, "]")
        if s.context.record_sites and s.diagnostics.is_empty() and index.cursor.diagnostics.is_empty() {
          s.context.indexed_accesses = s.context.indexed_accesses.push(model.IndexedAccessSite(receiver_span: model.Span(start: state.start, end: open), receiver:, index_span: model.Span(start: index_first, end: index.cursor.previous_end), index: index.value, scopes: s.context.scopes))
        }
      } else if s.kind in [scanner.TemplateHead, scanner.NoSubstitutionTemplate] {
        s = postpone(s, s.start, s.end, "TS1358", "Tagged template expressions are not permitted in an optional chain.")
        let template = template_value(s, level + 1, tagged: true)
        value = .TaggedTemplate(value, template.head, template.spans)
        s = template.cursor
        chain = chain_open
        continue
      } else if s.text == "<" and operator_text(s) == "<" {
        let attempt = type_arguments_expression(s, level)
        let template = attempt.cursor.kind in [scanner.TemplateHead, scanner.NoSubstitutionTemplate]
        if attempt.status == type_arguments_found and attempt.cursor.text == "(" and attempt.cursor.diagnostics.is_empty() {
          let inputs = argument_list(attempt.cursor, level)
          value = .OptionalCall(value, inputs.items)
          s = inputs.cursor
        } else if attempt.status == type_arguments_found and attempt.cursor.diagnostics.is_empty() and !template {
          s = fail_token(attempt.cursor, "TS1005", "'(' expected.")
          value = .OptionalCall(value, [])
        } else {
          s = if attempt.status == type_arguments_unknown { attempt.cursor } else { unsupported_construct(s, "type arguments in a call") }
        }
      } else if s.kind == .Word {
        value = .OptionalAccess(value, if s.kind == .Word and s.end - s.start != s.text.byte_len() { written_word(s) } else { s.text })
        s = scanner.scan(s)
      } else if s.text == "#" and scanner.scan(s).kind == .Word {
        s = fail_token(s, "TS18030", "An optional chain cannot contain private identifiers.")
      } else {
        s = fail_token(s, "TS1003", "Identifier expected.")
      }
      chain = chain_open
      continue
    }
    if chain == chain_asserted and s.text in [".", "(", "["] { chain = chain_open }
    if chain == chain_open and s.kind in [scanner.TemplateHead, scanner.NoSubstitutionTemplate] {
      s = postpone(s, s.start, s.end, "TS1358", "Tagged template expressions are not permitted in an optional chain.")
      let template = template_value(s, level + 1, tagged: true)
      value = .TaggedTemplate(value, template.head, template.spans)
      s = template.cursor
      break
    }
    if (text == "++" or text == "--") and !s.newline and !callee {
      if updated { s = fail_token(s, "TS1005", "';' expected."); break }
      let operator = if s.text == "+" { model.Increment } else { model.Decrement }
      if optional_reference(value) {
        s = postpone(s, state.start, s.previous_end, "TS2777", "The operand of an increment or decrement operator may not be an optional property access.")
      } else if never_numeric(value) {
        s = postpone(s, state.start, s.previous_end, "TS2356", "An arithmetic operand must be of type 'any', 'number', 'bigint' or an enum type.")
      } else if !operand_reference(value) {
        s = postpone(s, state.start, s.previous_end, "TS2357", "The operand of an increment or decrement operator must be a variable or a property access.")
      }
      s = skip(written_name(s, value, state.start), 2)
      if let .ReadName(name) = value { s = note_assign(s, model.plain_name(name), model.Span(start: state.start, end: state.end)) }
      value = .Update(value, operator)
      updated = true
      continue
    }
    if s.kind in [scanner.TemplateHead, scanner.NoSubstitutionTemplate] {
      if updated or value is .AsExpression(_, _) or level >= 48 { s = reject(s, false); break }
      level += 1
      let template = template_value(s, level, tagged: true)
      value = .TaggedTemplate(value, template.head, template.spans)
      s = template.cursor
      continue
    }
    break when s.text == "[" and minimum == decorator_precedence
    if value is .AsExpression(_, _) and s.text in [".", "(", "["] { s = reject(s, false); break }
    if updated and (s.text in [".", "(", "["] or (s.text == "!" and s.source.text.byte_at(s.end) != 61)) {
      if !s.newline { s = fail_token(s, "TS1005", "';' expected.") }
      break
    }
    if s.text == "." {
      if level >= 48 or state.kind == .Integer { s = reject(s, false); break }
      let dot = s
      s = expect(s, ".")
      if s.text == "." and s.start == dot.end {
        s = if ellipsis_ahead(dot) { dot } else { fail_token(s, "TS1003", "Identifier expected.") }
        break
      }
      if chain != chain_none and s.text == "#" and scanner.scan(s).kind == .Word {
        s = fail_token(s, "TS18030", "An optional chain cannot contain private identifiers.")
        break
      }
      if s.text == "#" {
        let name = private_name(s)
        if value == .ReadName("super") { s = reject(s, false); break }
        if s.context.record_sites and value == .ReadName("this") {
          s = note_member_access(s, false, private_written(name), model.Span(start: s.start, end: name.end))
        }
        value = .PropertyAccess(value, private_written(name))
        s = private_use(name)
        level += 1
        continue
      }
      if s.newline and s.kind == .Word {
        let following = scanner.scan(s)
        if following.kind == .Word and !following.newline {
          s = fail_span(s, dot.end, dot.end, "TS1003", "Identifier expected.")
          break
        }
      }
      if s.kind != .Word {
        s = fail_token(s, "TS1003", "Identifier expected.")
        break
      }
      if s.context.record_sites and s.kind == .Word {
        let member_span = model.Span(start: s.start, end: s.end)
        let member_written = written_word(s)
        if let .ReadName(receiver) = value {
          let receiver = model.plain_name(receiver)
          if receiver == "this" or receiver == "super" {
            s = note_member_access(s, receiver == "super", member_written, member_span)
          } else if receiver != "" {
            s.context.name_members += [model.NameMemberSite(span: member_span, name: receiver, member: member_written, scopes: s.context.scopes)]
          }
        }
      }
      if s.context.record_sites and s.kind == .Word and s.context.class_owner >= 0 {
        if let .PropertyAccess(.ReadName("this"), field) = value {
          let member_span = model.Span(start: s.start, end: s.end)
          let member_written = written_word(s)
          s.context.member_chains = s.context.member_chains.push(model.MemberChainSite(span: member_span, owner: s.context.class_owner, static: s.context.member_static, field:, member: member_written))
        }
      }
      value = .PropertyAccess(value, if s.kind == .Word and s.end - s.start != s.text.byte_len() { written_word(s) } else { s.text })
      s = scanner.scan(s)
      level += 1
      continue
    }
    break when callee and s.text == "("
    if s.text == "(" or s.text == "[" {
      if level >= 48 { s = reject(s, false); break }
      level += 1
      if s.text == "(" {
        let open = s.start
        let inputs = argument_list(s, level)
        s = inputs.cursor
        let site = model.CallSite(start: open, end: s.previous_end, arguments: inputs.spans)
        if s.context.function_depth == 0 { s.context.calls += [site] } else { s.context.body_calls += [site] }
        if s.context.record_sites and s.context.module_checks and s.diagnostics.is_empty() and inputs.cursor.diagnostics.is_empty() {
          s.context.call_checks += [model.CallCheckSite(callee: value, argument_spans: inputs.spans, arguments: inputs.items, scopes: s.context.scopes)]
        }
        value = .Apply(value, inputs.items)
      } else {
        let open = s.start
        let bracket = expect(s, "[")
        if bracket.text == "]" {
          s = fail_token(bracket, "TS1011", "An element access expression should take an argument.")
          break
        }
        let receiver = value
        let index = sequence(bracket, depth: level)
        value = .Indexed(value, index.value)
        s = expect_token(index.cursor, "]")
        if s.context.record_sites and s.diagnostics.is_empty() and index.cursor.diagnostics.is_empty() {
          s.context.indexed_accesses = s.context.indexed_accesses.push(model.IndexedAccessSite(receiver_span: model.Span(start: state.start, end: open), receiver:, index_span: model.Span(start: bracket.start, end: index.cursor.previous_end), index: index.value, scopes: s.context.scopes))
        }
      }
      continue
    }
    if text == "<<" and !callee and !updated and !(value is .AsExpression(_, _)) and level < 48 {
      let attempt = loose_type_arguments(s, level)
      if attempt.ok and attempt.cursor.text == "(" and attempt.cursor.diagnostics.is_empty() {
        let inputs = argument_list(attempt.cursor, level + 1)
        value = .Apply(value, inputs.items)
        s = inputs.cursor
        continue
      }
    }
    if text == "<" and !callee and !updated and !(value is .AsExpression(_, _)) and level < 48 {
      let attempt = type_arguments_expression(s, level)
      if attempt.status == type_arguments_unknown {
        s = attempt.cursor
        break
      }
      if attempt.status == type_arguments_found {
        s = attempt.cursor
        level += 1
        if s.text == "(" {
          let open = s.start
          let inputs = argument_list(s, level)
          s = inputs.cursor
          let site = model.CallSite(start: open, end: s.previous_end, arguments: inputs.spans, type_arguments: attempt.arguments)
          if s.context.function_depth == 0 { s.context.calls += [site] } else { s.context.body_calls += [site] }
          if s.context.record_sites and s.context.module_checks and s.diagnostics.is_empty() and inputs.cursor.diagnostics.is_empty() {
            s.context.call_checks += [model.CallCheckSite(callee: value, argument_spans: inputs.spans, arguments: inputs.items, type_arguments: attempt.arguments, scopes: s.context.scopes)]
          }
          value = .Apply(value, inputs.items)
        } else if (s.text == "." and !ellipsis_ahead(s)) or (s.text == "?" and operator_text(s) == "?." and skip(s, 2).kind == .Word) {
          s = postpone(s, attempt.open, attempt.close, "TS1477", "An instantiation expression cannot be followed by a property access.")
        }
        continue
      }
    }
    if s.text == "!" and s.source.text.byte_at(s.end) != 61 and ! s.newline {
      value = .NonNull(value)
      s = scanner.scan(s)
      if chain == chain_open { chain = chain_asserted }
      continue
    }
    guard text != "" or (s.kind == .Word and s.text in ["in", "instanceof"]) else { break }
    guard let operator = binary_operator(s, text) else { break }
    break when s.newline and s.kind == .Word and !exact_word(s)
    let priority = precedence(operator)
    break when priority <= minimum
    break when priority > ceiling or (priority == ceiling and operator == .Exponent)
    if (operator == .LogicalAnd or operator == .LogicalOr) and truthy_void(value, s) {
      s = postpone(s, state.start, s.previous_end, "TS1345", "An expression of type 'void' cannot be tested for truthiness.")
    }
    let at = s
    let core = assertion_core(value)
    if operator == .Exponent and unary_value(core) {
      let spelling = unary_spelling(core)
      let operand_end = if value is .AsExpression(_, _) { unary_end } else { s.previous_end }
      s = fail_span(s, state.start, operand_end, "TS17006", f"An unary expression with the '{spelling}' operator is not allowed in the left-hand side of an exponentiation expression. Consider enclosing the expression in parentheses.")
      break
    }
    s = if s.kind == .Word { expect(s, s.text) } else { consume_operator(s, text) }
    level += 1
    let right = expression(s, minimum: if operator == .Exponent { priority - 1 } else { priority }, depth: level)
    s = right.cursor
    if s.context.record_sites and (operator == .StrictEqual or operator == .StrictNotEqual or operator == .LooseEqual or operator == .NotEqual) {
      s.context.compare_sites = s.context.compare_sites.push(model.CompareSite(span: model.Span(start: state.start, end: right.cursor.previous_end), left: value, right: right.value, scopes: s.context.scopes))
    }
    value = .Binary(value, operator, right.value)
    chain = chain_none
  }
  ParsedValue(s, value)
}

pure pattern_targets(value: model.ValueExpression) -> Int {
  if let .Assignment(_, operator, _) = value {
    return -1 when operator != .Assign
    return 0
  }
  if let .ArrayLiteral(items, _) = value {
    var total = 0
    for index in range(items.len()) {
      let item = items[index]
      continue when item == .Omitted
      var found = 0
      if let .SpreadValue(inner) = item {
        found = pattern_targets(inner)
      } else {
        found = pattern_targets(item)
      }
      return -1 when found < 0
      total += found
    }
    return total
  }
  if let .ObjectLiteral(elements, _) = value {
    var total = 0
    for index in range(elements.len()) {
      let element = elements[index]
      guard let nested = element.initializer else {
        return -1 when element.name in ["eval", "arguments"]
        total += 1 when element.fallback != null
        continue
      }
      var found = 0
      if element.name == "" and element.computed == null {
        found = 0
        if let .SpreadValue(inner) = nested { found = pattern_targets(inner) }
      } else if element.at > 0 and nested is .FunctionExpression(_) {
        found = 0
      } else {
        found = pattern_targets(nested)
      }
      return -1 when found < 0
      total += found
    }
    return total
  }
  return -1 when value is .FunctionExpression(_) or reference_name(value) in ["eval", "arguments"]
  0
}

pure target_method_sites(value: model.ValueExpression) -> List[Int] {
  collect {
    if let .ArrayLiteral(items, _) = value {
      for item in items {
        if let .SpreadValue(inner) = item { yield @target_method_sites(inner) } else { yield @target_method_sites(item) }
      }
    } else if let .ObjectLiteral(elements, _) = value {
      for element in elements {
        if let nested = element.initializer {
          if let .FunctionExpression(_) = nested {
            yield element.at when element.at > 0
          } else {
            yield @target_method_sites(nested)
          }
        }
        if let fallback = element.fallback { yield @target_method_sites(fallback) }
      }
    } else if let .Assignment(target, _, right) = value {
      yield @target_method_sites(target)
      yield @target_method_sites(right)
    } else if let .ParenthesizedValue(inner) = value {
      yield @target_method_sites(inner)
    }
  }
}

pure space_byte(byte: Int) -> Bool {
  byte == 32 or (byte >= 9 and byte <= 13)
}

pure ident_start_byte(byte: Int) -> Bool {
  (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or byte in [36, 95] or byte >= 128
}

pure ident_part_byte(byte: Int) -> Bool {
  ident_start_byte(byte) or (byte >= 48 and byte <= 57)
}

pure rest_initializer_sites(text: Str, start: Int, end: Int) -> List[Int] {
  collect {
    var i = start
    while i + 3 <= end {
      if (text.byte_at(i) ?? -1) == 46 and (text.byte_at(i + 1) ?? -1) == 46 and (text.byte_at(i + 2) ?? -1) == 46 {
        var j = i + 3
        while j < end and space_byte(text.byte_at(j) ?? -1) { j += 1 }
        if j < end and ident_start_byte(text.byte_at(j) ?? -1) {
          j += 1
          while j < end and ident_part_byte(text.byte_at(j) ?? -1) { j += 1 }
          while j + 1 < end and (text.byte_at(j) ?? -1) == 46 and ident_start_byte(text.byte_at(j + 1) ?? -1) {
            j += 2
            while j < end and ident_part_byte(text.byte_at(j) ?? -1) { j += 1 }
          }
          while j < end and space_byte(text.byte_at(j) ?? -1) { j += 1 }
          if j < end and (text.byte_at(j) ?? -1) == 61 and (text.byte_at(j + 1) ?? -1) != 61 and (text.byte_at(j + 1) ?? -1) != 62 {
            yield j
          }
        }
        i += 3
        continue
      }
      i += 1
    }
  }
}

pure assignment_pattern(state: scanner.Cursor, start: Int, value: model.ValueExpression) -> scanner.Cursor {
  let defaults = pattern_targets(value)
  return unsupported_span(state, start, state.previous_end, "destructuring target") when defaults < 0
  let shorthand = [item for item in state.deferred if item.code == "TS1312" and item.span.start >= start]
  return unsupported_span(state, start, state.previous_end, "shorthand default inside a destructuring default") when shorthand.len() != defaults
  var s = state
  s.deferred = [item for item in state.deferred if item.code not in ["TS1312", "TS1117"] or item.span.start < start]
  s.deferred = [if item.code == "TS18016" and item.span.start >= start and item.span.start < state.previous_end { model.Diagnostic(category: item.category, code: "TS18064", message: "Private identifiers cannot be used in destructuring patterns.", file: item.file, span: item.span) } else { item } for item in s.deferred]
  for site in target_method_sites(value) {
    s = postpone(s, site, site + 1, "TS1136", "Property assignment expected.")
  }
  for site in rest_initializer_sites(state.source.text, start, state.start) {
    s = postpone(s, site, site + 1, "TS1186", "A rest element cannot have an initializer.")
  }
  s
}

pure import_call(opening: scanner.Cursor, phase: Str, depth: Int, callee: Bool, keyword: scanner.Cursor) -> ParsedValue {
  let inputs = argument_list(opening, depth + 1)
  if callee { return ParsedValue(reject(inputs.cursor, false), .ImportCall(phase, inputs.items)) }
  return ParsedValue(inputs.cursor, .ImportCall(phase, inputs.items)) when phase != ""
  var s = inputs.cursor
  for at in inputs.spreads {
    s = postpone(s, at, at + 3, "TS1325", "Argument of dynamic import cannot be spread element.")
  }
  if inputs.items.is_empty() or inputs.items.len() > 2 {
    s = postpone(s, keyword.start, keyword.end, "TS1450", "Dynamic imports can only accept a module specifier and an optional set of attributes as arguments.")
  }
  ParsedValue(s, .ImportCall(phase, inputs.items))
}

pure import_type_arguments(state: scanner.Cursor, depth: Int) -> scanner.Cursor {
  var single = state
  single.end = state.start + 1
  single.text = "<"
  var s = scanner.scan(single)
  return scanner.scan(s) when s.text == ">"
  while s.diagnostics.is_empty() {
    let argument = signature_type(s, depth + 1)
    s = argument.cursor
    break when s.text != ","
    s = expect(s, ",")
    break when s.text == ">"
  }
  s = expect(s, ">")
  s
}

pure sequence(state: scanner.Cursor, depth: Int, annotated = true) -> ParsedValue {
  let begin = state.start
  var parsed = expression(state, depth:, annotated:)
  while parsed.cursor.text == "," and parsed.cursor.diagnostics.is_empty() {
    if parsed.cursor.context.record_sites {
      parsed.cursor.context.comma_sites = parsed.cursor.context.comma_sites.push(model.CommaSite(span: model.Span(start: begin, end: parsed.cursor.previous_end), left: parsed.value, scopes: parsed.cursor.context.scopes))
    }
    let next = expression(expect(parsed.cursor, ","), depth: depth + 1, annotated:)
    parsed = ParsedValue(next.cursor, .Sequence(parsed.value, next.value))
  }
  parsed
}

pure expression_statement(state: scanner.Cursor) -> ParsedValue {
  return ParsedValue(reject(state, false), .ReadName(state.text)) when state.text == "{"
  if state.kind == .Word and state.text in reserved_words and !reserved_expression_start(state) {
    return ParsedValue(fail_token(state, "TS1128", "Declaration or statement expected."), .ReadName(""))
  }
  if state.kind == .Punctuation and state.text in ["<", "=", ">", "|"] and merge_marker(state) {
    return ParsedValue(skip_merge_marker(fail_token(state, "TS1185", "Merge conflict marker encountered.")), .ReadName("<"))
  }
  if state.source.name.ends_with(".tsx") and state.text == "<" and scanner.scan(state).text == "/" {
    return ParsedValue(fail_span(state, state.start, state.end, "TS1128", "Declaration or statement expected."), .ReadName(""))
  }
  sequence(state, 0)
}

type ParsedAlias = {cursor: scanner.Cursor, name: Str, declaration: model.AliasDeclaration}

pure type_name(state: scanner.Cursor, code: Str, declaration: Str) -> scanner.Cursor {
  if state.kind == .Word and state.text in reserved_words {
    if code in ["TS2427", "TS2457"] {
      return fail_token(state, code, f"{declaration} name cannot be '{state.text}'.")
    }
    return fail_token(state, "TS1359", f"Identifier expected. '{state.text}' is a reserved word that cannot be used here.")
  }
  let s = name_token(state)
  return s unless state.text in predefined_types and state.text != "null"
  postpone(s, state.start, state.end, code, f"{declaration} name cannot be '{state.text}'.")
}

pure type_alias(state: scanner.Cursor, exported: Bool) -> ParsedAlias {
  var s = expect(state, "type")
  if s.newline { s = reject(s, false) }
  let alias_name = s.text
  let alias_span = model.Span(start: s.start, end: s.end)
  let generic = parse_type_parameters(type_name(s, "TS2457", "Type alias"), variance: true, constant: false, declaration: true)
  let equal = if generic.cursor.kind == .End { postpone(generic.cursor, generic.cursor.start, generic.cursor.start, "TS1005", "'=' expected.") } else if generic.cursor.text == "=" and (generic.cursor.source.text.byte_at(generic.cursor.end) ?? -1) in [61, 62] { fail_token(generic.cursor, "TS1005", "'=' expected.") } else { expect_syntax(generic.cursor, "=") }
  let target = signature_type(equal, 0)
  let declaration = model.AliasDeclaration(exported, generic.parameters, target.target)
  var out = target.cursor
  if alias_name != "" and alias_name not in out.context.type_aliases { out.context.type_aliases += [alias_name] }
  if alias_name != "" and alias_name not in out.context.declared_types { out.context.declared_types[alias_name] = true }
  out = note_type_decl(out, alias_name, alias_span, "type")
  ParsedAlias(cursor: pop_type_params(out, generic), name: alias_name, declaration:)
}

type Block = {cursor: scanner.Cursor, statements: List[model.FunctionStatement], bare: Bool = false, multiline: Bool = false}

pure suite(block: Block) -> model.Suite {
  model.Suite(statements: block.statements, bare: block.bare, multiline: block.multiline)
}

pure function_block(state: scanner.Cursor, depth: Int, switching = false, var_scope = false) -> Block {
  return Block(reject(state, false), []) when depth >= 48
  var s = if state.text == "," { expect_syntax(state, "{") } else { expect(state, "{") }
  let {context: {block_depth: outer_block, brace_lists: outer_braces, scopes: outer_scopes, function_scope: outer_function_scope, ..}, ..} = s
  let scope_chain = [@outer_scopes, s.context.next_scope]
  s = {...s,
    context: {...s.context,
      scopes: scope_chain, next_scope: s.context.next_scope + 1,
      function_scope: if var_scope { scope_chain } else { outer_function_scope },
      block_depth: outer_block + 1, brace_lists: outer_braces + 1,
    },
  }
  let multiline = s.newline
  var labelled = false
  var defaulted = false
  var statements: List[model.FunctionStatement] = []
    while s.text != "}" and s.kind != .End and s.diagnostics.is_empty() {
      if switching {
        if s.kind == .Word and s.text == "case" {
          labelled = true
          let head = expect(s, "case")
          if head.text == ":" {
            s = fail_token(head, "TS1109", "Expression expected.")
            continue
          }
          let test = sequence(head, depth + 1, annotated: false)
          s = expect_token(test.cursor, ":")
          statements += [.Case(test.value)]
          continue
        }
        if s.kind == .Word and s.text == "default" {
          labelled = true
          let keyword = s
          s = expect_token(expect(s, "default"), ":")
          if defaulted { s = postpone(s, keyword.start, keyword.end, "TS1113", "A 'default' clause cannot appear more than once in a 'switch' statement.") }
          defaulted = true
          statements += [.DefaultCase]
          continue
        }
        if !labelled {
          s = fail_token(s, "TS1130", "'case' or 'default' expected.")
          continue
        }
      }
      if s.text == ";" {
        s = expect(s, ";")
        statements += [.EmptyStatement]
        continue
      }
      if s.text == "." or s.text == ":" {
        s = if switching { fail_token(s, "TS1129", "Statement expected.") } else { fail_token(s, "TS1128", "Declaration or statement expected.") }
        continue
      }
      let start = s.start
      let using = (s.text == "using" or s.text == "await") and using_follows(s)
      let using_at = s
      let parsed = function_statement(s, depth, list_element: true)
      s = parsed.cursor
      if s.diagnostics.is_empty() and s.text == "=" and !parsed.statements.is_empty() {
        let last = parsed.statements[-1]
        let ends_block = s.previous_end > 0 and (s.source.text.byte_at(s.previous_end - 1) ?? -1) == 125 and block_statement(last)
        s = if last is .LocalType(_, _) {
          fail_token(s, "TS1005", "';' expected.")
        } else if ends_block {
          fail_token(s, "TS2809", "Declaration or statement expected. This '=' follows a block of statements, so if you intended to write a destructuring assignment, you might need to wrap the whole assignment in parentheses.")
        } else {
          fail_token(s, "TS1128", "Declaration or statement expected.")
        }
      }
      if switching and using {
        let word = if using_at.text == "await" { "await using" } else { "using" }
        s = postpone(s, start, s.previous_end, if word == "using" { "TS1547" } else { "TS1548" }, f"'{word}' declarations are not allowed in 'case' or 'default' clauses unless contained within a block.")
      }
      statements += parsed.statements
    }
  if s.kind == .End and s.diagnostics.is_empty() { s = fail_token(s, "TS1005", "'}' expected.") }
  s.context.block_depth = outer_block
  s.context.brace_lists = outer_braces
  s.context.scopes = outer_scopes
  s.context.function_scope = outer_function_scope
  Block(s, statements, multiline:)
}

pure branch(state: scanner.Cursor, depth: Int) -> Block {
  return Block(reject(state, false), []) when depth >= 48
  if state.text == "{" {
    let block = function_block(state, depth + 1)
    return Block(expect(block.cursor, "}"), block.statements, multiline: block.multiline)
  }
  return Block(unsupported_construct(state, "function declaration as a branch statement"), []) when state.text == "function"
  var entry = state
  if state.kind == .Word and (state.text == "class" or (state.text == "abstract" and abstract_class_follows(state))) {
    let word = if state.text == "abstract" { scanner.scan(state) } else { state }
    let named = scanner.scan(word)
    var anchor = word
    if named.kind == .Word and named.text not in ["extends", "implements"] { anchor = named }
    entry = postpone(state, anchor.start, anchor.end, "TS1156", "'class' declarations can only be declared inside a block.")
  }
  if state.text in ["let", "const"] and lexical_or_var(state) and scanner.scan(state).text != "enum" {
    entry = postpone(state, state.start, state.end, "TS1156", f"'{state.text}' declarations can only be declared inside a block.")
  }
  if state.text in ["type", "interface"] and state.kind == .Word {
    let name = scanner.scan(state)
    if name.kind == .Word and !name.newline {
      entry = postpone(state, name.start, name.end, "TS1156", f"'{state.text}' declarations can only be declared inside a block.")
    }
  }
  if (state.text == "using" or state.text == "await") and using_follows(state) {
    let word = if state.text == "await" { "await using" } else { "using" }
    entry = postpone(state, state.start, state.end, "TS1156", f"'{word}' declarations can only be declared inside a block.")
  }
  let single = function_statement(entry, depth + 1)
  Block(single.cursor, single.statements, bare: single.statements.len() <= 1)
}

type NarrowSubject = {name: Str, path: Bool}

pure unwrapped_value(value: model.ValueExpression) -> model.ValueExpression {
  if let .ParenthesizedValue(inner) = value { return unwrapped_value(inner) }
  value
}

pure narrow_root(value: model.ValueExpression) -> Str? {
  if let .ReadName(name) = value { return model.plain_name(name) }
  if let .PropertyAccess(inner, _) = value { return narrow_root(inner) }
  if let .NonNull(inner) = value { return narrow_root(inner) }
  null
}

pure narrow_subject(value: model.ValueExpression) -> NarrowSubject? {
  if let .ReadName(name) = value { return NarrowSubject(model.plain_name(name), false) }
  if let .NonNull(inner) = value { return narrow_subject(inner) }
  if let .PropertyAccess(inner, _) = value {
    let root = narrow_root(inner)
    if let found = root { return NarrowSubject(found, true) }
  }
  null
}

pure typeof_subject(value: model.ValueExpression) -> NarrowSubject? {
  if let .TypeOfValue(operand) = value { return narrow_subject(unwrapped_value(operand)) }
  null
}

pure string_literal_text(value: model.ValueExpression) -> Str? {
  if let .Scalar(.StringLiteral(raw)) = value {
    return raw.byte_slice(1, raw.byte_len() - 2) when raw.byte_len() >= 2
  }
  null
}

pure narrow_literal(value: model.ValueExpression) -> Bool {
  if let .Unary(.Minus, .Scalar(.NumberLiteral(_))) = value { return true }
  if let .Unary(.Plus, .Scalar(.NumberLiteral(_))) = value { return true }
  return true when value is .Scalar(_)
  if let .TemplateValue(_, spans) = value { return spans.is_empty() }
  false
}

pure comparison_narrowed(left: model.ValueExpression, right: model.ValueExpression, negated: Bool, truthy: Bool) -> List[Str] {
  let holds = if negated { !truthy } else { truthy }
  let first = unwrapped_value(left)
  let second = unwrapped_value(right)
  var subject = typeof_subject(first)
  var text = string_literal_text(second)
  if subject == null {
    subject = typeof_subject(second)
    text = string_literal_text(first)
  }
  if let found = subject {
    guard let literal = text else { return [] }
    if literal == "object" {
      return [] when holds
      return [found.name]
    }
    return [found.name] when holds
    return []
  }
  if narrow_literal(second) {
    let target = narrow_subject(first)
    if let found = target {
      return [found.name] when found.path
      return [found.name] when holds
    }
    return []
  }
  if narrow_literal(first) {
    let target = narrow_subject(second)
    if let found = target {
      return [found.name] when found.path
      return [found.name] when holds
    }
  }
  []
}

pure union_names(left: List[Str], right: List[Str]) -> List[Str] {
  var out = left
  for name in right { if name not in out { out += [name] } }
  out
}

pure intersect_names(left: List[Str], right: List[Str]) -> List[Str] {
  [name for name in left if name in right]
}

pure logical_or_arms(value: model.ValueExpression) -> List[model.ValueExpression] {
  let inner = unwrapped_value(value)
  if let .Binary(left, operator, right) = inner {
    return logical_or_arms(left) + [right] when operator == .LogicalOr
  }
  [value]
}

pure logical_or_narrowed(value: model.ValueExpression, truthy: Bool) -> List[Str] {
  let arms = logical_or_arms(value)
  if !truthy {
    var out = []
    for arm in arms { for given in narrowed_names(arm, false) { if given not in out { out += [given] } } }
    return out
  }
  var some = []
  var mentioned = []
  var shared = null
  for arm in arms {
    let names = narrowed_names(arm, true)
    for given in names { if given not in some { some += [given] } }
    if let current = shared { shared = intersect_names(current, names) } else { shared = names }
    if let .ReadName(name) = unwrapped_value(arm) { let given = model.plain_name(name); if given not in mentioned { mentioned += [given] } }
  }
  var out = []
  if let current = shared { out = current }
  for given in some {
    if given in mentioned and given not in out { out += [given] }
  }
  out
}

pure narrowed_names(value: model.ValueExpression, truthy: Bool) -> List[Str] {
  let inner = unwrapped_value(value)
  if let .ReadName(name) = inner {
    return [] when truthy
    return [model.plain_name(name)]
  }
  if let .Negate(wrapped) = inner { return narrowed_names(wrapped, !truthy) }
  if let .Binary(left, operator, right) = inner {
    if operator == .LogicalAnd {
      return union_names(narrowed_names(left, true), narrowed_names(right, true)) when truthy
      return intersect_names(narrowed_names(left, false), narrowed_names(right, false))
    }
    return logical_or_narrowed(inner, truthy) when operator == .LogicalOr
    if operator == .StrictEqual or operator == .LooseEqual { return comparison_narrowed(left, right, false, truthy) }
    if operator == .StrictNotEqual or operator == .NotEqual { return comparison_narrowed(left, right, true, truthy) }
    return []
  }
  if let .Assignment(_, _, assigned) = inner { return narrowed_names(assigned, truthy) }
  []
}

pure if_statement(state: scanner.Cursor, depth: Int) -> Block {
  let opened = expect_token(expect(state, "if"), "(")
  let condition = sequence(opened, depth + 1)
  let condition_end = condition.cursor.previous_end
  var entry = expect_token(condition.cursor, ")")
  if truthy_void(condition.value, entry) {
    entry = postpone(entry, opened.start, condition_end, "TS1345", "An expression of type 'void' cannot be tested for truthiness.")
  }
  if entry.text == ";" { entry = postpone(entry, entry.start, entry.end, "TS1313", "The body of an 'if' statement cannot be the empty statement.") }
  var narrowed_entry = entry
  var narrowed_true = false
  let true_names = narrowed_names(condition.value, true)
  if !true_names.is_empty() {
    let true_fresh = [given for given in true_names if given not in narrowed_entry.context.narrowed]
    if !true_fresh.is_empty() {
      narrowed_entry.context.narrowed += true_fresh
      narrowed_true = true
    }
  }
  let consequent = branch(narrowed_entry, depth)
  if consequent.cursor.text != "else" {
    var done = consequent.cursor
    if narrowed_true { done.context.narrowed = state.context.narrowed }
    return Block(done, [.Conditional(condition.value, suite(consequent))])
  }
  var else_entry = expect(consequent.cursor, "else")
  if narrowed_true { else_entry.context.narrowed = state.context.narrowed }
  var narrowed_false = false
  let false_names = narrowed_names(condition.value, false)
  if !false_names.is_empty() {
    let false_fresh = [given for given in false_names if given not in else_entry.context.narrowed]
    if !false_fresh.is_empty() {
      else_entry.context.narrowed += false_fresh
      narrowed_false = true
    }
  }
  let alternative = branch(else_entry, depth)
  var done = alternative.cursor
  if narrowed_true or narrowed_false { done.context.narrowed = state.context.narrowed }
  Block(done, [.IfElse(condition.value, suite(consequent), suite(alternative))])
}

pure switch_statement(state: scanner.Cursor, depth: Int) -> Block {
  let subject = sequence(expect_token(expect(state, "switch"), "("), depth + 1)
  var s = expect_token(subject.cursor, ")")
  if s.text != "{" { s = fail_token(s, "TS1005", "'{' expected.") }
  var entry = s
  entry.context.switch_depth += 1
  let body = function_block(entry, depth + 1, switching: true)
  s = expect_token(body.cursor, "}")
  s.context.switch_depth = state.context.switch_depth
  Block(s, [.Switch(subject.value, body.statements)])
}

pure lexical_or_var(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word
  return state.text in ["const", "var"] unless state.text == "let"
  let next = scanner.scan(state)
  next.diagnostics.is_empty() and ((next.kind == .Word and next.text not in reserved_words) or next.text in ["[", "{"])
}

type DeclarationBinding = {cursor: scanner.Cursor, binding: model.VariableKind}

pure declaration_binding(state: scanner.Cursor) -> DeclarationBinding {
  var binding = model.Let
  if state.text == "const" { binding = .Const }
  if state.text == "var" { binding = .Var }
  if state.text == "using" { binding = .Using }
  if state.text == "await" { binding = .AwaitUsing }
  let keyword = if state.kind == .Word and state.text in ["const", "var", "let", "using", "await"] and !exact_word(state) { escaped_keyword(state) } else { state }
  var s = scanner.scan(keyword)
  if binding == .AwaitUsing {
    if state.context.async_context == await_none { s = postpone(s, state.start, state.end, "TS2852", "'await using' statements are only allowed within async functions and at the top levels of modules.") }
    if state.context.async_context == await_static { s = postpone(s, state.start, state.end, "TS18054", "'await using' statements cannot be used inside a class static block.") }
    if state.context.async_context == await_parameters { s = reject(s, false) }
    if state.context.async_context in [await_module, await_script] {
      s.context.module_await = true
      if s.context.script { s = postpone(s, state.start, state.end, "TS2853", "'await using' statements are only allowed at the top level of a file when that file is a module, but this file has no imports or exports. Consider adding an empty 'export {}' to make this file a module.") }
    }
    s = scanner.scan(s)
  }
  DeclarationBinding(s, binding)
}

pure binding_start(state: scanner.Cursor) -> Bool {
  (state.kind == .Word and state.text not in reserved_words) or state.text in ["{", "[", "#"]
}

pure variable_statement(state: scanner.Cursor, depth: Int, exported = false) -> Block {
  let declared = declaration_binding(state)
  let binding = declared.binding
  var s = declared.cursor
  if s.text in [";", "}"] or s.kind == .End or (s.newline and !binding_start(s)) {
    return Block(postpone(s, s.previous_end, s.previous_end, "TS1123", "Variable declaration list cannot be empty."), [.Declaration(binding, [])])
  }
  let outer_braces = s.context.brace_lists
  s.context.brace_lists += 1
  var declarators: List[model.Declarator] = []
    while s.diagnostics.is_empty() {
      let start = s.start
      let pattern_mark = s.context.array_pattern_starts.len()
      let target = if !s.newline and s.kind == .Word and s.text in reserved_words and s.text != "in" {
        ParsedPattern(fail_token(s, "TS1389", f"'{s.text}' is not allowed as a variable declaration name."), .NamePattern(""))
      } else if s.kind == .Punctuation and s.text == "#" and scanner.scan(s).kind == .Word {
        ParsedPattern(fail_token(s, "TS18029", "Private identifiers are not allowed in variable declarations."), .NamePattern(""))
      } else if s.kind != .Word and s.text not in ["{", "["] {
        ParsedPattern(fail_token(s, "TS1134", "Variable declaration expected."), .NamePattern(""))
      } else {
        binding_pattern(s, depth + 1)
      }
      s = target.cursor
      if binding in [model.Let, model.Const] {
        if let .NamePattern(bound_name) = target.pattern {
          let bound_name = model.plain_name(bound_name)
          s = note_declared_site(s, bound_name, model.Span(start:, end: start + bound_name.byte_len()), if binding == .Let { "let" } else { "const" }, s.context.scopes)
        }
      }
      if binding in [model.Using, model.AwaitUsing] and !(target.pattern is .NamePattern(_)) { s = postpone(s, start, s.previous_end, "TS1492", f"'{if binding == .Using { "using" } else { "await using" }}' declarations may not have binding patterns.") }
      var annotation: model.SignatureType? = null
      let definite = s
      let asserted = s.text == "!" and s.kind == .Punctuation and !s.newline and target.pattern is .NamePattern(_)
      if asserted {
        s = scanner.scan(s)
        if s.text == "=" and operator_text(s) == "=" {
          s = postpone(s, definite.start, definite.end, "TS1263", "Declarations with initializers cannot also have definite assignment assertions.")
        } else if s.text != ":" {
          s = postpone(s, definite.start, definite.end, "TS1264", "Declarations with definite assignment assertions must also have type annotations.")
        }
      }
      if s.text == ":" {
        let mark = s.deferred.len()
        let typed = signature_type(expect(s, ":"), depth + 1)
        annotation = typed.target
        s = typed.cursor
        if target.pattern is .NamePattern(_) { s = unique_binding(s, mark, typed.target, binding, start, target.cursor.previous_end) }
        if let .NamePattern(bound_name) = target.pattern { let bound_name = model.plain_name(bound_name); s = if binding == .Var { note_var_typed_name(s, bound_name, typed.target) } else { note_typed_name(s, bound_name, typed.target) } } else { s = note_pattern_typed_names(s, target.pattern, typed.target) }
        if void_annotation(typed.target) {
          if let .NamePattern(bound_name) = target.pattern { s = note_void_name(s, model.plain_name(bound_name)) }
        }
      }
      var initializer: model.ValueExpression? = null
      if s.text == "=" and operator_text(s) == "=" {
        if asserted and annotation != null { s = postpone(s, definite.start, definite.end, "TS1263", "Declarations with initializers cannot also have definite assignment assertions.") }
        var entry = expect(s, "=")
        if !entry.context.declaration_initializer { entry.context.declaration_initializer = true }
        let initial = expression(entry, depth: depth + 1, expected: true)
        initializer = initial.value
        s = initial.cursor
        if s.context.declaration_initializer != state.context.declaration_initializer { s.context.declaration_initializer = state.context.declaration_initializer }
        if let .NamePattern(bound_name) = target.pattern {
          if let current = initializer {
            if value_void_callable(current) { s = note_void_callable(s, model.plain_name(bound_name)) }
          }
        }
      } else if ! (target.pattern is .NamePattern(_) or binding in [model.Using, model.AwaitUsing]) {
        s = postpone(s, start, target.cursor.previous_end, "TS1182", "A destructuring declaration must have an initializer.")
      } else if binding in [model.Using, model.AwaitUsing] and target.pattern is .NamePattern(_) {
        s = postpone(s, start, target.cursor.previous_end, "TS1155", if binding == .Using { "'using' declarations must be initialized." } else { "'await using' declarations must be initialized." })
      } else if binding == .Const {
        s = postpone(s, start, target.cursor.previous_end, "TS1155", "'const' declarations must be initialized.")
      }
      if exported and s.context.record_sites and annotation == null and initializer == null and binding in [model.Let, model.Var] {
        if let .NamePattern(bound_name) = target.pattern {
          s.context.implicit_any_sites = s.context.implicit_any_sites.push(
            model.ImplicitAnySite(span: model.Span(start:, end: start + bound_name.byte_len()), name: model.plain_name(bound_name), kind: "variable"),
          )
        }
      }
      if s.context.record_sites and target.pattern is .ArrayPattern(_, _) {
        let nested = s.context.array_pattern_starts[pattern_mark..s.context.array_pattern_starts.len()]
        if !nested.is_empty() {
          s.context.iterable_sites += [model.IterableSite(pattern: target.pattern, starts: nested, annotation:, initializer:, scopes: s.context.scopes)]
        }
      }
      declarators += [model.Declarator(target: target.pattern, annotation:, initializer:)]
      break when s.text != ","
      let comma = s
      s = expect(s, ",")
      if s.text in [";", "}"] or s.kind == .End {
        s = postpone(s, comma.start, comma.end, "TS1009", "Trailing comma not allowed.")
        break
      }
      if s.newline and s.kind == .Word and s.text in reserved_words and s.text != "in" {
        s = postpone(s, comma.start, comma.end, "TS1009", "Trailing comma not allowed.")
        break
      }
    }
  if s.context.brace_lists != outer_braces { s.context.brace_lists = outer_braces }
  var declared_values = []
  for declarator in declarators {
    for value_member in model.pattern_names(declarator.target) {
      if value_member != "" and value_member not in s.context.value_names and value_member not in declared_values { declared_values += [value_member] }
      s = if binding == .Var { note_var_binding(s, value_member) } else { note_binding(s, value_member) }
    }
    if binding == .Const {
      if let .NamePattern(bound_name) = declarator.target {
        s = note_immutable(s, model.plain_name(bound_name), "const", s.context.scopes, declarator.annotation, declarator.initializer)
      } else {
        for value_member in model.pattern_names(declarator.target) {
          s = note_immutable(s, value_member, "const", s.context.scopes)
        }
      }
    }
    if let .ObjectPattern(_, _) = declarator.target {
      var destructured_source = ""
      if let initializer = declarator.initializer { if let .ReadName(given) = initializer { destructured_source = model.plain_name(given) } }
      if destructured_source != "" { s.context.destructured_sites += [scanner.DestructuredSite(pattern: declarator.target, source: destructured_source, scopes: s.context.scopes)] }
    }
    s = record_literal_pattern(s, declarator.target, declarator.annotation, declarator.initializer)
    if let .NamePattern(bound_name) = declarator.target {
      if let initializer = declarator.initializer {
        if initializer is .FunctionExpression(_) or initializer is .ClassExpression(_, _) {
          let scope = if binding == .Var { current_function_scope(s) } else { s.context.scopes }
          s.context.callables += [scanner.ScopedBinding(name: model.plain_name(bound_name), scopes: scope)]
        }
      }
    }
  }
  if !declared_values.is_empty() { s.context.value_names += declared_values }
  Block(s, [.Declaration(binding, declarators)])
}

pure loop_body(state: scanner.Cursor, depth: Int) -> Block {
  var entry = state
  entry.context.loop_depth += 1
  let body = branch(entry, depth)
  var s = body.cursor
  s.context.loop_depth = state.context.loop_depth
  Block(s, body.statements, bare: body.bare, multiline: body.multiline)
}

pure with_statement(state: scanner.Cursor, depth: Int) -> Block {
  let strict = postpone(state, state.start, state.end, "TS1101", "'with' statements are not allowed in strict mode.")
  let scope = sequence(expect_token(expect(strict, "with"), "("), depth + 1)
  let body = branch(expect_token(scope.cursor, ")"), depth)
  Block(body.cursor, [.With(scope.value, suite(body))])
}

pure while_statement(state: scanner.Cursor, depth: Int) -> Block {
  let opened = expect_token(expect(state, "while"), "(")
  let condition = sequence(opened, depth + 1)
  let condition_end = condition.cursor.previous_end
  var entry = expect_token(condition.cursor, ")")
  if truthy_void(condition.value, entry) {
    entry = postpone(entry, opened.start, condition_end, "TS1345", "An expression of type 'void' cannot be tested for truthiness.")
  }
  let body = loop_body(entry, depth)
  Block(body.cursor, [.While(condition.value, suite(body))])
}

pure do_statement(state: scanner.Cursor, depth: Int) -> Block {
  let body = loop_body(expect(state, "do"), depth)
  let after_body = body.cursor
  if after_body.text != "while" and after_body.kind == .End {
    var s = after_body
    let last = if s.diagnostics.is_empty() { -1 } else { s.diagnostics[-1].span.start }
    if s.previous_end != s.start and s.previous_end != last {
      s = prepend_span(s, s.previous_end, s.previous_end, "TS1109", "Expression expected.")
    } else if s.start != last {
      s = fail_token(s, "TS1005", "'while' expected.")
    }
    return Block(s, [.DoWhile(suite(body), .ReadName(""))])
  }
  let opened = expect_token(expect(body.cursor, "while"), "(")
  let condition = sequence(opened, depth + 1)
  let condition_end = condition.cursor.previous_end
  var s = expect_token(condition.cursor, ")")
  if truthy_void(condition.value, s) {
    s = postpone(s, opened.start, condition_end, "TS1345", "An expression of type 'void' cannot be tested for truthiness.")
  }
  if s.text == ";" { s = expect(s, ";") }
  Block(s, [.DoWhile(suite(body), condition.value)])
}

pure jump_statement(state: scanner.Cursor) -> Block {
  let keyword = state.text
  var s = expect(state, keyword)
  var target = ""
  var written_target = ""
  if s.kind == .Word and !s.newline {
    target = s.text
    written_target = written_word(s)
    s = name_token(s)
  }
  let unreached = if target != "" { target not in state.context.labels } else { state.context.loop_depth == 0 and (keyword == "continue" or state.context.switch_depth == 0) }
  if unreached and !state.context.module_level {
    if s.context.record_sites {
      s.context.jump_sites = s.context.jump_sites.push(model.JumpSite(span: model.Span(start: state.start, end: s.previous_end)))
    } else {
      s = postpone(s, state.start, s.previous_end, "TS1107", "Jump target cannot cross function boundary.")
    }
  } else if unreached and target == "" {
    s = if keyword == "continue" { postpone(s, state.start, s.previous_end, "TS1104", "A 'continue' statement can only be used within an enclosing iteration statement.") } else { postpone(s, state.start, s.previous_end, "TS1105", "A 'break' statement can only be used within an enclosing iteration or switch statement.") }
  } else if unreached and keyword == "break" {
    s = postpone(s, state.start, s.previous_end, "TS1116", "A 'break' statement can only jump to a label of an enclosing statement.")
  } else if keyword == "continue" and target != "" and target not in state.context.loop_labels {
    s = postpone(s, state.start, s.previous_end, "TS1115", "A 'continue' statement can only jump to a label of an enclosing iteration statement.")
  }
  if s.text == ";" { s = expect(s, ";") }
  return Block(s, [if keyword == "break" { .Break } else { .Continue }]) when target == ""
  Block(s, [if keyword == "break" { .BreakTo(written_target) } else { .ContinueTo(written_target) }])
}

pure labels_loop(state: scanner.Cursor) -> Bool {
  var s = state
  while s.kind == .Word and identifier(s.text) and scanner.scan(s).text == ":" { s = skip(s, 2) }
  s.kind == .Word and s.text in ["while", "do", "for"]
}

pure labeled_statement(state: scanner.Cursor, depth: Int) -> Block {
  let name = state.text
  var s = skip(state, 2)
  if name in state.context.labels { s = postpone(s, state.start, state.end, "TS1114", f"Duplicate label '{name}'.") }
  if s.kind == .Word {
    let next = scanner.scan(s)
    var declaration = s.text in ["let", "const", "var", "function", "class", "export"]
    if s.text in ["namespace", "module", "interface", "abstract"] and declaration_ahead(s) { declaration = true }
    if s.text == "type" and next.kind == .Word { declaration = true }
    if s.text == "enum" and next.kind == .Word { declaration = true }
    if s.text in ["using", "await"] and using_follows(s) { declaration = true }
    if s.text == "import" and next.text not in ["(", "."] { declaration = true }
    if s.text == "declare" and !next.newline and declaration_ahead(next) { declaration = true }
    if declaration { s = postpone(s, state.start, state.end, "TS1344", "A label is not allowed here.") }
  }
  var entry = s
  entry.context.labels += [name]
  if labels_loop(state) { entry.context.loop_labels += [name] }
  var body = Block(entry, [])
  if s.text == ";" {
    body = Block(expect(entry, ";"), [])
  } else {
    body = function_statement(entry, depth + 1)
  }
  var after = body.cursor
  after.context.labels = state.context.labels
  after.context.loop_labels = state.context.loop_labels
  Block(after, [.Labeled(written_word(state), body.statements)])
}

type HeadDeclaration = {cursor: scanner.Cursor, target: model.ForEachTarget}

pure head_declaration(state: scanner.Cursor, kind: Str, depth: Int) -> HeadDeclaration {
  let declared = declaration_binding(state)
  let {start, ..} = declared.cursor
  var s = declared.cursor
  let using = declared.binding in [model.Using, model.AwaitUsing]
  let word = if declared.binding == .Using { "using" } else { "await using" }
  var typed = false
  var initialized = false
  var second: model.Span? = null
  var declarators: List[model.Declarator] = []
  let initial = if !s.newline and s.kind == .Word and s.text in reserved_words and s.text != "in" and declared.binding in [model.Var, model.Const] {
    ParsedPattern(fail_token(s, "TS1389", f"'{s.text}' is not allowed as a variable declaration name."), .NamePattern(""))
  } else if s.kind == .Punctuation and s.text == "#" and scanner.scan(s).kind == .Word {
    ParsedPattern(fail_token(s, "TS18029", "Private identifiers are not allowed in variable declarations."), .NamePattern(""))
  } else {
    binding_pattern(s, depth + 1)
  }
  s = initial.cursor
  var pattern = initial.pattern
  var first_end = s.previous_end
  while s.diagnostics.is_empty() {
    let end = s.previous_end
    if using and declarators.is_empty() and !(pattern is .NamePattern(_)) { s = postpone(s, start, end, "TS1492", f"'{word}' declarations may not have binding patterns.") }
    var annotation: model.SignatureType? = null
    if s.text == ":" {
      typed = typed or second == null
      let parsed = signature_type(expect(s, ":"), depth + 1)
      annotation = parsed.target
      s = parsed.cursor
    }
    var initializer: model.ValueExpression? = null
    if s.text == "=" {
      initialized = initialized or second == null
      var entry = expect(s, "=")
      if !entry.context.declaration_initializer { entry.context.declaration_initializer = true }
      let parsed = expression(entry, minimum: if kind == "in" { precedence(.InOperator) } else { 0 }, depth: depth + 1)
      initializer = parsed.value
      s = parsed.cursor
      if s.context.declaration_initializer != state.context.declaration_initializer { s.context.declaration_initializer = state.context.declaration_initializer }
    }
    declarators += [model.Declarator(target: pattern, annotation:, initializer:)]
    break when s.text != ","
    let after = expect(s, ",")
    let next = binding_pattern(after, depth + 1)
    if second == null { second = model.Span(start: after.start, end: next.cursor.previous_end) }
    s = next.cursor
    pattern = next.pattern
  }
  for declarator in declarators {
    for bound_name in model.pattern_names(declarator.target) {
      s = if declared.binding == .Var { note_var_binding(s, bound_name) } else { note_binding(s, bound_name) }
      if declared.binding == .Const { s = note_immutable(s, bound_name, "const", s.context.scopes) }
    }
  }
  let head = f"for...{kind}"
  let iterates = kind == "of"
  if let extra = second {
    s = postpone(s, extra.start, extra.end, if iterates { "TS1188" } else { "TS1091" }, f"Only a single variable declaration is allowed in a '{head}' statement.")
  } else if initialized {
    s = postpone(s, start, first_end, if iterates { "TS1190" } else { "TS1189" }, f"The variable declaration of a '{head}' statement cannot have an initializer.")
  } else if typed {
    s = postpone(s, start, first_end, if iterates { "TS2483" } else { "TS2404" }, f"The left-hand side of a '{head}' statement cannot use a type annotation.")
  }
  if using and !iterates { s = postpone(s, state.start, s.previous_end, if word == "using" { "TS1493" } else { "TS1494" }, f"The left-hand side of a 'for...in' statement cannot be {if word == "using" { "a 'using'" } else { "an 'await using'" }} declaration.") }
  HeadDeclaration(s, .Declared(declared.binding, declarators))
}

pure head_kind(state: scanner.Cursor, declares: Bool) -> Str {
  var t = state
  if declares {
    if t.text == "await" { t = scanner.scan(t) }
    if scanner.scan(t).kind == .Word { t = skip(t, 2) }
  }
  var nesting = 0
  var pending_init = false
  while t.kind != .End and t.diagnostics.is_empty() {
    if t.text in ["(", "[", "{"] {
      if nesting == 0 and pending_init { pending_init = false }
      nesting += 1
    } else if t.text in [")", "]", "}"] {
      return "" when nesting == 0
      nesting -= 1
    } else if nesting == 0 {
      return ";" when t.text == ";"
      if t.text == "=" {
        pending_init = true
      } else if pending_init {
        pending_init = false
      } else if t.kind == .Word and t.text in ["of", "in"] {
        return t.text
      }
    }
    t = scanner.scan(t)
  }
  ""
}

pure for_statement(state: scanner.Cursor, depth: Int) -> Block {
  var s = expect(state, "for")
  var awaiting = false
  if s.text == "await" {
    awaiting = true
    if s.context.async_context == await_static { s = postpone(s, s.start, s.end, "TS18038", "'for await' loops cannot be used inside a class static block.") }
    if s.context.async_context == await_none {
      s = postpone(s, s.start, s.end, "TS1103", "'for await' loops are only allowed within async functions and at the top levels of modules.")
    }
    if s.context.async_context in [await_module, await_script] {
      s.context.module_await = true
      if s.context.script { s = postpone(s, s.start, s.end, "TS1431", "'for await' loops are only allowed at the top level of a file when that file is a module, but this file has no imports or exports. Consider adding an empty 'export {}' to make this file a module.") }
    }
    s = expect(s, "await")
  }
  s = expect_token(s, "(")
  let declares = ((s.text == "using" or s.text == "await") and using_follows(s, heading: true)) or (s.kind == .Word and s.text in ["let", "const", "var"])
  if declares {
    let keyword = if s.text == "await" { scanner.scan(s) } else { s }
    let first = scanner.scan(keyword)
    let second = scanner.scan(first)
    if first.text in ["of", "in"] and (first.text == "in" or (second.kind == .Word and scanner.scan(second).text == ")")) {
      let source = expression(expect(postpone(first, keyword.end, keyword.end, "TS1123", "Variable declaration list cannot be empty."), first.text), depth: depth + 1)
      let body = loop_body(expect_token(source.cursor, ")"), depth)
      let binding = if keyword.text == "var" { model.Var } else if keyword.text == "const" { model.Const } else if keyword.text == "let" { model.Let } else if s.text == "await" { model.AwaitUsing } else { model.Using }
      let each = if awaiting { model.AwaitValues } else if first.text == "of" { model.IterateValues } else { model.IterateKeys }
      return Block(body.cursor, [.ForEach(each, .Declared(binding, []), source.value, suite(body))])
    }
    if first.text == "in" and second.text == ")" and second.diagnostics.is_empty() {
      return Block(fail_span(second, second.start, second.end, "TS1109", "Expression expected."), [])
    }
  }
  var kind = head_kind(s, declares)
  if awaiting and kind not in ["of", "in"] {
    s = if s.text == ";" { fail_token(s, "TS1005", "'of' expected.") } else { unsupported_construct(s, "for await head") }
  }
  if kind in ["of", "in"] {
    var target = model.Existing(.ReadName(""))
    let loop_scopes = s.context.scopes
    if declares { s = push_scope(s) }
    var head_pattern_mark = s.context.array_pattern_starts.len()
    if declares {
      let declared = head_declaration(s, kind, depth)
      s = declared.cursor
      target = declared.target
    } else {
      let head_start = s.start
      if s.text == "async" and kind == "of" and !awaiting and scanner.scan(s).text == "of" { s = postpone(s, s.start, s.end, "TS1106", "The left-hand side of a 'for...of' statement may not be 'async'.") }
      let head = expression(s, minimum: if kind == "of" { 0 } else { precedence(.InOperator) }, depth: depth + 1)
      var assigned_cursor = head.cursor
      var assigned_value: model.ValueExpression = head.value
      var head_assigned = false
      var head_plain_assign = false
      if kind == "in" and head.cursor.diagnostics.is_empty() and operand_reference(head.value) {
        let text = if head.cursor.text in operator_leads { operator_text(head.cursor) } else { "" }
        if let operator = assignment_operator(text) {
          let right = expression(consume_operator(head.cursor, text), minimum: precedence(.InOperator), depth: depth + 2)
          assigned_cursor = right.cursor
          assigned_value = .Assignment(head.value, operator, right.value)
          head_assigned = true
          head_plain_assign = operator == .Assign
        }
      }
      s = assigned_cursor
      if let .ReadName(name) = assigned_value { s = note_assign(s, model.plain_name(name), model.Span(start: head_start, end: head.cursor.previous_end)) }
      if assigned_value is .ArrayLiteral(_, _) or assigned_value is .ObjectLiteral(_, _) {
        s = if kind == "of" { assignment_pattern(s, head_start, assigned_value) } else { postpone(s, head_start, s.previous_end, "TS2491", "The left-hand side of a 'for...in' statement cannot be a destructuring pattern.") }
      } else if optional_reference(assigned_value) {
        s = postpone(s, head_start, s.previous_end, if kind == "of" { "TS2781" } else { "TS2780" }, f"The left-hand side of a 'for...{kind}' statement may not be an optional property access.")
      } else if !operand_reference(assigned_value) {
        s = if kind == "of" {
          postpone(s, head_start, s.previous_end, "TS2487", "The left-hand side of a 'for...of' statement must be a variable or a property access.")
        } else if head_assigned {
          if head_plain_assign { postpone(s, head_start, s.previous_end, "TS2405", "The left-hand side of a 'for...in' statement must be of type 'string' or 'any'.") } else { postpone(s, head_start, s.previous_end, "TS2406", "The left-hand side of a 'for...in' statement must be a variable or a property access.") }
        } else if assigned_value is .Apply(_, _) or assigned_value is .Construct(_, _) or assigned_value is .PrivateName(_) {
          postpone(s, head_start, s.previous_end, "TS2406", "The left-hand side of a 'for...in' statement must be a variable or a property access.")
        } else if assigned_value is .Scalar(_) or assigned_value == .ReadName("this") {
          postpone(s, head_start, s.previous_end, "TS2405", "The left-hand side of a 'for...in' statement must be of type 'string' or 'any'.")
        } else {
          unsupported_construct(s, "for head target")
        }
      }
      target = .Existing(assigned_value)
    }
    if s.diagnostics.is_empty() and s.text not in ["of", "in"] {
      return Block(fail_token(s, "TS1005", if declares { "',' expected." } else { "';' expected." }), [])
    }
    if !awaiting and (s.text == "of" or s.text == "in") { kind = s.text }
    if awaiting and kind != "of" { s = fail_token(s, "TS1005", "'of' expected.") }
    let each = if awaiting { model.AwaitValues } else if kind == "of" { model.IterateValues } else { model.IterateKeys }
    let source = if kind == "in" { sequence(expect(s, kind), depth + 1) } else { expression(expect(s, kind), depth: depth + 1) }
    let body = loop_body(expect_token(source.cursor, ")"), depth)
    s = body.cursor
    if kind == "of" { s = record_for_each_literal_pattern(s, target, source.value) }
    if kind == "of" and s.context.record_sites {
      if let .Declared(_, declarators) = target {
        if declarators.len() == 1 {
          let declarator = declarators[0]
          if declarator.annotation == null and declarator.target is .ArrayPattern(_, _) {
            let nested = s.context.array_pattern_starts[head_pattern_mark..s.context.array_pattern_starts.len()]
            if !nested.is_empty() {
              s.context.iterable_sites += [model.IterableSite(pattern: declarator.target, starts: nested, annotation: null, initializer: source.value, scopes: s.context.scopes)]
            }
          }
        }
      }
    }
    s.context.scopes = loop_scopes
    return Block(s, [.ForEach(each, target, source.value, suite(body))])
  }
  var init: model.ForInit? = null
  let head_scopes = s.context.scopes
  if declares { s = push_scope(s) }
  if s.text != ";" {
    if declares {
      let declaration = variable_statement(s, depth)
      s = declaration.cursor
      if let .Declaration(kind_of, declarators) = declaration.statements[0] {
        init = .InitDeclaration(kind_of, declarators)
      }
    } else {
      let initial = sequence(s, depth + 1)
      s = initial.cursor
      init = .InitExpression(initial.value)
    }
  }
  s = expect_token(s, ";")
  var condition: model.ValueExpression? = null
  if s.text != ";" {
    let test_start = s.start
    let test = sequence(s, depth + 1)
    condition = test.value
    s = test.cursor
    let test_end = s.previous_end
    if truthy_void(test.value, s) {
      s = postpone(s, test_start, test_end, "TS1345", "An expression of type 'void' cannot be tested for truthiness.")
    }
  }
  s = expect_token(s, ";")
  var update: model.ValueExpression? = null
  if s.text != ")" {
    let step = sequence(s, depth + 1)
    update = step.value
    s = step.cursor
  }
  let body = loop_body(expect_token(s, ")"), depth)
  s = body.cursor
  s.context.scopes = head_scopes
  Block(s, [.ForLoop(init, condition, update, suite(body))])
}

pure using_follows(state: scanner.Cursor, heading = false) -> Bool {
  return false unless state.kind == .Word and state.text in ["using", "await"]
  if state.text == "await" {
    let using = scanner.peek(state)
    return false when using.text != "using" or using.kind != .Word or using.newline
    let after = scanner.peek(scanner.scan(state))
    return false when after.newline
    return true when after.text == "{"
    return after.kind == .Word and after.text not in ["in", "instanceof", "as", "satisfies"]
  }
  let s = scanner.peek(state)
  return false when s.newline
  return true when s.text == "{"
  return scanner.peek(scanner.scan(state)).text in ["=", ";", ":"] when heading and s.text == "of"
  s.kind == .Word and s.text not in ["in", "instanceof", "as", "satisfies"]
}

type Decorated = {cursor: scanner.Cursor, decorators: List[model.ValueExpression], sites: List[scanner.ClassDecoratorSite], positions: List[model.DecoratorSite]}

pure decorator_type_fit(value: model.SignatureType?) -> scanner.ParamFit {
  guard let annotation = value else { return .Fine }
  if let .ParenthesizedType(inner) = annotation { return decorator_type_fit(inner) }
  if annotation is .FunctionType(_, _, _) or annotation is .LiteralTypeNode(_) { return .Never }
  if let .NamedType(path, _) = annotation {
    return .Never when path.len() == 1 and path[0] in decorator_primitive_types
    return .FunctionObject when path.len() == 1 and path[0] == "Function"
  }
  .Fine
}

type DecoratorFacts = {arity: scanner.DecoratorArity, params: List[scanner.ParamFit]}

pure decorator_binding_facts(parameters: List[model.ParameterBinding]) -> DecoratorFacts {
  var total = 0
  var required = 0
  var rest = false
  var void_spare = true
  var fits: List[scanner.ParamFit] = []
  for parameter in parameters {
    continue when parameter.kind == .ThisParameter
    total += 1
    if parameter.kind == .RestParameter {
      rest = true
    } else if parameter.kind == .RequiredParameter and parameter.fallback == null {
      required += 1
      if required > 2 and !void_annotation(parameter.annotation) { void_spare = false }
    }
    if fits.len() < 2 { fits += [decorator_type_fit(parameter.annotation)] }
  }
  DecoratorFacts(scanner.DecoratorArity(total:, required:, rest:, void_spare:), fits)
}

pure decorator_signature_facts(parameters: List[model.Parameter]) -> DecoratorFacts {
  var total = 0
  var required = 0
  var rest = false
  var void_spare = true
  var fits: List[scanner.ParamFit] = []
  for parameter in parameters {
    continue when parameter.kind == .ThisParameter
    total += 1
    if parameter.kind == .RestParameter {
      rest = true
    } else if parameter.kind == .RequiredParameter {
      required += 1
      if required > 2 and !void_annotation(parameter.target) { void_spare = false }
    }
    if fits.len() < 2 { fits += [decorator_type_fit(parameter.target)] }
  }
  DecoratorFacts(scanner.DecoratorArity(total:, required:, rest:, void_spare:), fits)
}

pure decorator_result_facts(result: model.SignatureType?) -> DecoratorFacts? {
  guard let annotation = result else { return null }
  var value = annotation
  while true {
    if let .ParenthesizedType(inner) = value { value = inner; continue }
    break
  }
  if let .FunctionType(_, parameters, _) = value { return decorator_signature_facts(parameters) }
  null
}

pure note_declared_function(state: scanner.Cursor, name: Str, facts: DecoratorFacts, result: DecoratorFacts?, returns: model.SignatureType? = null) -> scanner.Cursor {
  return state when name == ""
  var s = state
  var result_arity: scanner.DecoratorArity? = null
  var result_params: List[scanner.ParamFit] = []
  if let found = result { result_arity = found.arity; result_params = found.params }
  s.context.declared_functions += [scanner.DeclaredFunction(name:, result: result_arity, result_params:, returns:, ...facts)]
  s
}

pure note_binding_function(state: scanner.Cursor, name: Str, function: model.FunctionValue) -> scanner.Cursor {
  note_declared_function(state, name, decorator_binding_facts(function.parameters), null, function.result)
}

pure note_signature_function(state: scanner.Cursor, name: Str, signature: model.Signature) -> scanner.Cursor {
  note_declared_function(state, name, decorator_signature_facts(signature.parameters), decorator_result_facts(signature.result), signature.result)
}

pure note_member_decorators(state: scanner.Cursor, decorated: Decorated) -> scanner.Cursor {
  return state when decorated.sites.is_empty()
  var s = state
  for site in decorated.sites {
    s.context.member_decorators += [scanner.MemberDecoratorSite(shape: site.shape, start: site.start, name: site.name)]
  }
  s
}

pure named_decorator_site(shape: scanner.DecoratorShape, at: Int, start: Int, name: Str) -> scanner.ClassDecoratorSite {
  let empty = scanner.DecoratorArity(total: 0, required: 0, rest: false, void_spare: true)
  scanner.ClassDecoratorSite(shape:, at:, start:, name:, arity: empty, params: [])
}

pure decorator_site(at: Int, start: Int, value: model.ValueExpression) -> scanner.ClassDecoratorSite? {
  var inner = value
  while true {
    if let .ParenthesizedValue(wrapped) = inner { inner = wrapped; continue }
    break
  }
  if let .FunctionExpression(function) = inner {
    let facts = decorator_binding_facts(function.parameters)
    return scanner.ClassDecoratorSite(shape: .CallableExpr, at:, start:, name: "", ...facts)
  }
  if let .ReadName(name) = inner { return named_decorator_site(.NameExpr, at, start, model.plain_name(name)) }
  if let .Apply(callee, items) = inner {
    if items.is_empty() {
      if let .ReadName(name) = callee { return named_decorator_site(.CallExpr, at, start, model.plain_name(name)) }
    }
  }
  null
}

pure class_static_shapes(elements: List[model.ClassElement], class_name: Str) -> List[scanner.StaticMemberShape] {
  collect {
    for element in elements {
      continue unless element.static
      var label = ""
      if let .WrittenName(written) = element.name { label = written }
      continue when label == ""
      if let .InstanceMethod(function) = element.kind {
        var returns_instance = false
        if let result = function.result {
          if let .NamedType(path, arguments) = result {
            returns_instance = path.len() == 1 and arguments.is_empty() and path[0] == class_name and class_name != ""
          }
        } else if let .ArrowBlock(block) = function.body {
          for stmt in block.statements {
            if let .ReturnValue(value) = stmt {
              if let .Construct(target, _) = value {
                if target == .ReadName(class_name) and class_name != "" { returns_instance = true }
              }
            }
          }
        }
        yield scanner.StaticMemberShape(name: label, kind: .StaticMethod, result: function.result, returns_instance:)
      } else if let .GetAccessor(function) = element.kind {
        yield scanner.StaticMemberShape(name: label, kind: .StaticValue, result: function.result, returns_instance: false)
      } else if element.kind is .InitializedField(_) or element.kind is .AccessorField(_) or element.kind is .SetAccessor(_) {
        yield scanner.StaticMemberShape(name: label, kind: .StaticValue, result: null, returns_instance: false)
      }
    }
  }
}

pure note_class_decorators(state: scanner.Cursor, decorated: Decorated, class_name: Str, elements: List[model.ClassElement]) -> scanner.Cursor {
  return state when decorated.sites.is_empty()
  let statics = class_static_shapes(elements, class_name)
  var s = state
  for site in decorated.sites {
    s.context.class_decorators += [scanner.ClassDecoratorSite(shape: site.shape, at: site.at, start: site.start, name: site.name, arity: site.arity, params: site.params, class_name:, statics:)]
  }
  s
}

pure decorator_chain(value: model.ValueExpression, callable: Bool) -> Bool {
  if let .NonNull(inner) = value { return decorator_chain(inner, callable) }
  if value is .OptionalAccess(_, _) or value is .OptionalCall(_, _) or value is .OptionalIndex(_, _) { return false }
  if let .Apply(callee, _) = value { return decorator_chain(callee, false) when callable }
  if let .PropertyAccess(receiver, _) = value { return decorator_chain(receiver, false) }
  value is .ReadName(_)
}

pure decorator_expression(value: model.ValueExpression) -> Bool {
  return true when value is .ParenthesizedValue(_)
  decorator_chain(value, true)
}

pure decorator_list(state: scanner.Cursor, depth: Int) -> Decorated {
  var s = state
  var sites: List[scanner.ClassDecoratorSite] = []
  var positions: List[model.DecoratorSite] = []
  var decorators: List[model.ValueExpression] = []
    while s.text == "@" and s.diagnostics.is_empty() {
      let site = s
      let at = expect(s, "@")
      positions += [model.DecoratorSite(at: site.start, start: at.start)]
      let parsed = expression(at, minimum: decorator_precedence, depth: depth + 1)
      var next = if decorator_expression(parsed.value) { parsed.cursor } else { postpone(parsed.cursor, at.start, at.end, "TS1497", "Expression must be enclosed in parentheses to be used as a decorator.") }
      if let .ReadName(name) = parsed.value {
        let name = model.plain_name(name)
        if name in s.context.zero_functions {
          next = postpone(next, site.start, site.end, "TS1329", f"'{name}' accepts too few arguments to be used as a decorator here. Did you mean to call it first and write '@{name}()'?")
        }
      }
      if let record = decorator_site(site.start, at.start, parsed.value) { sites += [record] }
      s = next
      decorators += [parsed.value]
    }
  Decorated(cursor: s, decorators:, sites:, positions:)
}

type ParsedEnum = {cursor: scanner.Cursor, name: Str, members: List[model.EnumMember]}

pure enum_declaration(state: scanner.Cursor, depth: Int, ambient: Bool) -> ParsedEnum {
  let constant_enum = state.text == "const"
  var s = if state.text == "const" { scanner.scan(state) } else { state }
  s = expect(s, "enum")
  let name = s.text
  let enum_span = model.Span(start: s.start, end: s.end)
  if name == "unknown" { s = postpone(s, enum_span.start, enum_span.end, "TS2431", "Enum name cannot be 'unknown'.") }
  s = note_binding(expect_token(binding_name(s), "{"), name)
  if name != "" { s = note_immutable(s, name, "enum", s.context.scopes) }
  if name != "" and name not in s.context.declared_types { s.context.declared_types[name] = true }
  if name != "" { s = note_type_decl(s, name, enum_span, "enum") }
  let enum_outer_scopes = s.context.scopes
  s = push_scope(s)
  var known: Map[model.Folded] = {}
  var next: Int? = 0
  var next_float = null
  var settled = true
  var members: List[model.EnumMember] = []
    while s.diagnostics.is_empty() and s.text != "}" {
      let at = s
      if at.kind in [scanner.Integer, scanner.Numeric] { s = postpone(s, at.start, at.end, "TS2452", "An enum member cannot have a numeric name.") }
      let bracketed = at.text == "["
      var private_member = false
      var private_name_cursor = at
      if !bracketed and at.text == "#" {
        let held = private_name(at)
        if !held.diagnostics.is_empty() { s = held; break }
        private_member = true
        private_name_cursor = held
      }
      if !bracketed and !private_member and at.kind not in [scanner.Word, scanner.Quoted, scanner.Integer, scanner.Numeric] { s = fail_token(at, "TS1132", "Enum member expected."); break }
      let inner = scanner.scan(at)
      if bracketed and inner.kind == .NoSubstitutionTemplate { s = unsupported_construct(s, "template enum member name"); break }
      let literal = bracketed and scanner.scan(inner).text == "]" and inner.kind in [scanner.Quoted, scanner.Integer, scanner.Numeric]
      let named = if literal { inner } else { at }
      let numeric = named.kind in [scanner.Integer, scanner.Numeric]
      let member = if private_member { "" } else if named.kind == .Quoted { constants.decoded_string(named.text) } else if numeric { constants.number_name(named.text) } else if bracketed { f"[{at.start}]" } else { at.text }
      guard let key = member else { s = unsupported_construct(s, "escaped enum member name"); break }
      var computed: model.ValueExpression? = null
      if bracketed {
        if literal and numeric {
          s = postpone(s, at.start, at.end, "TS2452", "An enum member cannot have a numeric name.")
        } else if !literal {
          s = postpone(s, at.start, at.end, "TS1164", "Computed property names are not allowed in enums.")
        }
        let inner_expr = expression(expect(s, "["), depth: depth + 1)
        if !literal { computed = inner_expr.value }
        s = expect_token(inner_expr.cursor, "]")
      } else {
        s = scanner.scan(if private_member { private_name_cursor } else { s })
      }
      if private_member { s = postpone(s, at.start, private_name_cursor.end, "TS18024", "An enum member cannot be named with a private identifier.") }
      if private_member { computed = .Scalar(.StringLiteral("")) }
      if numeric { computed = .Scalar(.NumberLiteral(constants.number_name(named.text))) }
      var value = if let number = next { constants.whole(number) } else { constants.unfolded }
      if let step = next_float { value = constants.float_value(step) }
      var initializer: model.ValueExpression? = null
      if s.text == "=" and operator_text(s) == "=" {
        var entry = expect(s, "=")
        let context = entry.context.async_context
        entry.context.async_context = await_none
        let initial_start = entry.start
        let initial = expression(entry, depth: depth + 1)
        s = initial.cursor
        if s.diagnostics.len() == 1 and s.diagnostics[0].category == .Unsupported and s.diagnostics[0].span.start == s.start and s.text == "[" {
          var bracket = s
          bracket.diagnostics = []
          s = fail_token(bracket, "TS1357", "An enum member name must be followed by a ',', '=', or '}'.")
        }
        s.context.async_context = context
        value = constants.fold(initial.value, known)
        let path = constants.dotted(initial.value)
        settled = value != constants.unfolded or !constants.constant_form(initial.value) or (path in known and known[path] == constants.unfolded)
        if !ambient and value.beyond { s = unsupported_span(s, at.start, s.previous_end, "enum constant that is not a small integer or a plain string") }
        if ambient and value == constants.unfolded {
          s = postpone(s, entry.start, entry.start, "TS1066", "In ambient enum declarations member initializer must be constant expression.")
        }
        if constant_enum and !ambient and s.context.record_sites and value == constants.unfolded {
          let member_path = constants.dotted(initial.value)
          var non_constant = !constants.constant_form(initial.value)
          if !non_constant and member_path != "" and !("." in member_path) and !(member_path in known) {
            var constant_binding = false
            let here = s.context.scopes
            for declaration in s.context.immutable_decls {
              continue when declaration.name != member_path or declaration.kind != "const"
              if declaration.scopes.len() <= here.len() {
                var visible = true
                for i in range(declaration.scopes.len()) {
                  if declaration.scopes[i] != here[i] { visible = false }
                }
                if visible { constant_binding = true }
              }
            }
            non_constant = !constant_binding
          }
          if non_constant {
            s.context.const_enum_sites = s.context.const_enum_sites.push(model.ConstEnumSite(span: model.Span(start: initial_start, end: s.previous_end)))
          }
        }
        if value == constants.unfolded { initializer = initial.value }
      } else if next == null and settled and !ambient {
        s = postpone(s, at.start, at.end, "TS1061", "Enum member must have initializer.")
      }
      known[key] = value
      known[f"{name}.{key}"] = value
      next = null
      next_float = null
      if let number = value.number { next = number + 1 }
      if let step = value.float { next_float = step + 1.0 }
      members += [model.EnumMember(key:, value:, initializer:, computed:)]
      if key != "" and identifier(key) { s = note_binding(s, key) }
      if s.text not in [",", "}"] { s = fail_token(s, "TS1357", "An enum member name must be followed by a ',', '=', or '}'.") }
      break when s.text != ","
      s = expect(s, ",")
    }
  s.context.scopes = enum_outer_scopes
  if name != "" and name not in s.context.enum_names { s.context.enum_names += [name] }
  for member in members {
    if identifier(member.key) and member.key not in s.context.declared_types { s.context.declared_types[member.key] = true }
  }
  ParsedEnum(cursor: s, name:, members:)
}

pure overload_follows(state: scanner.Cursor, named: scanner.Cursor) -> scanner.Cursor {
  return state unless state.diagnostics.is_empty()
  var next = state
  let next_exported = next.text == "export"
  if next_exported { next = scanner.scan(next) }
  if next.text == "async" and async_function_follows(next) { next = scanner.scan(next) }
  if next.text == "function" {
    next = scanner.scan(next)
    if next.text == "*" { next = scanner.scan(next) }
    return state when next.text == named.text
    let other = function_value(scanner.scan(next), .DeclarationForm, next.text, 1, bodiless: true)
    if other.cursor.diagnostics.is_empty() and !other.bodiless and next.kind == .Word {
      return postpone(state, next.start, next.end, "TS2389", f"Function implementation name must be '{named.text}'.")
    }
  }
  postpone(state, named.start, named.end, "TS2391", "Function implementation is missing or not immediately following the declaration.")
}

pure accessor_declaration_follows(state: scanner.Cursor) -> Bool {
  state.kind == .Word and state.text in ["class", "interface", "namespace", "module", "enum", "function", "var", "let", "const", "type", "import", "export", "declare", "abstract", "async"]
}

pure module_element_modifier(state: scanner.Cursor) -> scanner.Cursor? {
  return null unless state.kind == .Word and state.text in ["public", "private", "protected", "static"]
  let next = scanner.scan(state)
  return null when next.newline or next.kind != .Word
  return null unless next.text in ["class", "interface", "namespace", "module", "enum", "function", "abstract", "declare", "const", "let", "var", "type", "import"]
  scanner.scan(postpone(state, state.start, state.end, "TS1044", f"'{state.text}' modifier cannot appear on a module or namespace element."))
}

pure async_declaration_modifier(state: scanner.Cursor) -> scanner.Cursor? {
  return null unless state.kind == .Word and state.text == "async"
  let next = scanner.scan(state)
  return null when next.newline or next.kind != .Word
  let allowed = next.text in ["class", "enum", "interface", "namespace", "module"] or (next.text == "abstract" and scanner.scan(next).text == "class")
  return null unless allowed
  scanner.scan(postpone(state, state.start, state.end, "TS1042", "'async' modifier cannot be used here."))
}

type Misplaced = {cursor: scanner.Cursor, statements: List[model.FunctionStatement]}

pure misplaced_import(state: scanner.Cursor, depth: Int) -> Misplaced {
  let next = scanner.scan(state)
  let reported = "An import declaration can only be used at the top level of a namespace or module."
  if import_equals_ahead(state) and next.text != "type" {
    let binding = next
    var s = name_token(binding)
    s = expect(s, "=")
    if s.text == "require" and scanner.scan(s).text == "(" {
      let module = expect(expect(s, "require"), "(")
      return Misplaced(reject(module, false), []) when module.kind != .Quoted
      let closed = declaration_end(expect(scanner.scan(module), ")"))
      return Misplaced(postpone(closed, state.start, closed.previous_end, "TS1232", reported), [.MisplacedImportEquals(binding.text, module.text)])
    }
    return Misplaced(fail_token(s, "TS1003", "Identifier expected."), []) when s.kind != .Word
    var path = [s.text]
    s = name_token(s)
    while s.text == "." and s.diagnostics.is_empty() {
      s = expect(s, ".")
      if s.kind != .Word {
        s = fail_token(s, "TS1003", "Identifier expected.")
        break
      }
      path += [s.text]
      s = module_export_name(s)
    }
    let closed = declaration_end(s)
    var printed: model.FunctionStatement = .Erased([], .Named)
    if !state.context.namespace_body {
      var alias: model.ValueExpression = .ReadName(path[0])
      for part in path[1..] { alias = .PropertyAccess(alias, part) }
      printed = .Declaration(.Var, [model.Declarator(target: .NamePattern(binding.text), annotation: null, initializer: alias)])
    }
    Misplaced(postpone(closed, state.start, closed.previous_end, "TS1232", reported), [printed])
  } else if next.text == "type" or next.kind == .End {
    let entry = ambient_clause(state, depth + 1, .Quoted)
    Misplaced(postpone(entry, state.start, entry.previous_end, "TS1232", reported), [])
  } else {
    var s = next
    var phase = ""
    if import_phase(s) {
      phase = s.text
      s = scanner.scan(s)
    }
    var side_effect = false
    var parts = []
    if s.kind == .Quoted {
      side_effect = true
    } else {
      if s.text != "{" and s.text != "*" {
        let local = s
        s = name_token(s)
        parts += [local.text]
        if s.text == "," { s = expect(s, ",") }
      }
      if s.text == "*" {
        s = expect(s, "*")
        s = expect(s, "as")
        let local = s
        s = name_token(s)
        parts += ["* as " + local.text]
      } else if s.text == "{" {
        s = expect(s, "{")
        let names: List[Str] = collect {
          while s.diagnostics.is_empty() and s.text != "}" {
            var prefix = ""
            if type_modifier(s) { prefix = "type "; s = scanner.scan(s) }
            var local = s.text
            var original = ""
            s = string_export_name(s)
            if s.text == "as" {
              original = local
              s = expect(s, "as")
              local = s.text
              s = name_token(s)
            }
            yield prefix + (if original != "" and original != local { f"{original} as {local}" } else { local })
            break when s.text != ","
            s = expect(s, ",")
          }
        }
        let trailing = trailing_comma(s)
        s = expect(s, "}")
        parts += ["{ " + names.join(", ") + (if trailing { "," } else { "" }) + " }"]
      }
      s = expect(s, "from")
    }
    return Misplaced(fail_token(s, "TS1141", "String literal expected."), []) when s.kind != .Quoted
    let raw = s.text
    let single_quoted = raw.starts_with("'")
    let specifier = raw.byte_slice(1, raw.byte_len() - 2)
    let clause = import_attributes(scanner.scan(s))
    let closed = declaration_end(clause.cursor)
    Misplaced(postpone(closed, state.start, closed.previous_end, "TS1232", reported), [.MisplacedImport(model.BlockImport(parts:, specifier:, attributes: clause.text, single_quoted:, side_effect:, phase:))])
  }
}

pure misplaced_export_clause(state: scanner.Cursor, next: scanner.Cursor, depth: Int) -> Misplaced? {
  let reported = "An export declaration can only be used at the top level of a namespace or module."
  if next.text == "=" {
    let value = expression(scanner.scan(next), depth: depth + 1)
    let closed = declaration_end(value.cursor)
    return Misplaced(postpone(closed, state.start, closed.previous_end, "TS1231", "An export assignment must be at the top level of a file or module declaration."), [.ExportAssignment(value.value)])
  }
  if next.text == "default" {
    let head = scanner.scan(next)
    if head.text == "class" or (head.text == "abstract" and abstract_class_follows(head)) {
      let abstract = head.text == "abstract"
      let parsed = class_declaration(if abstract { scanner.scan(head) } else { head }, state.start, true, true, depth + 1, abstract:)
      let closed = expect(parsed.cursor, "}")
      return Misplaced(postpone(closed, state.start, state.end, "TS1184", "Modifiers cannot appear here."), [.LocalClass(parsed.name, parsed.declaration)])
    }
    if head.text != "function" and !(head.text == "async" and async_function_follows(head)) {
      let value = expression(head, depth: depth + 1)
      let closed = declaration_end(value.cursor)
      return Misplaced(postpone(closed, state.start, closed.previous_end, "TS1258", "A default export must be at the top level of a file or module declaration."), [.ExportDefaultValue(value.value)])
    }
    let entry = ambient_clause(state, depth + 1, .Quoted)
    return Misplaced(postpone(entry, state.start, entry.previous_end, "TS1258", "A default export must be at the top level of a file or module declaration."), [])
  }
  if next.text != "{" and next.text != "*" {
    let entry = ambient_clause(state, depth + 1, .Quoted)
    return Misplaced(postpone(entry, state.start, entry.previous_end, "TS1233", reported), [])
  }
  var s = next
  var star = false
  var star_name = ""
  var trailing = false
  let names: List[Str] = collect {
    if s.text == "*" {
      star = true
      s = expect(s, "*")
      if s.text == "as" {
        s = expect(s, "as")
        star_name = s.text
        s = string_export_name(s)
      }
    } else {
      s = expect(s, "{")
      while s.diagnostics.is_empty() and s.text != "}" {
        var prefix = ""
        if type_modifier(s) { prefix = "type "; s = scanner.scan(s) }
        var local = s.text
        var original = ""
        s = string_export_name(s)
        if s.text == "as" {
          original = local
          s = expect(s, "as")
          local = s.text
          s = string_export_name(s)
        }
        yield prefix + (if original != "" and original != local { f"{original} as {local}" } else { local })
        break when s.text != ","
        s = expect(s, ",")
      }
      trailing = trailing_comma(s)
      s = expect_token(s, "}")
    }
  }
  var specifier = ""
  var single_quoted = false
  var attributes = ""
  if s.text == "from" {
    s = expect(s, "from")
    return Misplaced(fail_token(s, "TS1141", "String literal expected."), []) when s.kind != .Quoted
    let raw = s.text
    single_quoted = raw.starts_with("'")
    specifier = raw.byte_slice(1, raw.byte_len() - 2)
    let clause = import_attributes(scanner.scan(s))
    attributes = clause.text
    s = declaration_end(clause.cursor)
  } else {
    return Misplaced(reject(s, false), []) when star
    s = declaration_end(s)
  }
  Misplaced(postpone(s, state.start, s.previous_end, "TS1233", reported), [.MisplacedExport(model.BlockExport(names:, specifier:, attributes:, single_quoted:, trailing:, star:, star_name:))])
}

pure export_declaration_follows(start: scanner.Cursor) -> Bool {
  return true when start.text == "@"
  var s = start
  while s.kind == .Word and s.diagnostics.is_empty() {
    return true when s.text in ["var", "let", "const", "function", "class", "enum"]
    return using_follows(s) when s.text == "using" or s.text == "await"
    if s.text in ["interface", "type", "defer", "source"] {
      let next = scanner.scan(s)
      return next.kind == .Word and !scanner.is_keyword(next.text) and !next.newline
    }
    if s.text in ["module", "namespace"] {
      let next = scanner.scan(s)
      return !next.newline and (next.kind == .Quoted or (next.kind == .Word and !scanner.is_keyword(next.text)))
    }
    if s.text in ["abstract", "accessor", "async", "declare", "private", "protected", "public", "readonly", "static"] {
      let next = scanner.scan(s)
      return false when next.newline
      return true when s.text == "declare" and next.text == "type"
      s = next
      continue
    }
    if s.text == "global" {
      let next = scanner.scan(s)
      return next.text == "{" or next.text == "export" or (next.kind == .Word and !scanner.is_keyword(next.text))
    }
    if s.text == "import" {
      let next = scanner.scan(s)
      return next.text in ["defer", "source", "*", "{"] or next.kind in [scanner.Quoted, scanner.Word]
    }
    if s.text == "export" {
      let next = scanner.scan(s)
      return true when next.text in ["=", "*", "{", "default", "as", "@"]
      if next.text == "type" {
        let after = scanner.scan(next)
        return after.text in ["*", "{"] or (after.kind == .Word and !scanner.is_keyword(after.text) and !after.newline)
      }
      s = next
      continue
    }
    return false
  }
  false
}

pure misplaced_declaration(state: scanner.Cursor, depth: Int) -> Misplaced? {
  return null unless state.text in ["declare", "export", "import", "namespace", "module"]
  let next = scanner.scan(state)
  if state.text == "import" {
    return null when next.text in ["(", ".", "<"]
    return misplaced_import(state, depth)
  }
  if state.context.block_depth > 0 and state.text == "declare" and next.kind == .Word and !next.newline and next.text == "export" {
    let marked = scanner.scan(postpone(state, state.start, state.end, "TS1184", "Modifiers cannot appear here."))
    if let inner = misplaced_declaration(marked, depth) { return Misplaced(inner.cursor, []) }
    return null
  }
  if state.text == "export" and clause_ahead(state, next, true) {
    return misplaced_export_clause(state, next, depth)
  }
  if state.text == "export" and !export_declaration_follows(next) {
    return Misplaced(fail_span(state, state.start, state.end, "TS1128", "Declaration or statement expected."), [])
  }
  let ambient = state.text == "declare"
  return null when ambient and (next.newline or !declaration_ahead(next))
  let item = if state.text in ["namespace", "module"] { state } else { next }
  let after = scanner.scan(item)
  if (item.text == "global" and ambient) or (item.text in ["namespace", "module"] and after.kind == .Quoted and !after.newline) {
    let entry = ambient_declaration(item, depth + 1).cursor
    return Misplaced(postpone(entry, state.start, entry.previous_end, "TS1234", "An ambient module declaration is only allowed at the top level in a file."), [])
  }
  if namespace_ahead(item) {
    let parsed = if ambient { ambient_declaration(item, depth + 1) } else { namespace_declaration(space_name(item), depth + 1) }
    let entry = parsed.cursor
    let kept = if ambient { [] } else { parsed.statements }
    return Misplaced(postpone(entry, state.start, entry.previous_end, "TS1235", "A namespace declaration is only allowed at the top level of a namespace or module."), kept)
  }
  return misplaced_declaration(next, depth) when ambient and next.text == "import"
  return null when item.start == state.start
  let modified = scanner.scan(postpone(state, state.start, state.end, "TS1184", "Modifiers cannot appear here."))
  return Misplaced(ambient_declaration(modified, depth + 1).cursor, []) when ambient
  let parsed = function_statement(modified, depth + 1)
  return Misplaced(parsed.cursor, []) when state.text != "export"
  let written: List[model.FunctionStatement] = collect {
    for child in parsed.statements {
      if child is .Declaration(_, _) or child is .LocalFunction(_) {
        yield .Exported(child)
      } else if let .LocalClass(name, declaration) = child {
        var copied = declaration
        copied.exported = true
        yield .LocalClass(name, copied)
      }
    }
  }
  Misplaced(parsed.cursor, written)
}

pure statement_compound_error(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Punctuation and state.diagnostics.is_empty() and state.text in operator_leads
  operator_text(state) in ["*=", "**=", "%=", "+=", "-=", "&=", "|=", "^=", "<<=", "&&=", "||=", "??="]
}

pure keyword_suggestion(text: Str) -> Str {
  let keywords = scanner.keyword_suggestions()
  if let found = suggest.closest(text, keywords) { return found }
  for keyword in keywords {
    if text.byte_len() > keyword.byte_len() + 2 and text.starts_with(keyword) {
      return keyword + " " + text.byte_slice(keyword.byte_len(), text.byte_len() - keyword.byte_len())
    }
  }
  ""
}

pure block_value(value: model.ValueExpression) -> Bool {
  value is .FunctionExpression(_) or value is .ClassExpression(_, _)
}

pure block_statement(statement: model.FunctionStatement) -> Bool {
  if let .Exported(inner) = statement { return block_statement(inner) }
  if let .Prefixed(_, inner) = statement { return block_statement(inner) }
  if statement is .NestedBlock(_) or statement is .Conditional(_, _) or statement is .IfElse(_, _, _) or statement is .While(_, _) or statement is .ForLoop(_, _, _, _) or statement is .ForEach(_, _, _, _) or statement is .Try(_, _, _) or statement is .With(_, _) or statement is .Labeled(_, _) or statement is .LocalFunction(_) { return true }
  if let .Evaluate(value) = statement { return block_value(value) }
  false
}

pure block_kind(kind: model.Kind) -> Bool {
  if let .ModuleStatement(_, inner) = kind { return block_statement(inner) }
  false
}

pure statement_ends_block(statement: model.FunctionStatement) -> Bool {
  if let .ReturnValue(value) = statement { return block_value(value) }
  if let .ThrowValue(value) = statement { return block_value(value) }
  if let .Reassign(_, value) = statement { return block_value(value) }
  block_statement(statement)
}

pure interface_statement_error(state: scanner.Cursor) -> scanner.Cursor {
  if state.text == "{" { return fail_token(state, "TS1438", "Interface must be given a name.") }
  fail_token(state, "TS2427", f"Interface name cannot be '{state.text}'.")
}

pure function_parameters(function: model.FunctionValue) -> List[model.Parameter] {
  collect {
    for binding in function.parameters {
      var target: model.SignatureType = .NamedType(["any"], [])
      if let annotation = binding.annotation { target = annotation }
      var name = ""
      let names = model.pattern_names(binding.target)
      if !names.is_empty() { name = names[0] }
      yield model.Parameter(name:, kind: binding.kind, target:)
    }
  }
}

pure overload_param_type(parameter: model.Parameter) -> model.SignatureType {
  var base = parameter.target
  if parameter.kind == .RestParameter {
    if let .ArrayType(inner) = base { base = inner }
  }
  if parameter.kind == .OptionalParameter {
    if let .UnionType(parts) = base {
      return base when model.NamedType(["undefined"], []) in parts
      return .UnionType([@parts, .NamedType(["undefined"], [])])
    }
    return .UnionType([base, .NamedType(["undefined"], [])])
  }
  base
}

pure overload_unmodeled_type(target: model.SignatureType) -> Bool {
  target is .FunctionType(_, _, _) or target is .ConstructorType(_, _, _, _) or target is .IndexedAccess(_, _) or target is .KeyOf(_) or target is .TupleType(_) or target is .ReadonlyType(_) or target is .IntersectionType(_) or target is .MappedType(_) or target is .ConditionalType(_, _, _, _) or target is .TypeQuery(_, _) or target is .TypeOfImport(_, _, _) or target is .ImportedType(_, _, _) or target is .UniqueSymbol or target is .ThisType or target is .InferType(_, _) or target is .TypePredicate(_, _) or target is .Assertion(_, _) or target is .TemplateType(_, _) or target is .LiteralTypeNode(_)
}

pure overload_named(source: model.SignatureType, target: model.SignatureType, erased: List[Str], known: Map[Bool], depth: Int) -> Bool {
  return false when depth > 8
  if let .ParenthesizedType(inner) = source { return overload_named(inner, target, erased, known, depth + 1) }
  if let .ParenthesizedType(inner) = target { return overload_named(source, inner, erased, known, depth + 1) }
  return true when source == target
  # TS2394 needs a demonstrated mismatch; a shape this comparison cannot model stays compatible.
  return true when overload_unmodeled_type(source) or overload_unmodeled_type(target)
  if let .NamedType(path, arguments) = target {
    return true when path.len() == 1 and !(path[0] in known)
    if path.len() == 1 and arguments.is_empty() {
      return true when path[0] == "any" or path[0] == "unknown"
      return true when path[0] in erased
    }
  }
  if let .NamedType(path, arguments) = source {
    return true when path.len() == 1 and !(path[0] in known)
    if path.len() == 1 and arguments.is_empty() {
      return true when path[0] == "any" or path[0] == "never"
      return true when path[0] in erased
      if path[0] == "undefined" {
        if let .NamedType(target_path, target_arguments) = target {
          if target_path.len() == 1 and target_arguments.is_empty() and target_path[0] == "void" { return true }
        }
      }
    }
  }
  if let .LiteralTypeNode(literal) = source {
    let primitive = match literal {
      model.StringLiteral(_) => "string"
      model.NumberLiteral(_) => "number"
      model.BooleanLiteral(_) => "boolean"
      model.NullLiteral => "null"
    }
    return overload_named(.NamedType([primitive], []), target, erased, known, depth + 1)
  }
  if let .UnionType(parts) = source {
    for part in parts {
      continue when overload_named(part, target, erased, known, depth + 1)
      return false
    }
    return true
  }
  if let .UnionType(parts) = target {
    for part in parts { return true when overload_named(source, part, erased, known, depth + 1) }
    return false
  }
  if let .NamedType(path, arguments) = source {
    if let .NamedType(target_path, target_arguments) = target {
      return false when path != target_path or arguments.len() != target_arguments.len()
      for i in range(arguments.len()) {
        continue when overload_named(arguments[i], target_arguments[i], erased, known, depth + 1)
        return false
      }
      return true
    }
    if let .ArrayType(item) = target {
      if path.len() == 1 and path[0] == "Array" and arguments.len() == 1 { return overload_named(arguments[0], item, erased, known, depth + 1) }
      return false
    }
    if let .ObjectType(_) = target { return false }
    return false
  }
  if let .ArrayType(item) = source {
    if let .ArrayType(target_item) = target { return overload_named(item, target_item, erased, known, depth + 1) }
    if let .NamedType(path, arguments) = target {
      if path.len() == 1 and path[0] == "Array" and arguments.len() == 1 { return overload_named(item, arguments[0], erased, known, depth + 1) }
    }
    return false
  }
  if let .ObjectType(members) = source {
    if let .ObjectType(target_members) = target {
      for item in target_members {
        if let .TypedProperty(name, optional, field) = item {
          var present: model.SignatureType? = null
          var optional_source = false
          for other in members {
            if let .TypedProperty(source_name, source_optional, source_type) = other {
              if source_name == name { present = source_type; optional_source = source_optional }
            }
          }
          if let found = present {
            return false when !optional and optional_source
            continue when overload_named(found, field, erased, known, depth + 1)
            return false
          }
          return false unless optional
        }
      }
      return true
    }
    if let .NamedType(path, arguments) = target {
      return true when path.len() == 1 and path[0] == "object" and arguments.is_empty()
    }
    return false
  }
  false
}

pure overload_compatible(overload: scanner.OverloadDecl, implementation: scanner.OverloadDecl, known: Map[Bool]) -> Bool {
  var erased: List[Str] = [parameter.name for parameter in overload.type_parameters]
  erased += [parameter.name for parameter in implementation.type_parameters]
  let source: List[model.SignatureType] = [overload_param_type(parameter) for parameter in implementation.parameters]
  let target: List[model.SignatureType] = [overload_param_type(parameter) for parameter in overload.parameters]
  let implementation_rest = !implementation.parameters.is_empty() and implementation.parameters[-1].kind == .RestParameter
  let overload_rest = !overload.parameters.is_empty() and overload.parameters[-1].kind == .RestParameter
  for i in range(target.len()) {
    var at = i
    if at >= source.len() {
      guard implementation_rest else { continue }
      at = source.len() - 1
    }
    continue when overload_named(target[i], source[at], erased, known, 0)
    return false
  }
  if !overload_rest and target.len() < source.len() {
    for i in range(target.len(), source.len()) {
      return false when implementation.parameters[i].kind == .RequiredParameter
    }
  }
  guard let overload_result = overload.result else { return true }
  guard let implementation_result = implementation.result else { return true }
  return true when overload_result is .NamedType(["void"], [])
  overload_named(implementation_result, overload_result, erased, known, 0) or overload_named(overload_result, implementation_result, erased, known, 0)
}

pure note_overload_decl(state: scanner.Cursor, name: Str, span: model.Span, type_parameters: List[model.TypeParameter], parameters: List[model.Parameter], result: model.SignatureType?) -> scanner.Cursor {
  return state when !state.context.record_sites or name == ""
  var s = state
  s.context.overload_decls += [scanner.OverloadDecl(name:, span:, type_parameters:, parameters:, result:)]
  s
}

pure settle_overload_decls(state: scanner.Cursor, name: Str, type_parameters: List[model.TypeParameter], parameters: List[model.Parameter], result: model.SignatureType?) -> scanner.Cursor {
  return state when !state.context.record_sites or name == ""
  var s = state
  let implementation = scanner.OverloadDecl(name:, span: model.Span(start: 0, end: 0), type_parameters:, parameters:, result:)
  var known: Map[Bool] = {primitive: true for primitive in predefined_types}
  for declared in s.context.declared_types.keys() { known[declared] = true }
  for global_name in s.context.global_types.keys() { known[global_name] = true }
  for parameter in type_parameters { known[parameter.name] = true }
  var remaining: List[scanner.OverloadDecl] = []
  for pending in s.context.overload_decls {
    guard pending.name == name else {
      remaining += [pending]
      continue
    }
    for parameter in pending.type_parameters { known[parameter.name] = true }
    if !overload_compatible(pending, implementation, known) { s.context.overload_errors += [pending.span] }
  }
  s.context.overload_decls = remaining
  s
}

pure function_statement(state: scanner.Cursor, depth: Int, exported = false, list_element = false) -> Block {
  return Block(reject(state, false), []) when depth >= 48
  if state.kind == .Punctuation and state.text in ["<", "=", ">", "|"] and merge_marker(state) {
    return Block(skip_merge_marker(fail_span(state, state.start, state.start + 7, "TS1185", "Merge conflict marker encountered.")), [])
  }
  if list_element and state.kind == .Punctuation and statement_compound_error(state) {
    return Block(fail_token(state, "TS1128", "Declaration or statement expected."), [])
  }
  if state.kind == .Word and state.text == "global" {
    let after = scanner.scan(state)
    if !after.newline and after.kind == .Word { return Block(fail_token(after, "TS1005", "';' expected."), []) }
  }
  var s = state
  return if_statement(s, depth) when s.text == "if"
  if s.kind == .Word and ((s.source.text.byte_at(s.end) ?? -1) in colon_bytes or (s.source.text.byte_at(s.end) ?? -1) >= 128) and identifier(s.text) and scanner.next_byte(s) == 58 and !(s.text == "await" and s.context.async_context not in [await_none, await_script]) { return labeled_statement(s, depth) }
  if s.kind == .Word and s.text in statement_modifiers {
    let after = scanner.scan(s)
    if after.kind == .Word and !after.newline and after.text not in declaration_starters {
      return Block(fail_token(s, "TS1128", "Declaration or statement expected."), [])
    }
    if after.kind == .Word and !after.newline and after.text in declaration_starters {
      let misplaced_namespace = after.text in ["namespace", "module"]
      let code = if misplaced_namespace { "TS1235" } else { "TS1184" }
      let message = if misplaced_namespace { "A namespace declaration is only allowed at the top level of a namespace or module." } else { "Modifiers cannot appear here." }
      return function_statement(scanner.scan(postpone(s, s.start, s.end, code, message)), depth, exported:, list_element:)
    }
  }
  if s.kind == .Word {
    if let misplaced = misplaced_declaration(s, depth) {
      return Block(misplaced.cursor, if misplaced.statements.is_empty() { [.Erased([], .Named)] } else { misplaced.statements })
    }
    return Block(fail_token(s, "TS1005", "'try' expected."), []) when s.text == "catch" or s.text == "finally"
    return while_statement(s, depth) when s.text == "while"
    return do_statement(s, depth) when s.text == "do"
    return for_statement(s, depth) when s.text == "for"
    return jump_statement(s) when s.text in ["break", "continue"]
    return switch_statement(s, depth) when s.text == "switch"
    return Block(fail_token(s, "TS1128", "Declaration or statement expected."), []) when s.text == "case" or s.text == "default" or s.text == ":"
  }
  if s.text == "{" {
    let nested = function_block(s, depth + 1)
    return Block(expect(nested.cursor, "}"), [.NestedBlock(suite(nested))])
  }
  return Block(expect(s, ";"), [.EmptyStatement]) when s.text == ";"
  if s.text == "," or (s.text == "?" and operator_text(s) == "?") or (s.text == "=" and operator_text(s) in ["=", "=>"]) {
    return Block(fail_token(s, "TS1128", "Declaration or statement expected."), [])
  }
  return with_statement(s, depth) when s.kind == .Word and s.text == "with"
  if (s.kind == .Word and s.text == "class") or (s.text == "abstract" and abstract_class_follows(s)) {
    let abstract = s.text == "abstract"
    let local = class_declaration(if abstract { scanner.scan(s) } else { s }, s.start, false, false, depth + 1, abstract:)
    let named = generated_class_name(local.cursor, local.name, local.declaration, false)
    return Block(expect(named.cursor, "}"), [.LocalClass(named.name, local.declaration)])
  }
  var statement = model.ReturnVoid
  if s.kind == .Word and (s.text == "enum" or (s.text == "const" and scanner.scan(s).text == "enum")) {
    let declared = enum_declaration(s, depth, false)
    let constant = s.text == "const"
    s = expect_token(declared.cursor, "}")
    let form: model.EnumKind = if constant { .ConstEnum } else { .Plain }
    return Block(s, [.EnumDeclaration(declared.name, declared.members, form)])
  }
  if s.text == "@" {
    let decorated = decorator_list(s, depth)
    s = decorated.cursor
    let abstract = s.text == "abstract" and abstract_class_follows(s)
    if abstract { s = scanner.scan(s) }
    if s.text != "class" {
      if s.text == "import" and import_equals_ahead(s) {
        let parsed = entity_import(s, exported, in_namespace: true)
        return Block(postpone(parsed.cursor, state.start, state.start + 1, "TS1206", "Decorators are not valid here."), parsed.statements)
      }
      if s.text == "using" {
        let after = scanner.scan(s)
        return Block(fail_token(after, "TS1134", "Variable declaration expected."), []) unless after.kind == .Word or after.text in ["{", "[", ";"] or after.kind == .End
        return function_statement(postpone(s, state.start, state.start + 1, "TS1206", "Decorators are not valid here."), depth + 1, exported:)
      }
      let skipped = fail_span(s, decorated.cursor.previous_end, decorated.cursor.previous_end + 1, "TS1146", "Declaration expected.")
      return Block(skipped, []) unless s.text in ["function", "enum", "interface", "var", "let", "const", "type", "namespace", "module", "async"]
      return function_statement(postpone(s, state.start, state.start + 1, "TS1206", "Decorators are not valid here."), depth + 1, exported:)
    }
    let local = class_declaration(s, s.start, false, false, depth + 1, abstract:)
    var declaration = local.declaration
    declaration.decorators = decorated.decorators
    let marked = note_class_decorators(local.cursor, decorated, local.name, local.declaration.elements)
    let named = generated_class_name(marked, local.name, declaration, false)
    return Block(expect(named.cursor, "}"), [.LocalClass(named.name, declaration)])
  }
  if (exported and s.kind == .Word and s.text in ["let", "const", "var"]) or (s.kind == .Word and s.text in ["let", "const", "var"] and lexical_or_var(s)) or ((s.text == "using" or s.text == "await") and using_follows(s)) {
    let declaration = variable_statement(s, depth, exported:)
    s = declaration.cursor
    return Block(expect(s, ";"), declaration.statements) when s.text == ";"
    return Block(s, declaration.statements) when s.newline or s.text == "}" or (s.kind == .End and s.context.function_depth == 0)
    return Block(fail_token(s, "TS1005", "';' expected."), []) when s.text == "=" and spelled(s, "=>")
    return Block(fail_token(s, "TS1005", "',' expected."), [])
  }
  if s.text == "function" or (s.text == "async" and async_function_follows(s)) {
    let asynchronous = s.text == "async"
    if asynchronous { s = expect(s, "async") }
    s = expect(s, "function")
    let star = s
    let generator = s.text == "*"
    if generator { s = expect(s, "*") }
    let name = s.text
    let named = s
    s = note_binding(binding_name(s), name)
    if name != "" { s = note_immutable(s, name, "function", s.context.scopes) }
    let function = function_value(s, .DeclarationForm, name, depth + 1, bodiless: true, asynchronous:, generator:)
    if !function.bodiless {
      var after = note_binding_function(function.cursor, name, function.value)
      after = settle_overload_decls(after, name, function.value.type_parameters, function_parameters(function.value), function.value.result)
      if name != "" { after = note_declared_site(after, name, model.Span(start: named.start, end: named.end), "function", after.context.scopes) }
      if name != "" { after.context.callables += [scanner.ScopedBinding(name:, scopes: after.context.scopes)] }
      if name != "" and function.value.parameters.is_empty() and name not in after.context.zero_functions { after.context.zero_functions += [name] }
      if void_annotation(function.value.result) or (function.value.result == null and empty_body(function.value.body)) {
        after = note_void_callable(after, name)
      }
      return Block(after, [.LocalFunction(function.value)])
    }
    s = note_binding_function(function.cursor, name, function.value)
    if name != "" { s.context.callables += [scanner.ScopedBinding(name:, scopes: s.context.scopes)] }
    if name != "" and function.value.parameters.is_empty() and name not in s.context.zero_functions { s.context.zero_functions += [name] }
    if generator { s = postpone(s, star.start, star.end, "TS1222", "An overload signature cannot be declared as a generator.") }
    if s.text == ";" { s = expect(s, ";") } else if !s.newline and s.text != "}" and s.kind != .End { s = fail_token(s, "TS1144", "'{' or ';' expected.") }
    let closed = overload_follows(s, named)
    let recorded = if function.value.result == null { implicit_result(closed, named.start, named.end) } else { closed }
    var overloaded = recorded
    if name != "" { overloaded = note_declared_site(overloaded, name, model.Span(start: named.start, end: named.end), "overload", overloaded.context.scopes) }
    overloaded = note_overload_decl(overloaded, name, model.Span(start: named.start, end: named.end), function.value.type_parameters, function_parameters(function.value), function.value.result)
    return Block(overloaded, [.OverloadSignature(name)])
  }
  if s.text == "try" {
    let opened = expect(s, "try")
    let body = function_block(if opened.text == "{" { opened } else { fail_token(opened, "TS1005", "'{' expected.") }, depth + 1)
    s = expect(body.cursor, "}")
    var handler: model.CatchClause? = null
    var cleanup: model.Suite? = null
    if s.text == "catch" {
      s = expect(s, "catch")
      var binding: model.Pattern? = null
      var fallback: model.ValueExpression? = null
      let catch_scopes = s.context.scopes
      if s.text == "(" {
        s = push_scope(s)
        let parameter = binding_pattern(expect(s, "("), depth + 1)
        binding = parameter.pattern
        s = parameter.cursor
        if let pat = binding { for bound_name in model.pattern_names(pat) { s = note_binding(s, bound_name) } }
        if s.text == ":" {
          let annotation_start = expect(s, ":").start
          let annotation = signature_type(expect(s, ":"), depth + 1)
          s = annotation.cursor
          if annotation.target not in [model.NamedType(["any"], []), model.NamedType(["unknown"], [])] {
            s = postpone(s, annotation_start, s.previous_end, "TS1196", "Catch clause variable type annotation must be 'any' or 'unknown' if specified.")
          }
        }
        if s.text == "=" {
          let eq = expect(s, "=")
          let initial = expression(eq, depth: depth + 1)
          fallback = initial.value
          s = postpone(initial.cursor, eq.start, initial.cursor.previous_end, "TS1197", "Catch clause variable cannot have an initializer.")
        }
        s = expect(s, ")")
      }
      let block = function_block(if s.text == "{" { s } else { fail_token(s, "TS1005", "'{' expected.") }, depth + 1)
      handler = model.CatchClause(binding:, body: suite(block), fallback:)
      s = expect(block.cursor, "}")
      s.context.scopes = catch_scopes
    }
    if s.text == "finally" {
      let opened_finally = expect(s, "finally")
      let block = function_block(if opened_finally.text == "{" { opened_finally } else { fail_token(opened_finally, "TS1005", "'{' expected.") }, depth + 1)
      cleanup = suite(block)
      s = expect(block.cursor, "}")
    }
    if handler == null and cleanup == null { s = fail_token(s, "TS1472", "'catch' or 'finally' expected.") }
    return Block(s, [.Try(suite(body), handler, cleanup)])
  }
  if s.text == "type" and scanner.scan(s).kind == .Word and !scanner.scan(s).newline {
    let alias = type_alias(s, false)
    s = alias.cursor
    statement = .LocalType(alias.name, alias.declaration)
  } else if s.text == "interface" and scanner.scan(s).kind == .Word and identifier(scanner.scan(s).text) and !scanner.scan(s).newline {
    let named_interface = scanner.scan(s)
    let name = named_interface.text
    if name != "" and name not in s.context.declared_types { s.context.declared_types[name] = true }
    let header = parse_type_parameters(type_name(scanner.scan(s), "TS2427", "Interface"), variance: true, constant: false, declaration: true)
    let parsed = interface_template(header, false)
    s = pop_type_params(expect(parsed.cursor, "}"), header)
    s = note_type_decl(s, name, model.Span(start: named_interface.start, end: named_interface.end), "interface")
    if let .TemplateInterface(template) = parsed.kind { statement = .LocalInterface(name, template) }
    return Block(s, [statement])
  } else if s.text in ["throw", "return"] {
    let keyword = s.text
    let keyword_token = s
    if keyword == "return" and s.context.static_block { s = postpone(s, s.start, s.end, "TS18041", "A 'return' statement cannot be used inside a class static block.") }
    if keyword == "return" and s.context.module_level { s = postpone(s, s.start, s.end, "TS1108", "A 'return' statement can only be used within a function body.") }
    s = expect(s, keyword)
    if keyword == "return" and (s.newline or s.kind == .End or s.text in [";", "}"]) {
      statement = .ReturnVoid
      if s.context.record_sites {
        s.context.return_sites = s.context.return_sites.push(model.ReturnSite(span: model.Span(start: keyword_token.start, end: keyword_token.end), owner: keyword_token.context.return_owner, annotation: keyword_token.context.return_annotation, generator: keyword_token.context.return_generator, kind: "return"))
      }
    } else if keyword == "throw" and s.newline {
      statement = .ThrowValue(.ReadName(""))
      s = postpone(s, keyword_token.end, keyword_token.end, "TS1142", "Line break not permitted here.")
    } else {
      if s.newline { s = reject(s, false); return Block(s, []) }
      let result = sequence(s, depth + 1)
      s = result.cursor
      statement = if keyword == "throw" { .ThrowValue(result.value) } else { .ReturnValue(result.value) }
      if keyword == "return" and s.context.record_sites {
        s.context.return_sites = s.context.return_sites.push(model.ReturnSite(span: model.Span(start: keyword_token.start, end: keyword_token.end), owner: keyword_token.context.return_owner, annotation: keyword_token.context.return_annotation, generator: keyword_token.context.return_generator, kind: "value", value: result.value, scopes: s.context.scopes, class_owner: keyword_token.context.class_owner, member_static: keyword_token.context.member_static))
      }
    }
  } else if s.kind == .Word and ((s.source.text.byte_at(s.end) ?? -1) in trivia_bytes or (s.source.text.byte_at(s.end) ?? -1) >= 128) and identifier(s.text) and scanner.assignment_follows(s) {
    let target = s.text
    let target_written = written_word(s)
    let written = s
    s = note_assign(s, target, model.Span(start: written.start, end: written.end))
    let right = expression(expect(written_name(name_token(s), .ReadName(target_written), s.start), "="), depth: depth + 1, expected: true)
    s = right.cursor
    statement = .Reassign(target_written, right.value)
    if s.text == "," {
      let listed = expression_statement(written)
      s = listed.cursor
      statement = .Evaluate(listed.value)
    }
  } else if s.kind == .Word and s.text == "debugger" {
    s = expect(s, "debugger")
    statement = .Debugger
  } else {
    let at = s
    let call = expression_statement(s)
    s = call.cursor
    statement = .Evaluate(call.value)
    if call.value is .ReadName("abstract") and abstract_statement_error(at) { s = fail_span(s, at.start, at.end, "TS1434", "Unexpected keyword or identifier.") }
  }
  let bare = if let .Evaluate(.ReadName(_)) = statement { true } else { false }
  let silent_declare = bare and state.text == "declare" and s.text not in [";", "}", "export", "using"] and !(s.text == "await" and using_follows(s)) and s.kind != .End
  if s.text == ";" or (!silent_declare and !s.newline and s.text != "}" and !(s.kind == .End and s.context.function_depth == 0)) {
    let punctuation = s.text in [":", "?", "|"] or s.end - s.start != s.text.byte_len() or (s.text == "=" and spelled(s, "=>"))
    s = if s.text == ";" {
      expect(s, ";")
    } else if bare and state.text in ["const", "let", "var"] {
      prepend_span(s, state.start, state.end, "TS1440", "Variable declaration not allowed at this location.")
    } else if s.text == "=" and statement is .LocalType(_, _) {
      fail_token(s, "TS1005", "';' expected.")
    } else if s.text == "=" and s.previous_end > 0 and (s.source.text.byte_at(s.previous_end - 1) ?? -1) == 125 and statement_ends_block(statement) {
      fail_token(s, "TS2809", "Declaration or statement expected. This '=' follows a block of statements, so if you intended to write a destructuring assignment, you might need to wrap the whole assignment in parentheses.")
    } else if bare and state.text == "interface" {
      interface_statement_error(s)
    } else if bare and s.kind in [scanner.Integer, scanner.Numeric] {
      leading_number_error(state, s)
    } else if bare and state.text == "is" {
      fail_span(s, state.start, s.start, "TS1228", "A type predicate is only allowed in return type position for functions and methods.")
    } else if bare and state.text in reserved_words {
      fail_token(s, "TS1005", "';' expected.")
    } else if bare and (state.text not in statement_modifier_words or state.text in ["async", "override"]) {
      let suggestion = keyword_suggestion(state.text)
      if suggestion != "" { fail_span(s, state.start, state.end, "TS1435", f"Unknown keyword or identifier. Did you mean '{suggestion}'?") } else { fail_span(s, state.start, state.end, "TS1434", "Unexpected keyword or identifier.") }
    } else if !s.source.name.ends_with(".tsx") and !bare and (punctuation or s.text == "{") {
      expect_syntax(s, ";")
    } else {
      fail_token(s, "TS1005", "';' expected.")
    }
  }
  Block(s, [statement])
}

type LegacyFunction = {cursor: scanner.Cursor, kind: model.Kind, annotation: Str, value: Str}

pure legacy_function(state: scanner.Cursor) -> LegacyFunction {
  # The generic export probe discards its parse when the general path takes over, so its speculative walks record no sites.
  legacy_function_probe({...state, context.record_sites: false})
}

pure legacy_function_probe(state: scanner.Cursor) -> LegacyFunction {
  let parsed = function_signature(state, true)
  let signature = parsed.signature
  var s = expect(parsed.cursor, "{")
  if s.text == "return" and s.diagnostics.is_empty() {
    if signature.type_parameters.len() != 1 or signature.parameters.len() != 1 {
      return LegacyFunction(cursor: reject(s, false), kind: .Identity, annotation: "", value: "")
    }
    let parameter = signature.type_parameters[0]
    let annotation = parameter.name
    let value = signature.parameters[0].name
    let target = model.NamedType([annotation], [])
    if parameter.constraint != null or parameter.fallback != null or signature.result != target or
      signature.parameters[0] != model.Parameter(value, .RequiredParameter, target) or value in ["eval", "arguments"] {
      s = reject(s, false)
    }
    s = expect(s, "return")
    if s.newline or s.text != value { s = reject(s, false) }
    s = expect(name_token(s), ";")
    if s.text != "}" { s = reject(s, false) }
    return LegacyFunction(cursor: s, kind: .Identity, annotation:, value:)
  }
  let body = function_body(s, signature)
  var end = body.cursor
  if end.text != "}" { end = reject(end, false) }
  LegacyFunction(cursor: end, kind: .ExportFunction(signature, body.body), annotation: "", value: "")
}

pure modifies_member(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word and state.text in member_modifiers
  let after = scanner.scan(state)
  return false when after.kind == .End or after.text in ["(", "=", ";", ":", "?", "!", "}", "<", ","]
  if state.text == "export" {
    return after.text == "@" or after.text == "[" or ellipsis_ahead(after) or (after.kind == .Word and after.text != "as") or after.kind in [scanner.Quoted, scanner.Integer, scanner.Numeric]
  }
  if state.text in ["get", "set"] {
    return after.text == "[" or after.text == "#" or after.kind in [scanner.Word, scanner.Quoted, scanner.Integer, scanner.Numeric]
  }
  return false when after.newline and state.text != "static"
  true
}

pure class_member_start(state: scanner.Cursor) -> Bool {
  return true when state.text == "@"
  var token = state
  var chosen: scanner.Cursor? = null
  while token.kind == .Word and token.text in modifier_kind_words {
    chosen = token
    return true when token.text in class_member_modifier_words
    token = scanner.scan(token)
  }
  return true when token.text == "*"
  var named = false
  if token.kind == .Word or token.kind in [scanner.Quoted, scanner.Integer, scanner.Numeric] {
    chosen = token
    token = scanner.scan(token)
  } else if token.text == "#" and scanner.scan(token).kind == .Word {
    named = true
    let name = scanner.scan(token)
    chosen = name
    token = scanner.scan(name)
  }
  return true when token.text == "["
  guard let picked = chosen else { return false }
  return true when named
  return true when picked.kind != .Word
  return true when picked.text in ["get", "set"]
  return true unless picked.text in class_member_keywords
  return true when token.text in ["(", "<", "!", ":", "=", "?"]
  token.text == ";" or token.text == "}" or token.kind == .End or token.newline
}

pure modifier_rank(text: Str) -> Int {
  return 1 when text in ["public", "private", "protected"]
  return 2 when text == "static"
  return 3 when text == "override"
  return 4 when text == "readonly"
  return 5 when text == "async"
  return 6 when text == "accessor"
  0
}

pure erase_type_arguments(state: scanner.Cursor, depth: Int) -> scanner.Cursor {
  var s = expect(state, "<")
  while s.diagnostics.is_empty() {
    let argument = signature_type(s, depth + 1)
    s = argument.cursor
    break when s.text != ","
    s = expect(s, ",")
  }
  expect(s, ">")
}

type Heritage = {cursor: scanner.Cursor, base: model.ValueExpression?, rest: List[model.HeritagePart], base_text: Str = ""}

pure optional_chain_ahead(state: scanner.Cursor) -> Bool {
  var s = state
  return false unless s.kind == .Word
  s = scanner.scan(s)
  while s.text == "." and scanner.scan(s).kind == .Word {
    s = scanner.scan(scanner.scan(s))
  }
  s.text == "?" and operator_text(s) == "?."
}

pure class_heritage(state: scanner.Cursor, depth: Int) -> Heritage {
  var s = state
  var base: model.ValueExpression? = null
  var rest: List[model.HeritagePart] = []
  var base_text = ""
  if s.text == "extends" {
    let keyword = s
    s = expect(s, "extends")
    if s.text == "implements" or (s.text == "{" and !heritage_object(s)) {
      s = postpone(s, keyword.end, keyword.end, "TS1097", "'extends' list cannot be empty.")
      rest += [model.HeritagePart(.Extends, .ReadName(""))]
    } else if s.text in ["void", "typeof", "delete", "+", "-", "!", "~", "++", "--"] {
      s = fail_token(s, "TS1109", "Expression expected.")
    } else {
      let base_start = s.start
      let parsed = expression(s, minimum: 100, depth: depth + 1)
      s = parsed.cursor
      if s.text == "<" { s = erase_type_arguments(s, depth) }
      base_text = s.source.text.byte_slice(base_start, s.previous_end - base_start)
      while s.text == "," and s.diagnostics.is_empty() {
        let another = scanner.scan(s)
        if another.text == "implements" or (another.text == "{" and !heritage_object(another)) {
          s = scanner.scan(postpone(s, s.start, s.end, "TS1009", "Trailing comma not allowed."))
          break
        }
        let extra = expression(another, minimum: 100, depth: depth + 1)
        s = extra.cursor
        if s.text == "<" { s = erase_type_arguments(s, depth) }
        rest += [model.HeritagePart(.Comma, extra.value)]
        s = postpone(s, another.start, s.previous_end, "TS1174", "Classes can only extend a single class.")
      }
      while s.text == "extends" and s.diagnostics.is_empty() {
        let again = s
        let extra = expression(expect(s, "extends"), minimum: 100, depth: depth + 1)
        s = extra.cursor
        if s.text == "<" { s = erase_type_arguments(s, depth) }
        rest += [model.HeritagePart(.Extends, extra.value)]
        s = postpone(s, again.start, again.end, "TS1172", "'extends' clause already seen.")
      }
      if s.text not in ["{", "implements"] {
        s = fail_token(s, "TS1005", "',' expected.")
      }
      base = parsed.value
    }
  }
  var implemented = false
  while s.text == "implements" and s.diagnostics.is_empty() {
    let keyword = s
    if implemented { s = postpone(s, s.start, s.end, "TS1175", "'implements' clause already seen.") }
    implemented = true
    s = expect(s, "implements")
    if s.text == "{" and !heritage_object(s) {
      s = postpone(s, keyword.end, keyword.end, "TS1097", "'implements' list cannot be empty.")
    } else {
      while s.diagnostics.is_empty() {
        if s.text == "{" {
          let start = s.start
          let parsed = expression(s, minimum: 100, depth: depth + 1)
          s = parsed.cursor
          if s.diagnostics.is_empty() { s = postpone(s, start, s.previous_end, "TS2500", "A class can only implement an identifier/qualified-name with optional type arguments.") }
        } else if optional_chain_ahead(s) {
          let start = s.start
          let parsed = expression(s, minimum: 100, depth: depth + 1)
          s = parsed.cursor
          if s.text == "<" { s = erase_type_arguments(s, depth) }
          s = postpone(s, start, s.previous_end, "TS2500", "A class can only implement an identifier/qualified-name with optional type arguments.")
        } else {
          let parsed = signature_type(s, depth + 1, conditional: false, dotted: false)
          s = parsed.cursor
        }
        if s.text != "," {
          if s.diagnostics.is_empty() and s.text not in ["{", "extends", "implements"] and s.kind != .End { s = fail_token(s, "TS1005", "',' expected.") }
          break
        }
        if scanner.scan(s).text in ["{", "extends"] {
          s = scanner.scan(postpone(s, s.start, s.end, "TS1009", "Trailing comma not allowed."))
          break
        }
        s = expect(s, ",")
      }
    }
    if s.text == "extends" and s.diagnostics.is_empty() {
      let late = s
      let parsed = expression(expect(s, "extends"), minimum: 100, depth: depth + 1)
      s = if base == null { postpone(parsed.cursor, late.start, late.end, "TS1173", "'extends' clause must precede 'implements' clause.") } else { postpone(parsed.cursor, late.start, late.end, "TS1172", "'extends' clause already seen.") }
      if s.text == "<" { s = erase_type_arguments(s, depth) }
      if base == null { base = parsed.value } else { rest += [model.HeritagePart(.Extends, parsed.value)] }
    }
  }
  Heritage(s, base, rest, base_text)
}

enum AccessorRole { Plain, Getter, Setter }

type PrivateMember = {name: Str, written: Str, static: Bool, role: AccessorRole, span: model.Span, method: Bool}

pure implicit_result(state: scanner.Cursor, start: Int, end: Int) -> scanner.Cursor {
  postpone(state, start, end, "TS7010", f"'{state.source.text.byte_slice(start, end - start)}', which lacks return-type annotation, implicitly has an 'any' return type.")
}

pure missing_implementation(state: scanner.Cursor, name: Str, start: Int, end: Int) -> scanner.Cursor {
  return postpone(state, start, end, "TS2390", "Constructor implementation is missing.") when name == "constructor"
  postpone(state, start, end, "TS2391", "Function implementation is missing or not immediately following the declaration.")
}

pure private_scope(state: scanner.Cursor, members: List[PrivateMember]) -> scanner.Cursor {
  var s = state
  var grouped: Map[List[PrivateMember]] = {}
  let order: List[Str] = collect {
    for member in members {
      if member.name not in grouped {
        grouped[member.name] = []
        yield member.name
      }
      grouped[member.name] = grouped[member.name] + [member]
    }
  }
  for name in order {
    let group = grouped[name]
    continue when group.len() < 2
    let statics = [member for member in group if member.static]
    let instances = [member for member in group if !member.static]
    for bucket in [statics, instances] {
      continue when bucket.len() < 2
      let methods = [member for member in bucket if member.method]
      let accessors = [member for member in bucket if member.role != .Plain]
      let pair = bucket.len() == 2 and accessors.len() == 2 and accessors[0].role != accessors[1].role
      if methods.len() == bucket.len() {
        for member in bucket { s = postpone(s, member.span.start, member.span.end, "TS2393", "Duplicate function implementation.") }
      } else if !pair {
        for member in bucket { s = postpone(s, member.span.start, member.span.end, "TS2300", f"Duplicate identifier '{member.written}'.") }
      }
    }
    if !statics.is_empty() and !instances.is_empty() {
      for member in group { s = postpone(s, member.span.start, member.span.end, "TS2804", f"Duplicate identifier '{member.written}'. Static and instance elements cannot share the same private name.") }
    }
  }
  let open = [reading for reading in s.context.private_uses if reading.name not in grouped]
  if s.context.class_depth <= 1 {
    for reading in open { s = postpone(s, reading.span.start, reading.span.end, "TS2339", f"Property '{reading.written}' does not exist.") }
  }
  s.context.private_uses = open
  s
}

pure property_index(statements: List[model.FunctionStatement]) -> Int {
  for index in range(statements.len()) {
    if let .Evaluate(value) = statements[index] {
      if let .Apply(callee, _) = value { return index + 1 when callee == .ReadName("super") }
    }
  }
  var index = 0
  for statement in statements {
    if let .Evaluate(value) = statement {
      return index unless value is .Scalar(.StringLiteral(_))
    } else {
      return index
    }
    index += 1
  }
  index
}

type ParsedClass = {cursor: scanner.Cursor, name: Str, declaration: model.ClassImplementation}

type NamedClass = {name: Str, cursor: scanner.Cursor}

pure decorated_class(declaration: model.ClassImplementation) -> Bool {
  !declaration.decorators.is_empty() or !declaration.export_decorators.is_empty() or [element for element in declaration.elements if !element.decorators.is_empty()] != []
}

pure generated_class_name(state: scanner.Cursor, name: Str, declaration: model.ClassImplementation, default_export: Bool) -> NamedClass {
  return NamedClass(name:, cursor: state) when name != "" or !decorated_class(declaration)
  let members = [element for element in declaration.elements if !element.decorators.is_empty()] != []
  return NamedClass(name:, cursor: state) when default_export and !members
  var s = state
  var number = 1
  while f"default_{number}" in s.source.text or f"default_{number}" in s.context.default_classes { number += 1 }
  let generated = f"default_{number}"
  s.context.default_classes += [generated]
  NamedClass(generated, s)
}

pure member_name_text(written: Str) -> Str {
  return written unless written.starts_with("\"") or written.starts_with("'")
  constants.decoded_string(written) ?? written
}

pure class_field_types(elements: List[model.ClassElement], properties: List[Str]) -> List[model.ClassFieldType] {
  var field_types: List[model.ClassFieldType] = []
  var constructor_types: List[model.ParameterBinding] = []
  for element in elements {
    if let .ConstructorBody(function) = element.kind { constructor_types = function.parameters }
  }
  for element in elements {
    if let .WrittenName(label) = element.name {
      continue when label == "" or label.starts_with("#")
      if let given = element.field_type {
        field_types += [model.ClassFieldType(name: label, static: element.static, target: given, parameters: [])]
      }
    }
  }
  for property_name in properties {
    var target: model.SignatureType = .NamedType(["any"], [])
    for parameter in constructor_types {
      if let .NamePattern(bound) = parameter.target {
        if model.plain_name(bound) == model.plain_name(property_name) {
          if let annotation = parameter.annotation { target = annotation }
        }
      }
    }
    field_types += [model.ClassFieldType(name: property_name, static: false, target:, parameters: [])]
  }
  field_types
}

pure class_declaration(state: scanner.Cursor, start: Int, exported: Bool, default_export: Bool, depth: Int, abstract = false, ambient = false) -> ParsedClass {
  var s = expect(state, "class")
  var name = ""
  let heritage_first = s.text == "extends" or (s.text == "implements" and scanner.scan(s).kind == .Word)
  if s.kind == .Word and !heritage_first and s.text not in ["{", "<"] {
    name = s.text
    let named = s
    if name == "unknown" {
      s = postpone(scanner.scan(s), named.start, named.end, "TS2414", "Class name cannot be 'unknown'.")
    } else if name in strict_reserved {
      s = postpone(scanner.scan(s), named.start, named.end, "TS1213", f"Identifier expected. '{name}' is a reserved word in strict mode. Class definitions are automatically in strict mode.")
    } else if !identifier(name) {
      s = fail_token(named, "TS1005", "'{' expected.")
    } else {
      s = note_binding(name_token(s), name)
      if name != "" { s = note_immutable(s, name, "class", s.context.scopes) }
      if name != "" { s = note_declared_site(s, name, model.Span(start: named.start, end: named.end), "class", s.context.scopes) }
      if name != "" { s = note_type_decl(s, name, model.Span(start: named.start, end: named.end), "class") }
      if name != "" { s.context.declared_types[name] = true }
      if name != "" { s.context.callables += [scanner.ScopedBinding(name:, scopes: s.context.scopes)] }
      if !s.context.bound.is_empty() { s.context.bound += [name] }
      if !ambient and name in ["eval", "arguments"] {
        s = postpone(s, named.start, named.end, "TS1210", f"Code contained in a class is evaluated in JavaScript's strict mode which does not allow this use of '{name}'. For more information, see https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Strict_mode.")
      }
    }
  }
  if name == "" and !default_export {
    s = postpone(s, start, start + (if exported { 6 } else { 5 }), "TS1211", "A class declaration without the 'default' modifier must have a name.")
  }
  let generic = parse_type_parameters(s, depth: depth + 1, variance: true)
  let heritage = class_heritage(generic.cursor, depth)
  s = expect_token(heritage.cursor, "{")
  let member_kind = if heritage.base == null { super_base_member } else { super_derived_member }
  let constructor_kind = if heritage.base == null { super_base_constructor } else if heritage.base == .Scalar(.NullLiteral) { super_null_constructor } else { super_derived_constructor }
  var pending = ""
  var pending_static = false
  var pending_start = 0
  var pending_end = 0
  var constructors: List[model.Span] = []
  let outer_uses = s.context.private_uses
  s.context.private_uses = []
  s.context.class_depth += 1
  s.context.brace_lists += 1
  s.context.class_owner = start
  var private_names: List[PrivateMember] = []
  var properties = []
  var unterminated = false
  let written_elements: List[model.ClassElement] = collect {
    while s.text != "}" and s.kind != .End and s.diagnostics.is_empty() {
      if s.text == ";" {
        s = expect(s, ";")
        if !unterminated { yield model.ClassElement(name: .WrittenName(""), static: false, kind: .EmptyMember) }
        unterminated = false
        continue
      }
      if s.kind == .Punctuation and s.text in ["<", "=", ">", "|"] and merge_marker(s) {
        s = fail_span(s, s.start, s.start + 7, "TS1185", "Merge conflict marker encountered.")
        break
      }
      if !class_member_start(s) {
        s = fail_span(s, s.start, s.end, "TS1068", "Unexpected token. A constructor, method, accessor, or property was expected.")
        break
      }
      unterminated = true
      let member_start = s.start
      if s.context.super_kind != state.context.super_kind { s.context.super_kind = state.context.super_kind }
      if s.context.super_key_call != state.context.super_key_call { s.context.super_key_call = state.context.super_key_call }
      if s.context.super_key_property != state.context.super_key_property { s.context.super_key_property = state.context.super_key_property }
      var is_static = false
      var erased = false
      var constant = false
      var role: AccessorRole = .Plain
      var access_seen = false
      var member_modifier_seen = false
      var overriding = false
      var async_at: model.Span? = null
      var printed_modifiers = []
      var highest = 0
      var seen = []
      var abstract_at: model.Span? = null
      var accessor_at: model.Span? = null
      var declare_at: model.Span? = null
      var static_at: model.Span? = null
      let decorated_at = s.start
      let decorated = decorator_list(s, depth + 1)
      let {decorators, positions: decorator_sites, ..} = decorated
      s = decorated.cursor
      let decorated_end = s.previous_end
      let modifiers = s
      while modifies_member(s) and s.diagnostics.is_empty() {
        let word = s.text
        if word in ["public", "private", "protected", "readonly", "override", "static", "accessor"] { member_modifier_seen = true }
        if word == "export" and member_modifier_seen {
          let after = scanner.scan(s)
          let export_follows = after.text == "@" or after.text == "[" or ellipsis_ahead(after) or after.kind in [scanner.Word, scanner.Quoted, scanner.Integer, scanner.Numeric]
          break unless export_follows
        }
        break when word == "static" and scanner.scan(s).text == "{"
        break when word == "static" and "static" in seen
        if word == "abstract" {
          if "abstract" in seen {
            s = postpone(s, s.start, s.end, "TS1030", "'abstract' modifier already seen.")
          } else if "override" in seen {
            s = postpone(s, s.start, s.end, "TS1029", "'abstract' modifier must precede 'override' modifier.")
          } else if "accessor" in seen {
            s = postpone(s, s.start, s.end, "TS1029", "'abstract' modifier must precede 'accessor' modifier.")
          } else {
            for barred in ["static", "private", "async"] {
              if barred in seen { s = postpone(s, s.start, s.end, "TS1243", f"'{barred}' modifier cannot be used with 'abstract' modifier.") }
            }
          }
          abstract_at = model.Span(start: s.start, end: s.end)
          seen += [word]
          s = expect(s, word)
        } else if word in stray_modifiers {
          if word == "export" { printed_modifiers += [word] }
          s = if word == "const" { constant = true; s } else if word == "export" and scanner.scan(s).text == "[" and index_ahead(scanner.scan(s)) { postpone(s, s.start, s.end, "TS1071", "'export' modifier cannot appear on an index signature.") } else if word == "export" { postpone(s, s.start, s.end, "TS1031", "'export' modifier cannot appear on class elements of this kind.") } else { postpone(s, s.start, s.end, "TS1274", f"'{word}' modifier can only appear on a type parameter of a class, interface or type alias") }
          s = scanner.scan(s)
        } else if word in ["get", "set"] {
          role = if word == "get" { .Getter } else { .Setter }
          s = expect(s, word)
          break
        } else {
          let rank = modifier_rank(word)
          if "abstract" in seen and word in ["static", "async"] {
            s = postpone(s, s.start, s.end, "TS1243", f"'{word}' modifier cannot be used with 'abstract' modifier.")
          } else if "abstract" in seen and rank == 1 {
            s = postpone(s, s.start, s.end, "TS1029", f"'{word}' modifier must precede 'abstract' modifier.")
          } else if word == "accessor" and "readonly" in seen {
            s = postpone(s, s.start, s.end, "TS1243", "'accessor' modifier cannot be used with 'readonly' modifier.")
          } else if word == "accessor" and "declare" in seen {
            s = postpone(s, s.start, s.end, "TS1243", "'declare' modifier cannot be used with 'accessor' modifier.")
          } else if word == "accessor" and "async" in seen {
            s = postpone(s, s.start, s.end, "TS1243", "'async' modifier cannot be used with 'accessor' modifier.")
          } else if word in ["readonly", "declare", "async"] and "accessor" in seen {
            s = postpone(s, s.start, s.end, "TS1243", f"'{word}' modifier cannot be used with 'accessor' modifier.")
          } else if word == "declare" and "abstract" in seen {
            s = postpone(s, s.start, s.end, "TS1029", "'declare' modifier must precede 'abstract' modifier.")
          } else if rank == 1 and access_seen {
            s = postpone(s, s.start, s.end, "TS1028", "Accessibility modifier already seen.")
          } else if word in seen {
            s = postpone(s, s.start, s.end, "TS1030", f"'{word}' modifier already seen.")
          } else if rank != 0 and rank < highest {
            var blocker = ""
            for earlier in seen {
              if blocker == "" and modifier_rank(earlier) > rank { blocker = earlier }
            }
            s = postpone(s, s.start, s.end, "TS1029", f"'{word}' modifier must precede '{blocker}' modifier.")
          }
          seen += [word]
          if rank > highest { highest = rank }
          if rank == 1 { access_seen = true }
          if word == "static" { is_static = true; static_at = model.Span(start: s.start, end: s.end) }
          if word == "declare" { erased = true; declare_at = model.Span(start: s.start, end: s.end) }
          if word == "accessor" { accessor_at = model.Span(start: s.start, end: s.end) }
          if word == "override" { overriding = true }
          if word == "async" { async_at = model.Span(start: s.start, end: s.end) }
          if word in ["static", "async", "accessor"] { printed_modifiers += [word] }
          s = expect(s, word)
        }
      }
      break unless s.diagnostics.is_empty()
      s.context.member_static = is_static
      if s.kind == .Word and s.text == "static" and scanner.scan(s).text == "{" {
        if ambient { s = reject(s, false); break }
        if !decorators.is_empty() { s = postpone(s, decorated_at, decorated_end, "TS1206", "Decorators are not valid here.") }
        if !seen.is_empty() { s = postpone(s, modifiers.start, modifiers.end, "TS1184", "Modifiers cannot appear here.") }
        if pending != "" {
          s = missing_implementation(s, pending, pending_start, pending_end)
          pending = ""
        }
        let outer = s
        let inside = {...scanner.scan(s),
          context: {...s.context,
            super_kind: member_kind, super_key_call: false, super_key_property: false,
            async_context: await_static, yield_context: yield_none, static_block: true, module_level: false,
            function_depth: 0, loop_depth: 0, switch_depth: 0, labels: [], loop_labels: [],
            member_static: true,
          },
        }
        let block = function_block(inside, depth + 1, var_scope: true)
        s = expect_token(block.cursor, "}")
        s = {...s,
          context: {...s.context,
            super_key_call: outer.context.super_key_call, super_key_property: outer.context.super_key_property,
            async_context: outer.context.async_context, yield_context: outer.context.yield_context,
            static_block: outer.context.static_block, module_level: outer.context.module_level,
            function_depth: outer.context.function_depth, loop_depth: outer.context.loop_depth,
            switch_depth: outer.context.switch_depth, labels: outer.context.labels, loop_labels: outer.context.loop_labels,
            member_static: outer.context.member_static,
          },
        }
        yield model.ClassElement(name: .WrittenName(""), static: true, kind: .StaticBlock(suite(block)))
        unterminated = false
        continue
      }
      if s.text == "[" and index_ahead(s) {
        guard role == .Plain else { s = reject(s, false); break }
        if pending != "" {
          s = missing_implementation(s, pending, pending_start, pending_end)
          pending = ""
        }
        if !decorators.is_empty() { s = postpone(s, decorated_at, decorated_end, "TS1206", "Decorators are not valid here.") }
        let misplaced = [modifier for modifier in seen if modifier not in ["static", "readonly"]]
        if !misplaced.is_empty() { s = postpone(s, modifiers.start, modifiers.end, "TS1071", f"'{misplaced[0]}' modifier cannot appear on an index signature.") }
        s = index_signature(s, false, depth + 1).cursor
        if s.text != ";" and s.text != "}" and s.kind != .End and !s.newline and s.diagnostics.is_empty() { s = fail_token(s, "TS1005", "';' expected.") }
        continue
      }
      if s.text == "@" and !seen.is_empty() {
        let late = decorator_list(s, depth + 1)
        s = fail_span(late.cursor, s.start, late.cursor.previous_end, "TS1436", "Decorators must precede the name and all keywords of property declarations.")
      }
      if s.text != "[" { s.context.super_kind = member_kind }
      if s.text == "*" and role != .Plain { s = reject(s, false); break }
      let star = s
      let generator = s.text == "*"
      if generator { s = expect(s, "*") }
      if constant { s = postpone(s, s.start, s.end, "TS1248", "A class member cannot have the 'const' keyword.") }
      var at = s
      var element_name = model.WrittenName("")
      var written = ""
      var identity = ""
      var private_member: model.Span? = null
      if s.text == "[" {
        let {context: {super_key_call: outer_call_key, super_key_property: outer_property_key, ..}, ..} = s
        var opening = expect(s, "[")
        opening.context.super_key_call = true
        opening.context.super_key_property = true
        let computed = expression(opening, depth: depth + 1)
        element_name = .ComputedName(computed.value)
        s = expect(computed.cursor, "]")
        s.context.super_key_call = outer_call_key
        s.context.super_key_property = outer_property_key
        s.context.super_kind = member_kind
      } else if s.text == "#" {
        let hash = s
        let named = private_name(s)
        if !named.diagnostics.is_empty() { s = reject(hash, false); break }
        written = private_written(named)
        identity = "#" + named.text
        element_name = .WrittenName(written)
        s = scanner.scan(named)
        for modifier in seen {
          if modifier in ["public", "private", "protected"] {
            s = postpone(s, modifiers.start, modifiers.end, "TS18010", "An accessibility modifier cannot be used with a private identifier.")
          } else if modifier in ["abstract", "declare"] {
            s = postpone(s, modifiers.start, modifiers.end, "TS18019", f"'{modifier}' modifier cannot be used with a private identifier.")
          }
        }
        if named.text == "constructor" { s = postpone(s, hash.start, named.end, "TS18012", "'#constructor' is a reserved word.") }
        private_member = model.Span(start: hash.start, end: named.end)
        at.end = named.end
      } else if s.kind in [scanner.Word, scanner.Quoted, scanner.Integer, scanner.Numeric] {
        let escaped_word = s.kind == .Word and s.end - s.start != s.text.byte_len()
        written = if escaped_word { s.source.text.byte_slice(s.start, s.end - s.start) } else { s.text }
        identity = written
        element_name = .WrittenName(written)
        s = scanner.scan(s)
      } else if s.text == "@" or !decorators.is_empty() {
        s = if !decorators.is_empty() or s.text == "}" { fail_span(s, s.previous_end, s.previous_end, "TS1146", "Declaration expected.") } else { reject(s, false) }
        break
      } else if generator {
        s = fail_token(s, "TS1003", "Identifier expected.")
        break
      } else {
        s = if !seen.is_empty() { fail_span(s, s.previous_end, s.previous_end, "TS1146", "Declaration expected.") } else { fail_span(s, modifiers.start, modifiers.end, "TS1068", "Unexpected token. A constructor, method, accessor, or property was expected.") }
        break
      }
      let element_span = model.Span(start: at.start, end: s.previous_end)
      if overriding and heritage.base == null and name != "" {
        s = postpone(s, at.start, at.end, "TS4112", f"This member cannot have an 'override' modifier because its containing class '{name}' does not extend another class.")
      } else if overriding and heritage.base != null and s.context.record_sites and identity != "" {
        s.context.override_sites += [model.OverrideSite(span: model.Span(start: at.start, end: at.end), owner: start, name: identity, static: is_static)]
      }
      if written == "constructor" and s.text not in ["(", "<"] { s = fail_token(s, "TS1005", "'(' expected.") }
      var optional = false
      var definite: model.Span? = null
      if s.text == "?" {
        optional = true
        s = expect(s, "?")
      } else if s.text == "!" {
        definite = model.Span(start: s.start, end: s.end)
        s = expect(s, "!")
      }
      if let span = private_member {
        private_names += [PrivateMember(name: identity, written:, static: is_static, role:, span:, method: role == .Plain and (s.text == "(" or s.text == "<"))]
      }
      if s.text == "(" or s.text == "<" {
        let named_constructor = member_name_text(written) == "constructor"
        if is_static and named_constructor and static_at != null { s = postpone(s, static_at.start, static_at.end, "TS1089", "'static' modifier cannot appear on a constructor declaration.") }
        let building = !is_static and role == .Plain and named_constructor
        if let marker = accessor_at { s = postpone(s, marker.start, marker.end, "TS1275", "'accessor' modifier can only appear on a property declaration.") }
        if let marker = abstract_at {
          if building {
            s = postpone(s, marker.start, marker.end, "TS1242", "'abstract' modifier can only appear on a class, method, or property declaration.")
          } else if !abstract {
            s = postpone(s, marker.start, marker.end, "TS1244", "Abstract methods can only appear within an abstract class.")
          }
        }
        if erased and declare_at != null { s = postpone(s, declare_at.start, declare_at.end, "TS1031", "'declare' modifier cannot appear on class elements of this kind.") }
        if role != .Plain and named_constructor {
          s = postpone(s, at.start, at.end, "TS1341", "Class constructor may not be an accessor.")
        }
        let mark = s.deferred.len()
        let opening = s
        var method = function_value(s, .MethodForm, written, depth + 1, super_kind: if building { constructor_kind } else { member_kind }, bodiless: true, asynchronous: async_at != null and role == .Plain and !building, generator:)
        if async_at != null and (role != .Plain or building) {
          var changed = method.value
          changed.asynchronous = true
          method.value = changed
        }
        s = method.cursor
        if !decorators.is_empty() and building {
          s = postpone(s, decorated_at, decorated_end, "TS1206", "Decorators are not valid here.")
        } else if !decorators.is_empty() and method.bodiless {
          s = if role == .Plain { postpone(s, decorated_at, decorated_end, "TS1249", "A decorator can only decorate a method implementation, not an overload.") } else { postpone(s, decorated_at, decorated_end, "TS1206", "Decorators are not valid here.") }
        }
        if ambient and s.diagnostics.is_empty() {
          if !method.bodiless { s = postpone(s, method.body_start, method.body_start + 1, "TS1183", "An implementation cannot be declared in ambient contexts.") }
          if generator { s = postpone(s, star.start, star.end, "TS1221", "Generators are not allowed in an ambient context.") }
          if async_at != null { s = reject(at, false) }
          continue unless method.bodiless
          if !building and role == .Plain and method.value.result == null and "private" not in seen and !s.source.text.byte_slice(at.start, at.end - at.start).starts_with("#") { s = implicit_result(s, at.start, at.end) }
          if building {
            yield model.ClassElement(name: element_name, static: false, kind: .ConstructorBody(method.value), modifiers: printed_modifiers)
          } else if role == .Plain {
            yield model.ClassElement(name: element_name, static: is_static, kind: .InstanceMethod(method.value), decorators:, modifiers: printed_modifiers, decorator_sites:)
          } else if role == .Getter {
            yield model.ClassElement(name: element_name, static: is_static, kind: .GetAccessor(method.value), decorators:, modifiers: printed_modifiers, decorator_sites:)
          } else {
            yield model.ClassElement(name: element_name, static: is_static, kind: .SetAccessor(method.value), decorators:, modifiers: printed_modifiers, decorator_sites:)
          }
          s = member_body_end(s, role != .Plain)
          continue
        }
        if building and generator { s = postpone_at(s, mark, at.start, at.end, "TS1368", "Class constructor may not be a generator.") }
        if let marker = async_at {
          if role != .Plain {
            s = postpone_at(s, mark, marker.start, marker.end, "TS1042", "'async' modifier cannot be used here.")
          } else if building {
            s = postpone_at(s, mark, marker.start, marker.end, "TS1089", "'async' modifier cannot appear on a constructor declaration.")
          }
        }
        if building and constructor_kind == super_derived_constructor and !method.bodiless and !method.calls_super {
          s = postpone_at(s, mark, at.start, at.end, "TS2377", "Constructors for derived classes must contain a 'super' call.")
        }
        if role != .Plain {
          if !method.bodiless or abstract_at != null {
            s = accessor_grammar(s, at, first_parameter(opening), method.value, role == .Getter)
            if s.context.record_sites and role == .Getter and !method.bodiless and !throwing_body(method.value.body) {
              s.context.accessor_sites += [model.AccessorSite(span: model.Span(start: at.start, end: at.end), body_start: method.body_start)]
            }
          } else if s.text != ";" and s.text != "}" and s.kind != .End and !s.newline {
            s = fail_token(s, "TS1005", "'{' expected.")
          } else {
            let last = if s.text == ";" { s.start } else { s.previous_end - 1 }
            s = postpone(s, last, last + 1, "TS1005", "'{' expected.")
            if s.text == ";" { s = expect(s, ";") }
          }
        }
        if abstract_at != null {
          if generator { s = reject(s, false) }
          if !method.bodiless and role != .Plain {
            s = postpone_at(s, mark, at.start, at.end, "TS1318", "An abstract accessor cannot have an implementation.")
          } else if !method.bodiless {
            s = postpone_at(s, mark, at.start, at.end, "TS1245", f"Method '{s.source.text.byte_slice(at.start, at.end - at.start)}' cannot have an implementation because it is marked abstract.")
          }
          if method.bodiless {
            if pending != "" and role == .Plain and identity == pending {
              pending = ""
            } else if pending != "" and role == .Plain {
              s = missing_implementation(s, pending, pending_start, pending_end)
              pending = ""
            }
            if pending != "" { s = reject(s, false) }
            if role == .Plain and method.value.result == null { s = implicit_result(s, at.start, at.end) }
            s = member_body_end(s, role != .Plain)
            continue
          }
        }
        let tracked = identity != "" and role == .Plain
        let overload = method.bodiless and role == .Plain
        if overload and generator and !building {
          s = postpone(s, star.start, star.end, "TS1222", "An overload signature cannot be declared as a generator.")
        }
        if overload and !building and role == .Plain and method.value.result == null { s = implicit_result(s, at.start, at.end) }
        let optional_signature = overload and optional
        if pending != "" and !optional_signature and !(overload and tracked and identity == pending and is_static == pending_static) {
          if tracked and identity == pending {
            if is_static != pending_static {
              s = postpone(s, at.start, at.end, if pending_static { "TS2387" } else { "TS2388" }, if pending_static { "Function overload must be static." } else { "Function overload must not be static." })
            }
          } else if !overload and tracked and pending != "constructor" and identity != "constructor" {
            s = postpone(s, at.start, at.end, "TS2389", f"Function implementation name must be '{pending}'.")
          } else {
            s = missing_implementation(s, pending, pending_start, pending_end)
          }
          pending = ""
        }
        if overload and tracked and !optional_signature and pending == "" {
          pending = identity
          pending_static = is_static
          pending_start = at.start
          pending_end = at.end
        }
        if overload {
          s = member_body_end(s, false)
        }
        unterminated = overload
        if overload {
          continue
        } else if building {
          constructors += [model.Span(start: at.start, end: at.end)]
          var function = method.value
          if !method.properties.is_empty() {
            properties = method.properties
            if let .ArrowBlock(body) = function.body {
              let index = property_index(body.statements)
              let assigned = [model.Evaluate(.Assignment(.PropertyAccess(.ReadName("this"), property), .Assign, .ReadName(property))) for property in properties]
              var filled = body
              filled.statements = [@body.statements[..index], @assigned, @body.statements[index..]]
              function.body = .ArrowBlock(filled)
            }
          }
          let kept = if "export" in printed_modifiers { [] } else { printed_modifiers }
          yield model.ClassElement(name: element_name, static: false, kind: .ConstructorBody(function), modifiers: kept)
        } else {
          if s.context.record_sites and !ambient and s.diagnostics.is_empty() {
            if let .WrittenName(label) = element_name {
              if label != "" and !label.starts_with("#") {
                let kind = if role == .Getter { "get" } else if role == .Setter { "set" } else { "method" }
                s.context.member_sites = s.context.member_sites.push(model.MemberSite(span: model.Span(start: at.start, end: at.end), name: label, kind:, static: is_static, owner: start))
              }
            }
          }
          if role == .Getter {
            s = note_member_decorators(s, decorated)
            yield model.ClassElement(name: element_name, static: is_static, kind: .GetAccessor(method.value), decorators:, modifiers: printed_modifiers, decorator_sites:)
          } else if role == .Setter {
            s = note_member_decorators(s, decorated)
            yield model.ClassElement(name: element_name, static: is_static, kind: .SetAccessor(method.value), decorators:, modifiers: printed_modifiers, decorator_sites:)
          } else {
            s = note_member_decorators(s, decorated)
            yield model.ClassElement(name: element_name, static: is_static, kind: .InstanceMethod(method.value), decorators:, modifiers: printed_modifiers, decorator_sites:)
          }
        }
      } else {
        if role != .Plain or generator { s = fail_token(s, "TS1005", "'(' expected.") }
        if let .ComputedName(computed_name) = element_name {
          if mapped_type_property(computed_name) {
            s = postpone(s, element_span.start, element_span.end, "TS7061", "A mapped type may not declare properties or methods.")
          } else if !computed_key_literal(computed_name) and !computed_key_entity(computed_name) {
            s = postpone(s, element_span.start, element_span.end, "TS1166", "A computed property name in a class property declaration must have a simple literal type or a 'unique symbol' type.")
          }
        }
        if let marker = async_at { s = postpone(s, marker.start, marker.end, "TS1042", "'async' modifier cannot be used here.") }
        if let marker = abstract_at {
          if !abstract { s = postpone(s, marker.start, marker.end, "TS1253", "Abstract properties can only appear within an abstract class.") }
          if s.text == "=" { s = postpone(s, at.start, at.end, "TS1267", f"Property '{s.source.text.byte_slice(at.start, at.end - at.start)}' cannot have an initializer because it is marked abstract.") }
        }
        if member_name_text(written) == "constructor" {
          s = postpone(s, at.start, at.end, "TS18006", "Classes may not have a field named 'constructor'.")
        }
        if pending != "" {
          s = missing_implementation(s, pending, pending_start, pending_end)
          pending = ""
        }
        var typed = false
        var field_type: model.SignatureType? = null
        if s.text == ":" {
          let mark = s.deferred.len()
          let annotation = signature_type(expect(s, ":"), depth + 1)
          s = annotation.cursor
          typed = true
          field_type = annotation.target
          if is_static and name != "" and written != "" and void_callable_type(annotation.target) {
            s = note_void_callable(s, f"{name}.{written}")
          }
          if bare_unique(annotation.target) and s.deferred.len() == mark + 1 and s.diagnostics.is_empty() {
            s.deferred = s.deferred[0..mark]
            if !(is_static and "readonly" in seen) {
              s = postpone(s, at.start, at.end, "TS1331", "A property of a class whose type is a 'unique symbol' type must be both 'static' and 'readonly'.")
            }
          }
        }
        var initial: model.ValueExpression? = null
        if (erased or ambient) and s.text == "=" and operator_text(s) == "=" and !(ambient and "readonly" in seen and !typed) {
          let value = scanner.scan(s)
          s = postpone(s, value.start, value.end, "TS1039", "Initializers are not allowed in ambient contexts.")
        }
        if !decorators.is_empty() and (erased or ambient or abstract_at != null) { s = postpone(s, decorated_at, decorated_end, "TS1206", "Decorators are not valid here.") }
        if s.text == "=" and operator_text(s) == "=" {
          let {context: {super_key_call: outer_call_key, super_key_property: outer_property_key, ..}, ..} = s
          var entry = expect(s, "=")
          entry.context.async_context = await_none
          entry.context.yield_context = yield_none
          entry.context.function_depth = 0
          entry.context.super_key_call = false
          entry.context.super_key_property = false
          let value = expression(entry, depth: depth + 1)
          initial = value.value
          s = value.cursor
          s.context.async_context = state.context.async_context
          s.context.yield_context = state.context.yield_context
          s.context.function_depth = state.context.function_depth
          s.context.super_key_call = outer_call_key
          s.context.super_key_property = outer_property_key
        }
        if let mark = definite {
          if initial != null {
            s = postpone(s, mark.start, mark.end, "TS1263", "Declarations with initializers cannot also have definite assignment assertions.")
          } else if !typed {
            s = postpone(s, mark.start, mark.end, "TS1264", "Declarations with definite assignment assertions must also have type annotations.")
          } else if ambient or erased or is_static or abstract_at != null {
            s = postpone(s, mark.start, mark.end, "TS1255", "A definite assignment assertion '!' is not permitted in this context.")
          }
        }
        if s.text != ";" and s.text != "}" and s.kind != .End and !s.newline and s.diagnostics.is_empty() {
          if initial != null {
            s = fail_token(s, "TS1005", "';' expected.")
          } else if typed and s.text == "(" {
            s = fail_token(s, "TS1441", "Cannot start a function call in a type annotation.")
          } else if typed {
            s = fail_token(s, "TS1442", "Expected '=' for property initializer.")
          } else if at.kind == .Word and at.start == member_start and at.text in class_member_keywords and decorators.is_empty() {
            s = fail_span(s, at.start, at.end, "TS1068", "Unexpected token. A constructor, method, accessor, or property was expected.")
          } else if s.text == "@" {
            s = fail_token(s, "TS1436", "Decorators must precede the name and all keywords of property declarations.")
          } else if at.kind == .Word and at.text in ["const", "let", "var"] and element_name is .WrittenName(_) {
            s = fail_span(s, at.start, at.end, "TS1440", "Variable declaration not allowed at this location.")
          } else if at.kind == .Word {
            let suggestion = if at.text in reserved_words { "" } else { keyword_suggestion(at.text) }
            s = if suggestion != "" { fail_span(s, at.start, at.end, "TS1435", f"Unknown keyword or identifier. Did you mean '{suggestion}'?") } else { fail_span(s, at.start, at.end, "TS1434", "Unexpected keyword or identifier.") }
          } else {
            s = fail_token(s, "TS1005", "';' expected.")
          }
        }
        if !typed and initial == null and (ambient or abstract_at != null) and "private" not in seen and !s.source.text.byte_slice(at.start, at.end - at.start).starts_with("#") {
          s = postpone(s, at.start, at.end, "TS7008", f"Member '{s.source.text.byte_slice(at.start, at.end - at.start)}' implicitly has an 'any' type.")
        }
        if s.context.record_sites and !typed and initial == null and definite == null and !ambient and abstract_at == null and s.diagnostics.is_empty() {
          if let .WrittenName(label) = element_name {
            if label != "" {
              s.context.field_sites = s.context.field_sites.push(model.FieldSite(span: model.Span(start: at.start, end: at.end), name: label))
            }
          }
        }
        if s.context.record_sites and !erased and !ambient and s.diagnostics.is_empty() {
          if let .WrittenName(label) = element_name {
            if label != "" and !label.starts_with("#") {
              s.context.member_sites = s.context.member_sites.push(model.MemberSite(span: model.Span(start: at.start, end: at.end), name: label, kind: "field", static: is_static, owner: start))
            }
          }
        }
        if !erased and abstract_at == null {
          yield model.ClassElement(name: element_name, static: is_static, kind: if accessor_at == null { .InitializedField(initial) } else { .AccessorField(initial) }, decorators:, modifiers: printed_modifiers, decorator_sites:, annotation: if ambient { field_type } else { null }, field_type:)
        }
      }
    }
  }
  if pending != "" { s = missing_implementation(s, pending, pending_start, pending_end) }
  if constructors.len() > 1 {
    for span in constructors { s = postpone(s, span.start, span.end, "TS2392", "Multiple constructor implementations are not allowed.") }
  }
  if s.text != "}" { s = fail_token(s, "TS1005", "'}' expected.") }
  let elements = [model.ClassElement(name: .WrittenName(property), static: false, kind: .InitializedField(null)) for property in properties] + written_elements
  s = private_scope(s, private_names)
  s = {...s,
    context: {...s.context,
      class_depth: s.context.class_depth - 1,
      brace_lists: s.context.brace_lists - 1,
      private_uses: outer_uses + s.context.private_uses,
      super_kind: state.context.super_kind,
      super_key_call: state.context.super_key_call,
      super_key_property: state.context.super_key_property,
      async_context: state.context.async_context,
      class_owner: state.context.class_owner,
      member_static: state.context.member_static,
    },
  }
  if s.context.record_sites and name != "" and !ambient and s.diagnostics.is_empty() {
    var base_name = ""
    if let given = heritage.base { if let .ReadName(written) = given { base_name = model.plain_name(written) } }
    let members: List[model.ClassMemberName] = collect {
      for element in elements {
        if let .WrittenName(label) = element.name {
          yield model.ClassMemberName(name: label, static: element.static) when label != ""
        }
      }
    }
    let declared_params = [parameter.name for parameter in generic.parameters]
    s.context.class_sites = s.context.class_sites.push(model.ClassSite(start:, name:, base: base_name, base_text: heritage.base_text, type_parameters: declared_params, members:, fields: class_field_types(elements, properties)))
  }
  if name != "" and name not in s.context.class_names { s.context.class_names += [name] }
  if name != "" and state.context.function_depth == 0 and state.context.block_depth == 0 and state.context.class_depth == 0 {
    let names = [parameter.name for parameter in generic.parameters]
    for element in elements {
      if let .WrittenName(written) = element.name {
        if written == "then" and element.kind is .InstanceMethod(_) {
          if let .InstanceMethod(function) = element.kind {
            if !function.parameters.is_empty() and function.parameters[0].kind == .ThisParameter {
              if let annotation = function.parameters[0].annotation {
                s.context.then_receivers += [scanner.ThenReceiver(owner: name, type_parameters: names, receiver: annotation)]
              }
            }
          }
        }
      }
    }
  }
  ParsedClass(cursor: pop_type_params(s, generic), name:, declaration: model.ClassImplementation(exported:, default_export:, type_parameters: generic.parameters, base: heritage.base, elements:, heritage: heritage.rest))
}

pure defaulting(state: scanner.Cursor, form: scanner.DefaultForm, start: Int, span: model.Span) -> scanner.Cursor {
  var s = state
  s.context.defaults += [scanner.DefaultExport(form, start, span)]
  s
}

pure default_conflict(form: scanner.DefaultForm, earlier: List[scanner.DefaultForm]) -> Bool {
  match form {
    scanner.TypeDefault => false
    scanner.ClassDefault => scanner.ClassDefault in earlier or scanner.ValueDefault in earlier
    scanner.FunctionDefault => scanner.ValueDefault in earlier
    scanner.SpecifierDefault => scanner.SpecifierDefault in earlier or scanner.NameDefault in earlier
    else => !earlier.is_empty()
  }
}

pure settled_defaults(state: scanner.Cursor, statements: List[model.Statement]) -> scanner.Cursor {
  let implementations = [stmt for stmt in statements if stmt.kind is .DefaultFunction(_) or (stmt.kind is .Implementation(_) and default_implementation(stmt.kind))].len()
  let forms = [item.form for item in state.context.defaults]
  let first = state.context.defaults[0].span
  for index in range(forms.len()) {
    return postpone(state, first.start, first.end, "TS2528", "A module cannot have multiple default exports.") when default_conflict(forms[index], forms[..index])
  }
  let values = [item for item in state.context.defaults if item.form != .TypeDefault]
  let declared = [item for item in values if item.form != .FunctionDefault].len() + implementations
  return state unless declared > 1
  let at = if values[0].form in [scanner.ClassDefault, scanner.FunctionDefault] { values[0].span } else { model.Span(start: values[0].start, end: values[0].span.end) }
  postpone(state, at.start, at.end, "TS2323", "Cannot redeclare exported variable 'default'.")
}

pure mapped_type_property(value: model.ValueExpression) -> Bool {
  if let .Binary(_, .InOperator, _) = value { return true }
  false
}

pure computed_key_literal(value: model.ValueExpression) -> Bool {
  if let .Scalar(.StringLiteral(_)) = value { return true }
  if let .Scalar(.NumberLiteral(raw)) = value { return !raw.lower().ends_with("n") }
  if let .TemplateValue(_, spans) = value { return spans.is_empty() }
  if let .Unary(operator, inner) = value {
    if operator == .Plus or operator == .Minus {
      if let .Scalar(.NumberLiteral(raw)) = inner { return !raw.lower().ends_with("n") }
    }
  }
  false
}

pure computed_key_entity(value: model.ValueExpression) -> Bool {
  if let .ReadName(name) = value { return model.plain_name(name) != "this" and model.plain_name(name) != "super" }
  if let .PropertyAccess(inner, member) = value { return !member.is_empty() and !member.starts_with("#") and computed_key_entity(inner) }
  if let .OptionalAccess(inner, member) = value { return !member.is_empty() and !member.starts_with("#") and computed_key_entity(inner) }
  false
}

pure entity_expression(value: model.ValueExpression) -> Bool {
  if let .PropertyAccess(inner, _) = value { return entity_expression(inner) }
  value is .ReadName(_)
}

pure default_implementation(kind: model.Kind) -> Bool {
  if let .Implementation(implementation) = kind { return implementation.default_export }
  false
}

type ModuleParsed = {cursor: scanner.Cursor, statements: List[model.Statement]}

type Conflict = {span: model.Span, name: Str, hard: Bool = false}

enum Role { Import, TypeImport, Lexical, Enum, Function, Var }

type Declared = {name: Str, role: Role, exported: Bool, alias: Bool = false}

pure statement_names(inner: model.FunctionStatement, exported: Bool) -> List[Declared] {
  return [] when inner is .NamespaceDeclaration(_, _, _) or inner is .Erased(_, .Space) or inner is .Erased(_, .ConstEnumSpace)
  if let .EnumDeclaration(name, _, _) = inner { return [Declared(name, .Enum, exported)] }
  if let .EntityImport(name, _) = inner { return [Declared(name, .Lexical, exported, alias: true)] }
  if let .Erased(names, .Variables) = inner { return [Declared(name, .Var, exported) for name in names] }
  if let .Erased(names, .Function) = inner { return [Declared(name, .Function, exported) for name in names] }
  let lexical: List[Declared] = [Declared(name, .Lexical, exported) for name in model.lexical_names(inner)]
  let functions: List[Declared] = [Declared(name, .Function, exported) for name in model.declared_functions(inner)]
  let vars: List[Declared] = [Declared(name, .Var, exported) for name in model.hoisted_vars([inner])]
  lexical + functions + vars
}

pure declared_names(stmt: model.Statement) -> List[Declared] {
  let kind = stmt.kind
  if let .ModuleStatement(exported, inner) = kind { return statement_names(inner, exported) }
  return [] when stmt.name == ""
  let name = stmt.name
  if kind is .Import(_) or kind == .DefaultImport or kind == .NamespaceImport { return [Declared(name, .Import, false)] }
  return [Declared(name, .TypeImport, false)] when kind == .TypeOnly(.NamedImport)
  return [Declared(name, .Lexical, stmt.exported)] when kind is .Constant(_)
  if kind is .ExportInteger(_) or kind is .ExportString(_) or kind is .ExportMemberCall(_, _) or kind is .ExportConstruction(_, _) or kind is .ExportLet(_) {
    return [Declared(name, .Lexical, true)]
  }
  if let .ArrowLet(arrow) = kind { return [Declared(name, .Lexical, arrow.exported)] }
  if let .ClassDeclared(declaration) = kind { return [Declared(name, .Lexical, declaration.exported)] }
  if let .AmbientVariable(binding, exported, _) = kind { return [Declared(name, if binding == .Var { .Var } else { .Lexical }, exported)] }
  return [Declared(name, .Var, false)] when kind is .Ambient(_)
  if kind is .Implementation(_) or kind is .ExportFunction(_, _) or kind is .ExportSetter(_) or kind is .ExportProcedure(_) or kind is .DefaultFunction(_) or kind == .Identity {
    return [Declared(name, .Function, true)]
  }
  []
}

pure scope_conflict(statements: List[model.Statement], namespace = false) -> Conflict? {
  var imports: Set[Str] = set.empty()
  var values: Set[Str] = set.empty()
  var lexical: Set[Str] = set.empty()
  var functions: Set[Str] = set.empty()
  var vars: Set[Str] = set.empty()
  var exported_vars: Set[Str] = set.empty()
  var local_vars: Set[Str] = set.empty()
  var watched: Set[Str] = set.empty()
  var enums: Set[Str] = set.empty()
  var aliases: Set[Str] = set.empty()
  var entity_aliases: Set[Str] = set.empty()
  var typed: Set[Str] = set.empty()
  for stmt in statements {
    let kind = stmt.kind
    let watching = kind is .ModuleStatement(_, _) or kind is .AmbientVariable(_, _, _) or kind is .Ambient(_) or kind == .DefaultImport or kind == .NamespaceImport or kind is .TypeOnly(.NamedImport)
    var introduced: Set[Str] = set.empty()
    for declared in declared_names(stmt) {
      let {name, role, ..} = declared
      let repeated = name in introduced
      introduced = introduced.add(name)
      let local = name in lexical or name in functions or name in vars
      var clash = name in values or local
      continue when role == .Enum and name in enums
      if role == .TypeImport {
        clash = name in imports
      } else if role == .Import {
        clash = name in typed or (local and namespace)
      } else if role == .Function {
        clash = name in values and !declared.exported and namespace
      } else if role == .Lexical {
        if namespace and declared.alias {
          let entity = kind is .ModuleStatement(_, .EntityImport(_, _))
          clash = name in aliases or name in values or name in lexical or name in functions
          if entity and name in entity_aliases and name not in values and name not in lexical and name not in functions { clash = false }
        } else {
          clash = name in values and !declared.exported and namespace
        }
      } else if role == .Var {
        let mixed = name in (if declared.exported { local_vars } else { exported_vars })
        clash = if namespace { name in values } else { mixed }
      } else if role == .Enum {
        clash = name in values and !declared.exported and namespace
      }
      if clash and !repeated and (watching or name in watched) {
        let hard = namespace and declared.alias and kind is .ModuleStatement(_, .EntityImport(_, _))
        return Conflict(span: stmt.span, name:, hard:)
      }
      watched = if watching { watched.add(name) } else { watched }
      if role == .TypeImport {
        imports = imports.add(name)
        typed = typed.add(name)
      } else if role == .Import {
        imports = imports.add(name)
        values = values.add(name)
      } else if role == .Lexical or role == .Enum {
        if role == .Enum { enums = enums.add(name) }
        if namespace and declared.alias {
          aliases = aliases.add(name)
          if kind is .ModuleStatement(_, .EntityImport(_, _)) { entity_aliases = entity_aliases.add(name) }
        } else { lexical = lexical.add(name) }
      } else if role == .Function {
        functions = functions.add(name)
      } else {
        vars = vars.add(name)
        if declared.exported { exported_vars = exported_vars.add(name) } else { local_vars = local_vars.add(name) }
      }
    }
  }
  null
}

pure expression_kind(kind: model.Kind) -> Bool {
  kind is .Constant(_) or kind is .ExportInteger(_) or kind is .ExportString(_) or kind is .ExportLet(_) or kind is .ArrowLet(_) or kind is .ExportConstruction(_, _) or kind is .ExportMemberCall(_, _) or kind is .Invoke(_) or kind == .IdentifierExpression or kind == .Print or kind is .PrintInteger(_)
}

type ResolutionAttribute = {present: Bool, value: Str, span: model.Span}

type ImportAttributes = {cursor: scanner.Cursor, text: Str, start: Int, resolution: ResolutionAttribute}

pure no_resolution() -> ResolutionAttribute {
  ResolutionAttribute(present: false, value: "", span: model.Span(start: 0, end: 0))
}

pure unquoted_attribute(token: scanner.Cursor) -> Str {
  let raw = token.text
  if token.kind == .Quoted and raw.byte_len() >= 2 { return raw.byte_slice(1, raw.byte_len() - 2) }
  raw
}

pure comment_free(text: Str, start: Int, end: Int, allowed: List[model.Span]) -> Bool {
  var at = start
  while at < end {
    var covered = false
    for span in allowed {
      if at >= span.start and at < span.end {
        at = span.end
        covered = true
        break
      }
    }
    continue when covered
    let pair = text.byte_slice(at, if at + 2 <= end { 2 } else { 1 })
    return false when pair == "/*" or pair == "//"
    at += 1
  }
  true
}

pure import_attributes(state: scanner.Cursor) -> ImportAttributes {
  return ImportAttributes(cursor: state, text: "", start: 0, resolution: no_resolution()) when state.text != "with" and !(state.text == "assert" and !state.newline)
  return ImportAttributes(cursor: fail_token(state, "TS2880", "Import assertions have been replaced by import attributes. Use 'with' instead of 'assert'."), text: "", start: 0, resolution: no_resolution()) when state.text == "assert"
  let head = expect(state, "with")
  var s = expect_token(head, "{")
  var resolution = no_resolution()
  var value_spans: List[model.Span] = []
  let entries = collect {
    while s.diagnostics.is_empty() and s.text != "}" {
      guard s.kind == .Word or s.kind == .Quoted else { s = if s.kind == .End { fail_token(s, "TS1005", "'}' expected.") } else { fail_token(s, "TS1478", "Identifier or string literal expected.") }; break }
      let key = s.text
      let key_name = unquoted_attribute(s)
      let colon = scanner.scan(s)
      s = expect_token(colon, ":")
      guard s.diagnostics.is_empty() else { break }
      let value = s
      value_spans += [model.Span(start: colon.end, end: value.start)]
      let literal = value.kind == .Quoted and {
        let after = scanner.scan(value)
        after.kind == .Punctuation and after.text in [",", "}"]
      }
      if literal {
        if !resolution.present and key_name == "resolution-mode" {
          resolution = ResolutionAttribute(present: true, value: unquoted_attribute(value), span: model.Span(start: value.start, end: value.end))
        }
        yield key + ": " + value.text
        s = scanner.scan(s)
      } else {
        let parsed = expression(s, depth: 1)
        if !parsed.cursor.diagnostics.is_empty() { s = reject(s, false); break }
        let written = s.source.text.byte_slice(value.start, parsed.cursor.previous_end - value.start)
        yield key + ": " + written
        s = postpone(parsed.cursor, value.start, parsed.cursor.previous_end, "TS2858", "Import attribute values must be string literal expressions.")
      }
      guard s.kind != .Punctuation or s.text in [",", "}"] else { s = reject(s, false); break }
      break when s.text != ","
      s = expect(s, ",")
    }
  }
  let close = s
  s = expect_token(s, "}")
  let inside = close.source.text.byte_slice(head.start, close.end - head.start)
  if s.diagnostics.is_empty() and ("\n" in inside or "\r" in inside or !comment_free(close.source.text, head.start, close.end, value_spans)) { s = reject(head, false) }
  let text = if entries.is_empty() { " with {" + "}" } else { " with {" + " " + entries.join(", ") + " " + "}" }
  ImportAttributes(cursor: s, text:, start: state.start, resolution:)
}

pure declaration_end(state: scanner.Cursor) -> scanner.Cursor {
  return scanner.scan(state) when state.text == ";" and state.diagnostics.is_empty()
  return state when state.kind == .End or state.newline or state.text == "}" or !state.diagnostics.is_empty()
  fail_token(state, "TS1005", "';' expected.")
}

pure function_body_end(state: scanner.Cursor) -> scanner.Cursor {
  return scanner.scan(state) when state.text == ";" and state.diagnostics.is_empty()
  return state when state.kind == .End or state.newline or state.text == "}" or !state.diagnostics.is_empty()
  fail_token(state, "TS1144", "'{' or ';' expected.")
}

pure member_body_end(state: scanner.Cursor, accessor: Bool) -> scanner.Cursor {
  return state when state.diagnostics.is_empty() and (state.text in [";", "}"] or state.kind == .End or state.newline)
  return state unless state.diagnostics.is_empty()
  return fail_token(state, "TS1005", "'{' expected.") when accessor
  fail_token(state, "TS1144", "'{' or ';' expected.")
}

pure variable_kind(keyword: Str) -> model.VariableKind {
  if keyword == "const" { .Const } else if keyword == "let" { .Let } else { .Var }
}

pure import_type_alias(statements: List[model.Statement], path: List[Str]) -> Bool {
  for stmt in statements {
    return true when stmt.name == path[0] and stmt.kind is .TypeOnly(.NamedImport)
  }
  false
}

pure import_equals_ahead(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word and state.text == "import"
  let name = scanner.scan(state)
  let after = scanner.scan(name)
  return false unless name.kind == .Word and identifier(name.text)
  after.text == "=" or (name.text == "type" and after.kind == .Word and scanner.scan(after).text == "=")
}

pure namespace_name(name: scanner.Cursor) -> Bool {
  (name.kind == .Word and (identifier(name.text) or !exact_word(name) or name.text not in ["in", "instanceof"])) or name.kind in [scanner.Quoted, scanner.TemplateHead, scanner.NoSubstitutionTemplate]
}

pure namespace_ahead(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word and state.text in ["namespace", "module"]
  let name = scanner.scan(state)
  let named = namespace_name(name) and !name.newline
  named or (name.text == "{" and !name.newline) or (name.kind in [scanner.Integer, scanner.Numeric] and !name.newline)
}

pure entity_import(state: scanner.Cursor, exported: Bool, in_namespace = false) -> Block {
  let binding = expect(state, "import")
  let name = binding.text
  var s = name_token(binding)
  if !exported { s = bind_name(s, binding) }
  s = expect(s, "=")
  return Block(fail_token(s, "TS1003", "Identifier expected."), []) when s.kind not in [scanner.Word, scanner.End]
  if s.text == "require" and scanner.scan(s).text == "(" {
    guard in_namespace else { return Block(reject(s, false), []) }
    let module = expect(expect(s, "require"), "(")
    return Block(reject(module, false), []) when module.kind != .Quoted
    let closed = declaration_end(expect(scanner.scan(module), ")"))
    return Block(postpone(closed, module.start, module.end, "TS1147", "Import declarations in a namespace cannot reference a module."), [.Erased([], .Named)])
  }
  entity_path(s, name)
}

pure entity_path(state: scanner.Cursor, name: Str) -> Block {
  var s = state
  var path = [s.text]
  s = name_token(s)
  while s.text == "." and s.diagnostics.is_empty() {
    s = expect(s, ".")
    if s.kind != .Word {
      s = fail_token(s, "TS1003", "Identifier expected.")
      break
    }
    path += [s.text]
    s = module_export_name(s)
  }
  Block(declaration_end(s), [.EntityImport(name, path)])
}

pure space_name(state: scanner.Cursor) -> scanner.Cursor {
  let keyword = if exact_word(state) { state } else { escaped_keyword(state) }
  let next = scanner.scan(keyword)
  return next unless state.text == "module"
  return next when next.kind == .Quoted
  postpone(next, next.start, next.end, "TS1540", "A 'namespace' declaration should not be declared using the 'module' keyword. Please use the 'namespace' keyword instead.")
}

pure prefixed_block(prefix: Str, block: Block) -> Block {
  return block when prefix == ""
  let kept = [item for item in block.statements if item is .Declaration(_, _) or item is .LocalFunction(_) or item is .LocalClass(_, _) or item is .EnumDeclaration(_, _, _) or item is .NamespaceDeclaration(_, _, _)]
  Block(block.cursor, [.Prefixed(prefix, item) for item in kept], bare: block.bare, multiline: block.multiline)
}

pure namespace_member(state: scanner.Cursor, depth: Int, exported: Bool) -> Block {
  if let after = module_element_modifier(state) {
    let prefix = if state.text == "static" { "static" } else { "" }
    return prefixed_block(prefix, namespace_member(after, depth, exported))
  }
  if let after = async_declaration_modifier(state) { return prefixed_block("async", namespace_member(after, depth, exported)) }
  if state.text == "@" {
    let decorated = decorator_list(state, depth + 1)
    if decorated.cursor.kind == .Word and decorated.cursor.text == "import" and import_equals_ahead(decorated.cursor) {
      let marked = postpone(decorated.cursor, state.start, decorated.cursor.previous_end, "TS1206", "Decorators are not valid here.")
      return entity_import(marked, exported, in_namespace: true)
    }
  }
  let next = scanner.scan(state)
  if state.kind == .Word and state.text == "global" and !next.newline and next.text == "{" { return ambient_statement(state, depth + 1) }
  if state.kind == .Word and state.text == "export" and exported {
    let marked = scanner.scan(postpone(state, state.start, state.end, "TS1030", "'export' modifier already seen."))
    return namespace_member(marked, depth, true)
  }
  if state.kind == .Word and state.text == "declare" and next.kind == .Word and !next.newline and next.text == "declare" {
    let marked = scanner.scan(postpone(state, next.start, next.end, "TS1030", "'declare' modifier already seen."))
    return ambient_declaration(scanner.scan(marked), depth + 1)
  }
  if namespace_ahead(state) {
    let nested = namespace_declaration(space_name(state), depth + 1)
    var s = nested.cursor
    for statement in nested.statements {
      if model.instantiated(statement) { s.context.bound += [next.text] }
    }
    return Block(s, nested.statements)
  }
  if state.kind == .Word and state.text == "import" and next.kind == .Word and scanner.scan(next).text == "=" { return entity_import(state, exported, in_namespace: true) }
  if state.kind == .Word and state.text == "import" and next.text not in ["(", "."] {
    let entry = ambient_clause(state, depth + 1, .Quoted)
    let closed = postpone(entry, state.start, entry.previous_end, "TS1232", "An import declaration can only be used at the top level of a namespace or module.")
    return Block(closed, [.Erased([], .Named)])
  }
  if state.kind == .Word and state.text == "declare" and next.kind == .Word and !next.newline {
    return ambient_declaration(next, depth + 1) when declaration_ahead(next)
  }
  let parsed = function_statement(state, depth + 1, exported:, list_element: true)
  for statement in parsed.statements {
    if exported and !(statement is .Declaration(_, _) or statement is .LocalFunction(_) or statement is .LocalClass(_, _) or statement is .OverloadSignature(_) or statement is .EnumDeclaration(_, _, _) or statement is .LocalInterface(_, _) or statement is .LocalType(_, _)) {
      return Block(reject(state, false), [])
    }
  }
  parsed
}

pure literal_initializer(value: model.ValueExpression) -> Bool {
  if let .Scalar(literal) = value { return literal != .NullLiteral }
  if let .Unary(.Minus, .Scalar(.NumberLiteral(_))) = value { return true }
  if let .TemplateValue(_, spans) = value { return spans.is_empty() }
  constants.dotted(value).split(".").len() > 1
}

pure ambient_declarators(state: scanner.Cursor, depth: Int) -> Block {
  let constant = state.text == "const"
  let binding = variable_kind(state.text)
  var s = scanner.scan(state)
  if !s.newline and s.kind == .Word and s.text in reserved_words and s.text != "in" and binding in [model.Var, model.Const] {
    return Block(fail_token(s, "TS1389", f"'{s.text}' is not allowed as a variable declaration name."), [])
  }
  if s.kind == .End or s.text == ";" { s = postpone(s, s.previous_end, s.previous_end, "TS1123", "Variable declaration list cannot be empty.") }
  let names = collect {
    while s.diagnostics.is_empty() and s.kind != .End and s.text != ";" {
      let site = s
      let target = if s.kind == .Punctuation and s.text == "#" and scanner.scan(s).kind == .Word {
        ParsedPattern(fail_token(s, "TS18029", "Private identifiers are not allowed in variable declarations."), .NamePattern(""))
      } else {
        binding_pattern(s, depth + 1)
      }
      s = target.cursor
      yield @model.pattern_names(target.pattern)
      var typed = false
      var declared: model.SignatureType? = null
      if s.text == "!" and !s.newline and target.pattern is .NamePattern(_) { s = scanner.scan(postpone(s, s.start, s.end, "TS1255", "A definite assignment assertion '!' is not permitted in this context.")) }
      if s.text == ":" {
        let mark = s.deferred.len()
        let annotation = signature_type(expect(s, ":"), depth + 1)
        s = unique_binding(annotation.cursor, mark, annotation.target, binding, site.start, target.cursor.previous_end)
        typed = true
        declared = annotation.target
      }
      if s.text == "=" {
        let initial = scanner.scan(s)
        let value = expression(initial, depth: depth + 1)
        s = value.cursor
        if typed or !constant {
          s = postpone(s, initial.start, s.previous_end, "TS1039", "Initializers are not allowed in ambient contexts.")
        } else if !literal_initializer(value.value) {
          s = postpone(s, initial.start, s.previous_end, "TS1254", "A 'const' initializer in an ambient context must be a string or numeric literal or literal enum reference.")
        }
      } else if !typed {
        if let .NamePattern(name) = target.pattern {
          s = postpone(s, site.start, target.cursor.previous_end, "TS7005", f"Variable '{model.plain_name(name)}' implicitly has an 'any' type.")
        }
      }
      if s.context.ambient_recording and s.diagnostics.is_empty() {
        if let target_type = declared {
          if let .NamePattern(name) = target.pattern {
            s.context.ambient_exports += [model.AmbientExport(name: model.plain_name(name), kind: .AmbientBinding(binding, target_type), span: model.Span(start: site.start, end: s.previous_end))]
          }
        }
      }
      break when s.text != ","
      s = expect(s, ",")
    }
  }
  if s.text != ";" and s.text != "}" and s.kind != .End and !s.newline { s = fail_token(s, "TS1005", "',' expected.") }
  if constant { for group in names { for name in group { s = note_immutable(s, name, "const", s.context.scopes) } } }
  Block(declaration_end(s), [.Erased(names, .Variables)])
}

pure ambient_function(state: scanner.Cursor, depth: Int, named = true) -> Block {
  var s = state
  if s.text == "async" {
    s = postpone(s, s.start, s.end, "TS1040", "'async' modifier cannot be used in an ambient context.")
    s = scanner.scan(s)
  }
  s = expect(s, "function")
  if s.text == "*" {
    s = postpone(s, s.start, s.end, "TS1221", "Generators are not allowed in an ambient context.")
    s = scanner.scan(s)
  }
  let site = s
  let anonymous = !named and s.text in ["(", "<"]
  if !anonymous { s = binding_name(s) }
  let ambient_scope = site.context.scopes
  let signature = loose_signature(s, depth + 1)
  s = signature.cursor
  if !anonymous and site.text != "" { s = note_signature_function(s, site.text, signature.signature) }
  if !anonymous and site.text != "" { s = note_immutable(s, site.text, "function", ambient_scope) }
  if s.text == "{" {
    let opening = s
    let body = function_block(s, depth + 1)
    s = expect(postpone(body.cursor, opening.start, opening.end, "TS1183", "An implementation cannot be declared in ambient contexts."), "}")
  } else {
    if signature.implicit {
      s = if anonymous { reject(s, false) } else { postpone(s, site.start, site.end, "TS7010", f"'{site.text}', which lacks return-type annotation, implicitly has an 'any' return type.") }
    }
    s = function_body_end(s)
  }
  if !anonymous and site.text != "" and signature.signature.parameters.is_empty() and site.text not in s.context.zero_functions {
    s.context.zero_functions += [site.text]
  }
  if !anonymous and site.text != "" and s.diagnostics.is_empty() {
    let span = model.Span(start: site.start, end: s.previous_end)
    if s.context.ambient_recording {
      s.context.ambient_exports += [model.AmbientExport(name: site.text, kind: .AmbientCall(signature.signature), span:)]
    } else {
      s.context.ambient_functions += [model.AmbientFunction(name: site.text, signature: signature.signature, span:)]
    }
  }
  Block(s, [.Erased(if anonymous { [] } else { [site.text] }, .Function)])
}

pure ambient_module_body(state: scanner.Cursor, depth: Int, module_name: Str, start: Int) -> Block {
  let mark = state.context.ambient_exports.len()
  var entered = state
  entered.context.ambient_recording = true
  let body = ambient_members(entered, depth, .Quoted)
  var ending = body.cursor
  ending.context.ambient_recording = state.context.ambient_recording
  let exports = ending.context.ambient_exports[mark..ending.context.ambient_exports.len()]
  ending.context.ambient_exports = ending.context.ambient_exports[0..mark]
  ending.context.ambient_modules += [model.AmbientModuleRecord(name: module_name, exports:, span: model.Span(start:, end: ending.previous_end))]
  Block(ending, [.AmbientModule(module_name, body.statements)])
}

pure ambient_space(state: scanner.Cursor, depth: Int) -> Block {
  var s = scanner.scan(state)
  let name = s.text
  if s.kind in [scanner.TemplateHead, scanner.NoSubstitutionTemplate] {
    return Block(fail_token(s, "TS1443", "Module declaration names may only use ' or \" quoted strings."), [])
  }
  if s.kind == .Quoted {
    let quoted = s
    s = scanner.scan(s)
    if s.text == "with" and s.kind == .Word {
      let head = expect(s, "with")
      let attributes = signature_type(head, depth + 1)
      s = attributes.cursor
      s = postpone(s, head.start, s.previous_end, in_module + "TS1551", "Import attributes are not allowed on a module augmentation.")
      if "*" not in quoted.text { s = postpone(s, quoted.start, quoted.end, in_script + "TS1550", "An ambient module declaration with import attributes must use a pattern name with an '*' character.") }
      if !(attributes.target is .ObjectType(_)) { s = reject(head, false) }
      if "readonly" in s.source.text.byte_slice(head.start, s.previous_end - head.start) and !ambient_source(s.source.name) { s = reject(head, false) }
    }
    return Block(declaration_end(s), [.Erased([], .Named)]) when s.text != "{"
    return ambient_module_body(s, depth, name.byte_slice(1, name.byte_len() - 2), state.start)
  }
  if state.text == "module" { s = postpone(s, s.start, s.end, "TS1540", "A 'namespace' declaration should not be declared using the 'module' keyword. Please use the 'namespace' keyword instead.") }
  if s.kind == .Word and !identifier(s.text) { return Block(fail_token(s, "TS2819", f"Namespace name cannot be '{s.text}'."), []) }
  if name != "" and name not in s.context.declared_types { s.context.declared_types[name] = true }
  if name != "" { s = note_immutable(s, name, "namespace", s.context.scopes) }
  s = name_token(s)
  var path: List[Str] = [name]
  while s.text == "." and s.diagnostics.is_empty() {
    let after = expect(s, ".")
    s = if after.kind == .Word { scanner.scan(after) } else { name_token(after) }
    path += [s.text]
  }
  var entered = s
  entered.context.ambient_recording = false
  entered.context.ambient_path = s.context.ambient_path + path
  let body = ambient_members(entered, depth, .Inner)
  var ending = body.cursor
  ending.context.ambient_recording = s.context.ambient_recording
  ending.context.ambient_path = s.context.ambient_path
  ending = record_ambient_templates(ending, body.statements, s.context.ambient_path + path)
  Block(ending, [.Erased(if body.values { [name] } else { [] }, if body.const_enum_only { .ConstEnumSpace } else { .Space })])
}

enum Space { Inner, Quoted, Global }

type AmbientMembers = {cursor: scanner.Cursor, values: Bool, statements: List[model.FunctionStatement], const_enum_only: Bool}

pure namespace_export_unexpected(head: scanner.Cursor) -> Bool {
  return false when head.text in ["as", "default", "@"]
  return false when head.kind == .Word and head.text in namespace_export_tolerated
  return false when (head.text in ["const", "let", "var", "function", "class", "enum", "async", "abstract", "interface", "type", "namespace", "module", "global", "import"] and declaration_ahead(head)) or ((head.text == "namespace" or head.text == "module") and namespace_ahead(head)) or (head.text == "import" and import_equals_ahead(head))
  return false when module_element_modifier(head) != null or async_declaration_modifier(head) != null
  return false when (head.text == "using" or head.text == "await") and using_follows(head)
  true
}

pure namespace_declaration_follows(head: scanner.Cursor) -> Bool {
  var t = head
  while t.kind == .Word and t.diagnostics.is_empty() {
    return true when t.text in ["var", "let", "const", "function", "class", "enum"]
    return using_follows(t) when t.text == "using" or t.text == "await"
    if t.text in ["interface", "type", "defer", "source"] {
      let next = scanner.scan(t)
      return next.kind == .Word and identifier(next.text) and !next.newline
    }
    if t.text in ["module", "namespace"] {
      let next = scanner.scan(t)
      return !next.newline and (next.kind == .Quoted or (next.kind == .Word and identifier(next.text)))
    }
    if t.text in ["abstract", "accessor", "async", "declare", "private", "protected", "public", "readonly"] {
      let next = scanner.scan(t)
      return false when next.newline
      return true when t.text == "declare" and next.text == "type"
      t = next
      continue
    }
    if t.text == "static" { t = scanner.scan(t); continue }
    if t.text == "global" {
      let next = scanner.scan(t)
      return next.text == "{" or next.text == "export" or (next.kind == .Word and identifier(next.text))
    }
    if t.text == "import" {
      let next = scanner.scan(t)
      return next.text in ["defer", "source", "*", "{"] or next.kind in [scanner.Word, scanner.Quoted]
    }
    if t.text == "export" {
      let next = scanner.scan(t)
      return true when next.text in ["=", "*", "{", "default", "as", "@"]
      if next.text == "type" {
        let after = scanner.scan(next)
        return after.text in ["*", "{"] or (after.kind == .Word and identifier(after.text) and !after.newline)
      }
      t = next
      continue
    }
    return false
  }
  false
}

pure ambient_argument(argument: Str) -> model.SignatureType {
  .NamedType([argument], [])
}

pure ambient_ref_type(ref: model.TypeRef) -> model.SignatureType {
  guard ref.argument == "" else { return .NamedType([ref.name], [ambient_argument(ref.argument)]) }
  .NamedType([ref.name], [])
}

pure shape_template(shape: model.Shape) -> model.InterfaceTemplate {
  model.InterfaceTemplate(exported: shape.exported, parameters: [], bases: [], members: [.RequiredProperty(property) for property in shape.properties])
}

pure kind_template(kind: model.Kind) -> model.InterfaceTemplate? {
  if let .AmbientInterface(declaration) = kind {
    return model.InterfaceTemplate(exported: declaration.exported, parameters: [], bases: [ambient_ref_type(base) for base in declaration.bases], members: declaration.members)
  }
  if let .TemplateInterface(template) = kind { return template }
  if let .GenericInterface(declaration) = kind {
    var bases: List[model.SignatureType] = []
    if let base = declaration.base { bases = [ambient_ref_type(base)] }
    return model.InterfaceTemplate(exported: declaration.exported, parameters: [], bases:, members: declaration.properties)
  }
  if let .Interface(shape) = kind { return shape_template(shape) }
  if let .Generic(shape) = kind { return shape_template(shape) }
  null
}

# Record the interface templates and type aliases an ambient namespace body declares, so entry attribute checks resolve them by namespace path.
pure record_ambient_templates(state: scanner.Cursor, statements: List[model.FunctionStatement], path: List[Str]) -> scanner.Cursor {
  var s = state
  for statement in statements {
    var inner = statement
    if let .Exported(wrapped) = inner { inner = wrapped }
    if let .Prefixed(_, wrapped) = inner { inner = wrapped }
    if let .LocalInterface(name, template) = inner {
      s.context.ambient_templates = s.context.ambient_templates.push(model.AmbientTemplateSite(path:, name:, template:))
    } else if let .LocalType(name, alias) = inner {
      s.context.ambient_aliases = s.context.ambient_aliases.push(model.AmbientAliasSite(path:, name:, alias:))
    }
  }
  s
}

pure ambient_member_export(statement: model.FunctionStatement, start: Int, end: Int) -> model.AmbientExport? {
  let span = model.Span(start:, end:)
  if let .LocalInterface(name, template) = statement { return model.AmbientExport(name:, kind: .AmbientTemplate(template), span:) }
  if let .LocalType(name, alias) = statement { return model.AmbientExport(name:, kind: .AmbientAlias(alias), span:) }
  if let .EnumDeclaration(name, _, _) = statement { return model.AmbientExport(name:, kind: .AmbientUnknown, span:) }
  if let .Erased(names, _) = statement {
    let name = if names.is_empty() { "" } else { names[0] }
    return model.AmbientExport(name:, kind: .AmbientUnknown, span:)
  }
  null
}

pure ambient_members(state: scanner.Cursor, depth: Int, space: Space) -> AmbientMembers {
  return AmbientMembers(cursor: reject(state, false), values: false, statements: [], const_enum_only: false) when depth >= 48
  var s = expect_token(state, "{")
  var values = false
  var const_enums = false
  var statements: List[model.FunctionStatement] = []
  var executable = false
  s.context.async_context = await_none
  while s.diagnostics.is_empty() and s.text != "}" and s.kind != .End {
    let start = s
    let exported = s.kind == .Word and s.text == "export"
    var head = if exported { scanner.scan(s) } else { s }
    if exported and head.kind == .Word and head.text == "export" and !head.newline {
      s = postpone(s, head.start, head.end, "TS1030", "'export' modifier already seen.")
      head = scanner.scan(scanner.scan(s))
    }
    if exported and head.text == "=" {
      let value = expression(expect(head, "="), depth: depth + 1)
      s = declaration_end(value.cursor)
      if space == .Global {
        s = postpone(s, start.start, s.previous_end, "TS2666", "Exports and export assignments are not permitted in module augmentations.")
      } else if space == .Inner {
        s = postpone(s, start.start, s.previous_end, "TS1063", "An export assignment cannot be used in a namespace.")
      } else {
        statements += [.ExportAssignment(value.value)]
      }
      values = true
      continue
    }
    if clause_ahead(start, head, exported) {
      s = ambient_clause(start, depth, space)
      values = true
      continue
    }
    var item = head
    if item.kind == .Word and item.text == "declare" and scanner.scan(item).kind == .Word and !scanner.scan(item).newline and scanner.scan(item).text == "export" {
      item = scanner.scan(scanner.scan(postpone(item, item.start, item.end, "TS1038", "A 'declare' modifier cannot be used in an already ambient context.")))
    } else if item.kind == .Word and item.text == "declare" and declaration_ahead(scanner.scan(item)) and !scanner.scan(item).newline {
      item = scanner.scan(postpone(item, item.start, item.end, "TS1038", "A 'declare' modifier cannot be used in an already ambient context."))
    }
    if item.text == "global" and declaration_ahead(item) and space == .Quoted {
      var entered = scanner.scan(item)
      entered.context.ambient_recording = false
      let nested = ambient_members(entered, depth + 1, .Global)
      s = nested.cursor
      s.context.ambient_recording = state.context.ambient_recording
      statements += nested.statements
    } else if declaration_ahead(item) {
      let before = s.context.ambient_exports.len()
      let parsed = ambient_declaration(item, depth + 1)
      s = parsed.cursor
      for statement in parsed.statements {
        if statement is .EntityImport(_, _) and exported { values = true }
        if statement is .EnumDeclaration(_, _, .AmbientEnum) { values = true }
        if statement is .EnumDeclaration(_, _, .ConstEnum) { const_enums = true }
        if let .Erased(names, erasure) = statement {
          if !names.is_empty() { values = true }
          if erasure == .ConstEnumSpace { const_enums = true }
        }
        var member = statement
        if space == .Global and item.text in ["namespace", "module"] and scanner.scan(item).kind == .Word and (statement is .Erased([], .Space) or statement is .Erased([], .ConstEnumSpace)) {
          let owner = scanner.scan(item).text
          member = .NamespaceDeclaration(owner, [model.NamespaceMember(true, statement)], [owner])
        }
        statements += [member]
      }
      if space == .Quoted and exported and s.context.ambient_exports.len() == before {
        for statement in parsed.statements {
          if let member = ambient_member_export(statement, start.start, s.previous_end) {
            s.context.ambient_exports += [member]
          }
        }
      }
    } else if exported {
      s = if namespace_export_unexpected(head) {
        fail_span(head, start.start, start.end, "TS1128", "Declaration or statement expected.")
      } else if head.kind == .Word and head.text in namespace_export_tolerated and !namespace_declaration_follows(head) {
        prepend_span(reject(head, false), start.start, start.start + 6, "TS1128", "Declaration or statement expected.")
      } else { reject(head, false) }
    } else {
      if item.text == "await" { item.context.async_context = top_level_await(state) }
      let mark = item.deferred.len()
      let parsed = function_statement(item, depth + 1)
      s = parsed.cursor
      s.context.async_context = await_none
      values = true
      if let [.Declaration(binding, _)] = parsed.statements {
        if binding in [model.Using, model.AwaitUsing] {
          s.deferred = s.deferred[0..mark]
          s = if binding == .Using { postpone(s, start.start, s.previous_end, "TS1545", "'using' declarations are not allowed in ambient contexts.") } else { postpone(s, start.start, s.previous_end, "TS1546", "'await using' declarations are not allowed in ambient contexts.") }
          continue
        }
      }
      if !executable { s = postpone_at(s, mark, start.start, s.previous_end, "TS1036", "Statements are not allowed in ambient contexts.") }
      statements += parsed.statements
      executable = true
    }
  }
  s = expect_token(s, "}")
  s.context.async_context = state.context.async_context
  AmbientMembers(cursor: s, values:, statements:, const_enum_only: const_enums and !values)
}

pure clause_ahead(start: scanner.Cursor, head: scanner.Cursor, exported: Bool) -> Bool {
  return head.text in ["{", "*", "=", "default"] or (head.text == "as" and scanner.scan(head).text == "namespace") or (head.text == "type" and scanner.scan(head).text in ["{", "*"]) when exported
  start.kind == .Word and start.text == "import" and !(import_equals_ahead(start) and scanner.scan(scanner.scan(scanner.scan(start))).text != "require") and scanner.scan(start).text not in ["(", "."]
}

pure specifier_list(state: scanner.Cursor) -> scanner.Cursor {
  var s = expect(state, "{")
  while s.diagnostics.is_empty() and s.text != "}" {
    if type_modifier(s) { s = scanner.scan(s) }
    s = string_export_name(s)
    if s.text == "as" { s = string_export_name(expect(s, "as")) }
    break when s.text != ","
    s = expect(s, ",")
  }
  expect_token(s, "}")
}

pure clause_source(state: scanner.Cursor) -> scanner.Cursor {
  guard state.kind == .Quoted else { return fail_token(state, "TS1141", "String literal expected.") }
  declaration_end(import_attributes(scanner.scan(state)).cursor)
}

pure ambient_clause(state: scanner.Cursor, depth: Int, space: Space) -> scanner.Cursor {
  if space == .Global {
    let inner = ambient_clause(state, depth, .Quoted)
    return if state.text == "export" { postpone(inner, state.start, inner.previous_end, "TS2666", "Exports and export assignments are not permitted in module augmentations.") } else { postpone(inner, state.start, inner.previous_end, "TS2667", "Imports are not permitted in module augmentations. Consider moving them to the enclosing external module.") }
  }
  let quoted = space == .Quoted
  let exported = state.text == "export"
  var s = scanner.scan(state)
  if exported and s.text == "default" {
    let head = scanner.scan(s)
    if head.text == "function" or (head.text == "async" and async_function_follows(head)) {
      s = ambient_function(head, depth + 1, named: false).cursor
    } else if head.text == "class" or (head.text == "abstract" and abstract_class_follows(head)) {
      let abstract = head.text == "abstract"
      s = expect(class_declaration(if abstract { scanner.scan(head) } else { head }, state.start, true, true, depth + 1, abstract:, ambient: true).cursor, "}")
    } else if head.text == "interface" and scanner.scan(head).kind == .Word {
      s = function_statement(head, depth + 1).cursor
    } else {
      let value = expression(head, depth: depth + 1)
      s = declaration_end(value.cursor)
      if !(value.value is .ReadName(_)) and constants.dotted(value.value) == "" { s = postpone(s, head.start, value.cursor.previous_end, "TS2714", "The expression of an export assignment must be an identifier or qualified name in an ambient context.") }
      if quoted and s.diagnostics.is_empty() {
        if let .ReadName(referred) = value.value {
          let referred = model.plain_name(referred)
          for item in s.context.ambient_exports {
            if item.name == referred {
              s.context.ambient_exports += [model.AmbientExport(name: "default", kind: item.kind, span: model.Span(start: state.start, end: s.previous_end))]
              break
            }
          }
        }
      }
    }
    return if quoted { s } else { postpone(s, state.start, s.previous_end, "TS1319", "A default export can only be used in an ECMAScript-style module.") }
  }
  if exported and s.text == "=" {
    let value = expression(expect(s, "="), depth: depth + 1)
    s = declaration_end(value.cursor)
    return if quoted { s } else { postpone(s, state.start, s.previous_end, "TS1063", "An export assignment cannot be used in a namespace.") }
  }
  if exported and s.text == "as" {
    s = declaration_end(name_token(skip(s, 2)))
    return postpone(s, state.start, s.previous_end, "TS1316", "Global module exports may only appear at top level.")
  }
  if s.text == "type" and (scanner.scan(s).text in ["{", "*"] or (scanner.scan(s).kind == .Word and scanner.scan(s).text != "from") or scanner.scan(scanner.scan(s)).text == "from") { s = scanner.scan(s) }
  if exported {
    var sourced = true
    if s.text == "*" {
      s = scanner.scan(s)
      if s.text == "as" { s = string_export_name(expect(s, "as")) }
    } else {
      s = specifier_list(s)
      sourced = s.text == "from"
    }
    let source = if sourced { scanner.scan(s) } else { s }
    s = if sourced { clause_source(expect(s, "from")) } else { declaration_end(s) }
    return s when quoted or !sourced
    return postpone(s, source.start, source.end, "TS1194", "Export declarations are not permitted in a namespace.")
  }
  if import_equals_ahead(state) {
    let module = scanner.scan(expect(expect(scanner.scan(s), "="), "require"))
    s = declaration_end(expect_token(scanner.scan(module), ")"))
    return s when quoted
    return postpone(s, module.start, module.end, "TS1147", "Import declarations in a namespace cannot reference a module.")
  }
  if s.kind != .Quoted {
    if s.kind == .Word {
      s = name_token(s)
      if s.text == "," { s = expect(s, ",") }
    }
    if s.text == "*" { s = name_token(expect(expect(s, "*"), "as")) } else if s.text == "{" { s = specifier_list(s) }
    s = expect(s, "from")
  }
  let source = s
  s = clause_source(s)
  if quoted { s } else { postpone(s, source.start, source.end, "TS1147", "Import declarations in a namespace cannot reference a module.") }
}

type ModificationRun = {modifiers: List[scanner.Cursor], head: scanner.Cursor}
type ModificationFault = {code: Str, message: Str, start: Int, end: Int}

pure declaration_modifier_run(state: scanner.Cursor) -> ModificationRun? {
  return null unless state.kind == .Word and state.text in ["declare", "abstract"]
  var modifiers: List[scanner.Cursor] = [state]
  var cursor = scanner.scan(state)
  while cursor.kind == .Word and cursor.text in ["declare", "abstract"] and !cursor.newline {
    modifiers += [cursor]
    cursor = scanner.scan(cursor)
  }
  return null unless cursor.kind == .Word and !cursor.newline and declaration_ahead(cursor)
  ModificationRun(modifiers:, head: cursor)
}

pure modifier_run_fault(group: ModificationRun) -> ModificationFault? {
  var declared = false
  var abstracted = false
  for token in group.modifiers {
    if token.text == "declare" {
      if declared { return ModificationFault(code: "TS1030", message: "'declare' modifier already seen.", start: token.start, end: token.end) }
      if abstracted { return ModificationFault(code: "TS1029", message: "'declare' modifier must precede 'abstract' modifier.", start: token.start, end: token.end) }
      declared = true
    } else {
      if abstracted { return ModificationFault(code: "TS1030", message: "'abstract' modifier already seen.", start: token.start, end: token.end) }
      if group.head.text != "class" { return ModificationFault(code: "TS1242", message: "'abstract' modifier can only appear on a class, method, or property declaration.", start: token.start, end: token.end) }
      abstracted = true
    }
  }
  null
}

pure declaration_ahead(state: scanner.Cursor) -> Bool {
  return false unless state.kind == .Word and state.diagnostics.is_empty()
  let next = scanner.scan(state)
  return true when state.text in ["const", "let", "var"] and (next.kind == .Word or next.text in ["{", "["] or (state.text != "let" and next.text in [";", "#"]))
  return true when state.text in ["function", "class", "enum"] or (state.text == "async" and async_function_follows(state)) or (state.text == "abstract" and (abstract_class_follows(state) or abstract_declare_class_follows(state)))
  return next.kind == .Word and !next.newline when state.text in ["interface", "type"]
  return namespace_name(next) and !next.newline when state.text in ["namespace", "module"]
  if state.text == "global" {
    return next.text == "{" or next.text == "export" or (next.kind == .Word and !scanner.is_keyword(next.text))
  }
  state.text == "import" and import_equals_ahead(state)
}

pure ambient_declaration(state: scanner.Cursor, depth: Int) -> Block {
  let mark = state.deferred.len()
  var entered = state
  entered.context.ambient_depth += 1
  let parsed = ambient_statement(entered, depth)
  var ending = parsed.cursor
  ending.context.ambient_depth = state.context.ambient_depth
  if ending.deferred.len() > mark {
    ending.deferred = [item for item in ending.deferred if item.span.start < state.start or !reserved_code(item.code)]
  }
  Block(ending, parsed.statements, bare: parsed.bare, multiline: parsed.multiline)
}

pure reserved_code(code: Str) -> Bool {
  code.split(":")[-1] in ["TS1212", "TS1213", "TS1214", "TS1262", "TS1359"]
}

pure class_member_parameters(parameters: List[model.ParameterBinding]) -> List[model.Parameter] {
  collect {
    for parameter in parameters {
      var name = ""
      if let .NamePattern(written) = parameter.target { name = model.plain_name(written) }
      let target = parameter.annotation ?? .NamedType(["any"], [])
      yield model.Parameter(name, parameter.kind, target)
    }
  }
}

pure class_shape(declaration: model.ClassImplementation) -> model.ClassDeclaration? {
  return null when declaration.base != null
  let members: List[model.ClassMember] = collect {
    for element in declaration.elements {
      var name = ""
      if let .WrittenName(written) = element.name { name = written } else { return null }
      if let .InitializedField(_) = element.kind {
        yield model.ClassMember(name:, private: false, static: element.static, kind: .Field(element.annotation))
        continue
      }
      if let .AccessorField(_) = element.kind {
        yield model.ClassMember(name:, private: false, static: element.static, kind: .Field(element.annotation))
        continue
      }
      if let .InstanceMethod(function) = element.kind {
        let result = function.result ?? .NamedType(["any"], [])
        let signature = model.Signature(exported: false, type_parameters: function.type_parameters, parameters: class_member_parameters(function.parameters), result:)
        yield model.ClassMember(name:, private: false, static: element.static, kind: .Method(signature))
        continue
      }
      if let .GetAccessor(function) = element.kind {
        yield model.ClassMember(name:, private: false, static: element.static, kind: .Field(function.result))
        continue
      }
      if let .SetAccessor(_) = element.kind {
        yield model.ClassMember(name:, private: false, static: element.static, kind: .Field(null))
        continue
      }
      continue when element.kind is .EmptyMember
      return null
    }
  }
  model.ClassDeclaration(exported: false, type_parameters: declaration.type_parameters, base: null, members:)
}

pure ambient_statement(state: scanner.Cursor, depth: Int) -> Block {
  let next = scanner.scan(state)
  if state.text in ["interface", "type"] or (state.text == "const" and next.text == "enum") { return function_statement(state, depth + 1) }
  return ambient_declarators(state, depth) when state.text in ["const", "let", "var"]
  return ambient_function(state, depth) when state.text == "function" or (state.text == "async" and async_function_follows(state))
  return ambient_space(state, depth) when state.text in ["namespace", "module"]
  if state.text == "global" {
    guard next.text == "{" else {
      var ending = if next.text == ";" { scanner.scan(next) } else if next.newline or next.kind == .End or next.text == "}" { next } else { fail_token(next, "TS1005", "';' expected.") }
      ending = postpone(ending, state.start, state.end, (if depth == 0 { in_script } else { "" }) + "TS2669", "Augmentations for the global scope can only be directly nested in external modules or ambient module declarations.")
      ending.context.ambient_recording = state.context.ambient_recording
      return Block(ending, [.AmbientGlobal([])])
    }
    var entered = next
    entered.context.ambient_recording = false
    let body = ambient_members(entered, depth, .Global)
    var closing = postpone(body.cursor, state.start, state.end, (if depth == 0 { in_script } else { "" }) + "TS2669", "Augmentations for the global scope can only be directly nested in external modules or ambient module declarations.")
    closing.context.ambient_recording = state.context.ambient_recording
    closing = record_ambient_templates(closing, body.statements, state.context.ambient_path)
    return Block(closing, [.AmbientGlobal(body.statements)])
  }
  return entity_import(state, true) when state.text == "import"
  if state.text == "enum" {
    let declared = enum_declaration(state, depth, true)
    return Block(expect_token(declared.cursor, "}"), [.EnumDeclaration(declared.name, declared.members, .AmbientEnum)])
  }
  let abstract = state.text == "abstract"
  var class_at = if abstract { next } else { state }
  if abstract and next.kind == .Word and next.text == "declare" and !next.newline and scanner.scan(next).text == "class" {
    class_at = scanner.scan(postpone(next, next.start, next.end, "TS1029", "'declare' modifier must precede 'abstract' modifier."))
  }
  let declared = class_declaration(class_at, state.start, false, false, depth + 1, abstract:, ambient: true)
  var ending = expect_token(declared.cursor, "}")
  if ending.context.ambient_recording and declared.name != "" and ending.diagnostics.is_empty() {
    let span = model.Span(start: state.start, end: ending.previous_end)
    let shape = class_shape(declared.declaration)
    if shape != null {
      ending.context.ambient_exports += [model.AmbientExport(name: declared.name, kind: .AmbientShape(shape), span:)]
    } else {
      ending.context.ambient_exports += [model.AmbientExport(name: declared.name, kind: .AmbientUnknown, span:)]
    }
  }
  Block(ending, [.Erased([declared.name], .Named)])
}

type NamespaceExportTail = {cursor: scanner.Cursor, name: Str}

pure namespace_export_tail(state: scanner.Cursor) -> NamespaceExportTail {
  var s = expect(state, "as")
  s = expect(s, "namespace")
  let site = s
  var name = ""
  if s.diagnostics.is_empty() {
    if s.kind != .Word {
      s = fail_token(s, "TS1003", "Identifier expected.")
    } else if !identifier(s.text) {
      s = fail_token(s, "TS1359", f"Identifier expected. '{s.text}' is a reserved word that cannot be used here.")
    } else {
      name = s.text
      s = scanner.scan(s)
      s = reserved_use(s, site)
    }
  }
  if s.diagnostics.is_empty() and s.text != ";" and !s.newline and s.kind != .End and s.text != "}" {
    s = fail_token(s, "TS1005", "';' expected.")
  }
  if s.diagnostics.is_empty() and s.text == ";" { s = expect(s, ";") }
  NamespaceExportTail(cursor: s, name:)
}

pure namespace_declaration(state: scanner.Cursor, depth: Int, dotted = false) -> Block {
  return Block(reject(state, false), []) when depth >= 48
  if state.kind in [scanner.TemplateHead, scanner.NoSubstitutionTemplate] {
    return Block(fail_token(state, "TS1443", "Module declaration names may only use ' or \" quoted strings."), [])
  }
  if state.kind == .Quoted {
    let quoted = state
    var s = scanner.scan(quoted)
    if state.context.ambient_depth == 0 { s = postpone(s, quoted.start, quoted.end, "TS1035", "Only ambient modules can use quoted names.") }
    return Block(declaration_end(s), [.Erased([], .Named)]) when s.text != "{"
    return ambient_module_body(s, depth, state.text.byte_slice(1, state.text.byte_len() - 2), state.start)
  }
  return Block(fail_token(state, "TS1437", "Namespace must be given a name."), []) when state.kind != .Word and state.text == "{"
  if state.kind in [scanner.Integer, scanner.Numeric] { return Block(fail_token(state, "TS2819", f"Namespace name cannot be '{state.text}'."), []) }
  if !dotted and state.kind == .Word and !identifier(state.text) { return Block(fail_token(state, "TS2819", f"Namespace name cannot be '{state.text}'."), []) }
  let name = state.text
  var s = if dotted and state.kind == .Word and !identifier(state.text) { note_binding(scanner.scan(state), name) } else { note_binding(name_token(state), name) }
  if name != "" { s = note_immutable(s, name, "namespace", s.context.scopes) }
  if name != "" and name not in s.context.declared_types { s.context.declared_types[name] = true }
  if s.text == "." {
    let inner = namespace_declaration(expect(s, "."), depth + 1, true)
    if let .NamespaceDeclaration(nested, _, bound) = inner.statements.get(0) ?? model.EmptyStatement {
      let own = if model.instantiated(inner.statements[0]) { [nested] } else { [] }
      return Block(inner.cursor, [.NamespaceDeclaration(name, [model.NamespaceMember(exported: true, statement: inner.statements[0], dotted: true)], own + bound)])
    }
    return inner
  }
  s = expect_token(s, "{")
  let namespace_scopes = s.context.scopes
  let namespace_chain = [@namespace_scopes, s.context.next_scope]
  s = {...s,
    context: {...s.context,
      scopes: namespace_chain, next_scope: s.context.next_scope + 1, function_scope: namespace_chain,
      bound: [""], namespace_body: true, module_level: true, async_context: await_none, yield_context: yield_none,
      super_kind: super_outside, function_depth: 0, loop_depth: 0, switch_depth: 0, labels: [], loop_labels: [],
    },
  }
  var written: List[model.Statement] = []
  var signatures = []
  let members: List[model.NamespaceMember] = collect {
    while s.diagnostics.is_empty() and s.kind != .End and s.text != "}" {
      let start = s.start
      let exported = s.kind == .Word and s.text == "export"
      let head = if exported { scanner.scan(s) } else { s }
      if exported and head.kind == .Word and head.text == "as" and scanner.scan(head).text == "namespace" {
        let parsed = namespace_export_tail(head)
        s = parsed.cursor
        break unless s.diagnostics.is_empty()
        s = postpone(s, start, s.previous_end, "TS1316", "Global module exports may only appear at top level.")
        written += [model.Statement(kind: .NamespaceExport, span: model.Span(start:, end: s.previous_end), name: parsed.name, annotation: "", value: "", specifier: "")]
        yield model.NamespaceMember(exported: true, statement: .Erased([], .Named))
        continue
      }
      if exported and head.text == "=" {
        let assigned = expression(expect(head, "="), depth: depth + 1)
        s = declaration_end(assigned.cursor)
        s = postpone(s, start, s.previous_end, "TS1063", "An export assignment cannot be used in a namespace.")
        yield model.NamespaceMember(exported: true, statement: .ExportAssignment(assigned.value))
        continue
      }
      if exported and (head.text == "{" or head.text == "*" or (head.text == "type" and scanner.scan(head).text in ["{", "*"])) {
        var t = head
        if t.text == "type" { t = scanner.scan(t) }
        var listed = true
        if t.text == "*" {
          t = scanner.scan(t)
          if t.text == "as" { t = string_export_name(expect(t, "as")) }
        } else {
          listed = scanner.scan(t).text != "}"
          t = specifier_list(t)
        }
        if t.text == "from" {
          let source = expect(t, "from")
          if source.kind == .Quoted {
            s = clause_source(source)
            s = postpone(s, source.start, source.end, "TS1194", "Export declarations are not permitted in a namespace.")
          } else {
            s = declaration_end(scanner.scan(source))
            s = postpone(s, source.start, source.end, "TS1141", "String literal expected.")
          }
          yield model.NamespaceMember(exported: true, statement: .ExportClause(true))
        } else {
          s = declaration_end(t)
          s = postpone(s, start, s.previous_end, "TS1194", "Export declarations are not permitted in a namespace.")
          yield model.NamespaceMember(exported: true, statement: .ExportClause(listed))
        }
        continue
      }
      if exported and head.text == "default" {
        let after = scanner.scan(head)
        if after.text == "class" or (after.text == "abstract" and abstract_class_follows(after)) {
          let abstract = after.text == "abstract"
          let parsed = class_declaration(if abstract { scanner.scan(after) } else { after }, start, false, true, depth + 1, abstract:)
          var declaration = parsed.declaration
          declaration.default_export = false
          let named = generated_class_name(parsed.cursor, parsed.name, declaration, true)
          s = expect(named.cursor, "}")
          s = postpone(s, head.start, head.end, "TS1319", "A default export can only be used in an ECMAScript-style module.")
          let statement: model.FunctionStatement = if named.name == "" { .AnonymousDefaultClass(declaration) } else { .LocalClass(named.name, declaration) }
          yield model.NamespaceMember(exported: true, statement:)
          continue
        }
        if after.text == "function" or (after.text == "async" and async_function_follows(after)) {
          let asynchronous = after.text == "async"
          s = expect(if asynchronous { expect(after, "async") } else { after }, "function")
          let generator = s.text == "*"
          if generator { s = expect(s, "*") }
          var fn_name = ""
          if s.text not in ["(", "<"] { fn_name = s.text; s = binding_name(s) }
          let function = function_value(s, .DeclarationForm, fn_name, depth + 1, asynchronous:, generator:)
          s = function.cursor
          s = postpone(s, head.start, head.end, "TS1319", "A default export can only be used in an ECMAScript-style module.")
          yield model.NamespaceMember(exported: true, statement: .ExportDefaultFunction(function.value))
          continue
        }
        let value = expression(after, depth: depth + 1)
        s = declaration_end(value.cursor)
        s = postpone(s, start, s.previous_end, "TS1319", "A default export can only be used in an ECMAScript-style module.")
        yield model.NamespaceMember(exported: true, statement: .ExportDefaultValue(value.value))
        continue
      }
      if exported and namespace_export_unexpected(head) {
        s = fail_span(s, start, start + 6, "TS1128", "Declaration or statement expected.")
        break
      }
      if exported and (head.kind != .Word or head.text in ["default", "as"]) { s = reject(head, false); break }
      let signature = head.text == "declare" and scanner.scan(head).text == "function"
      let parsed = namespace_member(head, depth, exported)
      s = parsed.cursor
      if exported and head.kind == .Word and head.text in namespace_export_tolerated and !namespace_declaration_follows(head) {
        s = prepend_span(s, start, start + 6, "TS1128", "Declaration or statement expected.")
      }
      for statement in parsed.statements {
        if signature {
          let names = model.lexical_names(statement)
          continue when [own for own in names if own not in signatures].is_empty()
          signatures += names
        }
        written += [model.Statement(kind: .ModuleStatement(exported, statement), span: model.Span(start:, end: s.previous_end), name: "", annotation: "", value: "", specifier: "")]
        yield model.NamespaceMember(exported:, statement:)
      }
    }
  }
  var vars: Set[Str] = set.empty()
  var shadowed_space: Conflict? = null
  for stmt in written {
    if let .ModuleStatement(_, inner) = stmt.kind {
      if let .NamespaceDeclaration(own, _, _) = inner {
        if shadowed_space == null and model.instantiated(inner) and own in vars { shadowed_space = Conflict(span: stmt.span, name: own) }
      } else {
        for own in model.hoisted_vars([inner]) { vars = vars.add(own) }
      }
    }
  }
  let conflict = scope_conflict(written, namespace: true)
  let held = if conflict != null { conflict } else { shadowed_space }
  if let found = held {
    if found.hard {
      s = redeclaration_at(s, found.span, found.name)
    } else {
      s = postpone(s, found.span.start, found.span.end, "TS2300", f"Duplicate identifier '{found.name}'.")
    }
  }
  let bound = s.context.bound[1..]
  s = expect_token(s, "}")
  s = {...s,
    context: {...s.context,
      bound: if state.context.bound.is_empty() { [] } else { state.context.bound + bound },
      scopes: namespace_scopes, function_scope: state.context.function_scope,
      namespace_body: state.context.namespace_body, module_level: state.context.module_level,
      async_context: state.context.async_context, yield_context: state.context.yield_context,
      super_kind: state.context.super_kind, function_depth: state.context.function_depth,
      loop_depth: state.context.loop_depth, switch_depth: state.context.switch_depth,
      labels: state.context.labels, loop_labels: state.context.loop_labels,
    },
  }
  Block(s, [.NamespaceDeclaration(name, members, bound)])
}

pure module_candidate(state: scanner.Cursor) -> Bool {
  var s = state
  if s.text == "export" { s = scanner.scan(s) }
  let after = scanner.scan(s)
  return true when s.kind == .Word and s.text == "declare" and !after.newline and declaration_ahead(after)
  return true when abstract_declare_class_follows(s)
  return true when ambient_source(state.source.name) and s.start != state.start and s.kind == .Word and s.text == "default"
  if ambient_source(state.source.name) {
    return true when declaration_ahead(s)
    return s.kind == .Word or s.text in ["{", ";"]
  }
  if s.start != state.start {
    return after.text not in ["class", "abstract", "interface"] when s.text == "default"
    return (s.kind == .Word and s.text in ["const", "let", "var", "function", "enum", "using"]) or (s.text == "await" and using_follows(s)) or (s.text == "async" and async_function_follows(s)) or ((s.text == "namespace" or s.text == "module") and namespace_ahead(s)) or (s.text == "import" and import_equals_ahead(s)) or s.text == "=" or (s.text == "export" and scanner.scan(s).text in ["=", "default"])
  }
  return after.text in ["(", ".", "<"] or import_equals_ahead(s) when s.text == "import"
  return false when s.text == "class"
  return false when s.text == "abstract" and !after.newline
  return false when s.text == "interface" and after.kind == .Word and identifier(after.text) and !after.newline
  return false when s.text == "namespace" and after.kind == .Quoted and !after.newline
  return false when s.text == "module" and after.kind == .Quoted and !after.newline and scanner.scan(after).text != "{" and scanner.scan(after).text != ";"
  return false when s.text == "type" and after.kind == .Word and !after.newline
  return true when s.text == "?" and operator_text(s).starts_with("??")
  s.kind in [scanner.Word, scanner.Quoted, scanner.Integer, scanner.Numeric, scanner.TemplateHead, scanner.NoSubstitutionTemplate] or s.text in ["(", "[", "{", "+", "-", "*", "%", "&", "|", "^", ">", "!", "~", "++", "--", "/", ";", "<", "#"]
}

pure module_statement(state: scanner.Cursor) -> ModuleParsed {
  var entry = state
  entry.context.async_context = top_level_await(state)
  var parsed = module_body(entry)
  parsed.cursor.context.async_context = state.context.async_context
  parsed
}

pure declared_name(head: scanner.Cursor) -> Str {
  let next = scanner.scan(head)
  return "" when head.text == "global" or next.kind != .Word
  if head.text == "abstract" or (head.text == "const" and next.text == "enum") { scanner.scan(next).text } else { next.text }
}

pure module_body(state: scanner.Cursor) -> ModuleParsed {
  let start = state.start
  var s = state
  let exporting = s.text == "export"
  if exporting { s = expect(s, "export") }
  if exporting and s.text in ["namespace", "module"] {
    let named = scanner.scan(s)
    if named.newline or named.kind not in [scanner.Word, scanner.Quoted] {
      return ModuleParsed(cursor: fail_span(state, start, start + 6, "TS1128", "Declaration or statement expected."), statements: [])
    }
  }
  if exporting and s.text == "export" and scanner.scan(s).text == "=" {
    s = scanner.scan(postpone(s, start, start + 6, "TS1120", "An export assignment cannot have modifiers."))
  }
  if exporting and s.kind == .Word and s.text == "export" and scanner.scan(s).text == "default" {
    let default_token = scanner.scan(s)
    let after = scanner.scan(default_token)
    let declaration_default = after.text in ["class", "function", "interface", "@"] or (after.text == "abstract" and scanner.scan(after).text == "class" and !scanner.scan(after).newline) or (after.text == "async" and scanner.scan(after).text == "function" and !scanner.scan(after).newline)
    if !declaration_default {
      s = scanner.scan(postpone(s, start, start + 6, "TS1120", "An export assignment cannot have modifiers."))
    }
  }
  let upcoming = scanner.scan(s)
  if !exporting and s.kind == .Word and s.text == "default" {
    return ModuleParsed(cursor: fail_token(s, "TS1005", "'export' expected."), statements: [])
  }
  if exporting and s.text == "default" {
    let head = expect(s, "default")
    if head.text == "function" or (head.text == "async" and async_function_follows(head)) {
      let asynchronous = head.text == "async"
      s = expect(if asynchronous { expect(head, "async") } else { head }, "function")
      let generator = s.text == "*"
      if generator { s = expect(s, "*") }
      var name = ""
      if s.kind == .Word and identifier(s.text) {
        name = s.text
        s = binding_name(s)
      }
      let named = if name == "" { model.Span(start:, end: s.previous_end) } else { model.Span(start: s.previous_end - name.byte_len(), end: s.previous_end) }
      let declaration_file = model.declaration_file(s.source.name)
      let function = function_value(s, .DeclarationForm, name, 1, asynchronous:, generator:, bodiless: true)
      s = function.cursor
      if declaration_file and !function.bodiless {
        s = postpone(s, function.body_start, function.body_start + 1, "TS1183", "An implementation cannot be declared in ambient contexts.")
      }
      if !declaration_file and function.bodiless {
        return ModuleParsed(cursor: s, statements: []) when !s.diagnostics.is_empty()
        return ModuleParsed(cursor: reject(s, false), statements: []) when s.text in [";", "}"] or s.kind == .End or s.newline
        return ModuleParsed(cursor: fail_token(s, "TS1144", "'{' or ';' expected."), statements: [])
      }
      s = defaulting(s, .FunctionDefault, start, named)
      if declaration_file and s.diagnostics.is_empty() { s = function_body_end(s) }
      let item = model.Statement(kind: .DefaultFunction(function.value), span: model.Span(start:, end: s.previous_end), name:, annotation: "", value: "", specifier: "")
      return ModuleParsed(cursor: s, statements: [item])
    }
    let value = expression(head, depth: 0)
    s = value.cursor
    if s.diagnostics.is_empty() and s.text != ";" and !(s.kind == .End or s.newline or s.text == "}") { s = expect_token(s, ";") }
    if s.text == ";" and s.diagnostics.is_empty() { s = expect(s, ";") }
    s = defaulting(s, if entity_expression(value.value) { scanner.NameDefault } else { scanner.ValueDefault }, start, if value.value is .ReadName(_) { model.Span(start: head.start, end: head.end) } else { model.Span(start:, end: s.previous_end) })
    let item = model.Statement(kind: .ExportDefault(value.value), span: model.Span(start:, end: s.previous_end), name: "default", annotation: "", value: "", specifier: "")
    return ModuleParsed(cursor: s, statements: [item])
  }
  if exporting and s.text == "=" {
    let assigned = expression(expect(s, "="), depth: 0)
    s = declaration_end(assigned.cursor)
    if !model.declaration_file(s.source.name) and !s.source.name.ends_with(".cts") { s = postpone(s, start, s.previous_end, "TS1203", "Export assignment cannot be used when targeting ECMAScript modules. Consider using 'export default' or another module format instead.") }
    let item = model.Statement(kind: .ExportEquals, span: model.Span(start:, end: s.previous_end), name: constants.dotted(assigned.value), annotation: "", value: "", specifier: "")
    return ModuleParsed(cursor: s, statements: [item])
  }
  if import_equals_ahead(s) {
    let keyword = s
    let marked = scanner.scan(s)
    let erased = marked.text == "type" and scanner.scan(marked).text != "="
    let binding = if erased { scanner.scan(marked) } else { marked }
    let target = scanner.scan(scanner.scan(binding))
    if target.text == "require" and scanner.scan(target).text == "(" {
      let module = expect(expect(target, "require"), "(")
      if module.kind != .Quoted {
        let named = declaration_end(expect(scanner.scan(module), ")"))
        let item = model.Statement(kind: .TypeOnly(if exporting { model.NamedExport } else { model.NamedImport }), span: model.Span(start:, end: named.previous_end), name: binding.text, annotation: "", value: "", specifier: "")
        return ModuleParsed(cursor: postpone(named, module.start, module.end, "TS1141", "String literal expected."), statements: [item])
      }
      s = declaration_end(expect(scanner.scan(module), ")"))
      if !erased and !model.declaration_file(s.source.name) {
        s = postpone(s, start, s.previous_end, "TS1202", "Import assignment cannot be used when targeting ECMAScript modules. Consider using 'import * as ns from \"mod\"', 'import {a} from \"mod\"', 'import d from \"mod\"', or another module format instead.")
      }
      let item = model.Statement(kind: .TypeOnly(if exporting { model.NamedExport } else { model.NamedImport }), span: model.Span(start:, end: s.previous_end), name: binding.text, annotation: "", value: "", specifier: module.text.byte_slice(1, module.text.byte_len() - 2))
      return ModuleParsed(cursor: s, statements: [item])
    }
    var root = model.Span(start: target.start, end: target.end)
    if erased {
      var bs = name_token(binding)
      if !exporting { bs = bind_name(bs, binding) }
      bs = expect(bs, "=")
      if bs.kind not in [scanner.Word, scanner.End] { return ModuleParsed(cursor: fail_token(bs, "TS1003", "Identifier expected."), statements: []) }
      let alias = entity_path(bs, binding.text)
      s = alias.cursor
      return ModuleParsed(cursor: s, statements: []) unless s.diagnostics.is_empty()
      s = postpone(s, keyword.start, keyword.end, "TS1392", "An import alias cannot use 'import type'")
      let item = model.Statement(kind: .TypeOnly(.NamedImport), span: model.Span(start:, end: s.previous_end), name: binding.text, annotation: "", value: "", specifier: "", name_span: root)
      return ModuleParsed(cursor: s, statements: [item])
    }
    let alias = entity_import(s, exporting)
    s = alias.cursor
    return ModuleParsed(cursor: s, statements: []) unless s.diagnostics.is_empty()
    let item = model.Statement(kind: .ModuleStatement(exporting, alias.statements[0]), span: model.Span(start:, end: s.previous_end), name: binding.text, annotation: "", value: "", specifier: "", name_span: root)
    return ModuleParsed(cursor: s, statements: [item])
  }
  if s.kind == .Word and s.text == "declare" and !upcoming.newline and upcoming.text == "type" and scanner.scan(upcoming).kind == .Word and scanner.scan(upcoming).newline {
    return ModuleParsed(cursor: fail_token(scanner.scan(upcoming), "TS1142", "Line break not permitted here."), statements: [])
  }
  if s.kind == .Word and s.text == "declare" and !upcoming.newline and upcoming.kind == .Word and upcoming.text in ["module", "namespace"] and !scanner.scan(upcoming).newline and scanner.scan(upcoming).text == "{" {
    return ModuleParsed(cursor: fail_token(scanner.scan(upcoming), "TS1437", "Namespace must be given a name."), statements: [])
  }
  let declares = s.kind == .Word and s.text == "declare" and !upcoming.newline and (declaration_ahead(upcoming) or (upcoming.kind == .Word and upcoming.text == "let" and scanner.scan(upcoming).text == "#"))
  if declares or abstract_declare_class_follows(s) or (ambient_source(s.source.name) and declaration_ahead(s)) {
    let head = if declares { upcoming } else { s }
    let parsed = ambient_declaration(head, 0)
    s = parsed.cursor
    return ModuleParsed(cursor: s, statements: []) unless s.diagnostics.is_empty()
    if declares and head.text == "import" {
      s = postpone(s, start, s.previous_end, "TS1079", "A 'declare' modifier cannot be used with an import declaration.")
      return ModuleParsed(cursor: s, statements: [model.Statement(kind: .ModuleStatement(exporting, .Erased([], .Named)), span: model.Span(start:, end: s.previous_end), name: "", annotation: "", value: "", specifier: "")])
    }
    var item = model.Statement(kind: .ModuleStatement(exporting, parsed.statements[0]), span: model.Span(start:, end: s.previous_end), name: declared_name(head), annotation: "", value: "", specifier: "")
    if let .Erased(names, variables) = parsed.statements[0] {
      if names.len() > 1 {
        let items = collect {
          for name in names {
            item.name = name
            item.kind = .ModuleStatement(exporting, .Erased([name], variables))
            yield item
          }
        }
        return ModuleParsed(cursor: s, statements: items)
      }
      if !names.is_empty() { item.name = names[0] }
    }
    return ModuleParsed(cursor: s, statements: [item])
  }
  if namespace_ahead(s) {
    let name = scanner.scan(s).text
    let parsed = namespace_declaration(space_name(s), 0)
    s = parsed.cursor
    return ModuleParsed(cursor: s, statements: []) unless s.diagnostics.is_empty()
    let item = model.Statement(kind: .ModuleStatement(exporting, parsed.statements[0]), span: model.Span(start:, end: s.previous_end), name:, annotation: "", value: "", specifier: "")
    return ModuleParsed(cursor: s, statements: [item])
  }
  if s.kind == .Word and s.text == "global" and !upcoming.newline and upcoming.text == "{" {
    let parsed = ambient_statement(s, 1)
    s = parsed.cursor
    return ModuleParsed(cursor: s, statements: []) unless s.diagnostics.is_empty()
    let item = model.Statement(kind: .ModuleStatement(exporting, parsed.statements[0]), span: model.Span(start:, end: s.previous_end), name: "", annotation: "", value: "", specifier: "")
    return ModuleParsed(cursor: s, statements: [item])
  }
  if s.kind == .Word and s.text == "module" and scanner.scan(s).kind == .Quoted and !scanner.scan(s).newline {
    let quoted = scanner.scan(s)
    let parsed = ambient_space(s, 0)
    s = parsed.cursor
    return ModuleParsed(cursor: s, statements: []) unless s.diagnostics.is_empty()
    s = postpone(s, quoted.start, quoted.end, "TS1035", "Only ambient modules can use quoted names.")
    let item = model.Statement(kind: .ModuleStatement(exporting, parsed.statements[0]), span: model.Span(start:, end: s.previous_end), name: "", annotation: "", value: "", specifier: "")
    return ModuleParsed(cursor: s, statements: [item])
  }
  let head = s
  var top = s
  top.context.module_level = true
  let parsed = function_statement(top, 0, exported: exporting, list_element: true)
  s = parsed.cursor
  s.context.module_level = false
  return ModuleParsed(cursor: s, statements: []) unless s.diagnostics.is_empty()
  if parsed.statements.len() != 1 { return ModuleParsed(cursor: reject(head, false), statements: []) }
  let statement = parsed.statements[0]
  if exporting and !(statement is .Declaration(_, _) or statement is .LocalFunction(_) or statement is .OverloadSignature(_) or statement is .EnumDeclaration(_, _, _)) {
    return ModuleParsed(cursor: reject(head, false), statements: [])
  }
  if let .Declaration(binding, _) = statement {
    if exporting and binding == .Using { s = postpone(s, state.start, state.end, "TS1491", "'export' modifier cannot appear on a 'using' declaration.") }
    if exporting and binding == .AwaitUsing { s = postpone(s, state.start, state.end, "TS1495", "'export' modifier cannot appear on an 'await using' declaration.") }
  }
  let names = statement_names(statement, exporting)
  let first = if names.is_empty() { "" } else { names[0].name }
  let item = model.Statement(kind: .ModuleStatement(exporting, statement), span: model.Span(start:, end: s.previous_end), name: first, annotation: "", value: "", specifier: "")
  ModuleParsed(cursor: s, statements: [item])
}

type ReferencePath = {value: Str, start: Int, end: Int}

pure pragma_name(text: Str, pos: Int) -> Str {
  var at = pos
  while at < text.byte_len() {
    let b = text.byte_at(at) ?? -1
    if (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b == 45 { at += 1; continue }
    break
  }
  text.byte_slice(pos, at - pos).lower()
}

pure blank_end(text: Str, pos: Int) -> Int {
  var at = pos
  while at < text.byte_len() {
    let b = text.byte_at(at) ?? -1
    if b == 32 or b == 9 { at += 1; continue }
    break
  }
  at
}

type QuotedArgument = {value: Str, end: Int}

pure quoted_argument(text: Str, pos: Int) -> QuotedArgument? {
  let quote = text.byte_at(pos) ?? -1
  return null unless quote == 34 or quote == 39
  let mark = if quote == 34 { "\"" } else { "'" }
  let close = text.find(mark, pos + 1) ?? -1
  return null when close < 0
  QuotedArgument(text.byte_slice(pos + 1, close - pos - 1), close + 1)
}

type ReferenceMode = {value: Str, start: Int, end: Int}

type ReferenceDirective = {path: ReferencePath?, mode: ReferenceMode?, invalid: Bool = false}

pure reference_directive(comment: Str) -> ReferenceDirective {
  let none = ReferenceDirective(path: null, mode: null)
  return none unless comment.byte_at(0) == 47 and comment.byte_at(1) == 47 and comment.byte_at(2) == 47
  var pos = blank_end(comment, 3)
  return none unless (comment.byte_at(pos) ?? -1) == 60
  return none unless pragma_name(comment, pos + 1) == "reference"
  pos += 10
  var values: Map[Str] = {}
  var path: ReferencePath? = null
  var mode: ReferenceMode? = null
  while pos <= comment.byte_len() {
    pos = blank_end(comment, pos)
    break when (comment.byte_at(pos) ?? -1) == 47 and (comment.byte_at(pos + 1) ?? -1) == 62
    let name = pragma_name(comment, pos)
    break when name == ""
    pos = blank_end(comment, pos + name.byte_len())
    break unless (comment.byte_at(pos) ?? -1) == 61
    pos = blank_end(comment, pos + 1)
    guard let argument = quoted_argument(comment, pos) else { break }
    values[name] = argument.value
    if name == "path" { path = ReferencePath(value: argument.value, start: pos + 1, end: argument.end - 1) }
    if name == "resolution-mode" { mode = ReferenceMode(value: argument.value, start: pos + 1, end: argument.end - 1) }
    pos = argument.end
  }
  let no_default_lib = (values.get("no-default-lib") ?? "") == "true"
  let typed = "types" in values
  let libed = "lib" in values
  var chosen: ReferencePath? = null
  if !no_default_lib and !typed and !libed { chosen = path }
  var invalid: ReferenceMode? = null
  if let found = mode {
    if !no_default_lib and typed and found.value not in ["import", "require"] { invalid = found }
  }
  ReferenceDirective(path: chosen, mode: invalid, invalid: !no_default_lib and !typed and !libed and !("path" in values))
}

pure resolved_reference(base: List[Str], path: Str) -> Str {
  var parts = [@base]
  for piece in path.replace("\\", with: "/").split("/") {
    continue when piece == "" or piece == "."
    if piece == ".." {
      return "" when parts.is_empty()
      let last = parts.len() - 1
      parts = parts[..last]
      continue
    }
    parts += [piece]
  }
  parts.join("/")
}

pure self_reference(path: ReferencePath, base: List[Str], source: Str) -> Bool {
  let target = resolved_reference(base, path.value)
  return false when target == "" or target.starts_with("/")
  return true when target == source
  let tail = path.value.split("/")
  let name = if tail.is_empty() { "" } else { tail[-1] }
  return false when "." in name
  for extension in [".ts", ".tsx", ".mts", ".cts", ".d.ts"] {
    return true when target + extension == source
  }
  false
}

pure self_references(state: scanner.Cursor) -> scanner.Cursor {
  let source = state.source
  let text = source.text
  let parts = source.name.split("/")
  let last = parts.len() - 1
  let base = if last == 0 { [] } else { parts[..last] }
  var pos = 0
  var s = state
  if (text.byte_at(0) ?? -1) == 35 and (text.byte_at(1) ?? -1) == 33 {
    while pos < text.byte_len() and (text.byte_at(pos) ?? -1) not in [10, 13] { pos += 1 }
  }
  while pos < text.byte_len() {
    let b = text.byte_at(pos) ?? -1
    if b == 32 or (b >= 9 and b <= 13) { pos += 1; continue }
    if b == 239 and (text.byte_at(pos + 1) ?? -1) == 187 and (text.byte_at(pos + 2) ?? -1) == 191 { pos += 3; continue }
    break unless b == 47
    let next = text.byte_at(pos + 1) ?? -1
    if next == 47 {
      let start = pos
      while pos < text.byte_len() and (text.byte_at(pos) ?? -1) not in [10, 13] { pos += 1 }
      let comment = text.byte_slice(start, pos - start)
      let directive = reference_directive(comment)
      if directive.invalid {
        s = fail_span(s, start, start + comment.byte_len(), "TS1084", "Invalid 'reference' directive syntax.")
        break
      }
      if let found = directive.path {
        if !model.declaration_file(source.name) and self_reference(found, base, source.name) {
          s = postpone(s, start + found.start, start + found.end, "TS1006", "A file cannot have a reference to itself.")
        }
      }
      if let found = directive.mode {
        s = fail_span(s, start + found.start, start + found.end, "TS1453", "`resolution-mode` should be either `require` or `import`.")
      }
      continue
    }
    if next == 42 {
      let close = text.find("*/", pos + 2) ?? -1
      pos = if close < 0 { text.byte_len() } else { close + 2 }
      continue
    }
    break
  }
  s
}

pure grammar_check_code(code: Str) -> Bool {
  let bare = code.split(":")[-1]
  bare.byte_len() == 6 and bare.starts_with("TS1")
}

pure declared_function_shape(state: scanner.Cursor, name: Str) -> scanner.DeclaredFunction? {
  var found: scanner.DeclaredFunction? = null
  for declaration in state.context.declared_functions { if declaration.name == name { found = declaration } }
  found
}

type InterfaceProperty = {name: Str, target: model.SignatureType}
type InterfaceShape = {name: Str, parameters: List[Str], properties: List[InterfaceProperty]}
type FunctionParamShape = {name: Str, type_parameters: List[Str], first: model.SignatureType?}

pure decorator_ref_type(ref: model.TypeRef) -> model.SignatureType {
  var target: model.SignatureType = .NamedType([ref.name], [])
  if ref.argument != "" { target = .NamedType([ref.name], [.NamedType([ref.argument], [])]) }
  target
}

pure interface_properties(members: List[model.InterfaceMember]) -> List[InterfaceProperty] {
  collect {
    for member in members {
      if let .RequiredProperty(property) = member { yield InterfaceProperty(name: property.name, target: decorator_ref_type(property.target)) } else if let .TypedProperty(label, optional, target) = member {
        continue when optional
        yield InterfaceProperty(name: label, target:)
      } else if let .MethodSignature(label, signature) = member {
        yield InterfaceProperty(name: label, target: .FunctionType(signature.type_parameters, signature.parameters, signature.result))
      }
    }
  }
}

pure interface_shapes(statements: List[model.Statement]) -> List[InterfaceShape] {
  collect {
    for stmt in statements {
      if let .TemplateInterface(template) = stmt.kind {
        continue when stmt.name == ""
        let parameters = [parameter.name for parameter in template.parameters]
        yield InterfaceShape(name: stmt.name, parameters:, properties: interface_properties(template.members))
      }
    }
  }
}

pure function_first_params(statements: List[model.Statement]) -> List[FunctionParamShape] {
  collect {
    for stmt in statements {
      continue when stmt.name == ""
      if let .ModuleStatement(_, inner) = stmt.kind {
        var body: model.FunctionStatement = inner
        if let .Exported(wrapped) = inner { body = wrapped }
        if let .LocalFunction(function) = body {
          if function.parameters.len() == 1 and function.parameters[0].kind == .RequiredParameter {
            let type_parameters = [parameter.name for parameter in function.type_parameters]
            yield FunctionParamShape(name: stmt.name, type_parameters:, first: function.parameters[0].annotation)
          }
        }
      }
    }
  }
}

pure static_method_returns_void(entry: scanner.StaticMemberShape) -> Bool {
  return false when entry.returns_instance
  guard let annotated = entry.result else { return true }
  if let .NamedType(path, arguments) = annotated {
    return path.len() == 1 and arguments.is_empty() and path[0] in ["void", "undefined", "never"]
  }
  false
}

pure decorator_property_mismatch(property: InterfaceProperty, parameter: Str, binding: Str, class_name: Str, statics: List[scanner.StaticMemberShape]) -> Bool {
  var result: model.SignatureType = property.target
  if let .ParenthesizedType(inner) = result { result = inner }
  if let .NamedType(path, arguments) = result {
    return false unless path.len() == 1 and arguments.is_empty() and path[0] == parameter
    if property.name == "prototype" { return !(binding == "instance" or binding == class_name) }
    for entry in statics { return false when entry.name == property.name }
    return true
  }
  if let .FunctionType(_, _, inner) = result {
    var word = ""
    if let .NamedType(path, arguments) = inner {
      if path.len() == 1 and arguments.is_empty() { word = path[0] }
    }
    return false unless word == parameter
    return false unless binding == "instance" or binding == class_name
    for entry in statics {
      if entry.name == property.name {
        return false when entry.kind == .StaticValue
        return static_method_returns_void(entry)
      }
    }
    return true
  }
  false
}

pure resolve_decorator_shapes(state: scanner.Cursor, statements: List[model.Statement]) -> scanner.Cursor {
  return state when state.context.class_decorators.is_empty()
  let shapes = interface_shapes(statements)
  return state when shapes.is_empty()
  let functions = function_first_params(statements)
  return state when functions.is_empty()
  var s = state
  for site in s.context.class_decorators {
    continue unless site.shape == .NameExpr
    continue when site.class_name == ""
    var first: model.SignatureType? = null
    var type_params = []
    for function in functions {
      if function.name == site.name { first = function.first; type_params = function.type_parameters }
    }
    guard let annotation = first else { continue }
    var iface_name = ""
    var binding = ""
    if let .NamedType(path, arguments) = annotation {
      if path.len() == 1 and arguments.len() == 1 {
        if let .NamedType(inner_path, inner_arguments) = arguments[0] {
          if inner_path.len() == 1 and inner_arguments.is_empty() {
            iface_name = path[0]
            binding = if inner_path[0] in type_params { "instance" } else { inner_path[0] }
          }
        }
      }
    }
    continue when iface_name == ""
    continue when binding in state.context.class_names and binding != site.class_name
    var shape: InterfaceShape? = null
    for candidate in shapes { if candidate.name == iface_name { shape = candidate } }
    guard let found = shape else { continue }
    continue unless found.parameters.len() == 1
    let parameter = found.parameters[0]
    var mismatch = false
    for property in found.properties {
      if decorator_property_mismatch(property, parameter, binding, site.class_name, site.statics) { mismatch = true }
    }
    if mismatch { s = postpone(s, site.start, site.start + 1, "TS1238", "Unable to resolve signature of class decorator when called as an expression.") }
  }
  s
}

pure resolve_class_decorators(state: scanner.Cursor) -> scanner.Cursor {
  return state when state.context.class_decorators.is_empty()
  var s = state
  for site in s.context.class_decorators {
    var arity: scanner.DecoratorArity? = null
    var fits: List[scanner.ParamFit] = []
    var class_value = false
    if site.shape == .CallableExpr {
      arity = site.arity
      fits = site.params
    } else if let declaration = declared_function_shape(s, site.name) {
      if site.shape == .NameExpr {
        arity = declaration.arity
        fits = declaration.params
      } else if let result = declaration.result {
        arity = result
        fits = declaration.result_params
      }
    } else if site.shape == .NameExpr and site.name in s.context.class_names and site.name not in s.context.value_names {
      class_value = true
    }
    if class_value {
      s = postpone(s, site.start, site.start + 1, "TS1238", "Unable to resolve signature of class decorator when called as an expression.")
      continue
    }
    guard let facts = arity else { continue }
    let argument_count = if facts.total <= 1 { 1 } else { 2 }
    if !facts.rest and argument_count > facts.total {
      s = postpone(s, site.start, site.start + 1, "TS1238", "Unable to resolve signature of class decorator when called as an expression.")
      continue
    }
    if facts.required > argument_count and !facts.void_spare {
      s = postpone(s, site.at, site.at + 1, "TS1238", "Unable to resolve signature of class decorator when called as an expression.")
      continue
    }
    var bad = false
    let limit = if facts.total < argument_count { facts.total } else { argument_count }
    for index in range(limit) {
      if index < fits.len() {
        if fits[index] == .Never or (index == 1 and fits[index] == .FunctionObject) { bad = true }
      }
    }
    if bad { s = postpone(s, site.start, site.start + 1, "TS1238", "Unable to resolve signature of class decorator when called as an expression.") }
  }
  s
}

pure awaits_any_member(target: model.SignatureType) -> Bool {
  if let .ParenthesizedType(inner) = target { return awaits_any_member(inner) }
  if let .UnionType(members) = target {
    for member in members { return true when awaits_any_member(member) }
  }
  if let .NamedType(path, arguments) = target { return path.len() == 1 and arguments.is_empty() and (path[0] == "any" or path[0] == "unknown") }
  false
}

pure awaited_cycle_member(name: Str, target: model.SignatureType) -> Bool {
  if let .ParenthesizedType(inner) = target { return awaited_cycle_member(name, inner) }
  if let .UnionType(members) = target {
    for member in members { return true when awaited_cycle_member(name, member) }
    return false
  }
  if let .NamedType(path, arguments) = target {
    if path.len() == 1 and path[0] == "Promise" and arguments.len() == 1 {
      let argument = arguments[0]
      if let .NamedType(inner_path, inner_arguments) = argument { return inner_path.len() == 1 and inner_path[0] == name and inner_arguments.is_empty() }
    }
  }
  false
}

pure awaited_cycle_aliases(statements: List[model.Statement]) -> List[Str] {
  collect {
    for stmt in statements {
      if let .TypeAlias(declaration) = stmt.kind {
        continue when stmt.name == "" or !declaration.type_parameters.is_empty()
        continue when awaits_any_member(declaration.target)
        yield stmt.name when awaited_cycle_member(stmt.name, declaration.target)
      }
    }
  }
}

pure awaits_cyclic_target(target: model.SignatureType, cyclic: List[Str]) -> Bool {
  if let .ParenthesizedType(inner) = target { return awaits_cyclic_target(inner, cyclic) }
  if let .UnionType(members) = target {
    return false when awaits_any_member(target)
    for member in members { return true when awaits_cyclic_target(member, cyclic) }
    return false
  }
  if let .NamedType(path, arguments) = target {
    guard path.len() == 1 else { return false }
    if path[0] == "Promise" and arguments.len() == 1 { return awaits_cyclic_target(arguments[0], cyclic) }
    return arguments.is_empty() and path[0] in cyclic
  }
  false
}

pure resolve_awaited_cycles(state: scanner.Cursor, statements: List[model.Statement]) -> scanner.Cursor {
  return state when state.context.await_names.is_empty() or state.context.typed_names.is_empty()
  let cyclic = awaited_cycle_aliases(statements)
  return state when cyclic.is_empty()
  for stmt in statements { return state when stmt.name == "Promise" }
  var s = state
  for target in s.context.await_names {
    continue when target.narrowed
    var best = -1
    var hit = false
    for entry in s.context.typed_names {
      continue when entry.name != target.name
      continue unless chain_visible(entry.scopes, target.scopes)
      if entry.scopes.len() >= best {
        best = entry.scopes.len()
        hit = awaits_cyclic_target(entry.target, cyclic)
      }
    }
    for binding in s.context.bindings {
      continue when binding.name != target.name
      continue unless chain_visible(binding.scopes, target.scopes)
      if binding.scopes.len() > best { best = binding.scopes.len(); hit = false }
    }
    if hit {
      s = postpone(s, target.span.start, target.span.end, "TS1062", "Type is referenced directly or indirectly in the fulfillment callback of its own 'then' method.")
    }
  }
  s
}

pure decorator_call_return(target: model.SignatureType, statements: List[model.Statement], depth: Int) -> model.SignatureType? {
  return null when depth > 4
  if let .ParenthesizedType(inner) = target { return decorator_call_return(inner, statements, depth + 1) }
  if let .FunctionType(_, _, inner) = target { return inner }
  if let .NamedType(path, arguments) = target {
    return null when path.len() != 1 or !arguments.is_empty()
    let word = path[0]
    if word in ["MethodDecorator", "ClassDecorator", "PropertyDecorator", "ParameterDecorator"] { return target }
    guard let alias = type_alias_target(statements, word) else { return null }
    return decorator_call_return(alias, statements, depth + 1)
  }
  null
}

pure member_decorator_return(state: scanner.Cursor, site: scanner.MemberDecoratorSite, statements: List[model.Statement]) -> model.SignatureType? {
  for declaration in state.context.declared_functions {
    if declaration.name == site.name {
      guard let returns = declaration.returns else { return null }
      return decorator_call_return(returns, statements, 0) when site.shape == .CallExpr
      return returns
    }
  }
  for entry in state.context.typed_names {
    return decorator_call_return(entry.target, statements, 0) when entry.name == site.name
  }
  null
}

pure decorator_return_bad(target: model.SignatureType) -> Bool {
  if let .ParenthesizedType(inner) = target { return decorator_return_bad(inner) }
  if let .NamedType(path, arguments) = target {
    return false when path.len() == 1 and arguments.is_empty() and path[0] in ["void", "any", "undefined", "never", "unknown", "ClassDecorator", "PropertyDecorator", "ParameterDecorator"]
    return true
  }
  if let .UnionType(members) = target {
    for member in members { return true when decorator_return_bad(member) }
    return false
  }
  false
}

pure resolve_member_decorators(state: scanner.Cursor, statements: List[model.Statement]) -> scanner.Cursor {
  return state when state.context.member_decorators.is_empty()
  var s = state
  for site in s.context.member_decorators {
    continue when site.shape == .NameExpr and site.name in s.context.zero_functions
    guard let target = member_decorator_return(s, site, statements) else { continue }
    if decorator_return_bad(target) {
      s = postpone(s, site.start, site.start + 1, "TS1270", "Decorator function return type is not assignable to the expected decorator return type.")
    }
  }
  s
}

pure never_annotation(target: model.SignatureType) -> Bool {
  if let .NamedType(path, arguments) = target {
    return path.len() == 1 and arguments.is_empty() and path[0] == "never"
  }
  false
}

pure any_annotation(target: model.SignatureType) -> Bool {
  if let .NamedType(path, arguments) = target {
    return path.len() == 1 and arguments.is_empty() and path[0] == "any"
  }
  false
}

pure substitute_type_parameter(names: List[Str], arguments: List[model.SignatureType], target: model.SignatureType) -> model.SignatureType {
  if let .NamedType(path, inner) = target {
    if path.len() == 1 and inner.is_empty() {
      for index in range(names.len()) {
        if names[index] == path[0] {
          return arguments[index] when index < arguments.len()
        }
      }
    }
  }
  target
}

pure then_receiver_mismatch(entry: scanner.ThenReceiver, arguments: List[model.SignatureType]) -> Bool {
  var owner_ok = false
  var this_arguments: List[model.SignatureType] = []
  if let .NamedType(path, inner) = entry.receiver {
    owner_ok = path.len() == 1 and path[0] == entry.owner and inner.len() == arguments.len()
    this_arguments = inner
  }
  return false unless owner_ok
  for index in range(this_arguments.len()) {
    let expected = substitute_type_parameter(entry.type_parameters, arguments, this_arguments[index])
    if never_annotation(expected) and !never_annotation(arguments[index]) and !any_annotation(arguments[index]) { return true }
  }
  false
}

pure resolve_await_receivers(state: scanner.Cursor) -> scanner.Cursor {
  return state when state.context.await_names.is_empty() or state.context.then_receivers.is_empty() or state.context.typed_names.is_empty()
  var s = state
  for target in s.context.await_names {
    for entry in s.context.then_receivers {
      var best = -1
      var hit = false
      for declared in s.context.typed_names {
        continue when declared.name != target.name
        continue unless chain_visible(declared.scopes, target.scopes)
        if declared.scopes.len() >= best {
          best = declared.scopes.len()
          hit = false
          if let .NamedType(path, inner) = declared.target {
            if path.len() == 1 and path[0] == entry.owner and then_receiver_mismatch(entry, inner) { hit = true }
          }
        }
      }
      for binding in s.context.bindings {
        continue when binding.name != target.name
        continue unless chain_visible(binding.scopes, target.scopes)
        if binding.scopes.len() > best { best = binding.scopes.len(); hit = false }
      }
      if hit {
        s = postpone(s, target.span.start, target.span.end, "TS1320", "Type of 'await' operand must either be a valid promise or must not contain a callable 'then' member.")
      }
    }
  }
  s
}

pure resolve_typeof_satisfies(state: scanner.Cursor) -> scanner.Cursor {
  return state when state.context.typeof_satisfies.is_empty() or state.context.callables.is_empty()
  var s = state
  for site in s.context.typeof_satisfies {
    var best = -1
    var hit = false
    for entry in s.context.callables {
      continue when entry.name != site.name
      continue unless chain_visible(entry.scopes, site.scopes)
      if entry.scopes.len() >= best { best = entry.scopes.len(); hit = true }
    }
    for binding in s.context.bindings {
      continue when binding.name != site.name
      continue unless chain_visible(binding.scopes, site.scopes)
      if binding.scopes.len() > best { best = binding.scopes.len(); hit = false }
    }
    continue unless hit
    s = postpone(s, site.span.start, site.span.end, "TS1360", f"Type '{site.kind}' does not satisfy the expected type 'typeof {site.name}'.")
  }
  s
}

pure resolve_named_key_deferred(state: scanner.Cursor) -> scanner.Cursor {
  return state when state.context.index_named_spans.is_empty()
  var s = state
  s.deferred = collect {
    for item in s.deferred {
      var name = ""
      if item.code == "TS1268" {
        for index in range(s.context.index_named_spans.len()) {
          let span = s.context.index_named_spans[index]
          if span.start == item.span.start and span.end == item.span.end {
            name = s.context.index_named_names[index]
            break
          }
        }
      }
      let retyped = name != "" and (name in s.context.type_params or name in s.context.enum_names)
      continue when name in s.context.type_aliases and !retyped
      if retyped {
        yield model.Diagnostic(category: item.category, code: "TS1337", message: "An index signature parameter type cannot be a literal type or generic type. Consider using a mapped object type instead.", file: item.file, span: item.span)
      } else {
        yield item
      }
    }
  }
  s
}

pure prefixed(prefix: Str, stmt: model.Statement) -> model.Statement {
  return stmt when prefix == ""
  var next = stmt
  if let .ModuleStatement(exported, inner) = stmt.kind {
    if !(inner is .EntityImport(_, _)) { next.kind = .ModuleStatement(exported, .Prefixed(prefix, inner)) }
  } else if let .ClassDeclared(declaration) = stmt.kind {
    var changed = declaration
    changed.modifiers = [prefix]
    next.kind = .ClassDeclared(changed)
  } else if stmt.kind == .SideEffectImport {
    next.prefix = prefix
  }
  next
}

## A parsed file with the entry checker diagnostics decided for its statements.
export type ParseOutcome = {parsed: model.Parsed, entry: List[model.Diagnostic], unresolved: List[model.UnresolvedOp] = []}

pure unresolved_type_sites(context: scanner.CursorContext, global_env: environment.Environment) -> List[model.Span] {
  collect {
    for site in context.type_refs {
      continue when site.param
      continue when environment.type_known(global_env, site.name)
      continue when site.name in context.declared_types or site.name in context.type_params or site.name in context.active_type_params
      yield site.span
    }
  }
}

pure unresolved_check_covered(spans: List[model.Span], code: Str, start: Int, text: Str) -> Bool {
  for span in spans {
    return true when code == "TS1064" and span.start == start
    if code == "TS1099" and span.end <= start {
      var only_space = true
      var at = span.end
      while at < start {
        let byte = text.byte_at(at) ?? -1
        if byte != 32 and byte != 9 { only_space = false; break }
        at += 1
      }
      return true when only_space
    }
  }
  false
}

pure parse_outcome(source: model.Source, checking: Bool, known: Map[model.Folded], entry_checks: Bool, global_env: environment.Environment = environment.empty(), templates: List[model.AmbientTemplateSite] = [], aliases: List[model.AmbientAliasSite] = [], values: Map[model.SignatureType] = {}, module_checks = false) -> ParseOutcome {
  let assumed = parse_as(source, false, checking, known, entry_checks, global_env, templates, aliases, values, module_checks)
  return assumed when "await" not in source.text or (assumed.parsed.diagnostics.is_empty() and assumed.parsed.checks.is_empty() and !assumed.parsed.module_await) or is_module(source, assumed.parsed.statements)
  let script = parse_as(source, true, checking, known, entry_checks, global_env, templates, aliases, values, module_checks)
  let both_failed = (!script.parsed.diagnostics.is_empty() or !script.parsed.checks.is_empty()) and (!assumed.parsed.diagnostics.is_empty() or !assumed.parsed.checks.is_empty())
  if is_module(source, script.parsed.statements) or (both_failed and module_text(source)) { assumed } else { script }
}

## Parse complete statements atomically. Imports share their statement span. Whether await is a keyword at the top level depends on the file being a module, so a file that turns out to be a script is parsed again as one.
export pure parse(source: model.Source, checking = false, known: Map[model.Folded] = {}) -> model.Parsed {
  parse_outcome(source, checking, known, false).parsed
}

## Parse an entry module and return the semantic diagnostics decided by the entry checker alongside it.
export pure parse_checked(source: model.Source, known: Map[model.Folded] = {}, global_env: environment.Environment = environment.empty(), templates: List[model.AmbientTemplateSite] = [], aliases: List[model.AmbientAliasSite] = []) -> ParseOutcome {
  parse_outcome(source, true, known, true, global_env, templates, aliases)
}

## Parse a linked module with site recording and the module semantic checks, taking the values its imports and module declare.
export pure parse_module_checked(source: model.Source, global_env: environment.Environment = environment.empty(), templates: List[model.AmbientTemplateSite] = [], aliases: List[model.AmbientAliasSite] = [], values: Map[model.SignatureType] = {}) -> ParseOutcome {
  parse_outcome(source, true, {}, true, global_env, templates, aliases, values, true)
}

pure module_text(source: model.Source) -> Bool {
  is_module(source, []) or "export" in source.text or "import" in source.text
}

pure is_module(source: model.Source, statements: List[model.Statement]) -> Bool {
  source.name.ends_with(".mts") or "import.meta" in source.text or model.has_module_syntax(source.text, statements)
}

pure binary_diagnostic(source: model.Source) -> model.Diagnostic? {
  return null when (source.text.find("\u{fffd}") ?? -1) < 0
  var s = scanner.first(source)
  while true {
    for d in s.diagnostics {
      if d.code == "TS1490" { return model.Diagnostic(category: .Syntax, code: "TS1490", message: "File appears to be binary.", file: source.id, span: model.Span(start: 0, end: 0)) }
    }
    break when s.kind == .End or s.text == "/"
    s = scanner.scan(s)
  }
  null
}

pure overload_implementation_like(kind: model.Kind) -> Bool {
  return true when kind is .Overload(_) or kind is .Implementation(_) or kind is .ExportProcedure(_)
  if let .ModuleStatement(_, inner) = kind { return inner is .LocalFunction(_) or inner is .OverloadSignature(_) }
  false
}

pure overload_implementation(kind: model.Kind) -> Bool {
  return true when kind is .Implementation(_) or kind is .ExportProcedure(_)
  if let .ModuleStatement(_, inner) = kind { return inner is .LocalFunction(_) }
  false
}

pure function_declaration_name(stmt: model.Statement, source: model.Source) -> model.Span {
  let piece = source.text.byte_slice(stmt.span.start, stmt.span.end - stmt.span.start)
  var offset = (piece.find("function") ?? 0) + 8
  while offset < piece.byte_len() and (piece.byte_at(offset) ?? -1) in [32, 42] { offset += 1 }
  let at = stmt.span.start + offset
  model.Span(start: at, end: at + stmt.name.byte_len())
}

pure parse_as(source: model.Source, script: Bool, checking = false, known: Map[model.Folded] = {}, entry_checks = false, global_env: environment.Environment = environment.empty(), templates: List[model.AmbientTemplateSite] = [], aliases: List[model.AmbientAliasSite] = [], values: Map[model.SignatureType] = {}, module_checks = false) -> ParseOutcome {
  if let binary = binary_diagnostic(source) { return ParseOutcome(parsed: model.Parsed(source:, statements: [], diagnostics: [binary]), entry: []) }
  var statements: List[model.Statement] = []
  var s = self_references(scanner.first(source))
  if model.declaration_file(source.name) { s.context.ambient_depth = 1 }
  if entry_checks and checking and !model.declaration_file(source.name) { s.context.record_sites = true }
  if module_checks and checking and !model.declaration_file(source.name) {
    s.context.record_sites = true
    s.context.module_checks = true
  }
  s.context.global_types = global_env.types
  if !known.is_empty() {
    s.context.known = {name: value for {key: name, value} in known}
  }
  s.context.script = script
  var general_at = -1
  var fallback: List[model.Diagnostic] = []
  var pending = ""
  while true {
    var origin = s
    while s.kind != .End and s.diagnostics.is_empty() {
      origin = s
      if s.kind == .Punctuation and s.text in ["<", "=", ">", "|"] and merge_marker(s) {
        s = skip_merge_marker(fail_span(s, s.start, s.start + 7, "TS1185", "Merge conflict marker encountered."))
        continue
      }
      if s.kind == .Word and s.text == "accessor" and !scanner.scan(s).newline and accessor_declaration_follows(scanner.scan(s)) {
        let marker = s
        pending = "accessor"
        s = postpone(scanner.scan(s), marker.start, marker.end, "TS1275", "'accessor' modifier can only appear on a property declaration.")
        continue
      }
      if let after = module_element_modifier(s) {
        pending = if s.text == "static" { "static" } else { "" }
        s = after
        continue
      }
      if let after = async_declaration_modifier(s) {
        pending = "async"
        s = after
        continue
      }
      let start = s.start
      let declaring = if s.text == "export" { scanner.scan(s) } else { s }
      if start == general_at or (declaring.text in ["const", "let", "function"] and declared_name(declaring) == "await") {
        let general = module_statement(s)
        s = general.cursor
        break unless s.diagnostics.is_empty()
        for item in general.statements {
          if let .ModuleStatement(_, .EntityImport(_, path)) = item.kind {
            if import_type_alias(statements, path) {
              if let span = item.name_span { s = postpone(s, span.start, span.end, "TS1380", "An import alias cannot reference a declaration that was imported using 'import type'.") }
            }
          }
          statements += [prefixed(pending, item)]
          s = remember_values(s, item)
        }
        pending = ""
        continue
      }
      var kind = model.Identity
      var name = s.text
      var bindings: List[Specifier] = []
      var annotation = ""
      var value = ""
      var specifier = ""
      var attributes = ""
      var single_quoted = false
      var trailing = false
      var star_name = model.Span(start: 0, end: 0)
      var terminator = ";"
      var decorated = decorator_list(s, 0)
      let leading_decorators = decorated.decorators
      var decorated_default = false
      var export_decorators: List[model.ValueExpression] = []
      var default_after_decorators = false
      s = decorated.cursor
      var modified = !decorated.decorators.is_empty()
      if s.kind == .Word and s.text in ["declare", "static", "public", "private", "protected"] and !scanner.scan(s).newline and scanner.scan(s).text == "export" and scanner.scan(scanner.scan(s)).text == "as" and scanner.scan(scanner.scan(scanner.scan(s))).text == "namespace" {
        modified = true
        s = expect(s, s.text)
      }
      var exporting = s.text == "export"
      var export_modifier = false
      var extra_exports = 0
      var phase = ""
      if exporting { s = expect(s, "export") }
      if let group = declaration_modifier_run(s) {
        if let fault = modifier_run_fault(group) {
          var declared_ambient = false
          var abstract_modifier = false
          var last_abstract: scanner.Cursor? = null
          for token in group.modifiers {
            if token.text == "declare" {
              declared_ambient = true
            } else {
              abstract_modifier = true
              last_abstract = token
            }
          }
          if declared_ambient and group.head.text == "class" and fault.code != "TS1242" {
            let declared = class_declaration(group.head, start, exporting, false, 0, abstract: abstract_modifier, ambient: true)
            var ending = expect_token(declared.cursor, "}")
            if ending.context.ambient_recording and declared.name != "" and ending.diagnostics.is_empty() {
              let span = model.Span(start:, end: ending.previous_end)
              let shape = class_shape(declared.declaration)
              if shape != null {
                ending.context.ambient_exports += [model.AmbientExport(name: declared.name, kind: .AmbientShape(shape), span:)]
              } else {
                ending.context.ambient_exports += [model.AmbientExport(name: declared.name, kind: .AmbientUnknown, span:)]
              }
            }
            break unless ending.diagnostics.is_empty()
            let item = model.Statement(kind: .ModuleStatement(exporting, .Erased([declared.name], .Named)), span: model.Span(start:, end: ending.previous_end), name: declared.name, annotation: "", value: "", specifier: "")
            s = postpone_at(ending, 0, fault.start, fault.end, fault.code, fault.message)
            statements += [item]
            s = remember_values(s, item)
            continue
          }
          if declared_ambient {
            let parsed = ambient_declaration(group.head, 0)
            s = parsed.cursor
            break unless s.diagnostics.is_empty()
            var item = model.Statement(kind: .ModuleStatement(exporting, parsed.statements[0]), span: model.Span(start:, end: s.previous_end), name: declared_name(group.head), annotation: "", value: "", specifier: "")
            if let .Erased(names, _) = parsed.statements[0] {
              if !names.is_empty() { item.name = names[0] }
            }
            s = postpone_at(s, 0, fault.start, fault.end, fault.code, fault.message)
            statements += [item]
            s = remember_values(s, item)
            continue
          }
          let marked = if fault.code == "TS1242" { group.head } else { if let last = last_abstract { last } else { group.head } }
          s = postpone_at(marked, 0, fault.start, fault.end, fault.code, fault.message)
        }
      }
      if exporting and s.kind == .Word and s.text == "abstract" and scanner.scan(s).text == "@" {
        s = fail_span(s, start, start + 6, "TS1128", "Declaration or statement expected.")
      }
      if exporting and s.kind == .Word and s.text == "default" and scanner.scan(s).text == "abstract" {
        let at = scanner.scan(scanner.scan(s))
        if at.text == "@" { s = fail_span(s, at.start, at.end, "TS1005", "';' expected.") }
      }
      if exporting and s.kind == .Word and s.text == "export" and scanner.scan(s).text != "=" {
        extra_exports += 1
        let following = scanner.scan(s)
        let after = scanner.scan(following)
        let listed = following.text == "type" and after.text in ["{", "*"]
        s = scanner.scan(if following.text in ["{", "*"] or listed {
          postpone(s, start, start + 6, "TS1193", "An export declaration cannot have modifiers.")
        } else {
          postpone(s, s.start, s.end, "TS1030", "'export' modifier already seen.")
        })
      }
      var modifier_on_import = false
      if exporting and s.kind == .Word and s.text in ["public", "private", "protected", "static"] {
        if let after = module_element_modifier(s) {
          modifier_on_import = true
          s = after
          if import_equals_ahead(s) {
            let parsed = module_statement(s)
            s = parsed.cursor
            break unless s.diagnostics.is_empty()
            let raised = collect {
              for item in parsed.statements {
                var copy = item
                if let .ModuleStatement(_, inner) = item.kind { copy.kind = .ModuleStatement(true, inner) }
                copy.span = model.Span(start:, end: s.previous_end)
                yield copy
              }
            }
            statements += raised
            for item in raised { s = remember_values(s, item) }
            continue
          }
        }
      }
      if exporting and s.text == "import" and !import_equals_ahead(s) and scanner.scan(s).text not in ["(", "."] {
        if !modifier_on_import { s = postpone(s, start, start + 6, "TS1191", "An import declaration cannot have modifiers.") }
        exporting = false
        export_modifier = true
      }
      if !exporting and s.text == "abstract" and scanner.scan(s).text == "interface" and !scanner.scan(s).newline {
        let marked = scanner.scan(postpone(s, s.start, s.end, "TS1242", "'abstract' modifier can only appear on a class, method, or property declaration."))
        s = marked
        continue
      }
      if exporting and s.text == "as" and scanner.scan(s).text == "namespace" {
        let parsed = namespace_export_tail(s)
        s = parsed.cursor
        break unless s.diagnostics.is_empty()
        let span = model.Span(start:, end: s.previous_end)
        if modified { s = postpone(s, start, span.end, "TS1184", "Modifiers cannot appear here.") }
        statements += [model.Statement(kind: .NamespaceExport, span:, name: parsed.name, annotation: "", value: "", specifier: "")]
        continue
      }
      if s.text == "declare" and !scanner.scan(s).newline and scanner.scan(s).text == "export" {
        let keyword = scanner.scan(s)
        let target = scanner.scan(keyword)
        if target.text == "=" or import_equals_ahead(target) {
          s = if target.text == "=" {
            postpone(expect(s, "declare"), start, keyword.start, "TS1120", "An export assignment cannot have modifiers.")
          } else {
            postpone(expect(s, "declare"), keyword.start, keyword.end, "TS1029", "'export' modifier must precede 'declare' modifier.")
          }
          let parsed = module_statement(s)
          s = parsed.cursor
          break unless s.diagnostics.is_empty()
          if import_equals_ahead(target) {
            statements += [model.Statement(kind: .ModuleStatement(true, .Erased([], .Named)), span: model.Span(start: keyword.start, end: s.previous_end), name: "", annotation: "", value: "", specifier: "")]
            continue
          }
          statements += parsed.statements
          for item in parsed.statements { s = remember_values(s, item) }
          continue
        }
        if target.kind == .Word and target.text in ["module", "namespace"] and !target.newline and declaration_ahead(target) {
          s = postpone(expect(s, "declare"), keyword.start, keyword.end, "TS1029", "'export' modifier must precede 'declare' modifier.")
          s = expect(s, "export")
          let parsed = ambient_declaration(s, 0)
          s = parsed.cursor
          break unless s.diagnostics.is_empty()
          statements += [model.Statement(kind: .ModuleStatement(true, .Erased([], .Named)), span: model.Span(start:, end: s.previous_end), name: "", annotation: "", value: "", specifier: "")]
          continue
        }
      }
      let late = if exporting and s.text == "default" and scanner.scan(s).text == "@" { scanner.scan(s) } else { s }
      if exporting and late.text == "@" {
        let written = decorator_list(late, 0)
        let after = written.cursor
        decorated_default = s.text == "default"
        s = after
        export_decorators = written.decorators
        default_after_decorators = s.text == "default"
        if !decorated.decorators.is_empty() { s = postpone(s, late.start, after.previous_end, "TS8038", "Decorators may not appear after 'export' or 'export default' if they also appear before 'export'.") }
        decorated = Decorated(cursor: after, decorators: decorated.decorators + written.decorators, sites: decorated.sites + written.sites, positions: decorated.positions + written.positions)
        if after.text == "default" { s = postpone(s, late.start, after.previous_end, "TS1206", "Decorators are not valid here.") }
        if decorated_default and s.text != "class" and !(s.text == "abstract" and abstract_class_follows(s)) { s = reject(s, false); break }
      }
      if !exporting and s.text == "default" and !decorated.decorators.is_empty() {
        let after = scanner.scan(s)
        if after.text == "class" or (after.text == "abstract" and abstract_class_follows(after)) {
          s = scanner.scan(postpone(s, s.start, s.end, "TS1029", "'export' modifier must precede 'default' modifier."))
          decorated_default = true
        }
      }
      if !decorated.decorators.is_empty() {
        let head = if exporting and s.text == "default" { scanner.scan(s) } else { s }
        if !(head.text == "class" or (head.text == "abstract" and abstract_class_follows(head))) {
          if !exporting and !ambient_source(source.name) and head.text == "using" {
            let after = scanner.scan(s)
            if after.kind == .Word or after.text in ["{", "[", ";"] or after.kind == .End {
              s = postpone(s, start, start + 1, "TS1206", "Decorators are not valid here.")
              let parsed = module_statement(s)
              s = parsed.cursor
              break unless s.diagnostics.is_empty()
              statements += parsed.statements
              for item in parsed.statements { s = remember_values(s, item) }
              continue
            }
            s = fail_token(after, "TS1134", "Variable declaration expected.")
            break
          }
          if ambient_source(source.name) or !(exporting or head.text in ["function", "enum", "interface", "var", "let", "const", "type", "namespace", "module", "import", "export", "async"]) {
            s = if !exporting and !ambient_source(source.name) {
              fail_span(s, decorated.cursor.previous_end, decorated.cursor.previous_end + 1, "TS1146", "Declaration expected.")
            } else { reject(s, false) }
            break
          }
          s = postpone(s, start, start + 1, "TS1206", "Decorators are not valid here.")
          if !exporting and (head.text in ["function", "enum", "var", "let", "const", "namespace", "module"] or (head.text == "import" and import_equals_ahead(s))) {
            let parsed = module_statement(s)
            s = parsed.cursor
            break unless s.diagnostics.is_empty()
            statements += parsed.statements
            for item in parsed.statements { s = remember_values(s, item) }
            continue
          }
        }
      }
      if exporting and s.text == "default" and scanner.scan(s).text == "interface" {
        let named = scanner.scan(scanner.scan(s))
        s = expect(defaulting(s, .TypeDefault, start, model.Span(start: named.start, end: named.end)), "default")
      }
      var declared_ambient = false
      let declared_type = if s.text == "declare" { scanner.scan(s) } else { s }
      if s.text == "declare" and !declared_type.newline and (declared_type.text == "interface" or (declared_type.text == "type" and scanner.scan(declared_type).kind == .Word)) {
        s = expect(s, "declare")
        s.context.ambient_depth += 1
        declared_ambient = true
      }
      let ambient_variable = exporting and ambient_source(source.name) and s.text in ["const", "let", "var"]
      let declare_next = scanner.scan(s)
      if s.text == "declare" and !declare_next.newline and declare_next.text in ["defer", "source"] {
        let after = scanner.scan(declare_next)
        if after.kind == .Word and !after.newline and after.text not in reserved_words {
          s = fail_span(s, s.end, s.end, "TS1146", "Declaration expected.")
          general_at = start
          break
        }
      }
      if (s.text == "declare" and !declare_next.newline and (declaration_ahead(declare_next) or declare_next.text in ["export", "using"] or (declare_next.text == "await" and using_follows(declare_next)) or (declare_next.kind == .Word and declare_next.text == "let" and scanner.scan(declare_next).text == "#"))) or ambient_variable {
        let {start: declare_start, end: declare_end, ..} = s
        if ! ambient_variable {
          s = expect(s, "declare")
          s.context.ambient_depth += 1
          declared_ambient = true
        }
        if s.text in ["const", "let", "var"] {
          var binding = model.Const
          if s.text == "let" { binding = .Let }
          if s.text == "var" { binding = .Var }
          s = expect(s, s.text)
          if s.kind == .Punctuation and s.text == "#" and scanner.scan(s).kind == .Word {
            s = fail_token(s, "TS18029", "Private identifiers are not allowed in variable declarations.")
            break
          }
          name = s.text
          let {start: name_start, end: name_end, ..} = s
          s = name_token(s)
          var ambient_type: model.SignatureType? = null
          if s.text == "=" and binding == .Const and ambient_source(source.name) {
            s = expect(s, "=")
            let initializer = literal_type(s)
            if initializer == null or initializer == .NullLiteral { s = reject(s, false); break }
            kind = .AmbientInitializer(exporting, initializer)
            ambient_type = .LiteralTypeNode(initializer)
            s = scanner.scan(s)
          } else if !ambient_source(source.name) {
            guard s.text == ":" else { s = reject(s, false); break }
            let modeled = annotation_list(expect(s, ":"))
            if binding == .Const and !exporting and modeled.cursor.diagnostics.is_empty() and (modeled.cursor.text == ";" or modeled.cursor.newline or modeled.cursor.kind == .End) {
              kind = .Ambient(model.Variable(binding:, exported: false, targets: modeled.targets))
              ambient_type = narrow_annotation(modeled.targets)
              s = modeled.cursor
              if modeled.targets.len() == 1 and modeled.targets[0].name == "void" and modeled.targets[0].argument == "" { s = note_void_name(s, name) }
              s = note_typed_refs(s, name, modeled.targets)
            } else {
              let mark = s.deferred.len()
              let erased = signature_type(expect(s, ":"), 0)
              kind = .AmbientVariable(binding, exporting, erased.target)
              ambient_type = erased.target
              let bound = unique_binding(erased.cursor, mark, erased.target, binding, name_start, name_end)
              s = if void_annotation(erased.target) { note_void_name(bound, name) } else { bound }
              s = note_typed_name(s, name, erased.target)
            }
          } else {
            s = expect(s, ":")
            let literal = literal_type(s)
            if literal != null {
              kind = .AmbientLiteral(binding, exporting, literal)
              ambient_type = .LiteralTypeNode(literal)
              s = scanner.scan(s)
            } else {
              let mark = s.deferred.len()
              let target = signature_type(s, 0)
              kind = ambient_binding(binding, exporting, target.target)
              ambient_type = target.target
              s = unique_binding(target.cursor, mark, target.target, binding, name_start, name_end)
              s = note_typed_name(s, name, target.target)
            }
          }
          if name != "" and binding == .Const { s = note_immutable(s, name, "const", s.context.scopes, ambient_type) }
          if name != "" and binding in [model.Const, model.Let] {
            s = note_declared_site(s, name, model.Span(start: name_start, end: name_end), if binding == .Const { "const" } else { "let" }, s.context.scopes)
          }
        } else if s.text == "namespace" and ambient_source(source.name) {
          s = expect(s, "namespace")
          name = s.text
          let block = namespace_block(name_token(s))
          kind = .AmbientNamespace(model.Namespace(exported: exporting, body: block.body))
          s = block.cursor
          if name != "" { s = note_immutable(s, name, "namespace", s.context.scopes) }
          if name != "" and name not in s.context.declared_types { s.context.declared_types[name] = true }
          terminator = "}"
        } else if s.text == "class" and ambient_source(source.name) {
          s = expect(s, "class")
          name = s.text
          let generic = parse_type_parameters(name_token(s), variance: true)
          let ambient_class_span = model.Span(start: s.start, end: s.end)
          let body = class_body(generic.cursor)
          kind = .AmbientClass(model.ClassDeclaration(exported: exporting, type_parameters: generic.parameters, base: body.base, members: body.members))
          s = pop_type_params(body.cursor, generic)
          if name != "" { s = note_immutable(s, name, "class", s.context.scopes) }
          if name != "" { s = note_declared_site(s, name, ambient_class_span, "class", s.context.scopes) }
          if name != "" { s = note_type_decl(s, name, ambient_class_span, "class") }
          if name != "" and name not in s.context.declared_types { s.context.declared_types[name] = true }
          terminator = "}"
        } else if s.text == "function" {
          s = expect(s, "function")
          name = s.text
          var function_cursor = s
          function_cursor.context.ambient_depth += 1
          let ambient_scope = s.context.scopes
          let parsed = function_signature(name_token(function_cursor), exporting)
          kind = .Declare(parsed.signature)
          s = parsed.cursor
          s.context.ambient_depth -= 1
          if name != "" { s = note_immutable(s, name, "function", ambient_scope) }
          if name != "" { s = note_signature_function(s, name, parsed.signature) }
          if name != "" { s.context.callables += [scanner.ScopedBinding(name:, scopes: s.context.scopes)] }
          if name != "" and parsed.signature.parameters.is_empty() and name not in s.context.zero_functions { s.context.zero_functions += [name] }
        } else if (s.text == "using" or s.text == "await") and using_follows(s) {
          let declared = variable_statement(s, 0)
          s = declared.cursor
          var awaited = false
          if let [.Declaration(binding, _)] = declared.statements { awaited = binding == .AwaitUsing }
          let bound: List[Str] = collect {
            if let [.Declaration(_, targets)] = declared.statements {
              for target in targets {
                if let .NamePattern(named) = target.target { yield model.plain_name(named) }
              }
            }
          }
          let noun = if awaited { "an 'await using'" } else { "a 'using'" }
          let code = if awaited { "TS1495" } else { "TS1491" }
          s = postpone(s, declare_start, declare_end, code, f"'declare' modifier cannot appear on {noun} declaration.")
          kind = .ModuleStatement(false, .Erased(bound, .Named))
          if !bound.is_empty() { name = bound[0] }
        } else if s.text == "export" {
          let keyword = s
          s = expect(postpone(s, keyword.start, keyword.end, "TS1029", "'export' modifier must precede 'declare' modifier."), "export")
          let parsed = ambient_declaration(s, 0)
          s = parsed.cursor
          guard s.diagnostics.is_empty() else { break }
          for item in parsed.statements {
            let wrapped = model.Statement(kind: .ModuleStatement(true, item), span: model.Span(start:, end: s.previous_end), name: "", annotation: "", value: "", specifier: "")
            statements += [wrapped]
            s = remember_values(s, wrapped)
          }
          s.context.ambient_depth -= 1
          declared_ambient = false
          continue
        } else {
          s = reject(s, false)
        }
      } else if exporting and s.text == "=" and ambient_source(source.name) {
        let assigned = expression(expect(s, "="), depth: 0)
        name = constants.dotted(assigned.value)
        kind = .ExportEquals
        s = assigned.cursor
      } else if s.text == "import" and ambient_source(source.name) and is_import_alias(s) {
        s = expect(s, "import")
        name = s.text
        s = expect(name_token(s), "=")
        var path = [s.text]
        s = name_token(s)
        while s.text == "." and s.diagnostics.is_empty() {
          s = expect(s, ".")
          path += [s.text]
          s = name_token(s)
        }
        kind = .ImportEquals(model.ImportAlias(exported: exporting, path:))
      } else if s.text == "type" and scanner.scan(s).kind == .Word and !scanner.scan(s).newline {
        let alias = type_alias(s, exporting)
        name = alias.name
        kind = .TypeAlias(alias.declaration)
        s = alias.cursor
      } else if s.text == "let" and !ambient_source(source.name) {
        s = expect(s, "let")
        name = s.text
        let name_span = model.Span(start: s.start, end: s.end)
        let escaped = s.end - s.start != name.byte_len()
        s = name_token(s)
        var target: model.SignatureType? = null
        if s.text == ":" {
          let annotation_type = signature_type(expect(s, ":"), 0)
          target = annotation_type.target
          s = annotation_type.cursor
        }
        s = expect(s, "=")
        if s.text == "(" {
          if name in ["eval", "arguments"] { s = reject(s, false); break }
          let arrow = arrow_initializer(s, exporting, target)
          kind = .ArrowLet(arrow.declaration)
          s = arrow.cursor
        } else if !exporting or target != null {
          s = reject(s, false)
        } else if s.text == "new" {
          if escaped or name in ["arguments", "eval"] { s = reject(s, false); break }
          s = expect(s, "new")
          if s.kind != .Word or !identifier(s.text) or s.end - s.start != s.text.byte_len() { s = reject(s, false); break }
          # A `new` expression names a constructor value, not a type application, so its head path is not a type reference site; its type arguments still are.
          let constructor = primary_type(s, 0, head_site: false)
          if let .NamedType(path, arguments) = constructor.target {
            kind = .ExportConstruction(path, arguments)
            s = expect(expect(constructor.cursor, "("), ")")
          } else {
            s = reject(s, false)
          }
        } else {
          guard let number = decimal(s) else { s = reject(s, false); break }
          kind = .ExportLet(number)
          s = scanner.scan(s)
        }
        if name != "" and s.diagnostics.is_empty() {
          s = note_binding(s, name)
          s = note_declared_site(s, name, name_span, "let", s.context.scopes)
        }
      } else if exporting and s.text == "const" {
        s = expect(s, "const")
        name = s.text
        let escaped = s.end - s.start != name.byte_len()
        let binding = model.Span(start: s.start, end: s.end)
        s = name_token(s)
        if s.text == ":" {
          s = expect(s, ":")
          annotation = s.text
          if annotation not in ["number", "string"] { s = reject(s, false) }
          s = expect(s, annotation)
        }
        s = expect(s, "=")
        if s.kind == .Word and s.diagnostics.is_empty() {
          if annotation != "" or escaped or name in ["eval", "arguments"] or ambient_source(source.name) or s.end - s.start != s.text.byte_len() {
            s = reject(s, false)
          }
          var path = [s.text]
          s = name_token(s)
          while s.text == "." and s.diagnostics.is_empty() {
            s = expect(s, ".")
            if s.kind != .Word or s.end - s.start != s.text.byte_len() {
              s = reject(s, false)
              break
            }
            path += [s.text]
            s = scanner.scan(s)
          }
          if path.len() < 2 { s = reject(s, false) }
          s = expect(s, "(")
          let literals = collect {
            while s.text != ")" and s.diagnostics.is_empty() {
              if s.kind != .Quoted or "\n" in s.text or "\r" in s.text {
                s = reject(s, false)
                break
              }
              yield s.text
              s = scanner.scan(s)
              break when s.text != ","
              s = expect(s, ",")
            }
          }
          s = expect(s, ")")
          kind = .ExportMemberCall(path, literals)
        } else if s.kind == .Quoted and annotation != "" {
          kind = .ExportString(binding)
          value = s.text
          s = scanner.scan(s)
        } else {
          value = s.text
          kind = .ExportInteger(binding)
          if s.kind != .Integer or rx"^0[0-9]".matches(value) {
            s = reject(s, false)
          } else if s.diagnostics.is_empty() {
            s = scanner.scan(s)
          }
        }
        if name != "" and s.diagnostics.is_empty() {
          let annotated: model.SignatureType? = if annotation != "" { .NamedType([annotation], []) } else { null }
          let initializer: model.ValueExpression? = if kind is .ExportString(_) {
            .Scalar(.StringLiteral(value))
          } else if kind is .ExportInteger(_) {
            .Scalar(.NumberLiteral(value))
          } else {
            null
          }
          s = note_immutable(s, name, "const", s.context.scopes, annotated, initializer)
          s = note_declared_site(s, name, binding, "const", s.context.scopes)
        }
      } else if s.text == "interface" and scanner.scan(s).kind == .Word and identifier(scanner.scan(s).text) and !scanner.scan(s).newline {
        s = expect(s, "interface")
        if s.kind != .Word { s = fail_token(s, "TS1438", "Interface must be given a name."); break }
        name = s.text
        let interface_span = model.Span(start: s.start, end: s.end)
        s = type_name(s, "TS2427", "Interface")
        if name != "" and name not in s.context.declared_types { s.context.declared_types[name] = true }
        s = note_type_decl(s, name, interface_span, "interface")
        if s.text == "<" and ambient_source(source.name) {
          var variance = model.Unspecified
          s = expect(s, "<")
          if s.text == "in" {
            variance = .In
            s = expect(s, "in")
          }
          if s.text == "out" and scanner.scan(s).kind == .Word {
            variance = if variance == .In { model.InOut } else { model.Out }
            s = expect(s, "out")
          }
          annotation = s.text
          s = expect(name_token(s), ">")
          let parsed = generic_interface(s, exporting, variance, name, annotation)
          kind = parsed.kind
          s = parsed.cursor
        } else if s.text == "<" {
          let header = parse_type_parameters(s, variance: true, constant: false, declaration: true)
          let parameters = header.parameters
          let simple = parameters.len() == 1 and parameters[0].constraint == null and parameters[0].fallback == null and parameters[0].modifiers.is_empty() and header.cursor.text != "extends"
          if simple { annotation = parameters[0].name }
          let parsed = if simple {
            with_fallback(source_interface(header.cursor, exporting, name, annotation), header, exporting)
          } else {
            interface_template(header, exporting)
          }
          kind = parsed.kind
          s = pop_type_params(parsed.cursor, header)
        } else if ambient_source(source.name) {
          let parsed = with_fallback(ambient_interface(s, exporting), TypeParameters(cursor: s, parameters: []), exporting)
          kind = parsed.kind
          s = parsed.cursor
        } else {
          let parsed = with_fallback(source_interface(s, exporting, name, annotation), TypeParameters(cursor: s, parameters: []), exporting)
          kind = parsed.kind
          s = parsed.cursor
        }

        terminator = "}"
      } else if !ambient_source(source.name) and (s.text == "class" or (s.text == "abstract" and abstract_class_follows(s)) or (exporting and s.text == "default" and (scanner.scan(s).text == "class" or (scanner.scan(s).text == "abstract" and abstract_class_follows(scanner.scan(s)))))) {
        let default_export = decorated_default or s.text == "default"
        if default_export {
          let word = if decorated_default { s } else { scanner.scan(s) }
          let named = scanner.scan(if word.text == "abstract" { scanner.scan(word) } else { word })
          s = defaulting(s, .ClassDefault, start, if named.text in ["{", "extends", "implements", "<"] { model.Span(start:, end: word.end) } else { model.Span(start: named.start, end: named.end) })
          if !decorated_default { s = expect(s, "default") }
        }
        let outer = s.context.async_context
        let abstract = s.text == "abstract"
        if abstract { s = scanner.scan(s) }
        var inside = s
        inside.context.async_context = top_level_await(s)
        let parsed = class_declaration(inside, start, exporting, default_export, 0, abstract:)
        var declaration = parsed.declaration
        declaration.decorators = leading_decorators
        declaration.export_decorators = export_decorators
        declaration.default_after_decorators = default_after_decorators
        let marked = note_class_decorators(parsed.cursor, decorated, parsed.name, parsed.declaration.elements)
        let named = generated_class_name(marked, parsed.name, declaration, default_export and exporting)
        name = named.name
        kind = .ClassDeclared(declaration)
        s = named.cursor
        s.context.async_context = outer
        terminator = "}"
      } else if exporting and s.text not in ["{", "*", "type"] {
        let default_export = s.text == "default"
        if default_export {
          let named = scanner.scan(scanner.scan(s))
          s = expect(defaulting(s, .FunctionDefault, start, model.Span(start: named.start, end: named.end)), "default")
        }
        if !default_export and s.text not in ["function", "="] and !(s.text == "async" and async_function_follows(s)) {
          s = fail_span(s, start, start + 6, "TS1128", "Declaration or statement expected.")
          break
        }
        s = expect(s, "function")
        name = s.text
        let name_span = model.Span(start: s.start, end: s.end)
        s = name_token(s)
        if name != "" { s = note_binding(s, name) }
        let generic_candidate = !default_export and s.text == "<" and name not in ["eval", "arguments"] and !ambient_source(source.name)
        var candidate = LegacyFunction(cursor: s, kind: .Identity, annotation: "", value: "")
        if generic_candidate { candidate = legacy_function(s) }
        let generic_failed = generic_candidate and !candidate.cursor.diagnostics.is_empty()
        if default_export or s.text == "(" or generic_failed {
          if name in ["eval", "arguments"] or ambient_source(source.name) { s = reject(s, false); break }
          let generic = parse_type_parameters(s)
          let {cursor: {context: {scopes: outer_scopes, function_scope: outer_function_scope, ..}, ..}, ..} = generic
          let scope_chain = [@outer_scopes, generic.cursor.context.next_scope]
          let scoped = {...generic.cursor, context: {...generic.cursor.context, scopes: scope_chain, next_scope: generic.cursor.context.next_scope + 1, function_scope: scope_chain}}
          var inputs = parameter_list(scoped, 0)
          for input in inputs.parameters {
            if input.kind != .ThisParameter {
              inputs.cursor = note_binding(inputs.cursor, input.name)
              if inputs.cursor.context.record_sites { inputs.cursor = note_parameter_name(inputs.cursor, input.name, input.target) }
            }
          }
          var seen = []
          for input in inputs.parameters {
            if input.name in ["eval", "arguments"] or input.name in seen or (!default_export and !generic_failed and input.kind != .RequiredParameter) {
              s = reject(s, false)
              break
            }
            seen += [input.name]
          }
          break unless s.diagnostics.is_empty()
          s = inputs.cursor
          var result: model.SignatureType? = null
          var annotation_start = 0
          var annotation_end = 0
          if s.text == ":" {
            let colon = expect(s, ":")
            annotation_start = colon.start
            let parsed = return_type(colon)
            result = parsed.target
            annotation_end = parsed.cursor.previous_end
            s = parsed.cursor
          }
          let {context: {return_annotation: outer_return_annotation, return_generator: outer_return_generator, return_owner: outer_return_owner, ..}, ..} = s
          s.context.return_annotation = result
          s.context.return_generator = false
          if s.text != "{" {
            if result == null and default_export {
              s = implicit_result(s, name_span.start, name_span.end)
              kind = .Overload(model.Signature(exported: true, type_parameters: generic.parameters, parameters: inputs.parameters, result: .NamedType(["any"], []), default_export:))
              s = note_overload_decl(s, name, name_span, generic.parameters, inputs.parameters, .NamedType(["any"], []))
            } else {
              guard let target = result else { s = reject(s, false); break }
              kind = .Overload(model.Signature(exported: true, type_parameters: generic.parameters, parameters: inputs.parameters, result: target, default_export:))
              s = note_overload_decl(s, name, name_span, generic.parameters, inputs.parameters, target)
            }
            if s.diagnostics.is_empty() and s.text not in [";", "}"] and s.kind != .End and !s.newline { s = fail_token(s, "TS1144", "'{' or ';' expected.") }
          } else {
            terminator = "}"
            let first = expect(s, "{")
            let setter = if default_export { null } else { setter_operation(first) }
            let procedure_applies = !default_export and inputs.parameters.is_empty() and result == null
            let procedure = if procedure_applies and setter == null { procedure_body(first, 0) } else { Body(first, []) }
            if let operation = setter {
              var parameter: model.Parameter? = null
              if !inputs.parameters.is_empty() {
                let input = inputs.parameters[0]
                if inputs.parameters.len() != 1 or input.target != .NamedType(["number"], []) { s = reject(first, false); break }
                parameter = input
              }
              if result != null { s = reject(first, false); break }
              let target = first.text
              if target in ["eval", "arguments"] { s = reject(first, false); break }
              s = scanner.scan(name_token(first))
              guard let number = decimal(s) else { s = reject(s, false); break }
              kind = .ExportSetter(model.Setter(parameter:, target:, operation:, value: number))
              s = scanner.scan(s)
              if s.text == ";" { s = expect(s, ";") }
            } else if procedure.cursor.diagnostics.is_empty() and procedure_applies {
              kind = .ExportProcedure(procedure.statements)
              s = procedure.cursor
            } else {
              var inside = s
              let narrow_body_start = s.start
              inside.context.function_depth += 1
              inside.context.return_owner = narrow_body_start
              let body = function_block(inside, 0)
              kind = .Implementation(model.FunctionImplementation(
                default_export:, type_parameters: generic.parameters, parameters: inputs.parameters, result:, body: suite(body),
              ))
              s = body.cursor
              s = settle_overload_decls(s, name, generic.parameters, inputs.parameters, result)
              s.context.function_depth -= 1
              if s.context.record_sites and result != null and annotation_start > 0 {
                let target = result
                if !throws_first(body.statements) { s.context.function_sites = s.context.function_sites.push(model.FunctionSite(span: model.Span(start: annotation_start, end: annotation_end), body_start: narrow_body_start, result: target)) }
              }
            }
          }
          s = pop_type_params(s, generic)
          s.context.scopes = outer_scopes
          s.context.function_scope = outer_function_scope
          s.context.return_annotation = outer_return_annotation
          s.context.return_generator = outer_return_generator
          s.context.return_owner = outer_return_owner
        } else {
          guard generic_candidate else { s = reject(s, false); break }
          terminator = "}"
          kind = candidate.kind
          annotation = candidate.annotation
          value = candidate.value
          s = candidate.cursor
        }
      } else if exporting or s.text == "import" {
        kind = .Reexport
        if ! exporting {
          let keyword = s
          s = expect(s, "import")
          if s.kind in [scanner.Integer, scanner.Numeric] { s = fail_span(s, keyword.start, keyword.end, "TS1128", "Declaration or statement expected.") }
        }

        if !exporting and import_phase(s) {
          let head = s
          phase = s.text
          s = scanner.scan(s)
          if phase == "source" and s.kind == .Quoted {
            s = postpone(s, head.start, head.end, "TS18111", "A source phase import must specify a local binding.")
          } else if phase == "source" and s.text in ["{", "*"] {
            s = postpone(s, head.start, head.end, "TS18112", "Named and namespace imports are not allowed in a source phase import.")
          } else if phase == "defer" and s.text == "{" {
            s = postpone(s, head.start, head.end, "TS18059", "Named imports are not allowed in a deferred import.")
          } else if phase == "defer" and s.kind == .Word {
            s = postpone(s, head.start, head.end, "TS18058", "Default imports are not allowed in a deferred import.")
          }
        }
        let type_mark = s
        let erased = phase == "" and s.text == "type" and (exporting or import_type_modifier(s))
        var default_binding = false
        if erased { s = expect(s, "type") }
        if !exporting and !erased and s.kind == .Word and s.text in import_reserved_words {
          s = fail_token(s, "TS1109", "Expression expected.")
        } else if ! exporting and ! erased and s.kind == .Quoted {
          kind = .SideEffectImport
          name = ""
        } else if exporting and s.text == "*" {
          kind = .ExportAll
          if erased { kind = .TypeOnly(.StarExport) }
          name = ""
          s = expect(s, "*")
          if s.text == "as" {
            s = expect(s, "as")
            name = s.text
            star_name = model.Span(start: s.start, end: s.end)
            s = string_export_name(s)
          }
        } else {
          var more = true
          if !exporting { s.context.async_context = top_level_await(s) }
          if !exporting and s.text != "{" and s.text != "*" {
            let local = s.text
            let local_site = model.Span(start: s.start, end: s.end)
            s = name_token(s)
            default_binding = true
            bindings += [Specifier(name: local, original: "default", kind: if erased { .TypeOnly(.NamedImport) } else { .DefaultImport }, named: local_site)]
            if s.text == "," { s = expect(s, ",") } else { more = false }
          }
          if erased and default_binding and more and (s.text == "*" or s.text == "{") {
            s = postpone(s, type_mark.start, type_mark.end, "TS1363", "A type-only import can specify a default import or named bindings, but not both.")
          }
          if more and !exporting and s.text == "*" {
            s = expect(s, "*")
            if s.kind == .Word and s.text != "as" and s.diagnostics.is_empty() {
              s = fail_token(s, "TS1005", "'as' expected.")
            } else {
              s = expect(s, "as")
            }
            let local = s.text
            s = name_token(s)
            bindings += [Specifier(name: local, original: "*", kind: if erased { .TypeOnly(.NamedImport) } else { .NamespaceImport })]
            more = false
          }
          if more { s = expect_token(s, "{") }
          let empty = more and s.text == "}"
          if empty and exporting and !erased and scanner.scan(s).text != "from" { kind = .ModuleMarker }
          if empty and kind != .ModuleMarker and bindings.is_empty() { kind = .TypeOnly(if exporting { model.NamedExport } else { model.NamedImport }) }
          if empty { name = "" }
          var export_truncated = false
          var named: List[Specifier] = []
            while more and !empty and s.diagnostics.is_empty() {
              if exporting and s.kind == .Word and s.text == "from" and scanner.scan(s).kind == .Quoted { export_truncated = true; break }
              var binding_kind = kind
              let modifier = type_modifier(s)
              if modifier {
                if erased { s = postpone(s, s.start, s.end, "TS2207", "The 'type' modifier cannot be used on a named export when 'export type' is used on its export statement.") }
                s = expect(s, "type")
              }
              if erased or modifier {
                binding_kind = .TypeOnly(.NamedImport)
                if exporting { binding_kind = .TypeOnly(.NamedExport) }
              }
              let member = model.Span(start: s.start, end: s.end)
              var local_site = member
              var local = s.text
              var original = ""
              let token = s
              if s.kind == .Quoted and !exporting and scanner.scan(s).text != "as" { s = fail_token(s, "TS1003", "Identifier expected.") }
              s = string_export_name(s)
              if s.text != "as" and !exporting and identifier(local) { s = reserved_use(s, token) }
              if s.text == "as" {
                original = local
                s = expect(s, "as")
                local = s.text
                local_site = model.Span(start: s.start, end: s.end)
                s = if exporting { string_export_name(s) } else if s.kind != .Word or !identifier(s.text) { fail_token(s, "TS1003", "Identifier expected.") } else { name_token(s) }
              } else if !exporting and !identifier(local) {
                s = fail_span(s, token.start, token.end, "TS1003", "Identifier expected.")
              }

              if ! exporting and ! erased and ! modifier {
                binding_kind = .Import(model.ImportSite(member:, local: local_site))
              }
              if exporting and original == "" { original = local }
              named += [Specifier(name: local, original:, kind: binding_kind, named: local_site, at: member.start, member:)]
              break when s.text != "," or ! s.diagnostics.is_empty()
              s = scanner.scan(s)
              break when s.text == "}"
            }
          bindings += named
          trailing = more and trailing_comma(s)
          if more { s = if s.kind == .Word and s.text != "}" and s.diagnostics.is_empty() { fail_token(s, "TS1005", if export_truncated { "'}' expected." } else { "',' expected." }) } else { expect(s, "}") } }
        }
        if !exporting {
          s.context.async_context = await_none
          for item in bindings {
            if item.name in ["eval", "arguments"] { s = reject(s, false) }
          }
        }
        var local_export = false
        if exporting and kind != .ModuleMarker and kind != .ExportAll and s.text != "from" {
          local_export = true
          for item in bindings {
            if (item.original.byte_at(0) ?? 0) in [34, 39] {
              s = postpone(s, item.at, item.at + item.original.byte_len(), "TS1003", "Identifier expected.")
            } else if !identifier(item.original) or item.original in reserved_words {
              s = reject(s, false)
            }
          }
          if s.context.record_sites {
            for item in bindings {
              if item.original != "" and identifier(item.original) and item.at + item.original.byte_len() <= s.source.text.byte_len() {
                s.context.value_refs = s.context.value_refs.push(model.ValueRefSite(span: model.Span(start: item.at, end: item.at + item.original.byte_len()), name: item.original, scopes: s.context.scopes, nested: current_function_scope(s).len() > 1, param: item.original in s.context.active_type_params))
              }
            }
          }
          bindings = [Specifier(name: item.name, original: item.original, kind: if item.kind == .Reexport { model.LocalExport } else { item.kind }, named: item.named, at: item.at, member: item.member) for item in bindings]
        }
        if exporting {
          let defaults = [item for item in bindings if (item.kind == .Reexport or item.kind == .LocalExport) and item.name == "default"]
          if !defaults.is_empty() or (kind == .ExportAll and name == "default") {
            for item in defaults {
              if let named = item.named { s = defaulting(s, .SpecifierDefault, start, named) }
            }
            if defaults.is_empty() { s = defaulting(s, .SpecifierDefault, start, star_name) }
          }
        }
        if kind != .ModuleMarker and !local_export {
          if kind != .SideEffectImport {
            s = if !exporting and default_binding and s.text not in ["from", "="] and s.kind != .Quoted { fail_token(s, "TS1005", "'=' expected.") } else { expect(s, "from") }
          }
          if s.kind == .Quoted and s.diagnostics.is_empty() {
            specifier = s.text.byte_slice(1, s.text.byte_len() - 2)
            single_quoted = s.text.starts_with("'")
            if ("\\" in specifier and specifier.starts_with(".")) or "\"" in specifier { s = reject(s, false) } else { s = scanner.scan(s) }
            if s.diagnostics.is_empty() {
              let clause = import_attributes(s)
              s = clause.cursor
              attributes = clause.text
              if s.diagnostics.is_empty() and clause.resolution.present {
                if erased {
                  if clause.resolution.value != "import" and clause.resolution.value != "require" {
                    s = postpone(s, clause.resolution.span.start, clause.resolution.span.end, "TS1453", "`resolution-mode` should be either `require` or `import`.")
                  }
                } else if clause.resolution.value == "import" or clause.resolution.value == "require" {
                  s = postpone(s, clause.start, s.previous_end, "TS1454", "`resolution-mode` can only be set for type-only imports.")
                }
              }
            }
          } else {
            s = reject(s, false)
          }
        }
      } else if s.text == "const" {
        s = expect(s, "const")
        let site = model.Span(start: s.start, end: s.end)
        name = s.text
        s = name_token(s)
        var targets: List[model.TypeRef] = []
        if s.text == ":" {
          let types = annotation_list(expect(s, ":"))
          targets = types.targets
          s = types.cursor
        }
        s = expect(s, "=")
        if targets.is_empty() and s.kind != .Integer { s = reject(s, false) }
        if s.kind == .Word and s.diagnostics.is_empty() {
          let after = name_token(s)
          if after.text == "(" {
            specifier = s.text
            s = expect(after, "(")
          }
        }

        var argument = model.NumericArgument
        value = s.text
        if s.kind == .Word {
          let {text: root, start: root_start, ..} = s
          s = name_token(s)
          let segments = collect {
            while s.text == "." and s.diagnostics.is_empty() {
              let receiver = model.Span(start: root_start, end: s.previous_end)
              s = expect(s, ".")
              yield model.AccessSegment(s.text, receiver)
              s = name_token(s)
            }
          }

          argument = .Access(root, segments)
          value = [root, @[segment.name for segment in segments]].join(".")
        } else if s.text == "{" {
          s = expect(expect(s, "{"), "}")
          argument = .EmptyObject
          value = "{}"
        } else if s.kind == .Quoted or (s.kind == .Integer and ! rx"^0[0-9]".matches(value)) {
          if s.kind == .Quoted { argument = .QuotedArgument }
          if s.diagnostics.is_empty() { s = scanner.scan(s) }
        } else {
          s = reject(s, specifier != "" and (s.text == ";" or s.kind == .End))
        }

        if specifier != "" { s = expect(s, ")") }
        if s.text == "," { s = reject(s, false) }

        kind = .Constant(model.Call(site:, targets:, argument:))
        if name != "" and s.diagnostics.is_empty() {
          let annotated = narrow_annotation(targets)
          let initializer: model.ValueExpression? = if argument == .QuotedArgument {
            .Scalar(.StringLiteral(value))
          } else if argument == .NumericArgument {
            .Scalar(.NumberLiteral(value))
          } else {
            null
          }
          s = if annotated != null {
            note_immutable(s, name, "const", s.context.scopes, annotated, initializer)
          } else {
            note_immutable(s, name, "const", s.context.scopes, null, initializer)
          }
          s = note_declared_site(s, name, site, "const", s.context.scopes)
        }
      } else if s.text == "print" {
        s = expect(expect(s, "print"), "(")
        if s.kind == .Integer and s.diagnostics.is_empty() {
          guard let number = s.text.parse_int() else {
            s = reject(s, false)
            break
          }
          if s.text != f"{number}" { s = reject(s, false); break }
          kind = .PrintInteger(number)
          s = scanner.scan(s)
        } else {
          kind = .Print
          name = s.text
          s = name_token(s)
        }
        s = expect(s, ")")
      } else if s.kind == .Word and identifier(s.text) and (ambient_source(source.name) or scanner.scan(s).text == "(") {
        let callee = s
        s = name_token(s)
        if s.text == "(" {
          if s.context.record_sites and identifier(callee.text) and callee.text.byte_len() == callee.end - callee.start {
            s.context.value_refs = s.context.value_refs.push(model.ValueRefSite(span: model.Span(start: callee.start, end: callee.end), name: callee.text, scopes: s.context.scopes, nested: current_function_scope(s).len() > 1, param: callee.text in s.context.active_type_params))
          }
          s = expect(s, "(")
          let argument = decimal(s)
          if argument != null {
            if ambient_source(source.name) or name == "eval" { s = reject(s, false); break }
            s = scanner.scan(s)
          }
          kind = .Invoke(argument)
          s = expect(s, ")")
        } else {
          kind = .IdentifierExpression
        }
      } else if !exporting and s.kind == .Word and s.text == "abstract" and abstract_statement_error(s) {
        s = fail_token(s, "TS1434", "Unexpected keyword or identifier.")
      } else if s.kind == .Punctuation and statement_compound_error(s) {
        s = fail_token(s, "TS1128", "Declaration or statement expected.")
      } else if s.text in ["}", ")", ".", ":", ","] or (s.text == "?" and operator_text(s) == "?") {
        s = fail_token(s, "TS1128", "Declaration or statement expected.")
      } else if s.text == "=" {
        let ends_block = s.previous_end > 0 and (s.source.text.byte_at(s.previous_end - 1) ?? -1) == 125 and !statements.is_empty() and block_kind(statements[-1].kind)
        s = if operator_text(s) in ["==", "==="] { fail_token(s, "TS1109", "Expression expected.") } else if ends_block { fail_token(s, "TS2809", "Declaration or statement expected. This '=' follows a block of statements, so if you intended to write a destructuring assignment, you might need to wrap the whole assignment in parentheses.") } else { fail_token(s, "TS1128", "Declaration or statement expected.") }
      } else {
        s = reject(s, false)
      }

      # tsc parses a top-level `await` that is not followed on its line by an operand as the
      # start of its own statement, so the previous statement's missing semicolon is recovered.
      let await_statement = terminator == ";" and s.kind == .Word and s.text == "await" and !s.context.script and !s.newline and !same_line_literal(s) and !variable_declaration_kind(kind)
      let implicit = terminator == ";" and s.text != ";" and (s.kind == .End or s.newline or s.text == "}" or await_statement)
      if implicit and s.newline and s.kind != .End and expression_kind(kind) and (s.text in ["(", "["] or s.kind in [scanner.TemplateHead, scanner.NoSubstitutionTemplate]) {
        s = reject(s, false)
      }
      let span = model.Span(start:, end: if implicit { s.previous_end } else { s.end })
      if ! implicit {
        s = if terminator == ";" {
          if s.text == ";" { expect(s, ";") } else { fail_token(s, "TS1005", "';' expected.") }
        } else {
          expect(s, terminator)
        }
      }
      break unless s.diagnostics.is_empty()
      if bindings.is_empty() {
        let made = prefixed(pending, model.Statement(kind:, span:, name:, annotation:, value:, specifier:, attributes:, single_quoted:, trailing:, phase:, exported: export_modifier, extra_exports:))
        pending = ""
        statements += [made]
        s = remember_values(s, made)
      } else {
        for binding in bindings {
          let name_span: model.Span? = if binding.kind == .DefaultImport { binding.named } else { binding.member }
          let made = model.Statement(kind: binding.kind, span:, name: binding.name, annotation:, value: binding.original, specifier:, attributes:, single_quoted:, trailing:, phase:, name_span:, exported: export_modifier, extra_exports:)
          statements += [made]
          s = remember_values(s, made)
        }
        pending = ""
      }
      if declared_ambient { s.context.ambient_depth -= 1 }
    }

    if !s.diagnostics.is_empty() and origin.start == general_at and !fallback.is_empty() {
      let narrow = fallback[0]
      let general = s.diagnostics[0]
      if narrow.category == .Syntax and general.category == .Unsupported and general.span.start == narrow.span.start { s.diagnostics = fallback }
    }
    break when s.diagnostics.is_empty() or origin.start == general_at or !module_candidate(origin)
    fallback = s.diagnostics
    general_at = origin.start
    s = origin
  }

  if s.diagnostics.is_empty() {
    for index in range(statements.len()) {
      let stmt = statements[index]
      if let .Overload(signature) = stmt.kind {
        let next: model.Statement? = if index + 1 < statements.len() { statements[index + 1] } else { null }
        var follows = false
        if let following = next {
          let same_named = if signature.default_export {
            if let .Overload(other) = following.kind { other.default_export } else if let .Implementation(impl) = following.kind { impl.default_export } else { false }
          } else {
            overload_implementation_like(following.kind)
          }
          follows = following.name == stmt.name and same_named
        }
        continue when follows
        if !signature.default_export {
          if let following = next {
            if following.name != stmt.name and overload_implementation(following.kind) {
              let misnamed = function_declaration_name(following, s.source)
              s = postpone(s, misnamed.start, misnamed.end, "TS2389", f"Function implementation name must be '{stmt.name}'.")
              continue
            }
          }
        }
        let named = function_declaration_name(stmt, s.source)
        s = postpone(s, named.start, named.end, "TS2391", "Function implementation is missing or not immediately following the declaration.")
      }
    }
    if !s.context.defaults.is_empty() { s = settled_defaults(s, statements) }
    if let conflict = scope_conflict(statements) { s = redeclaration_at(s, conflict.span, conflict.name) }
  }
  # One scan of the statements decides module syntax for both the external-module and the
  # script-vs-module question below.
  let module_syntax = model.has_module_syntax(source.text, statements)
  if s.diagnostics.is_empty() {
    let external = ((source.name.ends_with(".mts") or source.name.ends_with(".cts")) and !model.declaration_file(source.name)) or "import.meta" in source.text or module_syntax
    for stmt in statements {
      if stmt.kind == .NamespaceExport {
        if !external {
          s = postpone(s, stmt.span.start, stmt.span.end, "TS1314", "Global module exports may only appear in module files.")
        } else if !model.declaration_file(source.name) {
          s = postpone(s, stmt.span.start, stmt.span.end, "TS1315", "Global module exports may only appear in declaration files.")
        }
      }
    }
  }
  for stmt in statements {
    if stmt.name != "" and (stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport or stmt.kind is .TypeOnly(.NamedImport)) {
      s.context.bindings += [scanner.ScopedBinding(name: stmt.name, scopes: [0])]
    }
    if stmt.name != "" and (stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport) {
      s = note_immutable(s, stmt.name, "import", [0])
    }
    if stmt.name != "" and (stmt.kind is .Import(_) or stmt.kind == .DefaultImport or stmt.kind == .NamespaceImport or stmt.kind is .TypeOnly(.NamedImport)) {
      if stmt.name not in s.context.declared_types { s.context.declared_types[stmt.name] = true }
    }
  }
  s = resolve_named_key_deferred(s)
  s = resolve_class_decorators(s)
  s = resolve_member_decorators(s, statements)
  s = resolve_awaited_cycles(s, statements)
  s = resolve_await_receivers(s)
  s = resolve_typeof_satisfies(s)
  s = resolve_decorator_shapes(s, statements)
  s = resolve_yield_star_thenables(s, statements)
  s = resolve_satisfies_bindings(s, statements)
  var diagnostics = s.diagnostics
  var checks: List[model.Diagnostic] = []
  let elsewhere = if source.name.ends_with(".mts") or "import.meta" in source.text or module_syntax { in_script } else { in_module }
  s.deferred = [item for item in s.deferred if !item.code.starts_with(elsewhere)]
  if diagnostics.is_empty() and !s.deferred.is_empty() and !model.declaration_file(source.name) {
    let promised = promise_aliases(statements)
    if !promised.is_empty() {
      s.deferred = [item for item in s.deferred if item.code != "TS1064" or !alias_head_is_promise(source.text, item.span.start, promised)]
    }
  }
  if diagnostics.is_empty() and !s.deferred.is_empty() {
    let allowed = any_aliases(statements)
    if !allowed.is_empty() {
      s.deferred = [item for item in s.deferred if item.code != "TS1196" or !annotation_alias(source.text, item.span.start, item.span.end, allowed)]
    }
  }
  if diagnostics.is_empty() and entry_checks and checking and !model.declaration_file(source.name) and !s.context.type_refs.is_empty() {
    let unresolved = unresolved_type_sites(s.context, global_env)
    if !unresolved.is_empty() {
      s.deferred = [item for item in s.deferred if item.code not in ["TS1064", "TS1099"] or !unresolved_check_covered(unresolved, item.code, item.span.start, source.text)]
    }
  }
  if diagnostics.is_empty() and !s.deferred.is_empty() and !model.declaration_file(source.name) {
    if checking {
      let grammar = [item for item in s.deferred if grammar_check_code(item.code)]
      if !grammar.is_empty() { s.deferred = grammar }
    }
    var earliest = s.deferred[0]
    for item in s.deferred { if item.span.start < earliest.span.start { earliest = item } }
    if earliest.code == "TS1215" and !model.has_module_syntax(source.text, statements) {
      earliest.code = "TS1100"
      earliest.message = f"Invalid use of '{source.text.byte_slice(earliest.span.start, earliest.span.end - earliest.span.start)}' in strict mode."
    }
    earliest.code = earliest.code.split(":")[-1]
    if checking {
      checks = [earliest]
      var private_due = [item for item in s.deferred if item.code == "TS18024"]
      while !private_due.is_empty() {
        var first = private_due[0]
        var index = 0
        var at = 0
        for item in private_due {
          if item.span.start < first.span.start { first = item; index = at }
          at += 1
        }
        private_due = [@private_due[0..index], @private_due[index + 1..private_due.len()]]
        if first.span.start != earliest.span.start or first.code != earliest.code { checks += [first] }
      }
    } else {
      diagnostics = [earliest]
    }
  }
  if !diagnostics.is_empty() and !model.declaration_file(source.name) {
    let released = [item for item in s.deferred if item.code == "TS1477" and item.span.start < diagnostics[0].span.start]
    if !released.is_empty() {
      var earliest = released[0]
      for item in released { if item.span.start < earliest.span.start { earliest = item } }
      diagnostics = [earliest]
    }
  }
  if !diagnostics.is_empty() { statements = [] }
  if s.context.record_sites or model.declaration_file(source.name) {
    for stmt in statements {
      continue when stmt.name == ""
      if let .TypeAlias(alias) = stmt.kind {
        s.context.ambient_aliases = s.context.ambient_aliases.push(model.AmbientAliasSite(path: [], name: stmt.name, alias:))
        continue
      }
      if let template = kind_template(stmt.kind) {
        s.context.ambient_templates = s.context.ambient_templates.push(model.AmbientTemplateSite(path: [], name: stmt.name, template:))
      }
    }
  }
  let parsed = model.Parsed(source:, statements:, diagnostics:, template_breaks: s.context.template_breaks, module_await: s.context.module_await, withheld: if model.declaration_file(source.name) { s.deferred } else { [] }, checks:, import_types: s.context.import_types, directives: s.directives, calls: s.context.calls, body_calls: s.context.body_calls, ambient_modules: s.context.ambient_modules, ambient_functions: s.context.ambient_functions, ambient_templates: s.context.ambient_templates, ambient_aliases: s.context.ambient_aliases)
  var entry_diags: List[model.Diagnostic] = []
  var entry_unresolved: List[model.UnresolvedOp] = []
  if entry_checks and checking and diagnostics.is_empty() and !model.declaration_file(source.name) {
    let audited = entry.audit(source, s.context, global_env, statements, templates, aliases, values)
    entry_diags = audited.diagnostics
    entry_unresolved = audited.unresolved
  }
  ParseOutcome(parsed:, entry: entry_diags, unresolved: entry_unresolved)
}
