##! Minify printed JavaScript: remove layout and comments and shorten local bindings where scope analysis is sound.
use src.core.model
use src.emit.lowering
use src.emit.names
use src.emit.printer
use src.parser.parser

const kind_word = 0
const kind_number = 1
const kind_punct = 2
const kind_literal = 3

type Token = {text: Str, kind: Int, newline: Bool}
type Compaction = {code: Str, words: Set[Str]}

# Longest first so a scan picks the longest punctuator that matches at a position.
const punctuators = [
  ">>>=", "...", "===", "!==", ">>>", "<<=", ">>=", "&&=", "||=", "??=", "**=",
  "=>", "==", "!=", "<=", ">=", "&&", "||", "??", "?.", "++", "--", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=", "<<", ">>", "**",
  "{", "}", "(", ")", "[", "]", ";", ",", "<", ">", "+", "-", "*", "/", "%", "&", "|", "^", "!", "~", "?", ":", "=", ".", "#",
]

const expression_keywords = [
  "return", "typeof", "instanceof", "in", "of", "new", "delete", "void", "throw", "case", "do", "else", "yield", "await", "default", "extends", "export",
]

const line_sensitive = ["return", "throw", "break", "continue", "yield", "async"]

const reserved_words = [
  "break", "case", "catch", "class", "const", "continue", "debugger", "default", "delete", "do", "else", "enum", "export", "extends", "false", "finally",
  "for", "function", "if", "import", "in", "instanceof", "new", "null", "return", "super", "switch", "this", "throw", "true", "try", "typeof", "var", "void",
  "while", "with", "yield", "let", "static", "implements", "interface", "package", "private", "protected", "public", "await", "async", "of", "arguments", "eval",
]

pure ascii_digit(byte: Int) -> Bool {
  byte >= 48 and byte <= 57
}

pure word_start_byte(byte: Int) -> Bool {
  (byte >= 97 and byte <= 122) or (byte >= 65 and byte <= 90) or byte == 95 or byte == 36 or byte >= 128
}

pure word_part_byte(byte: Int) -> Bool {
  word_start_byte(byte) or ascii_digit(byte)
}

pure regex_follows(previous: Str, kind: Int) -> Bool {
  return true when previous == ""
  return false when kind == kind_literal or kind == kind_number
  return previous in expression_keywords when kind == kind_word
  !(previous in [")", "]", "}", "++", "--"])
}

pure scan_string_at(text: Str, at: Int, limit: Int) -> Int {
  let quote = text.byte_at(at) ?? -1
  var i = at + 1
  while i < limit {
    let b = text.byte_at(i) ?? -1
    return i + 1 when b == quote
    if b == 92 {
      return -1 when i + 1 >= limit
      i += 2
      if b == 92 and i - 1 < limit and (text.byte_at(i - 1) ?? -1) == 13 and i < limit and (text.byte_at(i) ?? -1) == 10 { i += 1 }
      continue
    }
    return -1 when b == 10 or b == 13
    i += 1
  }
  -1
}

pure scan_regex_at(text: Str, at: Int, limit: Int) -> Int {
  var i = at + 1
  var in_class = false
  while i < limit {
    let b = text.byte_at(i) ?? -1
    return -1 when b == 10 or b == 13
    if b == 92 {
      return -1 when i + 1 >= limit
      i += 2
      continue
    }
    if b == 91 { in_class = true } else if b == 93 { in_class = false } else if b == 47 and !in_class {
      i += 1
      while i < limit and word_part_byte(text.byte_at(i) ?? -1) { i += 1 }
      return i
    }
    i += 1
  }
  -1
}

pure scan_template_at(text: Str, at: Int, limit: Int) -> Int {
  var i = at + 1
  while i < limit {
    let b = text.byte_at(i) ?? -1
    return i + 1 when b == 96
    if b == 92 {
      return -1 when i + 1 >= limit
      i += 2
      continue
    }
    if b == 36 and i + 1 < limit and (text.byte_at(i + 1) ?? -1) == 123 {
      let resumed = skip_substitution(text, i + 2, limit)
      return -1 when resumed < 0
      i = resumed
      continue
    }
    i += 1
  }
  -1
}

pure scan_number_at(text: Str, at: Int, limit: Int) -> Int {
  var i = at
  let first = text.byte_at(i) ?? -1
  if first == 48 and i + 1 < limit {
    let next = text.byte_at(i + 1) ?? -1
    if next == 120 or next == 88 or next == 98 or next == 66 or next == 111 or next == 79 {
      i += 2
      while i < limit and word_part_byte(text.byte_at(i) ?? -1) { i += 1 }
      return i
    }
  }
  var dot = false
  while i < limit {
    let b = text.byte_at(i) ?? -1
    if ascii_digit(b) or b == 95 { i += 1; continue }
    if b == 46 {
      break when dot
      dot = true
      i += 1
      continue
    }
    if b == 101 or b == 69 {
      let after = if i + 1 < limit { text.byte_at(i + 1) ?? -1 } else { -1 }
      if after == 43 or after == 45 { i += 2 } else { i += 1 }
      continue
    }
    if b == 110 { i += 1 }
    break
  }
  i
}

pure skip_substitution(text: Str, at: Int, limit: Int) -> Int {
  var i = at
  var depth = 1
  var previous = ""
  var previous_kind = kind_punct
  while i < limit {
    let b = text.byte_at(i) ?? -1
    if b == 32 or b == 9 or b == 10 or b == 13 or b == 11 or b == 12 { i += 1; continue }
    if b == 47 {
      let next = if i + 1 < limit { text.byte_at(i + 1) ?? -1 } else { -1 }
      if next == 47 {
        i += 2
        while i < limit and (text.byte_at(i) ?? -1) != 10 and (text.byte_at(i) ?? -1) != 13 { i += 1 }
        continue
      }
      if next == 42 {
        let rest = text.byte_slice(i + 2, limit - i - 2)
        guard let close = rest.find("*/") else { return -1 }
        i = i + 2 + close + 2
        continue
      }
      if regex_follows(previous, previous_kind) {
        let end = scan_regex_at(text, i, limit)
        return -1 when end < 0
        i = end
        previous = ""
        previous_kind = kind_literal
        continue
      }
      i += 1
      previous = "/"
      previous_kind = kind_punct
      continue
    }
    if b == 39 or b == 34 {
      let end = scan_string_at(text, i, limit)
      return -1 when end < 0
      i = end
      previous = ""
      previous_kind = kind_literal
      continue
    }
    if b == 96 {
      let end = scan_template_at(text, i, limit)
      return -1 when end < 0
      i = end
      previous = ""
      previous_kind = kind_literal
      continue
    }
    if word_start_byte(b) {
      let start = i
      i += 1
      while i < limit and word_part_byte(text.byte_at(i) ?? -1) { i += 1 }
      previous = text.byte_slice(start, i - start)
      previous_kind = kind_word
      continue
    }
    if ascii_digit(b) or (b == 46 and i + 1 < limit and ascii_digit(text.byte_at(i + 1) ?? -1)) {
      i = scan_number_at(text, i, limit)
      previous = ""
      previous_kind = kind_number
      continue
    }
    if b == 123 {
      depth += 1
      i += 1
      previous = "{"
      previous_kind = kind_punct
      continue
    }
    if b == 125 {
      depth -= 1
      i += 1
      return i when depth == 0
      previous = "}"
      previous_kind = kind_punct
      continue
    }
    i += 1
    previous = text.byte_slice(i - 1, 1)
    previous_kind = kind_punct
  }
  -1
}

# Identifiers in the substitutions of a template token, not in its literal text.
pure template_words(text: Str) -> List[Str] {
  let limit = text.byte_len()
  let stop = if text.ends_with("`") { limit - 1 } else { limit }
  var i = 1
  let out: List[Str] = collect {
    while i < stop {
      let b = text.byte_at(i) ?? -1
      if b == 92 {
        i += 2
        continue
      }

      if b == 36 and i + 1 < stop and (text.byte_at(i + 1) ?? -1) == 123 {
        var depth = 1
        var j = i + 2
        var quote = 0
        while j < stop and depth > 0 {
          let c = text.byte_at(j) ?? -1
          if c == 92 {
            j += 2
            continue
          }

          if quote != 0 {
            if c == quote { quote = 0 }
            j += 1
            continue
          }

          if c == 39 or c == 34 or c == 96 {
            quote = c
            j += 1
            continue
          }

          if c == 123 { depth += 1 } else if c == 125 { depth -= 1 }
          j += 1
        }

        let inner = text.byte_slice(i + 2, j - i - 3)
        guard let nested = tokenize(inner) else { return ["eval"] }
        for token in nested {
          if token.kind == kind_word {
            yield token.text
          } else if token.kind == kind_literal and token.text.starts_with("`") {
            yield @template_words(token.text)
          }
        }

        i = j
        continue
      }

      i += 1
    }
  }
  out
}

pure tokenize(text: Str) -> List[Token]? {
  let limit = text.byte_len()
  var i = 0
  var previous = ""
  var previous_kind = kind_punct
  var newline = false
  let out: List[Token] = collect {
    while i < limit {
      let b = text.byte_at(i) ?? -1
      if b == 32 or b == 9 or b == 11 or b == 12 { i += 1; continue }
      if b == 10 or b == 13 { newline = true; i += 1; continue }
      if b == 47 {
        let next = if i + 1 < limit { text.byte_at(i + 1) ?? -1 } else { -1 }
        if next == 47 {
          i += 2
          while i < limit and (text.byte_at(i) ?? -1) != 10 and (text.byte_at(i) ?? -1) != 13 { i += 1 }
          continue
        }
        if next == 42 {
          let rest = text.byte_slice(i + 2, limit - i - 2)
          guard let close = rest.find("*/") else { return null }
          if "\n" in rest.byte_slice(0, close) or "\r" in rest.byte_slice(0, close) { newline = true }
          i = i + 2 + close + 2
          continue
        }
      }
      if b == 39 or b == 34 {
        let end = scan_string_at(text, i, limit)
        return null when end < 0
        let token = Token(text: text.byte_slice(i, end - i), kind: kind_literal, newline:)
        yield token
        previous = token.text
        previous_kind = kind_literal
        newline = false
        i = end
        continue
      }
      if b == 96 {
        let end = scan_template_at(text, i, limit)
        return null when end < 0
        let token = Token(text: text.byte_slice(i, end - i), kind: kind_literal, newline:)
        yield token
        previous = token.text
        previous_kind = kind_literal
        newline = false
        i = end
        continue
      }
      if b == 47 and regex_follows(previous, previous_kind) {
        let end = scan_regex_at(text, i, limit)
        return null when end < 0
        let token = Token(text: text.byte_slice(i, end - i), kind: kind_literal, newline:)
        yield token
        previous = token.text
        previous_kind = kind_literal
        newline = false
        i = end
        continue
      }
      if word_start_byte(b) {
        var end = i + 1
        while end < limit and word_part_byte(text.byte_at(end) ?? -1) { end += 1 }
        let token = Token(text: text.byte_slice(i, end - i), kind: kind_word, newline:)
        yield token
        previous = token.text
        previous_kind = kind_word
        newline = false
        i = end
        continue
      }
      if ascii_digit(b) or (b == 46 and i + 1 < limit and ascii_digit(text.byte_at(i + 1) ?? -1)) {
        let end = scan_number_at(text, i, limit)
        let token = Token(text: text.byte_slice(i, end - i), kind: kind_number, newline:)
        yield token
        previous = token.text
        previous_kind = kind_number
        newline = false
        i = end
        continue
      }
      var matched = ""
      for candidate in punctuators {
        if candidate.byte_len() <= matched.byte_len() or i + candidate.byte_len() > limit { continue }
        if candidate == "?." and i + 2 < limit and ascii_digit(text.byte_at(i + 2) ?? -1) { continue }
        var same = true
        for index in range(candidate.byte_len()) {
          if (text.byte_at(i + index) ?? -1) != (candidate.byte_at(index) ?? -2) { same = false }
        }
        if same { matched = candidate }
      }
      return null when matched == ""
      let token = Token(text: matched, kind: kind_punct, newline:)
      yield token
      previous = matched
      previous_kind = kind_punct
      newline = false
      i += matched.byte_len()
    }
  }
  out
}

pure needs_space(previous: Token, next: Token) -> Bool {
  let text_a = previous.text
  let text_b = next.text
  let last = text_a.byte_at(text_a.byte_len() - 1) ?? -1
  let first = text_b.byte_at(0) ?? -1
  return true when word_part_byte(last) and (word_start_byte(first) or ascii_digit(first))
  return true when text_a == "+" and first == 43
  return true when text_a == "-" and first == 45
  return true when text_a == "/" and (first == 47 or first == 42)
  return true when text_a == "?" and first == 46
  return true when previous.kind == kind_number and first == 46
  if previous.kind == kind_literal and text_a.starts_with("/") and (word_start_byte(first) or ascii_digit(first)) { return true }
  if text_a == "<" and text_b.byte_len() >= 3 and text_b.byte_at(0) == 33 and text_b.byte_at(1) == 45 and text_b.byte_at(2) == 45 { return true }
  false
}

pure identifier_text(text: Str) -> Bool {
  return false when text == "" or reserved_word(text)
  return false unless word_start_byte(text.byte_at(0) ?? -1)
  for index in range(text.byte_len()) {
    return false unless word_part_byte(text.byte_at(index) ?? -1)
  }
  true
}

# Drop a trailing comma in a list, the parentheses of a one-parameter arrow, and a semicolon a word, number or literal ends before a closing brace.
pure arrow_prefix_safe(before: Str) -> Bool {
  before in ["", "(", "[", "{", ",", ";", ":", "?", "=", "=>", "return", "throw", "yield", "..."]
}

pure simplify(tokens: List[Token]) -> List[Token] {
  var out: List[Token] = []
  var index = 0
  let count = tokens.len()
  while index < count {
    let token = tokens[index]
    if token.text == "," and index + 1 < count and tokens[index + 1].text in ["}", "]"] and !out.is_empty() {
      let before = out[-1]
      if before.text not in [",", "[", "{"] {
        index += 1
        continue
      }
    }
    if token.text == ";" and index + 1 < count and tokens[index + 1].text == "}" and !out.is_empty() {
      let before = out[-1]
      if before.kind == kind_word or before.kind == kind_number or before.kind == kind_literal or before.text == "]" {
        index += 1
        continue
      }
    }
    if token.text == "(" and index + 3 < count and tokens[index + 3].text == "=>" and tokens[index + 2].text == ")" and tokens[index + 1].kind == kind_word and identifier_text(tokens[index + 1].text) {
      let before = if out.is_empty() { "" } else { out[-1].text }
      if arrow_prefix_safe(before) {
        out += [Token(tokens[index + 1].text, kind_word, token.newline or tokens[index + 1].newline)]
        out += [tokens[index + 3]]
        index += 4
        continue
      }
    }
    out += [token]
    index += 1
  }
  out
}

pure joined(tokens: List[Token]) -> Str {
  var code = ""
  var first_token = true
  var previous = Token("", kind_punct, false)
  for token in simplify(tokens) {
    if !first_token {
      if token.newline and previous.text in line_sensitive {
        code += "\n"
      } else if token.newline and token.text in ["++", "--"] {
        code += "\n"
      } else if needs_space(previous, token) {
        code += " "
      }
    }
    code += token.text
    previous = token
    first_token = false
  }
  code
}

pure compaction(tokens: List[Token]) -> Compaction {
  var words: Set[Str] = set.empty()
  for token in tokens {
    if token.kind == kind_word {
      words = words.add(token.text)
    } else if token.kind == kind_literal and token.text.starts_with("`") {
      for word in template_words(token.text) { words = words.add(word) }
    }
  }
  Compaction(code: joined(tokens), words:)
}

## Remove layout and comments from printed JavaScript: the token stream is kept, and a space or newline separates tokens only where removing it would join them. Text that does not tokenize is returned unchanged.
export pure compact(code: Str) -> Str {
  guard let tokens = tokenize(code) else { return code }
  joined(tokens)
}

type Level = {names: Map[Str], next: Int, guard: Set[Str], boundary: Bool}
type RState = {scopes: List[Level], reserved: Set[Str], dry: Bool}
type EOut = {state: RState, value: model.ValueExpression}
type FOut = {state: RState, function: model.FunctionValue}
type SOut = {state: RState, statement: model.FunctionStatement}
type LOut = {state: RState, statements: List[model.FunctionStatement]}
type POut = {state: RState, pattern: model.Pattern}
type SuiteOut = {state: RState, suite: model.Suite}
type KOut = {state: RState, declaration: model.ClassImplementation}
type DOut = {state: RState, declarators: List[model.Declarator]}
type OOut = {state: RState, element: model.ObjectElement}
type VOut = {state: RState, items: List[model.ValueExpression]}
type SpOut = {state: RState, spans: List[model.TemplateValueSpan]}
type MOut = {state: RState, statement: model.Statement}

pure reserved_word(name: Str) -> Bool {
  name in reserved_words
}

pure name_at(n: Int) -> Str {
  let firsts = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_$"
  let rests = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_$"
  var index = n
  var text = firsts.byte_slice(index % 54, 1)
  index = index / 54
  while index > 0 {
    index -= 1
    text += rests.byte_slice(index % 64, 1)
    index = index / 64
  }
  text
}

pure visible(state: RState, candidate: Str) -> Bool {
  var index = state.scopes.len() - 1
  while index >= 0 {
    let level = state.scopes[index]
    return true when candidate in level.guard
    for name in level.names.keys() {
      return true when level.names[name] == candidate
    }
    return false when level.boundary
    index -= 1
  }
  false
}

pure lookup(state: RState, name: Str) -> Str {
  var index = state.scopes.len() - 1
  while index >= 0 {
    let names = state.scopes[index].names
    return names[name] when name in names
    index -= 1
  }
  name
}

pure bound(state: RState, name: Str) -> Bool {
  for level in state.scopes {
    return true when name in level.names
  }
  false
}

pure reserve_read(state: RState, name: Str) -> RState {
  return state unless state.dry
  return state when bound(state, name)
  var next = state
  next.reserved = next.reserved.add(name)
  next
}

pure bind_current(state: RState, name: Str, pinned: Bool) -> RState {
  var next = state
  let index = next.scopes.len() - 1
  var level = next.scopes[index]
  if pinned or name == "arguments" or index == 0 {
    level.names[name] = name
    next.reserved = next.reserved.add(name)
  } else if name not in level.names {
    if next.dry {
      level.names[name] = name
    } else {
      var probe = level.next
      var candidate = name_at(probe)
      while candidate in next.reserved or reserved_word(candidate) or visible(next, candidate) {
        probe += 1
        candidate = name_at(probe)
      }
      level.next = probe + 1
      level.names[name] = candidate
    }
  }
  next.scopes[index] = level
  next
}

pure push_scope(state: RState) -> RState {
  var next = state
  let inherited: Set[Str] = if next.scopes.is_empty() { set.empty() } else { next.scopes[-1].guard }
  next.scopes += [Level({}, 0, inherited, false)]
  next
}

pure function_guard(state: RState, free: List[Str]) -> Set[Str] {
  var blocked: Set[Str] = set.empty()
  for level in state.scopes {
    for name in level.names.keys() {
      blocked = blocked.add(level.names[name]) when name in free
    }
  }
  blocked
}

pure push_function_scope(state: RState, free: List[Str]) -> RState {
  var next = state
  let blocked = function_guard(state, free)
  next.scopes += [Level({}, 0, blocked, true)]
  next
}

pure pop_scope(state: RState) -> RState {
  var next = state
  next.scopes = next.scopes[0..next.scopes.len() - 1]
  next
}

pure function_like(value: model.ValueExpression?) -> Bool {
  guard let inner = value else { return false }
  inner is .FunctionExpression(_) or inner is .ClassExpression(_, _)
}

pure pattern_bindings(pattern: model.Pattern) -> List[Str] {
  if let .NamePattern(name) = pattern { return [name] }
  if let .ObjectPattern(properties, _) = pattern {
    return collect {
      for property in properties { yield @pattern_bindings(property.target) }
    }
  }
  if let .ArrayPattern(elements, _) = pattern {
    return collect {
      for element in elements {
        if let target = element.target { yield @pattern_bindings(target) }
      }
    }
  }
  []
}

pure declarator_names(declarators: List[model.Declarator]) -> List[Str] {
  collect {
    for item in declarators { yield @pattern_bindings(item.target) }
  }
}

pure declare_pattern(state: RState, pattern: model.Pattern, pinned: Bool) -> RState {
  var next = state
  if let .NamePattern(name) = pattern { return bind_current(next, name, pinned) }
  if let .ObjectPattern(properties, _) = pattern {
    for property in properties {
      next = declare_pattern(next, property.target, pinned or function_like(property.fallback))
    }
    return next
  }
  if let .ArrayPattern(elements, _) = pattern {
    for element in elements {
      if let target = element.target {
        next = declare_pattern(next, target, pinned or function_like(element.fallback))
      }
    }
    return next
  }
  next
}

pure vars_in_statement(item: model.FunctionStatement) -> List[Str] {
  if let .Declaration(binding, declarators) = item {
    return declarator_names(declarators) when binding == .Var
    return []
  }
  if let .ForLoop(init, _, _, contents) = item {
    let out: List[Str] = collect {
      if let clause = init {
        if let .InitDeclaration(binding, declarators) = clause {
          yield @declarator_names(declarators) when binding == .Var
        }
      }
      yield @collect_vars(contents.statements)
    }
    return out
  }
  if let .ForEach(_, target, _, contents) = item {
    let out: List[Str] = collect {
      if let .Declared(binding, declarators) = target {
        yield @declarator_names(declarators) when binding == .Var
      }
      yield @collect_vars(contents.statements)
    }
    return out
  }
  if let .IfElse(_, consequent, alternative) = item { return collect_vars(consequent.statements) + collect_vars(alternative.statements) }
  if let .Conditional(_, suite) = item { return collect_vars(suite.statements) }
  if let .While(_, contents) = item { return collect_vars(contents.statements) }
  if let .DoWhile(contents, _) = item { return collect_vars(contents.statements) }
  if let .Try(attempt, handler, cleanup) = item {
    var out = collect_vars(attempt.statements)
    if let clause = handler { out += collect_vars(clause.body.statements) }
    if let final = cleanup { out += collect_vars(final.statements) }
    return out
  }
  if let .Switch(_, contents) = item { return collect_vars(contents) }
  if let .NestedBlock(suite) = item { return collect_vars(suite.statements) }
  if let .Labeled(_, inner) = item { return collect_vars(inner) }
  []
}

pure collect_vars(statements: List[model.FunctionStatement]) -> List[Str] {
  let out: List[Str] = collect {
    for item in statements { yield @vars_in_statement(item) }
  }
  out
}

pure declare_statement(state: RState, item: model.FunctionStatement, functions: Bool) -> RState? {
  if let .Declaration(binding, declarators) = item {
    return state when binding == .Var
    var next = state
    for declarator in declarators {
      next = declare_pattern(next, declarator.target, function_like(declarator.initializer))
    }
    return next
  }
  if let .LocalFunction(function) = item {
    guard functions else { return null }
    return bind_current(state, function.name, true)
  }
  if let .LocalClass(name, _) = item { return bind_current(state, name, true) }
  if let .Labeled(_, inner) = item {
    var next = state
    for child in inner {
      guard let after = declare_statement(next, child, functions) else { return null }
      next = after
    }
    return next
  }
  state
}

pure declare_suite(state: RState, statements: List[model.FunctionStatement], functions: Bool) -> RState? {
  var next = state
  for item in statements {
    guard let after = declare_statement(next, item, functions) else { return null }
    next = after
  }
  next
}

pure walk_value(state: RState, value: model.ValueExpression) -> EOut? {
  match value {
    model.ReadName(name) => EOut(reserve_read(state, name), .ReadName(lookup(state, name))),
    model.Scalar(_) => EOut(state, value),
    model.AsExpression(inner, annotation) => {
      guard let out = walk_value(state, inner) else { return null }
      EOut(out.state, .AsExpression(out.value, annotation))
    }
    model.Negate(inner) => {
      guard let out = walk_value(state, inner) else { return null }
      EOut(out.state, .Negate(out.value))
    }
    model.TypeOfValue(inner) => {
      guard let out = walk_value(state, inner) else { return null }
      EOut(out.state, .TypeOfValue(out.value))
    }
    model.PropertyAccess(receiver, member) => {
      guard let out = walk_value(state, receiver) else { return null }
      EOut(out.state, .PropertyAccess(out.value, member))
    }
    model.ParenthesizedValue(inner) => {
      guard let out = walk_value(state, inner) else { return null }
      EOut(out.state, .ParenthesizedValue(out.value))
    }
    model.Binary(left, operator, right) => {
      guard let first = walk_value(state, left) else { return null }
      guard let second = walk_value(first.state, right) else { return null }
      EOut(second.state, .Binary(first.value, operator, second.value))
    }
    model.ObjectLiteral(elements, layout) => {
      var next = state
      let out: List[model.ObjectElement] = collect {
        for element in elements {
          guard let mapped = walk_element(next, element) else { return null }
          next = mapped.state
          yield mapped.element
        }
      }
      EOut(next, .ObjectLiteral(out, layout))
    }
    model.Indexed(receiver, index) => {
      guard let first = walk_value(state, receiver) else { return null }
      guard let second = walk_value(first.state, index) else { return null }
      EOut(second.state, .Indexed(first.value, second.value))
    }
    model.Construct(callee, arguments) => {
      guard let first = walk_value(state, callee) else { return null }
      guard let list = arguments else { return EOut(first.state, .Construct(first.value, null)) }
      guard let second = walk_values(first.state, list) else { return null }
      EOut(second.state, .Construct(first.value, second.items))
    }
    model.Apply(callee, arguments) => {
      guard let first = walk_value(state, callee) else { return null }
      guard let second = walk_values(first.state, arguments) else { return null }
      EOut(second.state, .Apply(first.value, second.items))
    }
    model.ArrayLiteral(items, layout) => {
      guard let out = walk_values(state, items) else { return null }
      EOut(out.state, .ArrayLiteral(out.items, layout))
    }
    model.NonNull(inner) => {
      guard let out = walk_value(state, inner) else { return null }
      EOut(out.state, .NonNull(out.value))
    }
    model.FunctionExpression(function) => {
      guard let out = walk_function(state, function) else { return null }
      EOut(out.state, .FunctionExpression(out.function))
    }
    model.Assignment(target, operator, right) => {
      guard let first = walk_target(state, target) else { return null }
      let renamed = if let .ReadName(before) = target { if let .ReadName(after) = first.value { before != after } else { false } } else { false }
      return null when renamed and function_like(right)
      guard let second = walk_value(first.state, right) else { return null }
      EOut(second.state, .Assignment(first.value, operator, second.value))
    }
    model.Update(inner, operator) => {
      guard let out = walk_target(state, inner) else { return null }
      EOut(out.state, .Update(out.value, operator))
    }
    model.DeleteValue(inner) => {
      guard let out = walk_value(state, inner) else { return null }
      EOut(out.state, .DeleteValue(out.value))
    }
    model.Ternary(test, consequent, alternate) => {
      guard let first = walk_value(state, test) else { return null }
      guard let second = walk_value(first.state, consequent) else { return null }
      guard let third = walk_value(second.state, alternate) else { return null }
      EOut(third.state, .Ternary(first.value, second.value, third.value))
    }
    model.NewTarget => EOut(state, value),
    model.InvalidNewMeta(_) => null,
    model.TemplateValue(head, spans) => {
      guard let out = walk_spans(state, spans) else { return null }
      EOut(out.state, .TemplateValue(head, out.spans))
    }
    model.Unary(operator, inner) => {
      guard let out = walk_value(state, inner) else { return null }
      EOut(out.state, .Unary(operator, out.value))
    }
    model.PrefixUpdate(operator, inner) => {
      guard let out = walk_target(state, inner) else { return null }
      EOut(out.state, .PrefixUpdate(operator, out.value))
    }
    model.Sequence(left, right) => {
      guard let first = walk_value(state, left) else { return null }
      guard let second = walk_value(first.state, right) else { return null }
      EOut(second.state, .Sequence(first.value, second.value))
    }
    model.OptionalAccess(receiver, member) => {
      guard let out = walk_value(state, receiver) else { return null }
      EOut(out.state, .OptionalAccess(out.value, member))
    }
    model.OptionalIndex(receiver, index) => {
      guard let first = walk_value(state, receiver) else { return null }
      guard let second = walk_value(first.state, index) else { return null }
      EOut(second.state, .OptionalIndex(first.value, second.value))
    }
    model.OptionalCall(callee, arguments) => {
      guard let first = walk_value(state, callee) else { return null }
      guard let second = walk_values(first.state, arguments) else { return null }
      EOut(second.state, .OptionalCall(first.value, second.items))
    }
    model.SpreadValue(inner) => {
      guard let out = walk_value(state, inner) else { return null }
      EOut(out.state, .SpreadValue(out.value))
    }
    model.AwaitValue(inner) => {
      guard let out = walk_value(state, inner) else { return null }
      EOut(out.state, .AwaitValue(out.value))
    }
    model.RegularExpression(_) => EOut(state, value),
    model.ClassExpression(name, declaration) => {
      guard let out = walk_class(state, name, declaration) else { return null }
      EOut(out.state, .ClassExpression(name, out.declaration))
    }
    model.TaggedTemplate(tag, head, spans) => {
      guard let first = walk_value(state, tag) else { return null }
      guard let second = walk_spans(first.state, spans) else { return null }
      EOut(second.state, .TaggedTemplate(first.value, head, second.spans))
    }
    model.Omitted => EOut(state, value),
    model.ImportMeta => EOut(state, value),
    model.InvalidImportMeta(_) => null,
    model.ImportCall(phase, arguments) => {
      guard let out = walk_values(state, arguments) else { return null }
      EOut(out.state, .ImportCall(phase, out.items))
    }
    model.YieldValue(operand, delegated) => {
      guard let inner = operand else { return EOut(state, value) }
      guard let out = walk_value(state, inner) else { return null }
      EOut(out.state, .YieldValue(out.value, delegated))
    }
    model.PrivateName(_) => EOut(state, value),
    model.JsxElement(_, _, _) => null,
    model.JsxSelfClosing(_, _) => null,
    model.JsxFragment(_) => null,
  }
}

pure walk_values(state: RState, items: List[model.ValueExpression]) -> VOut? {
  var next = state
  let out: List[model.ValueExpression] = collect {
    for item in items {
      guard let mapped = walk_value(next, item) else { return null }
      next = mapped.state
      yield mapped.value
    }
  }
  VOut(next, out)
}

pure walk_spans(state: RState, spans: List[model.TemplateValueSpan]) -> SpOut? {
  var next = state
  let out: List[model.TemplateValueSpan] = collect {
    for span in spans {
      guard let mapped = walk_value(next, span.value) else { return null }
      next = mapped.state
      yield model.TemplateValueSpan(mapped.value, span.literal)
    }
  }
  SpOut(next, out)
}

pure walk_target(state: RState, target: model.ValueExpression) -> EOut? {
  if let .ReadName(name) = target { return EOut(reserve_read(state, name), .ReadName(lookup(state, name))) }
  if let .PropertyAccess(receiver, member) = target {
    guard let out = walk_value(state, receiver) else { return null }
    return EOut(out.state, .PropertyAccess(out.value, member))
  }
  if let .Indexed(receiver, index) = target {
    guard let first = walk_value(state, receiver) else { return null }
    guard let second = walk_value(first.state, index) else { return null }
    return EOut(second.state, .Indexed(first.value, second.value))
  }
  if let .ParenthesizedValue(inner) = target {
    guard let out = walk_target(state, inner) else { return null }
    return EOut(out.state, .ParenthesizedValue(out.value))
  }
  null
}

pure walk_element(state: RState, element: model.ObjectElement) -> OOut? {
  var next = state
  var out = element
  if let computed = element.computed {
    guard let mapped = walk_value(next, computed) else { return null }
    out.computed = mapped.value
    next = mapped.state
  }
  return null when element.fallback != null
  if let initializer = element.initializer {
    guard let mapped = walk_value(next, initializer) else { return null }
    out.initializer = mapped.value
    next = mapped.state
    return OOut(state: next, element: out)
  }
  return null when element.name == "" or element.computed != null or element.written != ""
  next = reserve_read(next, element.name)
  let renamed = lookup(next, element.name)
  return OOut(state: next, element: out) when renamed == element.name
  out.initializer = .ReadName(renamed)
  OOut(state: next, element: out)
}

pure walk_pattern(state: RState, pattern: model.Pattern) -> POut? {
  if let .NamePattern(name) = pattern { return POut(state, .NamePattern(lookup(state, name))) }
  if let .ObjectPattern(properties, trailing) = pattern {
    var next = state
    let out: List[model.PatternProperty] = collect {
      for property in properties {
        var mapped = property
        if let computed = property.computed {
          guard let walked = walk_value(next, computed) else { return null }
          mapped.computed = walked.value
          next = walked.state
        }
        if let fallback = property.fallback {
          guard let walked = walk_value(next, fallback) else { return null }
          mapped.fallback = walked.value
          next = walked.state
        }
        guard let target = walk_pattern(next, property.target) else { return null }
        mapped.target = target.pattern
        next = target.state
        yield mapped
      }
    }
    return POut(next, .ObjectPattern(out, trailing))
  }
  if let .ArrayPattern(elements, trailing) = pattern {
    var next = state
    let out: List[model.PatternElement] = collect {
      for element in elements {
        var mapped = element
        if let fallback = element.fallback {
          guard let walked = walk_value(next, fallback) else { return null }
          mapped.fallback = walked.value
          next = walked.state
        }
        if let target = element.target {
          guard let walked = walk_pattern(next, target) else { return null }
          mapped.target = walked.pattern
          next = walked.state
        }
        yield mapped
      }
    }
    return POut(next, .ArrayPattern(out, trailing))
  }
  null
}

pure walk_declarators(state: RState, declarators: List[model.Declarator]) -> DOut? {
  var next = state
  let out: List[model.Declarator] = collect {
    for item in declarators {
      var mapped = item
      if let initializer = item.initializer {
        guard let walked = walk_value(next, initializer) else { return null }
        mapped.initializer = walked.value
        next = walked.state
      }
      guard let target = walk_pattern(next, item.target) else { return null }
      mapped.target = target.pattern
      next = target.state
      yield mapped
    }
  }
  DOut(next, out)
}

pure walk_function(state: RState, function: model.FunctionValue) -> FOut? {
  var next = push_function_scope(state, names.function_names(function))
  if function.name != "" and (function.form == .ExpressionForm or function.form == .DeclarationForm) {
    next = bind_current(next, function.name, true)
  }
  for input in function.parameters {
    continue when input.kind == .ThisParameter
    return null unless input.decorators.is_empty()
    next = declare_pattern(next, input.target, false)
  }
  if let .ArrowBlock(suite) = function.body {
    for name in collect_vars(suite.statements) { next = bind_current(next, name, false) }
    guard let declared = declare_suite(next, suite.statements, functions: true) else { return null }
    next = declared
  }
  var parameters: List[model.ParameterBinding] = []
  for input in function.parameters {
    var mapped = input
    if let fallback = input.fallback {
      guard let walked = walk_value(next, fallback) else { return null }
      mapped.fallback = walked.value
      next = walked.state
    }
    guard let target = walk_pattern(next, input.target) else { return null }
    mapped.target = target.pattern
    next = target.state
    parameters += [mapped]
  }
  var out = function
  out.parameters = parameters
  if let .ArrowBlock(suite) = function.body {
    guard let walked = walk_statements_list(next, suite.statements) else { return null }
    next = walked.state
    var body = suite
    body.statements = walked.statements
    out.body = .ArrowBlock(body)
  } else if let .Concise(expression) = function.body {
    guard let walked = walk_value(next, expression) else { return null }
    next = walked.state
    out.body = .Concise(walked.value)
  } else {
    return null
  }
  next = pop_scope(next)
  FOut(state: next, function: out)
}

pure walk_class(state: RState, name: Str, declaration: model.ClassImplementation) -> KOut? {
  if !declaration.decorators.is_empty() or !declaration.export_decorators.is_empty() or !declaration.heritage.is_empty() { return null }
  var next = push_scope(state)
  if name != "" { next = bind_current(next, name, true) }
  var out = declaration
  if let base = declaration.base {
    guard let walked = walk_value(next, base) else { return null }
    out.base = walked.value
    next = walked.state
  }
  var elements: List[model.ClassElement] = []
  for element in declaration.elements {
    guard element.decorators.is_empty() else { return null }
    var mapped = element
    if let .ComputedName(key) = element.name {
      guard let walked = walk_value(next, key) else { return null }
      mapped.name = .ComputedName(walked.value)
      next = walked.state
    }
    if let .InitializedField(initial) = element.kind {
      if let value = initial {
        guard let walked = walk_value(next, value) else { return null }
        mapped.kind = .InitializedField(walked.value)
        next = walked.state
      }
    } else if let .AccessorField(initial) = element.kind {
      if let value = initial {
        guard let walked = walk_value(next, value) else { return null }
        mapped.kind = .AccessorField(walked.value)
        next = walked.state
      }
    } else if let .InstanceMethod(function) = element.kind {
      guard let walked = walk_function(next, function) else { return null }
      mapped.kind = .InstanceMethod(walked.function)
      next = walked.state
    } else if let .GetAccessor(function) = element.kind {
      guard let walked = walk_function(next, function) else { return null }
      mapped.kind = .GetAccessor(walked.function)
      next = walked.state
    } else if let .SetAccessor(function) = element.kind {
      guard let walked = walk_function(next, function) else { return null }
      mapped.kind = .SetAccessor(walked.function)
      next = walked.state
    } else if let .ConstructorBody(function) = element.kind {
      guard let walked = walk_function(next, function) else { return null }
      mapped.kind = .ConstructorBody(walked.function)
      next = walked.state
    } else if let .StaticBlock(suite) = element.kind {
      next = push_function_scope(next, names.block_names(suite.statements))
      for item in collect_vars(suite.statements) { next = bind_current(next, item, false) }
      guard let declared = declare_suite(next, suite.statements, functions: true) else { return null }
      next = declared
      guard let walked = walk_statements_list(next, suite.statements) else { return null }
      next = pop_scope(walked.state)
      var body = suite
      body.statements = walked.statements
      mapped.kind = .StaticBlock(body)
    } else if element.kind == .EmptyMember {
      mapped.kind = .EmptyMember
    } else {
      return null
    }
    elements += [mapped]
  }
  out.elements = elements
  next = pop_scope(next)
  KOut(state: next, declaration: out)
}

pure walk_statements_list(state: RState, statements: List[model.FunctionStatement]) -> LOut? {
  var next = state
  let out: List[model.FunctionStatement] = collect {
    for item in statements {
      guard let walked = walk_statement(next, item) else { return null }
      next = walked.state
      yield walked.statement
    }
  }
  LOut(next, out)
}

pure walk_suite(state: RState, suite: model.Suite, functions: Bool) -> SuiteOut? {
  if suite.bare {
    guard let walked = walk_statements_list(state, suite.statements) else { return null }
    var out = suite
    out.statements = walked.statements
    return SuiteOut(state: walked.state, suite: out)
  }
  var next = push_scope(state)
  guard let declared = declare_suite(next, suite.statements, functions:) else { return null }
  next = declared
  guard let walked = walk_statements_list(next, suite.statements) else { return null }
  next = pop_scope(walked.state)
  var out = suite
  out.statements = walked.statements
  SuiteOut(state: next, suite: out)
}

pure walk_statement(state: RState, item: model.FunctionStatement) -> SOut? {
  if let .Evaluate(value) = item {
    guard let out = walk_value(state, value) else { return null }
    return SOut(out.state, .Evaluate(out.value))
  }
  if let .Conditional(condition, suite) = item {
    guard let first = walk_value(state, condition) else { return null }
    guard let second = walk_suite(first.state, suite, false) else { return null }
    return SOut(second.state, .Conditional(first.value, second.suite))
  }
  if let .ReturnValue(value) = item {
    guard let out = walk_value(state, value) else { return null }
    return SOut(out.state, .ReturnValue(out.value))
  }
  return SOut(state, item) when item == .ReturnVoid
  if let .ThrowValue(value) = item {
    guard let out = walk_value(state, value) else { return null }
    return SOut(out.state, .ThrowValue(out.value))
  }
  if let .Reassign(name, right) = item {
    let checked = reserve_read(state, name)
    let renamed = lookup(checked, name)
    return null when renamed != name and function_like(right)
    guard let out = walk_value(checked, right) else { return null }
    return SOut(out.state, .Reassign(renamed, out.value))
  }
  if let .Declaration(binding, declarators) = item {
    guard let out = walk_declarators(state, declarators) else { return null }
    return SOut(out.state, .Declaration(binding, out.declarators))
  }
  if let .LocalFunction(function) = item {
    guard let out = walk_function(state, function) else { return null }
    return SOut(out.state, .LocalFunction(out.function))
  }
  if let .LocalClass(name, declaration) = item {
    guard let out = walk_class(state, name, declaration) else { return null }
    return SOut(out.state, .LocalClass(name, out.declaration))
  }
  if let .IfElse(condition, consequent, alternative) = item {
    guard let first = walk_value(state, condition) else { return null }
    guard let second = walk_suite(first.state, consequent, false) else { return null }
    guard let third = walk_suite(second.state, alternative, false) else { return null }
    return SOut(third.state, .IfElse(first.value, second.suite, third.suite))
  }
  if let .While(condition, contents) = item {
    guard let first = walk_value(state, condition) else { return null }
    guard let second = walk_suite(first.state, contents, false) else { return null }
    return SOut(second.state, .While(first.value, second.suite))
  }
  if let .DoWhile(contents, condition) = item {
    guard let first = walk_suite(state, contents, false) else { return null }
    guard let second = walk_value(first.state, condition) else { return null }
    return SOut(second.state, .DoWhile(first.suite, second.value))
  }
  if let .ForLoop(init, condition, update, contents) = item {
    var next = push_scope(state)
    var mappedInit: model.ForInit? = null
    if let clause = init {
      if let .InitDeclaration(binding, declarators) = clause {
        if binding != .Var {
          for declarator in declarators { next = declare_pattern(next, declarator.target, function_like(declarator.initializer)) }
        }
        guard let walked = walk_declarators(next, declarators) else { return null }
        next = walked.state
        mappedInit = .InitDeclaration(binding, walked.declarators)
      } else if let .InitExpression(value) = clause {
        guard let walked = walk_value(next, value) else { return null }
        next = walked.state
        mappedInit = .InitExpression(walked.value)
      }
    }
    var mappedCondition: model.ValueExpression? = null
    if let test = condition {
      guard let walked = walk_value(next, test) else { return null }
      next = walked.state
      mappedCondition = walked.value
    }
    var mappedUpdate: model.ValueExpression? = null
    if let step = update {
      guard let walked = walk_value(next, step) else { return null }
      next = walked.state
      mappedUpdate = walked.value
    }
    guard let walkedSuite = walk_suite(next, contents, false) else { return null }
    next = pop_scope(walkedSuite.state)
    return SOut(next, .ForLoop(mappedInit, mappedCondition, mappedUpdate, walkedSuite.suite))
  }
  if let .ForEach(kind, target, source, contents) = item {
    var next = push_scope(state)
    var mappedTarget: model.ForEachTarget? = null
    if let .Declared(binding, declarators) = target {
      if binding != .Var {
        for declarator in declarators { next = declare_pattern(next, declarator.target, false) }
      }
      guard let walked = walk_declarators(next, declarators) else { return null }
      next = walked.state
      mappedTarget = .Declared(binding, walked.declarators)
    } else if let .Existing(value) = target {
      guard let walked = walk_target(next, value) else { return null }
      next = walked.state
      mappedTarget = .Existing(walked.value)
    }
    guard let chosen = mappedTarget else { return null }
    guard let walkedSource = walk_value(next, source) else { return null }
    next = walkedSource.state
    guard let walkedSuite = walk_suite(next, contents, false) else { return null }
    next = pop_scope(walkedSuite.state)
    return SOut(next, .ForEach(kind, chosen, walkedSource.value, walkedSuite.suite))
  }
  if let .Try(attempt, handler, cleanup) = item {
    guard let tried = walk_suite(state, attempt, false) else { return null }
    var next = tried.state
    var mappedHandler: model.CatchClause? = null
    if let clause = handler {
      guard clause.fallback == null else { return null }
      next = push_scope(next)
      var mapped = clause
      if let binding = clause.binding {
        next = declare_pattern(next, binding, false)
        guard let walked = walk_pattern(next, binding) else { return null }
        mapped.binding = walked.pattern
        next = walked.state
      }
      guard let body = walk_suite(next, clause.body, false) else { return null }
      next = pop_scope(body.state)
      mapped.body = body.suite
      mappedHandler = mapped
    }
    var mappedCleanup: model.Suite? = null
    if let final = cleanup {
      guard let walked = walk_suite(next, final, false) else { return null }
      next = walked.state
      mappedCleanup = walked.suite
    }
    return SOut(next, .Try(tried.suite, mappedHandler, mappedCleanup))
  }
  if let .Switch(subject, contents) = item {
    guard let walkedSubject = walk_value(state, subject) else { return null }
    var next = push_scope(walkedSubject.state)
    guard let declared = declare_suite(next, contents, functions: false) else { return null }
    next = declared
    let out: List[model.FunctionStatement] = collect {
      for entry in contents {
        if let .Case(test) = entry {
          guard let walked = walk_value(next, test) else { return null }
          next = walked.state
          yield .Case(walked.value)
        } else if entry == .DefaultCase {
          yield entry
        } else {
          guard let walked = walk_statement(next, entry) else { return null }
          next = walked.state
          yield walked.statement
        }
      }
    }
    next = pop_scope(next)
    return SOut(next, .Switch(walkedSubject.value, out))
  }
  if let .NestedBlock(suite) = item {
    guard let walked = walk_suite(state, suite, false) else { return null }
    return SOut(walked.state, .NestedBlock(walked.suite))
  }
  if let .Labeled(name, inner) = item {
    guard let walked = walk_statements_list(state, inner) else { return null }
    return SOut(walked.state, .Labeled(name, walked.statements))
  }
  if item == .Break or item == .Continue or item == .EmptyStatement or item == .Debugger or item == .DefaultCase {
    return SOut(state, item)
  }
  if let .BreakTo(_) = item { return SOut(state, item) }
  if let .ContinueTo(_) = item { return SOut(state, item) }
  if let .With(_, _) = item { return null }
  if let .ExportDefaultValue(value) = item {
    guard let out = walk_value(state, value) else { return null }
    return SOut(out.state, .ExportDefaultValue(out.value))
  }
  if let .ExportDefaultFunction(function) = item {
    guard let out = walk_function(state, function) else { return null }
    return SOut(out.state, .ExportDefaultFunction(out.function))
  }
  if let .AnonymousDefaultClass(declaration) = item {
    guard let out = walk_class(state, "", declaration) else { return null }
    return SOut(out.state, .AnonymousDefaultClass(out.declaration))
  }
  if let .Exported(inner) = item {
    guard let out = walk_statement(state, inner) else { return null }
    return SOut(out.state, .Exported(out.statement))
  }
  null
}

pure walk_module_statement(state: RState, item: model.Statement) -> MOut? {
  if let .ModuleStatement(exported, inner) = item.kind {
    guard let walked = walk_statement(state, inner) else { return null }
    var mapped = item
    mapped.kind = .ModuleStatement(exported, walked.statement)
    return MOut(state: walked.state, statement: mapped)
  }
  if let .ExportDefault(expression) = item.kind {
    guard let walked = walk_value(state, expression) else { return null }
    var mapped = item
    mapped.kind = .ExportDefault(walked.value)
    return MOut(state: walked.state, statement: mapped)
  }
  if let .DefaultFunction(function) = item.kind {
    guard let walked = walk_function(state, function) else { return null }
    var mapped = item
    mapped.kind = .DefaultFunction(walked.function)
    return MOut(state: walked.state, statement: mapped)
  }
  if item.kind is .Import(_) or item.kind == .DefaultImport or item.kind == .NamespaceImport or item.kind == .SideEffectImport or item.kind == .Reexport or item.kind == .ExportAll or item.kind == .ModuleMarker or item.kind is .TypeOnly(_) or item.kind is .Constant(_) {
    return MOut(state:, statement: item)
  }
  if item.kind is .Invoke(_) or item.kind == .IdentifierExpression or item.kind == .Print {
    let checked = reserve_read(state, item.name)
    return MOut(state: checked, statement: item) when lookup(checked, item.name) == item.name
    return null
  }
  if item.kind == .LocalExport {
    let checked = reserve_read(state, item.value)
    return MOut(state: checked, statement: item) when lookup(checked, item.value) == item.value
    return null
  }
  null
}

pure unsafe_words(words: Set[Str]) -> Bool {
  "eval" in words or "with" in words or "Function" in words
}

pure walk_program(parsed: model.Parsed, state: RState) -> RState? {
  var next = state
  for item in parsed.statements {
    guard let walked = walk_module_statement(next, item) else { return null }
    next = walked.state
  }
  next
}

pure renamed_program(parsed: model.Parsed, state: RState) -> model.Parsed? {
  var next = state
  let out: List[model.Statement] = collect {
    for item in parsed.statements {
      guard let walked = walk_module_statement(next, item) else { return null }
      next = walked.state
      yield walked.statement
    }
  }
  var result = parsed
  result.statements = out
  result
}

pure rename_program(parsed: model.Parsed) -> model.Parsed? {
  var reserved: Set[Str] = set.empty()
  for word in reserved_words { reserved = reserved.add(word) }
  let blank = RState(scopes: [Level({}, 0, set.empty(), true)], reserved:, dry: true)
  guard let scanned = walk_program(parsed, blank) else { return null }
  let real = RState([Level({}, 0, set.empty(), true)], scanned.reserved, false)
  renamed_program(parsed, real)
}

pure reprint(parsed: model.Parsed) -> Str? {
  if printer.has_module_syntax(parsed) {
    if let Ok(output) = printer.emit(parsed, false, lowering.Bindings(), false) {
      return output.code
    } else {
      return null
    }
  }
  if let Ok(printed) = printer.emit_hoisted(parsed, lowering.Bindings(), true, printer.Slots("", {}, false)) {
    printed.lines.join("\n")
  } else {
    null
  }
}

## Minify printed JavaScript: remove layout and comments, and shorten local bindings when scope analysis is sound. A program with direct eval, with, or the Function constructor keeps every name; a binding whose name observes through Function.prototype.name (a function, arrow or class declaration or initializer, or one assigned a function later) is kept; exported and module-level names are kept; a construct outside the analyzed subset keeps every name. Output that cannot be tokenized or parsed is returned unchanged.
export pure minify(code: Str) -> Str {
  guard let tokens = tokenize(code) else { return code }
  let compacted = compaction(tokens)
  return compacted.code when unsafe_words(compacted.words)
  let parsed = parser.parse(model.Source(id: model.FileId(0), name: "minify.js", text: code))
  return compacted.code unless parsed.diagnostics.is_empty()
  guard let renamed = rename_program(parsed) else { return compacted.code }
  guard let printed = reprint(renamed) else { return compacted.code }
  guard let printed_tokens = tokenize(printed) else { return compacted.code }
  joined(printed_tokens)
}
