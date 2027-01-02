##! Free names of source expressions and statements.
use src.core.model

# `in` and `.len()` copy a list shorter than 16 entries on every use, so a short listed name list is
# turned into a set once before filtering.
pure unlisted(names: List[Str], listed: List[Str]) -> List[Str] {
  let count = listed.len()
  return names when count == 0
  if count < 16 {
    var bag: Set[Str] = set.empty()
    for item in listed { bag = bag.add(item) }
    return [name for name in names if name not in bag]
  }
  [name for name in names if name not in listed]
}

pure jsx_tag_references(tag: Str) -> List[Str] {
  return [] when ":" in tag
  let dot = tag.find(".")
  let root = if dot == null { tag } else { tag.byte_slice(0, dot) }
  return [] when root == "" or root == "this"
  return [root] when dot != null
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
  match attribute {
    model.JsxSpread(expression) => expression_names(expression)
    model.JsxNamed(_, value) => if let inner = value { jsx_attribute_value_names(inner) } else { [] }
  }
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
  match value {
    model.JsxElement(tag, attributes, children) => jsx_names(tag, attributes, children, false)
    model.JsxSelfClosing(tag, attributes) => jsx_names(tag, attributes, [], false)
    model.JsxFragment(children) => jsx_names("", [], children, true)
    model.ReadName(name) => [model.plain_name(name)]
    model.AsExpression(inner, _) => expression_names(inner)
    model.Negate(input) => expression_names(input)
    model.TypeOfValue(input) => expression_names(input)
    model.AwaitValue(input) => expression_names(input)
    model.Binary(left, _, right) => expression_names(left) + expression_names(right)
    model.PropertyAccess(receiver, _) => expression_names(receiver)
    model.ParenthesizedValue(inner) => expression_names(inner)
    model.Indexed(receiver, index) => expression_names(receiver) + expression_names(index)
    model.NonNull(inner) => expression_names(inner)
    model.DeleteValue(inner) => expression_names(inner)
    model.Update(inner, _) => expression_names(inner)
    model.PrefixUpdate(_, inner) => expression_names(inner)
    model.Unary(_, inner) => expression_names(inner)
    model.Sequence(left, right) => expression_names(left) + expression_names(right)
    model.Assignment(target, _, right) => expression_names(target) + expression_names(right)
    model.Ternary(test, consequent, alternate) => [@expression_names(test), @expression_names(consequent), @expression_names(alternate)]
    model.TemplateValue(_, spans) => {
      return [] when spans.is_empty()
      var out = expression_names(spans[0].value)
      for i in range(1, spans.len()) { out += expression_names(spans[i].value) }
      out
    }
    model.FunctionExpression(function) => function_names(function)
    model.ImportMeta => ["import.meta"]
    model.InvalidImportMeta(name) => ["import." + name]
    model.PrivateName(_) => []
    model.YieldValue(operand, _) => if operand == null { [] } else { expression_names(operand) }
    model.ClassExpression(name, declaration) => [used for used in class_names(declaration) if used != name]
    model.ArrayLiteral(items, _) => {
      return [] when items.is_empty()
      var out = expression_names(items[0])
      for i in range(1, items.len()) { out += expression_names(items[i]) }
      out
    }
    model.ObjectLiteral(elements, _) => collect {
      for element in elements {
        let nested = element.initializer
        if let key = element.computed { yield @expression_names(key) }
        if nested == null { yield element.name } else { yield @expression_names(nested) }
        if let fallback = element.fallback { yield @expression_names(fallback) }
      }
    }
    model.Construct(callee, arguments) => {
      var out = expression_names(callee)
      if let args = arguments { for arg in args { out += expression_names(arg) } }
      out
    }
    model.Apply(callee, arguments) => {
      var out = expression_names(callee)
      for arg in arguments { out += expression_names(arg) }
      out
    }
    model.OptionalCall(callee, arguments) => {
      var out = expression_names(callee)
      for arg in arguments { out += expression_names(arg) }
      out
    }
    model.OptionalAccess(receiver, _) => expression_names(receiver)
    model.OptionalIndex(receiver, index) => expression_names(receiver) + expression_names(index)
    model.SpreadValue(inner) => expression_names(inner)
    model.TaggedTemplate(tag, _, spans) => {
      var out = expression_names(tag)
      for span in spans { out += expression_names(span.value) }
      out
    }
    model.ImportCall(_, arguments) => {
      var out = ["import()"]
      for arg in arguments { out += expression_names(arg) }
      out
    }
    else => []
  }
}

## Free names in the keys and defaults of a binding pattern.
export pure pattern_references(pattern: model.Pattern) -> List[Str] {
  match pattern {
    model.ObjectPattern(properties, _) => collect {
      for property in properties {
        if let key = property.computed { yield @expression_names(key) }
        yield @pattern_references(property.target)
        if let fallback = property.fallback { yield @expression_names(fallback) }
      }
    }
    model.ArrayPattern(elements, _) => collect {
      for element in elements {
        if let target = element.target { yield @pattern_references(target) }
        if let fallback = element.fallback { yield @expression_names(fallback) }
      }
    }
    else => []
  }
}

## Free names of a function.
export pure function_names(function: model.FunctionValue) -> List[Str] {
  var bound = []
  if function.form == .ExpressionForm and function.name != "" { bound += [function.name] }
  if function.form != .ArrowForm { bound += ["this"] }
  for parameter in function.parameters { bound += model.pattern_names(parameter.target) }
  var referenced = collect {
    for parameter in function.parameters {
      yield @pattern_references(parameter.target)
      if let fallback = parameter.fallback { yield @expression_names(fallback) }
    }
  }
  match function.body {
    model.Concise(value) => { referenced += expression_names(value) }
    model.ArrowBlock(suite) => {
      bound += model.hoisted_vars(suite.statements)
      referenced += block_names(suite.statements)
    }
  }
  unlisted(referenced, bound)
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
      match element.kind {
        model.InitializedField(initial) => {
          if let value = initial { yield @[name for name in expression_names(value) if name != "this"] }
        }
        model.AccessorField(initial) => {
          if let value = initial { yield @[name for name in expression_names(value) if name != "this"] }
        }
        model.StaticBlock(suite) => {
          let hoisted = model.hoisted_vars(suite.statements)
          yield @unlisted(block_names(suite.statements), ["this", @hoisted])
        }
        model.InstanceMethod(function) => yield @function_names(function)
        model.GetAccessor(function) => yield @function_names(function)
        model.SetAccessor(function) => yield @function_names(function)
        model.ConstructorBody(function) => yield @function_names(function)
        else => {}
      }
    }
  }
}

pure block_declared_inner(statement: model.FunctionStatement) -> List[Str] {
  match statement {
    model.Declaration(_, declarators) => {
      return [] when declarators.is_empty()
      var out = model.pattern_names(declarators[0].target)
      for i in range(1, declarators.len()) { out += model.pattern_names(declarators[i].target) }
      out
    }
    model.LocalFunction(function) => [function.name]
    model.LocalClass(name, _) => [name]
    model.EnumDeclaration(name, _, _) => [name]
    model.EntityImport(name, _) => [name]
    model.NamespaceDeclaration(name, _, _) => [name]
    else => []
  }
}

pure block_referenced_inner(statement: model.FunctionStatement) -> List[Str] {
  match statement {
    model.Reassign(target, right) => [model.plain_name(target), @expression_names(right)]
    model.NamespaceDeclaration(_, members, _) => block_names([member.statement for member in members])
    model.EntityImport(_, path) => [path[0]]
    model.Conditional(condition, nested) => [@expression_names(condition), @block_names(nested.statements)]
    model.IfElse(condition, consequent, alternative) => [@expression_names(condition), @block_names(consequent.statements), @block_names(alternative.statements)]
    model.Declaration(_, declarators) => collect {
      for declarator in declarators {
        yield @pattern_references(declarator.target)
        if let initializer = declarator.initializer { yield @expression_names(initializer) }
      }
    }
    model.LocalFunction(function) => function_names(function)
    model.LocalClass(_, declaration) => class_names(declaration)
    model.AnonymousDefaultClass(declaration) => class_names(declaration)
    model.ExportAssignment(value) => expression_names(value)
    model.ExportDefaultValue(value) => expression_names(value)
    model.ExportDefaultFunction(function) => function_names(function)
    model.While(condition, contents) => [@expression_names(condition), @block_names(contents.statements)]
    model.With(condition, contents) => [@expression_names(condition), @block_names(contents.statements)]
    model.DoWhile(contents, condition) => [@block_names(contents.statements), @expression_names(condition)]
    model.ForLoop(init, test, step, contents) => {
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
      unlisted(inner, scoped)
    }
    model.ForEach(_, target, source, contents) => {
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
      [@expression_names(source), @unlisted(inner, scoped)]
    }
    model.Try(attempt, handler, cleanup) => collect {
      yield @block_names(attempt.statements)
      if let clause = handler {
        var bound = []
        if let binding = clause.binding {
          bound = model.pattern_names(binding)
          yield @pattern_references(binding)
        }
        if let fallback = clause.fallback { yield @expression_names(fallback) }
        yield @unlisted(block_names(clause.body.statements), bound)
      }
      if let final = cleanup { yield @block_names(final.statements) }
    }
    model.ReturnValue(value) => expression_names(value)
    model.ThrowValue(value) => expression_names(value)
    model.Evaluate(value) => expression_names(value)
    model.Switch(subject, contents) => [@expression_names(subject), @block_names(contents)]
    model.Case(test) => expression_names(test)
    model.NestedBlock(contents) => block_names(contents.statements)
    model.Labeled(_, labeled) => block_names(labeled)
    else => []
  }
}

## Free names of a statement list.
export pure block_names(body: List[model.FunctionStatement]) -> List[Str] {
  var declared = []
  var referenced = []
  for index in range(body.len()) {
    match body[index] {
      model.Exported(inner) => {
        if let .Prefixed(_, deeper) = inner {
          declared += block_declared_inner(deeper)
          referenced += block_referenced_inner(deeper)
        } else {
          declared += block_declared_inner(inner)
          referenced += block_referenced_inner(inner)
        }
      }
      model.Prefixed(_, inner) => {
        declared += block_declared_inner(inner)
        referenced += block_referenced_inner(inner)
      }
      model.Declaration(_, declarators) => {
        for declarator in declarators {
          declared += model.pattern_names(declarator.target)
          referenced += pattern_references(declarator.target)
          if let initializer = declarator.initializer { referenced += expression_names(initializer) }
        }
      }
      model.LocalFunction(function) => {
        declared += [function.name]
        referenced += function_names(function)
      }
      model.LocalClass(name, declaration) => {
        declared += [name]
        referenced += class_names(declaration)
      }
      model.AnonymousDefaultClass(declaration) => { referenced += class_names(declaration) }
      model.EnumDeclaration(name, _, _) => { declared += [name] }
      model.EntityImport(name, path) => {
        declared += [name]
        referenced += [path[0]]
      }
      model.NamespaceDeclaration(name, members, _) => {
        declared += [name]
        referenced += block_names([member.statement for member in members])
      }
      model.Reassign(target, right) => {
        referenced += [model.plain_name(target)]
        referenced += expression_names(right)
      }
      model.Conditional(condition, nested) => {
        referenced += expression_names(condition)
        referenced += block_names(nested.statements)
      }
      model.IfElse(condition, consequent, alternative) => {
        referenced += expression_names(condition)
        referenced += block_names(consequent.statements)
        referenced += block_names(alternative.statements)
      }
      model.ExportAssignment(value) => { referenced += expression_names(value) }
      model.ExportDefaultValue(value) => { referenced += expression_names(value) }
      model.ExportDefaultFunction(function) => { referenced += function_names(function) }
      model.While(condition, contents) => {
        referenced += expression_names(condition)
        referenced += block_names(contents.statements)
      }
      model.With(condition, contents) => {
        referenced += expression_names(condition)
        referenced += block_names(contents.statements)
      }
      model.DoWhile(contents, condition) => {
        referenced += block_names(contents.statements)
        referenced += expression_names(condition)
      }
      model.ForLoop(init, test, step, contents) => {
        let scoped = collect {
          if let clause = init {
            if let .InitDeclaration(binding, declarators) = clause {
              for declarator in declarators {
                yield @model.pattern_names(declarator.target) when binding != .Var
              }
            }
          }
        }
        let inner = collect {
          if let clause = init {
            match clause {
              model.InitDeclaration(_, declarators) => {
                for declarator in declarators {
                  yield @pattern_references(declarator.target)
                  if let initializer = declarator.initializer { yield @expression_names(initializer) }
                }
              }
              model.InitExpression(value) => { yield @expression_names(value) }
            }
          }
          if let check = test { yield @expression_names(check) }
          if let advance = step { yield @expression_names(advance) }
          yield @block_names(contents.statements)
        }
        referenced += unlisted(inner, scoped)
      }
      model.ForEach(_, target, source, contents) => {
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
        referenced += expression_names(source)
        referenced += unlisted(inner, scoped)
      }
      model.Try(attempt, handler, cleanup) => {
        referenced += block_names(attempt.statements)
        if let clause = handler {
          var bound = []
          if let binding = clause.binding {
            bound = model.pattern_names(binding)
            referenced += pattern_references(binding)
          }
          if let fallback = clause.fallback { referenced += expression_names(fallback) }
          referenced += unlisted(block_names(clause.body.statements), bound)
        }
        if let final = cleanup { referenced += block_names(final.statements) }
      }
      model.ReturnValue(value) => { referenced += expression_names(value) }
      model.ThrowValue(value) => { referenced += expression_names(value) }
      model.Evaluate(value) => { referenced += expression_names(value) }
      model.Switch(subject, contents) => {
        referenced += expression_names(subject)
        referenced += block_names(contents)
      }
      model.Case(test) => { referenced += expression_names(test) }
      model.NestedBlock(contents) => { referenced += block_names(contents.statements) }
      model.Labeled(_, labeled) => { referenced += block_names(labeled) }
      else => {}
    }
  }
  unlisted(referenced, declared)
}

## Names that keep a module import alive when a top-level statement declares the same name: a function's own name reads from its defaults or body count, and a namespace's own name counts when its members read it.
export pure collision_references(statement: model.FunctionStatement) -> List[Str] {
  match statement {
    model.Exported(inner) => collision_references(inner)
    model.Prefixed(_, inner) => collision_references(inner)
    model.LocalFunction(function) => function_names(function)
    model.NamespaceDeclaration(_, members, _) => block_names([member.statement for member in members])
    else => block_names([statement])
  }
}
