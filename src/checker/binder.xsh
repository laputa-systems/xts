##! Module declaration binding and duplicate diagnostics from tsrs 6afe1493 binder::declare_symbol_ex.
use src.core.model

const function_scoped_variable = 1
const block_scoped_variable = 2
const property_flag = 4
const function_flag = 16
const class_flag = 32
const interface_flag = 64
const const_enum = 128
const regular_enum = 256
const value_module = 512
const namespace_module = 1024
const method_flag = 8192
const get_accessor = 32768
const set_accessor = 65536
const type_alias = 524288
const export_value = 1048576
const alias_flag = 2097152

const enum_flag = 384
const value_mask = 111551
const type_mask = 788968
const namespace_flag = 1920

const function_scoped_variable_excludes = 111550
const block_scoped_variable_excludes = 111551
const property_excludes = 13243
const function_excludes = 110991
const class_excludes = 899503
const interface_excludes = 788872
const regular_enum_excludes = 899327
const value_module_excludes = 110735
const method_excludes = 103359
const get_accessor_excludes = 46011
const set_accessor_excludes = 78779
const type_alias_excludes = 788968
const alias_excludes = 2097152

const space_value = 1
const space_type = 2
const space_namespace = 4
const space_value_type = 3
const space_value_namespace = 5

## A declaration diagnostic before it is attached to a source.
export type Issue = {span: model.Span, code: Str, message: Str}

## One bound declaration and the declaration spaces it occupies.
export type Declaration = {
  name: Str,
  span: model.Span,
  exported: Bool,
  spaces: Int,
  function_like: Bool,
  body: Bool,
  alias: Bool,
  interface_decl: Bool,
}

## A symbol table entry with its declarations in binding order.
export type Symbol = {name: Str, flags: Int, declarations: List[Declaration]}

## Binder diagnostics, local symbols, merged local flags at each declaration name offset and suggestion names by meaning.
export type Bound = {diagnostics: List[model.Diagnostic], symbols: Map[Symbol], local_flags: Map[Int], values: List[Str], types: List[Str]}

type Declared = {table: Map[Symbol], fresh: Symbol?, issues: List[Issue]}

type State = {
  locals: Map[Symbol],
  exports: Map[Symbol],
  fresh_locals: List[Symbol],
  fresh_exports: List[Symbol],
  issues: List[Issue],
}

type Outcome = {code: Str, message: Str}

pure conflict_message(flags: Int, includes: Int, name: Str) -> Outcome {
  var code = "TS2300"
  var message = f"Duplicate identifier '{name}'."
  if flags.bit_and(block_scoped_variable) != 0 {
    code = "TS2451"
    message = f"Cannot redeclare block-scoped variable '{name}'."
  }
  if flags.bit_and(enum_flag) != 0 or includes.bit_and(enum_flag) != 0 {
    code = "TS2567"
    message = "Enum declarations can only merge with namespace or other enum declarations."
  }
  Outcome(code:, message:)
}

pure declare_in(table: Map[Symbol], decl: Declaration, includes: Int, excludes: Int, issues: List[Issue]) -> Declared {
  var next = table
  var found = issues
  guard let existing = next.get(decl.name) else {
    next[decl.name] = Symbol(decl.name, includes, [decl])
    return Declared(table: next, fresh: null, issues: found)
  }
  if existing.flags.bit_and(excludes) != 0 {
    let outcome = conflict_message(existing.flags, includes, decl.name)
    for previous in existing.declarations {
      found += [Issue(span: previous.span, ...outcome)]
    }
    found += [Issue(span: decl.span, ...outcome)]
    let fresh = Symbol(decl.name, includes, [decl])
    return Declared(table: next, fresh:, issues: found)
  }
  next[decl.name] = Symbol(decl.name, existing.flags.bit_or(includes), existing.declarations + [decl])
  Declared(table: next, fresh: null, issues: found)
}

pure declare_module(state: State, decl: Declaration, includes: Int, excludes: Int) -> State {
  if decl.exported {
    var local_includes = 0
    if includes.bit_and(value_mask) != 0 { local_includes = export_value }
    let local = declare_in(state.locals, decl, local_includes, excludes, state.issues)
    var next = State(locals: local.table, exports: state.exports, fresh_locals: state.fresh_locals, fresh_exports: state.fresh_exports, issues: local.issues)
    if let fresh = local.fresh { next.fresh_locals += [fresh] }
    let exported = declare_in(next.exports, decl, includes, excludes, next.issues)
    next.exports = exported.table
    next.issues = exported.issues
    if let fresh = exported.fresh { next.fresh_exports += [fresh] }
    return next
  }
  let local = declare_in(state.locals, decl, includes, excludes, state.issues)
  var next = State(locals: local.table, exports: state.exports, fresh_locals: state.fresh_locals, fresh_exports: state.fresh_exports, issues: local.issues)
  if let fresh = local.fresh { next.fresh_locals += [fresh] }
  next
}

pure declaration(name: Str, span: model.Span, exported: Bool, spaces: Int) -> Declaration {
  Declaration(name:, span:, exported:, spaces:, function_like: false, body: false, alias: false, interface_decl: false)
}

pure function_declaration(name: Str, span: model.Span, exported: Bool) -> Declaration {
  Declaration(name:, span:, exported:, spaces: space_value, function_like: true, body: true, alias: false, interface_decl: false)
}

pure alias_declaration(name: Str, span: model.Span) -> Declaration {
  Declaration(name:, span:, exported: false, spaces: 0, function_like: false, body: false, alias: true, interface_decl: false)
}

pure identifier_byte(byte: Int) -> Bool {
  byte >= 128 or (byte >= 48 and byte <= 57) or (byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or byte in [36, 95]
}

pure identifier_tokens(text: Str, start: Int, end: Int) -> List[model.Span] {
  var i = start
  collect {
    while i < end {
      let b = text.byte_at(i) ?? -1
      if b == 47 {
        let n = text.byte_at(i + 1) ?? -1
        if n == 47 {
          i += 2
          while i < end and (text.byte_at(i) ?? -1) != 10 { i += 1 }
          continue
        }
        if n == 42 {
          i += 2
          while i + 1 < end and !((text.byte_at(i) ?? 0) == 42 and (text.byte_at(i + 1) ?? 0) == 47) { i += 1 }
          i += 2
          continue
        }
      }
      if b == 34 or b == 39 or b == 96 {
        let quote = b
        i += 1
        while i < end {
          let c = text.byte_at(i) ?? -1
          if c == 92 {
            i += 2
            continue
          }
          if c == quote {
            i += 1
            break
          }
          i += 1
        }
        continue
      }
      if identifier_byte(b) {
        let begin = i
        i += 1
        while i < end and identifier_byte(text.byte_at(i) ?? -1) { i += 1 }
        yield model.Span(start: begin, end: i)
        continue
      }
      i += 1
    }
  }
}

## Identifier token spans in a source range.
export pure identifiers(text: Str, start: Int, end: Int) -> List[model.Span] {
  identifier_tokens(text, start, end)
}

pure token_text(text: Str, span: model.Span) -> Str {
  text.byte_slice(span.start, span.end - span.start)
}

pure after_keyword(text: Str, tokens: List[model.Span], keyword: Str) -> model.Span? {
  var i = 0
  while i + 1 < tokens.len() {
    return tokens[i + 1] when token_text(text, tokens[i]) == keyword
    i += 1
  }
  null
}

pure named_token(text: Str, tokens: List[model.Span], name: Str) -> model.Span? {
  for token in tokens {
    return token when token_text(text, token) == name
  }
  null
}

pure declaration_span(text: Str, stmt: model.Statement) -> model.Span? {
  if let .Constant(call) = stmt.kind { return call.site }
  if let .ExportInteger(binding) = stmt.kind { return binding }
  if let .ExportString(binding) = stmt.kind { return binding }
  if let .Import(site) = stmt.kind { return site.local }
  let tokens = identifier_tokens(text, stmt.span.start, stmt.span.end)
  if let .ClassDeclared(_) = stmt.kind {
    return null when stmt.name == ""
    return after_keyword(text, tokens, "class")
  }
  if let .Interface(_) = stmt.kind { return after_keyword(text, tokens, "interface") }
  if let .Generic(_) = stmt.kind { return after_keyword(text, tokens, "interface") }
  if let .AmbientInterface(_) = stmt.kind { return after_keyword(text, tokens, "interface") }
  if let .TypeAlias(_) = stmt.kind { return after_keyword(text, tokens, "type") }
  if let .Declare(_) = stmt.kind { return after_keyword(text, tokens, "function") }
  if let .Implementation(_) = stmt.kind { return after_keyword(text, tokens, "function") }
  if let .ModuleStatement(_, inner) = stmt.kind {
    if let .LocalFunction(_) = inner { return after_keyword(text, tokens, "function") }
    if let .EnumDeclaration(_, _, _) = inner { return after_keyword(text, tokens, "enum") }
    if let .NamespaceDeclaration(_, _, _) = inner {
      let namespace = after_keyword(text, tokens, "namespace")
      return namespace when namespace != null
      return after_keyword(text, tokens, "module")
    }
    return named_token(text, tokens, stmt.name) when stmt.name != ""
    return null
  }
  return named_token(text, tokens, stmt.name) when stmt.name != ""
  null
}

pure bind_statement(state: State, text: Str, stmt: model.Statement) -> State {
  guard let span = declaration_span(text, stmt) else { return state }
  let name = stmt.name
  return state when name == ""
  if let .Constant(_) = stmt.kind {
    return declare_module(state, declaration(name, span, false, space_value), block_scoped_variable, block_scoped_variable_excludes)
  }
  if let .ExportInteger(_) = stmt.kind {
    return declare_module(state, declaration(name, span, true, space_value), block_scoped_variable, block_scoped_variable_excludes)
  }
  if let .ExportString(_) = stmt.kind {
    return declare_module(state, declaration(name, span, true, space_value), block_scoped_variable, block_scoped_variable_excludes)
  }
  if let .ExportLet(_) = stmt.kind {
    return declare_module(state, declaration(name, span, true, space_value), block_scoped_variable, block_scoped_variable_excludes)
  }
  if let .ArrowLet(_) = stmt.kind {
    return declare_module(state, declaration(name, span, true, space_value), block_scoped_variable, block_scoped_variable_excludes)
  }
  if let .ExportConstruction(_, _) = stmt.kind {
    return declare_module(state, declaration(name, span, true, space_value), block_scoped_variable, block_scoped_variable_excludes)
  }
  if let .ExportMemberCall(_, _) = stmt.kind {
    return declare_module(state, declaration(name, span, true, space_value), block_scoped_variable, block_scoped_variable_excludes)
  }
  if let .ExportSetter(_) = stmt.kind {
    return declare_module(state, declaration(name, span, true, space_value), block_scoped_variable, block_scoped_variable_excludes)
  }
  if let .Import(_) = stmt.kind {
    return declare_module(state, alias_declaration(name, span), alias_flag, alias_excludes)
  }
  if let .DefaultImport = stmt.kind {
    return declare_module(state, alias_declaration(name, span), alias_flag, alias_excludes)
  }
  if let .NamespaceImport = stmt.kind {
    return declare_module(state, alias_declaration(name, span), alias_flag, alias_excludes)
  }
  if let .TypeOnly(clause) = stmt.kind {
    if clause == .NamedImport {
      return declare_module(state, alias_declaration(name, span), alias_flag, alias_excludes)
    }
    return state
  }
  if let .ExportFunction(signature, _) = stmt.kind {
    return declare_module(state, function_declaration(name, span, signature.exported), function_flag, function_excludes)
  }
  if let .ExportProcedure(_) = stmt.kind {
    return declare_module(state, function_declaration(name, span, true), function_flag, function_excludes)
  }
  if let .Implementation(implementation) = stmt.kind {
    return state when implementation.default_export
    return declare_module(state, function_declaration(name, span, true), function_flag, function_excludes)
  }
  if let .Declare(signature) = stmt.kind {
    return declare_module(state, function_declaration(name, span, signature.exported), function_flag, function_excludes)
  }
  if let .DefaultFunction(_) = stmt.kind { return state }
  if let .ClassDeclared(implementation) = stmt.kind {
    return state when implementation.default_export
    let bound = declare_module(state, declaration(name, span, implementation.exported, space_value_type), class_flag, class_excludes)
    return bind_class_members(bound, text, stmt, implementation.elements)
  }
  if let .Interface(shape) = stmt.kind {
    var decl = declaration(name, span, shape.exported, space_type)
    decl.interface_decl = true
    return declare_module(state, decl, interface_flag, interface_excludes)
  }
  if let .Generic(shape) = stmt.kind {
    var decl = declaration(name, span, shape.exported, space_type)
    decl.interface_decl = true
    return declare_module(state, decl, interface_flag, interface_excludes)
  }
  if let .AmbientInterface(declaration_shape) = stmt.kind {
    var decl = declaration(name, span, declaration_shape.exported, space_type)
    decl.interface_decl = true
    return declare_module(state, decl, interface_flag, interface_excludes)
  }
  if let .TypeAlias(alias) = stmt.kind {
    return declare_module(state, declaration(name, span, alias.exported, space_type), type_alias, type_alias_excludes)
  }
  if let .ModuleStatement(exported, inner) = stmt.kind {
    if let .Declaration(binding, declarators) = inner {
      guard declarators.len() == 1 else { return state }
      return state unless declarators[0].target is .NamePattern(_)
      if binding == .Var {
        return declare_module(state, declaration(name, span, exported, space_value), function_scoped_variable, function_scoped_variable_excludes)
      }
      return declare_module(state, declaration(name, span, exported, space_value), block_scoped_variable, block_scoped_variable_excludes)
    }
    if let .LocalFunction(_) = inner {
      return declare_module(state, function_declaration(name, span, exported), function_flag, function_excludes)
    }
    if let .LocalClass(local_name, _) = inner {
      return state when local_name == ""
      return declare_module(state, declaration(local_name, span, exported, space_value_type), class_flag, class_excludes)
    }
    if let .EnumDeclaration(enum_name, _, form) = inner {
      let flags = if form == .ConstEnum { const_enum } else { regular_enum }
      let excludes = if form == .ConstEnum { 899967 } else { regular_enum_excludes }
      return declare_module(state, declaration(enum_name, span, exported, space_value_type), flags, excludes)
    }
    if let .NamespaceDeclaration(namespace_name, _, _) = inner {
      return state when "." in namespace_name
      let instantiated = model.instantiated(inner)
      if instantiated {
        return declare_module(state, declaration(namespace_name, span, exported, space_value_namespace), value_module, value_module_excludes)
      }
      return declare_module(state, declaration(namespace_name, span, exported, space_namespace), namespace_module, 0)
    }
  }
  state
}


type MemberSite = {name: Str, span: model.Span, static: Bool, kind: Int}

pure skip_trivia(text: Str, at: Int, end: Int) -> Int {
  var i = at
  while i < end {
    let b = text.byte_at(i) ?? -1
    if b in [9, 10, 11, 12, 13, 32] {
      i += 1
      continue
    }
    if b == 47 {
      let n = text.byte_at(i + 1) ?? -1
      if n == 47 {
        i += 2
        while i < end and (text.byte_at(i) ?? -1) != 10 { i += 1 }
        continue
      }
      if n == 42 {
        i += 2
        while i + 1 < end and !((text.byte_at(i) ?? 0) == 42 and (text.byte_at(i + 1) ?? 0) == 47) { i += 1 }
        i += 2
        continue
      }
    }
    break
  }
  i
}

pure skip_string_at(text: Str, at: Int, end: Int) -> Int {
  let quote = text.byte_at(at) ?? -1
  var i = at + 1
  while i < end {
    let c = text.byte_at(i) ?? -1
    if c == 92 {
      i += 2
      continue
    }
    return i + 1 when c == quote
    i += 1
  }
  end
}

pure read_word(text: Str, at: Int, end: Int) -> model.Span? {
  return null when at >= end
  let first = text.byte_at(at) ?? -1
  return null when ! identifier_byte(first) or (first >= 48 and first <= 57)
  var i = at + 1
  while i < end and identifier_byte(text.byte_at(i) ?? -1) { i += 1 }
  model.Span(start: at, end: i)
}

pure starts_member_after(text: Str, at: Int, end: Int) -> Bool {
  let i = skip_trivia(text, at, end)
  return true when i >= end
  let b = text.byte_at(i) ?? -1
  b in [61, 59, 40, 60, 58, 33, 63, 44, 125, 41]
}

pure skip_balanced(text: Str, at: Int, end: Int, open: Int, close: Int) -> Int {
  var depth = 0
  var i = at
  while i < end {
    let b = text.byte_at(i) ?? -1
    if b == 34 or b == 39 or b == 96 {
      i = skip_string_at(text, i, end)
      continue
    }
    if b == 47 {
      let n = text.byte_at(i + 1) ?? -1
      if n == 47 {
        i += 2
        while i < end and (text.byte_at(i) ?? -1) != 10 { i += 1 }
        continue
      }
      if n == 42 {
        i += 2
        while i + 1 < end and !((text.byte_at(i) ?? 0) == 42 and (text.byte_at(i + 1) ?? 0) == 47) { i += 1 }
        i += 2
        continue
      }
    }
    if b == open {
      depth += 1
    } else if b == close {
      depth -= 1
      return i + 1 when depth == 0
    }
    i += 1
  }
  end
}

pure skip_field_tail(text: Str, at: Int, end: Int) -> Int {
  var i = at
  var paren = 0
  var bracket = 0
  var brace = 0
  while i < end {
    let b = text.byte_at(i) ?? -1
    if b == 34 or b == 39 or b == 96 {
      i = skip_string_at(text, i, end)
      continue
    }
    if b == 47 {
      let n = text.byte_at(i + 1) ?? -1
      if n == 47 {
        i += 2
        while i < end and (text.byte_at(i) ?? -1) != 10 { i += 1 }
        continue
      }
      if n == 42 {
        i += 2
        while i + 1 < end and !((text.byte_at(i) ?? 0) == 42 and (text.byte_at(i + 1) ?? 0) == 47) { i += 1 }
        i += 2
        continue
      }
    }
    if b == 40 { paren += 1 } else if b == 41 { paren -= 1 } else if b == 91 { bracket += 1 } else if b == 93 { bracket -= 1 } else if b == 123 { brace += 1 } else if b == 125 {
      if brace == 0 { return i } else { brace -= 1 }
    } else if paren == 0 and bracket == 0 and brace == 0 and (b == 59 or b == 10) { return i + 1 }
    i += 1
  }
  end
}

pure class_member_sites(text: Str, span: model.Span, elements: List[model.ClassElement]) -> List[MemberSite]? {
  var constructors = 0
  for element in elements {
    if let .ComputedName(_) = element.name { return null }
    return null when element.kind is .AccessorField(_)
    if element.kind is .ConstructorBody(_) { constructors += 1 }
    if let .WrittenName(spelling) = element.name {
      continue when element.kind is .EmptyMember or element.kind is .StaticBlock(_)
      return null when spelling == ""
      var i = 0
      while i < spelling.byte_len() {
        let b = spelling.byte_at(i) ?? -1
        return null when ! identifier_byte(b) or (i == 0 and b >= 48 and b <= 57)
        i += 1
      }
    }
  }
  return null when constructors > 1
  var open = span.start
  while open < span.end {
    let b = text.byte_at(open) ?? -1
    if b == 34 or b == 39 or b == 96 { open = skip_string_at(text, open, span.end); continue }
    if b == 47 {
      let n = text.byte_at(open + 1) ?? -1
      if n == 47 {
        open += 2
        while open < span.end and (text.byte_at(open) ?? -1) != 10 { open += 1 }
        continue
      }
      if n == 42 {
        open += 2
        while open + 1 < span.end and !((text.byte_at(open) ?? 0) == 42 and (text.byte_at(open + 1) ?? 0) == 47) { open += 1 }
        open += 2
        continue
      }
    }
    break when b == 123
    open += 1
  }
  return null when open >= span.end
  var cursor = open + 1
  let sites: List[MemberSite] = collect {
    for element in elements {
      cursor = skip_trivia(text, cursor, span.end)
      while cursor < span.end and (text.byte_at(cursor) ?? -1) == 59 {
        cursor = skip_trivia(text, cursor + 1, span.end)
      }

      continue when element.kind is .EmptyMember
      if element.kind is .StaticBlock(_) {
        let word = read_word(text, cursor, span.end)
        return null when word == null
        return null when token_text(text, word) != "static"
        cursor = skip_trivia(text, word?.end ?? cursor, span.end)
        return null when (text.byte_at(cursor) ?? -1) != 123
        cursor = skip_balanced(text, cursor, span.end, 123, 125)
        continue
      }

      if element.static {
        let word = read_word(text, cursor, span.end)
        return null when word == null
        return null when token_text(text, word) != "static"
        cursor = skip_trivia(text, word?.end ?? cursor, span.end)
      }

      if let .GetAccessor(_) = element.kind {
        let word = read_word(text, cursor, span.end)
        return null when word == null or token_text(text, word) != "get"
        cursor = skip_trivia(text, word?.end ?? cursor, span.end)
      } else if let .SetAccessor(_) = element.kind {
        let word = read_word(text, cursor, span.end)
        return null when word == null or token_text(text, word) != "set"
        cursor = skip_trivia(text, word?.end ?? cursor, span.end)
      } else {
        while cursor < span.end {
          cursor = skip_trivia(text, cursor, span.end)
          if (text.byte_at(cursor) ?? -1) == 42 {
            cursor += 1
            continue
          }

          let word = read_word(text, cursor, span.end)
          break when word == null
          let candidate = token_text(text, word)
          if candidate in [
            "abstract",
            "async",
            "declare",
            "override",
            "readonly",
            "public",
            "private",
            "protected",
            "accessor",
          ] {
            break when starts_member_after(text, word.end, span.end)

            cursor = word.end
            continue
          }

          break
        }
      }

      let written = match element.name {
        model.WrittenName(spelling) => spelling,
        model.ComputedName(_) => { return null },
      }
      let name_span = read_word(text, cursor, span.end)
      return null when name_span == null
      return null when token_text(text, name_span) != written
      let at_span = name_span ?? model.Span(start: 0, end: 0)
      let kind = if element.kind is .InitializedField(_) {
        1
      } else if element.kind is .GetAccessor(_) {
        2
      } else if element.kind is .SetAccessor(_) {
        3
      } else if element.kind is .InstanceMethod(_) {
        4
      } else {
        5
      }
      if kind == 5 {
        if element.kind is .ConstructorBody(_) {
          var pos = skip_trivia(text, at_span.end, span.end)
          while pos < span.end and (text.byte_at(pos) ?? -1) != 40 { pos += 1 }
          return null when pos >= span.end
          pos = skip_balanced(text, pos, span.end, 40, 41)
          pos = skip_trivia(text, pos, span.end)
          while pos < span.end and (text.byte_at(pos) ?? -1) != 123 and (text.byte_at(pos) ?? -1) != 59 { pos += 1 }
          return null when pos >= span.end
          if (text.byte_at(pos) ?? -1) == 123 {
            cursor = skip_balanced(text, pos, span.end, 123, 125)
          } else {
            cursor = pos + 1
          }
        } else {
          return null
        }

        continue
      }

      yield MemberSite(name: written, span: at_span, static: element.static, kind:)
      if kind == 1 {
        cursor = skip_field_tail(text, at_span.end, span.end)
      } else {
        var pos = skip_trivia(text, at_span.end, span.end)
        while pos < span.end and (text.byte_at(pos) ?? -1) != 40 { pos += 1 }
        return null when pos >= span.end
        pos = skip_balanced(text, pos, span.end, 40, 41)
        pos = skip_trivia(text, pos, span.end)
        while pos < span.end and (text.byte_at(pos) ?? -1) != 123 and (text.byte_at(pos) ?? -1) != 59 { pos += 1 }
        return null when pos >= span.end
        if (text.byte_at(pos) ?? -1) == 123 {
          cursor = skip_balanced(text, pos, span.end, 123, 125)
        } else {
          cursor = pos + 1
        }
      }
    }
  }
  sites
}

pure bind_class_members(state: State, text: Str, stmt: model.Statement, elements: List[model.ClassElement]) -> State {
  let sites = class_member_sites(text, stmt.span, elements)
  guard let found_sites = sites else {
    return state
  }
  var instance: Map[Symbol] = {}
  var shared: Map[Symbol] = {}
  var next = state
  for site in found_sites {
    var includes = property_flag
    var excludes = property_excludes
    if site.kind == 2 {
      includes = get_accessor
      excludes = get_accessor_excludes
    } else if site.kind == 3 {
      includes = set_accessor
      excludes = set_accessor_excludes
    } else if site.kind == 4 {
      includes = method_flag
      excludes = method_excludes
    }
    var decl = declaration(site.name, site.span, false, 0)
    if site.kind == 4 {
      decl.function_like = true
      decl.body = true
    }
    if site.static {
      let declared = declare_in(shared, decl, includes, excludes, next.issues)
      shared = declared.table
      next.issues = declared.issues
    } else {
      let declared = declare_in(instance, decl, includes, excludes, next.issues)
      instance = declared.table
      next.issues = declared.issues
    }
  }
  var seen: Set[Str] = set.empty()
  for site in found_sites {
    let key = f"{site.static}:{site.name}"
    continue when key in seen
    seen = seen.add(key)
    var methods: List[MemberSite] = []
    var props: List[MemberSite] = []
    for other in found_sites {
      if other.static == site.static and other.name == site.name {
        if other.kind == 4 { methods += [other] } else { props += [other] }
      }
    }
    if methods.len() > 1 {
      for method in methods {
        next.issues += [Issue(span: method.span, code: "TS2393", message: "Duplicate function implementation.")]
      }
    }
    if props.len() > 1 {
      var state_code = 0
      var report = false
      for prop in props {
        let category = if prop.kind == 1 { 1 } else { 2 }
        if state_code == 0 {
          state_code = category
        } else if state_code == 1 or (state_code == 2 and category != 2) {
          report = true
          state_code = 3
        }
      }
      if report {
        for prop in props {
          next.issues += [Issue(span: prop.span, code: "TS2300", message: f"Duplicate identifier '{prop.name}'.")]
        }
      }
    }
  }
  next
}

pure duplicate_functions(symbol: Symbol, issues: List[Issue]) -> List[Issue] {
  return issues when symbol.flags.bit_and(function_flag) == 0
  var bodies = 0
  var functions = 0
  for decl in symbol.declarations {
    if decl.function_like {
      functions += 1
      if decl.body { bodies += 1 }
    }
  }
  return issues when bodies < 2
  var found = issues
  for decl in symbol.declarations {
    if decl.function_like {
      found += [Issue(span: decl.span, code: "TS2393", message: "Duplicate function implementation.")]
    }
  }
  found
}

pure duplicate_exports(symbol: Symbol, issues: List[Issue]) -> List[Issue] {
  guard symbol.flags.bit_and(namespace_flag) == 0 else { return issues }
  var count = 0
  for decl in symbol.declarations {
    if !decl.interface_decl { count += 1 }
  }
  return issues when count <= 1
  return issues when symbol.flags.bit_and(type_alias) != 0 and count <= 2
  var found = issues
  for decl in symbol.declarations {
    if !decl.interface_decl {
      found += [Issue(span: decl.span, code: "TS2323", message: f"Cannot redeclare exported variable '{symbol.name}'.")]
    }
  }
  found
}

pure merged_exports(symbol: Symbol, issues: List[Issue]) -> List[Issue] {
  guard symbol.declarations.len() >= 2 else { return issues }
  var exported_spaces = 0
  var local_spaces = 0
  for decl in symbol.declarations {
    return issues when decl.alias
    if decl.exported { exported_spaces = exported_spaces.bit_or(decl.spaces) } else { local_spaces = local_spaces.bit_or(decl.spaces) }
  }
  let common = exported_spaces.bit_and(local_spaces)
  return issues when common == 0
  var found = issues
  for decl in symbol.declarations {
    if decl.spaces.bit_and(common) != 0 {
      found += [
        Issue(
          span: decl.span,
          code: "TS2395",
          message: f"Individual declarations in merged declaration '{symbol.name}' must be all exported or all local.",
        ),
      ]
    }
  }
  found
}

pure issues_for_symbols(symbols: List[Symbol], exports: List[Symbol], issues: List[Issue]) -> List[Issue] {
  var found = issues
  for symbol in exports { found = duplicate_exports(symbol, found) }
  for symbol in symbols {
    found = duplicate_functions(symbol, found)
    found = merged_exports(symbol, found)
  }
  found
}

pure sort_issues(items: List[Issue]) -> List[Issue] {
  var sorted: List[Issue] = []
  for item in items {
    var at = sorted.len()
    var i = 0
    while i < sorted.len() {
      guard item.span.start >= sorted[i].span.start else {
        at = i
        break
      }
      i += 1
    }
    sorted = sorted[..at] + [item] + sorted[at..sorted.len()]
  }
  sorted
}

pure finalize(file: model.FileId, issues: List[Issue]) -> List[model.Diagnostic] {
  var seen: Set[Str] = set.empty()
  let diagnostics: List[model.Diagnostic] = collect {
    for issue in sort_issues(issues) {
      let key = f"{issue.span.start}:{issue.span.end}:{issue.code}:{issue.message}"
      if key not in seen {
        seen = seen.add(key)
        yield model.Diagnostic(category: .Semantic, code: issue.code, message: issue.message, file:, span: issue.span)
      }
    }
  }
  diagnostics
}

pure function_declaration_statement(stmt: model.Statement) -> Bool {
  if let .ExportFunction(_, _) = stmt.kind { return true }
  if let .ExportProcedure(_) = stmt.kind { return true }
  if let .Implementation(_) = stmt.kind { return true }
  if let .Declare(_) = stmt.kind { return true }
  if let .ModuleStatement(_, inner) = stmt.kind { return inner is .LocalFunction(_) }
  false
}

## Whether a class declaration holds only fields with erased annotations and literal or absent initializers.
export pure simple_class(text: Str, span: model.Span, implementation: model.ClassImplementation) -> Bool {
  if !implementation.type_parameters.is_empty() or implementation.base != null or !implementation.decorators.is_empty() { return false }
  for element in implementation.elements {
    if let .WrittenName(name) = element.name {
      return false when name == ""
      var j = 0
      while j < name.byte_len() {
        let b = name.byte_at(j) ?? -1
        return false when ! identifier_byte(b) or (j == 0 and b >= 48 and b <= 57)
        j += 1
      }
    } else {
      return false
    }
    if let .InitializedField(initial) = element.kind {
      return false when initial != null and ! (initial is .Scalar(_))
    } else {
      return false
    }
  }
  var i = span.start
  while i < span.end {
    let b = text.byte_at(i) ?? -1
    if b == 34 or b == 39 or b == 96 { i = skip_string_at(text, i, span.end); continue }
    if b == 47 {
      let n = text.byte_at(i + 1) ?? -1
      if n == 47 {
        i += 2
        while i < span.end and (text.byte_at(i) ?? -1) != 10 { i += 1 }
        continue
      }
      if n == 42 {
        i += 2
        while i + 1 < span.end and !((text.byte_at(i) ?? 0) == 42 and (text.byte_at(i + 1) ?? 0) == 47) { i += 1 }
        i += 2
        continue
      }
    }
    return false when b in [58, 40, 41, 60, 62, 91, 93, 33, 63, 64]
    i += 1
  }
  true
}

pure collect_names(symbols: List[Symbol], mask: Int) -> List[Str] {
  var seen: Set[Str] = set.empty()
  let names: List[Str] = collect {
    for symbol in symbols {
      if symbol.flags.bit_and(mask) != 0 and symbol.name not in seen {
        seen = seen.add(symbol.name)
        yield symbol.name
      }
    }
  }
  names
}

## Bind module-level declarations and report duplicate diagnostics in source order.
export pure bind(entry: model.Parsed) -> Bound {
  var state = State(locals: {}, exports: {}, fresh_locals: [], fresh_exports: [], issues: [])
  for stmt in entry.statements {
    if function_declaration_statement(stmt) { state = bind_statement(state, entry.source.text, stmt) }
  }
  for stmt in entry.statements {
    if !function_declaration_statement(stmt) { state = bind_statement(state, entry.source.text, stmt) }
  }
  var symbols: List[Symbol] = []
  var export_symbols: List[Symbol] = []
  var local_flags: Map[Int] = {}
  for symbol in state.locals.values() {
    symbols += [symbol]
    for decl in symbol.declarations { local_flags[f"{decl.span.start}"] = symbol.flags }
  }
  for fresh in state.fresh_locals {
    symbols += [fresh]
    for decl in fresh.declarations { local_flags[f"{decl.span.start}"] = fresh.flags }
  }
  for symbol in state.exports.values() {
    symbols += [symbol]
    export_symbols += [symbol]
  }
  for fresh in state.fresh_exports {
    symbols += [fresh]
    export_symbols += [fresh]
  }
  let issues = issues_for_symbols(symbols, export_symbols, state.issues)
  Bound(
    diagnostics: finalize(entry.source.id, issues),
    symbols: state.locals,
    local_flags:,
    values: collect_names(symbols, value_mask),
    types: collect_names(symbols, type_mask),
  )
}
