##! Global declaration-name environment from parsed or scanned declaration files.
use src.core.model

## Names a program's declaration files make visible as global values and global types, plus the member names the declared standard `Object` and `Function` interfaces give every class instance and constructor.
export type Environment = {values: Map[Bool], types: Map[Bool], object_members: Map[Bool] = {}, function_members: Map[Bool] = {}}

## No global names.
export pure empty() -> Environment {
  Environment(values: {}, types: {})
}

## The union of the names either environment declares.
export pure merge(a: Environment, b: Environment) -> Environment {
  var values = a.values
  for name in b.values.keys() { values[name] = true }
  var types = a.types
  for name in b.types.keys() { types[name] = true }
  var object_members = a.object_members
  for name in b.object_members.keys() { object_members[name] = true }
  var function_members = a.function_members
  for name in b.function_members.keys() { function_members[name] = true }
  Environment(values:, types:, object_members:, function_members:)
}

## An environment from global value and type names; repeated names collapse.
export pure from_lists(values: List[Str], types: List[Str], object_members: List[Str] = [], function_members: List[Str] = []) -> Environment {
  Environment(
    values: {name: true for name in values},
    types: {name: true for name in types},
    object_members: {name: true for name in object_members},
    function_members: {name: true for name in function_members},
  )
}

## Whether a declaration file declares the name as a global value.
export pure value_known(known: Environment, name: Str) -> Bool {
  name in known.values
}

## Whether a declaration file declares the name as a global type.
export pure type_known(known: Environment, name: Str) -> Bool {
  name in known.types
}

pure declare(known: Environment, name: Str, value: Bool, as_type: Bool) -> Environment {
  var values = known.values
  var types = known.types
  if value { values[name] = true }
  if as_type { types[name] = true }
  Environment(values:, types:, object_members: known.object_members, function_members: known.function_members)
}

pure interface_member_name(member: model.InterfaceMember) -> Str {
  match member {
    model.RequiredProperty(property) => property.name
    model.OptionalProperty(property) => property.name
    model.LiteralProperty(name, _, _) => name
    model.TypedProperty(name, _, _) => name
    model.MethodSignature(name, _) => name
    model.OptionalMethod(name, _) => name
    model.Accessor(name, _, _) => name
    model.ReadonlyMember(inner) => interface_member_name(inner)
    else => ""
  }
}

pure interface_member_names(members: model.TypeMembers) -> List[Str] {
  collect {
    for member in members {
      let name = interface_member_name(member)
      yield name when name != ""
    }
  }
}

pure declared_members(known: Environment, name: Str, members: List[Str]) -> Environment {
  return known unless name == "Object" or name == "Function"
  if name == "Object" {
    var object_members = known.object_members
    for member in members { object_members[member] = true }
    return Environment(values: known.values, types: known.types, object_members:, function_members: known.function_members)
  }
  var function_members = known.function_members
  for member in members { function_members[member] = true }
  Environment(values: known.values, types: known.types, object_members: known.object_members, function_members:)
}

## Collect the global names declared at top level of parsed declaration files: variables,
## functions and namespaces are values, interfaces and type aliases are types, and classes
## and enums are both. Names inside `declare global` bodies and ambient module names are not
## collected. Ambient namespaces and classes erased into `ModuleStatement(Erased)` follow the
## erasure: Named is a class, Space is a namespace. Interfaces wrapped as LocalInterface are
## types.
export pure from_parsed(roots: List[model.Parsed]) -> Environment {
  var known = empty()
  for root in roots {
    for stmt in root.statements {
      let name = stmt.name
      continue when name == ""
      let kind = stmt.kind
      if kind is .AmbientInterface(_) or kind is .GenericInterface(_) or kind is .Interface(_) or kind is .Generic(_) or kind is .TemplateInterface(_) or kind is .TypeAlias(_) {
        known = declare(known, name, value: false, as_type: true)
        if let .AmbientInterface(declaration) = kind { known = declared_members(known, name, interface_member_names(declaration.members)) }
        if let .GenericInterface(declaration) = kind { known = declared_members(known, name, interface_member_names(declaration.properties)) }
        if let .TemplateInterface(template) = kind { known = declared_members(known, name, interface_member_names(template.members)) }
        if let .Interface(shape) = kind { known = declared_members(known, name, [property.name for property in shape.properties]) }
        if let .Generic(shape) = kind { known = declared_members(known, name, [property.name for property in shape.properties]) }
      } else if kind is .AmbientClass(_) or kind is .ClassDeclared(_) {
        known = declare(known, name, value: true, as_type: true)
      } else if kind is .AmbientNamespace(_) or kind is .Declare(_) or kind is .Ambient(_) or kind is .AmbientTyped(_, _, _) or kind is .AmbientVariable(_, _, _) or kind is .AmbientLiteral(_, _, _) or kind is .AmbientInitializer(_, _) {
        known = declare(known, name, value: true, as_type: false)
      } else if let .ModuleStatement(_, inner) = kind {
        if let .Erased(names, erasure) = inner {
          for written in names {
            known = declare(known, written, value: true, as_type: erasure == .Named)
          }
        } else if let .LocalInterface(declared, _) = inner {
          let label = if declared != "" { declared } else { name }
          known = declare(known, label, value: false, as_type: true)
        } else if let .EnumDeclaration(declared, _, _) = inner {
          let label = if declared != "" { declared } else { name }
          known = declare(known, label, value: true, as_type: true)
        }
      }
    }
  }
  known
}

type ScanStep = {known: Environment, pos: Int}

pure byte(text: Str, pos: Int) -> Int {
  return -1 when pos < 0 or pos >= text.byte_len()
  text.byte_at(pos) ?? -1
}

pure name_start(value: Int) -> Bool {
  (value >= 65 and value <= 90) or (value >= 97 and value <= 122) or value == 95 or value == 36 or value >= 128
}

pure name_byte(value: Int) -> Bool {
  name_start(value) or (value >= 48 and value <= 57)
}

pure blank(value: Int) -> Bool {
  value == 32 or value == 9 or value == 10 or value == 13 or value == 12 or value == 11
}

pure skip_line_comment(text: Str, pos: Int) -> Int {
  let close = text.find("\n", pos + 2) ?? -1
  return text.byte_len() when close < 0
  close
}

pure skip_block_comment(text: Str, pos: Int) -> Int {
  let close = text.find("*/", pos + 2) ?? -1
  return text.byte_len() when close < 0
  close + 2
}

# Skip whitespace and comments, returning the next token start.
pure skip_blanks(text: Str, pos: Int) -> Int {
  var i = pos
  while i < text.byte_len() {
    let value = byte(text, i)
    if blank(value) { i += 1; continue }
    if value == 47 and byte(text, i + 1) == 47 { i = skip_line_comment(text, i); continue }
    if value == 47 and byte(text, i + 1) == 42 { i = skip_block_comment(text, i); continue }
    break
  }
  i
}

pure skip_string(text: Str, pos: Int) -> Int {
  let quote = byte(text, pos)
  var i = pos + 1
  while i < text.byte_len() {
    let value = byte(text, i)
    if value == 92 { i += 2; continue }
    i += 1
    break when value == quote
  }
  i
}

pure skip_template(text: Str, pos: Int) -> Int {
  var i = pos + 1
  while i < text.byte_len() {
    let value = byte(text, i)
    if value == 92 { i += 2; continue }
    return i + 1 when value == 96
    if value == 36 and byte(text, i + 1) == 123 { i = skip_template_hole(text, i + 2); continue }
    i += 1
  }
  i
}

pure skip_template_hole(text: Str, pos: Int) -> Int {
  var depth = 1
  var i = pos
  while i < text.byte_len() {
    let value = byte(text, i)
    if value == 123 { depth += 1; i += 1; continue }
    if value == 125 {
      depth -= 1
      i += 1
      return i when depth == 0
      continue
    }
    if value == 47 and byte(text, i + 1) == 47 { i = skip_line_comment(text, i); continue }
    if value == 47 and byte(text, i + 1) == 42 { i = skip_block_comment(text, i); continue }
    if value == 34 or value == 39 { i = skip_string(text, i); continue }
    if value == 96 { i = skip_template(text, i); continue }
    i += 1
  }
  i
}

pure word_at(text: Str, pos: Int) -> Str {
  var i = pos
  while i < text.byte_len() and name_byte(byte(text, i)) { i += 1 }
  text.byte_slice(pos, i - pos)
}

pure word_end(text: Str, pos: Int) -> Int {
  var i = pos
  while i < text.byte_len() and name_byte(byte(text, i)) { i += 1 }
  i
}

# Skip a balanced brace block starting at its opening brace, returning the position after it.
# Each special byte keeps its next position, so the host string search walks each gap once.
pure skip_block(text: Str, pos: Int) -> Int {
  let end = text.byte_len()
  var cursor = pos
  var depth = 0
  var braces = -1
  var closes = -1
  var doubles = -1
  var singles = -1
  var ticks = -1
  var slashes = -1
  while cursor < end {
    if braces < cursor { braces = text.find("{", cursor) ?? end }
    if closes < cursor { closes = text.find("}", cursor) ?? end }
    if doubles < cursor { doubles = text.find("\"", cursor) ?? end }
    if singles < cursor { singles = text.find("'", cursor) ?? end }
    if ticks < cursor { ticks = text.find("`", cursor) ?? end }
    if slashes < cursor { slashes = text.find("/", cursor) ?? end }
    var at = braces
    if closes < at { at = closes }
    if doubles < at { at = doubles }
    if singles < at { at = singles }
    if ticks < at { at = ticks }
    if slashes < at { at = slashes }
    return end when at >= end
    let value = byte(text, at)
    if value == 47 {
      if byte(text, at + 1) == 47 { cursor = skip_line_comment(text, at); continue }
      if byte(text, at + 1) == 42 { cursor = skip_block_comment(text, at); continue }
      slashes = -1
      cursor = at + 1
      continue
    }
    if value == 34 { doubles = -1; cursor = skip_string(text, at); continue }
    if value == 39 { singles = -1; cursor = skip_string(text, at); continue }
    if value == 96 { ticks = -1; cursor = skip_template(text, at); continue }
    if value == 123 { depth += 1; braces = -1; cursor = at + 1; continue }
    if value == 125 {
      depth -= 1
      return at + 1 when depth == 0
      closes = -1
      cursor = at + 1
      continue
    }
    return end
  }
  end
}

# Skip the rest of one declaration: past its terminating semicolon at bracket depth zero, or
# to the end of the enclosing block when the semicolon is missing.
pure skip_declaration(text: Str, pos: Int) -> Int {
  skip_region(text, pos, 0)
}

# Skip a declaration's annotation up to the next top-level comma or semicolon, returning the byte at that stop.
pure skip_to_separator(text: Str, pos: Int) -> Int {
  skip_region(text, pos, 1)
}

pure skip_to_brace(text: Str, pos: Int) -> Int {
  skip_region(text, pos, 2)
}

# Skip a declaration region with each special byte keeping its next position, so the host string
# search walks each gap once: mode 0 past a declaration's closing semicolon, mode 1 at the next
# top-level comma, semicolon or enclosing brace, and mode 2 at the body brace or a terminator.
pure skip_region(text: Str, pos: Int, mode: Int) -> Int {
  let end = text.byte_len()
  var cursor = pos
  var round = 0
  var square = 0
  var curly = 0
  var round_open = -1
  var round_close = -1
  var square_open = -1
  var square_close = -1
  var brace_open = -1
  var brace_close = -1
  var semicolon = -1
  var comma = -1
  var doubles = -1
  var singles = -1
  var ticks = -1
  var slashes = -1
  while cursor < end {
    if round_open < cursor { round_open = text.find("(", cursor) ?? end }
    if round_close < cursor { round_close = text.find(")", cursor) ?? end }
    if square_open < cursor { square_open = text.find("[", cursor) ?? end }
    if square_close < cursor { square_close = text.find("]", cursor) ?? end }
    if brace_open < cursor { brace_open = text.find("{", cursor) ?? end }
    if brace_close < cursor { brace_close = text.find("}", cursor) ?? end }
    if semicolon < cursor { semicolon = text.find(";", cursor) ?? end }
    if comma < cursor { comma = text.find(",", cursor) ?? end }
    if doubles < cursor { doubles = text.find("\"", cursor) ?? end }
    if singles < cursor { singles = text.find("'", cursor) ?? end }
    if ticks < cursor { ticks = text.find("`", cursor) ?? end }
    if slashes < cursor { slashes = text.find("/", cursor) ?? end }
    var at = round_open
    if round_close < at { at = round_close }
    if square_open < at { at = square_open }
    if square_close < at { at = square_close }
    if brace_open < at { at = brace_open }
    if brace_close < at { at = brace_close }
    if semicolon < at { at = semicolon }
    if comma < at { at = comma }
    if doubles < at { at = doubles }
    if singles < at { at = singles }
    if ticks < at { at = ticks }
    if slashes < at { at = slashes }
    return end when at >= end
    let value = byte(text, at)
    if value == 47 {
      if byte(text, at + 1) == 47 { cursor = skip_line_comment(text, at); continue }
      if byte(text, at + 1) == 42 { cursor = skip_block_comment(text, at); continue }
      slashes = -1
      cursor = at + 1
      continue
    }
    if value == 34 { doubles = -1; cursor = skip_string(text, at); continue }
    if value == 39 { singles = -1; cursor = skip_string(text, at); continue }
    if value == 96 { ticks = -1; cursor = skip_template(text, at); continue }
    if value == 40 { round += 1; round_open = -1; cursor = at + 1; continue }
    if value == 41 { round -= 1; round_close = -1; cursor = at + 1; continue }
    if value == 91 { square += 1; square_open = -1; cursor = at + 1; continue }
    if value == 93 { square -= 1; square_close = -1; cursor = at + 1; continue }
    if value == 123 {
      return at when mode == 2 and round <= 0
      curly += 1
      brace_open = -1
      cursor = at + 1
      continue
    }
    if value == 125 {
      if mode == 2 {
        return at when round <= 0
        brace_close = -1
        cursor = at + 1
        continue
      }
      return at when curly == 0
      curly -= 1
      brace_close = -1
      cursor = at + 1
      continue
    }
    if value == 59 {
      return at + 1 when mode == 0 and round <= 0 and square <= 0 and curly <= 0
      return at when mode == 1 and round <= 0 and square <= 0 and curly <= 0
      return at when mode == 2 and round <= 0
      semicolon = -1
      cursor = at + 1
      continue
    }
    if value == 44 {
      return at when mode == 1 and round <= 0 and square <= 0 and curly <= 0
      comma = -1
      cursor = at + 1
      continue
    }
    slashes = -1
    cursor = at + 1
  }
  end
}

# The member names an interface body declares at its top brace level, skipping nested object types and computed keys.
pure interface_member_words(text: Str, brace: Int) -> List[Str] {
  var names: Set[Str] = set.empty()
  let end = skip_block(text, brace)
  var i = brace + 1
  var boundary = true
  while i < end - 1 {
    i = skip_blanks(text, i)
    break when i >= end - 1
    let value = byte(text, i)
    if value == 59 { boundary = true; i += 1; continue }
    if value == 123 { i = skip_block(text, i); boundary = false; continue }
    if value == 34 or value == 39 { i = skip_string(text, i); boundary = false; continue }
    if value == 96 { i = skip_template(text, i); boundary = false; continue }
    if value == 91 {
      var depth = 1
      i += 1
      while i < end - 1 and depth > 0 {
        let inside = byte(text, i)
        if inside == 91 { depth += 1 }
        if inside == 93 { depth -= 1 }
        if inside == 34 or inside == 39 { i = skip_string(text, i); continue }
        i += 1
      }
      boundary = false
      continue
    }
    if name_start(value) {
      let stop = word_end(text, i)
      let word = text.byte_slice(i, stop - i)
      if boundary and word == "readonly" {
        i = stop
        continue
      }
      if boundary { names = names.add(word) }
      boundary = false
      i = stop
      continue
    }
    if value == 40 or value == 60 {
      var depth = 0
      i += 1
      depth = 1
      while i < end - 1 and depth > 0 {
        let inside = byte(text, i)
        if inside == value { depth += 1 }
        if inside == 41 or inside == 62 { depth -= 1 }
        if inside == 34 or inside == 39 { i = skip_string(text, i); continue }
        i += 1
      }
      continue
    }
    boundary = false
    i += 1
  }
  names.to_list()
}

pure interface_declaration(known: Environment, text: Str, pos: Int) -> ScanStep {
  let at = skip_blanks(text, pos)
  return ScanStep(known, at) unless name_start(byte(text, at))
  let stop = word_end(text, at)
  let name = text.byte_slice(at, stop - at)
  var recorded = declare(known, name, value: false, as_type: true)
  let brace = skip_to_brace(text, stop)
  if byte(text, brace) == 123 {
    if name == "Object" or name == "Function" { recorded = declared_members(recorded, name, interface_member_words(text, brace)) }
    return ScanStep(recorded, skip_block(text, brace))
  }
  ScanStep(recorded, brace)
}

# A braced declaration: read the identifier after `pos`, record it, then skip its body.
pure braced_declaration(known: Environment, text: Str, pos: Int, value: Bool, as_type: Bool) -> ScanStep {
  let at = skip_blanks(text, pos)
  return ScanStep(known, at) unless name_start(byte(text, at))
  let stop = word_end(text, at)
  let name = text.byte_slice(at, stop - at)
  let recorded = declare(known, name, value:, as_type:)
  let brace = skip_to_brace(text, stop)
  let after = if byte(text, brace) == 123 { skip_block(text, brace) } else { brace }
  ScanStep(recorded, after)
}

# A declaration ended by a semicolon: read the identifier after `pos`, record it, then skip to the end.
pure declared_name(known: Environment, text: Str, pos: Int, value: Bool, as_type: Bool) -> ScanStep {
  let at = skip_blanks(text, pos)
  return ScanStep(known, at) unless name_start(byte(text, at))
  let stop = word_end(text, at)
  let name = text.byte_slice(at, stop - at)
  ScanStep(declare(known, name, value:, as_type:), skip_declaration(text, stop))
}

# `var`/`let`/`const` declarators: names separated by commas, each with an optional annotation.
pure variable_declaration(known: Environment, text: Str, pos: Int) -> ScanStep {
  var current = known
  var at = skip_blanks(text, pos)
  while at < text.byte_len() {
    return ScanStep(current, at) unless name_start(byte(text, at))
    let stop = word_end(text, at)
    let name = text.byte_slice(at, stop - at)
    current = declare(current, name, value: true, as_type: false)
    let separator = skip_to_separator(text, stop)
    if byte(text, separator) == 44 {
      at = skip_blanks(text, separator + 1)
      continue
    }
    return ScanStep(current, if byte(text, separator) == 59 { separator + 1 } else { separator })
  }
  ScanStep(current, at)
}

pure scan_after_declare(known: Environment, text: Str, pos: Int) -> ScanStep {
  let at = skip_blanks(text, pos)
  let word = word_at(text, at)
  let after = word_end(text, at)
  if word == "global" {
    let brace = skip_to_brace(text, after)
    return ScanStep(known, if byte(text, brace) == 123 { skip_block(text, brace) } else { brace })
  }
  if word == "module" {
    let label = skip_blanks(text, after)
    if byte(text, label) == 34 or byte(text, label) == 39 {
      let brace = skip_string(text, label) |> skip_to_brace(text, _)
      return ScanStep(known, if byte(text, brace) == 123 { skip_block(text, brace) } else { brace })
    }
    return braced_declaration(known, text, after, value: true, as_type: false)
  }
  return braced_declaration(known, text, after, value: true, as_type: false) when word == "namespace"
  if word == "var" or word == "let" or word == "const" {
    let first = skip_blanks(text, after)
    return braced_declaration(known, text, word_end(text, first), value: true, as_type: true) when word == "const" and word_at(text, first) == "enum"
    return variable_declaration(known, text, first)
  }
  return declared_name(known, text, after, value: true, as_type: false) when word == "function"
  if word == "class" or word == "abstract" {
    let head = if word == "abstract" { skip_blanks(text, after) |> word_end(text, _) } else { after }
    return braced_declaration(known, text, head, value: true, as_type: true)
  }
  return interface_declaration(known, text, after) when word == "interface"
  return declared_name(known, text, after, value: false, as_type: true) when word == "type"
  return braced_declaration(known, text, after, value: true, as_type: true) when word == "enum"
  ScanStep(known, at)
}

pure scan_keyword(known: Environment, text: Str, word: Str, pos: Int) -> ScanStep {
  return interface_declaration(known, text, pos) when word == "interface"
  return declared_name(known, text, pos, value: false, as_type: true) when word == "type"
  if word == "class" or word == "abstract" {
    let head = if word == "abstract" {
      let head_at = skip_blanks(text, pos)
      return ScanStep(known, pos) unless word_at(text, head_at) == "class"
      word_end(text, head_at)
    } else { pos }
    return braced_declaration(known, text, head, value: true, as_type: true)
  }
  if word == "namespace" or word == "module" {
    let label = skip_blanks(text, pos)
    if byte(text, label) == 34 or byte(text, label) == 39 {
      let brace = skip_string(text, label) |> skip_to_brace(text, _)
      return ScanStep(known, if byte(text, brace) == 123 { skip_block(text, brace) } else { brace })
    }
    return braced_declaration(known, text, pos, value: true, as_type: false)
  }
  return braced_declaration(known, text, pos, value: true, as_type: true) when word == "enum"
  return declared_name(known, text, pos, value: true, as_type: false) when word == "function"
  return variable_declaration(known, text, pos) when word == "var" or word == "let" or word == "const"
  ScanStep(known, pos)
}

pure scan_text(known: Environment, text: Str) -> Environment {
  var current = known
  var i = 0
  while i < text.byte_len() {
    i = skip_blanks(text, i)
    break when i >= text.byte_len()
    let value = byte(text, i)
    if value == 123 { i = skip_block(text, i); continue }
    if value == 34 or value == 39 { i = skip_string(text, i); continue }
    if value == 96 { i = skip_template(text, i); continue }
    if name_start(value) {
      let stop = word_end(text, i)
      let word = text.byte_slice(i, stop - i)
      let step = if word == "declare" {
        scan_after_declare(current, text, stop)
      } else if word in ["interface", "type", "class", "abstract", "namespace", "module", "enum", "function", "var", "let", "const"] {
        scan_keyword(current, text, word, stop)
      } else {
        ScanStep(current, stop)
      }
      current = step.known
      i = if step.pos > i { step.pos } else { i + 1 }
      continue
    }
    i += 1
  }
  current
}

## Read top-level declaration names from declaration-file sources without parsing them.
export pure scan(sources: List[model.Source]) -> Environment {
  var known = empty()
  for source in sources { known = scan_text(known, source.text) }
  known
}
