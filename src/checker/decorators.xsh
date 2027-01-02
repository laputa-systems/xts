##! Resolve class member decorator call signatures against the decorator context types.
use src.core.model

enum Argument { FunctionValue, UndefinedValue, AccessorTarget, MethodContext, GetterContext, SetterContext, FieldContext, AccessorContext }

enum Fit { Compatible, Conflicting, Unknown }

type DecoratorParameter = {kind: model.ParameterKind, annotation: model.SignatureType?, optional: Bool}

type Callable = {parameters: List[DecoratorParameter], result: model.SignatureType?, returned: model.ValueExpression? = null}

type Scope = {callables: Map[Callable], values: Map[model.SignatureType], aliases: Map[model.SignatureType], qualified: Map[Callable] = {}}

pure empty_scope() -> Scope {
  Scope(callables: {}, values: {}, aliases: {}, qualified: {})
}

pure declared_parameters(parameters: List[model.Parameter]) -> List[DecoratorParameter] {
  collect {
    for parameter in parameters {
      continue when parameter.kind == .ThisParameter
      yield DecoratorParameter(kind: parameter.kind, annotation: parameter.target, optional: parameter.kind == .OptionalParameter)
    }
  }
}

pure bound_parameters(parameters: List[model.ParameterBinding]) -> List[DecoratorParameter] {
  collect {
    for parameter in parameters {
      continue when parameter.kind == .ThisParameter
      yield DecoratorParameter(kind: parameter.kind, annotation: parameter.annotation, optional: parameter.kind == .OptionalParameter or parameter.fallback != null)
    }
  }
}

pure suite_return(suite: model.Suite, result: model.SignatureType?) -> model.ValueExpression? {
  return null unless result == null
  var found: model.ValueExpression? = null
  var count = 0
  for stmt in suite.statements {
    if let .ReturnValue(value) = stmt {
      count += 1
      found = value
    }
  }
  return found when count == 1
  null
}

pure function_callable(function: model.FunctionValue) -> Callable {
  var returned: model.ValueExpression? = null
  if let .ArrowBlock(suite) = function.body { returned = suite_return(suite, function.result) }
  Callable(parameters: bound_parameters(function.parameters), result: function.result, returned:)
}

pure signature_callable(signature: model.Signature) -> Callable {
  Callable(parameters: declared_parameters(signature.parameters), result: signature.result)
}

pure arrow_callable(arrow: model.ArrowDeclaration) -> Callable {
  let parameters = collect {
    for parameter in arrow.parameters {
      yield DecoratorParameter(kind: .RequiredParameter, annotation: parameter.target, optional: false)
    }
  }
  Callable(parameters:, result: arrow.result)
}

pure statement_declarations(statements: List[model.Statement], outer: Scope) -> Scope {
  var callables = outer.callables
  var values = outer.values
  var aliases = outer.aliases
  var qualified = outer.qualified
  for stmt in statements {
    if let .TypeAlias(alias) = stmt.kind {
      if stmt.name != "" { aliases[stmt.name] = alias.target }
    } else if let .Declare(signature) = stmt.kind {
      if stmt.name != "" { callables[stmt.name] = signature_callable(signature) }
    } else if let .ExportFunction(signature, _) = stmt.kind {
      if stmt.name != "" { callables[stmt.name] = signature_callable(signature) }
    } else if let .Implementation(implementation) = stmt.kind {
      if stmt.name != "" { callables[stmt.name] = Callable(parameters: declared_parameters(implementation.parameters), result: implementation.result, returned: suite_return(implementation.body, implementation.result)) }
    } else if let .ArrowLet(arrow) = stmt.kind {
      if stmt.name != "" { callables[stmt.name] = arrow_callable(arrow) }
    } else if let .Ambient(variable) = stmt.kind {
      if stmt.name != "" and variable.targets.len() == 1 and variable.targets[0].argument == "" {
        values[stmt.name] = .NamedType([variable.targets[0].name], [])
      }
    } else if let .AmbientTyped(_, _, target) = stmt.kind {
      if stmt.name != "" { values[stmt.name] = target }
    } else if let .AmbientVariable(_, _, target) = stmt.kind {
      if stmt.name != "" { values[stmt.name] = target }
    } else if let .ModuleStatement(_, inner) = stmt.kind {
      if let .LocalFunction(function) = inner {
        if stmt.name != "" { callables[stmt.name] = function_callable(function) }
      }
      if let .Declaration(_, declarators) = inner {
        for declarator in declarators {
          if let .NamePattern(name_raw) = declarator.target {
            let name = model.plain_name(name_raw)
            if let annotation = declarator.annotation { values[name] = annotation }
            if let initializer = declarator.initializer {
              if let .FunctionExpression(function) = initializer { callables[name] = function_callable(function) }
            }
          }
        }
      }
      if let .LocalType(name, alias) = inner { aliases[name] = alias.target }
      if let .NamespaceDeclaration(name, members, _) = inner {
        let space = namespace_declarations(members, Scope(callables:, values:, aliases:, qualified:))
        for member in space.callables.keys() { qualified[name + "." + member] = space.callables[member] }
      }
    }
  }
  Scope(callables:, values:, aliases:, qualified:)
}

pure namespace_declarations(members: List[model.NamespaceMember], outer: Scope) -> Scope {
  var callables = outer.callables
  var values = outer.values
  var aliases = outer.aliases
  var qualified = outer.qualified
  for member in members {
    if let .LocalFunction(function) = member.statement {
      if function.name != "" { callables[function.name] = function_callable(function) }
    }
    if let .Declaration(_, declarators) = member.statement {
      for declarator in declarators {
        if let .NamePattern(name_raw) = declarator.target {
          let name = model.plain_name(name_raw)
          if let annotation = declarator.annotation { values[name] = annotation }
          if let initializer = declarator.initializer {
            if let .FunctionExpression(function) = initializer { callables[name] = function_callable(function) }
          }
        }
      }
    }
    if let .LocalType(name, alias) = member.statement { aliases[name] = alias.target }
  }
  Scope(callables:, values:, aliases:, qualified:)
}

pure lib_callable(path: List[Str]) -> Callable? {
  return null unless path.len() == 1
  let name = path[0]
  let object: model.SignatureType = .NamedType(["Object"], [])
  let key: model.SignatureType = .UnionType([.NamedType(["string"], []), .NamedType(["symbol"], [])])
  let required: model.ParameterKind = .RequiredParameter
  let void_result: model.SignatureType = .NamedType(["void"], [])
  if name == "PropertyDecorator" {
    return Callable(parameters: [DecoratorParameter(kind: required, annotation: object, optional: false), DecoratorParameter(kind: required, annotation: key, optional: false)], result: void_result)
  }
  if name == "MethodDecorator" {
    let descriptor: model.SignatureType = .NamedType(["TypedPropertyDescriptor"], [.NamedType(["T"], [])])
    return Callable(parameters: [DecoratorParameter(kind: required, annotation: object, optional: false), DecoratorParameter(kind: required, annotation: key, optional: false), DecoratorParameter(kind: required, annotation: descriptor, optional: false)], result: void_result)
  }
  if name == "ParameterDecorator" {
    let index: model.SignatureType = .NamedType(["number"], [])
    return Callable(parameters: [DecoratorParameter(kind: required, annotation: object, optional: false), DecoratorParameter(kind: required, annotation: key, optional: false), DecoratorParameter(kind: required, annotation: index, optional: false)], result: void_result)
  }
  if name == "ClassDecorator" {
    let target: model.SignatureType = .NamedType(["Function"], [])
    return Callable(parameters: [DecoratorParameter(kind: required, annotation: target, optional: false)], result: void_result)
  }
  null
}

pure resolve_type(t: model.SignatureType, scope: Scope, depth: Int) -> Callable? {
  return null when depth > 8
  if let .ParenthesizedType(inner) = t { return resolve_type(inner, scope, depth + 1) }
  if let .FunctionType(_, parameters, result) = t {
    return Callable(parameters: declared_parameters(parameters), result:)
  }
  if let .NamedType(path, _) = t {
    if path.len() == 1 {
      if let Ok(alias) = scope.aliases.get(path[0]) { return resolve_type(alias, scope, depth + 1) }
    }
    if let known = lib_callable(path) { return known }
  }
  null
}

pure resolve_name(name: Str, scope: Scope, depth: Int) -> Callable? {
  if let Ok(callable) = scope.callables.get(name) { return callable }
  if let Ok(value) = scope.values.get(name) { return resolve_type(value, scope, depth + 1) }
  null
}

pure resolve_expression(expression: model.ValueExpression, scope: Scope, depth: Int) -> Callable? {
  return null when depth > 8
  if let .ParenthesizedValue(inner) = expression { return resolve_expression(inner, scope, depth + 1) }
  if let .FunctionExpression(function) = expression { return function_callable(function) }
  if let .ReadName(name_raw) = expression { let name = model.plain_name(name_raw); return resolve_name(name, scope, depth) }
  if let .PropertyAccess(target, member) = expression {
    if let .ReadName(name_raw) = target {
      let name = model.plain_name(name_raw)
      if let Ok(found) = scope.qualified.get(name + "." + member) { return found }
    }
  }
  if let .Apply(callee, _) = expression {
    if let .ReadName(name_raw) = callee {
      let name = model.plain_name(name_raw)
      if let found = resolve_name(name, scope, depth) {
        if let result = found.result { return resolve_type(result, scope, depth + 1) }
        if let returned = found.returned { return resolve_expression(returned, scope, depth + 1) }
      }
    }
  }
  null
}

pure accepts_void(annotation: model.SignatureType?) -> Bool {
  guard let t = annotation else { return false }
  accepts_void_type(t, 0)
}

pure accepts_void_type(t: model.SignatureType, depth: Int) -> Bool {
  return false when depth > 8
  if let .ParenthesizedType(inner) = t { return accepts_void_type(inner, depth + 1) }
  if let .UnionType(parts) = t {
    for part in parts { return true when accepts_void_type(part, depth + 1) }
    return false
  }
  if let .NamedType(path, arguments) = t { return path.len() == 1 and arguments.is_empty() and path[0] == "void" }
  false
}

pure rest_element_type(annotation: model.SignatureType) -> model.SignatureType? {
  if let .TupleType(elements) = annotation {
    if !elements.is_empty() and elements[-1].marker == .RestElement {
      if let .ArrayType(inner) = elements[-1].target { return inner }
    }
    return null
  }
  if let .ArrayType(inner) = annotation { return inner }
  if let .NamedType(path, arguments) = annotation {
    return arguments[0] when path.len() == 1 and path[0] == "Array" and arguments.len() == 1
  }
  null
}

pure optional_undefined(t: model.SignatureType) -> model.SignatureType {
  if let .UnionType(parts) = t {
    for part in parts {
      if let .NamedType(path, arguments) = part {
        return t when path.len() == 1 and arguments.is_empty() and path[0] == "undefined"
      }
    }
  }
  .UnionType([t, .NamedType(["undefined"], [])])
}

pure parameter_type(parameter: DecoratorParameter) -> model.SignatureType? {
  guard let t = parameter.annotation else { return null }
  return optional_undefined(t) when parameter.optional
  t
}

pure parameter_at(parameters: List[DecoratorParameter], index: Int) -> model.SignatureType? {
  let count = parameters.len()
  return null when index < 0 or count == 0
  let last = parameters[-1]
  if last.kind != .RestParameter {
    return parameter_type(parameters[index]) when index < count
    return null
  }
  let fixed = count - 1
  return parameter_type(parameters[index]) when index < fixed
  let offset = index - fixed
  guard let annotation = last.annotation else { return null }
  if let .TupleType(elements) = annotation {
    guard offset < elements.len() else { return rest_element_type(annotation) }
    return optional_undefined(elements[offset].target) when elements[offset].marker == .OptionalElement
    return elements[offset].target
  }
  rest_element_type(annotation)
}

pure arity_conflict(parameters: List[DecoratorParameter]) -> Bool {
  let count = parameters.len()
  guard count > 0 else { return false }
  let last = parameters[-1]
  var param_count = count
  var minimum = 0
  var effective_rest = false
  if last.kind == .RestParameter {
    var elements: List[model.TupleElement] = []
    if let annotation = last.annotation {
      if let .TupleType(parts) = annotation { elements = parts }
    }
    if elements.is_empty() {
      effective_rest = true
      for index in range(count - 1) {
        if parameters[index].kind == .RequiredParameter and !parameters[index].optional { minimum += 1 }
      }
    } else {
      var variable = false
      var fixed = 0
      var required = 0
      var leading = true
      for element in elements {
        if element.marker == .RestElement { variable = true }
        if !variable { fixed += 1 }
        if leading and element.marker == .FixedElement { required += 1 } else { leading = false }
      }
      param_count = count + fixed - (if variable { 0 } else { 1 })
      minimum = count - 1 + required
      effective_rest = variable
    }
  } else {
    for parameter in parameters {
      if parameter.kind == .RequiredParameter and !parameter.optional { minimum += 1 }
    }
  }
  let arg_count = if param_count < 1 { 1 } else if param_count > 2 { 2 } else { param_count }
  return true when !effective_rest and arg_count > param_count
  return false when arg_count >= minimum
  var index = arg_count
  while index < minimum {
    guard accepts_void(parameter_at(parameters, index)) else { return true }
    index += 1
  }
  false
}

pure fits(annotation: model.SignatureType?, argument: Argument, aliases: Map[model.SignatureType], depth: Int) -> Fit {
  guard let t = annotation else { return .Compatible }
  fits_type(t, argument, aliases, depth)
}

pure fits_type(t: model.SignatureType, argument: Argument, aliases: Map[model.SignatureType], depth: Int) -> Fit {
  return .Unknown when depth > 8
  if let .ParenthesizedType(inner) = t { return fits_type(inner, argument, aliases, depth + 1) }
  if let .UnionType(parts) = t {
    var unknown = false
    for part in parts {
      let fit = fits_type(part, argument, aliases, depth + 1)
      return .Compatible when fit == .Compatible
      if fit == .Unknown { unknown = true }
    }
    return .Unknown when unknown
    return .Conflicting
  }
  if let .IntersectionType(parts) = t {
    var unknown = false
    for part in parts {
      let fit = fits_type(part, argument, aliases, depth + 1)
      return .Conflicting when fit == .Conflicting
      if fit == .Unknown { unknown = true }
    }
    return .Unknown when unknown
    return .Compatible
  }
  if let .NamedType(path, _) = t {
    return fits_named(path, argument, aliases, depth) when path.len() == 1
    return .Unknown
  }
  return .Conflicting when t is .LiteralTypeNode(_)
  if let .ObjectType(members) = t {
    return .Conflicting when argument == .UndefinedValue
    return .Compatible when members.is_empty()
    return .Unknown
  }
  if t is .FunctionType(_, _, _) or t is .ConstructorType(_, _, _, _) {
    return .Unknown when argument == .FunctionValue
    return .Conflicting
  }
  .Unknown
}

pure fits_named(path: List[Str], argument: Argument, aliases: Map[model.SignatureType], depth: Int) -> Fit {
  let name = path[0]
  if let Ok(alias) = aliases.get(name) { return fits_type(alias, argument, aliases, depth + 1) }
  return .Compatible when name == "any" or name == "unknown"
  return .Conflicting when name == "never" or name == "null"
  if name == "undefined" or name == "void" { return .Compatible when argument == .UndefinedValue; return .Conflicting }
  return .Conflicting when name in ["string", "number", "boolean", "symbol", "bigint"]
  if name == "object" or name == "Object" { return .Conflicting when argument == .UndefinedValue; return .Compatible }
  if name == "Function" { return .Compatible when argument == .FunctionValue; return .Conflicting }
  if name == "DecoratorContext" {
    return .Compatible when argument == .MethodContext or argument == .GetterContext or argument == .SetterContext or argument == .FieldContext or argument == .AccessorContext
    return .Conflicting
  }
  if name == "ClassMethodDecoratorContext" { return .Compatible when argument == .MethodContext; return .Conflicting }
  if name == "ClassGetterDecoratorContext" { return .Compatible when argument == .GetterContext; return .Conflicting }
  if name == "ClassSetterDecoratorContext" { return .Compatible when argument == .SetterContext; return .Conflicting }
  if name == "ClassFieldDecoratorContext" { return .Compatible when argument == .FieldContext; return .Conflicting }
  if name == "ClassAccessorDecoratorContext" { return .Compatible when argument == .AccessorContext; return .Conflicting }
  .Unknown
}

pure member_arguments(kind: model.ElementKind) -> List[Argument]? {
  return [FunctionValue, MethodContext] when kind is .InstanceMethod(_)
  return [FunctionValue, GetterContext] when kind is .GetAccessor(_)
  return [FunctionValue, SetterContext] when kind is .SetAccessor(_)
  return [UndefinedValue, FieldContext] when kind is .InitializedField(_)
  return [AccessorTarget, AccessorContext] when kind is .AccessorField(_)
  null
}

pure known_non_callable(t: model.SignatureType, scope: Scope, depth: Int) -> Bool {
  return false when depth > 8
  if let .ParenthesizedType(inner) = t { return known_non_callable(inner, scope, depth + 1) }
  if let .UnionType(parts) = t {
    for part in parts {
      continue when known_non_callable(part, scope, depth + 1)
      return false
    }
    return true
  }
  if let .NamedType(path, arguments) = t {
    return false unless path.len() == 1 and arguments.is_empty()
    if let Ok(annotation) = scope.aliases.get(path[0]) { return known_non_callable(annotation, scope, depth + 1) }
    return path[0] in ["number", "string", "boolean", "bigint", "symbol", "void", "undefined", "null", "never"]
  }
  t is .LiteralTypeNode(_)
}

pure not_callable_expression(expression: model.ValueExpression, scope: Scope, depth: Int) -> Bool {
  return false when depth > 8
  if let .ParenthesizedValue(inner) = expression { return not_callable_expression(inner, scope, depth + 1) }
  if let .ReadName(name_raw) = expression {
    let name = model.plain_name(name_raw)
    if let Ok(annotation) = scope.values.get(name) { return known_non_callable(annotation, scope, 0) }
    return false
  }
  if let .Apply(callee, _) = expression {
    if let .ReadName(name_raw) = callee {
      let name = model.plain_name(name_raw)
      if let found = resolve_name(name, scope, depth) {
        guard let result = found.result else { return false }
        return known_non_callable(result, scope, 0)
      }
    }
  }
  false
}

pure argument_conflict(parameters: List[DecoratorParameter], arguments: List[Argument], scope: Scope) -> Bool {
  for index in range(arguments.len()) {
    let annotation = parameter_at(parameters, index)
    return true when fits(annotation, arguments[index], scope.aliases, 0) == .Conflicting
  }
  false
}

pure diagnostic(entry: model.Parsed, code: Str, message: Str, at: Int) -> model.Diagnostic {
  model.Diagnostic(category: .Semantic, code:, message:, file: entry.source.id, span: model.Span(start: at, end: at + 1))
}

pure class_diagnostics(entry: model.Parsed, implementation: model.ClassImplementation, scope: Scope) -> List[model.Diagnostic] {
  collect {
    for element in implementation.elements {
      continue when element.decorators.is_empty()
      guard let arguments = member_arguments(element.kind) else { continue }
      let method_like = element.kind is .InstanceMethod(_) or element.kind is .GetAccessor(_) or element.kind is .SetAccessor(_)
      let code = if method_like { "TS1241" } else { "TS1240" }
      let message = if method_like { "Unable to resolve signature of method decorator when called as an expression." } else { "Unable to resolve signature of property decorator when called as an expression." }
      for index in range(element.decorators.len()) {
        continue when index >= element.decorator_sites.len()
        let site = element.decorator_sites[index]
        guard let resolved = resolve_expression(element.decorators[index], scope, 0) else {
          if not_callable_expression(element.decorators[index], scope, 0) {
            yield diagnostic(entry, code, message, site.start)
          }
          continue
        }
        let parameters = resolved.parameters
        continue when parameters.is_empty()
        if arity_conflict(parameters) {
          yield diagnostic(entry, code, message, site.at)
        } else if argument_conflict(parameters, arguments, scope) {
          yield diagnostic(entry, code, message, site.start)
        }
      }
    }
  }
}

pure namespace_diagnostics(entry: model.Parsed, members: List[model.NamespaceMember], outer: Scope) -> List[model.Diagnostic] {
  let scope = namespace_declarations(members, outer)
  collect {
    for member in members {
      if let .LocalClass(_, implementation) = member.statement {
        yield @class_diagnostics(entry, implementation, scope)
      }
      if let .NamespaceDeclaration(_, nested, _) = member.statement {
        yield @namespace_diagnostics(entry, nested, scope)
      }
    }
  }
}

pure check_statements(entry: model.Parsed, statements: List[model.Statement], scope: Scope) -> List[model.Diagnostic] {
  collect {
    for stmt in statements {
      if let .ClassDeclared(implementation) = stmt.kind {
        yield @class_diagnostics(entry, implementation, scope)
      }
      if let .ModuleStatement(_, inner) = stmt.kind {
        if let .NamespaceDeclaration(_, members, _) = inner {
          yield @namespace_diagnostics(entry, members, scope)
        }
      }
    }
  }
}

## Decorator signature diagnostics for the class members of one parsed file.
export pure member_decorators(entry: model.Parsed) -> List[model.Diagnostic] {
  let scope = statement_declarations(entry.statements, empty_scope())
  check_statements(entry, entry.statements, scope)
}
