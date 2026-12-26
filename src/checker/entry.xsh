##! Entry-module semantic diagnostics decided after the parser builds statements.
use src.core.constants
use src.core.model
use src.scanner.scanner

enum Primitive { LitNumber(Str), LitString(Str), LitBoolean(Bool) }

const global_values = [
  "AggregateError", "Array", "ArrayBuffer", "AsyncFunction", "AsyncGenerator", "AsyncIterable", "Atomics", "BigInt",
  "BigInt64Array", "BigUint64Array", "Boolean", "DataView", "Date", "Error", "EvalError", "FinalizationRegistry",
  "Float32Array", "Float64Array", "Function", "Generator", "Infinity", "Int16Array", "Int32Array", "Int8Array",
  "Intl", "JSON", "Map", "Math", "NaN", "Number", "Object", "Promise", "Proxy", "RangeError", "ReferenceError",
  "Reflect", "RegExp", "Set", "SharedArrayBuffer", "String", "Symbol", "SyntaxError", "TypeError", "URIError",
  "Uint16Array", "Uint32Array", "Uint8Array", "Uint8ClampedArray", "WeakMap", "WeakRef", "WeakSet",
  "decodeURI", "decodeURIComponent", "encodeURI", "encodeURIComponent", "escape", "eval", "globalThis", "isFinite",
  "isNaN", "parseFloat", "parseInt", "undefined", "unescape",
  "alert", "atob", "btoa", "cancelAnimationFrame", "clearInterval", "clearTimeout", "confirm", "console", "crypto",
  "document", "fetch", "history", "localStorage", "location", "navigator", "performance", "prompt",
  "queueMicrotask", "requestAnimationFrame", "screen", "sessionStorage", "setInterval", "setTimeout",
  "structuredClone", "window",
  "AbortController", "AbortSignal", "Blob", "CSS", "CustomEvent", "DOMParser", "DOMException", "Document",
  "DocumentFragment", "Element", "Event", "EventTarget", "File", "FileList", "FileReader", "FormData", "Headers",
  "HTMLElement", "HTMLAnchorElement", "HTMLBodyElement", "HTMLBRElement", "HTMLButtonElement",
  "HTMLCanvasElement", "HTMLCollection", "HTMLDataElement", "HTMLDataListElement", "HTMLDetailsElement",
  "HTMLDialogElement", "HTMLDivElement", "HTMLEmbedElement", "HTMLFieldSetElement", "HTMLFormElement",
  "HTMLFrameElement", "HTMLHeadElement", "HTMLHeadingElement", "HTMLHRElement", "HTMLHtmlElement",
  "HTMLIFrameElement", "HTMLImageElement", "HTMLInputElement", "HTMLLabelElement", "HTMLLegendElement",
  "HTMLLIElement", "HTMLLinkElement", "HTMLMapElement", "HTMLMenuElement", "HTMLMetaElement", "HTMLMeterElement",
  "HTMLModElement", "HTMLObjectElement", "HTMLOListElement", "HTMLOptGroupElement", "HTMLOptionElement",
  "HTMLOutputElement", "HTMLParagraphElement", "HTMLParamElement", "HTMLPictureElement", "HTMLPreElement",
  "HTMLProgressElement", "HTMLQuoteElement", "HTMLScriptElement", "HTMLSelectElement", "HTMLSlotElement",
  "HTMLSourceElement", "HTMLSpanElement", "HTMLStyleElement", "HTMLTableCaptionElement", "HTMLTableCellElement",
  "HTMLTableColElement", "HTMLTableElement", "HTMLTableRowElement", "HTMLTableSectionElement",
  "HTMLTemplateElement", "HTMLTextAreaElement", "HTMLTimeElement", "HTMLTitleElement", "HTMLTrackElement",
  "HTMLUListElement", "HTMLUnknownElement", "HTMLVideoElement", "HTMLAudioElement", "Image", "IntersectionObserver",
  "KeyboardEvent", "MediaQueryList", "MessageChannel", "MouseEvent", "MutationObserver", "Node", "NodeList",
  "Path2D", "PointerEvent", "ReadableStream", "Request", "ResizeObserver", "Response", "SVGElement",
  "ShadowRoot", "Storage", "StyleSheet", "Text", "TextDecoder", "TextEncoder", "TransformStream", "TouchEvent",
  "URL", "URLSearchParams", "WebSocket", "WheelEvent", "Worker", "XMLHttpRequest", "XMLSerializer",
]

const global_types = [
  "Array", "ArrayBuffer", "ArrayBufferView", "ArrayLike", "Awaited", "Capitalize", "ConcatArray", "NoInfer", "AsyncGenerator", "AsyncIterable", "AsyncIterableIterator",
  "AsyncIterator", "Atomics", "BigInt", "BigInt64Array", "BigUint64Array", "Boolean", "CallableFunction",
  "ClassDecorator", "ClassDecoratorContext", "ClassFieldDecoratorContext", "ClassGetterDecoratorContext",
  "ClassMethodDecoratorContext", "ClassSetterDecoratorContext", "DataView", "Date", "DecoratorContext",
  "DecoratorMetadata", "DecoratorMetadataObject", "Error", "EvalError", "Exclude", "Extract", "FinalizationRegistry",
  "Float32Array", "Float64Array", "Function", "Generator", "GeneratorFunction", "IArguments", "ImportMeta",
  "InstanceType", "Int16Array", "Int32Array", "Int8Array", "Iterable", "IterableIterator", "Iterator", "JSON",
  "Lowercase", "Map", "Math", "MethodDecorator", "NewableFunction", "NonNullable", "Number", "Object",
  "Omit", "OmitThisParameter", "Parameters", "Partial", "Pick", "Promise", "PromiseLike", "PropertyDecorator",
  "PropertyKey", "Readonly", "ReadonlyArray", "ReadonlyMap", "ReadonlySet", "Record", "ReferenceError", "RegExp",
  "Required", "ReturnType", "Set", "SharedArrayBuffer", "String", "Symbol", "SyntaxError", "TemplateStringsArray",
  "ThisParameterType", "ThisType", "TypeError", "URIError", "Uint16Array", "Uint32Array", "Uint8Array",
  "Uint8ClampedArray", "Uncapitalize", "Uppercase", "WeakMap", "WeakRef", "WeakSet",
  "AbortController", "AbortSignal", "Blob", "CSSStyleDeclaration", "CustomEvent", "DOMException", "DOMRect",
  "DOMTokenList", "Document", "DocumentFragment", "Element", "Event", "EventTarget", "File", "FileList",
  "FileReader", "FormData", "Headers", "HTMLElement", "HTMLCollection", "HTMLDivElement", "HTMLInputElement",
  "HTMLButtonElement", "HTMLCanvasElement", "HTMLFormElement", "HTMLImageElement", "HTMLAnchorElement",
  "HTMLSpanElement", "HTMLTemplateElement", "HTMLTextAreaElement", "HTMLLabelElement", "HTMLSelectElement",
  "HTMLOptionElement", "HTMLParagraphElement", "HTMLHeadingElement", "HTMLUListElement", "HTMLLIElement",
  "HTMLTableElement", "HTMLVideoElement", "HTMLAudioElement", "HTMLIFrameElement", "HTMLLinkElement",
  "HTMLScriptElement", "HTMLStyleElement", "HTMLBodyElement", "HTMLHeadElement", "HTMLDialogElement",
  "HTMLFieldSetElement", "HTMLOutputElement", "HTMLProgressElement", "HTMLDetailsElement", "HTMLUnknownElement",
  "Image", "Node", "NodeList", "ReadableStream", "Request", "Response", "SVGElement", "ShadowRoot", "Storage",
  "Text", "TextDecoder", "TextEncoder", "URL", "URLSearchParams", "WebSocket", "Window", "Worker",
  "XMLHttpRequest",
]

pure chain_visible(declared: List[Int], site: List[Int]) -> Bool {
  return false when declared.len() > site.len()
  for index in range(declared.len()) { return false when declared[index] != site[index] }
  true
}

pure resolved_immutable(name: Str, scopes: List[Int], context: scanner.CursorContext) -> model.ImmutableDeclaration? {
  var best = -1
  var found: model.ImmutableDeclaration? = null
  for declaration in context.immutable_decls {
    continue unless declaration.name == name
    continue unless chain_visible(declaration.scopes, scopes)
    if declaration.scopes.len() > best {
      best = declaration.scopes.len()
      found = declaration
    }
  }
  guard let resolved = found else { return null }
  for binding in context.bindings {
    continue unless binding.name == name
    continue unless chain_visible(binding.scopes, scopes)
    return null when binding.scopes.len() > best
  }
  resolved
}

pure immutable_code(kind: Str) -> Str {
  return "TS2588" when kind == "const"
  return "TS2630" when kind == "function"
  return "TS2629" when kind == "class"
  return "TS2628" when kind == "enum"
  return "TS2631" when kind == "namespace"
  return "TS2632" when kind == "import"
  ""
}

pure immutable_message(name: Str, kind: Str) -> Str {
  return f"Cannot assign to '{name}' because it is a constant." when kind == "const"
  return f"Cannot assign to '{name}' because it is a function." when kind == "function"
  return f"Cannot assign to '{name}' because it is a class." when kind == "class"
  return f"Cannot assign to '{name}' because it is an enum." when kind == "enum"
  return f"Cannot assign to '{name}' because it is a namespace." when kind == "namespace"
  return f"Cannot assign to '{name}' because it is an import." when kind == "import"
  ""
}

pure visible_binding(name: Str, scopes: List[Int], context: scanner.CursorContext) -> Bool {
  for binding in context.bindings {
    return true when binding.name == name and chain_visible(binding.scopes, scopes)
  }
  false
}

pure visible_immutable(name: Str, scopes: List[Int], context: scanner.CursorContext) -> Bool {
  for declaration in context.immutable_decls {
    return true when declaration.name == name and chain_visible(declaration.scopes, scopes)
  }
  false
}

pure known_value_name(name: Str, scopes: List[Int], nested: Bool, context: scanner.CursorContext) -> Bool {
  return true when name in global_values
  return true when name == "arguments" and nested
  return true when name in context.declared_types
  return true when visible_binding(name, scopes, context)
  visible_immutable(name, scopes, context)
}

pure known_type_name(name: Str, context: scanner.CursorContext) -> Bool {
  return true when name in global_types
  return true when name in context.declared_types
  for binding in context.bindings { return true when binding.name == name }
  for declaration in context.immutable_decls { return true when declaration.name == name }
  false
}

pure decimal_number(text: Str) -> Bool {
  return false when text == ""
  var index = 0
  if (text.byte_at(0) ?? -1) == 45 { index = 1 }
  return false when index >= text.byte_len()
  var dots = 0
  var digits = 0
  while index < text.byte_len() {
    let byte = text.byte_at(index) ?? -1
    if byte >= 48 and byte <= 57 {
      digits += 1
    } else if byte == 46 {
      dots += 1
    } else {
      return false
    }
    index += 1
  }
  digits > 0 and dots <= 1
}

pure string_value(raw: Str) -> Str {
  constants.decoded_string(raw) ?? raw
}

pure literal_primitive(literal: model.LiteralType) -> Primitive? {
  if let .NumberLiteral(raw) = literal {
    return .LitNumber(raw) when decimal_number(raw)
    return null
  }
  if let .StringLiteral(raw) = literal { return .LitString(string_value(raw)) }
  if let .BooleanLiteral(flag) = literal { return .LitBoolean(flag) }
  null
}

pure const_assertion(target: model.SignatureType) -> Bool {
  if let .NamedType(path, arguments) = target { return path.len() == 1 and path[0] == "const" and arguments.is_empty() }
  false
}

pure literal_expression(value: model.ValueExpression) -> Primitive? {
  if let .Scalar(literal) = value { return literal_primitive(literal) }
  if let .Unary(.Minus, .Scalar(.NumberLiteral(raw))) = value {
    let text = "-" + raw
    return .LitNumber(text) when decimal_number(text)
    return null
  }
  if let .ParenthesizedValue(inner) = value { return literal_expression(inner) }
  if let .TemplateValue(text, spans) = value {
    return .LitString(text.cooked) when spans.is_empty()
    return null
  }
  if let .AsExpression(inner, target) = value {
    return literal_expression(inner) when const_assertion(target)
    return null
  }
  null
}

pure declaration_primitive(declaration: model.ImmutableDeclaration) -> Primitive? {
  if let annotation = declaration.annotation {
    if let .LiteralTypeNode(literal) = annotation { return literal_primitive(literal) }
    return null
  }
  if let initializer = declaration.initializer { return literal_expression(initializer) }
  null
}

pure expression_primitive(value: model.ValueExpression, scopes: List[Int], context: scanner.CursorContext) -> Primitive? {
  if let .ReadName(name) = value {
    guard let declaration = resolved_immutable(name, scopes, context) else { return null }
    return null when declaration.kind != "const"
    return declaration_primitive(declaration)
  }
  if let .ParenthesizedValue(inner) = value { return expression_primitive(inner, scopes, context) }
  literal_expression(value)
}

pure primitive_kind(value: Primitive) -> Str {
  return "number" when value is .LitNumber(_)
  return "string" when value is .LitString(_)
  "boolean"
}

pure primitive_label(value: Primitive) -> Str {
  if let .LitNumber(raw) = value { return raw }
  if let .LitString(text) = value { return "\"" + text + "\"" }
  if let .LitBoolean(flag) = value { return if flag { "true" } else { "false" } }
  ""
}

pure primitives_overlap(left: Primitive, right: Primitive) -> Bool {
  if let .LitNumber(a) = left {
    if let .LitNumber(b) = right {
      guard let x = a.parse_float() else { return true }
      guard let y = b.parse_float() else { return true }
      return x == y
    }
    return false
  }
  if let .LitString(a) = left {
    if let .LitString(b) = right { return a == b }
    return false
  }
  if let .LitBoolean(a) = left {
    if let .LitBoolean(b) = right { return a == b }
    return false
  }
  true
}

pure comparison_message(left: Primitive, right: Primitive) -> Str {
  let a = if primitive_kind(left) == primitive_kind(right) { primitive_label(left) } else { primitive_kind(left) }
  let b = if primitive_kind(left) == primitive_kind(right) { primitive_label(right) } else { primitive_kind(right) }
  f"This comparison appears to be unintentional because the types '{a}' and '{b}' have no overlap."
}

pure sort_diagnostics(items: List[model.Diagnostic]) -> List[model.Diagnostic] {
  var sorted: List[model.Diagnostic] = []
  for item in items {
    var at = sorted.len()
    var index = 0
    while index < sorted.len() {
      guard item.span.start >= sorted[index].span.start else {
        at = index
        break
      }
      index += 1
    }
    sorted = sorted[..at] + [item] + sorted[at..sorted.len()]
  }
  sorted
}

## Semantic diagnostics for one entry module decided after its statements are built.
export pure checks(source: model.Source, context: scanner.CursorContext) -> List[model.Diagnostic] {
  let found = collect {
    for site in context.assign_sites {
      guard let resolved = resolved_immutable(site.name, site.scopes, context) else { continue }
      let code = immutable_code(resolved.kind)
      continue when code == ""
      yield model.Diagnostic(category: .Semantic, code:, message: immutable_message(site.name, resolved.kind), file: source.id, span: site.span)
    }
    for site in context.compare_sites {
      guard let left = expression_primitive(site.left, site.scopes, context) else { continue }
      guard let right = expression_primitive(site.right, site.scopes, context) else { continue }
      continue when primitives_overlap(left, right)
      yield model.Diagnostic(category: .Semantic, code: "TS2367", message: comparison_message(left, right), file: source.id, span: site.span)
    }
    for site in context.value_refs {
      continue when known_value_name(site.name, site.scopes, site.nested, context)
      yield model.Diagnostic(category: .Semantic, code: "TS2304", message: f"Cannot find name '{site.name}'.", file: source.id, span: site.span)
    }
    for site in context.type_refs {
      continue when known_type_name(site.name, context)
      yield model.Diagnostic(category: .Semantic, code: "TS2304", message: f"Cannot find name '{site.name}'.", file: source.id, span: site.span)
    }
  }
  sort_diagnostics(found)
}
