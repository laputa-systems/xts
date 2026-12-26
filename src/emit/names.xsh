##! Free names of source expressions and statements.
use src.core.model

pure jsx_tag_references(tag: Str) -> List[Str] {
  return [] when ":" in tag
  let root = tag.split(".")[0]
  return [] when root == "" or root == "this"
  return [root] when "." in tag
  let first = root.byte_at(0) ?? -1
  return [] when (first >= 97 and first <= 122) or "-" in root
  [root]
}

pure jsx_attribute_value_names(value: model.JsxAttributeValue) -> List[Str] {
  match value {
    model.JsxString(_) => []
    model.JsxAttributeExpression(expression) => if let inner = expression { expression_names(inner) } else { [] }
    model.JsxAttributeElement(node) => expression_names(node)
  }
}

pure jsx_attribute_names(attribute: model.JsxAttribute) -> List[Str] {
  if let .JsxSpread(expression) = attribute { return expression_names(expression) }
  if let .JsxNamed(_, value) = attribute {
    guard value != null else { return [] }
    return jsx_attribute_value_names(value)
  }
  []
}

pure jsx_child_names(child: model.JsxChild) -> List[Str] {
  match child {
    model.JsxText(_) => []
    model.JsxChildExpression(expression) => if let inner = expression { expression_names(inner) } else { [] }
    model.JsxChildElement(node) => expression_names(node)
  }
}

pure jsx_names(tag: Str, attributes: List[model.JsxAttribute], children: List[model.JsxChild], fragment: Bool) -> List[Str] {
  var references = [if fragment { "@jsxFragment" } else { "@jsx" }, @jsx_tag_references(tag)]
  for attribute in attributes { references += jsx_attribute_names(attribute) }
  for child in children { references += jsx_child_names(child) }
  references
}

## Free names an expression reads or writes, with import.meta and import() as names of their own.
export pure expression_names(value: model.ValueExpression) -> List[Str] {
  if let .JsxElement(tag, attributes, children) = value { return jsx_names(tag, attributes, children, false) }
  if let .JsxSelfClosing(tag, attributes) = value { return jsx_names(tag, attributes, [], false) }
  if let .JsxFragment(children) = value { return jsx_names("", [], children, true) }
  if let .ReadName(name) = value { return [name] }
  if let .AsExpression(inner, _) = value { return expression_names(inner) }
  if let .Negate(input) = value { return expression_names(input) }
  if let .TypeOfValue(input) = value { return expression_names(input) }
  if let .AwaitValue(input) = value { return expression_names(input) }
  if let .Binary(left, _, right) = value { return expression_names(left) + expression_names(right) }
  if let .PropertyAccess(receiver, _) = value { return expression_names(receiver) }
  if let .ParenthesizedValue(inner) = value { return expression_names(inner) }
  if let .Indexed(receiver, index) = value { return expression_names(receiver) + expression_names(index) }
  if let .NonNull(inner) = value { return expression_names(inner) }
  if let .DeleteValue(inner) = value { return expression_names(inner) }
  if let .Update(inner, _) = value { return expression_names(inner) }
  if let .PrefixUpdate(_, inner) = value { return expression_names(inner) }
  if let .Unary(_, inner) = value { return expression_names(inner) }
  if let .Sequence(left, right) = value { return expression_names(left) + expression_names(right) }
  if let .Assignment(target, _, right) = value { return expression_names(target) + expression_names(right) }
  if let .Ternary(test, consequent, alternate) = value {
    return [@expression_names(test), @expression_names(consequent), @expression_names(alternate)]
  }
  if let .TemplateValue(_, spans) = value { return collect { for span in spans { yield @expression_names(span.value) } } }
  if let .FunctionExpression(function) = value { return function_names(function) }
  return ["import.meta"] when value == .ImportMeta
  if let .InvalidImportMeta(name) = value { return ["import." + name] }
  return [] when value is .PrivateName(_)
  if let .YieldValue(operand, _) = value { return if operand == null { [] } else { expression_names(operand) } }
  if let .ClassExpression(name, declaration) = value { return [used for used in class_names(declaration) if used != name] }
  collect {
    if let .ArrayLiteral(items, _) = value {
      for item in items { yield @expression_names(item) }
    } else if let .ObjectLiteral(elements, _) = value {
      for element in elements {
        let nested = element.initializer
        if let key = element.computed { yield @expression_names(key) }
        if nested == null { yield element.name } else { yield @expression_names(nested) }
        if let fallback = element.fallback { yield @expression_names(fallback) }
      }
    } else if let .Construct(callee, arguments) = value {
      yield @expression_names(callee)
      for arg in arguments ?? [] { yield @expression_names(arg) }
    } else if let .Apply(callee, arguments) = value {
      yield @expression_names(callee)
      for arg in arguments { yield @expression_names(arg) }
    } else if let .OptionalCall(callee, arguments) = value {
      yield @expression_names(callee)
      for arg in arguments { yield @expression_names(arg) }
    } else if let .OptionalAccess(receiver, _) = value {
      yield @expression_names(receiver)
    } else if let .OptionalIndex(receiver, index) = value {
      yield @expression_names(receiver)
      yield @expression_names(index)
    } else if let .SpreadValue(inner) = value {
      yield @expression_names(inner)
    } else if let .TaggedTemplate(tag, _, spans) = value {
      yield @expression_names(tag)
      for span in spans { yield @expression_names(span.value) }
    } else if let .ImportCall(_, arguments) = value {
      yield "import()"
      for arg in arguments { yield @expression_names(arg) }
    }
  }
}

## Free names in the keys and defaults of a binding pattern.
export pure pattern_references(pattern: model.Pattern) -> List[Str] {
  collect {
    if let .ObjectPattern(properties, _) = pattern {
      for property in properties {
        if let key = property.computed { yield @expression_names(key) }
        yield @pattern_references(property.target)
        if let fallback = property.fallback { yield @expression_names(fallback) }
      }
    } else if let .ArrayPattern(elements, _) = pattern {
      for element in elements {
        if let target = element.target { yield @pattern_references(target) }
        if let fallback = element.fallback { yield @expression_names(fallback) }
      }
    }
  }
}

## Free names of a function.
export pure function_names(function: model.FunctionValue) -> List[Str] {
  let bound = collect {
    yield function.name when function.form == .ExpressionForm and function.name != ""
    yield "this" when function.form != .ArrowForm
    for parameter in function.parameters { yield @model.pattern_names(parameter.target) }
    if let .ArrowBlock(suite) = function.body { yield @model.hoisted_vars(suite.statements) }
  }
  let referenced = collect {
    for parameter in function.parameters {
      yield @pattern_references(parameter.target)
      if let fallback = parameter.fallback { yield @expression_names(fallback) }
    }
    yield @match function.body {
      model.Concise(value) => expression_names(value)
      model.ArrowBlock(suite) => block_names(suite.statements)
    }
  }
  [name for name in referenced if name not in bound]
}

## Free names of a class.
export pure class_names(declaration: model.ClassImplementation) -> List[Str] {
  collect {
    if let base = declaration.base { yield @expression_names(base) }
    for part in declaration.heritage { yield @expression_names(part.value) }
    for decorator in declaration.decorators { yield @expression_names(decorator) }
    for element in declaration.elements {
      for decorator in element.decorators { yield @expression_names(decorator) }
      if let .ComputedName(key) = element.name { yield @expression_names(key) }
      if let .InitializedField(initial) = element.kind {
        if let value = initial { yield @[name for name in expression_names(value) if name != "this"] }
      } else if let .AccessorField(initial) = element.kind {
        if let value = initial { yield @[name for name in expression_names(value) if name != "this"] }
      } else if let .StaticBlock(suite) = element.kind {
        let hoisted = model.hoisted_vars(suite.statements)
        yield @[name for name in block_names(suite.statements) if name != "this" and name not in hoisted]
      } else if let .InstanceMethod(function) = element.kind {
        yield @function_names(function)
      } else if let .GetAccessor(function) = element.kind {
        yield @function_names(function)
      } else if let .SetAccessor(function) = element.kind {
        yield @function_names(function)
      } else if let .ConstructorBody(function) = element.kind {
        yield @function_names(function)
      }
    }
  }
}

## Free names of a statement list.
export pure block_names(body: List[model.FunctionStatement]) -> List[Str] {
  let declared = collect {
    for item in body {
      var statement = item
      if let .Exported(inner) = item { statement = inner }
      if let .Prefixed(_, inner) = statement { statement = inner }
      if let .Declaration(_, declarators) = statement {
        for declarator in declarators { yield @model.pattern_names(declarator.target) }
      } else if let .LocalFunction(function) = statement {
        yield function.name
      } else if let .LocalClass(name, _) = statement {
        yield name
      } else if let .EnumDeclaration(name, _, _) = statement {
        yield name
      } else if let .EntityImport(name, _) = statement {
        yield name
      } else if let .NamespaceDeclaration(name, _, _) = statement {
        yield name
      }
    }
  }
  let referenced = collect {
    for item in body {
      var statement = item
      if let .Exported(inner) = item { statement = inner }
      if let .Prefixed(_, inner) = statement { statement = inner }
      if let .Reassign(target, right) = statement {
        yield target
        yield @expression_names(right)
        continue
      }
      if let .NamespaceDeclaration(_, members, _) = statement {
        yield @block_names([member.statement for member in members])
        continue
      }
      if let .EntityImport(_, path) = statement {
        yield path[0]
        continue
      }
      if let .Conditional(condition, nested) = statement {
        yield @expression_names(condition)
        yield @block_names(nested.statements)
      } else if let .IfElse(condition, consequent, alternative) = statement {
        yield @expression_names(condition)
        yield @block_names(consequent.statements)
        yield @block_names(alternative.statements)
      } else if let .Declaration(_, declarators) = statement {
        for declarator in declarators {
          yield @pattern_references(declarator.target)
          if let initializer = declarator.initializer { yield @expression_names(initializer) }
        }
      } else if let .LocalFunction(function) = statement {
        yield @function_names(function)
      } else if let .LocalClass(_, declaration) = statement {
        yield @class_names(declaration)
      } else if let .AnonymousDefaultClass(declaration) = statement {
        yield @class_names(declaration)
      } else if let .ExportAssignment(value) = statement {
        yield @expression_names(value)
      } else if let .ExportDefaultValue(value) = statement {
        yield @expression_names(value)
      } else if let .ExportDefaultFunction(function) = statement {
        yield @function_names(function)
      } else if let .While(condition, contents) = statement {
        yield @expression_names(condition)
        yield @block_names(contents.statements)
      } else if let .With(condition, contents) = statement {
        yield @expression_names(condition)
        yield @block_names(contents.statements)
      } else if let .DoWhile(contents, condition) = statement {
        yield @block_names(contents.statements)
        yield @expression_names(condition)
      } else if let .ForLoop(init, test, step, contents) = statement {
        let scoped = collect {
          if let clause = init {
            if let .InitDeclaration(binding, declarators) = clause {
              for declarator in declarators { yield @model.pattern_names(declarator.target) when binding != .Var }
            }
          }
        }
        let inner = collect {
          if let clause = init {
            if let .InitDeclaration(_, declarators) = clause {
              for declarator in declarators {
                yield @pattern_references(declarator.target)
                if let initializer = declarator.initializer { yield @expression_names(initializer) }
              }
            } else if let .InitExpression(value) = clause {
              yield @expression_names(value)
            }
          }
          if let check = test { yield @expression_names(check) }
          if let advance = step { yield @expression_names(advance) }
          yield @block_names(contents.statements)
        }
        yield @[name for name in inner if name not in scoped]
      } else if let .ForEach(_, target, source, contents) = statement {
        let scoped = collect {
          if let .Declared(binding, declarators) = target {
            if binding != .Var {
              for declarator in declarators { yield @model.pattern_names(declarator.target) }
            }
          }
        }
        let inner = collect {
          if let .Declared(_, declarators) = target {
            for declarator in declarators {
              yield @pattern_references(declarator.target)
              if let initializer = declarator.initializer { yield @expression_names(initializer) }
            }
          } else if let .Existing(value) = target {
            yield @expression_names(value)
          }
          yield @block_names(contents.statements)
        }
        yield @expression_names(source)
        yield @[name for name in inner if name not in scoped]
      } else if let .Try(attempt, handler, cleanup) = statement {
        yield @block_names(attempt.statements)
        if let clause = handler {
          var bound = []
          if let binding = clause.binding {
            bound = model.pattern_names(binding)
            yield @pattern_references(binding)
          }
          if let fallback = clause.fallback { yield @expression_names(fallback) }
          yield @[name for name in block_names(clause.body.statements) if name not in bound]
        }
        if let final = cleanup { yield @block_names(final.statements) }
      } else if let .ReturnValue(value) = statement {
        yield @expression_names(value)
      } else if let .ThrowValue(value) = statement {
        yield @expression_names(value)
      } else if let .Evaluate(value) = statement {
        yield @expression_names(value)
      } else if let .Switch(subject, contents) = statement {
        yield @expression_names(subject)
        yield @block_names(contents)
      } else if let .Case(test) = statement {
        yield @expression_names(test)
      } else if let .NestedBlock(contents) = statement {
        yield @block_names(contents.statements)
      } else if let .Labeled(_, labeled) = statement {
        yield @block_names(labeled)
      }
    }
  }
  [name for name in referenced if name not in declared]
}

## Names that keep a module import alive when a top-level statement declares the same name: a function's own name reads from its defaults or body count, and a namespace's own name counts when its members read it.
export pure collision_references(statement: model.FunctionStatement) -> List[Str] {
  if let .Exported(inner) = statement { return collision_references(inner) }
  if let .Prefixed(_, inner) = statement { return collision_references(inner) }
  if let .LocalFunction(function) = statement { return function_names(function) }
  if let .NamespaceDeclaration(_, members, _) = statement { return block_names([member.statement for member in members]) }
  block_names([statement])
}
