##! Global declaration-name environment from parsed or scanned declaration files.
use src.core.model

## Names a program's declaration files make visible as global values and global types, plus each declared global interface's own member names and written base interface names keyed by interface name.
export type Environment = {values: Map[Bool], types: Map[Bool], type_members: Map[List[Str]] = {}, type_bases: Map[List[Str]] = {}, type_generics: Map[Str] = {}, type_required: Map[Int] = {}, type_constraints: Map[List[Str]] = {}}

## No global names.
export pure empty() -> Environment {
  Environment(values: {}, types: {})
}

## The union of the names either environment declares.
export pure merge(a: Environment, b: Environment) -> Environment {
  Environment(
    values: union_names(a.values, b.values),
    types: union_names(a.types, b.types),
    type_members: union_lists(a.type_members, b.type_members),
    type_bases: union_lists(a.type_bases, b.type_bases),
    type_generics: overlay_text(a.type_generics, b.type_generics),
    type_required: overlay_counts(a.type_required, b.type_required),
    type_constraints: merge_constraints(a.type_constraints, b.type_constraints),
  )
}

# The name set either map holds: an empty side leaves the other map as it is, and the larger side takes the names only the smaller one has. `values` and `types` are sets, so an entry's Bool is always true.
pure union_names(a: Map[Bool], b: Map[Bool]) -> Map[Bool] {
  return b when a.is_empty()
  return a when b.is_empty()
  if b.len() > a.len() {
    var merged = b
    for name in a.keys() { merged[name] = true }
    return merged
  }
  var merged = a
  for name in b.keys() { merged[name] = true }
  merged
}

# The per-name union of two member-list maps: a name in both keeps its existing list order with the names only the incoming list adds appended.
pure union_lists(a: Map[List[Str]], b: Map[List[Str]]) -> Map[List[Str]] {
  return b when a.is_empty()
  return a when b.is_empty()
  var merged = a
  for name in b.keys() {
    let incoming = b[name]
    if let Ok(existing) = merged.get(name) {
      var combined = existing
      for item in incoming { if item not in combined { combined += [item] } }
      merged[name] = combined
    } else {
      merged[name] = incoming
    }
  }
  merged
}

# The two maps overlaid with the incoming map's entry winning for a shared name.
pure overlay_text(a: Map[Str], b: Map[Str]) -> Map[Str] {
  return b when a.is_empty()
  return a when b.is_empty()
  var merged = a
  for name in b.keys() { merged[name] = b[name] }
  merged
}

pure overlay_counts(a: Map[Int], b: Map[Int]) -> Map[Int] {
  return b when a.is_empty()
  return a when b.is_empty()
  var merged = a
  for name in b.keys() { merged[name] = b[name] }
  merged
}

# The per-name union of two constraint-list maps: an existing list grows to the incoming length and an empty entry takes the incoming constraint.
pure merge_constraints(a: Map[List[Str]], b: Map[List[Str]]) -> Map[List[Str]] {
  return b when a.is_empty()
  return a when b.is_empty()
  var merged = a
  for name in b.keys() {
    let incoming = b[name]
    if let Ok(existing) = merged.get(name) {
      var combined = existing
      var i = 0
      while i < incoming.len() {
        if i >= combined.len() { combined += [incoming[i]] } else if combined[i] == "" { combined[i] = incoming[i] }
        i += 1
      }
      merged[name] = combined
    } else {
      merged[name] = incoming
    }
  }
  merged
}
## An environment from global value and type names and interface member and base lists; repeated names collapse.
export pure from_lists(values: List[Str], types: List[Str], type_members: Map[List[Str]] = {}, type_bases: Map[List[Str]] = {}, type_generics: Map[Str] = {}, type_required: Map[Int] = {}, type_constraints: Map[List[Str]] = {}) -> Environment {
  Environment(values: {name: true for name in values}, types: {name: true for name in types}, type_members:, type_bases:, type_generics:, type_required:, type_constraints:)
}

## Whether a declared global interface of this name is indexed, and its member names; an empty list when the declarations do not name it.
export pure members_of(known: Environment, name: Str) -> List[Str]? {
  if let Ok(found) = known.type_members.get(name) { return found }
  null
}

## Whether the declared global interface of this name lists the member.
export pure member_known(known: Environment, interface: Str, member: Str) -> Bool {
  member in (known.type_members.get(interface) ?? [])
}

## Every member the declared interface of this name exposes, its own and those of the declared interfaces it extends; null when the declarations do not fully cover it, since a base that is not itself an indexed interface may contribute members the scan cannot see.
export pure complete_members(known: Environment, name: Str) -> List[Str]? {
  var pending = [name]
  var seen: Set[Str] = set.empty()
  var members = []
  while !pending.is_empty() {
    let current = pending[0]
    pending = pending[1..]
    continue when current in seen
    seen = seen.add(current)
    return null when current not in known.type_members
    for member in known.type_members.get(current) ?? [] {
      if member not in members { members += [member] }
    }
    for base in known.type_bases.get(current) ?? [] { pending += [base] }
  }
  members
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
  Environment(values:, types:, type_members: known.type_members, type_bases: known.type_bases, type_generics: known.type_generics, type_required: known.type_required, type_constraints: known.type_constraints)
}

# Record a declared generic's written type parameter names, displayed as tsc writes them inside angle brackets, and each parameter's simple written constraint.
pure declared_generic(known: Environment, name: Str, parameters: List[Str], required: Int, constraints: List[Str] = []) -> Environment {
  var type_generics = known.type_generics
  if name not in type_generics { type_generics[name] = parameters.join(", ") }
  var type_required = known.type_required
  var needed = required
  if let Ok(existing) = type_required.get(name) { needed = if existing < required { existing } else { required } }
  type_required[name] = needed
  var type_constraints = known.type_constraints
  if !constraints.is_empty() {
    if let Ok(existing) = type_constraints.get(name) {
      var combined = existing
      var i = 0
      while i < constraints.len() {
        if i >= combined.len() { combined += [constraints[i]] } else if combined[i] == "" { combined[i] = constraints[i] }
        i += 1
      }
      type_constraints[name] = combined
    } else {
      type_constraints[name] = constraints
    }
  }
  Environment(values: known.values, types: known.types, type_members: known.type_members, type_bases: known.type_bases, type_generics:, type_required:, type_constraints:)
}

# The simple single-name constraint a type parameter writes, or empty when it writes none or a compound type.
pure parameter_constraint_text(parameter: model.TypeParameter) -> Str {
  guard let constraint = parameter.constraint else { return "" }
  if let .NamedType(path, arguments) = constraint {
    return path.join(".") when arguments.is_empty()
  }
  ""
}

# How many of a generic declaration's type parameters have no default.
pure required_parameters(parameters: List[model.TypeParameter]) -> Int {
  var count = 0
  for parameter in parameters { count += 1 when parameter.fallback == null }
  count
}

# Record the type parameters an interface declaration writes after its name when the compact declaration model carries none.
pure source_generic(known: Environment, text: Str, span: model.Span, name: Str) -> Environment {
  var index = span.start
  while index < span.end {
    if name_start(byte(text, index)) {
      let end = word_end(text, index)
      if text.byte_slice(index, end - index) == name {
        let brace = skip_to_brace(text, end)
        let header = generic_parameters(text, end, if brace < span.end { brace } else { span.end })
        return declared_generic(known, name, header.names, header.required, header.constraints) when !header.names.is_empty()
        return known
      }
      index = end
      continue
    }
    index += 1
  }
  known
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

pure declared_members(known: Environment, name: Str, members: List[Str], bases: List[Str] = []) -> Environment {
  var type_members = known.type_members
  var combined = type_members.get(name) ?? []
  for member in members { if member not in combined { combined += [member] } }
  type_members[name] = combined
  var type_bases = known.type_bases
  if !bases.is_empty() {
    var combined_bases = type_bases.get(name) ?? []
    for base in bases { if base not in combined_bases { combined_bases += [base] } }
    type_bases[name] = combined_bases
  }
  Environment(values: known.values, types: known.types, type_members:, type_bases:, type_generics: known.type_generics, type_required: known.type_required, type_constraints: known.type_constraints)
}

pure signature_base_names(bases: List[model.SignatureType]) -> List[Str] {
  collect {
    for base in bases {
      var inner = base
      if let .ParenthesizedType(found) = inner { inner = found }
      if let .NamedType(path, _) = inner { yield path.join(".") }
    }
  }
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
        if let .AmbientInterface(declaration) = kind { known = declared_members(known, name, interface_member_names(declaration.members), [ref.name for ref in declaration.bases]) }
        if let .GenericInterface(declaration) = kind {
          let bases: List[Str] = if let base = declaration.base { [base.name] } else { [] }
          known = declared_members(known, name, interface_member_names(declaration.properties), bases)
        }
        if let .TemplateInterface(template) = kind {
          if !template.parameters.is_empty() { known = declared_generic(known, name, [parameter.name for parameter in template.parameters], required_parameters(template.parameters), [parameter_constraint_text(parameter) for parameter in template.parameters]) } else { known = source_generic(known, root.source.text, stmt.span, name) }
          known = declared_members(known, name, interface_member_names(template.members), signature_base_names(template.bases))
        } else {
          known = source_generic(known, root.source.text, stmt.span, name)
        }
        if let .TypeAlias(alias) = kind {
          if !alias.type_parameters.is_empty() { known = declared_generic(known, name, [parameter.name for parameter in alias.type_parameters], required_parameters(alias.type_parameters), [parameter_constraint_text(parameter) for parameter in alias.type_parameters]) }
        }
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
        } else if let .LocalInterface(declared, template) = inner {
          let label = if declared != "" { declared } else { name }
          known = declare(known, label, value: false, as_type: true)
          if !template.parameters.is_empty() { known = declared_generic(known, label, [parameter.name for parameter in template.parameters], required_parameters(template.parameters), [parameter_constraint_text(parameter) for parameter in template.parameters]) }
          known = declared_members(known, label, interface_member_names(template.members), signature_base_names(template.bases))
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

# The member names an interface body declares at its top brace level: a bare, keyword-led or
# quoted property or method name after `{`, `;`, `,` or a line break at depth zero. Index,
# call and construct signatures, modifiers and nested object types contribute no name.
pure interface_member_words(text: Str, brace: Int) -> List[Str] {
  var names: Set[Str] = set.empty()
  let end = skip_block(text, brace)
  var i = brace + 1
  var leading = true
  var round = 0
  var square = 0
  var angle = 0
  while i < end - 1 {
    let value = byte(text, i)
    if value == 10 or value == 13 {
      if round <= 0 and square <= 0 and angle <= 0 { leading = true }
      i += 1
      continue
    }
    if blank(value) { i += 1; continue }
    if value == 47 and byte(text, i + 1) == 47 { i = skip_line_comment(text, i); continue }
    if value == 47 and byte(text, i + 1) == 42 { i = skip_block_comment(text, i); continue }
    if value == 59 and round <= 0 and square <= 0 and angle <= 0 { leading = true; i += 1; continue }
    if value == 44 and round <= 0 and square <= 0 and angle <= 0 { leading = true; i += 1; continue }
    if value == 123 { i = skip_block(text, i); leading = false; continue }
    if value == 40 { round += 1; i += 1; leading = false; continue }
    if value == 41 { round -= 1; i += 1; continue }
    if value == 91 { square += 1; i += 1; leading = false; continue }
    if value == 93 { square -= 1; i += 1; continue }
    if value == 60 { angle += 1; i += 1; continue }
    if value == 62 { if angle > 0 { angle -= 1 }; i += 1; continue }
    if value == 34 or value == 39 {
      let stop = skip_string(text, i)
      if leading and round <= 0 and square <= 0 and angle <= 0 {
        let inner = text.byte_slice(i + 1, stop - i - 2)
        if inner != "" { names = names.add(inner) }
        leading = false
      }
      i = stop
      continue
    }
    if value == 96 { i = skip_template(text, i); continue }
    if name_start(value) {
      let stop = word_end(text, i)
      let word = text.byte_slice(i, stop - i)
      if leading and round <= 0 and square <= 0 and angle <= 0 {
        let next = skip_blanks(text, stop) |> byte(text, _)
        if word in ["readonly", "get", "set", "abstract", "declare", "static"] {
          if next != 40 and next != 60 and next != 58 and next != 63 { i = stop; continue }
        }
        if word == "new" and (next == 40 or next == 60) { i = stop; leading = false; continue }
        names = names.add(word)
        leading = false
      }
      i = stop
      continue
    }
    leading = false
    i += 1
  }
  names.to_list()
}

# The base interface names an interface header writes after `extends`: dotted names are kept whole so a base the scan cannot index makes the interface incomplete.
pure interface_base_names(text: Str, from: Int, stop: Int) -> List[Str] {
  collect {
    var i = from
    var after_extends = false
    var angle = 0
    while i < stop {
      let c = byte(text, i)
      if c == 47 and byte(text, i + 1) == 47 { i = skip_line_comment(text, i); continue }
      if c == 47 and byte(text, i + 1) == 42 { i = skip_block_comment(text, i); continue }
      if c == 60 { angle += 1; i += 1; continue }
      if c == 62 { if angle > 0 { angle -= 1 }; i += 1; continue }
      if name_start(c) {
        let stop_at = word_end(text, i)
        let word = text.byte_slice(i, stop_at - i)
        if word == "extends" and !after_extends { after_extends = true; i = stop_at; continue }
        if after_extends and angle <= 0 {
          var full = word
          var next = skip_blanks(text, stop_at)
          while byte(text, next) == 46 {
            let following = skip_blanks(text, next + 1)
            let end_at = word_end(text, following)
            break when end_at <= following
            full += "." + text.byte_slice(following, end_at - following)
            next = skip_blanks(text, end_at)
          }
          yield full
          i = next
          continue
        }
        i = stop_at
        continue
      }
      i += 1
    }
  }
}

# The written parameter names of a generic declaration header between its name and its body brace, with each parameter's written constraint text: modifiers such as `in`, `out` and `const` are skipped and commas nested inside constraints do not separate parameters.
type GenericParameters = {names: List[Str], required: Int, constraints: List[Str] = []}

pure generic_parameters(text: Str, from: Int, stop: Int) -> GenericParameters {
  var at = skip_blanks(text, from)
  return GenericParameters(names: [], required: 0, constraints: []) when at >= stop or byte(text, at) != 60
  var index = at + 1
  var angles = 1
  var tails = 0
  var expecting = true
  var defaults = 0
  var names = []
  var constraints = []
  while index < stop and angles > 0 {
    let c = byte(text, index)
    if c == 60 { angles += 1; index += 1; expecting = false; continue }
    if c == 62 { angles -= 1; index += 1; continue }
    if c == 40 or c == 91 or c == 123 { tails += 1; index += 1; continue }
    if c == 41 or c == 93 or c == 125 { tails -= 1; index += 1; continue }
    if angles == 1 and tails == 0 {
      if c == 44 { expecting = true; index += 1; continue }
      if c == 61 { defaults += 1; expecting = false; index += 1; continue }
      if expecting and name_start(c) {
        let end = word_end(text, index)
        let written = text.byte_slice(index, end - index)
        let following = skip_blanks(text, end)
        let modifier = written in ["in", "out", "const"] and following < stop and name_start(byte(text, following))
        if !modifier {
          names += [written]
          constraints += [""]
          expecting = false
          var probe = following
          if probe + 7 <= stop and text.byte_slice(probe, 7) == "extends" and (probe + 7 == stop or !name_start(byte(text, probe + 7))) {
            let start = skip_blanks(text, probe + 7)
            var j = start
            var inner_angles = 0
            var inner_tails = 0
            while j < stop {
              let d = byte(text, j)
              if d == 60 { inner_angles += 1; j += 1; continue }
              if d == 62 {
                break when inner_angles == 0
                inner_angles -= 1
                j += 1
                continue
              }
              if d == 40 or d == 91 or d == 123 { inner_tails += 1; j += 1; continue }
              if d == 41 or d == 93 or d == 125 { inner_tails -= 1; j += 1; continue }
              break when inner_angles == 0 and inner_tails == 0 and (d == 44 or d == 61)
              j += 1
            }
            constraints[constraints.len() - 1] = text.byte_slice(start, j - start).trim()
            index = j
            continue
          }
        }
        index = end
        continue
      }
    }
    index += 1
  }
  GenericParameters(names:, required: names.len() - defaults, constraints:)
}

pure interface_declaration(known: Environment, text: Str, pos: Int) -> ScanStep {
  let at = skip_blanks(text, pos)
  return ScanStep(known, at) unless name_start(byte(text, at))
  let stop = word_end(text, at)
  let name = text.byte_slice(at, stop - at)
  var recorded = declare(known, name, value: false, as_type: true)
  let brace = skip_to_brace(text, stop)
  if byte(text, brace) == 123 {
    let header = generic_parameters(text, stop, brace)
    if !header.names.is_empty() { recorded = declared_generic(recorded, name, header.names, header.required, header.constraints) }
    recorded = declared_members(recorded, name, interface_member_words(text, brace), interface_base_names(text, stop, brace))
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
    let position = skip_blanks(text, head)
    return braced_declaration(known, text, head, value: true, as_type: true) unless name_start(byte(text, position))
    let stop = word_end(text, position)
    let name = text.byte_slice(position, stop - position)
    let recorded = declare(known, name, value: true, as_type: true)
    let brace = skip_to_brace(text, stop)
    return ScanStep(recorded, brace) when byte(text, brace) != 123
    let members = declared_members(recorded, name, interface_member_words(text, brace), interface_base_names(text, stop, brace))
    return ScanStep(members, skip_block(text, brace))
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
