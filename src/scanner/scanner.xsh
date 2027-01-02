##! Contextual UTF-8 scanner for the declaration and call subset.
use src.core.model
use src.scanner.unicode

const escapes: Map[Str] = {
  b: "\u{8}", t: "\t", n: "\n", v: "\u{b}", f: "\u{c}", r: "\r", "0": "\u{0}",
}

const keywords = [
  "abstract", "accessor", "any", "as", "assert", "asserts", "async", "await", "bigint", "boolean", "break", "case", "catch", "class", "const", "constructor", "continue", "debugger", "declare", "default",
  "defer", "delete", "do", "else", "enum", "export", "extends", "false", "finally", "for", "from", "function", "get", "global", "if", "implements", "import", "in", "infer", "instanceof", "interface",
  "intrinsic", "is", "keyof", "let", "module", "namespace", "never", "new", "null", "number", "object", "of", "out", "override", "package", "private", "protected", "public", "readonly", "require", "return",
  "satisfies", "set", "static", "string", "super", "switch", "symbol", "this", "throw", "true", "try", "type", "typeof", "undefined", "unique", "unknown", "using", "var", "void", "while", "with", "yield",
]

## Integer is the parser's plain decimal subset. Numeric preserves all other raw spellings.
export enum Kind { Word, Integer, Numeric, Quoted, TemplateHead, TemplateMiddle, TemplateTail, NoSubstitutionTemplate, Punctuation, End }
const kind_word: Kind = .Word
const kind_integer: Kind = .Integer
const kind_numeric: Kind = .Numeric
const kind_quoted: Kind = .Quoted
const kind_template_head: Kind = .TemplateHead
const kind_template_middle: Kind = .TemplateMiddle
const kind_template_tail: Kind = .TemplateTail
const kind_no_substitution: Kind = .NoSubstitutionTemplate
const kind_punct: Kind = .Punctuation
const kind_end: Kind = .End

# Single-byte punctuation spellings by ASCII byte, so a punctuation token reuses a constant text
# instead of carving a slice of the source for every token.
const punct_texts = [
  "\u{0}", "\u{1}", "\u{2}", "\u{3}", "\u{4}", "\u{5}", "\u{6}", "\u{7}", "\u{8}", "\u{9}", "\u{a}", "\u{b}", "\u{c}", "\u{d}", "\u{e}", "\u{f}", "\u{10}", "\u{11}", "\u{12}", "\u{13}", "\u{14}", "\u{15}", "\u{16}", "\u{17}", "\u{18}", "\u{19}", "\u{1a}", "\u{1b}", "\u{1c}", "\u{1d}", "\u{1e}", "\u{1f}", " ", "!", "\"", "#", "$", "%", "&", "'", "(", ")", "*", "+", ",", "-", ".", "/", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", ":", ";", "<", "=", ">", "?", "@", "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z", "[", "\\", "]", "^", "_", "`", "a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "y", "z", "{", "|", "}", "~", "\u{7f}"
]

# The spelling of a punctuation token at [start, end) whose lead byte is lead: a shared constant
# for single ASCII bytes and the two compound assignments, else a slice of the source.
pure punct_text(text: Str, lead: Int, start: Int, end: Int) -> Str {
  let width = end - start
  return punct_texts[lead] when width == 1 and lead >= 0 and lead < 128
  return "+=" when width == 2 and lead == 43
  return "-=" when width == 2 and lead == 45
  text.byte_slice(start, end - start)
}

## What gives a module its default export: a declaration, an assigned name or value, or an export specifier.
export enum DefaultForm { TypeDefault, ClassDefault, FunctionDefault, NameDefault, ValueDefault, SpecifierDefault }

## A default export, the start of its statement and the span of the name it gives, or of the statement when it gives none.
export type DefaultExport = {form: DefaultForm, start: Int, span: model.Span}

## A private identifier read in a class body, with the span of its `#` token.
export type PrivateUse = {name: Str, written: Str, span: model.Span}

## How many parameters a decorator accepts and whether a required parameter after the second is typed void.
export type DecoratorArity = {total: Int, required: Int, rest: Bool, void_spare: Bool}

## How one declared parameter type answers a class decorator argument: fine, never, or callable-only.
export enum ParamFit { Fine, Never, FunctionObject }

## A named function's decorator-relevant signature facts; result is set when its return annotation is a function type, and returns keeps the written return annotation.
export type DeclaredFunction = {name: Str, arity: DecoratorArity, params: List[ParamFit], result: DecoratorArity?, result_params: List[ParamFit], returns: model.SignatureType? = null}

## A name bound in a lexical scope, with the chain of scope ids that encloses it.
export type ScopedBinding = {name: Str, scopes: List[Int]}

## A destructuring declaration reading a named source, with the scope chain where it is written.
export type DestructuredSite = {pattern: model.Pattern, source: Str, scopes: List[Int]}

## A function overload signature that an implementation may follow: its name, name span, type parameters, parameters and result.
export type OverloadDecl = {name: Str, span: model.Span, type_parameters: List[model.TypeParameter], parameters: List[model.Parameter], result: model.SignatureType?}

## A delegating yield whose operand is a bare identifier, with the operand span and scope chain.
export type YieldStarSite = {span: model.Span, name: Str, scopes: List[Int] = []}

## A satisfies expression whose operand is a bare identifier, with the satisfies keyword span, target type and scope chain.
export type SatisfiesSite = {span: model.Span, name: Str, target: model.SignatureType, scopes: List[Int] = []}

## The expression form of a class decorator recorded for the post-parse signature check.
export enum DecoratorShape { CallableExpr, NameExpr, CallExpr }

## Whether a static member of a decorated class is a method or a value such as a field or accessor.
export enum StaticKind { StaticMethod, StaticValue }

## A static member of a decorated class, with its written annotation and whether its body returns the class instance.
export type StaticMemberShape = {name: Str, kind: StaticKind, result: model.SignatureType?, returns_instance: Bool}

## A class decorator expression with its `@` and expression starts, facts known at parse time for callables, the decorated class name and its static members.
export type ClassDecoratorSite = {shape: DecoratorShape, at: Int, start: Int, name: Str, arity: DecoratorArity, params: List[ParamFit], class_name: Str = "", statics: List[StaticMemberShape] = []}

## A member decorator expression with its expression start and resolved name.
export type MemberDecoratorSite = {shape: DecoratorShape, start: Int, name: Str}

## An await expression whose operand is a bare identifier, with the span of the await keyword, the scope chain and whether an enclosing condition names it.
export type AwaitTarget = {span: model.Span, name: Str, scopes: List[Int] = [], narrowed: Bool = false}

## A simple bound name with its written type annotation and scope chain.
export type TypedName = {name: Str, target: model.SignatureType, scopes: List[Int] = []}

## A same-file class method `then` whose receiver parameter is explicitly typed.
export type ThenReceiver = {owner: Str, type_parameters: List[Str], receiver: model.SignatureType}

## A `satisfies typeof X` site whose operand is a primitive literal, with the satisfies keyword span and scope chain.
export type TypeofSatisfies = {span: model.Span, name: Str, kind: Str, scopes: List[Int] = []}

## Saving this value marks the cursor. Restoring it rewinds diagnostics, directives and deferred
## diagnostics too. Deferred diagnostics are checker grammar errors that surface only when the
## parse finds no syntax error. The function depth counts enclosing non-arrow function bodies and the loop depth the enclosing loops in the current function.
## The async context is 0 where await is not a keyword, 1 in an async function body, 2 in its parameters, 3 at the top level of a module statement and 4 in a class static block.
## The yield context is 1 in a generator's body, 2 in its parameters and 0 elsewhere.
## Arrow parameters are flagged while their defaults parse so async arrow recovery stays distinct from other async parameters.
## Declaration initializers are flagged while a variable declarator's initializer parses, so an async arrow whose parameters contain an await arrow falls back to a call only there.
## The class depth counts enclosing class bodies, and the private uses are the names and spans read in them that no closed class declares.
## Module await is set once an await expression or for await loop is parsed at the top level of a module statement.
## Template breaks collect the offsets that start a line inside value templates.
export type CursorContext = {
  function_depth: Int,
  async_context: Int,
  arrow_parameters: Bool = false,
  declaration_initializer: Bool = false,
  yield_context: Int,
  static_block: Bool,
  class_depth: Int,
  ambient_depth: Int = 0,
  block_depth: Int = 0,
  brace_lists: Int = 0,
  jsx_children: Int = 0,
  void_names: List[Str] = [],
  void_callables: List[Str] = [],
  private_uses: List[PrivateUse],
  module_level: Bool,
  loop_depth: Int,
  labels: List[Str],
  loop_labels: List[Str],
  switch_depth: Int,
  super_kind: Int,
  super_calls: Int,
  template_breaks: List[Int],
  escaped_keywords: Int,
  module_await: Bool,
  defaults: List[DefaultExport] = [],
  script: Bool = false,
  infers: Bool = false,
  bound: List[Str],
  type_params: List[Str] = [],
  active_type_params: List[Str] = [],
  type_aliases: List[Str] = [],
  enum_names: List[Str] = [],
  value_names: List[Str] = [],
  zero_functions: List[Str] = [],
  index_named_spans: List[model.Span] = [],
  index_named_names: List[Str] = [],
  import_types: List[model.ImportTypeSite] = [],
  calls: List[model.CallSite] = [],
  body_calls: List[model.CallSite] = [],
  module_checks: Bool = false,
  call_checks: List[model.CallCheckSite] = [],
  known: Map[model.Folded] = {},
  super_key_call: Bool = false,
  super_key_property: Bool = false,
  namespace_body: Bool = false,
  default_classes: List[Str] = [],
  class_names: List[Str] = [],
  declared_functions: List[DeclaredFunction] = [],
  class_decorators: List[ClassDecoratorSite] = [],
  await_names: List[AwaitTarget] = [],
  typed_names: List[TypedName] = [],
  callables: List[ScopedBinding] = [],
  typeof_satisfies: List[TypeofSatisfies] = [],
  yield_star_sites: List[YieldStarSite] = [],
  satisfies_sites: List[SatisfiesSite] = [],
  then_receivers: List[ThenReceiver] = [],
  member_decorators: List[MemberDecoratorSite] = [],
  scopes: List[Int] = [0],
  function_scope: List[Int] = [0],
  next_scope: Int = 1,
  bindings: List[ScopedBinding] = [],
  destructured_sites: List[DestructuredSite] = [],
  narrowed: List[Str] = [],
  immutable_decls: List[model.ImmutableDeclaration] = [],
  assign_sites: List[model.AssignSite] = [],
  compare_sites: List[model.CompareSite] = [],
  value_refs: List[model.ValueRefSite] = [],
  type_refs: List[model.TypeRefSite] = [],
  comma_sites: List[model.CommaSite] = [],
  value_decls: List[model.ValueDeclSite] = [],
  type_decls: List[model.TypeDeclSite] = [],
  delete_sites: List[model.DeleteSite] = [],
  field_sites: List[model.FieldSite] = [],
  implicit_any_sites: List[model.ImplicitAnySite] = [],
  jump_sites: List[model.JumpSite] = [],
  const_enum_sites: List[model.ConstEnumSite] = [],
  member_sites: List[model.MemberSite] = [],
  class_sites: List[model.ClassSite] = [],
  member_accesses: List[model.MemberAccessSite] = [],
  name_members: List[model.NameMemberSite] = [],
  literal_patterns: List[model.LiteralPatternSite] = [],
  member_chains: List[model.MemberChainSite] = [],
  indexed_accesses: List[model.IndexedAccessSite] = [],
  jsx_sites: List[model.JsxElementSite] = [],
  ambient_templates: List[model.AmbientTemplateSite] = [],
  ambient_aliases: List[model.AmbientAliasSite] = [],
  ambient_path: List[Str] = [],
  iterable_sites: List[model.IterableSite] = [],
  indexed_type_sites: List[model.IndexedTypeSite] = [],
  override_sites: List[model.OverrideSite] = [],
  accessor_sites: List[model.AccessorSite] = [],
  array_pattern_starts: List[Int] = [],
  class_owner: Int = -1,
  member_static: Bool = false,
  overload_decls: List[OverloadDecl] = [],
  overload_errors: List[model.Span] = [],
  global_types: Map[Bool] = {},
  return_annotation: model.SignatureType? = null,
  return_generator: Bool = false,
  return_owner: Int = 0,
  return_sites: List[model.ReturnSite] = [],
  function_sites: List[model.FunctionSite] = [],
  declared_types: Map[Bool] = {},
  record_sites: Bool = false,
  ambient_exports: List[model.AmbientExport] = [],
  ambient_modules: List[model.AmbientModuleRecord] = [],
  ambient_functions: List[model.AmbientFunction] = [],
  ambient_recording: Bool = false
}

## A scanned token and the parser context carried across scans. Writes to the token fields
## copy only this record; the context record is shared until a parser context change writes it.
export type Cursor = {
  source: model.Source,
  previous_end: Int,
  start: Int,
  end: Int,
  kind: Kind,
  text: Str,
  newline: Bool,
  diagnostics: List[model.Diagnostic],
  directives: List[model.Directive],
  deferred: List[model.Diagnostic],
  context: CursorContext
}

## The UTF-8 scalar that starts at a byte offset, or the empty string past the end.
export pure scalar(text: Str, i: Int) -> Str {
  let b = text.byte_at(i) ?? -1
  return "" when b < 0
  return text.byte_slice(i, 1) when b < 128
  return text.byte_slice(i, 2) when b < 224
  return text.byte_slice(i, 3) when b < 240
  text.byte_slice(i, 4)
}

pure space_separator(c: Str) -> Bool {
  let n = c.ord() ?? -1
  n in [133, 160, 5760, 8203, 8239, 8287, 12288] or (n >= 8192 and n <= 8202)
}

## Whether a scalar may continue an identifier, or start one when initial is set.
export pure identifier_part(c: Str, initial: Bool) -> Bool {
  let n = c.ord() ?? -1
  return true when !initial and n >= 48 and n <= 57
  return n in [36, 95] or (n >= 65 and n <= 90) or (n >= 97 and n <= 122) when n < 128
  unicode.identifier(n, initial)
}

# Whether the byte at a position starts an identifier, without slicing the scalar for ASCII.
pure identifier_start_at(text: Str, at: Int) -> Bool {
  let b = text.byte_at(at) ?? -1
  return false when b < 0
  return b == 36 or b == 95 or (b >= 65 and b <= 90) or (b >= 97 and b <= 122) when b < 128
  unicode.identifier(scalar(text, at).ord() ?? -1, true)
}

# Whether every byte of a slice is an ASCII digit; the empty slice is excluded.
pure all_digits(text: Str, start: Int, end: Int) -> Bool {
  var at = start
  while at < end {
    let b = text.byte_at(at) ?? -1
    return false when b < 48 or b > 57
    at += 1
  }
  at > start
}

pure private_name_start(text: Str, at: Int) -> Bool {
  return identifier_part(identifier_escape(text, at).value, true) when text.byte_at(at) == 92
  identifier_start_at(text, at)
}

pure line_break(c: Str) -> Bool {
  c in ["\n", "\r", "\u{2028}", "\u{2029}"]
}

pure problem_at(state: Cursor, start: Int, code: Str, message: Str, category: model.Category = .Syntax) -> Cursor {
  var s = state
  s.diagnostics += [model.Diagnostic(
    category:, code:, message:, file: s.source.id, span: model.Span(start:, end: s.end),
  )]
  s
}

pure problem(state: Cursor, code: Str, message: Str, category: model.Category = .Syntax) -> Cursor {
  problem_at(state, state.start, code, message, category:)
}

pure trivia(state: Cursor) -> Cursor {
  var s = state
  let text = s.source.text
  let limit = text.byte_len()
  var at = s.end
  var newline = s.newline
  var comment_start = s.start
  var lively = true
  while at < limit and lively {
    let byte = text.byte_at(at) ?? -1
    if space_byte(byte) {
      if byte == 10 or byte == 13 { newline = true }
      at += 1
    } else if byte < 128 and byte != 47 {
      lively = false
    } else {
      let c = scalar(text, at)
      let second = text.byte_at(at + 1) ?? -1
      if line_break(c) {
        newline = true
        at += c.byte_len()
      } else if c == "\u{feff}" or space_separator(c) {
        at += c.byte_len()
      } else if c == "/" and (second == 42 or second == 47) {
        let block = second == 42
        let begin = at
        at += 2
        var last = begin
        var closed = ! block
        var scanning = true
        while at < limit and scanning {
          let b = text.byte_at(at) ?? -1
          if b == 10 or b == 13 {
            if block {
              newline = true
              last = at + 1
              at += 1
            } else {
              scanning = false
            }
          } else if b == 42 and block and (text.byte_at(at + 1) ?? -1) == 47 {
            at += 2
            closed = true
            scanning = false
          } else if b < 128 {
            at += 1
          } else {
            let ch = scalar(text, at)
            if line_break(ch) and ! block {
              scanning = false
            } else {
              if line_break(ch) {
                newline = true
                last = at + ch.byte_len()
              }
              at += ch.byte_len()
            }
          }
        }
        if ! closed {
          s.start = begin
          s.end = at
          s.newline = newline
          return problem_at(s, at, "TS1010", "'*/' expected.")
        }
        let tail = text.byte_slice(last, at - last)
        var ignore = rx"^///*[ \t]*@ts-ignore".matches(tail)
        var expect_error = rx"^///*[ \t]*@ts-expect-error".matches(tail)
        if block {
          ignore = rx"^[ \t]*[/*]*[ \t]*@ts-ignore".matches(tail)
          expect_error = rx"^[ \t]*[/*]*[ \t]*@ts-expect-error".matches(tail)
        }
        if ignore or expect_error {
          let kind = if expect_error { model.ExpectError } else { model.Ignore }
          var marked = s
          marked.directives += [model.Directive(kind:, span: model.Span(start: last, end: at))]
          s = marked
        }
        comment_start = begin
      } else {
        lively = false
      }
    }
  }
  s.start = comment_start
  s.end = at
  s.newline = newline
  s
}

type HexEscape = { digits: Str, end: Int }

pure scan_hex_digits(text: Str, start: Int, width: Int) -> HexEscape {
  var end = start
  var significant = start
  while end < text.byte_len() and (width == 0 or end - start < width) {
    let c = scalar(text, end)
    break unless rx"^[0-9A-Fa-f]$".matches(c)
    if c == "0" and significant == end { significant += 1 }
    end += 1
  }
  if significant == end and end > start { significant -= 1 }
  HexEscape(digits: text.byte_slice(significant, end - significant), end:)
}

type ParsedEscape = { cursor: Cursor, point: Int }

pure hex_escape(state: Cursor, escape: Str) -> ParsedEscape {
  var s = state
  let text = s.source.text
  var digits = 2
  if escape == "u" { digits = 4 }
  if escape == "u" and text.byte_at(s.end) == 123 {
    s.end += 1
    digits = 0
  }
  let hex = scan_hex_digits(text, s.end, digits)
  let consumed = hex.end - s.end
  s.end = hex.end
  if consumed == 0 or consumed < digits {
    s = problem_at(s, s.end, "TS1125", "Hexadecimal digit expected.")
  } else if digits == 0 {
    if hex.digits.byte_len() > 6 or (hex.digits.byte_len() == 6 and ! hex.digits.starts_with("10")) {
      s = problem_at(s, s.end - consumed, "TS1198", "An extended Unicode escape value must be between 0x0 and 0x10FFFF inclusive.")
    }
    if s.end == text.byte_len() {
      s = problem_at(s, s.end, "TS1126", "Unexpected end of text.")
    } else if text.byte_at(s.end) != 125 {
      s = problem_at(s, s.end, "TS1199", "Unterminated Unicode escape sequence.")
    } else {
      s.end += 1
    }
  }
  return ParsedEscape(s, -1) when s.diagnostics.len() != state.diagnostics.len()
  guard let point = ("0x" + hex.digits).parse_int() else {
    return ParsedEscape(problem_at(s, state.end, "unsupported", "Unrepresentable escape", category: .Unsupported), -1)
  }
  ParsedEscape(s, point)
}

pure scan_string(state: Cursor, quote_byte: Int) -> Cursor {
  var s = state
  let text = s.source.text
  let limit = text.byte_len()
  s.kind = kind_quoted
  var at = s.start + 1
  var closed = false
  var stop = false
  while at < limit and ! stop {
    let b = text.byte_at(at) ?? -1
    if b == 10 or b == 13 {
      stop = true
    } else if b == quote_byte {
      at += 1
      closed = true
      stop = true
    } else if b == 92 {
      at += 1
      if at == limit {
        s.end = at
        s = problem_at(s, at, "TS1126", "Unexpected end of text.")
        stop = true
      } else {
        let eb = text.byte_at(at) ?? -1
        if eb < 128 {
          at += 1
          if eb == 13 and (text.byte_at(at) ?? -1) == 10 { at += 1 }
          if eb >= 48 and eb <= 57 {
            let following = text.byte_at(at) ?? -1
            if eb != 48 or (following >= 48 and following <= 57) {
              s.end = at
              s = problem(s, "unsupported", "Legacy numeric escape", category: .Unsupported)
            }
          }
          if eb == 120 or eb == 117 {
            s.end = at
            s = hex_escape(s, if eb == 120 { "x" } else { "u" }).cursor
            at = s.end
          }
        } else {
          at += scalar(text, at).byte_len()
        }
      }
    } else if b < 128 {
      at += 1
    } else {
      at += scalar(text, at).byte_len()
    }
  }
  s.end = at
  s.text = text.byte_slice(s.start, at - s.start)
  return s when closed
  problem_at(s, at, "TS1002", "Unterminated string literal.")
}

pure scan_template(state: Cursor) -> Cursor {
  var s = state
  let text = s.source.text
  let limit = text.byte_len()
  let head = text.byte_at(s.start) == 96
  var at = s.start + 1
  var kind = s.kind
  var closed = false
  var stop = false
  while at < limit and ! stop {
    let b = text.byte_at(at) ?? -1
    if b == 96 {
      at += 1
      if head { kind = kind_no_substitution } else { kind = kind_template_tail }
      closed = true
      stop = true
    } else if b == 36 and (text.byte_at(at + 1) ?? -1) == 123 {
      at += 2
      if head { kind = kind_template_head } else { kind = kind_template_middle }
      closed = true
      stop = true
    } else if b == 92 {
      at += 1
      if at == limit {
        s.end = at
        s = problem_at(s, at, "TS1126", "Unexpected end of text.")
        stop = true
      } else {
        let eb = text.byte_at(at) ?? -1
        if eb < 128 {
          at += 1
          if eb == 13 and (text.byte_at(at) ?? -1) == 10 { at += 1 }
        } else {
          at += scalar(text, at).byte_len()
        }
      }
    } else if b < 128 {
      at += 1
    } else {
      at += scalar(text, at).byte_len()
    }
  }
  if ! closed {
    if head { kind = kind_no_substitution } else { kind = kind_template_tail }
  }
  s.kind = kind
  s.end = at
  s.text = text.byte_slice(s.start, at - s.start)
  return s when closed
  problem_at(s, at, "TS1160", "Unterminated template literal.")
}

## Rescan a closing brace as a raw template middle or tail.
export pure re_scan_template_token(state: Cursor) -> Cursor {
  return state when state.kind != .Punctuation or state.text != "}"
  scan_template(state)
}

## Diagnostics supplement the raw cursor. Invalid tagged escapes have no value.
export type TemplateValue = { value: Str?, diagnostics: List[model.Diagnostic] }

pure hex_byte(n: Int) -> Str {
  let alphabet = "0123456789abcdef"
  alphabet.byte_slice(n / 16, 1) + alphabet.byte_slice(n % 16, 1)
}

pure unicode_unit(n: Int) -> Str {
  "\\u" + hex_byte(n / 256) + hex_byte(n % 256)
}

pure decode_point(point: Int) -> Str? {
  var encoded = ""
  if point > 65535 {
    let n = point - 65536
    encoded = unicode_unit(55296 + n / 1024) + unicode_unit(56320 + n % 1024)
  } else {
    encoded = unicode_unit(point)
  }
  guard let decoded = json.decode("\"" + encoded + "\"") else { return null }
  guard let value = decoded.require(Str) else { return null }
  value
}

pure numeric_escape(state: Cursor, start: Int, initial: Str) -> Cursor {
  var s = state
  if initial in ["8", "9"] {
    return problem_at(s, start, "TS1488", "Escape sequence '\\" + initial + "' is not allowed.")
  }
  var limit = start + 3
  if initial in ["0", "1", "2", "3"] { limit += 1 }
  var n = initial.parse_int() ?? 0
  while s.end < limit {
    let octal = s.source.text.byte_at(s.end) ?? -1
    break when octal < 48 or octal > 55
    n = n * 8 + octal - 48
    s.end += 1
  }
  problem_at(s, start, "TS1487", "Octal escape sequences are not allowed. Use the syntax '\\x" + hex_byte(n) + "'.")
}

pure template_point(state: Cursor, escape: Str) -> ParsedEscape {
  let high = hex_escape(state, escape)
  return high when high.point < 55296 or high.point > 56319
  var next = high.cursor
  let text = next.source.text
  return high unless text.byte_at(next.end) == 92 and text.byte_at(next.end + 1) == 117
  next.end += 2
  let low = hex_escape(next, "u")
  return high when low.point < 56320 or low.point > 57343
  ParsedEscape(low.cursor, 65536 + (high.point - 55296) * 1024 + low.point - 56320)
}

## Cook a template segment once the parser knows whether it has a tag.
export pure cook_template(state: Cursor, tagged: Bool) -> TemplateValue {
  var s = state
  s.diagnostics = []
  let substitution = state.kind == .TemplateHead or state.kind == .TemplateMiddle
  if ! substitution and state.kind != .TemplateTail and state.kind != .NoSubstitutionTemplate {
    return TemplateValue(null, problem(s, "unsupported", "Expected template token", category: .Unsupported).diagnostics)
  }
  let text = s.source.text
  var stop = state.end - 1
  if substitution { stop -= 1 }
  if ! state.diagnostics.is_empty() and state.diagnostics[-1].code == "TS1160" and state.diagnostics[-1].span.end == state.end {
    stop = state.end
  }
  s.end = s.start + 1
  var part = s.end
  var value = ""
  while s.end < stop {
    let start = s.end
    let ch = scalar(text, start)
    s.end += ch.byte_len()
    continue unless ch in ["\r", "\\"]
    value += text.byte_slice(part, start - part)
    if ch == "\r" {
      if text.byte_at(s.end) == 10 { s.end += 1 }
      value += "\n"
    } else if s.end < stop {
      let escape = scalar(text, s.end)
      s.end += escape.byte_len()
      if line_break(escape) {
        if escape == "\r" and text.byte_at(s.end) == 10 { s.end += 1 }
      } else if escape in ["x", "u"] {
        let parsed = template_point(s, escape)
        s = parsed.cursor
        if parsed.point >= 0 {
          if let decoded = decode_point(parsed.point) {
            value += decoded
          } else {
            value += text.byte_slice(start, s.end - start)
          }
        }
      } else if rx"^[0-9]$".matches(escape) and (escape != "0" or rx"^[0-9]$".matches(scalar(text, s.end))) {
        s = numeric_escape(s, start, escape)
      } else {
        value += escapes.get(escape) ?? escape
      }
    }
    part = s.end
  }
  if ! s.diagnostics.is_empty() {
    if tagged {
      return TemplateValue(null, [d for d in s.diagnostics if d.category == .Unsupported])
    }
    return TemplateValue(null, s.diagnostics)
  }
  return TemplateValue(null, []) when stop == state.end
  TemplateValue(value + text.byte_slice(part, stop - part), [])
}

type IdentifierEscape = { value: Str, end: Int }

pure identifier_escape(text: Str, i: Int) -> IdentifierEscape {
  let invalid = IdentifierEscape("", i)
  return invalid when text.byte_at(i + 1) != 117
  let braced = text.byte_at(i + 2) == 123
  var width = 4
  var start = i + 2
  if braced {
    width = 0
    start += 1
  }
  var hex = scan_hex_digits(text, start, width)
  if braced {
    return invalid when text.byte_at(hex.end) != 125 or hex.digits == "" or hex.digits.byte_len() > 6
    hex.end += 1
  } else if hex.end != i + 6 {
    return invalid
  }
  guard let point = ("0x" + hex.digits).parse_int() else { return invalid }
  return invalid when point > 1114111
  IdentifierEscape(decode_point(point) ?? "", hex.end)
}

pure scan_word(state: Cursor, from: Int, to: Int) -> Cursor {
  let text = state.source.text
  let limit = text.byte_len()
  var part = from
  var end = to
  var joined = ""
  var escaped = false
  var live = true
  while end < limit and live {
    let b = text.byte_at(end) ?? -1
    if b < 128 and b != 92 {
      let member = (b >= 65 and b <= 90) or (b >= 97 and b <= 122) or b == 36 or b == 95 or
        (end != from and b >= 48 and b <= 57)
      if member { end += 1 } else { live = false }
    } else {
      let ch = scalar(text, end)
      if ch == "\\" {
        let next = identifier_escape(text, end)
        if identifier_part(next.value, end == from) {
          joined += text.byte_slice(part, end - part) + next.value
          end = next.end
          part = end
          escaped = true
        } else {
          live = false
        }
      } else if identifier_part(ch, end == from) {
        end += ch.byte_len()
      } else {
        live = false
      }
    }
  }
  var s = state
  s.end = end
  if end > from {
    s.kind = kind_word
    s.text = joined + text.byte_slice(part, end - part)
    if escaped and s.text in keywords { s.context.escaped_keywords += 1 }
  }
  s
}

## Whether word is a keyword the scanner knows, the same set as tsc's keyword table.
export pure is_keyword(word: Str) -> Bool {
  word in keywords
}

## Whether a scanned word carries an identifier escape and decodes to a keyword.
export pure escaped_keyword_word(state: Cursor) -> Bool {
  state.kind == .Word and state.end - state.start != state.text.byte_len() and state.text in keywords
}

## Keywords tsc offers as "did you mean" candidates: every keyword spelled with more than two bytes, plus the `source` contextual keyword.
export pure keyword_suggestions() -> List[Str] {
  collect {
    for word in keywords {
      yield "source" when word == "static"
      yield word when word.byte_len() > 2
    }
  }
}

pure digit(b: Int, base: Int) -> Bool {
  return true when base == 16 and ((b >= 65 and b <= 70) or (b >= 97 and b <= 102))
  b >= 48 and b <= 57 and b - 48 < base
}

pure invalid_separator(state: Cursor) -> Cursor {
  problem_at(state, state.end - 1, "TS6188", "Numeric separators are not allowed here.")
}

pure scan_number_fragment(state: Cursor, base: Int, exponent = false) -> Cursor {
  var s = state
  let text = s.source.text
  let limit = text.byte_len()
  var end = s.end
  var has_digits = false
  var separator = false
  var scan_digits = true
  while end < limit and scan_digits {
    let b = text.byte_at(end) ?? -1
    if digit(b, base) {
      end += 1
      has_digits = true
      separator = false
    } else if b == 95 {
      end += 1
      if ! has_digits {
        s.end = end
        s = invalid_separator(s)
      } else if separator {
        s.end = end
        s = problem_at(s, end - 1, "TS6189", "Multiple consecutive numeric separators are not permitted.")
      } else {
        separator = true
      }
    } else {
      scan_digits = false
    }
  }
  s.end = end
  if separator { s = invalid_separator(s) }
  if ! has_digits {
    return problem_at(s, end, "TS1124", "Digit expected.") when exponent
    return problem_at(s, end, "TS1177", "Binary digit expected.") when base == 2
    return problem_at(s, end, "TS1178", "Octal digit expected.") when base == 8
    return problem_at(s, end, "TS1125", "Hexadecimal digit expected.") when base == 16
  }
  s
}

pure scan_number(state: Cursor) -> Cursor {
  var s = state
  let text = s.source.text
  s.kind = kind_numeric
  var leading_zero = false
  if text.byte_at(s.start) == 48 {
    let next = text.byte_at(s.start + 1) ?? -1
    var base = 10
    if next in [88, 120] { base = 16 }
    if next in [66, 98] { base = 2 }
    if next in [79, 111] { base = 8 }
    if base != 10 {
      s.end += 2
      s = scan_number_fragment(s, base)
      if text.byte_at(s.end) == 110 { s.end += 1 }
      return s
    }
    if next == 95 {
      s.end += 2
      s = invalid_separator(s)
      s.end = s.start
    }
    if digit(next, 10) {
      var zero_end = s.end
      while digit(text.byte_at(zero_end) ?? -1, 10) { zero_end += 1 }
      s.end = zero_end
      let raw = text.byte_slice(s.start, zero_end - s.start)
      if rx"^0[0-7]+$".matches(raw) {
        var first_digit = 1
        while first_digit < raw.byte_len() - 1 and raw.byte_at(first_digit) == 48 { first_digit += 1 }
        let digits = raw.byte_slice(first_digit, raw.byte_len() - first_digit)
        let previous = s.previous_end
        let minus = previous > 0 and (text.byte_at(previous - 1) ?? -1) == 45 and (previous < 2 or (text.byte_at(previous - 2) ?? -1) != 45)
        return problem_at(s, previous - 1, "TS1121", f"Octal literals are not allowed. Use the syntax '-0o{digits}'.") when minus
        return problem(s, "TS1121", f"Octal literals are not allowed. Use the syntax '0o{digits}'.")
      }
      leading_zero = true
    }
  }
  if ! leading_zero { s = scan_number_fragment(s, 10) }
  let fixed_end = s.end
  if text.byte_at(s.end) == 46 {
    s.end += 1
    s = scan_number_fragment(s, 10)
  }
  let scientific = (text.byte_at(s.end) ?? -1) in [69, 101]
  if scientific {
    s.end += 1
    if (text.byte_at(s.end) ?? -1) in [43, 45] { s.end += 1 }
    s = scan_number_fragment(s, 10, exponent: true)
  }
  return problem(s, "TS1489", "Decimals with leading zeros are not allowed.") when leading_zero
  let bigint = fixed_end == s.end and text.byte_at(s.end) == 110
  if bigint { s.end += 1 }
  if identifier_start_at(text, s.end) {
    let end = s.end
    let lookahead = scan_word(s, end, end)
    s.end = lookahead.end
    if ! bigint and end > fixed_end and s.end == end + 1 and lookahead.text == "n" {
      return problem(s, "TS1352", "A bigint literal cannot use exponential notation.") when scientific
      return problem(s, "TS1353", "A bigint literal must be an integer.")
    }
    s = problem_at(s, end, "TS1351", "An identifier or keyword cannot immediately follow a numeric literal.")
    s.end = end
  } else if fixed_end == s.end and all_digits(text, s.start, s.end) {
    s.kind = kind_integer
  }
  s
}

pure space_byte(b: Int) -> Bool {
  b == 32 or (b >= 9 and b <= 13)
}

pure word_byte(b: Int) -> Bool {
  (b >= 97 and b <= 122) or (b >= 65 and b <= 90) or b == 36 or b == 95 or (b >= 48 and b <= 57)
}

pure word_start_byte(b: Int) -> Bool {
  (b >= 97 and b <= 122) or (b >= 65 and b <= 90) or b == 36 or b == 95
}

pure punct_start(b: Int) -> Bool {
  b >= 33 and b < 128 and b != 35 and b != 39 and b != 34 and b != 46 and b != 47 and b != 92 and b != 96 and (b < 48 or b > 57)
}

## Scan one token, accumulating diagnostics until drained by the consumer.
export pure scan(state: Cursor) -> Cursor {
  let text = state.source.text
  let limit = text.byte_len()
  var start = state.end
  var newline = false
  var result = state
  var taken = false
  if start == 0 and text.byte_at(0) == 35 and text.byte_at(1) == 33 {
    result = scan_slow(state)
  } else {
    # The fast path inlines the ASCII class tests of space_byte, word_start_byte, word_byte,
    # punct_start and digit; they are the same predicates, kept here so each byte is read once
    # and a token costs no helper calls.
    var space = if start < limit { text.byte_at(start) ?? -1 } else { -1 }
    while space == 32 or (space >= 9 and space <= 13) {
      if space == 10 or space == 13 { newline = true }
      start += 1
      space = if start < limit { text.byte_at(start) ?? -1 } else { -1 }
    }
    let b = space
    var end = start + 1
    var word = (b >= 97 and b <= 122) or (b >= 65 and b <= 90) or b == 36 or b == 95
    let after = if end < limit { text.byte_at(end) ?? -1 } else { -1 }
    if word {
      var next = after
      while (next >= 97 and next <= 122) or (next >= 65 and next <= 90) or next == 36 or next == 95 or (next >= 48 and next <= 57) {
        end += 1
        next = if end < limit { text.byte_at(end) ?? -1 } else { -1 }
      }
      if next < 128 and next != 92 {
        taken = true
        result = word_at(state, start, end, newline)
      }
    } else if (b >= 33 and b < 128 and b != 35 and b != 39 and b != 34 and b != 46 and b != 47 and b != 92 and b != 96 and (b < 48 or b > 57)) or (b == 46 and (after < 48 or after > 57)) {
      if (b == 43 or b == 45) and after == 61 { end += 1 }
      taken = true
      result = punct_at(state, start, end, newline, b)
    } else if b < 0 {
      taken = true
      result = end_at(state, start, newline)
    }
    if !taken { result = scan_slow(state) }
  }
  result
}

pure word_at(state: Cursor, start: Int, end: Int, newline: Bool) -> Cursor {
  Cursor(source: state.source, previous_end: state.end, start:, end:, kind: kind_word, text: state.source.text.byte_slice(start, end - start), newline:, diagnostics: state.diagnostics, directives: state.directives, deferred: state.deferred, context: state.context)
}

pure punct_at(state: Cursor, start: Int, end: Int, newline: Bool, lead: Int) -> Cursor {
  let spelling = if end == start + 1 { punct_texts[lead] } else if lead == 43 { "+=" } else if lead == 45 { "-=" } else { state.source.text.byte_slice(start, end - start) }
  Cursor(source: state.source, previous_end: state.end, start:, end:, kind: kind_punct, text: spelling, newline:, diagnostics: state.diagnostics, directives: state.directives, deferred: state.deferred, context: state.context)
}

pure end_at(state: Cursor, start: Int, newline: Bool) -> Cursor {
  Cursor(source: state.source, previous_end: state.end, start:, end: start, kind: kind_end, text: "", newline:, diagnostics: state.diagnostics, directives: state.directives, deferred: state.deferred, context: state.context)
}

pure scan_slow(state: Cursor) -> Cursor {
  var s = state
  s.previous_end = state.end
  let text = state.source.text
  var start = state.end
  var newline = false
  if start == 0 and text.byte_at(0) == 35 and text.byte_at(1) == 33 {
    start = 2
    while start < text.byte_len() and ! line_break(scalar(text, start)) {
      start += scalar(text, start).byte_len()
    }
  }
  let limit = text.byte_len()
  var more = true
  while more {
    while start < limit and space_byte(text.byte_at(start) ?? -1) {
      let space = text.byte_at(start) ?? -1
      if space == 10 or space == 13 { newline = true }
      start += 1
    }
    if newline or state.newline { s.newline = newline }
    let leading = text.byte_at(start) ?? -1
    if leading == 47 or leading >= 128 {
      s.end = start
      s = trivia(s)
      start = s.end
      if s.newline { newline = true }
    }
    s.start = start
    let b = text.byte_at(start) ?? -1
    var end = start + 1
    var tail = true
    var again = false
    if word_start_byte(b) {
      while end < limit and word_byte(text.byte_at(end) ?? -1) { end += 1 }
      let stop = text.byte_at(end) ?? -1
      if stop >= 128 or stop == 92 {
        s = scan_word(s, start, end)
        tail = false
      } else {
        s.kind = kind_word
      }
    } else if punct_start(b) or (b == 46 and !digit(text.byte_at(end) ?? -1, 10)) {
      s.kind = kind_punct
      if (b == 43 or b == 45) and text.byte_at(end) == 61 { end += 1 }
    } else if b < 0 {
      s.kind = kind_end
      end = start
    } else if b == 35 and text.byte_at(start + 1) == 33 {
      s.kind = kind_punct
      s.end = start + 2
      s.text = "#!"
      s = problem(s, "TS18026", "'#!' can only be used at the start of a file.")
      tail = false
    } else if b == 0 {
      s.kind = kind_punct
      s.end = start + 1
      s.text = text.byte_slice(start, 1)
      s = problem(s, "TS1127", "Invalid character.")
      tail = false
    } else if b == 35 and !private_name_start(text, start + 1) {
      s.kind = kind_punct
      s.end = start + 1
      s.text = "#"
      s = problem(s, "TS1127", "Invalid character.")
      tail = false
    } else if b >= 128 or b == 92 {
      s = scan_word(s, start, start)
      if s.end > start {
        tail = false
      } else {
        let ch = scalar(text, start)
        if ch == "\u{fffd}" {
          s.end = 0
          s = problem_at(s, 0, "TS1490", "File appears to be binary.")
          s.start = text.byte_len()
          s.end = text.byte_len()
          s.kind = kind_end
          tail = false
        } else {
          let size = ch.byte_len()
          s.end = start + size
          s = problem(s, "TS1127", "Invalid character.")
          start += size
          tail = false
          again = true
        }
      }
    } else if b == 39 or b == 34 {
      s = scan_string(s, b)
      tail = false
    } else if b == 96 {
      s = scan_template(s)
      tail = false
    } else if (b >= 48 and b <= 57) or (b == 46 and digit(text.byte_at(start + 1) ?? -1, 10)) {
      s.end = start
      s.text = ""
      s = scan_number(s)
      s.text = text.byte_slice(start, s.end - start)
      tail = false
    } else {
      s.kind = kind_punct
    }
    if tail {
      s.end = end
      s.text = if s.kind == kind_punct { punct_text(text, b, start, end) } else { text.byte_slice(start, end - start) }
    }
    more = again
  }
  s
}

## The kind, spelling and line-break flag of the token after a cursor.
export type Peek = {kind: Kind, text: Str, newline: Bool}

pure ident_start(byte: Int) -> Bool {
  byte == 36 or byte == 95 or byte == 92 or byte >= 128 or (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122)
}

pure peek_fallback(state: Cursor) -> Peek {
  let scanned = scan(state)
  Peek(scanned.kind, scanned.text, scanned.newline)
}

## Scan the token after state without building a cursor or recording diagnostics.
export pure peek(state: Cursor) -> Peek {
  let text = state.source.text
  var start = state.end
  var newline = false
  if start == 0 and text.byte_at(0) == 35 and text.byte_at(1) == 33 {
    start = 2
    while start < text.byte_len() and ! line_break(scalar(text, start)) {
      start += scalar(text, start).byte_len()
    }
  }
  while start < text.byte_len() {
    let space = text.byte_at(start) ?? -1
    if space == 32 {
      start += 1
      continue
    }
    break when space < 9 or space > 13
    if space == 10 or space == 13 { newline = true }
    start += 1
  }
  let length = text.byte_len()
  let lead = text.byte_at(start) ?? -1
  return Peek(kind: .End, text: "", newline:) when lead < 0
  if (lead >= 97 and lead <= 122) or (lead >= 65 and lead <= 90) or lead == 36 or lead == 95 {
    var stop = start + 1
    while stop < length {
      let c = text.byte_at(stop) ?? -1
      if (c >= 97 and c <= 122) or (c >= 65 and c <= 90) or c == 36 or c == 95 or (c >= 48 and c <= 57) {
        stop += 1
        continue
      }
      break
    }
    let next = text.byte_at(stop) ?? -1
    return Peek(kind: .Word, text: text.byte_slice(start, stop - start), newline:) when next < 128 and next != 92
  } else if lead == 39 or lead == 34 {
    var stop = start + 1
    while stop < length {
      let c = text.byte_at(stop) ?? -1
      if c == lead {
        stop += 1
        break
      }
      break when c == 92 or c == 10 or c == 13
      stop += 1
    }
    return peek_fallback(state) when stop < length and text.byte_at(stop) == 92
    return Peek(kind: .Quoted, text: text.byte_slice(start, stop - start), newline:)
  } else if lead == 96 {
    var stop = start + 1
    var kind: Kind = kind_no_substitution
    while stop < length {
      let c = text.byte_at(stop) ?? -1
      if c == 96 {
        stop += 1
        break
      }
      if c == 36 and (text.byte_at(stop + 1) ?? -1) == 123 {
        stop += 2
        kind = kind_template_head
        break
      }
      return peek_fallback(state) when c == 92
      stop += 1
    }
    return Peek(kind:, text: text.byte_slice(start, stop - start), newline:)
  } else if lead >= 48 and lead <= 57 and !(lead == 48 and ((text.byte_at(start + 1) ?? -1) in [95, 88, 120, 66, 98, 79, 111] or digit(text.byte_at(start + 1) ?? -1, 10))) {
    var stop = start
    while stop < length {
      let c = text.byte_at(stop) ?? -1
      break unless c >= 48 and c <= 57
      stop += 1
    }
    let integral = stop
    var numeric = false
    if (text.byte_at(stop) ?? -1) == 46 {
      numeric = true
      stop += 1
      while stop < length {
        let c = text.byte_at(stop) ?? -1
        break unless c >= 48 and c <= 57
        stop += 1
      }
    }
    let e = text.byte_at(stop) ?? -1
    if e == 69 or e == 101 {
      numeric = true
      stop += 1
      if (text.byte_at(stop) ?? -1) in [43, 45] { stop += 1 }
      while stop < length {
        let c = text.byte_at(stop) ?? -1
        break unless c >= 48 and c <= 57
        stop += 1
      }
    }
    let tail = text.byte_at(stop) ?? -1
    if tail == 110 {
      if stop == integral and !numeric {
        numeric = true
        stop += 1
      } else if numeric and !ident_start(text.byte_at(stop + 1) ?? -1) {
        stop += 1
      }
    }
    let after = text.byte_at(stop) ?? -1
    return peek_fallback(state) when after == 95
    let followed = ident_start(after) or (after >= 48 and after <= 57)
    return Peek(kind: .Integer, text: text.byte_slice(start, stop - start), newline:) when !numeric and !followed
    return Peek(kind: .Numeric, text: text.byte_slice(start, stop - start), newline:)
  } else if lead != 47 and lead < 128 and lead != 92 and lead != 35 and lead != 0 and (lead < 48 or lead > 57) and !(lead == 46 and digit(text.byte_at(start + 1) ?? -1, 10)) {
    var close = start + 1
    if (lead == 43 or lead == 45) and text.byte_at(close) == 61 { close += 1 }
    return Peek(kind: .Punctuation, text: punct_text(text, lead, start, close), newline:)
  }
  peek_fallback(state)
}

## The offset of the token after the current one, or the end of the text.
export pure next_offset(state: Cursor) -> Int {
  let text = state.source.text
  let limit = text.byte_len()
  var at = state.end
  while at < limit and space_byte(text.byte_at(at) ?? -1) { at += 1 }
  if at < limit {
    let byte = text.byte_at(at) ?? -1
    if byte == 47 or byte >= 128 {
      var gap = state
      gap.end = at
      return trivia(gap).end
    }
  }
  at
}

## The first byte of the token after the current one, or -1 at the end of the text.
export pure next_byte(state: Cursor) -> Int {
  let at = next_offset(state)
  state.source.text.byte_at(at) ?? -1
}

## Whether a plain = follows, not ==, === or =>.
export pure assignment_follows(state: Cursor) -> Bool {
  let at = next_offset(state)
  let text = state.source.text
  text.byte_at(at) == 61 and (text.byte_at(at + 1) ?? -1) not in [61, 62]
}

## Clear the diagnostic buffer after the caller consumes state.diagnostics.
export pure drain(state: Cursor) -> Cursor {
  var s = state
  s.diagnostics = []
  s
}

## Return the first significant token or EOF.
export pure first(source: model.Source) -> Cursor {
  scan(Cursor(source:, previous_end: 0, start: 0, end: 0, kind: kind_end, text: "", newline: false, diagnostics: [], directives: [], deferred: [], context: CursorContext(function_depth: 0, async_context: 0, yield_context: 0, static_block: false, class_depth: 0, private_uses: [], module_level: false, loop_depth: 0, switch_depth: 0, labels: [], loop_labels: [], super_kind: 0, super_calls: 0, template_breaks: [], escaped_keywords: 0, module_await: false, bound: [])))
}

## In expression context a single type closer may begin a shift or comparison.
export pure re_scan_greater_than_token(state: Cursor) -> Cursor {
  return state when state.text != ">"
  var s = state
  let text = s.source.text
  while s.end - s.start < 3 and text.byte_at(s.end) == 62 { s.end += 1 }
  if text.byte_at(s.end) == 61 { s.end += 1 }
  s.text = text.byte_slice(s.start, s.end - s.start)
  s
}

## In expression context consume the literal as one punctuation token.
## The caller validates the regular expression body and flags separately.
export pure re_scan_slash_token(state: Cursor) -> Cursor {
  return state when state.text != "/"
  var s = state
  let text = s.source.text
  var escaped = false
  var in_class = false
  while s.end < text.byte_len() {
    let ch = scalar(text, s.end)
    break when ch in ["\n", "\r"]
    s.end += ch.byte_len()
    if escaped {
      escaped = false
    } else if ch == "\\" {
      escaped = true
    } else if ch == "[" {
      in_class = true
    } else if ch == "]" {
      in_class = false
    } else if ch == "/" and ! in_class {
      while s.end < text.byte_len() {
        let flag = scalar(text, s.end)
        break unless identifier_part(flag, false)
        s.end += flag.byte_len()
      }
      s.text = text.byte_slice(s.start, s.end - s.start)
      return s
    }
  }
  s.text = text.byte_slice(s.start, s.end - s.start)
  problem(s, "TS1161", "Unterminated regular expression literal.")
}
